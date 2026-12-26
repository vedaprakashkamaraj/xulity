#!/bin/sh
# Builds Linux packages from the existing source tree. Build-time tools only:
#   fpm               -> DEB and RPM (not needed at runtime)
#   appimagetool      -> AppImage (not needed at runtime)
#
# Usage:
#   OUT=packages APPIMAGE_BINARY=dist/xutil-Linux-app APPIMAGETOOL=./appimagetool ./packaging/build_packages.sh
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
out="${OUT:-$here/packages}"
version=$(head -1 "$here/VERSION" 2>/dev/null || printf '0.1.5')
appimage_binary="${APPIMAGE_BINARY:-}"
appimagetool="${APPIMAGETOOL:-}"
# Accept a relative tool path (e.g. ./appimagetool in CI) without relying on PATH.
if [ -n "$appimagetool" ] && ! command -v "$appimagetool" >/dev/null 2>&1 && [ -x "$appimagetool" ]; then
    appimagetool="$(pwd)/$appimagetool"
fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM
mkdir -p "$out"

say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

say "Staging Linux payload for X Utility $version"
stage="$tmp/payload"
mkdir -p "$stage/usr/share/xutil" "$stage/usr/bin" "$stage/usr/share/applications" "$stage/usr/share/icons/hicolor/256x256/apps"
cp -R "$here/xutil.py" "$here/xutil_icons.py" "$here/xutil_omarchy_icons.py" "$here/tabs" "$here/assets" "$stage/usr/share/xutil/"
find "$stage" -name '__pycache__' -prune -exec rm -rf {} + 2>/dev/null || true
find "$stage/usr/share/xutil/tabs" -name '*.sh' -exec chmod 755 {} +
cp "$here/assets/xutil.png" "$stage/usr/share/icons/hicolor/256x256/apps/xutil.png"
cat > "$stage/usr/bin/xutil" <<'LAUNCH'
#!/bin/sh
# xutil launcher: window when a display exists (or with --gui), terminal menu otherwise.
if [ $# -eq 0 ] && { [ -n "$DISPLAY" ] || [ -n "$WAYLAND_DISPLAY" ]; }; then set -- --gui; fi
exec /usr/bin/python3 /usr/share/xutil/xutil.py "$@"
LAUNCH
chmod 755 "$stage/usr/bin/xutil"
cat > "$stage/usr/share/applications/xutil.desktop" <<'ENTRY'
[Desktop Entry]
Type=Application
Name=X Utility
GenericName=System Setup Toolbox
Comment=Install apps and set up your system
Exec=/usr/bin/xutil --gui
Icon=xutil
Terminal=false
Categories=System;
Keywords=install;setup;apps;
StartupNotify=true
StartupWMClass=xutil
ENTRY
chmod 644 "$stage/usr/share/applications/xutil.desktop"

if command -v fpm >/dev/null 2>&1; then
    say 'Building DEB...'
    (cd "$out" && fpm -s dir -t deb -n xutil -v "$version" --iteration 1 \
        --description 'Cross-platform app and system setup toolbox' \
        --url 'https://github.com/vedaprakashkamaraj/xulity' --license MIT \
        --maintainer 'X Utility maintainers <noreply@github.com>' \
        --depends 'python3 (>= 3.11)' --depends 'python3-tk' \
        -C "$stage" --prefix / .) || die 'DEB build failed'

    say 'Building RPM...'
    (cd "$out" && fpm -s dir -t rpm -n xutil -v "$version" --iteration 1 \
        --description 'Cross-platform app and system setup toolbox' \
        --url 'https://github.com/vedaprakashkamaraj/xulity' --license MIT \
        --maintainer 'X Utility maintainers <noreply@github.com>' \
        --depends 'python3 >= 3.11' --depends 'python3-tkinter' \
        --after-remove "$here/packaging/cleanup.sh" \
        -C "$stage" --prefix / .) || die 'RPM build failed'
else
    say 'fpm is not installed; skipping DEB and RPM (build-only dependency).'
fi

if [ -n "$appimage_binary" ] && [ -n "$appimagetool" ] && [ -x "$appimagetool" ]; then
    say 'Building AppImage...'
    [ -f "$appimage_binary" ] || die "AppImage binary not found: $appimage_binary"
    appdir="$tmp/AppDir"
    mkdir -p "$appdir/usr/bin" "$appdir/usr/share/applications" "$appdir/usr/share/icons/hicolor/256x256/apps"
    cp "$appimage_binary" "$appdir/usr/bin/xutil"
    chmod 755 "$appdir/usr/bin/xutil"
    cp "$here/assets/xutil.png" "$appdir/usr/share/icons/hicolor/256x256/apps/xutil.png"
    cat > "$appdir/usr/share/applications/xutil.desktop" <<'ENTRY'
[Desktop Entry]
Type=Application
Name=X Utility
GenericName=System Setup Toolbox
Comment=Install apps and set up your system
Exec=xutil
Icon=xutil
Terminal=false
Categories=System;
StartupNotify=true
StartupWMClass=xutil
ENTRY
    cp "$here/assets/xutil.png" "$appdir/xutil.png"
    cp "$appdir/usr/share/applications/xutil.desktop" "$appdir/xutil.desktop"
    cat > "$appdir/AppRun" <<'APPRUN'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
export LD_LIBRARY_PATH="$HERE/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$HERE/usr/bin/xutil" "$@"
APPRUN
    chmod 755 "$appdir/AppRun"
    if "$appimagetool" --version >/dev/null 2>&1; then
        ARCH=x86_64 "$appimagetool" -n "$appdir" "$out/xutil-$version-x86_64.AppImage" || die 'AppImage build failed'
    else
        # AppImage runtime without libfuse2 (common on minimal CI images).
        ARCH=x86_64 "$appimagetool" --appimage-extract-and-run -n "$appdir" "$out/xutil-$version-x86_64.AppImage" || die 'AppImage build failed'
    fi
else
    say 'APPIMAGE_BINARY/APPIMAGETOOL not provided; skipping AppImage.'
fi

(cd "$out" && sha256sum xutil-* 2>/dev/null || true) > "$out/SHA256SUMS"
say "Packages are in $out"
ls -lh "$out"
