#!/bin/bash
#
# Tests for scripts/settings/gtk-defaults.sh against a fake dconf and
# gsettings that share one directory of values. The real ones never run.
#
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$TEST_DIR/../.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# shellcheck source=scripts/lib/assert.sh
. "$TEST_DIR/../lib/assert.sh"

mkdir -p "$TMP/bin" "$TMP/db" "$TMP/config/gtk-4.0" "$TMP/config/defaults/gtk-4.0"
cat > "$TMP/bin/dconf" <<'X'
#!/bin/bash
[ -z "${STUB_DCONF_FAIL:-}" ] || exit 1
[ "$1" = read ] && cat "$STUB_DB/${2##*/}" 2>/dev/null
exit 0
X
cat > "$TMP/bin/gsettings" <<'X'
#!/bin/bash
[ -z "${STUB_SET_FAIL:-}" ] || exit 1
[ "$1 $2" = "set org.gnome.desktop.interface" ] && printf "'%s'\n" "$4" > "$STUB_DB/$3"
X
chmod +x "$TMP/bin/"*

run() {
    PATH="$TMP/bin:$PATH" STUB_DB="$TMP/db" XDG_CONFIG_HOME="$TMP/config" \
        bash "$TEST_DIR/gtk-defaults.sh"
}
value() { cat "$TMP/db/$1" 2>/dev/null; }
reset() { rm -f "$TMP/db/"*; }

cp "$ROOT/defaults/gtk-4.0/settings.ini" "$TMP/config/defaults/gtk-4.0/settings.ini"
run
assert_eq "$?" 0 "exits 0 on a new account"
assert_eq "$(value color-scheme)" "'prefer-dark'" "a new account gets the dark preference"
assert_eq "$(value gtk-theme)" "'Kripton'" "and the tracked GTK theme, before the live file exists"
assert_eq "$(value icon-theme)" "'Papirus-Dark'" "and the tracked icon theme"

reset
printf '[Settings]\r\ngtk-theme-name=My Theme\r\ngtk-application-prefer-dark-theme=false\r\n' > "$TMP/config/gtk-4.0/settings.ini"
run
assert_eq "$(value gtk-theme)" "'My Theme'" "this machine's settings.ini wins over the default"
assert_eq "$(value color-scheme)" "" "no dark preference is written when settings.ini has none"
assert_eq "$(value icon-theme)" "" "a key settings.ini lacks is left alone"

reset
cp "$ROOT/defaults/gtk-4.0/settings.ini" "$TMP/config/gtk-4.0/settings.ini"
echo "'default'" > "$TMP/db/color-scheme"
echo "'Chosen'" > "$TMP/db/icon-theme"
run
assert_eq "$(value color-scheme)" "'default'" "a chosen value stays, even the schema's default"
assert_eq "$(value icon-theme)" "'Chosen'" "a chosen icon theme stays"
assert_eq "$(value gtk-theme)" "'Kripton'" "and the key next to it is still filled"

reset
STUB_DCONF_FAIL=1 run
assert_eq "$?" 1 "an unreadable dconf is a failure"
assert_eq "$(value gtk-theme)" "" "and is not taken for an unset key"
STUB_SET_FAIL=1 run
assert_eq "$?" 1 "a refused write is reported"

reset
mkdir -p "$TMP/empty"
PATH="$TMP/empty" XDG_CONFIG_HOME="$TMP/config" "$BASH" "$TEST_DIR/gtk-defaults.sh"
assert_eq "$?" 0 "without dconf and gsettings it does nothing"

assert_contains "$(<"$ROOT/scripts/hyprland/startup.sh")" 'settings/gtk-defaults.sh"' "login runs it"

test_summary gtk-defaults
