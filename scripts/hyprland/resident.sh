#!/bin/bash
# The one process that waits hidden for Super+Space and a held Super+Tab: the
# search bar and the workspace overview (quickshell/resident).
#   resident.sh         start it when it is not running (login, and
#                       search-bar.sh and overview.sh when nothing answered)
#   resident.sh renew   replace it by a fresh one unless something is open; it
#                       asks for this itself, a while after its last window
set -euo pipefail
case "${1:-}" in
    '' | renew) ;;
    *) echo "Usage: resident.sh [renew]" >&2; exit 2 ;;
esac
# shellcheck source=scripts/lib/qs-launch.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/qs-launch.sh"
qs_launch resident resident Search 'the search bar and overview'

if [[ ${1:-} == renew ]]; then
    state=$(qs_ask state 2>/dev/null) || state=
    [[ $state == *idle* ]] || exit 0
    [[ $state != *stills* ]] || export OVERVIEW_STILLS=1
    qs -p "$qs_entry" kill >/dev/null 2>&1 9>&- || exit 0
    # A press from here on waits for the lock, and then finds the new one.
    for ((i = 0; i < 40; i++)); do
        qs_ask ping >/dev/null 2>&1 || break
        sleep 0.05
    done
elif qs_ipc ping >/dev/null 2>&1; then
    exit 0
fi
mkdir -p "${XDG_STATE_HOME:-$HOME/.local/state}/search-bar"
qs_lean
qs_start
