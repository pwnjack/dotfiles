#!/bin/bash
#
# Tests for scripts/calendar/setup.sh and writable.sh with a file-backed fake
# keyring, fake curl/vdirsyncer/systemctl: no account is touched, nothing is
# enabled, and no secret may ever reach argv.
#
set -uo pipefail
TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# shellcheck source=scripts/lib/assert.sh
. "$TEST_DIR/../lib/assert.sh"
export TZ=Europe/Rome FAKE_LOG="$TMP/log" FAKE_KEYRING="$TMP/keyring" PATH="$TEST_DIR/fakes:$PATH"
export CALENDAR_RUNTIME_DIR="$TMP/run" CALENDAR_STATE_DIR="$TMP/state" CALENDAR_OPTIONS="$TMP/options" CALENDAR_DATA="$TMP/data"
export FAKE_KHAL_LIST="$TEST_DIR/fixtures/khal-week.json" CALENDAR_NO_SYNC=1 CALENDAR_VDIR_STATUS="$TMP/vstatus"
mkdir -p "$FAKE_LOG" "$CALENDAR_OPTIONS"
setup() { bash "$TEST_DIR/setup.sh" "$@"; }
secret='s3cr-etpw-xxxx-yyyy'

out=$(setup 2>&1); code=$?
assert_eq "$code" 0 "install path, no account: exit 0"
assert_contains "$out" "Settings › Calendar" "install path: points at the panel"
assert_absent "$FAKE_LOG/systemctl.argv" "install path, no account: no units touched"

out=$(printf 'me@example.com\n%s\n' "$secret" | FAKE_VDIR_ERROR='401 Unauthorized' setup --sign-in --stdin 2>&1); code=$?
assert_eq "$code" 1 "sign-in rejected: exit 1"
assert_contains "$out" "Sign-in rejected" "sign-in rejected: says so"
assert_absent "$FAKE_KEYRING/password" "sign-in rejected: password cleared"
assert_absent "$FAKE_KEYRING/username" "sign-in rejected: username cleared"

out=$(printf 'me@example.com\n%s\n' "$secret" | FAKE_SECRET_FAIL_FIELD=password setup --sign-in --stdin 2>&1); code=$?
assert_eq "$code" 1 "keyring rejects the password: exit 1"
assert_contains "$out" "Could not store the account in the keyring" "keyring rejects the password: says so"
assert_eq "$([[ -e $FAKE_KEYRING/username || -e $FAKE_KEYRING/password ]] && echo yes || echo no)" no "keyring rejects the password: nothing left behind"

out=$(printf 'me@example.com\n%s\n' "$secret" | setup --sign-in --stdin 2>&1); code=$?
assert_eq "$code" 0 "sign-in: exit 0"
assert_eq "$(cat "$FAKE_KEYRING/username")" "me@example.com" "sign-in: username stored"
assert_eq "$(cat "$FAKE_KEYRING/password")" "$secret" "sign-in: password stored"
assert_eq "$(cat "$CALENDAR_STATE_DIR/readonly")" "Family" "sign-in: read-only calendars recorded"
assert_eq "$(cat "$CALENDAR_STATE_DIR/skip")" "Reminders" "sign-in: reminder lists skipped"
assert_eq "$(cat "$CALENDAR_STATE_DIR/addresses")" "$(printf '%s\n' /123456/principal /abcdef/principal urn:uuid:123456 mailto:me@example.com mailto:me@example.com)" "sign-in: addresses normalised to paths"
assert_contains "$(cat "$FAKE_LOG/curl.stdin")" "creds-on-stdin" "writable: credentials on stdin"
assert_contains "$(cat "$FAKE_LOG/systemctl.argv")" "--user link" "sign-in: units linked"
assert_contains "$(cat "$FAKE_LOG/systemctl.argv")" "--user enable --now calendar-sync.timer" "sign-in: timer enabled"
logs=$(cat "$FAKE_LOG"/*.argv)
assert_not_contains "$logs" "$secret" "no secret in any argv"

assert_not_contains "$(grep -v -e '--max-time' "$FAKE_LOG/curl.argv")" "PROPFIND" "writable: every request has a time limit"

# The password goes only to iCloud, whatever address a reply names.
: > "$FAKE_LOG/curl.argv"
for address in http://caldav.icloud.com/home/ https://icloud.com.example.net/home/ https://caldav.icloud.com@example.net/home/; do
    out=$(FAKE_CURL_HOME=$address bash "$TEST_DIR/writable.sh" 2>&1); code=$?
    assert_eq "$code" 1 "writable: refuses $address"
done
assert_not_contains "$(cat "$FAKE_LOG/curl.argv")" "/home/" "writable: a refused address is never requested"

# A quote or backslash in a stored value stays inside curl's quoted string.
printf '%s' 'a"b\c' > "$FAKE_KEYRING/password"; : > "$FAKE_LOG/curl.stdin"
FAKE_CURL_KEEP=1 bash "$TEST_DIR/writable.sh"
assert_contains "$(cat "$FAKE_LOG/curl.stdin")" 'user = "me@example.com:a\"b\\c"' "writable: credentials escaped for curl"
printf '%s' "$secret" > "$FAKE_KEYRING/password"

# A failing request leaves the previous classification untouched.
printf 'Family\n' > "$CALENDAR_STATE_DIR/readonly"; printf 'Reminders\n' > "$CALENDAR_STATE_DIR/skip"; printf '/old\n' > "$CALENDAR_STATE_DIR/addresses"
FAKE_CURL_FAIL=/calendars/ bash "$TEST_DIR/writable.sh" 2>/dev/null; code=$?
assert_eq "$([[ $code -ne 0 ]] && echo failed || echo ok)" failed "writable: a failing request exits non-zero"
assert_eq "$(cat "$CALENDAR_STATE_DIR/addresses")" "/old" "writable: failure leaves addresses unchanged"
assert_eq "$(cat "$CALENDAR_STATE_DIR/readonly")" "Family" "writable: failure leaves readonly unchanged"
assert_eq "$(find "$CALENDAR_STATE_DIR" -name '*.*' | wc -l)" 0 "writable: failure leaves no temp files"
# An HTTP success whose body is not a DAV multistatus is a failure too.
out=$(FAKE_CURL_GARBLE=/calendars/ bash "$TEST_DIR/writable.sh" 2>&1); code=$?
assert_eq "$([[ $code -ne 0 ]] && echo failed || echo ok)" failed "writable: a malformed listing exits non-zero"
assert_contains "$out" "could not be read" "writable: a malformed listing says so"
assert_eq "$(cat "$CALENDAR_STATE_DIR/addresses")" "/old" "writable: a malformed listing leaves addresses unchanged"
assert_eq "$(cat "$CALENDAR_STATE_DIR/readonly")" "Family" "writable: a malformed listing leaves readonly unchanged"
assert_eq "$(cat "$CALENDAR_STATE_DIR/skip")" "Reminders" "writable: a malformed listing leaves skip unchanged"

before=$(wc -l < "$FAKE_LOG/systemctl.argv")
setup >/dev/null 2>&1
new=$(tail -n +"$((before + 1))" "$FAKE_LOG/systemctl.argv")
assert_contains "$new" "--user link" "install path with an account: links the units"
assert_contains "$new" "enable --now calendar-sync.timer" "install path with an account: enables the timer"

mkdir -p "$CALENDAR_DATA/x" "$CALENDAR_RUNTIME_DIR"; echo '[]' > "$CALENDAR_RUNTIME_DIR/agenda.json"
out=$(FAKE_SECRET_CLEAR_NOOP=1 setup --sign-out 2>&1); code=$?
assert_eq "$code" 1 "sign-out, keyring keeps the account: exit 1"
assert_contains "$out" "Could not remove the account from the keyring" "sign-out, keyring keeps the account: says so"
assert_absent "$CALENDAR_DATA" "sign-out, keyring keeps the account: local copy still removed"

out=$(FAKE_SECRET_LOOKUP_ERROR=1 setup --sign-out 2>&1); code=$?
assert_eq "$code" 1 "sign-out, keyring unreadable: exit 1"
assert_contains "$out" "Could not remove the account from the keyring" "sign-out, keyring unreadable: says so"

setup --sign-out; code=$?
assert_eq "$code" 0 "sign-out: exit 0"
assert_eq "$(find "$FAKE_KEYRING" -type f | wc -l)" 0 "sign-out: keyring cleared"
assert_contains "$(cat "$FAKE_LOG/systemctl.argv")" "--user disable --now calendar-sync.timer" "sign-out: timer disabled"
assert_absent "$CALENDAR_DATA" "sign-out: local copy removed"
assert_absent "$CALENDAR_STATE_DIR" "sign-out: state dir removed"
assert_absent "$CALENDAR_RUNTIME_DIR/agenda.json" "sign-out: agenda removed"
assert_contains "$(tail -n1 "$FAKE_LOG/pkill")" "-x -RTMIN+12 waybar" "sign-out: Waybar signalled"
# Sign-out while a sync is paused in vdirsyncer (a detached sync is outside the unit, so
# stopping the unit does not reach it): the removal waits for sync.lock, and when it cannot
# get it, it touches nothing. Once the sync ends, sign-out removes the copy for good.
mkdir -p "$FAKE_KEYRING" "$CALENDAR_DATA/home" "$CALENDAR_STATE_DIR"
printf 'me@example.com' > "$FAKE_KEYRING/username"; printf '%s' "$secret" > "$FAKE_KEYRING/password"
echo Home > "$CALENDAR_DATA/home/displayname"; echo 'BEGIN:VCALENDAR' > "$CALENDAR_DATA/home/x.ics"
touch "$CALENDAR_STATE_DIR/discovered"
gate="$TMP/gate"; mkfifo "$gate"
metasyncs=$(grep -c metasync "$FAKE_LOG/vdirsyncer.argv" 2>/dev/null || true)
metasync_ran() { [[ $(grep -c metasync "$FAKE_LOG/vdirsyncer.argv" 2>/dev/null) -gt $metasyncs ]]; }
FAKE_VDIR_WAIT="$gate" bash "$TEST_DIR/sync.sh" & syncpid=$!
# Wait for this sync's own metasync (the log already holds earlier ones), so it is paused in vdirsyncer.
wait_for metasync_ran || true
before=$(wc -l < "$FAKE_LOG/systemctl.argv")
out=$(CALENDAR_LOCK_WAIT=1 setup --sign-out 2>&1); code=$?
assert_eq "$code" 1 "sign-out during a sync: exit 1"
assert_contains "$out" "A sync with iCloud is running; try again in a moment" "sign-out during a sync: says why"
assert_eq "$(cat "$FAKE_KEYRING/username")" "me@example.com" "sign-out during a sync: username kept"
assert_eq "$(cat "$FAKE_KEYRING/password")" "$secret" "sign-out during a sync: password kept"
assert_exists "$CALENDAR_DATA/home/x.ics" "sign-out during a sync: local copy kept"
assert_exists "$CALENDAR_STATE_DIR/discovered" "sign-out during a sync: state kept"
new_calls=$(tail -n +"$((before + 1))" "$FAKE_LOG/systemctl.argv")
assert_contains "$new_calls" "--user stop calendar-sync.service" "sign-out during a sync: the service is stopped first"
timeout 5 sh -c "echo go > '$gate'" || true
wait "$syncpid"
setup --sign-out; code=$?
assert_eq "$code" 0 "sign-out after the sync: exit 0"
assert_absent "$CALENDAR_DATA" "sign-out after the sync: copy gone"
assert_absent "$CALENDAR_RUNTIME_DIR/agenda.json" "sign-out after the sync: no agenda left"
sleep 0.2
assert_absent "$CALENDAR_DATA" "sign-out after the sync: nothing recreated"
# Sign-out while a render is paused in khal: the render holds render.lock while it reads and
# publishes, so the removal waits for it. When it cannot get the lock it removes nothing; once
# the render has published, the removal takes the agenda with it, and nothing comes back.
mkdir -p "$FAKE_KEYRING" "$CALENDAR_DATA/home" "$CALENDAR_STATE_DIR" "$CALENDAR_RUNTIME_DIR"
printf 'me@example.com' > "$FAKE_KEYRING/username"; printf '%s' "$secret" > "$FAKE_KEYRING/password"
echo Home > "$CALENDAR_DATA/home/displayname"; echo 'BEGIN:VCALENDAR' > "$CALENDAR_DATA/home/x.ics"
touch "$CALENDAR_STATE_DIR/discovered"; rm -f "$CALENDAR_RUNTIME_DIR/agenda.json"
kgate="$TMP/khal-gate"; mkfifo "$kgate"
lists=$(grep -c '^list' "$FAKE_LOG/khal.argv" 2>/dev/null || true)
khal_listed() { [[ $(grep -c '^list' "$FAKE_LOG/khal.argv" 2>/dev/null) -gt $lists ]]; }
FAKE_KHAL_WAIT="$kgate" bash "$TEST_DIR/sync.sh" --render & renderpid=$!
wait_for khal_listed || true
out=$(CALENDAR_LOCK_WAIT=1 setup --sign-out 2>&1); code=$?
assert_eq "$code" 1 "sign-out during a render: exit 1"
assert_contains "$out" "Calendar is busy; try again in a moment" "sign-out during a render: says why"
assert_eq "$(cat "$FAKE_KEYRING/username")" "me@example.com" "sign-out during a render: username kept"
assert_exists "$CALENDAR_DATA/home/x.ics" "sign-out during a render: local copy kept"
timeout 5 sh -c "echo go > '$kgate'" || true
wait "$renderpid"
assert_exists "$CALENDAR_RUNTIME_DIR/agenda.json" "render finished before sign-out: its agenda was published"
setup --sign-out; code=$?
assert_eq "$code" 0 "sign-out after the render: exit 0"
assert_absent "$CALENDAR_RUNTIME_DIR/agenda.json" "sign-out after the render: agenda removed"
sleep 0.2
assert_absent "$CALENDAR_RUNTIME_DIR/agenda.json" "sign-out after the render: nothing recreated"

# A render whose account is removed while cal.sh reads (the keyring forgets it, without the
# render lock) publishes no agenda: the copy it read is no longer the account's.
printf 'me@example.com' > "$FAKE_KEYRING/username"; rm -f "$CALENDAR_RUNTIME_DIR/agenda.json"
FAKE_KHAL_FORGET=1 bash "$TEST_DIR/sync.sh" --render; code=$?
assert_eq "$code" 0 "render signed out mid-read: exit 0"
assert_absent "$CALENDAR_RUNTIME_DIR/agenda.json" "render signed out mid-read: no agenda published"
printf 'me@example.com' > "$FAKE_KEYRING/username"

test_summary setup
