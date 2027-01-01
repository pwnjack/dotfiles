#!/bin/bash
#
# The dotfiles' own login screen (sddm/login), as an SDDM theme.
#
#   setup-theme.sh preview   show it in a window; changes nothing
#   setup-theme.sh install   test it, install it root-owned and switch to it;
#                            run it again after an update to renew the copy
#   setup-theme.sh auto      what install.sh runs: install or renew it, unless
#                            it was removed or another theme was picked since
#   setup-theme.sh remove    switch back to the theme used before and delete it,
#                            for good; with --for-now the next auto puts it back
#
# auto does nothing where SDDM is not the login manager. The copy is tested before anything is switched:
# a theme SDDM cannot load is never installed. If a later Qt or SDDM update
# breaks it, SDDM shows its own plain login screen instead, so a login stays
# possible; Ctrl+Alt+F3 is a text login in any case.
#
# SDDM_THEMES, SDDM_CONF, SDDM_ACTIVE and SUDO are seams for the tests.
#
set -uo pipefail

THEME="dotfiles-login"
themes="${SDDM_THEMES:-/usr/share/sddm/themes}"
conf="${SDDM_CONF:-/etc/sddm.conf}"
sudo="${SUDO-sudo}"
kept="$conf.before-$THEME"      # the settings as they were before the first install
off="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/login-theme-off"     # removed on purpose
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() { echo "✗ $1" >&2; exit 1; }
[[ $EUID -ne 0 || -z $sudo ]] || die "Run this as your own user, not with sudo. It asks for your password itself."

staging=$(mktemp -d) || exit 1
trap 'rm -rf -- "$staging"' EXIT

# The theme as SDDM gets it: the shared view is a link in the repo and a copy
# here, because the greeter cannot read a home.
stage() {
    cp -RL -- "$script_dir/login" "$staging/theme" || die "Cannot copy the theme"
    rm -rf -- "$staging/theme/greet/test" "$staging/theme/greet/style/"*.sh
    [[ ! -f $themes/$THEME/theme.conf.user ]] || cp -- "$themes/$THEME/theme.conf.user" "$staging/theme/"
    mkdir -p "$staging/theme/Backgrounds"
    local paper
    for paper in "$themes/$THEME/Backgrounds/wallpaper.jpg" "${XDG_CACHE_HOME:-$HOME/.cache}/current_wallpaper"; do
        [[ -f $paper ]] && { cp -L -- "$paper" "$staging/theme/Backgrounds/wallpaper.jpg"; break; }
    done
    chmod -R u=rwX,go=rX "$staging/theme"
}

# Loads it the way the login does, without a window, and wants to hear from the
# theme itself: SDDM reports a broken one only in its log and goes on without it.
works() {
    local log="$staging/log"
    command -v sddm-greeter-qt6 >/dev/null || die "sddm-greeter-qt6 is missing: this theme needs SDDM 0.21 or newer"
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 \
        timeout -k 2 "${SDDM_TEST_SECONDS:-45}" sddm-greeter-qt6 --test-mode --theme "$staging/theme" >"$log" 2>&1 &
    local greeter=$!
    # Its answer ends the wait, plus a second for errors that come right after.
    while kill -0 "$greeter" 2>/dev/null; do
        if grep -qE "$THEME: ready|Fallback to embedded theme" "$log"; then sleep 1; break; fi
        sleep 0.2
    done
    kill "$greeter" 2>/dev/null
    wait "$greeter" 2>/dev/null
    grep -q "$THEME: ready" "$log" && ! grep -qE 'Fallback to embedded theme|(Reference|Type|Syntax)Error' "$log" && return 0
    sed 's/^/  /' "$log" >&2
    return 1
}

current() { awk '/^\[/ { theme = ($0 == "[Theme]") } theme && /^[ \t]*Current[ \t]*=/ { sub(/^[^=]*=[ \t]*/, ""); sub(/[ \t]+$/, ""); print; exit }' "$1" 2>/dev/null; }

# choose <theme>: writes Current= in [Theme]; an empty one drops the line.
choose() {
    { cat "$conf" 2>/dev/null || true; } | awk -v name="$1" '
        function put() { if (name != "" && !done) print "Current=" name; done = 1 }
        /^\[/ { if (theme) put(); theme = ($0 == "[Theme]"); print; if (theme) { seen = 1; put() } next }
        theme && /^[ \t]*Current[ \t]*=/ { next }
        { print }
        END { if (!seen && name != "") { print "[Theme]"; print "Current=" name } }' >"$staging/sddm.conf" || die "Cannot read $conf"
    [[ $(current "$staging/sddm.conf") == "$1" ]] || die "Cannot set the theme in $conf; nothing was changed"
    $sudo install -m 0644 "$staging/sddm.conf" "$conf.new" && $sudo mv -f -- "$conf.new" "$conf" || die "Cannot write $conf"
}

uses_sddm() {
    local unit
    unit=${SDDM_ACTIVE:-$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null)}
    [[ ${unit##*/} == sddm.service ]]
}

# The helper brings wallpaper and colours; an older one knows nothing of them.
follow() {
    [[ -z ${SDDM_NO_SYNC:-} ]] || return 0
    bash "$script_dir/setup-sudo.sh" >/dev/null || echo "! Colours are not in step yet: run $script_dir/setup-sudo.sh" >&2
    bash "$script_dir/update_sddm.sh" </dev/null >/dev/null || true
}

put_in() {
    echo "Testing the login screen..."
    works || die "SDDM cannot show this theme here. Nothing was changed."
    echo "✓ It loads"
    # Beside the old one and then in its place: SDDM never sees half a theme.
    $sudo rm -rf -- "$themes/.$THEME.new" "$themes/.$THEME.old" &&
        $sudo cp -R -- "$staging/theme" "$themes/.$THEME.new" &&
        { [[ -z $sudo ]] || $sudo chown -R root:root "$themes/.$THEME.new"; } || die "Cannot copy the theme to $themes"
    # On the disk before SDDM is pointed at it: after a power cut the files could
    # be empty, and SDDM shows no login at all for a theme without its metadata.
    sync -f -- "$themes/.$THEME.new" || die "Cannot write the theme to the disk"
    if [[ -d $themes/$THEME ]]; then $sudo mv -- "$themes/$THEME" "$themes/.$THEME.old" || die "Cannot replace the old copy"; fi
    $sudo mv -- "$themes/.$THEME.new" "$themes/$THEME" || die "Cannot install the theme"
    $sudo rm -rf -- "$themes/.$THEME.old"
    echo "✓ Installed in $themes/$THEME"
    if [[ $(current "$conf") != "$THEME" ]]; then
        if [[ -f $conf ]]; then $sudo cp -- "$conf" "$kept"; else $sudo install -m 0644 /dev/null "$kept"; fi || die "Cannot keep a copy of $conf"
        choose "$THEME"
    fi
    echo "✓ It is the login screen from the next start on"
    follow
}

case "${1:-}" in
    preview)
        stage
        sddm-greeter-qt6 --test-mode --theme "$staging/theme"
        ;;
    install)
        stage
        put_in
        rm -f -- "$off"
        echo "  To go back: $script_dir/setup-theme.sh remove"
        ;;
    auto)
        uses_sddm || exit 0
        if [[ -e $off ]]; then echo "The login screen stays as you left it ($script_dir/setup-theme.sh install switches the new one on)"; exit 0; fi
        if [[ -d $themes/$THEME && $(current "$conf") != "$THEME" ]]; then echo "The login screen stays the theme you picked"; exit 0; fi
        stage
        if [[ -d $themes/$THEME ]] && diff -rq "$staging/theme" "$themes/$THEME" >/dev/null 2>&1; then
            echo "✓ The login screen is already current"
            follow
        else
            echo "Your password is needed to install the login screen and the helper that keeps its wallpaper and colours in step."
            put_in
        fi
        ;;
    remove)
        if [[ $(current "$conf") == "$THEME" ]]; then
            before=$(current "$kept")
            [[ -z $before || -d $themes/$before ]] || before=''
            choose "$before"
            if [[ -n $before ]]; then echo "✓ The login screen is $before again"; else echo "✓ The login screen is the one of SDDM again"; fi
        fi
        $sudo rm -rf -- "${themes:?}/$THEME" && $sudo rm -f -- "$kept" || die "Cannot delete $themes/$THEME"
        [[ ${2:-} == --for-now ]] || { mkdir -p -- "${off%/*}" && : >"$off"; }
        echo "✓ Removed"
        ;;
    *)
        echo "Usage: setup-theme.sh preview|install|auto|remove [--for-now]" >&2
        exit 2
        ;;
esac
