#!/bin/bash
#
# Tests for scripts/hyprland/restore-wallpaper.sh against a fake awww: it waits
# for the daemon to list a monitor, but no longer than that, and a daemon that
# never answers still gets the wallpaper.
#
set -uo pipefail
TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$TEST_DIR/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# shellcheck source=scripts/lib/assert.sh
. "$ROOT/scripts/lib/assert.sh"

mkdir -p "$TMP/bin" "$TMP/home/.config/waypaper"
# awww lists a monitor from its READY_AFTER-th query on; until then it fails, or
# with EMPTY set answers without one. sleep is only counted.
cat > "$TMP/bin/awww" <<'EOF'
#!/bin/bash
echo "$*" >> "$EVENTS"
[ "$1" = query ] || exit 0
[ "$(grep -c '^query$' "$EVENTS")" -ge "$READY_AFTER" ] || exit "${EMPTY:-1}"
echo ': FAKE-1: 2560x1440, scale: 1, currently displaying: color: 000000'
EOF
printf '%s\n' '#!/bin/bash' 'echo sleep >> "$EVENTS"' > "$TMP/bin/sleep"
chmod +x "$TMP/bin/awww" "$TMP/bin/sleep"
touch "$TMP/wall.jpg"
echo "wallpaper = $TMP/wall.jpg" > "$TMP/home/.config/waypaper/config.ini"
export EVENTS="$TMP/events"

restore() { # <query that first succeeds>
    : > "$EVENTS"
    HOME="$TMP/home" PATH="$TMP/bin:$PATH" READY_AFTER=$1 bash "$ROOT/scripts/hyprland/restore-wallpaper.sh"
}

restore 1
assert_eq "$(cat "$EVENTS")" $'query\n'"img $TMP/wall.jpg" "a ready daemon is not waited for"
restore 3
assert_eq "$(grep -c '^sleep$' "$EVENTS")" 2 "a starting daemon is waited for"
assert_eq "$(tail -n1 "$EVENTS")" "img $TMP/wall.jpg" "and then shows the saved wallpaper"
EMPTY=0 restore 3
assert_eq "$(grep -c '^sleep$' "$EVENTS")" 2 "a daemon that lists no monitor yet is waited for"
restore 1000
assert_eq "$(grep -c '^sleep$' "$EVENTS")" 100 "the wait for a silent daemon ends"
assert_eq "$(tail -n1 "$EVENTS")" "img $TMP/wall.jpg" "and the wallpaper is tried anyway"

test_summary restore-wallpaper
