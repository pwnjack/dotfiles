#!/bin/bash
#
# lock.sh with the Quickshell lock screen switched on: whatever that one does,
# hyprlock takes over unless it says "unlocked" and the session agrees. The
# compositor, both lock screens and pgrep are stubs that share a state
# directory: `locked` (the session is), `new` and `hyprlock` (who is running).
#
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$TEST_DIR/../.." && pwd)"
# shellcheck source=scripts/lib/assert.sh
. "$ROOT/scripts/lib/assert.sh"
TMP="$(mktemp -d)"
trap 'pkill -KILL -P $$ 2>/dev/null; rm -rf "$TMP"' EXIT

cfg="$TMP/config" S="$TMP/state"
export S XDG_CONFIG_HOME="$cfg" XDG_CACHE_HOME="$TMP/cache" XDG_RUNTIME_DIR="$TMP/run" HOME="$TMP/home" PATH="$TMP/bin:$PATH"
mkdir -p "$TMP/bin" "$S" "$XDG_RUNTIME_DIR" "$HOME" "$cfg/options" "$cfg/scripts/lib" "$cfg/scripts/capture" "$cfg/scripts/desktop-clock" "$cfg/quickshell/lock"
cp "$ROOT/scripts/lib/options.sh" "$cfg/scripts/lib/"
touch "$cfg/quickshell/lock/shell.qml"
stub() { cat > "$1"; chmod +x "$1"; }

# The new screen. MODE is what goes wrong.
stub "$TMP/bin/qs" <<'STUB'
#!/bin/bash
if [ "$3" = ipc ]; then
    echo 'a warning of its own'
    if [ -e "$S/hung" ]; then sleep 0.2; exit; fi
    [ -e "$S/new" ] && [ -e "$S/locked" ] && echo locked
    exit 0
fi
env | grep '^LOCK_' | sort > "$S/env"
ls "/proc/$$/fd" > "$S/fds"
echo $$ > "$S/new"; echo new >> "$S/order"
trap 'rm -f "$S/new"' EXIT
case "$MODE" in
    unlocks) touch "$S/locked"; sleep 0.4; rm "$S/locked"; exit 10 ;;
    broken) exit 255 ;;
    quits-early) touch "$S/locked"; sleep 0.1; exit 0 ;;
    crashes) touch "$S/locked"; sleep 0.2; kill -SEGV $$ ;;
    lies) touch "$S/locked"; sleep 0.1; exit 10 ;;
    late) exec sleep 20 ;;
    hangs) touch "$S/locked"; sleep 0.3; touch "$S/hung"; exec sleep 20 ;;
esac
STUB
stub "$TMP/bin/hyprlock" <<'STUB'
#!/bin/bash
echo "hyprlock $*" | sed 's/ $//' >> "$S/order"
if [ -n "${REFUSED:-}" ] && [ ! -e "$S/refused" ]; then touch "$S/refused"; exit 1; fi
touch "$S/hyprlock" "$S/locked"; sleep 0.2; rm -f "$S/hyprlock" "$S/locked"
STUB
stub "$TMP/bin/hyprctl" <<'STUB'
#!/bin/bash
case "$*" in
    *locked) if [ -e "$S/locked" ]; then echo '{ "locked": true }'; else echo '{ "locked": false }'; fi ;;
    eval*'xray = false'*) [ "$(cat "$S/deaf" 2>/dev/null)" ] && { : > "$S/deaf"; exit 1; } ;;&
    eval*) echo "$2" | sed 's/.*misc = { \(.*\) } })/\1/' >> "$S/eval"; echo ok ;;
esac
STUB
stub "$TMP/bin/pgrep" <<'STUB'
#!/bin/bash
case "$*" in *' -p '*) f=new ;; *hyprlock) f=hyprlock ;; esac
[ -e "$S/$f" ] && { [ "$f" = hyprlock ] || kill -0 "$(cat "$S/new")" 2>/dev/null; }
STUB
printf '#!/bin/bash\necho "$1" >> "$S/toast"; echo "$*" >> "$S/toast"\n' | stub "$TMP/bin/notify-send"
printf '#!/bin/bash\necho stop >> "$S/record"\n' | stub "$cfg/scripts/capture/record.sh"
printf '#!/bin/bash\necho "$1" >> "$S/clock"\n' | stub "$cfg/scripts/desktop-clock/desktop-clock.sh"

# Only the screen that never comes meets the deadline: a busy machine can take its time over the others.
lock() { local ms=10000; [ "$1" != late ] || ms=600; MODE=$1 LOCK_DEADLINE_MS=$ms LOCK_WATCH_SECONDS=0.1 timeout 60 bash "$TEST_DIR/lock.sh" "${@:2}" 2>/dev/null; }
reset() { rm -rf "${S:?}"/*; }
order() { tr '\n' ' ' < "$S/order"; }
echo enabled > "$cfg/options/quickshell-lock"

reset; lock unlocks; rc=$?
assert_eq "$rc:$(order)" "0:new " "unlocked by the new screen: hyprlock is not needed"
assert_absent "$S/toast" "...and nothing is reported"
wait_for test -s "$S/record"; check "a recording is saved"
assert_eq "$(tr '\n' ';' < "$S/eval")" "allow_session_lock_restore = true;session_lock_xray = true;session_lock_xray = false;" "the backup may take over, and the see-through is over at the end"
! grep -qx 9 "$S/fds"; check "the new screen does not inherit the lock"

for mode in broken quits-early crashes lies late hangs; do
    reset; lock "$mode"
    assert_eq "$(order)" "new hyprlock " "$mode: hyprlock takes over"
    assert_absent "$S/locked" "...and unlocks"
    assert_eq "$(tail -n 1 "$S/eval")" "session_lock_xray = false" "...over an opaque screen"
    assert_contains "$(cat "$S/toast")" "backup lock screen" "...and says so afterwards"
    assert_eq "$(cat "$S/clock")" "show" "...and the desktop clock is back"
done

reset; REFUSED=1 lock crashes
assert_eq "$(order)" "new hyprlock hyprlock " "a hyprlock that comes too early tries again"

reset; lock unlocks --grace 5 --at-once
assert_eq "$(grep -E 'GRACE|ONCE|THROUGH' "$S/env" | tr '\n' ' ')" "LOCK_AT_ONCE=1 LOCK_GRACE=5 LOCK_THROUGH= " "before sleep nothing of the desktop shows; the grace is passed on"
assert_not_contains "$(cat "$S/eval")" "xray = true" "...not even for a moment"

# Hyprland too busy to hear that the see-through is over: said again.
reset; echo 1 > "$S/deaf"; lock unlocks
wait_for grep -q "xray = false" "$S/eval"
assert_eq "$(tail -n 1 "$S/eval")" "session_lock_xray = false" "a missed call to end the see-through is repeated"

# Two callers, and what --status says meanwhile.
reset; touch "$S/hold"
sed -i 's/sleep 0.4; rm/while [ -e "$S\/hold" ]; do sleep 0.05; done; rm/' "$TMP/bin/qs"
lock unlocks & first=$!
wait_for test -e "$S/locked"
lock unlocks; assert_eq "$(order)" "new " "a second caller starts nothing"
bash "$TEST_DIR/lock.sh" --status; assert_eq "$?" 0 "--status: locked"
rm "$S/hold"; wait "$first"
bash "$TEST_DIR/lock.sh" --status; assert_eq "$?" 1 "--status: not locked"

# Switched off, or without its files: hyprlock as before.
echo disabled > "$cfg/options/quickshell-lock"
reset; lock unlocks --grace 5 --at-once
assert_eq "$(order)" "hyprlock --grace 5 " "switched off: hyprlock, with the arguments it knows"
echo enabled > "$cfg/options/quickshell-lock"; rm "$cfg/quickshell/lock/shell.qml"
reset; lock unlocks
assert_eq "$(order)" "hyprlock " "without the new screen's files: hyprlock"

test_summary lock-screen
