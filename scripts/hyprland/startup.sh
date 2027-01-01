#!/bin/bash
#
# Hyprland Startup Script
# Handles conditional startup actions based on configuration flags
#

# Render this machine's settings in the background, so it never delays the
# lock below; failures are left for the doctor (check_state).
bash "$HOME/.config/scripts/state/overlay.sh" sync >/dev/null 2>&1 &

# Give a new account the GTK theme, icons and dark preference; choices stay.
bash "$HOME/.config/scripts/settings/gtk-defaults.sh" >/dev/null 2>&1 &

# Waybar can come up without its window when Hyprland is slow at first.
bash "$HOME/.config/scripts/waybar/ensure-shown.sh" >/dev/null 2>&1 &

# shellcheck source=scripts/lib/options.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/options.sh"

# Lock the screen after an autologin, through the one lock path. It runs in the
# foreground until the user unlocks, so nothing below starts before then.
if [ "$(option "$HOME/.config/options/autologin")" = enabled ]; then
    command -v hyprlock >/dev/null 2>&1 && bash "$HOME/.config/scripts/hyprland/lock.sh"
fi

if [ "$(option "$HOME/.config/options/protonvpn")" = enabled ]; then
    if command -v protonvpn-app >/dev/null 2>&1; then
        protonvpn-app >/dev/null 2>&1 &
    fi
fi

# The desktop clock when options/desktop-clock says so, in the background so it
# never delays login.
bash "$HOME/.config/scripts/desktop-clock/desktop-clock.sh" start >/dev/null 2>&1 &
