#!/bin/bash
#
# Put a wallpaper on every monitor, save it for the next login, then run the
# palette pipeline once. The one apply path: the carousel, the settings panel,
# Super+Shift+W and the random wallpaper at login.
#
#   carousel-apply.sh <image>    an absolute path
#   carousel-apply.sh --random   any picture of the folder but the one showing
#
set -euo pipefail
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}"
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ini="$config_dir/waypaper/config.ini"
fail() {
    echo "$*" >&2
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -i preferences-desktop-wallpaper 'Wallpaper selection failed' "$*" 9>&- || true
    fi
    exit 1
}
for command in awww flock python3 jq; do
    command -v "$command" >/dev/null || fail "$command is not installed"
done
[[ $# == 1 ]] || { echo 'Usage: carousel-apply.sh <image>|--random' >&2; exit 2; }
mkdir -p "$cache_dir/wallpaper-carousel" || fail 'Cannot create the carousel cache.'
exec 9>"$cache_dir/wallpaper-carousel/apply.lock"

random=false
image=$1
if [[ $1 == --random ]]; then
    random=true
    # A second press follows the first instead of being refused.
    flock -w 5 9 || fail 'Another wallpaper selection is still being applied.'
    state=$(bash "$here/carousel-state.sh" 9>&-) || fail 'Could not read the wallpaper folder.'
    # A folder with one picture gives that one.
    mapfile -d '' -t images < <(jq -j '.current as $now
        | [.entries[].path | select(test("[\r\n]") | not)]
        | (map(select(. != $now)) | if length > 0 then . else null end) // .
        | .[] | . + "\u0000"' <<<"$state")
    ((${#images[@]})) || fail 'There are no pictures in the wallpaper folder.'
    image=${images[RANDOM % ${#images[@]}]}
fi
[[ $image == /* && -f $image && -r $image ]] || fail 'The selected image is no longer readable.'
# The backend query and the settings file are line-oriented.
[[ $image != *$'\n'* && $image != *$'\r'* ]] || fail 'Wallpaper names containing line breaks are not supported.'
"$random" || flock -n 9 || fail 'Another wallpaper selection is still being applied.'

# setting <key> <pattern> <fallback> -> the settings file's value if it is one awww takes.
setting() {
    local value
    value=$(sed -n "s/^$1 *= *//p" "$ini" 2>/dev/null | head -n1)
    [[ $value =~ ^($2)$ ]] && printf '%s' "$value" || printf '%s' "$3"
}
number='[0-9]+(\.[0-9]+)?'
case "$(setting fill '[a-zA-Z]+' fill)" in
    [Ff]it) resize=fit ;;
    [Ss]tretch) resize=stretch ;;
    [Cc]enter | [Tt]ile) resize=no ;;
    *) resize=crop ;;
esac
color=$(setting color '#[0-9a-fA-F]{6}' '#ffffff')
# wall.sh reads the same transition keys to time the new palette.
awww img "$image" --resize "$resize" --fill-color "${color#\#}" \
    --filter "$(setting swww_filter '[A-Za-z0-9]+' Lanczos3)" \
    --transition-type "$(setting swww_transition_type '[a-z]+' any)" \
    --transition-step "$(setting swww_transition_step '[0-9]+' 90)" \
    --transition-angle "$(setting swww_transition_angle "$number" 0)" \
    --transition-duration "$(setting swww_transition_duration "$number" 1)" \
    --transition-fps "$(setting swww_transition_fps '[0-9]+' 60)" 9>&- \
    || fail 'awww could not show this wallpaper.'

matched=false
for ((attempt = 0; attempt < 40; attempt++)); do
    if query=$(awww query 9>&-); then
        matched=true
        count=0
        while IFS= read -r line; do
            [[ -n $line ]] || continue
            ((count += 1))
            if [[ $line != *'image: '* || ${line#*image: } != "$image" ]]; then
                matched=false
            fi
        done <<< "$query"
        if "$matched" && ((count > 0)); then break; fi
        matched=false
    fi
    sleep 0.05
done
"$matched" || fail 'The wallpaper was not confirmed on all monitors. Try again.'
# Saved after the transition began, which is how wall.sh dates it.
python3 "$here/../lib/wallpaper-ini.py" wallpaper "$image" 9>&- \
    || fail 'The wallpaper changed, but it was not saved for the next login.'
# wall.sh owns the theme lock, reads the latest display state and reports failures.
# A picked wallpaper keeps this separate submission lock through completion,
# closed in all children. A random one lets it go, so the next press can already
# change the picture; wall.sh settles on the newest.
if "$random"; then exec 9>&-; fi
"$config_dir/scripts/hyprland/wall.sh" 9>&-
