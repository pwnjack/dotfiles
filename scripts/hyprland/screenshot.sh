#!/bin/bash
#
# Capture a screenshot.
#
# Usage: screenshot.sh screen|window|region [--annotate|--text|--stdout] [--delay N]
#
# The one capture command: Super+S, Super+Alt+S, Super+Shift+T and the capture
# strip all call it, so all of them honour options/capture-freeze ("true"
# freezes the screen while selecting).
#
#   screen     the focused monitor, no selection
#   window     click a window
#   region     drag a rectangle
#   --annotate open the shot in swappy instead of writing it; where it lands
#              is then swappy's decision, from swappy/config
#   --text     read a QR code, a barcode or text in the shot and copy it
#              (scripts/capture/read-text.sh); no file is written
#   --stdout   write the PNG to stdout, for the AI sidebar; no file is written
#   --delay N  wait N seconds first (the strip's delay; Super+S has none)
#
# Without --annotate, --text or --stdout the file goes to ~/Pictures/Screenshots.
#
# grim takes the picture and slurp the selection. A cancelled selection ends
# the script at once: no picture, no file, no toast, exit 0.
#

usage() {
    echo "usage: ${0##*/} screen|window|region [--annotate|--text|--stdout] [--delay N]" >&2
    exit 2
}

mode="${1:-region}"
[ $# -gt 0 ] && shift
annotate=0 text=0 stdout=0 delay=0
while [ $# -gt 0 ]; do
    case "$1" in
        --annotate) annotate=1 ;;
        --text) text=1 ;;
        --stdout) stdout=1 ;;
        --delay) delay="${2-}"; shift ;;
        *) usage ;;
    esac
    shift
done
case "$mode" in
    screen|window|region) ;;
    *) usage ;;
esac
(( annotate + text + stdout > 1 )) && usage
[[ "$delay" =~ ^[0-9]+$ ]] || usage
delay=$((10#$delay))

for command in grim slurp; do
    command -v "$command" >/dev/null 2>&1 || exit 0
done
(( annotate )) && ! command -v swappy >/dev/null 2>&1 && exit 0

here=${BASH_SOURCE[0]%/*}
# shellcheck source=scripts/lib/options.sh
. "$here/../lib/options.sh"
# shellcheck source=scripts/capture/windows.sh
. "$here/../capture/windows.sh"

target=()
if [ "$mode" = screen ]; then
    monitor=$(hyprctl monitors -j 2>/dev/null | jq -r 'first(.[] | select(.focused) | .name) // empty' 2>/dev/null)
    [ -n "$monitor" ] || exit 1
    target=(-o "$monitor")
fi

(( delay > 0 )) && sleep "$delay"

# The frozen screen is hyprpicker's: a still of every monitor, with no lens (-z)
# and no picking (-r). It stays up until the picture is taken, so what is saved
# is what was selected, and goes however this script ends.
frozen=''
thaw() { [ -z "$frozen" ] || { kill "$frozen" && wait "$frozen"; } 2>/dev/null; frozen=''; }
trap thaw EXIT

# on_screen <box> -> the box without what hangs over the edge of the desktop,
# which would come out as an empty margin.
on_screen() {
    hyprctl monitors -j 2>/dev/null | jq -er --arg box "$1" '
        ($box | [scan("-?[0-9]+") | tonumber]) as [$x, $y, $w, $h]
        | map(if .transform % 2 == 1 then {x, y, w: .height, h: .width, scale} else {x, y, w: .width, h: .height, scale} end)
        | ([$x, (map(.x) | min)] | max) as $left | ([$y, (map(.y) | min)] | max) as $top
        | ([$x + $w, (map(.x + .w / .scale) | max)] | min) as $right
        | ([$y + $h, (map(.y + .h / .scale) | max)] | min) as $bottom
        | "\($left),\($top) \($right - $left | floor)x\($bottom - $top | floor)"' 2>/dev/null || printf '%s' "$1"
}

if [ "$mode" != screen ]; then
    if [ "$(option "${XDG_CONFIG_HOME:-$HOME/.config}/options/capture-freeze")" = true ] && command -v hyprpicker >/dev/null 2>&1; then
        hyprpicker -r -z >/dev/null 2>&1 &
        frozen=$!
        sleep 0.2   # it has to be on the screen before slurp is
    fi
    if [ "$mode" = window ]; then
        boxes=$(window_rects) && [ -n "$boxes" ] || exit 0
        box=$(slurp -r <<<"$boxes") || exit 0
        box=$(on_screen "$box")
    else
        box=$(slurp -d) || exit 0
    fi
    [ -n "$box" ] || exit 0
    target=(-g "$box")
fi

if (( stdout )); then
    grim "${target[@]}" -
    exit
fi

# The rest waits for a program of its own, so the picture is taken first and
# the frozen screen goes before swappy opens.
if (( annotate || text )); then
    shot=$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/screenshot.XXXXXX") || exit 1
    trap 'thaw; rm -f -- "$shot"' EXIT
    grim "${target[@]}" "$shot" || exit 1
    thaw
    if (( annotate )); then swappy -f - <"$shot"; else "$here/../capture/read-text.sh" <"$shot"; fi
    exit
fi

# Milliseconds in the name: two captures started in one second must not share
# a file.
file="$HOME/Pictures/Screenshots/Screenshot_$(date '+%Y-%m-%d_%H-%M-%S.%3N').png"
mkdir -p "${file%/*}"
grim "${target[@]}" "$file" || { rm -f -- "$file"; exit 1; }
thaw
command -v wl-copy >/dev/null 2>&1 && wl-copy --type image/png <"$file" >/dev/null 2>&1
# shellcheck source=scripts/capture/toast.sh
. "$here/../capture/toast.sh"
saved_toast "$file" 'Screenshot saved' "${file##*/}, also copied to the clipboard" "$file"
