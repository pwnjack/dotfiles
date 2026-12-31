#!/bin/bash
# The workspace overview. Super+Tab opens it when it is held (keybinds.lua).
#   overview.sh [tab|back|toggle]  open it; after tab and back Escape
#                              returns to the window Super+Tab stepped away
#                              from, and in an open one they step on
#   overview.sh status         how the last opening went, as JSON
# It waits hidden in the process resident.sh keeps: a cold start would show
# before it moves.
set -euo pipefail
request=${1:-toggle}
case "$request" in
    tab | back | toggle | status) ;;
    *) echo "Usage: overview.sh [tab|back|toggle|status]" >&2; exit 2 ;;
esac

entry="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/resident/shell.qml"
[[ $request != status ]] || exec qs -p "$entry" ipc call overview status
if qs -p "$entry" ipc call overview open "$request" >/dev/null 2>&1; then exit 0; fi

bash "$(dirname "${BASH_SOURCE[0]}")/resident.sh"
qs -p "$entry" ipc call overview open "$request" >/dev/null
