#!/bin/bash
# Exercise the shared lock and login view and its model without a compositor.
set -euo pipefail
test_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/qml-test.sh
. "$test_dir/../../../scripts/lib/qml-test.sh"
if command -v node >/dev/null 2>&1; then node "$test_dir/model.mjs"
else echo 'skip: greet model tests (node is not installed)'; fi
qml_test greet "$test_dir" "$@"
