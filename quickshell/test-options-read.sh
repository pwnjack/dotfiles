#!/bin/bash
# The lock screen and the desktop clock read options/ with a small `Option` of
# their own. Runs each one in the real Quickshell, without a window, and checks
# that the value is there when onLoaded runs: bound to text() it was still empty
# then, and both ignored the main monitor, the clock's font and 12-hour time.
set -uo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$here/../scripts/lib/assert.sh"
if ! command -v qs >/dev/null 2>&1; then echo '  skip: options in the lock and the clock (quickshell is not installed)'; exit 0; fi

tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/run" "$tmp/options" "$tmp/home"
chmod 700 "$tmp/run"
echo 12h > "$tmp/options/clock"
for name in lock desktop-clock; do
    shell="$here/$name/shell.qml"
    {
        printf 'import QtQuick\nimport Quickshell\nimport Quickshell.Io\nShellRoot {\n    id: root\n'
        printf '    readonly property string configDir: "%s"\n    property bool twelve: false\n' "$tmp"
        printf '    QtObject { id: host; property bool twelve: false }\n'
        awk '/^    component Option:/ { on = 1 } on { print; if (/^    }$/ || /}$/ && /^    component/) exit }' "$shell"
        grep '^    Option { file: "clock";' "$shell"
        printf '    Timer { interval: 100; running: true; onTriggered: { console.warn("twelve=" + (root.twelve || host.twelve)); Qt.quit(); } }\n}\n'
    } > "$tmp/shell.qml"
    said=$(HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" QT_QPA_PLATFORM=offscreen timeout 20 qs -p "$tmp/shell.qml" 2>&1)
    assert_contains "$said" 'twelve=true' "$name has an option's value as soon as it is loaded"
done
test_summary options-read
