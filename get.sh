#!/bin/sh
# One-line install for Linux and macOS:
#   curl -fsSL https://raw.githubusercontent.com/vedaprakashkamaraj/xulity/main/get.sh | sh
# Downloads the source into a temporary folder and runs install.sh --run.
# Override XUTIL_REPO / XUTIL_BRANCH to use a fork or another branch.
set -eu

REPO="${XUTIL_REPO:-vedaprakashkamaraj/xulity}"
BRANCH="${XUTIL_BRANCH:-main}"

case "$REPO" in
    *[!A-Za-z0-9_./-]*|*/*/*|/*|*/) printf 'error: invalid XUTIL_REPO value: %s\n' "$REPO" >&2; exit 2 ;;
esac
case "$BRANCH" in
    *[!A-Za-z0-9_./-]*) printf 'error: invalid XUTIL_BRANCH value: %s\n' "$BRANCH" >&2; exit 2 ;;
esac

for cmd in curl tar; do
    command -v "$cmd" >/dev/null 2>&1 || { printf 'error: %s is required.\n' "$cmd" >&2; exit 1; }
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM
printf '==> Downloading X Utility from %s (%s)...\n' "$REPO" "$BRANCH"
curl -fsSL "https://codeload.github.com/$REPO/tar.gz/refs/heads/$BRANCH" | tar -xz -C "$tmp" --strip-components=1

printf '==> Installing X Utility...\n'
# stdin is the pipe when this script is downloaded; give the installer a real terminal.
if [ -r /dev/tty ]; then
    sh "$tmp/install.sh" --run "$@" </dev/tty
else
    sh "$tmp/install.sh" --run "$@"
fi
