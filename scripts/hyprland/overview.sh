#!/bin/bash
# The workspace overview. Super+Tab opens it when it is held (keybinds.lua).
#   overview.sh [tab|back|toggle]  open it; after tab and back Escape
#                              returns to the window Super+Tab stepped away
#                              from, and in an open one they step on
#   overview.sh status         how the last opening went, as JSON
#   overview.sh --warm         start it hidden, at login
# It stays running like the search bar: a cold start would show before it moves.
set -euo pipefail
request=${1:-toggle}
case "$request" in
    tab | back | toggle | status | --warm) ;;
    *) echo "Usage: overview.sh [tab|back|toggle|status|--warm]" >&2; exit 2 ;;
esac

entry="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/overview/shell.qml"
case "$request" in
    status) exec qs -p "$entry" ipc call overview status ;;
    tab | back | toggle) if qs -p "$entry" ipc call overview open "$request" >/dev/null 2>&1; then exit 0; fi ;;
esac

# shellcheck source=scripts/lib/qs-launch.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/qs-launch.sh"
qs_launch overview overview Overview 'the overview'
if ! qs_ipc ping >/dev/null 2>&1; then qs_start; fi
[[ $request == --warm ]] || qs_ipc open "$request" >/dev/null
