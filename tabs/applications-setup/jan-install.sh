#!/bin/sh -e
# Installs Jan (AppImage) from the official GitHub release into ~/.local.
# The AppImage is verified against the SHA-256 digest published by GitHub.
. ../common-script.sh

for c in curl sha256sum python3; do
    command_exists "$c" || { printf "%b\n" "${RED}$c is required${RC}"; exit 1; }
done
[ "$(uname -s)" = "Linux" ] || { printf "%b\n" "${RED}Linux only${RC}"; exit 1; }
case "$(uname -m)" in
    x86_64 | amd64) arch=amd64 ;;
    *) printf "%b\n" "${RED}Jan's Linux AppImage is x86_64 only; this CPU is $(uname -m).${RC}"; exit 1 ;;
esac

API="${JAN_API:-https://api.github.com/repos/janhq/jan/releases/latest}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

printf "%b\n" "${CYAN}Looking up the latest Jan release...${RC}"
curl -fsSL "$API" -o "$tmp/release.json"
python3 - "$tmp/release.json" "$arch" > "$tmp/info" <<'PY'
import json
import re
import sys

with open(sys.argv[1], encoding="utf-8") as fh:
    release = json.load(fh)
pattern = re.compile(r"^Jan_[0-9][0-9.]*_" + re.escape(sys.argv[2]) + r"\.AppImage$")
for asset in release.get("assets", []):
    if pattern.match(asset.get("name", "")):
        digest = asset.get("digest", "")
        if not digest.startswith("sha256:"):
            raise SystemExit("release has no SHA-256 digest for the AppImage")
        print(digest.split(":", 1)[1])
        print(asset["browser_download_url"])
        print(release.get("tag_name", ""))
        break
else:
    raise SystemExit("AppImage is missing from the latest release")
PY

expected=$(sed -n '1p' "$tmp/info")
url=$(sed -n '2p' "$tmp/info")
tag=$(sed -n '3p' "$tmp/info")
if [ -z "$expected" ] || [ -z "$url" ]; then
    printf "%b\n" "${RED}Could not read the official release metadata.${RC}"; exit 1
fi

file=$(basename "$url")
printf "%b\n" "${YELLOW}Downloading ${file} (${tag})...${RC}"
curl -fL --progress-bar "$url" -o "$tmp/$file"
actual=$(sha256sum "$tmp/$file" | awk '{print $1}')
if [ "$expected" != "$actual" ]; then
    printf "%b\n" "${RED}Checksum verification FAILED. Nothing was installed.${RC}"; exit 1
fi
printf "%b\n" "${GREEN}Checksum OK${RC}"

dest="$HOME/.local/share/jan"
bin="$HOME/.local/bin"
mkdir -p "$dest" "$bin"
install -m 755 "$tmp/$file" "$dest/Jan.AppImage"
cat > "$bin/jan" <<'WRAP'
#!/bin/sh
# Use extract-and-run when libfuse2 is missing.
if ! ldconfig -p 2>/dev/null | grep -q 'libfuse\.so\.2'; then export APPIMAGE_EXTRACT_AND_RUN=1; fi
exec "$HOME/.local/share/jan/Jan.AppImage" "$@"
WRAP
chmod 755 "$bin/jan"

printf "%b\n" "${GREEN}Installed. Start it with: jan${RC}"
case ":$PATH:" in
    *":$bin:"*) ;;
    *) printf "%b\n" "${YELLOW}Add $bin to your PATH, or run it as $bin/jan${RC}" ;;
esac
