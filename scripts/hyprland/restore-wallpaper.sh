#!/bin/bash
#
# Wallpaper Restore (run at Hyprland startup, after awww-daemon)
# Re-applies the last wallpaper: a random one when options/randomwallpaper says
# so, else waypaper's saved image, else the awww cache, else the current-wallpaper
# symlink. Each source is tried only when the one before it failed.
#

# awww-daemon starts alongside this script: go on as soon as it lists a monitor
# (an answer without one has nothing to draw on, so every source below would
# fail), and after five seconds try anyway.
for ((i = 0; i < 100; i++)); do
    [ -n "$(awww query 2>/dev/null)" ] && break
    sleep 0.05
done

# shellcheck source=scripts/lib/options.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/options.sh"

# 0. Random wallpaper on startup (options/randomwallpaper = enabled)
#    waypaper --random also runs its post_command (wall.sh), so palette colours follow
if [ "$(option "$HOME/.config/options/randomwallpaper")" = enabled ] \
    && command -v waypaper >/dev/null 2>&1; then
    waypaper --random && exit 0
fi

# 1. Wallpaper saved by waypaper
wp=$(sed -n "/^wallpaper = /{s///;s|^~|$HOME|;p}" "$HOME/.config/waypaper/config.ini" 2>/dev/null)
[ -f "$wp" ] && awww img "$wp" && exit 0

# 2. Last wallpaper recorded in the awww cache for the main monitor, or for
#    any monitor when there is no preference.
# shellcheck source=scripts/lib/wallpaper.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/wallpaper.sh"
wp=$(wallpaper_from_cache "$HOME/.cache/awww")
[ -f "$wp" ] && awww img "$wp" && exit 0

# 3. Fall back to the current-wallpaper symlink (fresh installs)
wp=$(readlink -f "$HOME/.config/options/wallpaper" 2>/dev/null)
[ -f "$wp" ] && awww img "$wp"
