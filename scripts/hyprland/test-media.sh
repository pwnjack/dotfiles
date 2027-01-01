#!/bin/bash
#
# Tests for scripts/hyprland/medialib.sh and mediaexec.sh --plain against a fake
# playerctl: the player ranking (Playing with a title, then a title, then
# Playing, then the first on the bus) and the field separator that keeps an
# empty title from shifting the artist into its place. Then the media card's
# launcher, media-popover.sh, against a fake qs, and the bar's --follow mode
# against a fake that reports changes on a pipe, as playerctl -F does.
#
set -uo pipefail
TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$TEST_DIR/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# shellcheck source=scripts/lib/assert.sh
. "$ROOT/scripts/lib/assert.sh"

# The fake prints $FAKE_PLAYERS, one player per line as name|status|title|artist|album,
# joined with the separator playerctl is asked for (the byte after {{playerName}}).
mkdir -p "$TMP/bin"
cat > "$TMP/bin/playerctl" <<'EOF'
#!/bin/bash
sep=""
case " $* " in *" -F "*) echo "$$" > "$FOLLOW_PID"; exec cat "$FOLLOW_PIPE" ;; esac
while [ $# -gt 0 ]; do
    case $1 in --format) sep=${2#\{\{playerName\}\}}; sep=${sep%%\{*}; shift ;; esac
    shift
done
[ -s "${FAKE_PLAYERS:-}" ] || exit 1
awk -F'|' -v OFS="$sep" '{ $1 = $1; print }' "$FAKE_PLAYERS"
EOF
chmod +x "$TMP/bin/playerctl"
export PATH="$TMP/bin:$PATH" FAKE_PLAYERS="$TMP/players"
# shellcheck source=scripts/hyprland/medialib.sh
. "$ROOT/scripts/hyprland/medialib.sh"
players() { printf '%s\n' "$@" > "$FAKE_PLAYERS"; }
winner() { media_snapshot | cut -d"$MEDIA_SEP" -f1; }
plain() { bash "$ROOT/scripts/hyprland/mediaexec.sh" --plain; }

players 'firefox|Paused|Some video|Channel|' 'spotify|Playing|Song|Artist|Album'
assert_eq "$(winner)" spotify "a Playing player with a title wins over a paused one"
players 'spotify|Playing|||' 'firefox|Paused|Some video|Channel|'
assert_eq "$(winner)" firefox "a paused player with a title beats Playing with no metadata"
players 'mpv|Stopped|||' 'spotify|Playing|||'
assert_eq "$(winner)" spotify "with no titles, the Playing player wins"
players 'mpv|Stopped|||' 'vlc|Stopped|||'
assert_eq "$(winner)" mpv "with nothing to prefer, the first on the bus wins"
: > "$FAKE_PLAYERS"
media_snapshot >/dev/null; assert_eq "$?" 1 "no player on the bus: nothing, and status 1"
assert_eq "$(media_player)" "" "and no player name"

players 'spotify|Playing||The Artist|The Album'
IFS="$MEDIA_SEP" read -r _ _ title artist album < <(media_snapshot)
assert_eq "$title|$artist|$album" "|The Artist|The Album" "an empty title stays empty; the artist does not shift into it"

players 'spotify|Playing|Before Taxes|The 1978ers|LP'
assert_eq "$(plain | sed 's/^[^ ]*  //')" "The 1978ers - Before Taxes" "--plain renders Artist - Title"
players 'spotify|Playing|Simon & Garfunkel||'
assert_contains "$(plain)" "Simon &amp; Garfunkel" "--plain escapes Pango entities"
players 'spotify|Playing|||'
assert_eq "$(plain)" "" "an empty title hides the module"

# The media card's launcher. The fake qs answers IPC only once a card was
# started, and a start records the player the card was given.
cat > "$TMP/bin/qs" <<'EOF'
#!/bin/bash
case " $* " in
    *" ipc call "*) [ -e "$QS_STATE/started" ] ;;
    # The started one lives until it is stopped, as the real one does.
    *) printf '%s\n' "${MEDIA_PLAYER-unset}" >> "$QS_STATE/started"
        while [ -e "$QS_STATE/started" ]; do sleep 0.05; done ;;
esac
EOF
printf '%s\n' '#!/bin/bash' 'echo "{\"x\": 100, \"y\": 5}"' > "$TMP/bin/hyprctl"
printf '%s\n' '#!/bin/bash' 'echo "$*" >> "$QS_STATE/notified"' > "$TMP/bin/notify-send"
chmod +x "$TMP/bin/qs" "$TMP/bin/hyprctl" "$TMP/bin/notify-send"
mkdir -p "$TMP/qs" "$TMP/home"
launch() {
    XDG_CONFIG_HOME="$ROOT" XDG_CACHE_HOME="$TMP/cache" HOME="$TMP/home" QS_STATE="$TMP/qs" \
        bash "$ROOT/scripts/hyprland/media-popover.sh" 2>&1
}

: > "$FAKE_PLAYERS"
launch; assert_eq "$?" 0 "the launcher: no player on the bus is not a failure"
[ ! -e "$TMP/qs/started" ]
check "and no card is started"
players 'firefox|Paused|Some video|Channel|' 'spotify|Playing|Song|Artist|Album'
launch; assert_eq "$?" 0 "the launcher starts a card"
assert_eq "$(cat "$TMP/qs/started" 2>/dev/null)" spotify "on the player the bar shows"
launch; assert_eq "$?" 0 "a second run reaches the running card"
assert_eq "$(wc -l < "$TMP/qs/started")" 1 "and starts no second one"
[ ! -e "$TMP/qs/notified" ]
check "nothing is reported as a failure"

# --follow. Opening the pipe read-write here keeps it open between reports.
export FOLLOW_PIPE="$TMP/events" FOLLOW_PID="$TMP/follow.pid"
mkfifo "$FOLLOW_PIPE"
exec 8<>"$FOLLOW_PIPE"
bar="$TMP/bar"
lines() { [ "$(wc -l < "$bar")" -eq "$1" ]; }
last() { tail -n1 "$bar"; }
follow() { # [recheck seconds]
    : > "$bar"; rm -f "$FOLLOW_PID"
    MEDIA_RECHECK=${1:-60} bash "$ROOT/scripts/hyprland/mediaexec.sh" --follow > "$bar" & follower=$!
}

: > "$FAKE_PLAYERS"
follow
wait_for lines 1; assert_eq "$(last)" '{"text":""}' "--follow: no player hides the module"
players 'spotify|Playing|Song|Artist|Album'; echo >&8
wait_for lines 2; assert_json_field "$(last)" .class playing "a report shows the new track"
assert_json_contains "$(last)" .text 'Artist - Song' "with its label"
echo >&8; echo >&8; sleep 0.3
lines 2
check "a report that changes nothing prints nothing"
players 'spotify|Paused|Song|Artist|Album'; echo >&8
wait_for lines 3; assert_json_field "$(last)" .class paused "a pause is shown"
: > "$FAKE_PLAYERS"; echo >&8
wait_for lines 4; assert_eq "$(last)" '{"text":""}' "the last player leaving hides the module"
kill "$follower"; wait "$follower" 2>/dev/null
gone() { ! kill -0 "$(cat "$FOLLOW_PID")" 2>/dev/null; }
wait_for gone
check "stopping it stops playerctl too"

players 'firefox|Paused|Video||' 'spotify|Playing|Song|Artist|'
follow 0.1
wait_for lines 1; assert_json_contains "$(last)" .tooltip spotify "with two players, the playing one shows"
players 'firefox|Paused|Video||'
wait_for lines 2; assert_json_contains "$(last)" .tooltip firefox "one of them quitting is noticed without a report"
kill "$(cat "$FOLLOW_PID")"; wait "$follower"
assert_eq "$(last)" '{"text":""}' "playerctl dying clears the bar"

test_summary media
