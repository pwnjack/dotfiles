#!/bin/bash
#
# Render the matugen palette as a Vencord theme for Vesktop.
#
# vesktop/pywal.theme.css.in holds the CSS with slot and role tokens. The
# tracked vesktop/themes/pywal.theme.css is a symlink to the copy rendered
# here, so no tracked file changes at runtime. Enable it once in Vesktop under
# Settings > Themes; which themes are on is Vesktop's own state.
#
# A running Vesktop re-reads its themes when its themes directory changes, but
# it watches the directory, not the symlink's target in the cache: writing the
# rendered file alone fires nothing. Touching the symlink itself does, so open
# windows recolour without a restart.
#

set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"

# shellcheck source=scripts/theming/palette.sh
. "$config_dir/scripts/theming/palette.sh"
wal_begin

template="$config_dir/vesktop/pywal.theme.css.in"
rendered="$cache_dir/vesktop.theme.css"
link="$config_dir/vesktop/themes/pywal.theme.css"

[ -r "$template" ] || exit 0

if wal_render "$template" "$rendered"; then
    if [ -L "$link" ]; then
        touch -h "$link"
    fi
elif [ $? -gt 1 ]; then   # 1 means unchanged
    exit 1
fi

exit 0
