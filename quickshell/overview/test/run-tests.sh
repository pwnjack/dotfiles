#!/bin/bash
# Exercise the overview's model and its real QML view without a compositor.
set -euo pipefail
test_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/qml-test.sh
. "$test_dir/../../../scripts/lib/qml-test.sh"
if command -v node >/dev/null 2>&1; then node "$test_dir/model.mjs"
else echo 'skip: overview model tests (node is not installed)'; fi
qml_test overview "$test_dir" "$@"
