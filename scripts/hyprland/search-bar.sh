#!/bin/bash
# Super+Space, Super+C and Super+. : toggle the search bar on a section.
#
# Unlike the cards it stays running, hidden, between visits (resident.sh, from
# autostart.lua): what is typed right after the shortcut must land in it, and a
# cold start takes long enough for the first letters to reach the window
# underneath. One that is not running is started here, and without Quickshell
# the Rofi menus still open.
set -euo pipefail
section=${1:-all}
case "$section" in
    all | apps | windows | files | clipboard | emoji | actions) ;;
    *) echo "Usage: search-bar.sh [apps|windows|files|clipboard|emoji|actions]" >&2; exit 2 ;;
esac

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
toggle() { qs -p "$config_dir/quickshell/resident/shell.qml" ipc call search toggle "$section" >/dev/null 2>&1; }

# The usual path, before anything that costs time.
if toggle; then exit 0; fi
if bash "$(dirname "${BASH_SOURCE[0]}")/resident.sh" && toggle; then exit 0; fi
command -v rofi >/dev/null 2>&1 || exit 1
case "$section" in
    clipboard) exec "$config_dir/rofi/clipboard.sh" ;;
    emoji) exec rofi -modi emoji -show emoji ;;
    *) exec "$config_dir/rofi/launcher.sh" ;;
esac
