#!/bin/bash
# The one way the power menus end or pause the session: the Quickshell one and
# its Rofi fallback ask, this does. It asks nothing itself.
#   session.sh lock|suspend|logout|reboot|poweroff
set -uo pipefail
scripts="${XDG_CONFIG_HOME:-$HOME/.config}/scripts"

fail() {
    if command -v notify-send >/dev/null 2>&1; then notify-send -a "Power menu" "Power menu" "$1" 2>/dev/null || true; fi
    echo "$1" >&2
    exit 1
}

# Lock goes through lock.sh, the one lock path. Suspend goes through hypridle,
# whose before_sleep_cmd locks the session the same way. When it is not running
# (it crashed too often, or was stopped) the machine would wake up unlocked:
# lock here first, then give the lock screen a moment to cover it. A missing
# one never stops the suspend.
suspend() {
    if ! pgrep -xu "$(id -u)" hypridle >/dev/null; then
        setsid -f "$scripts/hyprland/lock.sh" --at-once </dev/null >/dev/null 2>&1
        for _ in {1..20}; do
            "$scripts/hyprland/lock.sh" --status && break
            sleep 0.1
        done
        sleep 0.5
    fi
    systemctl suspend || fail "Could not go to sleep."
}

# The rest end the session, and systemd would only SIGTERM a running recorder,
# which may lose the clip: save it first, bounded so a stuck recorder cannot
# hold the menu.
stop_recording() { timeout -k 1 12 "$scripts/capture/record.sh" stop; }

case "${1:-}" in
    lock) exec "$scripts/hyprland/lock.sh" ;;
    suspend) suspend ;;
    logout) stop_recording; hyprctl dispatch 'hl.dsp.exit()' || fail "Could not log out." ;;
    reboot) stop_recording; systemctl reboot || fail "Could not restart." ;;
    poweroff) stop_recording; systemctl poweroff || fail "Could not shut down." ;;
    *) echo "Usage: session.sh lock|suspend|logout|reboot|poweroff" >&2; exit 2 ;;
esac
