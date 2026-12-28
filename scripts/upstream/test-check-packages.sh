#!/bin/bash
#
# Tests for check-packages.sh and the install.sh parser it shares with the
# doctor. pacman and curl are stubs on PATH, so nothing here uses the network.
#
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$TEST_DIR/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# shellcheck source=scripts/lib/assert.sh
. "$TEST_DIR/../lib/assert.sh"
# shellcheck source=scripts/lib/install-packages.sh
. "$TEST_DIR/../lib/install-packages.sh"

# --- the parser, against bash's own reading of the real arrays --------------
real="$(
    PACKAGES=() AUR_PACKAGES=()
    eval "$(sed -n '/^\(AUR_\)\?PACKAGES=(/,/^)/p' "$REPO_DIR/install.sh")"
    printf '%s\n' "${PACKAGES[@]}" "${AUR_PACKAGES[@]}" | sort -u
)"
assert_contains "$real" "hyprland" "the real install.sh has a package list"
assert_eq "$(install_packages "$REPO_DIR/install.sh")" "$real" \
    "the parser sees every package bash sees in install.sh"
assert_eq "$(install_packages "$TMP/absent")" "" "no install.sh means no packages"

# --- the check --------------------------------------------------------------
if ! command -v jq >/dev/null 2>&1; then
    echo "  skip: check-packages.sh (jq is not installed)"
    test_summary
    exit
fi

mkdir -p "$TMP/bin"
cat > "$TMP/bin/pacman" <<'STUB'
#!/bin/bash
case "$1" in
    -Slq) printf '%b' "${STUB_REPO-alpha\nbeta\nnew-gamma\n}" ;;
    -Sp) [ "${*: -1}" = gamma ] && echo new-gamma ;;
esac
STUB
cat > "$TMP/bin/curl" <<'STUB'
#!/bin/bash
printf '%s\n' "$*" >> "$STUB_LOG"
[ -z "${STUB_CURL_FAIL:-}" ] || exit 22
printf '%s' "${STUB_AUR:-}"
STUB
chmod +x "$TMP/bin/"*
export PATH="$TMP/bin:$PATH" STUB_LOG="$TMP/log"

cat > "$TMP/install.sh" <<'FIXTURE'
PACKAGES=(
    # a comment naming "ghost"
    "alpha" "beta"
    "gamma"
)

AUR_PACKAGES=(
    "delta-bin"   # why
)
FIXTURE
printf 'PACKAGES=(\n    "alpha" "beta"\n)\n' > "$TMP/repo-only.sh"
printf '#!/bin/bash\n' > "$TMP/empty.sh"

aur() {
    printf '%s\n' "$@" | jq -R '{Name: .}' | jq -sc '{type: "multiinfo", results: .}'
}

# run_check <install.sh> [env...] -- sets $out, $status and $log.
run_check() {
    local installer="$1"
    shift
    : > "$STUB_LOG"
    out=$(env "$@" bash "$TEST_DIR/check-packages.sh" "$installer" 2>&1)
    status=$?
    log=$(cat "$STUB_LOG")
}

run_check "$TMP/install.sh" STUB_AUR="$(aur gamma delta-bin)"
assert_eq "$status" 0 "packages found in a repo or the AUR pass"
assert_contains "$out" "AUR: gamma" "a PACKAGES entry outside the repos is looked up in the AUR"
assert_contains "$out" "4 packages: 2 in the repos, 2 in the AUR, 0 missing" "and the totals add up"
assert_not_contains "$log" "alpha" "a repo package is not asked of the AUR"

run_check "$TMP/install.sh" STUB_AUR="$(aur delta-bin)"
assert_eq "$status" 1 "a package in neither fails"
assert_contains "$out" "MISSING: gamma is in no repo and not in the AUR (now provided by: new-gamma)" \
    "and names what provides it now"

run_check "$TMP/install.sh" STUB_AUR='{"type":"multiinfo","results":[]}'
assert_eq "$status" 1 "an empty AUR answer means missing, not unknown"
assert_contains "$out" "MISSING: delta-bin is in no repo and not in the AUR" "an AUR package that is gone is named"

run_check "$TMP/repo-only.sh"
assert_eq "$status" 0 "a list found wholly in the repos passes"
assert_eq "$log" "" "without asking the AUR"

run_check "$TMP/install.sh" STUB_CURL_FAIL=1
assert_eq "$status" 2 "an unreachable AUR is not reported as missing packages"
assert_not_contains "$out" "MISSING" "and names no package"

run_check "$TMP/install.sh" STUB_AUR='{"type":"error","error":"Too many requests","results":[]}'
assert_eq "$status" 2 "nor is an AUR error answer"

run_check "$TMP/install.sh" STUB_AUR='<html>'
assert_eq "$status" 2 "nor is an answer that is not JSON"

run_check "$TMP/install.sh" STUB_REPO=
assert_eq "$status" 2 "missing pacman databases are not reported as missing packages"

run_check "$TMP/empty.sh"
assert_eq "$status" 2 "an installer without a package list is not a pass"

test_summary
