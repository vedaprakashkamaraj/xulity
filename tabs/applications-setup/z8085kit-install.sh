#!/bin/sh -e
# Install Z8085 Kit (Intel 8085 toolkit) from source on Linux.
. ../common-script.sh
checkEnv

REPO="${Z8085KIT_REPO:-https://github.com/vedaprakashkamaraj/z8085kit.git}"
PREFIX="${Z8085KIT_PREFIX:-$HOME/.local}"

for c in git make; do
    command_exists "$c" || { printf "%b\n" "${RED}$c is required${RC}"; exit 1; }
done
if ! command_exists qmake6 && ! command_exists qmake; then
    printf "%b\n" "${YELLOW}qmake not found. Attempting to install Qt 6 build dependencies...${RC}"
    case "$PACKAGER" in
        apt-get) "$ESCALATION_TOOL" apt-get update; pkg_install qt6-base-dev qt6-declarative-dev qt6-tools-dev qmake6 ;;
        dnf)     pkg_install qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qttools-devel ;;
        pacman)  pkg_install qt6-base qt6-declarative qt6-tools ;;
        zypper)  pkg_install qt6-base-devel qt6-declarative-devel qt6-tools-devel ;;
        apk)     pkg_install qt6-qtbase-dev qt6-qtdeclarative-dev qt6-qttools-dev ;;
        *)       printf "%b\n" "${RED}Install Qt 6 (base, declarative, tools) and qmake6, then retry.${RC}"; exit 1 ;;
    esac
fi
QMAKE=$(command -v qmake6 || command -v qmake)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf "%b\n" "${CYAN}Cloning Z8085 Kit...${RC}"
git clone --depth 1 "$REPO" "$tmp/z8085kit"
cd "$tmp/z8085kit"

printf "%b\n" "${CYAN}Building...${RC}"
mkdir -p build
(cd build && "$QMAKE" ../z8085kit.pro PREFIX="$PREFIX" && make -j"$(nproc 2>/dev/null || echo 2)")

printf "%b\n" "${CYAN}Installing to ${PREFIX}...${RC}"
make -C build install

printf "%b\n" "${GREEN}Z8085 Kit installed. Launch with: z8085kit${RC}"
case ":$PATH:" in
    *":$PREFIX/bin:"*) ;;
    *) printf "%b\n" "${YELLOW}Add $PREFIX/bin to your PATH if needed.${RC}" ;;
esac
