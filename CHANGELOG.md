# Changelog

All notable changes to X Utility are documented here. The format is based on Keep a Changelog, and versions follow semantic versioning where practical.

## [Unreleased]

## [0.1.5] - 2026-12-26

### Added

- Omarchy-style icon option for the window app and the app-menu / shortcut icon: 16×16 pixel icons tinted from the active Omarchy theme palette (or the matching xutil theme on other desktops), with exact Omarchy arcade art for 17 apps. Toggle with `o`, the new sidebar row, or `--gui-icons classic|omarchy`; remembered in `~/.config/xutil/gui.json`. Default is Omarchy on Omarchy desktops and Classic everywhere else; `--app-icon PATH` writes the matching launcher PNG.

## [0.1.4] - 2026-12-15

### Added

- New **XUtilitySetup.exe** for Windows: download, double-click, and X Utility installs itself, creates Start Menu/desktop shortcuts and opens. It carries the self-contained app, so Python is not needed; Add/Remove Programs and `XUtilitySetup.exe --uninstall` remove it.
- New **Windows 10/11 Tweaks** category in Applications Setup: Winaero Tweaker, Open-Shell, Windhawk, 7+ Taskbar Tweaker, ExplorerPatcher, ViVeTool and Win11Debloat. The Win11Debloat task downloads the official GitHub release and verifies its SHA-256 checksum before opening the wizard.
- New **AI Tools** category in Applications Setup: Ollama, LM Studio, Jan, Claude Code, Claude, ChatGPT and Cursor. Linux installs use verified official downloads where package names are unreliable; macOS uses Homebrew and Windows uses winget.

## [0.1.3] - 2026-12-10

### Added

- New **Email** category with open-source clients across platforms: Thunderbird, Betterbird, Mailspring, NeoMutt and Evolution.
- Cross-platform open-source apps in Applications Setup: Signal and Element (Communication); Shotcut, MuseScore, Scribus, darktable, FreeCAD and QGIS (Open Source Apps); Bitwarden, Nextcloud, Joplin, Logseq, Syncthing, Transmission, Cryptomator, Calibre and Anki (Utilities); ONLYOFFICE Desktop Editors (Office & Productivity).

### Changed

- GUI: real brand tiles for the new apps (Signal, Element, Bitwarden, Joplin, Logseq, Nextcloud, Syncthing, Transmission, Anki, ONLYOFFICE, FreeCAD, QGIS) and a dedicated mail icon for the Email category.

## [0.1.2] - 2026-12-02

### Added

- Z8085 Kit installer in Applications Setup (Linux): clones, builds, and installs the Intel 8085 toolkit to `~/.local`.

### Fixed

- GUI icon tiles no longer render blank: pixel sizes that have no generated variant now fall back to the closest available icon size.

## [0.1.1] - 2026-11-29

### Added

- One-line PowerShell and shell installers with real repository URLs, dependency checks, progress messages, app-menu entries and manifest-based uninstall.
- DEB, RPM and AppImage release packages built from the embedded single-file catalog, with a single published `SHA256SUMS`.
- Automated install/uninstall regression checks for Linux and a simulated Windows environment.

### Changed

- Linux installer now validates the catalog before installing, is idempotent, and ships a `xutil-uninstall` command.
- Windows installer now finds or installs Python with tkinter, creates Start Menu/desktop/Uninstall shortcuts, manages the user PATH, and rolls back on failure.
- Download page recommends the right Linux package format and shows the one-line install command for the detected platform.
- GUI uses a compact Aether default theme, interface typography and a detail panel that folds away on narrow windows.
- Documentation and release instructions now match the published artifacts.

## [0.1.0] - 2026-11-25

### Added

- Cross-platform terminal catalog and graphical window.
- Windows, Linux and macOS task catalogs with precondition filtering.
- Config file support, dry-run and non-interactive commands.
- Single-file build that embeds the catalog and icons.
- Official website with release-aware downloads for Windows, Linux and macOS.
- MIT license, contribution guide, security policy and roadmap.

### Changed

- Removed upstream attribution and analysis references; documentation now describes X Utility on its own terms.
- Refined GUI status text, search hints and theme presentation.

## [0.1.0-dev]

- Initial development snapshot. No stable public installer has been published yet.
