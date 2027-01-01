#!/bin/bash
#
# Night Light Control
# Single entry point for hyprsunset -- the keybind, the waybar module and the
# settings panel all call this, and none of them talks to hyprctl directly.
#
# The daemon owns the schedule (hypr/hyprsunset.conf) and switches profiles on
# its own timer, so a manual override set here expires by itself at the next
# scheduled boundary. There is deliberately no state file: the daemon is the
# state, which keeps every surface in agreement.
#
# Usage: nightlight.sh [toggle|on|off|auto|status|waybar]
#

# NIGHTLIGHT_CONFIG is the test seam (test-nightlight-config.sh).
CONFIG="${NIGHTLIGHT_CONFIG:-$HOME/.config/hypr/hyprsunset.conf}"

# Waybar glyphs, drawn in Symbols Nerd Font.
ICON_WARM="󰖔"
ICON_NEUTRAL="󰖙"

# Notification icons, deliberately NOT the -symbolic names: swaync 0.12.6
# renders nothing at all for Papirus-Dark's symbolic set -- it reserves the
# icon slot and leaves it blank. The non-symbolic variants render fine, and
# these two mirror the bar glyphs above (moon = warm, sun = neutral).
ICON_ON="weather-clear-night"
ICON_OFF="weather-clear"

# Fallbacks for a fresh checkout with no config file yet.
DEFAULT_WARM=4000
DEFAULT_NEUTRAL=6000

action="${1:-toggle}"

# hyprsunset is optional -- stay silent and successful when it is not installed.
if ! command -v hyprsunset >/dev/null 2>&1; then
    [ "$action" = "waybar" ] && echo '{"text": "", "tooltip": ""}'
    exit 0
fi

# Ask the daemon. A crashed daemon leaves a stale socket behind, so probing
# with pgrep would lie -- only a real request tells us if anyone is listening.
hs() { hyprctl hyprsunset "$@" 2>/dev/null; }

# Temperature currently applied, empty when the daemon is not answering.
live_temp() {
    local t
    t=$(hs temperature)
    [[ "$t" =~ ^[0-9]+$ ]] && echo "$t"
}

# Temperature the active profile calls for, i.e. what the schedule wants now.
scheduled_temp() {
    local line
    while IFS= read -r line; do
        if [[ $line =~ ^Temperature:[[:space:]]*([0-9]+)$ ]]; then echo "${BASH_REMATCH[1]}"; fi
    done < <(hs profile)
}

# config_range -- LOW and HIGH = the lowest and highest temperature a profile
# names, or the defaults. A profile line is a literal or a hyprlang variable
# ("temperature = $night_temp"), resolved from its own "$name = N" line, which
# may come after it; a value ends at whitespace or a hyprlang "#" comment.
# Read by the shell itself: the bar asks every minute.
config_range() {
    local line t var='^[[:space:]]*\$([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=[[:space:]]*([^[:space:]#]*)'
    local temp='^[[:space:]]*temperature[[:space:]]*=[[:space:]]*([^[:space:]#]*)'
    local -A vars=()
    local -a temps=()
    LOW='' HIGH=''
    if [ -r "$CONFIG" ]; then
        while IFS= read -r line || [ -n "$line" ]; do
            if [[ $line =~ $var ]]; then vars[${BASH_REMATCH[1]}]=${BASH_REMATCH[2]}
            elif [[ $line =~ $temp ]]; then temps+=("${BASH_REMATCH[1]}"); fi
        done < "$CONFIG"
    fi
    for t in "${temps[@]}"; do
        [[ $t != '$'?* ]] || t=${vars[${t#'$'}]-}
        [[ $t =~ ^[0-9]+$ ]] || continue
        t=$((10#$t))
        if [ -z "$LOW" ] || ((t < LOW)); then LOW=$t; fi
        if [ -z "$HIGH" ] || ((t > HIGH)); then HIGH=$t; fi
    done
    LOW=${LOW:-$DEFAULT_WARM} HIGH=${HIGH:-$DEFAULT_NEUTRAL}
}
warm_temp() { config_range; echo "$LOW"; }
neutral_temp() { config_range; echo "$HIGH"; }

# Nudge the waybar module so the icon updates now instead of on the next poll.
# Best effort: no running Waybar is not a failure of the change itself.
refresh_waybar() { pkill -x -RTMIN+8 waybar 2>/dev/null || true; }

notify() { command -v notify-send >/dev/null 2>&1 || return 0; notify-send -i "$1" -e "$2" "$3"; }

case "$action" in
    on)
        t=$(warm_temp)
        hs temperature "$t" >/dev/null || exit 1
        notify "$ICON_ON" "Night Light" "Warm (${t}K) until the next schedule change"
        refresh_waybar
        ;;
    off)
        t=$(neutral_temp)
        hs temperature "$t" >/dev/null || exit 1
        notify "$ICON_OFF" "Night Light" "Neutral (${t}K) until the next schedule change"
        refresh_waybar
        ;;
    toggle)
        current=$(live_temp)
        [ -z "$current" ] && exit 0
        if [ "$current" -le "$(warm_temp)" ]; then
            "$0" off
        else
            "$0" on
        fi
        ;;
    auto)
        # Re-apply whichever profile matches the clock right now.
        hs reset temperature >/dev/null || exit 1
        scheduled=$(scheduled_temp)
        # The icon follows where the schedule actually landed, since "auto" can
        # resolve to either state depending on the time of day.
        if [ -n "$scheduled" ] && [ "$scheduled" -lt "$(neutral_temp)" ]; then
            notify "$ICON_ON" "Night Light" "Following the schedule (${scheduled}K)"
        else
            notify "$ICON_OFF" "Night Light" "Following the schedule (${scheduled:-?}K)"
        fi
        refresh_waybar
        ;;
    status)
        current=$(live_temp)
        if [ -z "$current" ]; then
            echo "unavailable"
            exit 0
        fi
        scheduled=$(scheduled_temp)
        if [ -n "$scheduled" ] && [ "$current" = "$scheduled" ]; then
            echo "auto ${current}K"
        else
            echo "manual ${current}K (schedule wants ${scheduled:-?}K)"
        fi
        ;;
    waybar)
        current=$(live_temp)
        if [ -z "$current" ]; then
            echo '{"text": "", "tooltip": ""}'
            exit 0
        fi
        scheduled=$(scheduled_temp)
        neutral=$(neutral_temp)

        if [ "$current" -lt "$neutral" ]; then
            icon="$ICON_WARM"
            state="warm"
        else
            icon="$ICON_NEUTRAL"
            state="neutral"
        fi

        # One precise class name, never a space-separated pair: waybar treats
        # the whole string as a single CSS class.
        if [ -n "$scheduled" ] && [ "$current" = "$scheduled" ]; then
            mode="following schedule"
            class="$state"
        else
            mode="manual override until the next schedule change"
            class="${state}-override"
        fi

        printf '{"text": "%s", "class": "%s", "tooltip": "Night Light: %sK\\n%s\\n\\nLeft-click: toggle\\nRight-click: follow schedule"}\n' \
            "$icon" "$class" "$current" "$mode"
        ;;
    *)
        echo "usage: $(basename "$0") [toggle|on|off|auto|status|waybar]" >&2
        exit 1
        ;;
esac
