<div align="center">

<img src="assets/xutil.png" alt="X Utility logo" width="88" />

# X Utility

**One toolbox. Three platforms. A simpler setup.**

Install applications, automate system setup, and manage everyday tasks from a unified desktop or terminal interface on Windows, Linux, and macOS.

[![Latest release](https://img.shields.io/github/v/release/vedaprakashkamaraj/xulity?style=flat-square&label=release&color=0d9488)](https://github.com/vedaprakashkamaraj/xulity/releases/latest)
[![Python 3.11+](https://img.shields.io/badge/Python-3.11%2B-3776AB?style=flat-square&logo=python&logoColor=white)](https://www.python.org/)
[![MIT license](https://img.shields.io/badge/License-MIT-64748B?style=flat-square)](LICENSE)

[![Windows](https://img.shields.io/badge/Windows-0078D4?style=flat-square&logo=windows&logoColor=white)](#windows-quick-start)
[![Linux](https://img.shields.io/badge/Linux-FCC624?style=flat-square&logo=linux&logoColor=black)](#linux-packages)
[![macOS](https://img.shields.io/badge/macOS-181717?style=flat-square&logo=apple&logoColor=white)](#install-recommended)

**[Download latest release](https://github.com/vedaprakashkamaraj/xulity/releases/latest)** · [Installation](#install-recommended) · [Screenshots](#screenshots) · [Website documentation](site/README.md) · [Contributing](CONTRIBUTING.md)

</div>

---

## Overview

X Utility uses a TOML catalog of scripts, filters tasks by system preconditions, and lets you browse each task, preview its source, confirm, and execute it. Choose the graphical desktop app or a keyboard-first terminal interface.

| Feature | What you can do |
| :--- | :--- |
| **Cross-platform catalog** | Browse common and platform-specific applications, using the appropriate package manager for your OS. |
| **Desktop + terminal** | Search, select, preview, and queue tasks in the interface that suits your workflow. |
| **System setup** | Run app installation and system tasks from one organized menu. |
| **Customization** | Choose from nine GUI themes, two icon styles, and keyboard-friendly controls. |
| **Portable & installable** | Use a self-contained Windows installer, Linux packages, or run from source. |
| **Review before executing** | Inspect scripts and use dry-run mode; check task flags and confirmation prompts. |

> [!NOTE]
> The engine and Linux entries were exercised on the Linux build host. Windows and macOS catalog entries were written using their package manager names but were not executed on that host. Review the relevant task before running it.

## Screenshots

**Desktop interface** — browse applications, search the catalog, and manage your task queue.

![X Utility desktop interface](docs/screenshots/gui.png)

<details>
<summary>View the task details and script preview</summary>

![X Utility task details](docs/screenshots/detail.png)

</details>

## Install (recommended)

Choose your platform and download the matching asset from [GitHub Releases](https://github.com/vedaprakashkamaraj/xulity/releases/latest).

| Platform | Recommended method |
| :--- | :--- |
| **Windows** | [XUtilitySetup.exe](https://github.com/vedaprakashkamaraj/xulity/releases/latest/download/XUtilitySetup.exe) — current-user setup wizard with Start Menu and desktop shortcuts. No separate Python installation needed. |
| **Linux** | Choose a DEB, RPM, or AppImage from the [latest release](https://github.com/vedaprakashkamaraj/xulity/releases/latest). See [Linux packages](#linux-packages). |
| **macOS** | Use the installation script or run from source. |

> [!IMPORTANT]
> The Windows installer is unsigned and may trigger Windows SmartScreen. Verify the source and compare its checksum with the published `SHA256SUMS` before deciding whether to install. Review any remote installation script before executing it.

### Install with a command

These commands retrieve and run the project's installation scripts. Inspect [get.ps1](get.ps1) or [get.sh](get.sh) first, and only execute code you trust.

**Windows (PowerShell)**

```powershell
irm https://raw.githubusercontent.com/vedaprakashkamaraj/xulity/main/get.ps1 | iex
```

**Linux / macOS (shell)**

```bash
curl -fsSL https://raw.githubusercontent.com/vedaprakashkamaraj/xulity/main/get.sh | sh
```

### Install from a downloaded copy

**Linux / macOS**

```bash
./install.sh --run
```

**Windows (PowerShell)**

```powershell
.\install.ps1 -Run
```

On Linux/macOS, `make install` is also available. To uninstall, run `./install.sh --uninstall` on Linux/macOS or `.\install.ps1 -Uninstall` on Windows.

Installs per user (no root, except to fetch missing Python/tkinter), adds an app-menu entry with the xutil icon, and a `xutil` command. Both scripts show numbered progress, validate the catalog before touching anything, roll back on failure, and keep a small install record for a clean uninstall. Windows adds Start Menu, desktop and *Uninstall X Utility* shortcuts; Linux adds a `xutil-uninstall` command. To skip automatic dependency installation, use `./install.sh --no-deps`.

## Windows quick start
1. Download **XUtilitySetup.exe** from the latest release and double-click it. Python 3.11+ with tkinter is not needed: the setup carries the complete self-contained app. Prefer a command? Run `irm https://raw.githubusercontent.com/vedaprakashkamaraj/xulity/main/get.ps1 | iex`.
2. Open **X Utility** from the Start Menu or desktop. For tasks that need Administrator, right-click it > Run as administrator, or use *Relaunch as Admin* in the sidebar.
3. No install: `py -3 xutil.py --gui`.
4. Uninstall: *Start Menu → Uninstall X Utility*, or run `"%LOCALAPPDATA%\xutil\XUtilitySetup.exe" --uninstall`.
Notes: WhatsApp installs from the Microsoft Store (winget no longer carries it). *Microsoft Word* installs Microsoft 365 (needs your license). *Microsoft Word 2013* runs your own Office 2013 setup.exe/ISO (xutil never downloads or activates Office).

## Linux packages
GitHub Releases also publish desktop-friendly packages:
- Debian / Ubuntu / derivatives: open the `.deb` in your software center, or `sudo apt install ./xutil_*.deb`.
- Fedora / RHEL / derivatives: open the `.rpm` in your software center, or `sudo dnf install ./xutil-*.rpm`.
- Other distributions: `chmod +x xutil-*.AppImage && ./xutil-*.AppImage` (nothing is installed).

All three include an application launcher, the icon, and a dependency on Python 3 with tkinter. Remove a DEB/RPM through your package manager; an AppImage is removed by deleting the file.

## Install from inside xutil
Open the window and click **Install xutil** in the sidebar (or press `i`): choose *Just for me* or *All users* (asks for your password on Linux/macOS, needs Administrator on Windows). Progress shows in the log. The same thing from a terminal, with no installer script needed, also from the single-file `dist/xutil.py`:
```
python3 xutil.py --install             # this user
sudo python3 xutil.py --install --system   # all users (Windows: Administrator terminal)
python3 xutil.py --uninstall-self [--system]
```

## Run
Needs Python 3.11+.
```
Linux/macOS:  ./run.sh            (or python3 xutil.py)
Windows:      .\run.ps1           (or py xutil.py; use an Administrator terminal for admin tasks)
```

## Apps by platform
The window splits the app catalog into four sections (sidebar, **APPS**):
- **Common**: apps that exist on 2+ systems (Git, Firefox, VLC, VS Code ...). Pick one and xutil installs it with the right tool for the computer you are on: apt/dnf/pacman/Flatpak on Linux, winget/choco/scoop on Windows, Homebrew on macOS.
- **Windows**, **Linux**, **macOS**: apps that exist only there (PowerToys, Timeshift, Rectangle ...).
Each card shows three small logos for where the app exists. Apps that can't run on this computer stay visible but greyed out ("not on Linux") so you can browse the whole catalog; they can't be selected or run. A green dot marks the section for the system you are on.
macOS installs use `tabs/applications-setup/brew-install.sh` (needs Homebrew from https://brew.sh); entries are in `tab_data.toml` with `data = "os"`, `values = ["darwin"]`. An app with entries for 2+ OSes sharing the same `name` is shown once under Common; to add an app to a platform, add an entry with that OS precondition.
macOS and Windows entries were written from the Homebrew / winget / Chocolatey package names and were **not executed** here (Linux build host); Linux entries and the engine were.

Windows-only tweaking utilities live under **Windows 10/11 Tweaks** in Applications Setup (Winaero Tweaker, Open-Shell, Windhawk, 7+ Taskbar Tweaker, ExplorerPatcher, ViVeTool and Win11Debloat). Deep shell or feature-flag changes can be reverted by Windows updates, so preview with `p` and create a restore point before applying them.

AI apps live under **AI Tools** in Applications Setup: Ollama, LM Studio, Jan, Claude Code, Claude, ChatGPT and Cursor. Linux tasks fetch official releases and verify their published SHA-256/SHA-512 checksums (or Anthropic's signed manifest) before installing; macOS uses Homebrew and Windows uses winget. Local-model tools download model weights separately, so the first model you open can be several gigabytes.

## Window app (Omarchy-style)
`xutil --gui` (the default when you start it from the menu): dark, keyboard-first, with a brand icon on every app.
- Sidebar tabs, a Walker-style search box that searches every tab, card grid grouped by category, detail panel with the script source, a queue/log window with per-task status and an input line for prompts.
- Install animation: while tasks run you get a spinning ring around the app icon, a smooth progress bar with a shimmer, a per-task queue with animated check marks, a timer, and a success or error finish. The log is under "Details" (click *hide* to collapse it).
- 9 themes: Aether (default), Omarchy (default on Omarchy — reads the active desktop theme at startup), Tokyo Night, Catppuccin, Gruvbox, Nord, Rose Pine, Kanagawa, Matte Black. Click the theme box (right-click = previous) or press `t`. Remembered in `~/.config/xutil/gui.json`; `--gui-theme NAME` overrides.
- Keys: arrows move, `Space` select, `Enter` run highlighted, `Ctrl+Enter` run selected, `/` or `Ctrl+K` search, `Esc` clear, `[` `]` or `1-4` switch tab, `t` theme, `o` icon style.
- Fonts: headings and labels prefer Inter / Segoe UI / SF Pro Text / Roboto / Noto Sans; the log and script preview use JetBrainsMono Nerd Font / JetBrains Mono / Cascadia / DejaVu Sans Mono, whichever exists. Below 1040px wide the detail panel folds away to leave room for the card grid.
- Needs tkinter: Fedora `sudo dnf install python3-tkinter`, Debian/Ubuntu `sudo apt install python3-tk`, Arch `sudo pacman -S tk` (install.sh does this for you).

Icons: two selectable styles — **Classic** (default away from Omarchy) and **Omarchy** (default on Omarchy, or press `o` / click the icon-style row at the bottom of the sidebar). The Omarchy style uses 16×16 pixel grids from `xutil_omarchy_icons.py`, tinted from the active Omarchy `colors.toml` palette (or from the matching xutil theme elsewhere), with exact Omarchy arcade art for 17 well-known apps and pixelated versions of the rest; no Omarchy install or external renderer is needed at runtime. `--gui-icons classic|omarchy` overrides, and the choice is remembered in `~/.config/xutil/gui.json`. The app-menu / launcher icon follows the same choice on install (`xutil --app-icon PATH` writes it to any path).

Classic brand logos come from the `simple-icons` npm package (CC0) and the rest are original line icons, stored in `xutil_icons.py`. To change them edit `tools/make_icons.py` or `tools/make_omarchy_icons.py` and re-run them (needs `rsvg-convert`). Map an app to an icon in `ICON_FOR` inside `xutil.py`.

Ready-made apps: push the repository to GitHub and run the **build** workflow in the Actions tab (also runs on `v*` tags). It first regenerates the single-file build so the catalog and icons are embedded, then produces `XUtilitySetup.exe` (double-click installer), `xutil-Windows-*.exe`, `xutil-Linux-*` and terminal versions, plus `xutil*.deb`, `xutil*.rpm` and `xutil*.AppImage` for Linux. A single `SHA256SUMS` file is published with every release. The Linux packages declare Python 3 and tkinter as dependencies and install the launcher and app-menu entry system-wide; the per-user scripts above install to `~/.local` instead.

## Keys
`↑↓`/`j k` move, `→`/`Enter` open, `←`/`h` back, `Tab` next tab, `Space` select, `Enter` run (or `r` for the selection), `p` preview source, `/` search, `g` flag legend, `t` theme, `o` icon style, `q` quit.

## Options
`-c FILE` config (`auto_execute`, `skip_confirmation`, `size_bypass`; TOML or JSON) · `-y` skip confirmation · `-u` show everything (unsafe) · `-s` ignore terminal size · `-r` skip root warning · `-t compatible` ASCII theme · `--gui-theme NAME` · `--gui-icons classic|omarchy` · `--list` · `--check` · `--dry-run`

Example config (works on both OSes because entries share display names):
```toml
auto_execute = ["Git", "Python 3", "System Update"]
skip_confirmation = true
```

## Safety
Review anything with `p` (preview) or `--dry-run` first. Scripts that change the system ask or are marked with task flags; Docker's installer downloads and runs a remote script after asking.

## Layout
```
xutil.py                 engine + TUI
tabs/tabs.toml           tab order
tabs/<tab>/tab_data.toml catalog entries
tabs/common-script.sh    Linux helpers      tabs/common-script.ps1  Windows helpers
tabs/<tab>/*.sh|*.ps1    the actual tasks
```

## Add a task
Add an entry to a `tab_data.toml`, and drop a script next to it if needed:
```toml
[[data.entries]]
name = "Ripgrep"
description = "Fast recursive grep."
script = "app-install.ps1"
args = ["BurntSushi.ripgrep.MSVC"]
task_list = "WG"
[[data.entries.preconditions]]
matches = true
data = "os"
values = ["windows"]
```
Then run `python xutil.py --check`.

## Single-file build
`python3 build-onefile.py out.py` bundles `xutil.py` and all of `tabs/` into one self-contained file. It unpacks the catalog to a temp folder on start and deletes it on exit. Edit the files under `tabs/`, then rebuild.

## Website (xuity)
- `web/` is a small Flask site for uploading, browsing and downloading software. See [web/README.md](web/README.md) to run it.
- `windows/` is a static Windows software download page with links to official installers. See [windows/README.md](windows/README.md).

## Project resources

- [Official website documentation](site/README.md) — the Next.js site in `site/` with release-aware downloads, features, docs, and project information.
- [Release notes](CHANGELOG.md) · [Contributing guide](CONTRIBUTING.md) · [Security policy](SECURITY.md)
- [Report an issue](https://github.com/vedaprakashkamaraj/xulity/issues) or browse [releases](https://github.com/vedaprakashkamaraj/xulity/releases).

## License

X Utility is open source under the [MIT License](LICENSE).

<div align="center">

Built by **[Vedaprakash Kamaraj](https://github.com/vedaprakashkamaraj)** · Inspired by linutil

</div>
