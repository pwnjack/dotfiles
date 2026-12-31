#!/bin/bash
#
# Render what the login screen needs to look like the desktop: palette, fonts,
# clock and where the desktop clock is. The greeter cannot read a home, so the
# root helper (update_sddm_root.sh) checks each line and copies it into the
# theme; update_sddm.sh runs this first, so a new wallpaper brings its colours.
#
set -uo pipefail

# setup-theme.sh installs the theme; without it there is nothing to render for.
[ -d "${SDDM_THEMES:-/usr/share/sddm/themes}/dotfiles-login" ] || exit 0

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"

# shellcheck source=scripts/theming/palette.sh
. "$config_dir/scripts/theming/palette.sh"
# shellcheck source=scripts/lib/options.sh
. "$config_dir/scripts/lib/options.sh"
wal_begin

preference() { option "$config_dir/options/$1" "$2"; }

# The main monitor's scale and the space the bar keeps, or no scale and no bar.
wanted=$(preference mainmonitor '')
read -r scale right bottom < <(hyprctl -j monitors 2>/dev/null | jq -r --arg name "$wanted" \
    '(map(select(.name == $name)) + map(select(.id == 0)))[0] // empty | "\(.scale) \(.reserved[2]) \(.reserved[3])"' 2>/dev/null)

wal_write "$cache_dir/login.conf" <<EOF
background=${wal[0]}
foreground=$(wal_readable_on "${wal[0]}")
accent=$(wal_role primary)
onAccent=$(wal_role on_primary)
error=$(wal_role error)
monoFont=$(preference font 'FiraCode Nerd Font')
clockFont=$(preference desktop-clock-font 'Adwaita Sans')
clock=$(preference clock 24h)
deskClock=$(preference desktop-clock disabled)
scale=${scale:-1}
right=${right:-0}
bottom=${bottom:-0}
EOF
[ $? -lt 2 ] || exit 1   # 1 means unchanged
