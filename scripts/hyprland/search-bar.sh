#!/bin/bash
# Super+Space, Super+C and Super+. : toggle the search bar on a section.
#
# Unlike the cards it stays running, hidden, between visits (autostart.lua
# starts it with --warm): what is typed right after the shortcut must land in
# it, and a cold start takes long enough for the first letters to reach the
# window underneath. One that is not running is started here, and without
# Quickshell the Rofi menus still open.
set -euo pipefail
section=${1:-all}
case "$section" in
    all | apps | windows | files | clipboard | emoji | actions | --warm) ;;
    *) echo "Usage: search-bar.sh [apps|windows|files|clipboard|emoji|actions|--warm]" >&2; exit 2 ;;
esac

# The usual path, before anything that costs time.
entry="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/search/shell.qml"
if [[ $section != --warm ]] && qs -p "$entry" ipc call search toggle "$section" >/dev/null 2>&1; then exit 0; fi

# shellcheck source=scripts/lib/qs-launch.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/qs-launch.sh"

start() (
    qs_launch search search Search 'the search bar'
    # Another press may have started it while this one waited for the lock.
    if [[ $section == --warm ]]; then
        if qs_ipc ping >/dev/null 2>&1; then return 0; fi
    elif qs_ipc toggle "$section" >/dev/null 2>&1; then
        return 0
    fi
    mkdir -p "${XDG_STATE_HOME:-$HOME/.local/state}/search-bar"
    [[ $section == --warm ]] || export SEARCH_SECTION=$section
    qs_start
)
if start; then exit 0; fi
[[ $section != --warm ]] && command -v rofi >/dev/null 2>&1 || exit 1
case "$section" in
    clipboard) exec "$config_dir/rofi/clipboard.sh" ;;
    emoji) exec rofi -modi emoji -show emoji ;;
    *) exec "$config_dir/rofi/launcher.sh" ;;
esac
