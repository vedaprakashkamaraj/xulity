#!/bin/sh -e
# Installs LM Studio (AppImage) from the official latest-release download into
# ~/.local. Verifies the SHA-512 checksum published beside the installer.
. ../common-script.sh

for c in curl sha512sum; do
    command_exists "$c" || { printf "%b\n" "${RED}$c is required${RC}"; exit 1; }
done
[ "$(uname -s)" = "Linux" ] || { printf "%b\n" "${RED}Linux only${RC}"; exit 1; }
case "$(uname -m)" in
    x86_64 | amd64) arch=x64 ;;
    aarch64 | arm64) arch=arm64 ;;
    *) printf "%b\n" "${RED}Unsupported CPU: $(uname -m)${RC}"; exit 1 ;;
esac

base="${LMSTUDIO_BASE:-https://lmstudio.ai/download/latest/linux/$arch?format=AppImage}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

printf "%b\n" "${CYAN}Fetching the official LM Studio AppImage for $arch...${RC}"
final=$(curl -fL --progress-bar -o "$tmp/LM-Studio.AppImage" -w '%{url_effective}' "$base")
[ -n "$final" ] || { printf "%b\n" "${RED}Could not resolve the download URL.${RC}"; exit 1; }
printf "%b\n" "${CYAN}Verifying against the publisher's checksum...${RC}"
curl -fsSL "$final.sha512" -o "$tmp/checksum.sha512"
expected=$(tr -d ' \r\n\t' < "$tmp/checksum.sha512" | awk '{print substr($0,1,128)}')
actual=$(sha512sum "$tmp/LM-Studio.AppImage" | awk '{print $1}')
if [ ${#expected} -ne 128 ] || [ "$expected" != "$actual" ]; then
    printf "%b\n" "${RED}Checksum verification FAILED. Nothing was installed.${RC}"; exit 1
fi
printf "%b\n" "${GREEN}Checksum OK${RC}"

dest="$HOME/.local/share/lmstudio"
bin="$HOME/.local/bin"
mkdir -p "$dest" "$bin"
install -m 755 "$tmp/LM-Studio.AppImage" "$dest/LM-Studio.AppImage"
cat > "$bin/lm-studio" <<'WRAP'
#!/bin/sh
# Use extract-and-run when libfuse2 is missing (common on new Fedora/Ubuntu installs).
if ! ldconfig -p 2>/dev/null | grep -q 'libfuse\.so\.2'; then export APPIMAGE_EXTRACT_AND_RUN=1; fi
exec "$HOME/.local/share/lmstudio/LM-Studio.AppImage" "$@"
WRAP
chmod 755 "$bin/lm-studio"

printf "%b\n" "${GREEN}Installed. Start it with: lm-studio${RC}"
case ":$PATH:" in
    *":$bin:"*) ;;
    *) printf "%b\n" "${YELLOW}Add $bin to your PATH, or run it as $bin/lm-studio${RC}" ;;
esac
printf "%b\n" "${YELLOW}LM Studio is free for local use; check its terms before commercial deployment.${RC}"
