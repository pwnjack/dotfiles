#!/bin/bash
# What the settings panel's Appearance page and its desktop preview draw: the
# wallpapers and the one showing (carousel-state.sh, the carousel's own reader)
# and every palette style previewed from that wallpaper (generate-palette.sh).
# Reads only.
# A part that cannot be read is empty; `error` says why there are no wallpapers.
set -euo pipefail
command -v jq >/dev/null 2>&1 || { echo 'jq is required' >&2; exit 1; }
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/wallpaper.sh
. "$here/../lib/wallpaper.sh"

state=$(bash "$here/../hyprland/carousel-state.sh" 2>/dev/null) || state=''
jq -e 'type == "object"' >/dev/null 2>&1 <<<"$state" \
    || state='{"entries":[],"current":"","error":"Could not list the wallpapers."}'
[[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/waypaper/config.ini" ]] \
    || state=$(jq -c '.error = "Open Waypaper once to choose a picture folder."' <<<"$state")
current=$(jq -r '.current // ""' <<<"$state")
[[ -f $current ]] || current=$(wallpaper_recorded)

palettes='{}'
if [[ -n $current ]]; then
    palettes=$(bash "$here/../theming/generate-palette.sh" --previews "$current" 2>/dev/null) || palettes='{}'
fi

jq -cn --argjson state "$state" --argjson palettes "$palettes" --arg current "$current" '{
        wallpapers: $state.entries, error: ($state.error // ""),
        current: {path: $current, url: (if $current == "" then "" else "file://" + ($current | split("/") | map(@uri) | join("/")) end)},
        palettes: $palettes
    }'
