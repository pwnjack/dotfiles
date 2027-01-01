#!/bin/bash
# Exercise the notifications' model and views without a compositor or a bus.
set -euo pipefail
test_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/qml-test.sh
. "$test_dir/../../../scripts/lib/qml-test.sh"
if command -v node >/dev/null 2>&1; then node "$test_dir/model.mjs"
else echo 'skip: notifications model tests (node is not installed)'; fi
qml_test 'notifications' "$test_dir" "$@"
