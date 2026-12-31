#!/bin/bash
#
# Tests for rofi/powermenu.sh's Suspend: the session must be locked before the
# machine sleeps, by hypridle when it runs and by the menu itself when it does
# not. Every session command is a stub; nothing locks or sleeps.
#
set -uo pipefail
TEST_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$TEST_DIR/../scripts/lib/assert.sh"
TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/home/.config/scripts/hyprland"
export LOG="$TMP/log" RUNNING="$TMP/running"

stub() { printf '#!/bin/bash\n%s\n' "$2" > "$1"; chmod +x "$1"; }
stub "$TMP/bin/rofi" 'cat >/dev/null; echo 1'
stub "$TMP/bin/uptime" 'echo up 1 minute'
stub "$TMP/bin/sleep" ':'
stub "$TMP/bin/systemctl" 'echo "systemctl $*" >> "$LOG"'
# The name is the last argument; a running program is a file named after it.
stub "$TMP/bin/pgrep" '[ -e "$RUNNING/${*: -1}" ]'
stub "$TMP/bin/setsid" 'shift; "$@"'

# suspend_with <hyprlock starts: yes|no> [running program...]
suspend_with() {
    local starts=$1 program
    shift
    rm -rf -- "$RUNNING" "$LOG"
    mkdir -p "$RUNNING"
    for program; do : > "$RUNNING/$program"; done
    stub "$TMP/home/.config/scripts/hyprland/lock.sh" \
        "[ \"\$1\" != --status ] || { [ -e \"\$RUNNING/hyprlock\" ]; exit; }; echo lock >> \"\$LOG\"; [ $starts = no ] || : > \"\$RUNNING/hyprlock\""
    HOME="$TMP/home" USER=fixture PATH="$TMP/bin:$PATH" timeout 20 bash "$TEST_DIR/powermenu.sh"
}

suspend_with yes hypridle
assert_eq "$(cat "$LOG")" "systemctl suspend" "with hypridle running, suspend leaves the lock to it"
suspend_with yes
assert_eq "$(cat "$LOG")" $'lock\nsystemctl suspend' "without hypridle, the menu locks and then suspends"
suspend_with no
assert_eq "$(cat "$LOG")" $'lock\nsystemctl suspend' "a lock that never appears does not stop the suspend"

test_summary powermenu
