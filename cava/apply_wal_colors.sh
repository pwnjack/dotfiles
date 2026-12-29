#!/bin/bash
#
# Render cava's config with the matugen palette substituted in.
#
# cava has a theme mechanism (`theme = '<name>'` reading cava's themes directory),
# which would have been the natural fit here. It is unusable: cava 0.10.7
# corrupts the heap and aborts with "free(): invalid next size" on any vertical
# `gradient`, in a theme file or in the main config, at every stop count.
# Its own bundled themes/solarized_dark crashes it the same way, so this is
# upstream. horizontal_gradient is unaffected and is what the template uses.
#
# So the whole config is templated instead: cava/config.in holds the real
# content with @role_<name>@ tokens, and cava/config is a symlink to the rendered
# copy in the cache. No tracked file changes at runtime.
#

set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"

# shellcheck source=scripts/theming/palette.sh
. "$config_dir/scripts/theming/palette.sh"
wal_begin

template="$config_dir/cava/config.in"

[ -r "$template" ] || exit 0

wal_render "$template" "$cache_dir/cava-config"
[ $? -lt 2 ] || exit 1   # 1 means unchanged

# Colors-only reload for any running cava. SIGUSR1 would reload the whole
# config, which also reinitialises audio capture.
pkill -USR2 -x cava 2>/dev/null

exit 0
