#!/bin/bash
#
# Run once at login (startup.sh): starts Waybar again when it runs without a bar.
#
# gtk-layer-shell waits one second for Hyprland's first answer. When Hyprland is
# slower, as it can be while it draws its first frames, Waybar drops the bar's
# window and keeps running without it ("Timed out waiting for initial
# .configure"). It never crashed, so respawn.sh has nothing to do.
#
# ENSURE_SHOWN_WAIT is the time it gets per try, in seconds.
#
set -uo pipefail

command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || exit 0
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
wait=${ENSURE_SHOWN_WAIT:-15}
# shellcheck source=scripts/lib/options.sh
. "$script_dir/../lib/options.sh"
output=$(option "${XDG_CONFIG_HOME:-$HOME/.config}/options/bar-output")

shown() { hyprctl layers -j 2>/dev/null | jq -e '[.. | objects | select(.namespace? == "waybar")] | length > 0' >/dev/null 2>&1; }

for _ in 1 2; do
    for ((second = 0; second < wait; second += 3)); do
        sleep 3
        shown && exit 0
    done
    # Its monitor is not connected: there is nowhere to show it.
    [[ -z $output ]] || hyprctl monitors -j 2>/dev/null | jq -e --arg name "$output" 'any(.[]; .name == $name)' >/dev/null 2>&1 || exit 0
    # Stopped on purpose, or crashed too often: both are respawn.sh's business.
    pkill -x waybar 2>/dev/null || exit 0
    for _ in {1..20}; do
        pgrep -x waybar >/dev/null 2>&1 || break
        sleep 0.1
    done
    bash "$script_dir/waybar.sh"
done
