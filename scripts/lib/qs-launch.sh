#!/bin/bash
#
# Shared start-up for the on-demand Quickshell launchers in scripts/hyprland/.
# A launcher sources this, calls qs_launch (checks and the launch lock), asks
# a running instance with qs_ipc, exports its palette with qs_theme and its own
# settings, then ends with qs_start. Requests are serialised, and the
# Quickshell process exits when its surface closes, so nothing runs between
# visits. Run from a keybind or a Waybar click, stderr goes nowhere: every
# failure is also a notification.
#
# Sets config_dir, and cache_dir (~/.cache/<launcher name>), for the caller.
#

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/${0##*/}"
cache_dir=${cache_dir%.sh}
qs_app=Quickshell
# shellcheck source=scripts/lib/options.sh
. "${BASH_SOURCE[0]%/*}/options.sh"

# Neither a missing notify-send nor a closed stderr may stop it exiting 1.
qs_fail() {
    if command -v notify-send >/dev/null 2>&1; then notify-send -a "$qs_app" "$qs_app" "$1" 2>/dev/null || true; fi
    echo "$1" >&2 || true
    exit 1
}

# qs_launch <quickshell dir> <IPC target> <notification app> <noun>
qs_launch() {
    qs_entry="$config_dir/quickshell/$1/shell.qml" qs_target=$2 qs_app=$3 qs_noun=$4
    command -v qs >/dev/null 2>&1 || qs_fail "Install quickshell to show $qs_noun."
    command -v flock >/dev/null 2>&1 || qs_fail "flock is required for $qs_noun."
    mkdir -p "$cache_dir" || qs_fail "Cannot create $cache_dir for $qs_noun."
    exec 9>"$cache_dir/launch.lock" || qs_fail "Cannot open the lock for $qs_noun in $cache_dir."
    flock -w 10 9 || qs_fail "${qs_noun^} is still starting; try again."
}

qs_ipc() { qs -p "$qs_entry" ipc call "$qs_target" "$@" 9>&-; }

# qs_theme <PREFIX> [role...]: exports <PREFIX>_BACKGROUND, _FOREGROUND,
# _ACCENT, _ON_ACCENT, one <PREFIX>_<ROLE> per extra role, and <PREFIX>_FONT.
# Tested as a condition: under set -e a failure inside $(...) would end the
# launcher silently. A palette that was never generated reads as palette.sh's
# fallback; only a failing helper leaves nothing exported, and then the QML
# uses its built-in colours.
qs_theme() {
    local prefix=$1 name value font foreground accent on_accent
    shift
    # shellcheck source=scripts/theming/palette.sh
    source "$config_dir/scripts/theming/palette.sh" || qs_fail "Cannot load the theme palette for $qs_noun."
    local -a wal
    # shellcheck disable=SC2034  # read by role_load and wal_role
    local -A role=()
    local -a extra=()
    if wal_load && role_load && foreground=$(wal_readable_on "${wal[0]}") \
        && accent=$(wal_role primary) && on_accent=$(wal_role on_primary); then
        for name; do
            value=$(wal_role "$name") || { extra=(); break; }
            extra+=("${prefix}_${name^^}=$value")
        done
        export "${prefix}_BACKGROUND=${wal[0]}" "${prefix}_FOREGROUND=$foreground" \
            "${prefix}_ACCENT=$accent" "${prefix}_ON_ACCENT=$on_accent" "${extra[@]}"
    fi
    font=$(option "$config_dir/options/font")
    export "${prefix}_FONT=$font"
}

# qs_anchor <PREFIX>: exports <PREFIX>_CURSOR_X and <PREFIX>_BAR_POSITION for
# a bar popover. Waybar does not say where on the module the click landed; the
# cursor does. The x is empty when it cannot be read: any number, negative ones
# too, is a position. Under set -e a failing $(...) inside export does not end
# the launcher: export's own status wins.
qs_anchor() {
    export "$1_CURSOR_X=$(hyprctl cursorpos -j 2>/dev/null | jq -r '.x // empty' 2>/dev/null || true)" \
        "$1_BAR_POSITION=$(option "$config_dir/options/bar-position" top)"
}

# qs_clock <PREFIX>: exports <PREFIX>_CLOCK (12h or 24h, as the bar shows it)
# and <PREFIX>_LOCALE, the session's time locale without its encoding.
qs_clock() {
    local locale=${LC_ALL:-${LC_TIME:-${LANG:-en_US.UTF-8}}}
    export "$1_CLOCK=$(option "$config_dir/options/clock" 24h)" "$1_LOCALE=${locale%%.*}"
}

qs_start() {
    local attempt pid
    # Not --daemonize: it forks after Qt started its D-Bus thread, and a card
    # that never uses D-Bus then waits for that thread for ever when it quits.
    setsid qs -p "$qs_entry" --no-duplicate </dev/null >"$cache_dir/session.log" 2>&1 9>&- &
    pid=$!
    # Hold the lock until IPC answers, so a quick second press closes this
    # instance instead of racing a second start.
    for ((attempt = 0; attempt < 100; attempt++)); do
        if qs_ipc ping >/dev/null 2>&1; then return 0; fi
        if ! kill -0 "$pid" 2>/dev/null; then
            if qs_ipc ping >/dev/null 2>&1; then return 0; fi
            qs_fail "${qs_noun^} failed to start; see $cache_dir/session.log"
        fi
        sleep 0.05
    done
    qs_fail "${qs_noun^} did not answer; see $cache_dir/session.log"
}
