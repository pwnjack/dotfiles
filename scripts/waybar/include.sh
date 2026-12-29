#!/bin/bash
#
# Shared by the scripts that render a Waybar include from options/
# (clock-format.sh, bar-modes.sh). Sourced, never executed.
#

# include_write <file> -- replaces <file> with stdin through a rename, creating
# its directory, so Waybar never reads it half-written. Expects `set -e` in the
# caller: a failure ends the render and keeps the old include.
include_write() {
    local tmp
    mkdir -p "${1%/*}"
    tmp=$(mktemp "$1.XXXXXX")
    if cat > "$tmp" && mv -f "$tmp" "$1"; then return 0; fi
    rm -f "$tmp"
    return 1
}

# bar_reload [--no-reload] -- makes a running bar read its new includes.
# Through waybar.sh, never a bare USR2: Proton VPN's tray icon does not
# re-register after one, and waybar.sh restores it. Only a running bar is
# reloaded -- waybar.sh would start one, and a settings change must not bring
# back a bar the user toggled off.
bar_reload() {
    if [[ ${1:-} != --no-reload ]] && pgrep -x waybar >/dev/null 2>&1; then
        bash "$(dirname -- "${BASH_SOURCE[0]}")/waybar.sh" || true
    fi
}
