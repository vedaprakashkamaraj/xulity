#!/bin/sh -e
# Installs Ollama on Linux with the official release's install.sh.
# The installer is downloaded from GitHub and verified against the SHA-256
# digest published on the same release before it is run.
. ../common-script.sh

for c in curl sha256sum python3; do
    command_exists "$c" || { printf "%b\n" "${RED}$c is required${RC}"; exit 1; }
done
[ "$(uname -s)" = "Linux" ] || { printf "%b\n" "${RED}Linux only${RC}"; exit 1; }

API="${OLLAMA_API:-https://api.github.com/repos/ollama/ollama/releases/latest}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

printf "%b\n" "${CYAN}Looking up the latest Ollama release...${RC}"
curl -fsSL "$API" -o "$tmp/release.json"
python3 - "$tmp/release.json" > "$tmp/info" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as fh:
    release = json.load(fh)
for asset in release.get("assets", []):
    if asset.get("name") == "install.sh":
        digest = asset.get("digest", "")
        if not digest.startswith("sha256:"):
            raise SystemExit("release has no SHA-256 digest for install.sh")
        print(digest.split(":", 1)[1])
        print(asset["browser_download_url"])
        break
else:
    raise SystemExit("install.sh is missing from the latest release")
PY

expected=$(sed -n '1p' "$tmp/info")
url=$(sed -n '2p' "$tmp/info")
if [ -z "$expected" ] || [ -z "$url" ]; then
    printf "%b\n" "${RED}Could not read the official installer metadata.${RC}"; exit 1
fi

printf "%b\n" "${YELLOW}Downloading the official Ollama installer...${RC}"
curl -fL --progress-bar "$url" -o "$tmp/install.sh"
actual=$(sha256sum "$tmp/install.sh" | awk '{print $1}')
if [ "$expected" != "$actual" ]; then
    printf "%b\n" "${RED}Checksum verification FAILED. Nothing was installed.${RC}"; exit 1
fi
printf "%b\n" "${GREEN}Checksum OK${RC}"

chmod 755 "$tmp/install.sh"
printf "%b\n" "${CYAN}Running the Ollama installer (it may ask for sudo)...${RC}"
sh "$tmp/install.sh"
printf "%b\n" "${GREEN}Done. Start Ollama with 'ollama run llama3.2' or the desktop app.${RC}"
