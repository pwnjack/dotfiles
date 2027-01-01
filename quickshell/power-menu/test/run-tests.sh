#!/bin/bash
# Exercise the power menu's model and view without a compositor.
set -euo pipefail
test_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/qml-test.sh
. "$test_dir/../../../scripts/lib/qml-test.sh"
if command -v node >/dev/null 2>&1; then node "$test_dir/model.mjs"
else echo 'skip: power menu model tests (node is not installed)'; fi
qml_test 'power menu' "$test_dir" "$@"
