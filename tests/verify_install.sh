#!/bin/sh
# Lightweight install/uninstall regression check. No external test framework.
#   sh tests/verify_install.sh
# Exercises the per-user installer in an isolated HOME/PREFIX and checks the
# catalog, launchers, app-menu entry, manifest, PATH cleanup and idempotency.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM
pass() { printf 'PASS %s\n' "$*"; }
fail() { printf 'FAIL %s\n' "$*" >&2; exit 1; }
assert_file() { [ -f "$1" ] || fail "missing file: $1"; pass "file $1"; }
assert_absent() { [ ! -e "$1" ] || fail "unexpected path: $1"; pass "absent $1"; }

cd "$root"
python3 -m py_compile xutil.py gui_entry.py build-onefile.py packaging/windows_setup.py xutil_omarchy_icons.py tools/make_omarchy_icons.py
python3 xutil.py --check >/dev/null
python3 dist/xutil.py --check >/dev/null
pass 'Python syntax and both catalogs'

# Every pixel size used by the GUI must map to a generated icon variant;
# otherwise tiles render as empty squares.
python3 - <<'PY'
import re
import sys
from pathlib import Path
sys.path.insert(0, '.')
from xutil_icons import ICONS
src = Path('xutil.py').read_text(encoding='utf-8')
sizes = set()
for pattern in (r'\bicon\([^,\n]+,\s*(\d+)\s*\)',
                r'\btile\([^,\n]+,[^,\n]+,[^,\n]+,\s*(\d+)\s*,'):
    sizes.update(int(n) for n in re.findall(pattern, src))
def suffix(n):
    if n <= 16: return '.16'
    if n <= 22: return '.22'
    if n <= 32: return '.32'
    return ''
for n in sorted(sizes):
    s = suffix(n)
    if not any(k.endswith(s) for k in ICONS):
        raise SystemExit('no icon variant for size %d (%s)' % (n, s))
PY
pass 'GUI icon sizes resolve'

# Every classic icon key needs an Omarchy pixel grid, and the role palette must render.
python3 - <<'PY'
import sys
sys.path.insert(0, '.')
from xutil_icons import ICONS
from xutil_omarchy_icons import GRIDS, ROLES
from xutil import THEMES, DEFAULT_THEME, theme_icon_colors, omarchy_icon_roles, omarchy_icon_png
keys = {k.split('.')[0] for k in ICONS}
assert keys <= set(GRIDS), 'missing Omarchy grids: %s' % sorted(keys - set(GRIDS))
for grid in GRIDS.values():
    assert len(grid) == 16 and all(len(r) == 16 and set(r) <= set(ROLES) | {'.'} for r in grid)
roles = omarchy_icon_roles(theme_icon_colors(THEMES[DEFAULT_THEME]))
assert roles and set(ROLES.values()) <= set(roles), 'Omarchy role palette incomplete'
for key in ('logo', 'firefox', 'folder', 'check', 'playdark', 'windows'):
    png = omarchy_icon_png(GRIDS[key], 32, roles, ROLES)
    assert png[:8] == b'\x89PNG\r\n\x1a\n', 'bad PNG for %s' % key
PY
# The launcher icon follows the saved style (or --gui-icons override).
HOME="$tmp" XDG_CONFIG_HOME="$tmp/cfg" python3 xutil.py --app-icon "$tmp/icon-omarchy.png" --gui-icons omarchy
HOME="$tmp" XDG_CONFIG_HOME="$tmp/cfg" python3 xutil.py --app-icon "$tmp/icon-classic.png" --gui-icons classic
python3 - "$tmp" <<'PY'
from pathlib import Path
import sys
tmp = Path(sys.argv[1])
om = (tmp / 'icon-omarchy.png').read_bytes()
cl = (tmp / 'icon-classic.png').read_bytes()
assert om[:8] == cl[:8] == b'\x89PNG\r\n\x1a\n'
assert om != cl, 'Omarchy and classic launcher icons should differ'
assert len(om) < len(cl), 'Omarchy launcher icon should be the pixel-art PNG'
PY
pass 'Omarchy icon style renders'

for script in install.sh uninstall.sh get.sh packaging/build_packages.sh packaging/cleanup.sh; do
    sh -n "$script"
done
pass 'shell syntax'

if command -v pwsh >/dev/null 2>&1; then
    pwsh -NoProfile -Command '$ErrorActionPreference="Stop"; foreach ($f in @("install.ps1","get.ps1")) { $errs=$null; [System.Management.Automation.Language.Parser]::ParseFile($f,[ref]$null,[ref]$errs) | Out-Null; if ($errs.Count) { $errs | ForEach-Object { $_.ToString() }; exit 1 } }' || fail 'PowerShell parse check'
    pass 'PowerShell syntax'
else
    printf 'SKIP PowerShell parse check (pwsh unavailable)\n'
fi

home="$tmp/home"
prefix="$tmp/prefix"
mkdir -p "$home"
HOME="$home" PREFIX="$prefix" sh ./install.sh --no-deps >"$tmp/install.log"
assert_file "$prefix/bin/xutil"
assert_file "$prefix/bin/xutil-uninstall"
assert_file "$prefix/share/applications/xutil.desktop"
assert_file "$prefix/share/icons/hicolor/256x256/apps/xutil.png"
assert_file "$prefix/share/xutil/.xutil-install"
"$prefix/bin/xutil" --check >/dev/null
pass 'installed launcher runs the catalog check'
grep -q "Exec=$prefix/bin/xutil --gui" "$prefix/share/applications/xutil.desktop" || fail 'desktop Exec is wrong'
pass 'desktop launcher entry'
grep -q '# xutil PATH' "$home/.profile" || fail 'PATH entry was not added'
pass 'user PATH entry'

# Installing again must not duplicate the PATH entry or lose files.
HOME="$home" PREFIX="$prefix" sh ./install.sh --no-deps >"$tmp/reinstall.log"
[ "$(grep -c '# xutil PATH' "$home/.profile")" = 2 ] || fail 'PATH entry duplicated on reinstall'
pass 'reinstall is idempotent'

# A broken catalog must abort before anything is installed.
broken="$tmp/broken"
mkdir -p "$broken"
cp xutil.py xutil_icons.py xutil_omarchy_icons.py install.sh uninstall.sh VERSION "$broken/"
cp -R tabs assets "$broken/"
rm "$broken/tabs/tabs.toml"
if HOME="$tmp/broken-home" PREFIX="$tmp/broken-prefix" sh "$broken/install.sh" --no-deps >"$tmp/broken.log" 2>&1; then
    fail 'installer accepted a broken catalog'
fi
assert_absent "$tmp/broken-prefix/share/xutil"
pass 'broken catalog is rejected without installing'

HOME="$home" "$prefix/bin/xutil-uninstall" >"$tmp/uninstall.log"
assert_absent "$prefix/bin/xutil"
assert_absent "$prefix/bin/xutil-uninstall"
assert_absent "$prefix/share/applications/xutil.desktop"
assert_absent "$prefix/share/xutil"
[ "$(grep -c '# xutil PATH' "$home/.profile" || true)" = 0 ] || fail 'PATH entry survived uninstall'
pass 'uninstall removed all installed paths'

printf 'All install checks passed.\n'
