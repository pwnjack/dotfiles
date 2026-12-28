#!/bin/bash
#
# Checks that every package install.sh asks for still exists upstream.
#
# Usage: scripts/upstream/check-packages.sh [install.sh]
#
# Decides as install.sh does: a name in a configured pacman repo is installed
# from there, and any other name goes to the AUR helper. So a package that
# moves from a repo to the AUR is fine, and one found in neither would break a
# fresh install.
#
# Exits 0 when every package exists, 1 when one is missing, 2 when that cannot
# be told (no synced pacman databases, the AUR does not answer, no list).
#
# Reads the synced databases as they are: run `pacman -Sy` first where that is
# safe (a container, never a desktop: it invites a partial upgrade). CI runs
# this weekly, see .github/workflows/upstream.yml.
#
set -uo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/install-packages.sh
. "$SELF_DIR/../lib/install-packages.sh"

INSTALLER="${1:-$SELF_DIR/../../install.sh}"
AUR_RPC="https://aur.archlinux.org/rpc/v5/info"

cannot_tell() {
    echo "check-packages: $1" >&2
    exit 2
}

for tool in pacman curl jq; do
    command -v "$tool" >/dev/null 2>&1 || cannot_tell "$tool is not installed"
done

mapfile -t packages < <(install_packages "$INSTALLER")
[ "${#packages[@]}" -gt 0 ] || cannot_tell "no packages found in $INSTALLER"

# Without databases every name would look like an AUR one.
declare -A in_repo=()
while IFS= read -r pkg; do
    in_repo["$pkg"]=1
done < <(pacman -Slq 2>/dev/null)
[ "${#in_repo[@]}" -gt 0 ] || cannot_tell "pacman has no synced databases"

not_in_repo=()
for pkg in "${packages[@]}"; do
    [ -n "${in_repo[$pkg]:-}" ] || not_in_repo+=("$pkg")
done

missing=()
if [ "${#not_in_repo[@]}" -gt 0 ]; then
    args=()
    for pkg in "${not_in_repo[@]}"; do
        args+=(--data-urlencode "arg[]=$pkg")
    done
    # The AUR drops requests when busy, and a dropped one says nothing about
    # the packages, so retry before giving up.
    reply="$(curl -fsS -G --retry 5 --retry-all-errors --max-time 30 "${args[@]}" "$AUR_RPC")" \
        || cannot_tell "the AUR did not answer"
    # An RPC error comes back as HTTP 200 with type "error".
    aur_names="$(jq -er 'select(.type == "multiinfo") | "ok", .results[].Name' <<< "$reply" 2>/dev/null)" \
        || cannot_tell "the AUR sent an answer that is not a package list"

    declare -A in_aur=()
    while IFS= read -r pkg; do
        in_aur["$pkg"]=1
    done < <(tail -n +2 <<< "$aur_names" | sed '/^$/d')

    for pkg in "${not_in_repo[@]}"; do
        if [ -n "${in_aur[$pkg]:-}" ]; then
            echo "AUR: $pkg"
        else
            missing+=("$pkg")
        fi
    done
fi

for pkg in ${missing[@]+"${missing[@]}"}; do
    # A renamed package usually still provides its old name.
    providers="$(pacman -Sp --print-format '%n' -dd -- "$pkg" 2>/dev/null | sort -u | paste -sd ' ')"
    echo "MISSING: $pkg is in no repo and not in the AUR${providers:+ (now provided by: $providers)}"
done

echo
echo "${#packages[@]} packages: $(( ${#packages[@]} - ${#not_in_repo[@]} )) in the repos, $(( ${#not_in_repo[@]} - ${#missing[@]} )) in the AUR, ${#missing[@]} missing"
[ "${#missing[@]}" -eq 0 ]
