#!/bin/bash
# The overview's launcher: one call to a running one, and a start when there is
# none.
set -uo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(cd -- "$here/../.." && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$root/scripts/lib/assert.sh"
command -v flock >/dev/null 2>&1 || { echo 'skip: overview launcher (flock is not installed)'; exit 0; }
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/config"
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state" LOG="$tmp/log" RUNNING="$tmp/running"

# qs answers IPC only while "running"; --daemonize makes it run.
cat > "$tmp/bin/qs" <<'Q'
#!/bin/bash
shift 2
echo "qs $*" >> "$LOG"
case "$1" in
    ipc) [ -e "$RUNNING" ] ;;
    *) : > "$RUNNING" ;;
esac
Q
printf '#!/bin/bash\n' > "$tmp/bin/notify-send"
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH"
overview() { : > "$LOG"; bash "$here/overview.sh" "$@" </dev/null 2>/dev/null; }

overview --warm
assert_contains "$(cat "$LOG")" "--daemonize" "--warm starts it"
assert_not_contains "$(cat "$LOG")" "open" "without opening it"
overview --warm
assert_not_contains "$(cat "$LOG")" "daemonize" "a second --warm starts no copy"
overview tab
assert_eq "$(cat "$LOG")" "qs ipc call overview open tab" "a held key is one call to the running one"
rm "$RUNNING"
overview back
assert_contains "$(cat "$LOG")" "--daemonize" "a missing one is started"
assert_contains "$(tail -1 "$LOG")" "open back" "and then opened"
overview nonsense; assert_eq "$?" "2" "an unknown request is a usage error"

test_summary overview
