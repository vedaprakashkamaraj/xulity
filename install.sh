#!/bin/sh
# X Utility installer for Linux and macOS.
#   ./install.sh              install to ~/.local (no root needed except for missing system packages)
#   ./install.sh --run        install, then open the window
#   ./install.sh --uninstall  remove everything this script added
#   Options: --prefix DIR (default ~/.local)   --no-deps (don't try to install Python/tkinter)
set -eu
umask 022
here=$(cd "$(dirname "$0")" && pwd)
PREFIX="${PREFIX:-$HOME/.local}"; RUN=0; UNINSTALL=0; DEPS=1
while [ $# -gt 0 ]; do
    case "$1" in
        --run) RUN=1 ;;
        --uninstall) UNINSTALL=1 ;;
        --no-deps) DEPS=0 ;;
        --prefix) shift; [ $# -gt 0 ] || { printf 'error: --prefix needs a directory\n' >&2; exit 2; }; PREFIX="$1" ;;
        -h|--help) sed -n '2,7p' "$0"; exit 0 ;;
        *) printf 'error: unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
    shift
done
APPDIR="$PREFIX/share/xutil"
BIN="$PREFIX/bin/xutil"
UNINSTALL_BIN="$PREFIX/bin/xutil-uninstall"
DESKTOP="$PREFIX/share/applications/xutil.desktop"
ICON="$PREFIX/share/icons/hicolor/256x256/apps/xutil.png"
MANIFEST="$APPDIR/.xutil-install"
STAGE=""; LAUNCH_TMP=""; UNINSTALL_TMP=""; DESKTOP_TMP=""; ICON_TMP=""; PATH_FILE=""; PATH_ADDED=0

say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
step() { printf '\033[1;34m[%s/%s]\033[0m %s\n' "$1" "$2" "$3"; }
ok() { printf '\033[1;32m OK  \033[0m %s\n' "$*"; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
cleanup() {
    [ -n "$STAGE" ] && [ -d "$STAGE" ] && rm -rf "$STAGE" || true
    [ -n "$LAUNCH_TMP" ] && [ -f "$LAUNCH_TMP" ] && rm -f "$LAUNCH_TMP" || true
    [ -n "$UNINSTALL_TMP" ] && [ -f "$UNINSTALL_TMP" ] && rm -f "$UNINSTALL_TMP" || true
    [ -n "$DESKTOP_TMP" ] && [ -f "$DESKTOP_TMP" ] && rm -f "$DESKTOP_TMP" || true
    [ -n "$ICON_TMP" ] && [ -f "$ICON_TMP" ] && rm -f "$ICON_TMP" || true
}
trap cleanup EXIT INT TERM

json_free_value() { sed -n "s/^$1=//p" "$MANIFEST" 2>/dev/null | head -1 || true; }
remove_path_line() {
    [ -n "$1" ] && [ -f "$1" ] || return 0
    tmp=$(mktemp)
    grep -vF '# xutil PATH' "$1" > "$tmp" || true
    if ! cmp -s "$tmp" "$1"; then cat "$tmp" > "$1"; ok "removed the PATH entry from $1"; fi
    rm -f "$tmp"
}

if [ "$UNINSTALL" = 1 ]; then
    say 'X Utility - uninstall'
    if [ -f "$MANIFEST" ]; then
        for key in launcher uninstaller desktop icon; do
            value=$(json_free_value "$key")
            [ -n "$value" ] && [ -e "$value" ] && rm -rf "$value" && ok "removed $value"
        done
        remove_path_line "$(json_free_value pathfile)"
    else
        # Installations made by earlier versions did not write a manifest.
        rm -rf "$APPDIR" "$BIN" "$UNINSTALL_BIN" "$DESKTOP" "$ICON"
    fi
    rm -rf "$APPDIR"
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$PREFIX/share/applications" 2>/dev/null || true
    fi
    cache="$PREFIX/share/applications/mimeinfo.cache"
    if [ -f "$cache" ] && [ "$(grep -c '=' "$cache" 2>/dev/null || true)" = 0 ]; then rm -f "$cache"; fi
    ok "X Utility was uninstalled from $PREFIX"
    exit 0
fi

# ---- system information and package manager helpers --------------------------------
DISTRO=$(awk -F= '/^PRETTY_NAME=/{gsub(/"/, "", $2); print $2; exit}' /etc/os-release 2>/dev/null || true)
[ -n "$DISTRO" ] || DISTRO=$(uname -s)
SUDO=""; [ "$(id -u)" = 0 ] || { command -v sudo >/dev/null 2>&1 && SUDO=sudo || { command -v doas >/dev/null 2>&1 && SUDO=doas; }; }
pm_install() {  # pm_install <apt> <dnf> <pacman> <zypper> <apk> <brew>
    if   command -v apt-get >/dev/null 2>&1; then $SUDO apt-get update -qq && $SUDO apt-get install -y $1
    elif command -v dnf     >/dev/null 2>&1; then $SUDO dnf install -y $2
    elif command -v pacman  >/dev/null 2>&1; then $SUDO pacman -S --needed --noconfirm $3
    elif command -v zypper  >/dev/null 2>&1; then $SUDO zypper install -y $4
    elif command -v apk     >/dev/null 2>&1; then $SUDO apk add $5
    elif command -v brew    >/dev/null 2>&1; then brew install $6
    else return 1; fi
}
find_python() {
    for py in python3.13 python3.12 python3.11 python3; do
        if command -v "$py" >/dev/null 2>&1 && "$py" -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null; then
            command -v "$py"; return 0
        fi
    done
    return 1
}

say "X Utility - install (detected: $DISTRO)"
step 1 6 'Checking system requirements...'
PY=$(find_python) || {
    [ "$DEPS" = 1 ] || die "Python 3.11+ is required."
    say "Installing Python 3 on $DISTRO..."
    pm_install "python3" "python3" "python" "python3" "python3" "python@3.12" || die "Install Python 3.11+ manually, then re-run."
    PY=$(find_python) || die "Python 3.11+ is still missing (your distro ships an older one)."
}
ok "Python: $PY ($($PY -V 2>&1))"

step 2 6 'Checking tkinter (the graphical window)...'
if ! "$PY" -c 'import tkinter' 2>/dev/null; then
    [ "$DEPS" = 1 ] || die "tkinter is missing (apt: python3-tk, dnf: python3-tkinter, pacman: tk)."
    say "Installing tkinter on $DISTRO..."
    pm_install "python3-tk" "python3-tkinter" "tk" "python3-tk" "py3-tkinter tk" "python-tk@3.12" || die "Install tkinter manually."
    "$PY" -c 'import tkinter' 2>/dev/null || die "tkinter is still not importable with $PY."
fi
ok 'tkinter is available'

step 3 6 "Preparing files in $APPDIR..."
STAGE="${APPDIR}.stage.$$"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -R "$here/xutil.py" "$here/xutil_icons.py" "$here/xutil_omarchy_icons.py" "$here/install.sh" "$here/uninstall.sh" "$here/tabs" "$here/assets" "$STAGE/"
find "$STAGE" -name '__pycache__' -prune -exec rm -rf {} + 2>/dev/null || true

step 4 6 'Verifying the application catalog...'
"$PY" "$STAGE/xutil.py" --check || die 'The catalog failed validation. Nothing was installed.'
ok 'catalog OK'

step 5 6 'Installing files and launcher...'
mkdir -p "$PREFIX/bin" "$(dirname "$DESKTOP")" "$(dirname "$ICON")"
LAUNCH_TMP="$PREFIX/bin/.xutil.$$"
DESKTOP_TMP="$(dirname "$DESKTOP")/.xutil.$$"
ICON_TMP="$(dirname "$ICON")/.xutil.$$"
cat > "$LAUNCH_TMP" <<LAUNCH
#!/bin/sh
# xutil launcher: window when a display exists (or with --gui), terminal menu otherwise.
if [ \$# -eq 0 ] && { [ -n "\$DISPLAY" ] || [ -n "\$WAYLAND_DISPLAY" ] || [ "\$(uname)" = Darwin ]; }; then set -- --gui; fi
exec "$PY" "$APPDIR/xutil.py" "\$@"
LAUNCH
chmod 755 "$LAUNCH_TMP"
UNINSTALL_TMP="$PREFIX/bin/.xutil-uninstall.$$"
cat > "$UNINSTALL_TMP" <<UNLAUNCH
#!/bin/sh
exec sh "$APPDIR/uninstall.sh" --prefix "$PREFIX" "\$@"
UNLAUNCH
chmod 755 "$UNINSTALL_TMP"
"$PY" "$STAGE/xutil.py" --app-icon "$ICON_TMP" || cp "$here/assets/xutil.png" "$ICON_TMP"
chmod 644 "$ICON_TMP"
cat > "$DESKTOP_TMP" <<ENTRY
[Desktop Entry]
Type=Application
Name=X Utility
GenericName=System Setup Toolbox
Comment=Install apps and set up your system
Exec=$BIN --gui
Icon=$ICON
Terminal=false
Categories=System;Settings;Utility;
Keywords=install;setup;apps;
StartupNotify=true
StartupWMClass=xutil
ENTRY
chmod 644 "$DESKTOP_TMP"

rm -rf "$APPDIR"
mv "$STAGE" "$APPDIR"; STAGE=""
find "$APPDIR/tabs" -name '*.sh' -exec chmod 755 {} +
mv -f "$LAUNCH_TMP" "$BIN"; LAUNCH_TMP=""
mv -f "$UNINSTALL_TMP" "$UNINSTALL_BIN"; UNINSTALL_TMP=""
mv -f "$DESKTOP_TMP" "$DESKTOP"; DESKTOP_TMP=""
mv -f "$ICON_TMP" "$ICON"; ICON_TMP=""
ok 'files, launcher and app-menu entry installed'

# Add the launcher directory to the user's shell profile without touching the system PATH.
case "${SHELL:-}" in
    */zsh) PATH_FILE="$HOME/.zprofile" ;;
    */fish) PATH_FILE="" ;;
    *) PATH_FILE="$HOME/.bash_profile"; [ -f "$PATH_FILE" ] || PATH_FILE="$HOME/.profile" ;;
esac
if [ -n "$PATH_FILE" ] && ! grep -qF '# xutil PATH' "$PATH_FILE" 2>/dev/null; then
    printf '\n# xutil PATH\nexport PATH="%s:$PATH"  # xutil PATH\n' "$PREFIX/bin" >> "$PATH_FILE"
    PATH_ADDED=1
    ok "added $PREFIX/bin to $PATH_FILE"
fi

VERSION=$(head -1 "$here/VERSION" 2>/dev/null || printf '0.1.5')
cat > "$MANIFEST" <<MANIFEST
version=$VERSION
prefix=$PREFIX
launcher=$BIN
uninstaller=$UNINSTALL_BIN
desktop=$DESKTOP
icon=$ICON
pathfile=$PATH_FILE
pathadded=$PATH_ADDED
MANIFEST
chmod 644 "$MANIFEST"

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$PREFIX/share/applications" 2>/dev/null || true
fi

step 6 6 'Final verification...'
"$PY" "$APPDIR/xutil.py" --check >/dev/null || die 'The installed copy failed verification.'
ok 'installed copy verified'
say "Installed. Open X Utility from your app menu, or run: $BIN"
say "Uninstall any time with: $UNINSTALL_BIN"
case ":$PATH:" in *":$PREFIX/bin:"*) ;; *) [ "$PATH_ADDED" = 1 ] || say "New terminals will pick up $PREFIX/bin from $PATH_FILE." ;; esac
if [ "$RUN" = 1 ]; then say 'Launching X Utility...'; exec "$BIN" "$@"; fi
