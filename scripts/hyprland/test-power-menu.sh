#!/bin/bash
# The power menu's launcher and session.sh. The menu toggles, and falls back to
# Rofi when Quickshell cannot show it. Suspend must lock before the machine
# sleeps: hypridle does when it runs, session.sh when it does not. What ends
# the session saves a recording first. Everything is a stub: nothing locks,
# sleeps or logs out.
set -uo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(cd -- "$here/../.." && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$root/scripts/lib/assert.sh"
for need in flock setsid; do command -v "$need" >/dev/null 2>&1 || { echo "skip: power menu ($need is not installed)"; exit 0; }; done
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/config/rofi" "$tmp/config/scripts/hyprland" "$tmp/config/scripts/capture"
ln -s "$root/scripts/lib" "$tmp/config/scripts/lib"
ln -s "$root/scripts/theming" "$tmp/config/scripts/theming"
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state" LOG="$tmp/log" RUNNING="$tmp/running"
mkdir -p "$RUNNING"

stub() { printf '#!/bin/bash\n%s\n' "$2" > "$1"; chmod +x "$1"; }
# qs answers IPC only while "running"; --no-duplicate makes it run unless broken,
# and that one lives until it is stopped, as the real one does.
stub "$tmp/bin/qs" 'shift 2
[[ $* == *ping ]] || echo "qs $* uptime=${POWER_UPTIME-} ask=${POWER_ASK-}" >> "$LOG"
case "$*" in
    ipc*) [ -e "$RUNNING/qs" ] ;;
    *) [ ! -e "$RUNNING/broken" ] || exit 1; : > "$RUNNING/qs"
        while [ -e "$RUNNING/qs" ]; do command -p sleep 0.05; done ;;
esac'
stub "$tmp/bin/uptime" 'echo up 1 minute'
stub "$tmp/bin/notify-send" 'echo notify >> "$LOG"'
stub "$tmp/bin/sleep" ':'
stub "$tmp/bin/systemctl" 'echo "systemctl $*" >> "$LOG"; [ ! -e "$RUNNING/refused" ]'
stub "$tmp/bin/hyprctl" 'echo "hyprctl $*" >> "$LOG"'
# The name is the last argument; a running program is a file named after it.
stub "$tmp/bin/pgrep" '[ -e "$RUNNING/${*: -1}" ]'
stub "$tmp/config/rofi/powermenu.sh" 'echo rofi-menu >> "$LOG"'
stub "$tmp/bin/rofi" ':'
stub "$tmp/config/scripts/capture/record.sh" 'echo "record $*" >> "$LOG"'
export PATH="$tmp/bin:$PATH"

menu() { : > "$LOG"; bash "$here/power-menu.sh" "$@" </dev/null 2>/dev/null; }
menu
assert_contains "$(cat "$LOG")" "--no-duplicate uptime=up 1 minute" "the first press starts it, with the uptime"
assert_not_contains "$(cat "$LOG")" "rofi-menu" "and not Rofi"
menu
assert_eq "$(grep -c . "$LOG")" 1 "a second press is one call"
assert_contains "$(cat "$LOG")" "ipc call power toggle" "which closes it"
rm "$RUNNING/qs"; while [ -e "/proc/$(<"$tmp/cache/power-menu/pid")" ]; do command -p sleep 0.05; done; menu logout
assert_contains "$(cat "$LOG")" "ask=logout" "Super+Shift+Q opens it on the question"
assert_not_contains "$(cat "$LOG")" "ipc call" "and one that has closed is not asked first"
menu reboot; assert_eq "$?" 2 "and no other word is taken"
rm "$RUNNING/qs"; : > "$RUNNING/broken"
menu
assert_contains "$(cat "$LOG")" "notify" "a broken one says so"
assert_eq "$(tail -1 "$LOG")" "rofi-menu" "and the Rofi menu opens"
# A PATH without qs: the machine running this may have the real one.
mkdir "$tmp/few"
for name in bash dirname flock mkdir rofi notify-send; do ln -s "$(command -v "$name")" "$tmp/few/$name"; done
: > "$LOG"; PATH="$tmp/few" bash "$here/power-menu.sh" </dev/null 2>/dev/null
assert_eq "$(tail -1 "$LOG")" "rofi-menu" "as it does without Quickshell"

session() { : > "$LOG"; timeout 20 bash "$here/session.sh" "$@" </dev/null 2>/dev/null; }
# suspend_with <the lock screen appears: yes|no> [running program...]
suspend_with() {
    local appears=$1 program
    shift
    rm -rf -- "$RUNNING"
    mkdir -p "$RUNNING"
    for program; do : > "$RUNNING/$program"; done
    stub "$tmp/config/scripts/hyprland/lock.sh" \
        "[ \"\${1-}\" != --status ] || { [ -e \"\$RUNNING/locked\" ]; exit; }; echo \"lock \$*\" >> \"\$LOG\"; [ $appears = no ] || : > \"\$RUNNING/locked\""
    session suspend
}
stub "$tmp/bin/setsid" 'shift; "$@"'
suspend_with yes hypridle
assert_eq "$(cat "$LOG")" "systemctl suspend" "with hypridle running, suspend leaves the lock to it"
suspend_with yes
assert_eq "$(cat "$LOG")" $'lock --at-once\nsystemctl suspend' "without hypridle, it locks and then suspends"
suspend_with no
assert_eq "$(cat "$LOG")" $'lock --at-once\nsystemctl suspend' "a lock that never appears does not stop the suspend"

session lock; assert_eq "$(cat "$LOG")" "lock " "lock takes the one lock path"
session reboot; assert_eq "$(cat "$LOG")" $'record stop\nsystemctl reboot' "restarting saves a recording first"
session poweroff; assert_eq "$(cat "$LOG")" $'record stop\nsystemctl poweroff' "so does shutting down"
session logout; assert_eq "$(cat "$LOG")" $'record stop\nhyprctl dispatch hl.dsp.exit()' "and logging out"
: > "$RUNNING/refused"; session poweroff; assert_eq "$?" 1 "a refused shutdown fails"
assert_contains "$(cat "$LOG")" "notify" "and says so"
session nonsense; assert_eq "$?" 2 "an unknown action is a usage error"
assert_eq "$(cat "$LOG")" "" "and does nothing"

test_summary power-menu
