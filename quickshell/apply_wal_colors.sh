#!/bin/bash
#
# Render the matugen palette for every Quickshell panel, the desktop clock and
# the lock screen. They watch this file (quickshell/style/Theme.qml for the
# panels), so nothing needs a reload. green, yellow and blue colour code in the
# AI sidebar.
#

set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"

# shellcheck source=scripts/theming/palette.sh
. "$config_dir/scripts/theming/palette.sh"
wal_begin

wal_write "$cache_dir/search.json" <<EOF
{"background": "${wal[0]}", "foreground": "$(wal_readable_on "${wal[0]}")", "accent": "$(wal_role primary)", "onAccent": "$(wal_role on_primary)", "error": "$(wal_role error)", "green": "${wal[2]}", "yellow": "${wal[3]}", "blue": "${wal[4]}"}
EOF
[ $? -lt 2 ] || exit 1   # 1 means unchanged
