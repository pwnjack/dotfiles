#!/bin/bash
#
# Tests for the cursor size hypr/config/setup/envvars.lua exports: the one the
# settings panel saved in gtk-3.0/settings.ini, so a login does not undo it.
# Runs it with a stub hl; it never touches the real config.
#
set -uo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/assert.sh
. "$HERE/../../scripts/lib/assert.sh"

command -v lua >/dev/null 2>&1 || { echo 'skip: envvars.lua tests (lua is not installed)'; exit 0; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/.config/gtk-3.0"
ini="$TMP/.config/gtk-3.0/settings.ini"

sizes() {
    HOME="$TMP" lua - "$HERE/../config/setup/envvars.lua" <<'LUA'
local seen = {}
hl = { env = function(name, value) seen[name] = value end }
dofile(arg[1])({ cursorTheme = "T", browser = "b", terminal = "t", editor = "e" })
print(seen.XCURSOR_SIZE .. " " .. seen.HYPRCURSOR_SIZE)
LUA
}

assert_eq "$(sizes)" "24 24" "no GTK settings yet: the default size"
printf '[Settings]\ngtk-theme-name=X\ngtk-cursor-theme-size=40\ngtk-xft-dpi=98304\n' > "$ini"
assert_eq "$(sizes)" "40 40" "the saved size reaches both variables"
printf 'gtk-cursor-theme-size=32\r\n' > "$ini"
assert_eq "$(sizes)" "32 32" "a CRLF file, with the key on its first line"
printf '[Settings]\n#gtk-cursor-theme-size=40\ngtk-cursor-theme-size=\n' > "$ini"
assert_eq "$(sizes)" "24 24" "a comment or an empty value means the default"

test_summary envvars
