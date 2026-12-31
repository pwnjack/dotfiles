#!/bin/bash
# Text from outside is drawn as plain text. Qt's default (Text.AutoText) reads
# a string that looks like markup as markup, and an <img> in it is fetched: a
# calendar invitation, a Wi-Fi network in range, a page playing sound or a
# Bluetooth device could restyle a card or make it call an address.
#   - a Text or Label whose text names one of the outside fields below sets
#     `textFormat`, on its own line or beside the text;
#   - Text.StyledText is only for strings this repo builds and escapes itself.
# shortcut: matches field names, not where a value came from; add a field here
# when a card starts to show a new one.
set -uo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$here/../scripts/lib/assert.sh"

fields='modelData\.(title|location|ssid|name)|e(vent)?\.title|(app|device|calendar)\.(name|label|title)|route\.label'
fields+='|entry\.(name|text)|controller\.(failure|hint|title)|hoveredLink|row\.modelData|info\.(title|artist|album|place)|displayText|addError|soundError|controller\.(problem|status)|\.reason|item\.row\.(title|detail)|preview\.text|model\.(error|account)'
# unmarked <file> -- the lines of <file> that draw an outside field with no
# textFormat in the same element.
unmarked() {
    awk -v fields="$fields" '
        function depth(s,   t) { t = s; return gsub(/\{/, "", t) - gsub(/\}/, "", s) }
        !open && /(^|[^A-Za-z])(Text|Label)[ \t]*\{/ { open = 1; level = 0; bad = 0; marked = 0 }
        open {
            if ($0 ~ /textFormat:/) marked = 1
            if (match($0, /(^|[ \t;{])text:.*/) && substr($0, RSTART) ~ fields) { bad = FNR; line = $0 }
            level += depth($0)
            if (level <= 0) { if (bad && !marked) print bad ":" line; open = 0 }
        }' "$1"
}

probe=$(mktemp) || exit 1
trap 'rm -f "$probe"' EXIT
printf 'Text {\n    text: row.event.title\n}\n' > "$probe"
assert_contains "$(unmarked "$probe")" "2:" "an unmarked outside field is found"
printf 'Text {\n    textFormat: Text.PlainText\n    text: row.event.title\n}\n' > "$probe"
assert_eq "$(unmarked "$probe")" "" "a marked one passes"

for file in "$here"/*/*.qml; do
    [ -L "$file" ] && continue
    assert_eq "$(unmarked "$file")" "" "${file#"$here"/}: outside text is plain"
done
styled=$(grep -l '\(Text\|TextEdit\)\.\(StyledText\|RichText\|MarkdownText\)' "$here"/*/*.qml | sed "s|^$here/||" | sort | tr '\n' ' ')
assert_eq "$styled" "ai-chat/Prose.qml keybinds-overlay/SectionBlock.qml updates/SummaryView.qml " "only the three known elements draw markup"

test_summary plain-text
