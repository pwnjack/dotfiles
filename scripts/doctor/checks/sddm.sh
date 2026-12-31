#!/bin/bash
#
# SDDM greeter wallpaper sync health.
#
# The privileged targets are not repeated here. The sudoers drop-in and
# installed-helper paths come from setup-sudo.sh, which owns their definitions;
# the default theme is parsed from the tracked root-helper source for the same
# reason. Changing any of them therefore changes setup and diagnosis together.
#
# This check is intentionally absent on hosts whose display manager is not
# SDDM. The dotfiles can be used elsewhere, and a dormant SDDM directory there
# is configuration material rather than a broken live service.
#
# SUDO -L IS THE AUTHORITY FOR THE GRANT. Merely finding a sudoers file cannot
# prove that sudo parsed it, that a later rule did not alter the result, or that
# it belongs to this user. The effective non-interactive listing is the same
# boundary the watcher depends on.

# Host filesystem seams let the dependency-free tests exercise real parsing
# and mtime comparisons without reading or writing the machine's /etc, /usr or
# cache. They default to the live paths in an ordinary doctor run.
DOCTOR_SDDM_CONF="${DOCTOR_SDDM_CONF:-/etc/sddm.conf}"
DOCTOR_SDDM_THEMES="${DOCTOR_SDDM_THEMES:-/usr/share/sddm/themes}"
DOCTOR_SDDM_AWWW_CACHE="${DOCTOR_SDDM_AWWW_CACHE:-$HOME/.cache/awww}"

# Each host probe is isolated so tests can replace host state without replacing
# the check's decisions.
_sddm_is_display_manager() {
    local unit

    if [ -n "${DOCTOR_SDDM_DISPLAY_MANAGER:-}" ]; then
        [ "$DOCTOR_SDDM_DISPLAY_MANAGER" = "sddm" ]
        return
    fi

    unit=$(systemctl show -p Id --value display-manager.service 2>/dev/null)
    if [ -n "$unit" ]; then
        [ "$unit" = "sddm.service" ]
        return
    fi

    # systemctl cannot reach the system bus from some containers and sandboxes,
    # while the systemd display-manager symlink remains readable and canonical.
    unit=$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null)
    [ "${unit##*/}" = "sddm.service" ]
}

_sddm_watcher_running() {
    pgrep -f -- "$DOCTOR_ROOT/sddm/watch_wallpaper.sh" >/dev/null 2>&1
}

_sddm_have_ffmpeg() {
    command -v ffmpeg >/dev/null 2>&1
}

_sddm_username() {
    id -un 2>/dev/null
}

# Resolve directories before checking ownership: a root-owned symlink into a
# user-owned directory is still a user-controlled destination for root writes.
_sddm_resolved_owner() {
    local resolved

    resolved=$(readlink -f -- "$1" 2>/dev/null) || return 0
    stat -c '%U' -- "$resolved" 2>/dev/null
}

# _sddm_resolved_others_writable <dir> -> 0 when group or others may write to
# the resolved directory: the helper refuses such a destination, since another
# user could swap its entries while root writes there.
_sddm_resolved_others_writable() {
    local resolved mode

    resolved=$(readlink -f -- "$1" 2>/dev/null) || return 1
    mode=$(stat -c '%a' -- "$resolved" 2>/dev/null) || return 1
    [[ "$mode" =~ [2367][0-7]$|[2367]$ ]]
}

# _sddm_check_dir <label> <dir> — the resolved directory must be root-owned and
# not writable by others. Returns 1 when it reported a finding.
_sddm_check_dir() {
    local owner
    owner=$(_sddm_resolved_owner "$2")
    if [ -z "$owner" ]; then
        err "cannot determine ownership of the resolved SDDM $1 directory: $2" \
            "restore a root-owned SDDM $1 directory before enabling wallpaper sync"
    elif [ "$owner" != "root" ]; then
        err "resolved SDDM $1 directory is owned by $owner, not root — the privileged helper writes into a user-controlled directory: $2" \
            "restore root ownership of the $1 directory before enabling wallpaper sync"
    elif _sddm_resolved_others_writable "$2"; then
        err "resolved SDDM $1 directory is writable by others — the helper refuses it, so greeter sync fails: $2" \
            "sudo chmod go-w $(doctor_q "$2")"
    else
        return 0
    fi
    return 1
}

# GNU stat does not dereference symlinks unless -L is supplied. Keep that
# property: the cache-file write itself is the event the watcher consumes.
_sddm_path_mtime() {
    stat -c '%Y' -- "$1" 2>/dev/null
}

_sddm_newest_awww_entry() {
    local candidate candidate_mtime newest="" newest_mtime=""

    for candidate in "$DOCTOR_SDDM_AWWW_CACHE"/*/*; do
        [ -f "$candidate" ] || continue
        candidate_mtime=$(_sddm_path_mtime "$candidate")
        [ -n "$candidate_mtime" ] || continue
        if [ -z "$newest_mtime" ] || [ "$candidate_mtime" -gt "$newest_mtime" ]; then
            newest="$candidate"
            newest_mtime="$candidate_mtime"
        fi
    done

    [ -n "$newest" ] && printf '%s\n' "$newest"
}

# _sddm_has_passwordless_grant <listing> <helper> <user> — the helper with the
# user as its one argument, exactly as setup-sudo.sh writes the rule.
_sddm_has_passwordless_grant() { doctor_sudo_grant "$1" "$2 $3"; }

# The privileged helper must remain self-contained after it is copied outside
# the user's home, so its fallback cannot live in a sourced shared file. Parse
# the assignment at the point where the source applies it instead.
_sddm_default_theme() {
    # The dollar expression is the literal syntax being parsed, not shell code.
    # shellcheck disable=SC2016
    sed -n 's/^\[\[ -z "\$current_theme" \]\] && current_theme="\([^"]*\)"$/\1/p' "$1"
}

# The Current key anywhere in the [Theme] section: the same grammar as
# sddm/update_sddm_root.sh, so the doctor and the helper agree on the theme.
_sddm_current_theme() {
    awk '/^\[/ { theme = ($0 == "[Theme]") } theme && /^[ \t]*Current[ \t]*=/ { sub(/^[^=]*=[ \t]*/, ""); sub(/[ \t]+$/, ""); print; exit }' "$DOCTOR_SDDM_CONF" 2>/dev/null
}

check_sddm() {
    # Silent means silent: not even a group heading belongs on a non-SDDM host.
    _sddm_is_display_manager || return 0

    group "SDDM"

    local before
    before=$(doctor_findings)
    local setup_script="$DOCTOR_ROOT/sddm/setup-sudo.sh"
    local root_source="$DOCTOR_ROOT/sddm/update_sddm_root.sh"
    local update_script="$DOCTOR_ROOT/sddm/update_sddm.sh"
    local watcher="$DOCTOR_ROOT/sddm/watch_wallpaper.sh"
    local sudoers_file installed_helper default_theme current_theme
    local theme_dir backgrounds_dir background sudo_listing grant_user helper_state
    local trigger trigger_mtime background_mtime

    if [ ! -f "$setup_script" ]; then
        err "cannot derive SDDM privileged paths because sddm/setup-sudo.sh is missing" \
            "restore $(doctor_q "$setup_script") from the dotfiles repository"
        return 0
    fi

    sudoers_file=$(doctor_assignment "$setup_script" SUDOERS_FILE)
    installed_helper=$(doctor_assignment "$setup_script" INSTALLED_HELPER)
    if [ -z "$sudoers_file" ] || [ -z "$installed_helper" ]; then
        err "cannot derive SDDM privileged paths from sddm/setup-sudo.sh" \
            "restore the plain path assignments in $(doctor_q "$setup_script")"
        return 0
    fi

    default_theme=$(_sddm_default_theme "$root_source")
    if [ -z "$default_theme" ]; then
        err "cannot derive the default SDDM theme from sddm/update_sddm_root.sh" \
            "restore the default-theme assignment in $(doctor_q "$root_source")"
        return 0
    fi

    sudo_listing=$(doctor_sudo_listing || true)
    grant_user=$(_sddm_username)
    if [ -n "$grant_user" ] &&
       _sddm_has_passwordless_grant "$sudo_listing" "$installed_helper" "$grant_user"; then
        :
    else
        err "$installed_helper is not in the effective passwordless sudo permissions (expected via $sudoers_file)" \
            "run $(doctor_q "$setup_script")"
    fi

    if [ -L "$installed_helper" ]; then
        err "installed SDDM wallpaper helper must not be a symlink: $installed_helper" \
            "run $(doctor_q "$setup_script")"
    elif [ ! -f "$installed_helper" ]; then
        err "installed SDDM wallpaper helper is missing: $installed_helper" \
            "run $(doctor_q "$setup_script")"
    else
        helper_state=$(doctor_file_state "$installed_helper")
        if [ "$helper_state" != "root:root 755" ]; then
            err "installed SDDM wallpaper helper has unsafe ownership or mode ($helper_state; expected root:root 755)" \
                "run $(doctor_q "$setup_script")"
        fi
        if ! cmp -s "$root_source" "$installed_helper"; then
            warn "installed SDDM wallpaper helper differs from the tracked source" \
                 "re-run $(doctor_q "$setup_script")"
        fi
    fi

    if ! _sddm_have_ffmpeg; then
        err "ffmpeg is not installed — the SDDM wallpaper updater cannot convert images" \
            "install ffmpeg with sudo pacman -S ffmpeg"
    fi

    if ! _sddm_watcher_running; then
        warn "SDDM wallpaper watcher is not running — wallpaper switches will not reach the greeter" \
             "start $(doctor_q "$watcher") or log into Hyprland again"
    fi

    current_theme=$(_sddm_current_theme)
    [ -n "$current_theme" ] || current_theme="$default_theme"
    theme_dir="$DOCTOR_SDDM_THEMES/$current_theme"
    backgrounds_dir="$theme_dir/Backgrounds"
    background="$backgrounds_dir/wallpaper.jpg"

    if [ -d "$theme_dir" ] && _sddm_check_dir theme "$theme_dir" && [ -d "$backgrounds_dir" ]; then
        _sddm_check_dir Backgrounds "$backgrounds_dir"
    fi

    if [ ! -e "$background" ]; then
        warn "SDDM greeter background is missing: $background" \
             "after repairing passwordless sudo, run $(doctor_q "$update_script")"
    fi

    trigger=$(_sddm_newest_awww_entry)
    if [ -n "$trigger" ] && [ -e "$background" ]; then
        trigger_mtime=$(_sddm_path_mtime "$trigger")
        background_mtime=$(_sddm_path_mtime "$background")
        if [ -n "$trigger_mtime" ] && [ -n "$background_mtime" ] &&
           [ "$trigger_mtime" -gt "$background_mtime" ]; then
            warn "SDDM greeter background is older than the newest awww cache update — the last sync did not complete" \
                 "after repairing passwordless sudo, run $(doctor_q "$update_script")"
        fi
    fi

    # The installed copy of the dotfiles' own login theme, whether chosen or not.
    # diff follows the repo's link to the shared view; what setup-theme.sh leaves
    # out and what the helper writes are not differences.
    local login_theme="$DOCTOR_SDDM_THEMES/dotfiles-login"
    if [ -d "$login_theme" ] && [ -d "$DOCTOR_ROOT/sddm/login" ] &&
       ! diff -rq -x test -x '*.sh' -x Backgrounds -x 'theme.conf.user' "$DOCTOR_ROOT/sddm/login" "$login_theme" >/dev/null 2>&1; then
        warn "the installed login screen differs from the one in the repository" \
             "run $(doctor_q "$DOCTOR_ROOT/sddm/setup-theme.sh") install"
    fi

    ok_if_clean "$before" "SDDM wallpaper sync is healthy"
}
