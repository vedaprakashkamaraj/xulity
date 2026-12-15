#!/usr/bin/env python3
"""X Utility Windows setup bootstrap.

PyInstaller builds this file into XUtilitySetup.exe with two bundled payloads:

    payload/xutil-Windows-app.exe   the self-contained X Utility window app
    payload/VERSION                 the release version

The resulting exe is a normal double-click installer: no Python, PowerShell
 installation or network connection is required on the target machine. It
 copies the bundled app to %LOCALAPPDATA%\\xutil, creates shortcuts, adds the
 folder to the user PATH, registers an Add/Remove Programs entry, and opens
 X Utility. Running the copied setup with --uninstall removes everything.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
import uuid
from pathlib import Path

APP_NAME = "X Utility"
APP_EXE = "xutil.exe"
SETUP_EXE = "XUtilitySetup.exe"
UNINSTALL_KEY = r"Software\Microsoft\Windows\CurrentVersion\Uninstall\X Utility"
FALLBACK_VERSION = "0.1.4"
CREATE_NO_WINDOW = 0x08000000 if os.name == "nt" else 0


# ── bundled resources ─────────────────────────────────────────────────────────

def resource_path(relative: str) -> Path:
    base = getattr(sys, "_MEIPASS", None)
    if base:
        return Path(base) / relative
    here = Path(__file__).resolve().parent
    for candidate in (here / relative, here.parent / relative):
        if candidate.exists():
            return candidate
    return here / relative


def payload_path() -> Path:
    override = os.environ.get("XUTIL_PAYLOAD")
    if override and Path(override).is_file():
        return Path(override)
    return resource_path("payload/xutil-Windows-app.exe")


def release_version() -> str:
    path = resource_path("payload/VERSION")
    try:
        value = path.read_text(encoding="utf-8").strip()
    except OSError:
        value = ""
    return value or FALLBACK_VERSION


# ── Windows helpers (safe to import on any OS) ────────────────────────────────

def ps_quote(value: str) -> str:
    return "'" + value.replace("'", "''") + "'"


def run_powershell(script: str, check: bool = True) -> subprocess.CompletedProcess:
    if os.name != "nt":
        return subprocess.CompletedProcess([], 0, "", "")
    return subprocess.run(
        ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", script],
        check=check, capture_output=True, text=True, creationflags=CREATE_NO_WINDOW,
    )


def shell_folders() -> tuple[Path | None, Path | None]:
    """Ask Windows for the real Programs and Desktop folders (OneDrive aware)."""
    if os.name != "nt":
        return None, None
    try:
        result = subprocess.run(
            ["powershell", "-NoProfile", "-Command",
             "[Environment]::GetFolderPath('Programs'); [Environment]::GetFolderPath('Desktop')"],
            check=True, capture_output=True, text=True, timeout=15,
            creationflags=CREATE_NO_WINDOW,
        )
        lines = [line.strip() for line in result.stdout.splitlines() if line.strip()]
        if len(lines) >= 2:
            return Path(lines[0]), Path(lines[1])
    except (OSError, subprocess.SubprocessError):
        pass
    return None, None


def install_paths() -> dict[str, Path]:
    local = Path(os.environ.get("LOCALAPPDATA", Path.home() / "AppData" / "Local"))
    appdata = Path(os.environ.get("APPDATA", local.parent / "Roaming"))
    programs, desktop = shell_folders()
    programs = programs or appdata / "Microsoft" / "Windows" / "Start Menu" / "Programs"
    desktop = desktop or Path.home() / "Desktop"
    return {
        "app": local / "xutil",
        "menu": programs / f"{APP_NAME}.lnk",
        "desktop": desktop / f"{APP_NAME}.lnk",
        "uninstall_link": programs / "Uninstall X Utility.lnk",
    }


def create_shortcut(path: Path, target: Path, arguments: str, description: str) -> None:
    if os.name != "nt":
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    script = f"""
$ws = New-Object -ComObject WScript.Shell
$sc = $ws.CreateShortcut({ps_quote(str(path))})
$sc.TargetPath = {ps_quote(str(target))}
$sc.Arguments = {ps_quote(arguments)}
$sc.WorkingDirectory = {ps_quote(str(target.parent))}
$sc.IconLocation = {ps_quote(str(target) + ',0')}
$sc.Description = {ps_quote(description)}
$sc.Save()
"""
    run_powershell(script)


def remove_shortcut(path: Path) -> None:
    if os.name == "nt":
        run_powershell(f"Remove-Item -LiteralPath {ps_quote(str(path))} -Force -ErrorAction SilentlyContinue", check=False)


def add_user_path(directory: Path) -> bool:
    if os.name != "nt":
        return False
    import winreg

    wanted = str(directory).rstrip("\\").lower()
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment", 0,
                        winreg.KEY_READ | winreg.KEY_WRITE) as key:
        try:
            current, kind = winreg.QueryValueEx(key, "Path")
        except FileNotFoundError:
            current, kind = "", winreg.REG_EXPAND_SZ
        parts = [p for p in current.split(";")
                 if p.strip() and p.strip().rstrip("\\").lower() != wanted]
        parts.append(str(directory))
        winreg.SetValueEx(key, "Path", 0, kind or winreg.REG_EXPAND_SZ, ";".join(parts))
    return True


def remove_user_path(directory: Path) -> bool:
    if os.name != "nt":
        return False
    import winreg

    wanted = str(directory).rstrip("\\").lower()
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment", 0,
                        winreg.KEY_READ | winreg.KEY_WRITE) as key:
        try:
            current, kind = winreg.QueryValueEx(key, "Path")
        except FileNotFoundError:
            return False
        parts = [p for p in current.split(";")
                 if p.strip() and p.strip().rstrip("\\").lower() != wanted]
        updated = ";".join(parts)
        if updated == current:
            return False
        winreg.SetValueEx(key, "Path", 0, kind or winreg.REG_EXPAND_SZ, updated)
    return True


def broadcast_environment() -> None:
    if os.name != "nt":
        return
    import ctypes
    from ctypes import wintypes

    try:
        send = ctypes.windll.user32.SendMessageTimeoutW
        send.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM,
                         ctypes.c_wchar_p, wintypes.UINT, wintypes.UINT,
                         ctypes.POINTER(wintypes.DWORD)]
        send.restype = wintypes.LPARAM
        result = wintypes.DWORD()
        send(0xFFFF, 0x001A, 0, "Environment", 0x0002, 2000, ctypes.byref(result))
    except Exception:
        pass


def registry_shortcuts() -> list[Path]:
    if os.name != "nt":
        return []
    import winreg

    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, UNINSTALL_KEY) as key:
            value, _ = winreg.QueryValueEx(key, "Shortcuts")
            return [Path(item) for item in value if item]
    except OSError:
        return []


def registry_install_location() -> Path | None:
    if os.name != "nt":
        return None
    import winreg

    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, UNINSTALL_KEY) as key:
            value, _ = winreg.QueryValueEx(key, "InstallLocation")
            return Path(value) if value else None
    except OSError:
        return None


def write_uninstall_entry(app: Path, shortcuts: list[Path]) -> None:
    if os.name != "nt":
        return
    import winreg

    setup = app / SETUP_EXE
    uninstall_cmd = f'"{setup}" --uninstall'
    size = sum(p.stat().st_size for p in app.rglob("*") if p.is_file()) // 1024
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, UNINSTALL_KEY) as key:
        winreg.SetValueEx(key, "DisplayName", 0, winreg.REG_SZ, APP_NAME)
        winreg.SetValueEx(key, "DisplayVersion", 0, winreg.REG_SZ, release_version())
        winreg.SetValueEx(key, "Publisher", 0, winreg.REG_SZ, "X Utility")
        winreg.SetValueEx(key, "InstallLocation", 0, winreg.REG_SZ, str(app))
        winreg.SetValueEx(key, "DisplayIcon", 0, winreg.REG_SZ, str(app / APP_EXE) + ",0")
        winreg.SetValueEx(key, "UninstallString", 0, winreg.REG_SZ, uninstall_cmd)
        winreg.SetValueEx(key, "QuietUninstallString", 0, winreg.REG_SZ, uninstall_cmd)
        winreg.SetValueEx(key, "Shortcuts", 0, winreg.REG_MULTI_SZ,
                          [str(p) for p in shortcuts])
        winreg.SetValueEx(key, "EstimatedSize", 0, winreg.REG_DWORD, size)
        winreg.SetValueEx(key, "NoModify", 0, winreg.REG_DWORD, 1)
        winreg.SetValueEx(key, "NoRepair", 0, winreg.REG_DWORD, 1)


def remove_uninstall_entry() -> None:
    if os.name != "nt":
        return
    import winreg

    try:
        winreg.DeleteKey(winreg.HKEY_CURRENT_USER, UNINSTALL_KEY)
    except OSError:
        pass


# ── install / uninstall ────────────────────────────────────────────────────────

def install(status=lambda message, percent: None) -> Path:
    payload = payload_path()
    if not payload.is_file():
        raise RuntimeError(f"The bundled X Utility app is missing: {payload}")

    paths = install_paths()
    app, menu, desktop, uninstall_link = (paths["app"], paths["menu"],
                                          paths["desktop"], paths["uninstall_link"])
    shortcuts = [menu, desktop, uninstall_link]

    # Keep a private copy of this setup exe before moving an existing install;
    # setup may itself be inside the folder being replaced.
    source = Path(sys.executable) if getattr(sys, "frozen", False) else Path(__file__).resolve()
    temp_dir = Path(tempfile.mkdtemp(prefix="xutil_setup_"))
    setup_copy = temp_dir / SETUP_EXE
    try:
        shutil.copy2(source, setup_copy)

        status("Installing X Utility...", 20)
        backup = None
        if app.exists():
            backup = app.with_name(f"{app.name}.backup-{uuid.uuid4().hex[:8]}")
            try:
                app.rename(backup)
            except OSError as exc:
                raise RuntimeError("Close X Utility and run the installer again.") from exc

        try:
            status("Copying the application...", 45)
            app.mkdir(parents=True, exist_ok=True)
            shutil.copy2(payload, app / APP_EXE)
            shutil.copy2(setup_copy, app / SETUP_EXE)

            status("Creating shortcuts...", 65)
            icon = app / APP_EXE
            create_shortcut(menu, icon, "--gui", f"{APP_NAME} - apps and system setup")
            create_shortcut(desktop, icon, "--gui", f"{APP_NAME} - apps and system setup")
            create_shortcut(uninstall_link, app / SETUP_EXE, "--uninstall", "Remove X Utility")

            status("Finishing installation...", 85)
            path_added = add_user_path(app)
            write_uninstall_entry(app, shortcuts)
            broadcast_environment()

            if backup is not None:
                shutil.rmtree(backup, ignore_errors=True)
        except Exception:
            for shortcut in shortcuts:
                remove_shortcut(shortcut)
            remove_uninstall_entry()
            if app.exists():
                shutil.rmtree(app, ignore_errors=True)
            if backup is not None and backup.exists():
                backup.rename(app)
            raise

        status("Installed.", 100)
        return app
    finally:
        shutil.rmtree(temp_dir, ignore_errors=True)


def uninstall(status=lambda message, percent: None) -> None:
    status("Removing shortcuts...", 25)
    paths = install_paths()
    shortcuts = registry_shortcuts() or [paths["menu"], paths["desktop"], paths["uninstall_link"]]
    for shortcut in shortcuts:
        remove_shortcut(shortcut)

    status("Cleaning up...", 60)
    app = registry_install_location() or paths["app"]
    remove_user_path(app)
    remove_uninstall_entry()
    broadcast_environment()
    if app.exists():
        try:
            shutil.rmtree(app)
        except OSError as exc:
            raise RuntimeError("Close X Utility and run Uninstall again.") from exc
    status("Uninstalled.", 100)


def launch_app() -> None:
    app = install_paths()["app"]
    exe = app / APP_EXE
    if exe.is_file():
        subprocess.Popen([str(exe), "--gui"], cwd=str(app))


# ── small GUI ──────────────────────────────────────────────────────────────────

class InstallerGUI:
    def __init__(self, uninstalling: bool = False):
        self.uninstalling = uninstalling
        self.root = None
        self.status = None
        self.detail = None
        self.progress = None
        self.close_button = None
        self.launch_button = None
        self.done = False

    def run(self) -> None:
        import tkinter as tk
        from tkinter import messagebox, ttk

        self.root = tk.Tk()
        self.root.title(f"{APP_NAME} {'Uninstall' if self.uninstalling else 'Setup'}")
        self.root.resizable(False, False)
        self.root.configure(bg="#101014")
        self.root.geometry("520x300")
        self.root.protocol("WM_DELETE_WINDOW", lambda: None if not self.done else self.root.destroy())

        frame = tk.Frame(self.root, bg="#101014")
        frame.pack(fill="both", expand=True, padx=28, pady=26)

        tk.Label(frame, text=APP_NAME, fg="#7aa2f7", bg="#101014",
                 font=("Segoe UI", 24, "bold")).pack(anchor="w")
        tk.Label(frame, text="One Utility. Every Platform.",
                 fg="#8a8a93", bg="#101014", font=("Segoe UI", 10)).pack(anchor="w", pady=(2, 20))

        self.status = tk.StringVar(value="Preparing...")
        tk.Label(frame, textvariable=self.status, fg="#e6e6e6", bg="#101014",
                 font=("Segoe UI", 11)).pack(anchor="w")

        self.progress = ttk.Progressbar(frame, mode="determinate", maximum=100, length=464)
        self.progress.pack(anchor="w", pady=(10, 16))
        self.progress["value"] = 8

        self.detail = tk.Text(frame, height=5, wrap="word", bg="#16161c", fg="#b9b9c3",
                              bd=0, highlightthickness=0, font=("Consolas", 9))
        self.detail.pack(fill="both", expand=True)
        self.detail.insert("end", f"Version {release_version()}\n")
        self.detail.configure(state="disabled")

        buttons = tk.Frame(frame, bg="#101014")
        buttons.pack(fill="x", pady=(14, 0))
        self.launch_button = tk.Button(buttons, text="Open X Utility", state="disabled",
                                       command=launch_app, bg="#7aa2f7", fg="#101014",
                                       activebackground="#9abcff", bd=0, padx=18, pady=7)
        self.close_button = tk.Button(buttons, text="Close", state="disabled",
                                      command=self.root.destroy, bg="#292933", fg="#e6e6e6",
                                      activebackground="#3a3a46", bd=0, padx=18, pady=7)
        self.launch_button.pack(side="left")
        self.close_button.pack(side="right")

        self.root.after(120, self._work)
        self.root.mainloop()

    def _set(self, message: str, percent: int) -> None:
        if not self.root:
            return
        self.status.set(message)
        self.progress["value"] = percent
        self.root.update_idletasks()

    def _log(self, message: str) -> None:
        if not self.detail:
            return
        self.detail.configure(state="normal")
        self.detail.insert("end", message + "\n")
        self.detail.see("end")
        self.detail.configure(state="disabled")
        self.root.update_idletasks()

    def _finish(self, message: str, error: str | None = None) -> None:
        self.done = True
        self.status.set(message)
        self.close_button.configure(state="normal")
        if error:
            self._log("error: " + error)
            try:
                from tkinter import messagebox
                messagebox.showerror(APP_NAME, error, parent=self.root)
            except Exception:
                pass
        elif not self.uninstalling:
            self.launch_button.configure(state="normal")
            launch_app()

    def _work(self) -> None:
        try:
            if self.uninstalling:
                self._log("Removing X Utility from this computer...")
                uninstall(self._set)
                self._finish("X Utility was uninstalled.")
            else:
                self._log(f"Installing X Utility {release_version()} for this user...")
                installed = install(self._set)
                self._log("Installed in " + str(installed))
                self._finish("X Utility is ready.")
        except Exception as exc:  # show errors instead of dying silently in a windowed exe
            self._finish("Could not finish.", str(exc))


def main() -> None:
    InstallerGUI(uninstalling="--uninstall" in sys.argv[1:]).run()


if __name__ == "__main__":
    main()
