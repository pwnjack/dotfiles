#!/bin/bash
#
# Render the shared matugen palette in both formats used under hypr/:
#
#   colors.lua   -> Hyprland 0.55+
#   colors.conf  -> hyprlock (which still uses Hyprlang)
#
# Both tracked paths are symlinks into ~/.cache/wal. Producing both files here
# keeps a fresh checkout valid even when matugen itself is not installed yet.

set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"

# shellcheck source=scripts/theming/palette.sh
. "$config_dir/scripts/theming/palette.sh"
wal_begin

foreground="${wal[7]#\#}"
background="${wal[0]#\#}"

{
    printf '%s = rgba(%sCC)\n' '$foreground' "$foreground"
    printf '%s = rgb(%s)\n\n' '$foregroundfull' "$foreground"
    printf '%s = rgba(%sCC)\n' '$background' "$background"
} | wal_write "$cache_dir/colors-hyprland.conf"
[ $? -lt 2 ] || exit 1   # 1 means unchanged

{
    echo 'return {'
    printf '    foreground_full = "rgb(%s)",\n' "$foreground"
    echo '}'
} | wal_write "$cache_dir/colors-hyprland.lua"
[ $? -lt 2 ] || exit 1   # 1 means unchanged

# A running Hyprland picks up the new module on reload.
if command -v hyprctl >/dev/null 2>&1; then
    hyprctl reload >/dev/null 2>&1 || true
fi

exit 0
