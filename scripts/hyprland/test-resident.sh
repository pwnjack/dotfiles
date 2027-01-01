#!/bin/bash
# The launchers of what waits hidden: resident.sh starts and renews the one
# process, search-bar.sh and overview.sh make one call to it, start it when it
# is missing, and the search bar falls back to the Rofi menus.
set -uo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(cd -- "$here/../.." && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$root/scripts/lib/assert.sh"
for need in flock setsid; do command -v "$need" >/dev/null 2>&1 || { echo "skip: resident launchers ($need is not installed)"; exit 0; }; done
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/config/rofi" "$tmp/config/scripts"
ln -s "$root/scripts/lib" "$tmp/config/scripts/lib"
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state" LOG="$tmp/log" RUNNING="$tmp/running"

# qs answers IPC only while "running"; --no-duplicate makes it run unless
# broken, and that one lives until it is stopped, as the real one does. What
# `state` answers is in the file.
cat > "$tmp/bin/qs" <<'Q'
#!/bin/bash
shift 2
[[ $* == *ping ]] || echo "qs $* stills=${OVERVIEW_STILLS-}" >> "$LOG"
[[ $* != --no-duplicate ]] || echo "${MALLOC_CONF-}" > "$LOG.malloc"
case "$*" in
    *' state') cat "$RUNNING" 2>/dev/null ;;
    ipc*) [ -e "$RUNNING" ] ;;
    kill) rm "$RUNNING" ;;
    *) [ ! -e "$RUNNING.broken" ] || exit 1; echo idle > "$RUNNING"
        while [ -e "$RUNNING" ]; do sleep 0.05; done ;;
esac
Q
printf '#!/bin/bash\necho "rofi $*" >> "$LOG"\n' > "$tmp/bin/rofi"
printf '#!/bin/bash\necho "notify" >> "$LOG"\n' > "$tmp/bin/notify-send"
for name in clipboard launcher; do printf '#!/bin/bash\necho "%s.sh" >> "$LOG"\n' "$name" > "$tmp/config/rofi/$name.sh"; done
chmod +x "$tmp/bin/"* "$tmp/config/rofi/"*
export PATH="$tmp/bin:$PATH"
call() { local name=$1; shift; : > "$LOG"; bash "$here/$name.sh" "$@" </dev/null 2>/dev/null; }
log() { cat "$LOG"; }

call resident
assert_eq "$(log)" "qs --no-duplicate stills=" "login starts it, and opens nothing"
assert_contains "$(<"$LOG.malloc")" "thp:never" "in little memory"
call resident
assert_eq "$(log)" "" "a second start makes no copy"
call search-bar clipboard
assert_eq "$(log)" "qs ipc call search toggle clipboard stills=" "a press is one call to the running bar"
call overview tab
assert_eq "$(log)" "qs ipc call overview open tab stills=" "a held key is one call to the running overview"

call resident renew
assert_contains "$(log)" "qs kill" "renew stops an idle one"
assert_contains "$(tail -1 "$LOG")" "--no-duplicate stills=" "and starts a fresh one"
assert_exists "$RUNNING" "which runs"
echo 'idle stills' > "$RUNNING"; call resident renew
assert_contains "$(tail -1 "$LOG")" "--no-duplicate stills=1" "a renewed one remembers that live previews were too slow"
echo busy > "$RUNNING"; call resident renew
assert_not_contains "$(log)" "kill" "one that is open is left alone"
rm "$RUNNING"; call resident renew
assert_not_contains "$(log)" "--no-duplicate" "one that was stopped stays stopped"

call search-bar emoji
assert_contains "$(log)" "--no-duplicate" "a missing one is started by the search bar"
assert_contains "$(tail -1 "$LOG")" "search toggle emoji" "and then opened on the section"
rm "$RUNNING"
call overview back
assert_contains "$(log)" "--no-duplicate" "or by the overview"
assert_contains "$(tail -1 "$LOG")" "open back" "and then opened"

rm "$RUNNING"; : > "$RUNNING.broken"
call search-bar clipboard; assert_contains "$(log)" "clipboard.sh" "a broken one falls back to the clipboard menu"
assert_contains "$(log)" "notify" "and says so"
call search-bar emoji; assert_contains "$(log)" "rofi -modi emoji -show emoji" "to the emoji menu"
call search-bar; assert_contains "$(log)" "launcher.sh" "and to the app launcher"
call resident; assert_not_contains "$(log)" "launcher.sh" "but opens nothing at login"
# One that restarted by itself has another number than the one noted down.
rm "$RUNNING.broken"; echo idle > "$RUNNING"; echo 999999999 > "$XDG_CACHE_HOME/resident/pid"
call resident renew; assert_contains "$(log)" "qs kill" "one with another process number is still renewed"
for name in resident search-bar overview; do call "$name" nonsense; assert_eq "$?" "2" "$name: an unknown request is a usage error"; done

test_summary resident
