#!/bin/bash
#
# Fill in the GTK theme, icon theme and dark preference that this account never
# chose, from this machine's GTK settings.
#
# On Wayland GTK, libadwaita and the settings portal take these from gsettings,
# not from settings.ini. On a new account gsettings is empty, so every GTK app
# would open light, with Adwaita icons, whatever settings.ini says. A key that
# already has a value is a choice (the settings panel writes gsettings) and is
# never touched, "default" included.
#
# Runs at every login from scripts/hyprland/startup.sh. Does nothing without
# dconf and gsettings.
#
set -uo pipefail

command -v dconf >/dev/null 2>&1 && command -v gsettings >/dev/null 2>&1 || exit 0

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
schema=org.gnome.desktop.interface

# The first login may get here before the overlay sync has rendered the live file.
ini="$config_dir/gtk-4.0/settings.ini"
[ -r "$ini" ] || ini="$config_dir/defaults/gtk-4.0/settings.ini"
[ -r "$ini" ] || exit 0

ini_value() {   # ini_value <key>
    local line value=''
    while IFS= read -r line || [ -n "$line" ]; do
        [[ "$line" == "$1="* ]] && value=${line#*=}
    done < "$ini"
    printf '%s' "${value%$'\r'}"
}

failed=0
fill() {   # fill <gsettings key> <value>
    local current
    [ -n "$2" ] || return 0
    # dconf prints nothing for a key nobody has set; gsettings would print the
    # schema's default. An error is not "unset".
    current=$(dconf read "/org/gnome/desktop/interface/$1" 2>/dev/null) || { failed=1; return; }
    [ -z "$current" ] || return 0
    gsettings set "$schema" "$1" "$2" || failed=1
}

fill gtk-theme "$(ini_value gtk-theme-name)"
fill icon-theme "$(ini_value gtk-icon-theme-name)"
case "$(ini_value gtk-application-prefer-dark-theme)" in
    true | 1) fill color-scheme prefer-dark ;;
esac

exit "$failed"
