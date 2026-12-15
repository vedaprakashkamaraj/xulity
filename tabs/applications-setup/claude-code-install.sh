#!/bin/sh -e
# Installs the Claude Code CLI on Linux from Anthropic's signed release
# manifests. Verifies the manifest signature when gpg is available and always
# verifies the binary's published SHA-256 before installing it into ~/.local.
. ../common-script.sh

for c in curl sha256sum python3; do
    command_exists "$c" || { printf "%b\n" "${RED}$c is required${RC}"; exit 1; }
done
[ "$(uname -s)" = "Linux" ] || { printf "%b\n" "${RED}Linux only${RC}"; exit 1; }

case "$(uname -m)" in
    x86_64 | amd64) arch=x64 ;;
    aarch64 | arm64) arch=arm64 ;;
    *) printf "%b\n" "${RED}Unsupported CPU: $(uname -m)${RC}"; exit 1 ;;
esac
if [ -f /lib/libc.musl-x86_64.so.1 ] || [ -f /lib/libc.musl-aarch64.so.1 ] || ldd /bin/ls 2>&1 | grep -q musl; then
    platform="linux-$arch-musl"
else
    platform="linux-$arch"
fi

base="${CLAUDE_CODE_BASE:-https://downloads.claude.ai/claude-code-releases}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

printf "%b\n" "${CYAN}Looking up the latest Claude Code release...${RC}"
version=$(curl -fsSL "$base/latest")
case "$version" in
    [0-9]*.[0-9]*.[0-9]*) ;;
    *) printf "%b\n" "${RED}Unexpected version from the release service: ${version}${RC}"; exit 1 ;;
esac
printf "%b\n" "${CYAN}Release ${version}, platform ${platform}${RC}"
curl -fsSL "$base/$version/manifest.json" -o "$tmp/manifest.json"

if command_exists gpg; then
    printf "%b\n" "${CYAN}Verifying the signed release manifest...${RC}"
    mkdir -m 700 "$tmp/gnupg"
    GNUPGHOME="$tmp/gnupg"; export GNUPGHOME
    curl -fsSL https://downloads.claude.ai/keys/claude-code.asc -o "$tmp/key.asc"
    gpg --batch --import "$tmp/key.asc" >/dev/null 2>&1 || { printf "%b\n" "${RED}Could not import Anthropic's release key.${RC}"; exit 1; }
    fp=$(gpg --batch --with-colons --fingerprint security@anthropic.com 2>/dev/null | awk -F: '$1=="fpr" {print $10; exit}' | tr -d ' ')
    [ "$fp" = "31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE" ] || { printf "%b\n" "${RED}Release key fingerprint did not match.${RC}"; exit 1; }
    curl -fsSL "$base/$version/manifest.json.sig" -o "$tmp/manifest.json.sig"
    gpg --batch --verify "$tmp/manifest.json.sig" "$tmp/manifest.json" >/dev/null 2>&1 || { printf "%b\n" "${RED}Manifest signature verification FAILED.${RC}"; exit 1; }
    printf "%b\n" "${GREEN}Manifest signature OK${RC}"
else
    printf "%b\n" "${YELLOW}gpg is not installed; using the HTTPS manifest checksum only.${RC}"
fi

expected=$(python3 - "$tmp/manifest.json" "$platform" <<'PY'
import json
import re
import sys

with open(sys.argv[1], encoding="utf-8") as fh:
    manifest = json.load(fh)
value = manifest.get("platforms", {}).get(sys.argv[2], {}).get("checksum", "")
if not re.fullmatch(r"[a-f0-9]{64}", value):
    raise SystemExit("platform is missing from the release manifest")
print(value)
PY
)

printf "%b\n" "${YELLOW}Downloading the Claude Code binary...${RC}"
curl -fL --progress-bar "$base/$version/$platform/claude" -o "$tmp/claude"
actual=$(sha256sum "$tmp/claude" | awk '{print $1}')
if [ "$expected" != "$actual" ]; then
    printf "%b\n" "${RED}Checksum verification FAILED. Nothing was installed.${RC}"; exit 1
fi
printf "%b\n" "${GREEN}Checksum OK${RC}"

chmod 755 "$tmp/claude"
dest="$HOME/.local/share/claude-code/versions/$version"
bin="$HOME/.local/bin"
mkdir -p "$dest" "$bin"
install -m 755 "$tmp/claude" "$dest/claude"
ln -sf "$dest/claude" "$bin/claude"
printf "%b\n" "${GREEN}Installed. Open a new terminal and run: claude${RC}"
case ":$PATH:" in
    *":$bin:"*) ;;
    *) printf "%b\n" "${YELLOW}Add $bin to your PATH, or run it as $bin/claude${RC}" ;;
esac
