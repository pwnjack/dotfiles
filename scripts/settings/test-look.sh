#!/bin/bash
# Tests for scripts/settings/look.sh on a fake config: stub awww and matugen, no real wallpaper.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=scripts/lib/assert.sh
. "$ROOT/scripts/lib/assert.sh"
for tool in jq python3; do
    command -v "$tool" >/dev/null 2>&1 || { echo "  skip: look.sh ($tool is not installed)"; exit 0; }
done
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state"
mkdir -p "$HOME" "$tmp/bin" "$tmp/pictures" "$XDG_CONFIG_HOME/waypaper" "$XDG_CONFIG_HOME/options" "$XDG_CACHE_HOME/wal"
ln -s "$ROOT/scripts" "$XDG_CONFIG_HOME/scripts"
ln -s "$ROOT/matugen" "$XDG_CONFIG_HOME/matugen"
touch "$tmp/pictures/a.png" "$tmp/pictures/b #1 é.png"
printf '[Settings]\nfolder = %s\n' "$tmp/pictures" > "$XDG_CONFIG_HOME/waypaper/config.ini"
cat > "$tmp/bin/awww" <<'STUB'
#!/bin/bash
printf ': DP-1: 2560x1440, scale: 1, currently displaying: image: %s\n' "$SHOWN"
STUB
cat > "$tmp/bin/matugen" <<'STUB'
#!/bin/bash
[ "${FAIL_MATUGEN:-0}" = 0 ] || exit 1
cat "$MATUGEN_FIXTURE"
STUB
printf '#!/bin/sh\nexit 1\n' > "$tmp/bin/hyprctl"
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH" SHOWN="$tmp/pictures/b #1 é.png" MATUGEN_FIXTURE="$ROOT/scripts/theming/test/fixtures/matugen.json"
look() { out=$(bash "$ROOT/scripts/settings/look.sh" 2>"$tmp/stderr"); rc=$?; }
get() { jq -r "$1" <<<"$out"; }

look
assert_eq "$rc" 0 'reads the look'
assert_eq "$(get '.wallpapers | length')" 2 'lists the wallpapers'
assert_eq "$(get .current.path)" "$SHOWN" 'the picture on the screen is the current one'
assert_eq "$(get '.current.url == (.wallpapers[] | select(.name | startswith("b")).url)')" true 'its address is escaped like the others'
assert_eq "$(get '.palettes | length')" 9 'previews every palette style'
assert_eq "$(get .error)" '' 'and reports no error'
assert_eq "$(get '.theme | keys | join(" ")')" 'accent accentText background error foreground' 'carries the palette in use'

FAIL_MATUGEN=1 look
assert_eq "$rc $(get '.palettes | length') $(get '.wallpapers | length')" '0 0 2' 'without previews the wallpapers still come'
rm "$XDG_CONFIG_HOME/waypaper/config.ini"
SHOWN='' look
assert_eq "$rc $(get '.current.url')" '0 ' 'no wallpaper is an empty address'
assert_contains "$(get .error)" 'Choose a wallpaper folder' 'and the panel says what to do'
if [ -z "$(ls -A "$XDG_CACHE_HOME/wal")" ]; then pass 'nothing is written'; else fail 'nothing is written' "$(ls -A "$XDG_CACHE_HOME/wal")"; fi
test_summary look
