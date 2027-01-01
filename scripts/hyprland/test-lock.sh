#!/bin/bash
#
# Tests for scripts/hyprland/lock.sh against the real record.sh and the
# capture fakes: hyprlock starts first and never waits for the recorder, a
# running recording is saved afterwards, and hyprlock is never started twice.
#
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$TEST_DIR/../.." && pwd)"
RECORD="$ROOT/scripts/capture/record.sh"
TMP="$(mktemp -d)"

# shellcheck source=scripts/lib/assert.sh
. "$ROOT/scripts/lib/assert.sh"

export FAKE_LOG="$TMP/log" CAPTURE_OPTIONS="$TMP/options"
export CAPTURE_STATE_DIR="$TMP/state" CAPTURE_VIDEOS="$TMP/videos"
export XDG_RUNTIME_DIR="$TMP/run"
# lock.sh finds record.sh under $XDG_CONFIG_HOME: this checkout's scripts, but
# never its options/, which are this machine's. With the Quickshell lock on there,
# the suite would start the real one and lock the session it runs in.
export XDG_CONFIG_HOME="$TMP/config"
mkdir -p "$XDG_CONFIG_HOME/options"
ln -s "$ROOT/scripts" "$XDG_CONFIG_HOME/scripts"
echo disabled > "$XDG_CONFIG_HOME/options/quickshell-lock"
export PATH="$ROOT/scripts/capture/fakes:$PATH"
mkdir -p "$FAKE_LOG" "$CAPTURE_OPTIONS" "$XDG_RUNTIME_DIR"
cleanup() {
    bash "$RECORD" stop >/dev/null 2>&1
    pkill -KILL -f "$ROOT/scripts/capture/fakes/gpu-screen-recorder" 2>/dev/null
    rm -rf "$TMP"
}
trap cleanup EXIT

reset_lock() { rm -f "$FAKE_LOG/hyprlock" "$FAKE_LOG/hyprlock.running"; }
saved_clip() { compgen -G "$CAPTURE_VIDEOS/*.mp4" >/dev/null && [ -s "$(compgen -G "$CAPTURE_VIDEOS/*.mp4" | head -1)" ]; }
saved_toast() { grep -q 'Recording saved' "$FAKE_LOG/notify" 2>/dev/null; }
idle() { ! bash "$RECORD" status >/dev/null; }

bash "$RECORD" start region 100x100+0+0
bash "$RECORD" status >/dev/null; check "fixture: a recording is running"

bash "$TEST_DIR/lock.sh"
assert_eq "$(cat "$FAKE_LOG/hyprlock")" "args=" "hyprlock starts once"
wait_for idle; check "no recording after locking"
wait_for saved_clip; check "the recording is saved after the lock"
wait_for saved_toast; check "the saved toast is shown"

bash "$TEST_DIR/lock.sh" --grace 30
assert_eq "$(wc -l < "$FAKE_LOG/hyprlock")" 1 "a running hyprlock is not started again"

reset_lock
bash "$TEST_DIR/lock.sh" --grace 30
assert_eq "$(cat "$FAKE_LOG/hyprlock")" "args=--grace 30" "arguments reach hyprlock"

# A recorder that ignores SIGINT must not delay the lock.
reset_lock
FAKE_GSR=hang bash "$RECORD" start region 100x100+0+0
CAPTURE_STOP_WAIT=6 bash "$TEST_DIR/lock.sh"
# Still recording: the lock did not wait for the recorder, however slow this machine is.
[ -s "$FAKE_LOG/hyprlock" ] && ! idle
check "a recorder that hangs does not delay the lock"
wait_for idle; check "the hung recorder is eventually killed"

# A missing record.sh must not prevent the lock.
reset_lock
mkdir -p "$TMP/empty"
XDG_CONFIG_HOME="$TMP/empty" bash "$TEST_DIR/lock.sh"
assert_eq "$(cat "$FAKE_LOG/hyprlock")" "args=" "hyprlock starts without record.sh"

# Two concurrent callers start one hyprlock. The fake must outlive lock.sh's
# 1 s flock wait, as a real hyprlock does: with a 1 s hold the lock could come
# free while the second caller still waited, after the fake had gone.
reset_lock
export FAKE_HYPRLOCK_HOLD=3
bash "$TEST_DIR/lock.sh" & p1=$!
bash "$TEST_DIR/lock.sh" & p2=$!
wait "$p1" "$p2"
assert_eq "$(wc -l < "$FAKE_LOG/hyprlock")" 1 "concurrent locks start one hyprlock"

# A lock file that cannot be opened must not prevent the lock.
reset_lock
mkdir -p "$TMP/run2/lock.sh.lock"
XDG_RUNTIME_DIR="$TMP/run2" bash "$TEST_DIR/lock.sh"
assert_eq "$(cat "$FAKE_LOG/hyprlock")" "args=" "hyprlock starts when the lock file cannot be opened"

# A lock held elsewhere, with no hyprlock running, does not hold the lock up.
reset_lock
unset FAKE_HYPRLOCK_HOLD
( exec 9>"$XDG_RUNTIME_DIR/lock.sh.lock"; flock 9; : > "$TMP/held"; exec sleep 60 ) & holder=$!
wait_for test -e "$TMP/held"
bash "$TEST_DIR/lock.sh"
# The holder is still there, so it was not waited for.
[ -s "$FAKE_LOG/hyprlock" ] && kill -0 "$holder"
check "a stuck lock file does not prevent the lock"
kill "$holder" 2>/dev/null; wait "$holder" 2>/dev/null

# The detached save must not inherit the lock descriptor.
reset_lock
mkdir -p "$TMP/stub/scripts/capture"
cat > "$TMP/stub/scripts/capture/record.sh" <<'STUB'
#!/bin/bash
ls /proc/$$/fd > "$FAKE_LOG/stub.fds"
STUB
chmod 755 "$TMP/stub/scripts/capture/record.sh"
XDG_CONFIG_HOME="$TMP/stub" bash "$TEST_DIR/lock.sh"
wait_for test -s "$FAKE_LOG/stub.fds" && ! grep -qx 9 "$FAKE_LOG/stub.fds"
check "the detached save does not hold the lock descriptor"

test_summary lock
