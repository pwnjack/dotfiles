#!/bin/bash
#
# Lock the session. The one lock path: Super+L, the power menu and hypridle's
# lock_cmd (so idle and before-sleep too, which go through loginctl
# lock-session) all run this. It returns once the session is unlocked.
#   lock.sh [--at-once] [--grace N]  lock; --at-once shows no opening movement
#                      (before sleep), --grace lets a key or the mouse dismiss
#                      the lock for N seconds (the idle lock)
#   lock.sh --status   exit 0 while the session is locked
#
# options/quickshell-lock picks the screen: "enabled" is quickshell/lock,
# anything else hyprlock. hyprlock is always the net under the new one: when it
# does not start, does not cover the screen in time, crashes or stops
# answering, it is killed and hyprlock takes the same lock over. Hyprland keeps
# the session locked in between (misc:allow_session_lock_restore lets the
# second one in). Only exit code 10 of the new screen means unlocked.
#
# The lock comes first and the save second. Locking is the security boundary,
# and on suspend logind waits only InhibitDelayMaxSec (5 s) for the lock before
# sleeping anyway, so nothing may stand in front of it. A running recording is
# saved by a detached record.sh stop: it runs its own escalation and toasts to
# completion, and if it is missing or fails the lock still happens. The clip
# may therefore end with about a second of the lock screen. record.sh stop does
# nothing when nothing records, and cancels a countdown.
#
# Never a second lock screen, and the guard fails closed: the lock is skipped
# only when a lock screen of this user is really running. The flock is held as
# long as the session is locked, so concurrent callers queue for up to 1 s and
# then see the first one's process, but a lock file that cannot be opened or a
# lock still held after that second never prevent locking; the runtime dir is
# never /tmp, where another user could plant the file. A stale hyprlock that no
# longer holds the session lock still counts as locked; this script does not
# look further than the process.
#
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
shell="$config_dir/quickshell/lock/shell.qml"
log_dir="${XDG_CACHE_HOME:-$HOME/.cache}/lock"
readonly UNLOCKED=10

# The whole command line has to match: an editor with the file open is no lock.
new_running() { pgrep -xu "$(id -u)" -f "([^ ]*/)?(qs|quickshell) -p $shell" >/dev/null; }
running() { pgrep -xu "$(id -u)" hyprlock >/dev/null || new_running; }
held() { hyprctl -j locked 2>/dev/null | grep -q '"locked": *true'; }
set_misc() { [[ $(timeout 1 hyprctl eval "hl.config({ misc = { $1 } })" 2>&1) == ok ]]; }

at_once='' grace=''
hyprlock_args=()
while (($#)); do
    case "$1" in
        --status) running || held; exit ;;
        --at-once) at_once=1 ;;
        --grace) grace=${2-}; hyprlock_args+=("$1" "${@:2:1}"); shift ;;
        *) hyprlock_args+=("$1") ;;
    esac
    shift || break
done

# Already locked (hypridle's lock_cmd after the idle lock, then before-sleep):
# answer before waiting on the lock below, which the running screen holds.
running && exit 0
lock_file="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/lock.sh.lock"
if { command exec 9>"$lock_file"; } 2>/dev/null; then
    flock -w 1 9
fi
running && exit 0
setsid -f "$config_dir/scripts/capture/record.sh" stop </dev/null >/dev/null 2>&1 9>&-

# shellcheck source=scripts/lib/options.sh
. "$config_dir/scripts/lib/options.sh" 2>/dev/null
if [[ $(option "$config_dir/options/quickshell-lock" 2>/dev/null) != enabled ]] || [[ ! -f $shell ]] || ! command -v qs >/dev/null; then
    exec hyprlock "${hyprlock_args[@]}"
fi

# ---- the new screen, watched

# Closing the terminal or stopping hypridle must not take the watcher away.
trap '' HUP
mkdir -p "$log_dir" 2>/dev/null && [[ -w $log_dir ]] && log=$log_dir/session.log || log=/dev/null
say() { printf 'lock.sh: %s\n' "$1" >>"$log"; }
# qs may print warnings of its own before the answer.
answers() { [[ $(timeout -k 1 5 qs -p "$shell" ipc call lock status 2>/dev/null | tail -n 1) == locked ]]; }

who=${USER:-$(id -un)} name='' picture=''
IFS=: read -r _ _ _ _ name _ < <(getent passwd "$who")
for file in "$HOME/.face" "$HOME/.face.icon" "/var/lib/AccountsService/icons/$who"; do
    [[ -r $file && -f $file ]] && { picture=file://$file; break; }
done

# The new screen's backup needs this, whatever the running config says.
set_misc 'allow_session_lock_restore = true'
through=''
[[ -z $at_once ]] && set_misc 'session_lock_xray = true' && through=1

env QS_DISABLE_CRASH_HANDLER=1 QS_NO_RELOAD_POPUP=1 USER="$who" LOCK_NAME="${name%%,*}" LOCK_PICTURE="$picture" \
    LOCK_GRACE="$grace" LOCK_AT_ONCE="$at_once" LOCK_THROUGH="$through" \
    qs -p "$shell" </dev/null >"$log" 2>&1 9>&- &
pid=$!

# Once it has covered the screen it has to keep answering: three missed calls
# in a row are a hang. Without this a frozen screen would shut its owner out.
watch() {
    local deadline=$((${EPOCHREALTIME//[!0-9]/} / 1000 + ${LOCK_DEADLINE_MS:-3000})) missed=0 nap
    trap 'kill "$nap" 2>/dev/null; exit' TERM
    until held; do
        if ((${EPOCHREALTIME//[!0-9]/} / 1000 > deadline)); then say 'did not cover the screen in time'; kill -KILL "$pid"; return; fi
        sleep 0.05
    done
    while :; do
        sleep "${LOCK_WATCH_SECONDS:-10}" & nap=$!
        wait "$nap"
        if answers; then missed=0; else ((++missed)); fi
        if ((missed >= 3)); then say 'stopped answering'; kill -KILL "$pid"; return; fi
    done
}
watch 9>&- &
watcher=$!
wait "$pid"
code=$?
kill "$watcher" 2>/dev/null

# Only for its movements: a lock on its own shows nothing of the desktop. A
# busy Hyprland may miss the call, so it is repeated, without holding up the rest.
solid() { set_misc 'session_lock_xray = false'; }
if ! solid; then for _ in {1..30}; do sleep 1; solid && break; done 9>&- & fi
if ((code == UNLOCKED)); then
    for _ in {1..20}; do held || exit 0; sleep 0.1; done
    say 'left, but the session is still locked'
fi

# ---- the backup

say "ended with $code, hyprlock takes over"
# Hyprland may need a moment to notice that the first one is gone, and refuses
# hyprlock until then: try until the session is really unlocked.
for ((try = 0; ; try++)); do
    began=$SECONDS
    hyprlock && code=0 || code=$?
    # One that ran for a while was unlocked, whatever it said on its way out.
    # One that cannot lock at all is given up after a few tries.
    held || ((code && SECONDS - began < 2 && try < 5)) || break
    sleep 0.5
done
"$config_dir/scripts/desktop-clock/desktop-clock.sh" show >/dev/null 2>&1 9>&-
command -v notify-send >/dev/null && notify-send -a 'Lock screen' 'The backup lock screen was used' "The new one stopped working. What it said is in $log" 9>&-
exit 0
