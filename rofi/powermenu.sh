#!/bin/bash
#
# Power Menu, when the Quickshell one cannot open (power-menu.sh)
# Lock, suspend, logout, reboot and shutdown. Logout, reboot and shutdown ask
# for confirmation, and the confirmation starts on No, so a double Enter is
# never destructive.
#
# Rows are Pango markup (the theme-sized glyph over a small label), so rofi reports
# the selected index (-format i) rather than the row text.
#

theme="$HOME/.config/rofi/themes/powermenu/main.rasi"

# Nerd Font glyphs, escaped so no editor can silently drop them.
lock=$'\U000F0341' suspend=$'\U000F0904' logout=$'\U000F0206' reboot=$'\uEAD2' shutdown=$'\U000F0425'
yes=$'\uF058' no=$'\uF52F'

# row GLYPH LABEL: one menu entry, glyph above its label.
row() {
    printf "%s\n<span font='11'>%s</span>|" "$1" "$2"
}

# confirmed QUESTION: true only if the user picks Yes.
confirmed() {
    local answer
    answer=$({ row "$no" No; row "$yes" Yes; } | rofi -dmenu -markup-rows -sep '|' -eh 2 -format i -no-custom \
        -theme-str 'window {width: 350px;}' \
        -theme-str 'mainbox {children: [ "message", "listview" ];}' \
        -theme-str 'listview {columns: 2; lines: 1;}' \
        -mesg "$1" \
        -theme "$theme")
    [[ "$answer" == 1 ]]
}

chosen=$({
    row "$lock" Lock
    row "$suspend" Suspend
    row "$logout" Logout
    row "$reboot" Reboot
    row "$shutdown" Shutdown
} | rofi -dmenu -markup-rows -sep '|' -eh 2 -format i -no-custom \
    -p $'\uF007'" $USER" \
    -mesg $'\U000F0954'" Uptime: $(uptime -p | sed 's/up //')" \
    -theme "$theme")

session="$HOME/.config/scripts/hyprland/session.sh"
case "$chosen" in
    0) "$session" lock ;;
    1) "$session" suspend ;;
    2) confirmed "Log out of Hyprland?" && "$session" logout ;;
    3) confirmed "Reboot now?" && "$session" reboot ;;
    4) confirmed "Shut down now?" && "$session" poweroff ;;
esac
