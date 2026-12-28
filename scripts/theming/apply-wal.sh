#!/bin/bash
#
# Palette fan-out driver.
#
# Every themed component owns an `apply_wal_colors.sh` sitting next to its own
# config. This script discovers them by glob rather than by list, so adding a
# themed component is one new file — no edit here, none in wall.sh, none in
# install.sh. A hand-written list of components would be a second source of
# truth and would drift, exactly as the doctor's checks avoid.
#
# Contract every apply script must honour:
#
#   1. It renders into ~/.cache/wal/ and never writes a tracked file. Tracked
#      files must not change at runtime; the repo tracks only a stable symlink
#      into the cache.
#   2. It always leaves its output file existing, falling back to hardcoded
#      defaults when the palette input is missing. A tracked symlink whose
#      target does not exist is an ERROR in doctor.sh, and on a fresh checkout
#      the cache is empty.
#   3. It is idempotent, and a no-op when its component is not installed.
#   4. Reloading a running consumer is its own job — this driver knows nothing
#      about swaync-client, SIGUSR2, or any other component detail.
#   5. It shares nothing with another component's script: they all run at once,
#      so the desktop recolours together instead of piece by piece.
#
# Each script's output goes to a file of its own and is printed in name order
# once it exits, so a failure stays attributable to the component that caused
# it, and a process it leaves in the background cannot hold wall.sh's stderr
# open.
#
# All components are attempted; a nonzero exit reports partial failure.
# Callers decide whether that failure should abort their own operation.
#

set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"

# Without nullglob an unmatched pattern is passed through literally and the
# loop would try to execute a path named "*/apply_wal_colors.sh".
shopt -s nullglob

logs=$(mktemp -d) || exit 1
trap 'rm -rf -- "$logs"' EXIT

scripts=() pids=()
for script in "$config_dir"/*/apply_wal_colors.sh; do
    [ -x "$script" ] || continue
    "$script" > "$logs/${#pids[@]}.out" 2> "$logs/${#pids[@]}.err" &
    scripts+=("$script") pids+=("$!")
done

failed=0
for i in "${!pids[@]}"; do
    script=${scripts[i]}
    wait "${pids[i]}"
    status=$?
    cat -- "$logs/$i.out"
    cat -- "$logs/$i.err" >&2
    if [ "$status" -ne 0 ]; then
        echo "apply-wal: ${script#"$config_dir"/} failed" >&2
        failed=$((failed + 1))
    fi
done

[ "$failed" -eq 0 ] || echo "apply-wal: $failed component(s) failed" >&2
[ "$failed" -eq 0 ]
