#!/bin/bash
#
# Render the matugen palette for the search bar, the workspace overview, the
# desktop clock and the lock screen.
#
# The cards read the palette when they start (qs_theme in
# scripts/lib/qs-launch.sh). The search bar stays running between visits, so
# it watches this file instead and needs no reload.
#

set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"

# shellcheck source=scripts/theming/palette.sh
. "$config_dir/scripts/theming/palette.sh"
wal_begin

wal_write "$cache_dir/search.json" <<EOF
{"background": "${wal[0]}", "foreground": "$(wal_readable_on "${wal[0]}")", "accent": "$(wal_role primary)", "onAccent": "$(wal_role on_primary)", "error": "$(wal_role error)"}
EOF
[ $? -lt 2 ] || exit 1   # 1 means unchanged
