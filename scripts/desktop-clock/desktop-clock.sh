#!/bin/bash
#
# The one owner of the desktop clock (quickshell/desktop-clock): nothing else
# starts or stops it.
#
#   start    at login: show the clock if options/desktop-clock says so
#   apply    after a setting changed: start it, or stop it when disabled
#   hide     the lock screen draws the clock itself; hide this one meanwhile
#   show     and bring it back
#
# The running clock follows its font, 12/24 h, main monitor and palette files by
# itself. Does nothing when quickshell is not installed.
#
set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/desktop-clock"
entry="$config_dir/quickshell/desktop-clock/shell.qml"

usage() { echo "usage: ${0##*/} start|apply|hide|show" >&2; exit 2; }
case "${1:-}" in
    start | apply | hide | show) ;;
    # The eww colour script asks for this. An update of a separate copy leaves
    # it in ~/.config, and a failure here would toast on every new wallpaper.
    reload) exit 0 ;;
    *) usage ;;
esac
command -v qs >/dev/null 2>&1 || exit 0

# Fd 9 is the lock below: the clock must not inherit it, nor the caller's pipes
# (the settings panel waits for them to close).
clock() { timeout -k 1 5 qs -p "$entry" "$@" </dev/null >/dev/null 2>&1 9>&-; }
up() { clock ipc call clock ping; }

case "$1" in
    hide) clock ipc call clock cover; exit 0 ;;
    show) clock ipc call clock uncover; exit 0 ;;
esac

# shellcheck source=scripts/lib/options.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/options.sh"

# A missing live option falls back to its tracked default: at the first login
# the overlay sync renders options/ in the background, possibly after this runs.
file="$config_dir/options/desktop-clock"
[ -e "$file" ] || file="$config_dir/defaults/options/desktop-clock"

mkdir -p "$cache_dir" || exit 1
exec 9>"$cache_dir/desktop-clock.lock"
command -v flock >/dev/null 2>&1 && flock 9

# The clock used to be an eww widget. One still running from before an update
# would be a second clock.
pkill -xu "$(id -u)" -f "eww --config $config_dir/eww .*"

if [ "$(option "$file")" != enabled ]; then
    clock kill
    exit 0
fi
up && exit 0
# Drawn by the processor: two lines of text once a minute do not repay the
# memory of a graphics context. MALLOC_CONF: see qs_lean in qs-launch.sh, and
# not --daemonize: see qs_start there.
MALLOC_CONF=thp:never,narenas:1 QT_QUICK_BACKEND=software setsid qs -p "$entry" --no-duplicate </dev/null >"$cache_dir/session.log" 2>&1 9>&- &
pid=$!
for ((i = 0; i < 100; i++)); do
    up && exit 0
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.05
done
up && exit 0
echo "desktop-clock: the clock did not start, see $cache_dir/session.log" >&2
exit 1
