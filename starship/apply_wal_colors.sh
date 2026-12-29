#!/bin/bash
#
# Render the starship prompt config with the matugen palette substituted in.
#
# starship has no include mechanism and no way to point one config at another,
# so the whole file is templated: starship/starship.toml.in holds the real
# content with @role_<name>@ tokens, and ~/.config/starship.toml is a
# symlink to the copy rendered here. No tracked file changes at runtime.
#
# There is nothing to reload — starship re-reads its config on every prompt,
# so an open shell picks up a new wallpaper's colors at the next prompt.
#

set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"

# shellcheck source=scripts/theming/palette.sh
. "$config_dir/scripts/theming/palette.sh"
wal_begin

template="$config_dir/starship/starship.toml.in"

[ -r "$template" ] || exit 0

wal_render "$template" "$cache_dir/starship.toml"
[ $? -lt 2 ] || exit 1   # 1 means unchanged

exit 0
