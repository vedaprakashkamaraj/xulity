#!/bin/sh
# Package post-removal hook: drop directories left empty by the package manager.
find /usr/share/xutil -depth -type d -empty -delete 2>/dev/null || true
exit 0
