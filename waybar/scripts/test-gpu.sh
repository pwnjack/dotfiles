#!/bin/bash
#
# Tests for waybar/scripts/gpu.sh. A stub nvidia-smi on PATH prints one CSV
# row and logs that it ran; BAR_OPTIONS points at a fixture options dir.
#
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GPU="$TEST_DIR/gpu.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# shellcheck source=scripts/lib/assert.sh
. "$TEST_DIR/../../scripts/lib/assert.sh"

mkdir -p "$TMP/bin" "$TMP/opt"
# reading <csv> — make the stub print that row
reading() {
    printf '#!/bin/sh\necho ran >> "%s/smi.log"\necho '"'%s'"'\n' "$TMP" "$1" > "$TMP/bin/nvidia-smi"
    chmod +x "$TMP/bin/nvidia-smi"
}
# run <mode|-> — gpu.sh 70 90 under that mode ("-" = no option file)
run() {
    rm -f "$TMP/opt/bar-gpu" "$TMP/smi.log"
    [ "$1" = - ] || printf '%s\n' "$1" > "$TMP/opt/bar-gpu"
    BAR_OPTIONS="$TMP/opt" PATH="$TMP/bin:$PATH" bash "$GPU" 70 90 2>&1
}

reading '40, 50, 1000, 12000, RTX'
assert_json_field "$(run -)" .class ok "no option file behaves like always"
assert_json_field "$(run always)" .class ok "always shows a quiet GPU"
assert_eq "$(run high)" "" "high hides a GPU below the warning threshold"
reading '75, 50, 1000, 12000, RTX'
assert_json_field "$(run high)" .class warning "high shows a GPU at the warning threshold"
assert_eq "$(run hidden)" "" "hidden prints nothing"
ran=0; [ -e "$TMP/smi.log" ] && ran=1
assert_eq "$ran" 0 "hidden never runs nvidia-smi"
reading '[N/A], 50, 1000, 12000, RTX'
assert_eq "$(run always)" "" "a non-numeric reading hides the module"
reading 'NVIDIA-SMI has failed because it could not communicate'
assert_eq "$(run always)" "" "driver error text hides the module without shell errors"

reading '40, 50, 1000, 12000, A "B" & <C>'
assert_json_field "$(run always)" .tooltip $'GPU 40% [50°C]\n\nA "B" &amp; &lt;C&gt;\nVRAM: 1000MB / 12000MB' "the card's name is safe in the tooltip"

# --follow: a line per change, for as long as somebody reads.
reading '40, 50, 1000, 12000, RTX'
exec {bar}< <(BAR_OPTIONS="$TMP/opt" GPU_INTERVAL=0.05 PATH="$TMP/bin:$PATH" exec bash "$GPU" 70 90 --follow 2>&1)
follower=$!
read -r -t 10 -u "$bar" line; assert_json_field "$line" .class ok "--follow prints the first reading at once"
printf '#!/bin/sh\necho "95, 50, 1000, 12000, RTX"\n' > "$TMP/next"; chmod +x "$TMP/next"; mv "$TMP/next" "$TMP/bin/nvidia-smi"
while read -r -t 10 -u "$bar" line && [[ $line != *critical* ]]; do :; done
assert_json_field "$line" .class critical "...then the next one that differs"
printf '#!/bin/sh\nexit 9\n' > "$TMP/next"; chmod +x "$TMP/next"; mv "$TMP/next" "$TMP/bin/nvidia-smi"
while read -r -t 10 -u "$bar" line && [[ $line != '{"text":""}' ]]; do :; done
assert_eq "$line" '{"text":""}' "...and hides the module while the driver does not answer"
exec {bar}<&-
for ((i = 0; i < 100; i++)); do kill -0 "$follower" 2>/dev/null || break; sleep 0.1; done
if kill -0 "$follower" 2>/dev/null; then kill "$follower"; fail "--follow ends with its reader"; else pass "--follow ends with its reader"; fi

test_summary test-gpu
