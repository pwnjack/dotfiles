#!/bin/bash
#
# Render the matugen palette as a btop theme.
#
# btop reads themes from ~/.config/btop/themes/, and btop.conf selects this one
# with color_theme = "pywal". The tracked btop/themes/pywal.theme is a symlink
# to the file written here, so no tracked file changes at runtime.
#
# Running instances get SIGUSR2, btop's hot reload (the same as Ctrl+R): it
# re-reads btop.conf and the themes and redraws. Options changed in btop's menu
# but not yet saved (btop writes them on exit) revert, as they do with Ctrl+R.
#
# main_bg is emitted empty on purpose. btop treats an empty value as "use the
# terminal default", which is what btop.conf's theme_background = false relies
# on to let ghostty's transparency through.
#
# The primary tones run dark to light in start -> mid -> end triples.
# The four memory meters use different tone offsets so they remain
# distinguishable. Highlights and the CPU outline use the primary role.
#

set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"

# shellcheck source=scripts/theming/palette.sh
. "$config_dir/scripts/theming/palette.sh"
wal_begin

# start mid end, one triple per meter.
_btop_gradient() {
    printf 'theme[%s_start]="%s"\ntheme[%s_mid]="%s"\ntheme[%s_end]="%s"\n' \
        "$1" "$2" "$1" "$3" "$1" "$4"
}

{
    echo "# Automatically generated from the matugen palette - do not edit manually"
    echo

    echo "theme[main_bg]=\"\""
    echo "theme[main_fg]=\"${wal[7]}\""
    echo "theme[title]=\"${wal[7]}\""
    echo "theme[hi_fg]=\"${role[primary]}\""
    echo "theme[selected_bg]=\"${role[secondary_container]}\""
    echo "theme[selected_fg]=\"${role[on_secondary_container]}\""
    echo "theme[inactive_fg]=\"${wal[8]}\""
    echo "theme[graph_text]=\"${wal[6]}\""
    echo "theme[meter_bg]=\"${wal[8]}\""
    echo "theme[proc_misc]=\"${wal[5]}\""
    echo

    # Newer btop keys, absent from most bundled themes. Without them btop 1.4.7
    # logs "Missing color value" and falls back to its built-in defaults, which
    # are off-palette. Highlight backgrounds take the dark background as their
    # text color so they stay legible on any wallpaper.
    echo "theme[followed_bg]=\"${role[primary]}\""
    echo "theme[followed_fg]=\"${wal[0]}\""
    echo "theme[proc_banner_bg]=\"${wal[3]}\""
    echo "theme[proc_banner_fg]=\"${wal[0]}\""
    echo "theme[proc_follow_bg]=\"${wal[2]}\""
    echo "theme[proc_pause_bg]=\"${role[error]}\""
    echo

    # Box outlines, one palette step apart so the four boxes stay readable.
    echo "theme[cpu_box]=\"${role[primary]}\""
    echo "theme[mem_box]=\"${wal[2]}\""
    echo "theme[net_box]=\"${wal[5]}\""
    echo "theme[proc_box]=\"${wal[3]}\""
    echo "theme[div_line]=\"${wal[8]}\""
    echo

    _btop_gradient temp      "${role[primary_t40]}" "${role[primary_t60]}" "${role[primary_t80]}"
    _btop_gradient cpu       "${role[primary_t40]}" "${role[primary_t60]}" "${role[primary_t90]}"
    _btop_gradient free      "${role[primary_t30]}" "${role[primary_t50]}" "${role[primary_t70]}"
    _btop_gradient cached    "${role[primary_t50]}" "${role[primary_t70]}" "${role[primary_t90]}"
    _btop_gradient available "${role[primary_t40]}" "${role[primary_t70]}" "${role[primary_t95]}"
    _btop_gradient used      "${role[primary_t60]}" "${role[primary_t80]}" "${role[primary_t95]}"
    _btop_gradient download  "${role[primary_t40]}" "${role[primary_t60]}" "${role[primary_t80]}"
    _btop_gradient upload    "${role[primary_t50]}" "${role[primary_t70]}" "${role[primary_t90]}"
    _btop_gradient process   "${role[primary_t40]}" "${role[primary_t60]}" "${role[primary_t90]}"
} | wal_write "$cache_dir/btop.theme"
[ $? -lt 2 ] || exit 1   # 1 means unchanged

pkill -USR2 -x btop 2>/dev/null

exit 0
