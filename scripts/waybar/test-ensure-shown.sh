#!/bin/bash
# A bar that runs without a window is started again; any other is left alone.
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# shellcheck source=scripts/lib/assert.sh
. "$TEST_DIR/../lib/assert.sh"

if ! command -v jq >/dev/null 2>&1; then
    echo "skip: bar check at login (jq is not installed)"
    exit 0
fi

mkdir -p "$TMP/bin" "$TMP/waybar" "$TMP/lib" "$TMP/config/options"
cp "$TEST_DIR/../lib/options.sh" "$TMP/lib/"
cp "$TEST_DIR/ensure-shown.sh" "$TMP/waybar/"
fake() { printf '#!/bin/bash\n%s\n' "$2" > "$1"; chmod +x "$1"; }
fake "$TMP/bin/sleep" 'exit 0'
fake "$TMP/bin/pgrep" 'exit 1'
# A file says which namespaces Hyprland shows, another whether a bar runs.
fake "$TMP/bin/hyprctl" '[ "$1" != monitors ] || { echo "[{\"name\": \"DP-1\"}]"; exit; }
jq -n --arg ns "$(cat "$T/layers")" '\''{"DP-1": {levels: {"2": [{namespace: $ns}]}}}'\'''
fake "$TMP/bin/pkill" '[ -e "$T/running" ]'
fake "$TMP/waybar/waybar.sh" 'echo start >> "$T/starts"; [ ! -e "$T/heals" ] || echo waybar > "$T/layers"'

run() { : > "$TMP/starts"; T="$TMP" XDG_CONFIG_HOME="$TMP/config" PATH="$TMP/bin:$PATH" bash "$TMP/waybar/ensure-shown.sh"; wc -l < "$TMP/starts"; }

echo waybar > "$TMP/layers"; : > "$TMP/running"
assert_eq "$(run)" 0 "a bar that shows is left alone"
echo desktop-clock > "$TMP/layers"; : > "$TMP/heals"
assert_eq "$(run)" 1 "a bar without a window is started again"
echo desktop-clock > "$TMP/layers"; rm "$TMP/heals"
assert_eq "$(run)" 2 "it gives up after two tries"
echo DP-1 > "$TMP/config/options/bar-output"
assert_eq "$(run)" 2 "so does one for a monitor that is connected"
echo HDMI-A-1 > "$TMP/config/options/bar-output"
assert_eq "$(run)" 0 "a bar for a monitor that is not connected is left alone"
rm "$TMP/running" "$TMP/config/options/bar-output"
assert_eq "$(run)" 0 "a bar that was stopped stays stopped"

test_summary
