#!/bin/bash
#
# Autostart daemons, respawn.sh units gone failed, D-Bus role ownership, and
# install.sh package drift.
#
# Four independent probes share one module because they are the four ways
# this repo's runtime state can silently diverge from its config without any
# file going missing (which the other checks already cover):
#
#   1. Daemon list — derived from bare-binary `hl.exec_cmd()` calls in
#      autostart.lua, the same source binaries.sh already scans. A line is a
#      daemon candidate only when its first token has no `/`, `~/` or `$`
#      prefix: those forms name a one-shot script or an unresolved variable,
#      neither of which is "a process that should still be alive". This is
#      deliberately the same split binaries.sh uses for the identical reason.
#
#      The `~/*` case pattern is quoted: unquoted, it is tilde-expanded to the
#      running user's home before matching and never matches a literal "~/".
#
#   1b. Wrapped daemons — the respawn.sh lines of the same list. Their package
#      may ship D-Bus activation naming a systemd user unit, which starts a
#      second copy when a client calls the bus name before ours owns it. The
#      copy exits at once and the unit ends `failed`; a drop-in under
#      systemd/user/<unit>.d/ keeps it from starting, and a unit that is
#      failed anyway is WARN. Unit names equal binary names here; an unknown
#      unit is not failed, so a daemon without one needs no special case.
#
#   2. Package drift — PACKAGES and AUR_PACKAGES arrays parsed out of
#      install.sh by scripts/lib/install-packages.sh, whose header has the
#      layout it assumes.
#
#   3. D-Bus role ownership — DOCTOR_DBUS_ROLE names one well-known bus name
#      that only a single process can hold. Only the notification daemon is in
#      scope; scaling to more would need the variable to become a newline list
#      and the lookup below to loop over it, which is not worth building for a
#      set of one.
#
#      Which packages compete for that name is DERIVED, not listed. Every
#      program able to own a well-known bus name ships an activation file
#      under /usr/share/dbus-1/services declaring `Name=<bus-name>`, and
#      `pacman -Qoq` maps that file back to its package. Installing a third
#      notification daemon therefore extends coverage on its own.
#
#      pacman's own Provides field is deliberately NOT used. Verified on the
#      live system: `pacman -Qi mako` and `pacman -Qi swaync` both print
#      "Provides : None", so a Provides lookup finds nothing and the orphan
#      finding — the reason this section exists — would never fire.
#
# Severity: a daemon not running is WARN (one feature — the thing it does —
# stops working, but the session is fine). Everything else here is INFO: who
# owns a D-Bus name, an orphaned config directory, a package drifted out of
# install.sh — all tidiness, nothing broken. Nothing in this module is ever
# ERROR: there is no daemon whose absence breaks the session itself (that is
# what binaries.sh's WARN-only stance already argues for the same targets).
#
# Accepted risks:
#
#   * The daemon-running check does not verify a matching package is
#     installed first: "autostart declares it, so it is expected to be alive"
#     is the whole rule. The binary-to-package name mapping is not 1:1, and
#     reconstructing it is its own project. A daemon that was deliberately
#     uninstalled still gets one WARN instead of silence — a known false
#     positive, cheap to dismiss, cheaper than a wrong map.
#
#   * `pgrep -x` matches on `comm`, which the kernel truncates at 15 bytes.
#     Every name in this repo's autostart.lua is short enough that this never
#     bites, so no workaround is implemented. `pgrep -f` was tried and
#     rejected: it matches full command lines, so `pgrep -f swaync` can match
#     an unrelated shell invocation that merely mentions "swaync" in its argv.
#

# shellcheck source=../../lib/install-packages.sh
source "${BASH_SOURCE[0]%/*}/../../lib/install-packages.sh"

# The single-owner bus name being audited. See the header note on why this
# stays one value instead of a newline list.
DOCTOR_DBUS_ROLE="org.freedesktop.Notifications"

# _svc_autostart_daemons -> bare-binary autostart targets, one per line,
# deduplicated.
_svc_autostart_daemons() {
    local conf="$DOCTOR_ROOT/hypr/config/setup/autostart.lua" line first rest
    local commands
    [ -f "$conf" ] || return 0
    commands="$(sed -nE 's/^[[:space:]]*hl\.exec_cmd\("([^"]*)"\).*/\1/p' "$conf")"

    while read -r line; do
        line="${line%&}"
        read -r first rest <<< "$line"
        # respawn.sh only supervises: the daemon is the command it wraps.
        case "$first" in
            */scripts/hyprland/respawn.sh) read -r first _ <<< "$rest" ;;
        esac
        [ -n "$first" ] || continue
        # Quoted: an unquoted ~/* here is tilde-expanded to $HOME before the
        # case match runs, so it would never match a literal "~/" in a file.
        case "$first" in
            /*|'~'/*|'$'*) continue ;;
        esac
        printf '%s\n' "$first"
    done < <(printf '%s\n' "$commands") | sort -u
}

# _svc_wrapped_daemons -> the autostart targets started through respawn.sh,
# one per line, deduplicated, by base name (as respawn.sh names them), so the
# polkit agent's path gives the unit name a lookup would use.
_svc_wrapped_daemons() {
    local conf="$DOCTOR_ROOT/hypr/config/setup/autostart.lua"
    [ -f "$conf" ] || return 0
    sed -nE 's/^[[:space:]]*hl\.exec_cmd\("[^"]*\/scripts\/hyprland\/respawn\.sh +([^ "]*\/)?([^ "\/]+).*"\).*/\2/p' "$conf" | sort -u
}

# _svc_unit_failed <unit> -> 0 when that systemd user unit is in the failed
# state. Non-zero when systemctl is absent or the unit is unknown.
_svc_unit_failed() {
    command -v systemctl >/dev/null 2>&1 || return 1
    systemctl --user is-failed --quiet "$1" 2>/dev/null
}

# _svc_install_packages -> every PACKAGES/AUR_PACKAGES entry in install.sh,
# one per line, deduplicated.
_svc_install_packages() {
    install_packages "$DOCTOR_ROOT/install.sh"
}

# _svc_is_running <name> -> 0 if a process with that exact `comm` is alive.
# Its own function so tests can stub it: the real answer is this machine's
# process table at the moment the suite runs.
_svc_is_running() {
    command -v pgrep >/dev/null 2>&1 || return 1
    pgrep -x "$1" >/dev/null 2>&1
}

# _svc_missing_packages -> the install.sh packages pacman does not consider
# installed (a package providing the name counts), one per line. One pacman
# call for the whole list: one `pacman -Q` per package took half a doctor run.
_svc_missing_packages() {
    command -v pacman >/dev/null 2>&1 || return 0
    local pkgs
    mapfile -t pkgs < <(_svc_install_packages)
    [ "${#pkgs[@]}" -gt 0 ] || return 0
    pacman -T -- "${pkgs[@]}" 2>/dev/null || true
}

# _svc_bus_owner <bus-name> -> the process name that owns it on the session
# bus, or empty (and non-zero) if nothing does (busctl lists a name that could
# be activated with the process "-") or busctl is unavailable.
_svc_bus_owner() {
    command -v busctl >/dev/null 2>&1 || return 1
    busctl --user list 2>/dev/null | awk -v n="$1" '$1 == n && $3 != "-" { print $3; found=1 } END { exit !found }'
}

# Where D-Bus publishes its activation files. Overridable for tests.
DOCTOR_DBUS_SERVICES="${DOCTOR_DBUS_SERVICES:-/usr/share/dbus-1/services}"

# _svc_role_service_files <bus-name> -> activation files declaring that name.
# Split out from the package lookup below so the scanning half can be tested
# against a fixture directory without needing pacman to know about it.
_svc_role_service_files() {
    [ -d "$DOCTOR_DBUS_SERVICES" ] || return 0
    grep -lFx "Name=$1" "$DOCTOR_DBUS_SERVICES"/*.service 2>/dev/null
}

# _svc_role_providers <bus-name> -> package names owning that name's activation files (see header §3).
_svc_role_providers() {
    local file pkg

    command -v pacman >/dev/null 2>&1 || return 0

    while read -r file; do
        [ -n "$file" ] || continue
        pkg="$(pacman -Qoq "$file" 2>/dev/null)"
        [ -n "$pkg" ] || continue
        printf '%s\n' "$pkg"
    done < <(_svc_role_service_files "$1")
}

# _svc_is_shell <process> -> 0 when that is Quickshell, under any of the names
# its process goes by. quickshell/notifications owns the name then, and SwayNC
# with its config is the way back (scripts/hyprland/notifications.sh).
_svc_is_shell() { case "$1" in qs|quickshell|.quickshell*|.qs*) return 0 ;; esac; return 1; }

# _svc_fell_back -> 0 when notifications.sh gave up on Quickshell this session.
_svc_fell_back() { [ -e "${XDG_RUNTIME_DIR:-/tmp}/notifications/fell-back" ]; }

# _svc_has_bus -> 0 when there is a session bus to ask who owns a name.
_svc_has_bus() { command -v busctl >/dev/null 2>&1 && busctl --user list >/dev/null 2>&1; }

# _svc_has_tracked_config <dir> -> 0 if git tracks anything under DOCTOR_ROOT/dir.
# Derived from git rather than `[ -d ]` so an untracked leftover directory
# (build output, a stray cache) is never mistaken for a repo-managed config,
# matching how symlinks.sh and references.sh source their truth from git.
_svc_has_tracked_config() {
    [ -n "$(git -C "$DOCTOR_ROOT" ls-files -- "$1" 2>/dev/null | head -n1)" ]
}

check_services() {
    group "Services"

    local before
    before=$(doctor_findings)
    local daemon pkg owner candidate

    # --- 1. autostart daemons actually running -----------------------------
    while read -r daemon; do
        [ -n "$daemon" ] || continue
        _svc_is_running "$daemon" && continue
        warn "'$daemon' is declared in autostart.lua but is not running" \
             "check what happened to it: journalctl --user -b | grep $(doctor_q "$daemon")"
    done < <(_svc_autostart_daemons)

    # --- 1b. respawn.sh daemons whose packaged unit started a second copy ---
    while read -r daemon; do
        [ -n "$daemon" ] || continue
        _svc_unit_failed "$daemon.service" || continue
        warn "'$daemon' runs under respawn.sh but its unit $(doctor_q "$daemon.service") is failed" \
             "systemctl --user status $(doctor_q "$daemon.service"); then systemctl --user reset-failed $(doctor_q "$daemon.service")"
    done < <(_svc_wrapped_daemons)

    # --- 2. install.sh packages actually installed --------------------------
    while read -r pkg; do
        [ -n "$pkg" ] || continue
        note "install.sh lists '$pkg' but it is not installed" \
             "pacman -S $(doctor_q "$pkg")   (or your AUR helper, if it is AUR-only)"
    done < <(_svc_missing_packages)

    # --- 3. D-Bus role ownership + orphaned notification-daemon configs ----
    local bus_name="$DOCTOR_DBUS_ROLE"
    owner="$(_svc_bus_owner "$bus_name")"
    if [ -z "$owner" ] && _svc_has_bus; then
        warn "nothing owns $bus_name: no notification is shown" \
             "log out and in, or run $(doctor_q "$DOCTOR_ROOT/scripts/hyprland/notifications.sh") apply"
    fi
    if _svc_fell_back; then
        warn "the Quickshell notifications and password prompt stopped working, SwayNC took over" \
             "read failed.log in $(doctor_q "${XDG_RUNTIME_DIR:-/tmp}/notifications"), then run $(doctor_q "$DOCTOR_ROOT/scripts/hyprland/notifications.sh") apply"
    fi
    if [ -n "$owner" ] && ! _svc_is_shell "$owner"; then
        while read -r candidate; do
            [ -n "$candidate" ] || continue
            [ "$candidate" = "$owner" ] && continue
            _svc_has_tracked_config "$candidate" || continue
            note "'$candidate' is installed with a tracked config at $(doctor_q "$candidate")/ but does not own $bus_name — its config has no effect while '$owner' holds the name" \
                 "either uninstall $(doctor_q "$candidate"), or stop '$owner' and let $(doctor_q "$candidate") own $bus_name"
        done < <(_svc_role_providers "$bus_name")
    fi

    ok_if_clean "$before" "every autostart daemon is running, no respawn.sh unit has failed, install.sh packages are present, and no D-Bus role is contested"
}
