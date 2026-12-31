#!/bin/bash
# Every panel takes its corners, text sizes and durations from style.mjs, and
# reaches this folder through a link in its own: Quickshell loads QML only from
# a config's own folder, and a missing link shows only at launch.
set -uo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$here/../../scripts/lib/assert.sh"

# literals <file>: lines that give a radius, a text size or a duration as a
# number. What stays allowed: 0, a share of another length (`height / 2`,
# `size * 0.27`), a multiple of a token, and `+ px(3)` around one.
literals() {
    grep -nE '\b(radius|pixelSize|duration):' "$1" | sed -E \
        -e 's/^([0-9]+:).*\b(radius|pixelSize|duration):([^;}]*).*/\1\2:\3/' \
        -e 's/Style\.[a-z]+\.[a-z]+//g; s/\+ [a-z.]*px\([0-9]+\)//g' \
        -e "s/=== [0-9]+//g; s/Number\([^;}]*//" -e 's/[0-9]+ \* ($|[^0-9])/\1/g; s,/ 2\b,,g; s/\* 0?\.[0-9]+//g; s/\? 0 :/? :/g' |
        grep -E ':(.*[^0-9A-Za-z_.])?([1-9][0-9]*(\.[0-9]+)?|0\.[0-9]+)' | grep -vE '^[0-9]+:[a-zA-Z]+:[^0-9]*$' || true
}

probe=$(mktemp)
trap 'rm -f "$probe"' EXIT
printf '%s\n' 'radius: 9' 'font.pixelSize: card.px(12.5)' 'Fade { duration: 90 }' \
    'x: 1; radius: on ? 7 : height / 2' > "$probe"
[ "$(literals "$probe" | wc -l)" -eq 4 ]
check "numbers written in a panel are found"
printf '%s\n' 'radius: height / 2' 'font.pixelSize: card.px(Style.text.body)' 'radius: Math.round(size * 0.27)' \
    'duration: calm ? 0 : Style.time.travel' 'duration: 2 * Style.time.turn' \
    'radius: button.radius + button.card.px(3)' 'width: 38; radius: Style.radius.mark; y: 2' > "$probe"
[ -z "$(literals "$probe")" ]
check "tokens and shares of a length pass"

for app in "$here"/../*/; do
    [ "$app" -ef "$here" ] && continue
    name=$(basename "$app")
    grep -qE '^import "style' "$app"*.qml 2>/dev/null || continue
    [ "$app/style" -ef "$here" ]
    check "$name links style/"
    found=""
    for file in "$app"*.qml; do
        [ -L "$file" ] && continue
        while read -r line; do found+="$(basename "$file"):$line"$'\n'; done < <(literals "$file")
    done
    if [ -z "$found" ]; then pass "$name writes no number of its own"
    else fail "$name writes no number of its own" "${found%$'\n'}"; fi
done

test_summary style
