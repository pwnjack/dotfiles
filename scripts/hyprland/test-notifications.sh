#!/bin/bash
# notifications.sh with stand-ins for qs, SwayNC and the mate agent: who is
# started for each choice, the switch both ways, and the way back to SwayNC
# when Quickshell dies or cannot start.
set -uo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$here/../lib/assert.sh"
T=$(mktemp -d)
export HOME="$T/home" XDG_CONFIG_HOME="$T/config" XDG_RUNTIME_DIR="$T/run" XDG_STATE_HOME="$T/state" WAYLAND_DISPLAY=wl S="$T/s"
export POLKIT_AGENT="$T/bin/fake-agent" NOTIFICATIONS_DELAY=0 PATH="$T/bin:$PATH"
cfg=$XDG_CONFIG_HOME run="$XDG_RUNTIME_DIR/notifications"
mkdir -p "$T/bin" "$S" "$HOME" "$XDG_RUNTIME_DIR" "$cfg/options" "$cfg/defaults/options" "$cfg/scripts/hyprland" "$cfg/scripts/lib" "$cfg/scripts/waybar" "$cfg/quickshell/notifications"
cp "$here/notifications.sh" "$cfg/scripts/hyprland/"
cp "$here/../lib/options.sh" "$cfg/scripts/lib/"
: > "$cfg/quickshell/notifications/shell.qml"
echo enabled > "$cfg/defaults/options/quickshell-notifications"
python3 -c 'import socket, sys; socket.socket(socket.AF_UNIX).bind(sys.argv[1])' "$XDG_RUNTIME_DIR/wl"
stub() { cat > "$1"; chmod +x "$1"; }
# What is "running" is a file per program; pkill and pgrep look there, so no
# real process of this machine is ever touched.
stub "$T/bin/qs" <<'X'
#!/bin/bash
case "$*" in
    *' ipc call '*) [ -e "$S/up" ] || exit 1; echo "${*: -1}" >> "$S/asked"; echo ready ;;
    *' kill') [ -e "$S/up" ] && { kill "$(cat "$S/up")"; rm -f "$S/up"; }; exit 0 ;;
    *) echo start >> "$S/qs"
       [ -e "$S/broken" ] && { echo 'Fade is not a type'; exit 255; }
       echo "$MALLOC_CONF $QT_QUICK_BACKEND" > "$S/env"
       echo $$ > "$S/up"; trap 'rm -f "$S/up"; exit 0' TERM
       for ((i = 0; i < 400; i++)); do [ -e "$S/crash" ] && { rm -f "$S/crash" "$S/up"; exit 139; }; sleep 0.05; done ;;
esac
X
stub "$T/bin/pkill" <<'X'
#!/bin/bash
echo "${*: -1}" >> "$S/pkill"; rm -f "$S/run.${*: -1}"
X
stub "$T/bin/pgrep" <<'X'
#!/bin/bash
[ -e "$S/run.${*: -1}" ]
X
stub "$cfg/scripts/hyprland/respawn.sh" <<'X'
#!/bin/bash
: > "$S/run.${1##*/}"; echo "${1##*/}" >> "$S/respawn"
X
stub "$cfg/scripts/waybar/waybar.sh" <<'X'
#!/bin/bash
echo renewed >> "$S/waybar"
X
stub "$cfg/scripts/waybar/ensure-shown.sh" <<'X'
#!/bin/bash
echo shown >> "$S/shown"
X
stub "$T/bin/swaync-client" <<'X'
#!/bin/bash
echo "$*" >> "$S/client"
X
stub "$T/bin/notify-send" <<'X'
#!/bin/bash
echo "$*" >> "$S/sent"
X
stub "$T/bin/logger" <<<'#!/bin/bash'
it=$cfg/scripts/hyprland/notifications.sh
finish() { "$T/bin/qs" -p x kill; [ ! -s "$run/pid" ] || kill "$(cat "$run/pid")" 2>/dev/null; wait 2>/dev/null; rm -rf "$T"; }
trap finish EXIT
await() { local i; for ((i = 0; i < 160; i++)); do eval "$1" && return 0; sleep 0.05; done; return 1; }
lines() { [ -e "$S/$1" ] && wc -l < "$S/$1" || echo 0; }

: > "$S/run.swaync"; : > "$S/run.fake-agent"; : > "$S/run.waybar"
"$it" run & await '[ -e "$S/up" ]'; check 'login starts the Quickshell one without a live option file'
[ ! -e "$S/run.swaync" ] && [ ! -e "$S/run.fake-agent" ]; check 'after SwayNC and the old agent are gone'
grep -q 'thp:never.* software' "$S/env"; check 'drawn by the processor, with the small allocator'
"$it" hold; check 'SwayNC is held back'
"$it" toggle; grep -qx toggle "$S/asked" && [ ! -e "$S/client" ]; check 'toggle reaches it'
"$it" run; [ "$(lines qs)" = 1 ]; check 'a second start leaves the first alone'
timeout 8 "$it" bar > "$S/bar" & await '[ -s "$S/bar" ]'; grep -q '"alt":"none"' "$S/bar"; check 'the bell has a line before anything arrived'
echo '{"alt":"notification"}' > "$run/new"; mv "$run/new" "$run/bar.json"; await 'grep -q "alt\":\"notification" "$S/bar"'; check 'and follows a replaced file'

: > "$S/crash"; await '[ "$(lines qs)" = 2 ] && [ -e "$S/up" ]'; check 'a crash starts it again'
[ ! -e "$S/respawn" ]; check 'without calling SwayNC'

echo disabled > "$cfg/options/quickshell-notifications"
"$it" apply; await '[ -e "$S/run.swaync" ] && [ -e "$S/run.fake-agent" ]'; check 'switched off: SwayNC and the old agent'
[ ! -e "$S/up" ]; check 'and the Quickshell one is gone'
await '[ "$(lines waybar)" = 1 ]'; check 'the bar starts its bell again'
await '[ "$(lines shown)" = 1 ]'; check '...and is brought back if it lost its window'
! "$it" hold; check 'SwayNC may start'
"$it" toggle; "$it" bar; [ "$(tr '\n' ' ' < "$S/client")" = '-t -sw -swb ' ]; check 'toggle and the bell go to SwayNC'

echo enabled > "$cfg/options/quickshell-notifications"
"$it" apply && [ -e "$S/up" ] && [ ! -e "$S/run.swaync" ]; check 'switched on again'
"$it" apply && [ "$(lines qs)" = 3 ]; check 'applying twice starts nothing'

# Right after an update: wanted, but SwayNC is what runs until the next login.
echo disabled > "$cfg/options/quickshell-notifications"; "$it" apply; echo enabled > "$cfg/options/quickshell-notifications"
rm -f "$S/client"; "$it" toggle; grep -qx -- '-t -sw' "$S/client"; check 'toggle before the new one runs opens SwayNC'

: > "$S/broken"; rm -f "$S/respawn" "$S/qs"
! "$it" apply; check 'a start that fails is a failure'
await '[ -e "$S/run.swaync" ] && [ -e "$S/run.fake-agent" ]' && [ "$(lines qs)" = 3 ]; check 'three tries, then SwayNC and the old agent'
await 'grep -qs "SwayNC took over" "$S/sent"'; check 'and a notification says so'
grep -q 'not a type' "$run/failed.log" && ! "$it" hold; check 'with the reason kept, and SwayNC in charge'

"$it" nonsense 2>/dev/null; [ $? = 2 ]; check 'an unknown word is a usage error'
test_summary notifications
