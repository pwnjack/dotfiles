#!/bin/bash
#
# Tests for scripts/hyprland/screenshot.sh. grim, slurp, hyprpicker,
# swappy, wl-copy, sleep and hyprctl are fakes on PATH that append to one event log, so the order of
# delay and capture is visible and no real screenshot is ever taken.
#
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# screenshot.sh runs from a copy of the tree, so its read-text.sh is the
# stand-in below: it logs what the capture pipes to it, and reads nothing real.
SHOT="$TMP/tree/hyprland/screenshot.sh"
mkdir -p "$TMP/tree/hyprland" "$TMP/tree/capture" "$TMP/tree/lib"
cp "$TEST_DIR/screenshot.sh" "$SHOT"
ln -s "$TEST_DIR/../lib/options.sh" "$TMP/tree/lib/options.sh"
ln -s "$TEST_DIR/../capture/toast.sh" "$TMP/tree/capture/toast.sh"
ln -s "$TEST_DIR/../capture/windows.sh" "$TMP/tree/capture/windows.sh"
cat > "$TMP/tree/capture/read-text.sh" <<'EOF'
#!/bin/bash
printf 'read-text stdin=%s\n' "$(cat)" >> "$EVENTS"
EOF
chmod +x "$TMP/tree/capture/read-text.sh"

# shellcheck source=scripts/lib/assert.sh
. "$TEST_DIR/../lib/assert.sh"

mkdir -p "$TMP/bin" "$TMP/home/.config/options" "$TMP/run"
export EVENTS="$TMP/events"
cat > "$TMP/bin/slurp" <<'EOF'
#!/bin/bash
[ "$1" = -r ] && cat > "$EVENTS.boxes"
printf 'slurp %s\n' "$*" >> "$EVENTS"
[ -z "${SHOT_CANCEL:-}" ] || exit 1
echo "${SHOT_BOX:-10,20 300x200}"
EOF
cat > "$TMP/bin/grim" <<'EOF'
#!/bin/bash
printf 'grim %s\n' "${*/#$TMPDIR*/FILE}" >> "$EVENTS"
[ -s "$EVENTS.frozen" ] && kill -0 "$(cat "$EVENTS.frozen")" 2>/dev/null && echo 'still frozen' >> "$EVENTS"
[ -z "${GRIM_FAIL:-}" ] || exit 1
[ "${!#}" = - ] && { printf PNG; exit; }
printf PNG > "${!#}"
EOF
cat > "$TMP/bin/hyprpicker" <<'EOF'
#!/bin/bash
echo $$ > "$EVENTS.frozen"
printf 'hyprpicker %s\n' "$*" >> "$EVENTS"
exec /usr/bin/sleep 20
EOF
cat > "$TMP/bin/wl-copy" <<'EOF'
#!/bin/bash
printf 'wl-copy %s stdin=%s\n' "$*" "$(cat)" >> "$EVENTS"
EOF
cat > "$TMP/bin/notify-send" <<'EOF'
#!/bin/bash
printf 'notify %s\n' "$*" >> "$EVENTS.notify"
EOF
cat > "$TMP/bin/swappy" <<'EOF'
#!/bin/bash
printf 'swappy %s stdin=%s\n' "$*" "$(cat)" >> "$EVENTS"
EOF
cat > "$TMP/bin/sleep" <<'EOF'
#!/bin/bash
# The wait for the frozen screen is real and not logged: it races hyprpicker's line.
[ "$1" != 0.2 ] || exec /usr/bin/sleep 0.2
printf 'sleep %s\n' "$*" >> "$EVENTS"
EOF
cat > "$TMP/bin/hyprctl" <<'EOF'
#!/bin/bash
case "$*" in
    'monitors -j') echo '[{"name":"TEST-2","focused":false,"x":0,"y":0,"width":1000,"height":500,"scale":1,"transform":0,"activeWorkspace":{"address":"1","id":1},"specialWorkspace":{"address":"","name":""}},{"name":"TEST-1","focused":true,"x":1000,"y":0,"width":2000,"height":1000,"scale":2,"transform":0,"activeWorkspace":{"address":"3","id":3},"specialWorkspace":{"address":"5c","name":"special:scratch"}}]' ;;
    'clients -j') echo '[{"mapped":true,"hidden":false,"at":[1,1],"size":[11,11],"workspace":{"address":"1","id":1}},{"mapped":true,"hidden":false,"at":[5,5],"size":[55,55],"workspace":{"address":"5c","type":"special"}},{"mapped":true,"hidden":false,"at":[2,2],"size":[22,22],"workspace":{"address":"2","id":2}},{"mapped":true,"hidden":false,"at":[3,3],"size":[33,33],"workspace":{"address":"3","id":3}}]' ;;
esac
EOF
chmod +x "$TMP/bin/"*

shot() {
    : > "$EVENTS"; rm -f "$EVENTS.frozen"
    TMPDIR="$TMP" XDG_RUNTIME_DIR="$TMP/run" HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/home/.config" PATH="$TMP/bin:$PATH" bash "$SHOT" "$@"
}
freeze() { printf '%s\n' "$1" > "$TMP/home/.config/options/capture-freeze"; }

thawed() { ! kill -0 "$(cat "$EVENTS.frozen")" 2>/dev/null; }

freeze false
shot region
file=$(echo "$TMP"/home/Pictures/Screenshots/*)
if [[ $file =~ /Screenshot_[0-9-]+_[0-9-]+\.[0-9]{3}\.png$ ]]; then pass "region writes to ~/Pictures/Screenshots"; else fail "region file" "$file"; fi
assert_eq "$(cat "$EVENTS")" $'slurp -d\ngrim -g 10,20 300x200 FILE\nwl-copy --type image/png stdin=PNG' "region: select, take, copy"

# The toast is detached; give it a moment to log.
toast_log() {
    wait_for test -s "$EVENTS.notify" || true
    cat "$EVENTS.notify" 2>/dev/null
}
assert_contains "$(toast_log)" "Screenshot saved" "a saved shot gets the shared toast"
assert_contains "$(cat "$EVENTS.notify")" "Show in folder" "the toast offers Show in folder"
rm -f "$EVENTS.notify"
for how in "" --annotate --text --stdout; do
    # shellcheck disable=SC2086
    out=$(SHOT_CANCEL=1 shot region $how); rc=$?
    assert_eq "$rc $out $(cat "$EVENTS")" "0  slurp -d" "a cancelled selection takes nothing (${how:-save})"
done
GRIM_FAIL=1 shot region; rc=$?
assert_eq "$rc" 1 "a picture that cannot be taken is a failure"
/usr/bin/sleep 0.3
assert_eq "$(cat "$EVENTS.notify" 2>/dev/null)" "" "and neither gets a toast"
assert_eq "$(find "$TMP/home/Pictures/Screenshots" -type f | wc -l)" 1 "nor leaves a file"

freeze true
shot region
assert_eq "$(head -n 4 "$EVENTS")" $'hyprpicker -r -z\nslurp -d\ngrim -g 10,20 300x200 FILE\nstill frozen' "capture-freeze holds the screen until the picture is taken"
if thawed; then pass "and lets it go"; else fail "and lets it go"; fi
SHOT_CANCEL=1 shot region
if thawed; then pass "a cancelled selection lets it go too"; else fail "a cancelled selection lets it go too"; fi
shot screen
assert_eq "$(head -n1 "$EVENTS")" "grim -o TEST-1 FILE" "screen is the focused monitor, never frozen"

freeze false
printf 'true\n' > "$TMP/home/.config/options/screenshot"   # the pre-rename option file
shot region
assert_eq "$(head -n1 "$EVENTS")" "slurp -d" "the pre-rename option file is ignored"

shot region --delay 08
assert_eq "$(head -n1 "$EVENTS")" "sleep 8" "a zero-padded delay is decimal"
shot region --delay 0
assert_eq "$(head -n1 "$EVENTS")" "slurp -d" "delay 0 does not sleep"

shot window
assert_eq "$(head -n1 "$EVENTS")" "slurp -r" "window picks a box"
assert_eq "$(cat "$EVENTS.boxes")" $'1,1 11x11\n5,5 55x55\n3,3 33x33' "window offers what is visible, a shown special workspace included"
SHOT_BOX='-10,-5 100x50' shot window
assert_contains "$(cat "$EVENTS")" "grim -g 0,0 90x45 " "a window over the left and top edge is trimmed"
SHOT_BOX='1900,400 300x200' shot window
assert_contains "$(cat "$EVENTS")" "grim -g 1900,400 100x100 " "and over the right and bottom edge, in scaled pixels"

shot region --annotate
assert_eq "$(cat "$EVENTS")" $'slurp -d\ngrim -g 10,20 300x200 FILE\nswappy -f - stdin=PNG' "annotate hands the picture to swappy"
shot screen --annotate --delay 3
assert_eq "$(head -n2 "$EVENTS")" $'sleep 3\ngrim -o TEST-1 FILE' "the delay runs first, then the capture"
freeze true
shot region --text --delay 2
assert_eq "$(cat "$EVENTS")" $'sleep 2\nhyprpicker -r -z\nslurp -d\ngrim -g 10,20 300x200 FILE\nstill frozen\nread-text stdin=PNG' "text honours the delay and capture-freeze"
freeze false
assert_eq "$(ls -A "$TMP/run")" "" "no temporary picture stays"

out=$(shot region --stdout); rc=$?
assert_eq "$rc $out" "0 PNG" "stdout writes the raw PNG and nothing else"
assert_eq "$(cat "$EVENTS")" $'slurp -d\ngrim -g 10,20 300x200 -' "stdout writes no file"

for bad in "bogus" "output" "region --delay x" "region --frobnicate" "region --text --annotate" "region --annotate --text" "region --stdout --text"; do
    # shellcheck disable=SC2086
    shot $bad 2>/dev/null; rc=$?
    assert_eq "$rc" 2 "usage error: $bad"
done

test_summary screenshot
