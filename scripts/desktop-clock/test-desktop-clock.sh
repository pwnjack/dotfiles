#!/bin/bash
#
# desktop-clock.sh against a stub `qs` that records its calls and models one
# running clock. HOME, the config and the cache are throwaway directories, and
# pkill is a stub: no real clock is touched.
#
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=scripts/lib/assert.sh
. "$ROOT/scripts/lib/assert.sh"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cfg="$tmp/config" cache="$tmp/cache" bin="$tmp/bin" state="$tmp/state"
mkdir -p "$cfg/options" "$cfg/scripts/lib" "$bin" "$state"
cp -R "$ROOT/scripts/desktop-clock" "$cfg/scripts/desktop-clock"
cp "$ROOT/scripts/lib/options.sh" "$cfg/scripts/lib/"

cat > "$bin/qs" <<'STUB'
#!/bin/bash
echo "$*" >> "$STUB_STATE/calls"
shift 2   # -p <entry>
case "$1" in
    ipc) [ -e "$STUB_STATE/up" ] ;;
    kill) rm -f "$STUB_STATE/up" ;;
    --no-duplicate)
        [ -z "${STUB_FAIL:-}" ] || { echo 'cannot load' >&2; exit 1; }
        echo "${QT_QUICK_BACKEND:-gpu}" > "$STUB_STATE/drawn"
        touch "$STUB_STATE/up"
        # A clock that outlives the call and inherits what it was given.
        if [ -n "${STUB_LINGER:-}" ]; then sleep 3 & fi ;;
esac
STUB
printf '#!/bin/bash\necho "$*" >> "$STUB_STATE/pkill"\n' > "$bin/pkill"
chmod +x "$bin/qs" "$bin/pkill"

run() {
    HOME="$tmp/home" XDG_CONFIG_HOME="$cfg" XDG_CACHE_HOME="$cache" STUB_STATE="$state" \
        PATH="$bin:$PATH" bash "$cfg/scripts/desktop-clock/desktop-clock.sh" "$@" 2>&1
}
calls() { cat "$state/calls" 2>/dev/null; }
reset() { rm -f "${state:?}"/*; }
opt() { printf '%s\n' "$2" > "$cfg/options/$1"; }

opt desktop-clock disabled
run start >/dev/null
assert_absent "$state/up" "disabled: start shows nothing"
touch "$state/up"; run apply >/dev/null
assert_absent "$state/up" "disabled: apply stops a running clock"

reset; opt desktop-clock enabled
out=$(run apply)
assert_eq "$out" "" "apply is silent on success"
assert_exists "$state/up" "enabled: apply starts the clock"
assert_contains "$(calls)" "-p $cfg/quickshell/desktop-clock/shell.qml --no-duplicate" "...the one it owns"
assert_eq "$(<"$state/drawn")" software "...drawn without a graphics context"
rm "$state/calls"; run start >/dev/null
assert_not_contains "$(calls)" "--no-duplicate" "a running clock is not started again"
assert_contains "$(<"$state/pkill")" "eww --config $cfg/eww" "a clock left over from the eww days is stopped"

run hide >/dev/null; run show >/dev/null
assert_eq "$(tail -n 2 "$state/calls" | grep -o 'clock [a-z]*$' | tr '\n' ' ')" "clock cover clock uncover " "hide and show reach the clock"
reset; run hide >/dev/null
assert_eq "$?" 0 "hiding a clock that is not there is no error"

reset; out=$(STUB_FAIL=1 run apply); rc=$?
assert_eq "$rc" 1 "a clock that cannot start is a failure"
assert_contains "$out" "$cache/desktop-clock/session.log" "...and names its log"

# A clock that outlives the call must hold neither the caller's pipes nor the lock.
reset
if timeout 2 bash -c '"$@" 2>&1 | cat >/dev/null' _ env HOME="$tmp/home" XDG_CONFIG_HOME="$cfg" XDG_CACHE_HOME="$cache" \
        STUB_STATE="$state" STUB_LINGER=1 PATH="$bin:$PATH" bash "$cfg/scripts/desktop-clock/desktop-clock.sh" apply; then
    pass "apply returns with its pipes closed while the clock lives on"
else
    fail "apply holds its caller's pipes through the clock"
fi
flock -n "$cache/desktop-clock/desktop-clock.lock" true
check "the lock is free while the clock lives on"

# First login: the overlay has not rendered options/ yet, so the tracked default counts.
reset; rm "$cfg/options/desktop-clock"; mkdir -p "$cfg/defaults/options"
printf 'enabled\n' > "$cfg/defaults/options/desktop-clock"
run start >/dev/null
assert_exists "$state/up" "a missing live option falls back to its tracked default"

run reload >/dev/null; assert_eq "$?" 0 "an eww colour script left behind by an update is not a failure"
assert_eq "$(run bogus | cut -c1-6)" "usage:" "an unknown subcommand prints usage"
assert_contains "$(<"$ROOT/scripts/hyprland/startup.sh")" "desktop-clock.sh\" start" "login starts the clock through its owner script"

# qs reads some words as its own commands and then answers without calling. Only a function with a type is one qs can call.
words=$(sed -n "s/^        function \([a-z]*\)(.*): .*/\1/p" "$ROOT/quickshell/desktop-clock/shell.qml" | tr "\n" " ")
assert_eq "$words" "ping cover uncover " "the clock answers what the script asks, and none of it is a word of qs"

test_summary desktop-clock
