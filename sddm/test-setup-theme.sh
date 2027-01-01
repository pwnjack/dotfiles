#!/bin/bash
#
# Tests for sddm/setup-theme.sh, sddm/apply_wal_colors.sh and the settings the
# root helper lets through, against throwaway directories and a stub greeter.
#
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/assert.sh
. "$ROOT/scripts/lib/assert.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home"

cat > "$tmp/bin/sddm-greeter-qt6" <<'STUB'
#!/bin/bash
theme=${*: -1}
[ -f "$theme/Main.qml" ] && [ -f "$theme/greet/style/style.mjs" ] && [ ! -L "$theme/greet" ] || { echo "Fallback to embedded theme"; exit 0; }
echo "${STUB_SAYS:-qml: dotfiles-login: ready}"
STUB
printf '#!/bin/bash\nexit 1\n' > "$tmp/bin/hyprctl"
# The disk: notes whether SDDM was already pointed at the theme when it was asked.
cat > "$tmp/bin/sync" <<STUB
#!/bin/bash
[ -s "\${*: -1}/metadata.desktop" ] || exit 1
grep -q dotfiles-login "$tmp/sddm.conf" 2>/dev/null && echo late >> "$tmp/synced" || echo early >> "$tmp/synced"
STUB
chmod +x "$tmp/bin/"*

setup() {
    HOME="$tmp/home" XDG_CACHE_HOME="$tmp/home/.cache" XDG_STATE_HOME="$tmp/state" PATH="$tmp/bin:$PATH" SUDO='' SDDM_NO_SYNC=1 \
        SDDM_THEMES="$tmp/themes" SDDM_CONF="$tmp/sddm.conf" bash "$ROOT/sddm/setup-theme.sh" "$@" 2>&1
}
fresh() { rm -rf "$tmp/themes" "$tmp/state" "$tmp"/sddm.conf*; mkdir -p "$tmp/themes/old"; [ "$1" = none ] || printf '%s\n' "$1" > "$tmp/sddm.conf"; }
theme="$tmp/themes/dotfiles-login"

# Whatever the settings file looks like, the theme is chosen once, everything
# else stays, and remove gives back the theme that was there.
own=$'[Autologin]\nUser=someone\n\n[Theme]\n Current = old\nCursorTheme=foo\n[Users]\nMaximumUid=1'
fresh "$own"; out=$(setup install)
assert_contains "$out" "It is the login screen from the next start on" "install switches to the theme"
assert_eq "$(cat "$tmp/sddm.conf")" $'[Autologin]\nUser=someone\n\n[Theme]\nCurrent=dotfiles-login\nCursorTheme=foo\n[Users]\nMaximumUid=1' "...and leaves the rest of sddm.conf alone"
assert_eq "$(cat "$tmp/synced")" early "...once its files are on the disk, so a power cut cannot leave no login"
assert_exists "$theme/greet/View.qml" "the shared view is installed with it"
[ -z "$(find "$theme" -type l)" ]; check "...as files, not as links into a home"
assert_absent "$theme/greet/test" "...without its tests"
printf '[General]\nclock=12h\n' > "$theme/theme.conf.user"; mkdir -p "$theme/Backgrounds"; echo paper > "$theme/Backgrounds/wallpaper.jpg"
setup install >/dev/null
assert_contains "$(cat "$theme/theme.conf.user" "$theme/Backgrounds/wallpaper.jpg")" "clock=12h
paper" "a second install keeps the synced colours and wallpaper"
setup remove >/dev/null
assert_eq "$(cat "$tmp/sddm.conf")" $'[Autologin]\nUser=someone\n\n[Theme]\nCurrent=old\nCursorTheme=foo\n[Users]\nMaximumUid=1' "remove brings the old theme back, also after two installs"
assert_absent "$theme" "...and deletes the copy"

for conf in none $'[General]\nNumlock=on' $'[Theme]\nCursorTheme=foo'; do
    fresh "$conf"; setup install >/dev/null
    assert_contains "$(cat "$tmp/sddm.conf")" $'[Theme]\nCurrent=dotfiles-login' "a settings file without a theme (${conf%%$'\n'*})"
    setup remove >/dev/null
    assert_not_contains "$(cat "$tmp/sddm.conf")" "Current=" "...has none again after remove"
done
fresh $'[Theme]\nCurrent=gone'; setup install >/dev/null; setup remove >/dev/null
assert_not_contains "$(cat "$tmp/sddm.conf")" "Current=" "a theme that is no longer installed is not brought back"

# A theme SDDM cannot show changes nothing.
for says in "Fallback to embedded theme" "nothing at all" "qml: dotfiles-login: ready
Main.qml:3: TypeError: x"; do
    fresh "$own"; out=$(STUB_SAYS="$says" setup install); rc=$?
    assert_eq "$rc" 1 "refused when the greeter says: ${says%%$'\n'*}"
    assert_eq "$(cat "$tmp/sddm.conf")" "$own" "...and sddm.conf is untouched"
    assert_absent "$theme" "...and nothing is installed"
done
# What install.sh runs: installs once, renews an outdated copy, and leaves a
# login screen alone that was removed or replaced since.
export SDDM_ACTIVE=/usr/lib/systemd/system/sddm.service
fresh "$own"; SDDM_ACTIVE=/x/gdm.service setup auto >/dev/null
assert_absent "$theme" "auto: nothing without SDDM"
STUB_SAYS="Fallback to embedded theme" setup auto >/dev/null; assert_eq "$?" 1 "auto: a theme that does not load is a failure"
assert_eq "$(cat "$tmp/sddm.conf")" "$own" "...and the login screen stays"
setup auto >/dev/null
assert_contains "$(cat "$tmp/sddm.conf")" "Current=dotfiles-login" "auto: switches to it"
echo 'colours' > "$theme/theme.conf.user"
assert_contains "$(setup auto)" "already current" "auto: a second run has nothing to do"
echo old > "$theme/Main.qml"; setup auto >/dev/null
assert_not_contains "$(cat "$theme/Main.qml")" "old" "auto: renews an outdated copy"
sed -i 's/^Current=.*/Current=old/' "$tmp/sddm.conf"; setup auto >/dev/null
assert_contains "$(cat "$tmp/sddm.conf")" "Current=old" "auto: another theme picked since stays"
setup install >/dev/null; setup remove --for-now >/dev/null
assert_contains "$(cat "$tmp/sddm.conf")" "Current=old" "remove --for-now brings the old theme back"
setup auto >/dev/null; assert_exists "$theme/Main.qml" "...until the next auto"
setup remove >/dev/null; setup auto >/dev/null; assert_absent "$theme" "removed for good stays removed"
setup install >/dev/null; setup auto >/dev/null; assert_exists "$theme/Main.qml" "...until it is installed again"

setup bogus >/dev/null; assert_eq "$?" 2 "an unknown word prints usage"

# --- the colours -------------------------------------------------------------
render() {
    HOME="$tmp/home" XDG_CONFIG_HOME="$ROOT" XDG_CACHE_HOME="$tmp/home/.cache" PATH="$tmp/bin:$PATH" SDDM_THEMES="$tmp/themes" \
        bash "$ROOT/sddm/apply_wal_colors.sh"
}
login="$tmp/home/.cache/wal/login.conf"
fresh none; render
assert_absent "$login" "nothing is rendered while the theme is not installed"
mkdir -p "$theme"; render
assert_eq "$(cut -d= -f1 "$login" | tr '\n' ' ')" "background foreground accent onAccent error monoFont clockFont clock deskClock scale right bottom " "every setting is rendered"

# --- what the root helper lets through ---------------------------------------
eval "$(sed -n '/^login_settings() {/,/^}/p' "$ROOT/sddm/update_sddm_root.sh")"
assert_eq "$(login_settings < "$login")" "[General]
$(cat "$login")" "what the desktop renders passes whole"
[ "$(sed -n 's/^\([A-Za-z]*\)=.*/\1/p' "$ROOT/sddm/login/theme.conf" | grep -vx textFont)" = "$(cut -d= -f1 "$login")" ]
check "...and is every setting the theme has"
bad=$'background=red\naccent=#12345\nclock=12h; x\nclockFont=a"b\nclockFont=../x/y\nscale=10\nscale=1e9\nbottom=-4\nbottom=99999\ndeskClock=yes\nMainScript=x\n[Theme]\nmonoFont=x\\n[y]'
assert_eq "$(login_settings <<< "$bad")" "[General]" "anything of another shape is left out"

test_summary setup-theme
