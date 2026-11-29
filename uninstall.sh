#!/bin/sh
# Convenience wrapper for the documented uninstall command.
exec "$(dirname "$0")/install.sh" --uninstall "$@"
