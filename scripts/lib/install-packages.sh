#!/bin/bash
#
# The one parser of install.sh's package arrays. Sourced, never executed.
# The doctor (package drift) and scripts/upstream/check-packages.sh (does each
# package still exist upstream) both read the list through it.
#
# It assumes what install.sh does today: each array opens on its own line and
# closes on a `)` at column 0. An entry it cannot see would go unchecked in
# silence, so scripts/upstream/test-check-packages.sh compares its output on
# the real install.sh with what bash makes of the same arrays.
#

# install_packages <install.sh> -> every PACKAGES/AUR_PACKAGES entry, one per
# line, sorted and deduplicated. Nothing when the file is absent.
install_packages() {
    [ -f "$1" ] || return 0

    awk '
        /^(PACKAGES|AUR_PACKAGES)=\(/ { inside = 1; next }
        inside && /^\)/               { inside = 0; next }
        inside                        { print }
    ' "$1" | sed 's/#.*//' | tr -d '"' | tr ' ' '\n' | sed '/^[[:space:]]*$/d' | sort -u
}
