#!/bin/bash
# What the settings panel's Appearance page and its desktop preview draw: the
# wallpapers and the one showing (carousel-state.sh, the carousel's own reader),
# every palette style previewed from that wallpaper (generate-palette.sh), and
# the palette in use, so an open panel follows its own change. Reads only.
# A part that cannot be read is empty; `error` says why there are no wallpapers.
set -euo pipefail
command -v jq >/dev/null 2>&1 || { echo 'jq is required' >&2; exit 1; }
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/wallpaper.sh
. "$here/../lib/wallpaper.sh"
# shellcheck source=scripts/lib/qs-launch.sh
. "$here/../lib/qs-launch.sh"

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

# shellcheck disable=SC2034  # named in qs_theme's own failure message
qs_noun='the settings panel'
qs_theme SETTINGS error
jq -cn --argjson state "$state" --argjson palettes "$palettes" --arg current "$current" \
    --arg background "${SETTINGS_BACKGROUND:-}" --arg foreground "${SETTINGS_FOREGROUND:-}" \
    --arg accent "${SETTINGS_ACCENT:-}" --arg accentText "${SETTINGS_ON_ACCENT:-}" \
    --arg error "${SETTINGS_ERROR:-}" '{
        wallpapers: $state.entries, error: ($state.error // ""),
        current: {path: $current, url: (if $current == "" then "" else "file://" + ($current | split("/") | map(@uri) | join("/")) end)},
        palettes: $palettes,
        theme: (if $background == "" then null else {background: $background, foreground: $foreground, accent: $accent, accentText: $accentText, error: $error} end)
    }'
