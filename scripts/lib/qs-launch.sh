#!/bin/bash
#
# Shared start-up for the on-demand Quickshell launchers in scripts/hyprland/.
# A launcher sources this, calls qs_launch (checks and the launch lock), asks
# a running instance with qs_ipc, exports its own settings, then ends with
# qs_start. Colours and fonts are quickshell/style/Theme.qml's. Requests are serialised, and the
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

# qs_ask <function> [args...]: one call to the running instance; fails when
# there is none.
qs_ask() { qs -p "$qs_entry" ipc call "$qs_target" "$@" 9>&-; }

# qs_ipc: the same, for a launcher's first question. When the process qs_start
# noted in $cache_dir/pid has ended, the answer is no, without starting qs to
# hear it (a tenth of a panel's opening). No note, or a number that some other
# process has by now, means asking.
qs_ipc() {
    local pid=''
    { IFS= read -r pid < "$cache_dir/pid"; } 2>/dev/null || true
    if [[ $pid =~ ^[0-9]+$ && ! -e /proc/$pid ]]; then return 1; fi
    qs_ask "$@"
}

# qs_lean: for what stays running all day, before qs_start. Arch keeps
# transparent huge pages on for every program, and Quickshell's allocator
# (jemalloc) then holds 2 MB pages for a few KB each: the hidden search bar
# took 117 MB that way and takes 47 MB with these, the desktop clock 70 and 41.
# SearchRoot.qml takes it back out for the apps the search bar starts.
qs_lean() { export MALLOC_CONF=thp:never,narenas:1; }

# qs_anchor <PREFIX>: exports <PREFIX>_CURSOR_X and <PREFIX>_BAR_POSITION for
# a bar popover. Waybar does not say where on the module the click landed; the
# cursor does. The x is empty when it cannot be read: any number, negative ones
# too, is a position. Under set -e a failing $(...) inside export does not end
# the launcher: export's own status wins.
qs_anchor() {
    local at
    at=$(hyprctl cursorpos -j 2>/dev/null) || at=
    if [[ $at =~ \"x\":[[:space:]]*(-?[0-9]+) ]]; then at=${BASH_REMATCH[1]}; else at=; fi
    export "$1_CURSOR_X=$at" \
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
    printf '%s\n' "$pid" > "$cache_dir/pid" || true
    # Hold the lock until IPC answers, so a quick second press closes this
    # instance instead of racing a second start.
    for ((attempt = 0; attempt < 100; attempt++)); do
        if qs_ask ping >/dev/null 2>&1; then return 0; fi
        if ! kill -0 "$pid" 2>/dev/null; then
            # One started in another way is there already: forget this number.
            rm -f "$cache_dir/pid"
            if qs_ask ping >/dev/null 2>&1; then return 0; fi
            qs_fail "${qs_noun^} failed to start; see $cache_dir/session.log"
        fi
        sleep 0.05
    done
    qs_fail "${qs_noun^} did not answer; see $cache_dir/session.log"
}
