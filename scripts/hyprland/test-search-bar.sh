#!/bin/bash
# The search bar's launcher: toggles a running one at once, starts a missing
# one, and falls back to the Rofi menus.
set -uo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(cd -- "$here/../.." && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$root/scripts/lib/assert.sh"
command -v flock >/dev/null 2>&1 || { echo 'skip: search bar launcher (flock is not installed)'; exit 0; }
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/config/rofi" "$tmp/config/scripts"
ln -s "$root/scripts/lib" "$tmp/config/scripts/lib"
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state" LOG="$tmp/log" RUNNING="$tmp/running"

# qs answers IPC only while "running"; --daemonize makes it run unless broken.
cat > "$tmp/bin/qs" <<'Q'
#!/bin/bash
shift 2
echo "qs $* section=${SEARCH_SECTION-}" >> "$LOG"
case "$1" in
    ipc) [ -e "$RUNNING" ] ;;
    *) [ ! -e "$RUNNING.broken" ] && : > "$RUNNING" ;;
esac
Q
printf '#!/bin/bash\necho "rofi $*" >> "$LOG"\n' > "$tmp/bin/rofi"
printf '#!/bin/bash\necho "notify" >> "$LOG"\n' > "$tmp/bin/notify-send"
for name in clipboard launcher; do printf '#!/bin/bash\necho "%s.sh" >> "$LOG"\n' "$name" > "$tmp/config/rofi/$name.sh"; done
chmod +x "$tmp/bin/"* "$tmp/config/rofi/"*
export PATH="$tmp/bin:$PATH"
bar() { : > "$LOG"; bash "$here/search-bar.sh" "$@" </dev/null 2>/dev/null; }

bar --warm
assert_contains "$(cat "$LOG")" "--daemonize section=" "--warm starts it"
assert_not_contains "$(cat "$LOG")" "toggle" "without opening it"
bar --warm
assert_not_contains "$(cat "$LOG")" "daemonize" "a second --warm starts no copy"
bar clipboard
assert_eq "$(cat "$LOG")" "qs ipc call search toggle clipboard section=" "a press is one call to the running bar"
rm "$RUNNING"
bar emoji
assert_contains "$(cat "$LOG")" "--daemonize section=emoji" "a missing bar starts open on the section"
rm "$RUNNING"; : > "$RUNNING.broken"
bar clipboard; assert_contains "$(cat "$LOG")" "clipboard.sh" "a broken one falls back to the clipboard menu"
assert_contains "$(cat "$LOG")" "notify" "and says so"
bar emoji; assert_contains "$(cat "$LOG")" "rofi -modi emoji -show emoji" "to the emoji menu"
bar; assert_contains "$(cat "$LOG")" "launcher.sh" "and to the app launcher"
bar --warm; assert_not_contains "$(cat "$LOG")" "launcher.sh" "but opens nothing at login"
bar nonsense; assert_eq "$?" "2" "an unknown section is a usage error"

test_summary search-bar
