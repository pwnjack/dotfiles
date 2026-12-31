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
#   window     click a window (hyprshot's own picker)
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
# All three use hyprshot's LONG --raw, and never -s. Both rules
# come from reading /usr/bin/hyprshot rather than its --help:
#
#   * -s is a no-op here. save_geometry() does
#     `if [ $RAW -eq 1 ]; then grim -g "$geometry" -; return 0; fi`, returning
#     before send_notification(). In raw mode there is no notification to silence.
#   * `-r -s` only works by accident. hyprshot's short spec is `hf:o:m:dszr:t:`
#     -- `r:` declares a REQUIRED argument, though the long `raw` declares
#     none. getopt binds -s as -r's argument and it survives only because
#     hyprshot's -r arm shifts by one and re-parses. Reverse the two flags and
#     getopt fails; hyprshot never checks getopt's exit status, so it would
#     carry on with RAW=0, WRITE A FILE, and pipe nothing to swappy. `--raw`
#     takes no argument and cannot be reordered into that trap.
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

command -v hyprshot >/dev/null 2>&1 || exit 0
(( annotate )) && ! command -v swappy >/dev/null 2>&1 && exit 0

if [ "$mode" = screen ]; then
    monitor=$(hyprctl monitors -j 2>/dev/null | jq -r 'first(.[] | select(.focused) | .name) // empty' 2>/dev/null)
    [ -n "$monitor" ] || exit 1
    args=(-m output -m "$monitor")
else
    args=(-m "$mode")
fi
# shellcheck source=scripts/lib/options.sh
. "${BASH_SOURCE[0]%/*}/../lib/options.sh"
[ "$mode" != screen ] && [ "$(option "${XDG_CONFIG_HOME:-$HOME/.config}/options/capture-freeze")" = true ] && args+=(-z)

# hyprshot's window picker filters clients with jq's `.workspace.id | contains(N)`,
# which fails for every window as soon as one sits on a workspace without an id:
# since Hyprland 0.57 that is any named or special one.
# hyprshot is a bash script, so it inherits this function. 0 never matches a
# monitor's active workspace; named workspaces share -1.
if [ "$mode" = window ]; then
    hyprctl() {
        command hyprctl "$@" | jq -c 'map(
            if .workspace then .workspace |= (.id //= if .type == "special" then 0 else -1 end) else . end
            | if .activeWorkspace then .activeWorkspace.id //= -1 else . end)'
    }
    export -f hyprctl
fi

(( delay > 0 )) && sleep "$delay"

if (( stdout )); then
    # hyprshot returns when the selection ends: with grim still writing, and
    # with status 1 unless the screen was frozen. The pipe waits for the
    # picture, and its status is cat's; a cancelled selection is empty output.
    hyprshot "${args[@]}" --raw | cat
    exit
fi
if (( annotate )); then
    hyprshot "${args[@]}" --raw | swappy -f -
    exit
fi
if (( text )); then
    hyprshot "${args[@]}" --raw | "${BASH_SOURCE[0]%/*}/../capture/read-text.sh"
    exit
fi

# hyprshot saves and copies to the clipboard; -s drops its own toast, which has
# no actions, for the shared one with Open and Show in folder. A cancelled
# selection writes no file and gets no toast. Milliseconds in the name: two
# captures started in one second must not share a file, and a cancelled one
# must not mistake the other's file for its own.
file="$HOME/Pictures/Screenshots/Screenshot_$(date '+%Y-%m-%d_%H-%M-%S.%3N').png"
hyprshot "${args[@]}" -s -o "${file%/*}" -f "${file##*/}"
[ -s "$file" ] || exit 0
# shellcheck source=scripts/capture/toast.sh
. "${BASH_SOURCE[0]%/*}/../capture/toast.sh"
saved_toast "$file" 'Screenshot saved' "${file##*/}, also copied to the clipboard" "$file"
