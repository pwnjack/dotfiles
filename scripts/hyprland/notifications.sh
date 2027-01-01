#!/bin/bash
#
# The one owner of notifications and the password prompt (polkit agent).
# options/quickshell-notifications picks who does both: "enabled" is
# quickshell/notifications, anything else SwayNC and mate-polkit.
#
#   run      at login: start the chosen pair and stay, to restart the
#            Quickshell one when it dies. After 3 deaths in 30 s, or when it
#            does not come up, SwayNC and mate-polkit take over until the next
#            login or `apply`.
#   apply    after the option changed: switch over now
#   toggle   open or close the list (Super+Shift+N, the bar's bell)
#   bar      Waybar's bell: a JSON line now and on every change
#   hold     exit 0 when the Quickshell one is in charge, once it has answered:
#            swaync.service asks before it starts for a notification sent first,
#            and D-Bus hands that notification to whoever takes the name meanwhile
#
set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
run_dir="${XDG_RUNTIME_DIR:-/tmp}/notifications"
entry="$config_dir/quickshell/notifications/shell.qml"
agent=${POLKIT_AGENT:-/usr/lib/mate-polkit/polkit-mate-authentication-agent-1}
respawn="$config_dir/scripts/hyprland/respawn.sh"

case "${1:-}" in
    run | apply | toggle | bar | hold) ;;
    *) echo "usage: ${0##*/} run|apply|toggle|bar|hold" >&2; exit 2 ;;
esac
# shellcheck source=scripts/lib/options.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/options.sh"

# At the first login options/ may not be rendered yet: then the tracked default.
wanted() {
    local file="$config_dir/options/quickshell-notifications"
    [ -e "$file" ] || file="$config_dir/defaults/options/quickshell-notifications"
    [ "$(option "$file")" = enabled ] && [ -f "$entry" ] && command -v qs >/dev/null 2>&1
}
ours() { wanted && [ ! -e "$run_dir/fell-back" ]; }
# Fd 8 is the lock below; what we start must not keep it.
ask() { timeout -k 1 5 qs -p "$entry" ipc call notifications "$@" </dev/null 2>/dev/null 8>&-; }

# The kernel keeps 15 characters of a name.
stop_old() {
    local name
    for name in swaync "${agent##*/}"; do pkill -xu "$UID" "${name:0:15}" 2>/dev/null; done
    # The names on the bus must be free before ours asks for them.
    for _ in {1..40}; do
        pgrep -xu "$UID" swaync >/dev/null 2>&1 || pgrep -xu "$UID" "$(printf '%.15s' "${agent##*/}")" >/dev/null 2>&1 || return 0
        sleep 0.05
    done
}
start_old() {
    setsid "$respawn" swaync </dev/null >/dev/null 2>&1 8>&- &
    setsid "$respawn" "$agent" </dev/null >/dev/null 2>&1 8>&- &
}
stop_ours() {
    local pid
    { read -r pid < "$run_dir/pid"; } 2>/dev/null && [[ $pid =~ ^[0-9]+$ ]] \
        && [[ $(tr '\0' ' ' 2>/dev/null < "/proc/$pid/cmdline") == *notifications.sh\ run* ]] && kill "$pid" 2>/dev/null
    timeout 5 qs -p "$entry" kill >/dev/null 2>&1 8>&-
    for _ in {1..40}; do ask ping >/dev/null || return 0; sleep 0.05; done
}
compositor_alive() {
    local socket=${WAYLAND_DISPLAY:-}
    [[ -z $socket || $socket == /* ]] || socket="${XDG_RUNTIME_DIR:-/run/user/$UID}/$socket"
    [ -n "$socket" ] && [ -S "$socket" ]
}
# The bell's command differs, and Waybar starts it only when it loads. While both
# sides start it can lose its window, as at login: ensure-shown.sh brings it back.
renew_bar() {
    pgrep -xu "$UID" waybar >/dev/null 2>&1 || return 0
    # shellcheck disable=SC2016
    setsid bash -c '"$1/waybar.sh"; exec "$1/ensure-shown.sh"' _ "$config_dir/scripts/waybar" </dev/null >/dev/null 2>&1 8>&- &
}

case "$1" in
    hold)
        for _ in {1..100}; do
            ours || exit 1
            ask ping >/dev/null && exit 0
            sleep 0.1
        done
        exit 0 ;;
    toggle)
        # Right after an update SwayNC still runs until the next login.
        ours && ask toggle >/dev/null && exit 0
        exec swaync-client -t -sw ;;
    bar)
        ours || exec swaync-client -swb
        mkdir -p "$run_dir"
        [ -e "$run_dir/bar.json" ] || printf '{"text":"0","alt":"none","class":"none","tooltip":"No notifications"}\n' > "$run_dir/bar.json"
        # The file is replaced whole, which tail follows by name without waking otherwise.
        exec tail -q -n 1 -F "$run_dir/bar.json" 2>/dev/null ;;
    apply)
        mkdir -p "$run_dir"
        rm -f "$run_dir/fell-back"
        if wanted; then
            ask ping >/dev/null && exit 0
            setsid "$0" run </dev/null >/dev/null 2>&1 &
            for _ in {1..100}; do
                ask ping >/dev/null && break
                [ ! -e "$run_dir/fell-back" ] || break
                sleep 0.1
            done
            renew_bar
            [ ! -e "$run_dir/fell-back" ] && ask ping >/dev/null
            exit
        fi
        stop_ours
        start_old
        renew_bar
        exit 0 ;;
esac

# --- run
mkdir -p "$run_dir"
chmod 700 "$run_dir"
exec 8>"$run_dir/lock"
# One that was told to stop may need a moment to go.
flock -w 5 8 || exit 0
echo $$ > "$run_dir/pid"
rm -f "$run_dir/fell-back" "$run_dir/bar.json"
if ! wanted; then
    start_old
    exit 0
fi

child=''
trap '[ -z "$child" ] || kill "$child" 2>/dev/null; exit 0' TERM INT HUP
starts=()
while :; do
    recent=()
    for at in "${starts[@]}"; do (( EPOCHSECONDS - at < 30 )) && recent+=("$at"); done
    starts=("${recent[@]}")
    (( ${#starts[@]} < 3 )) || break
    starts+=("$EPOCHSECONDS")
    stop_old
    # Drawn by the processor, like the desktop clock: a few cards now and then do
    # not repay the memory of a graphics context. MALLOC_CONF: qs_lean in qs-launch.sh; the
    # decay times give a picture's memory back at once, not at the next one.
    MALLOC_CONF=thp:never,narenas:1,dirty_decay_ms:0,muzzy_decay_ms:0 QT_QUICK_BACKEND=software \
        qs -p "$entry" --no-duplicate </dev/null >"$run_dir/session.log" 2>&1 8>&- &
    child=$!
    wait "$child"
    status=$?
    child=''
    # Told to stop (`qs kill` ends with 0), or the session is over.
    case $status in 0 | 129 | 130 | 141 | 143) exit 0 ;; esac
    compositor_alive || exit 0
    logger -t notifications "the Quickshell notifications ended with status $status" 2>/dev/null || true
    sleep "${NOTIFICATIONS_DELAY:-1}"
    compositor_alive || exit 0
done

: > "$run_dir/fell-back"
cp -f "$run_dir/session.log" "$run_dir/failed.log" 2>/dev/null
start_old
renew_bar
for _ in {1..40}; do pgrep -xu "$UID" swaync >/dev/null 2>&1 && break; sleep 0.1; done
notify-send -a Notifications 'SwayNC took over' "The new notifications and password prompt stopped working. What they said is in $run_dir/failed.log" 2>/dev/null
exit 0
