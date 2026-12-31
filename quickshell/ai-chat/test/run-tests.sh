#!/bin/bash
# Exercise the AI sidebar's model, its Markdown and its real QML view without
# a compositor or a network. The helper has its own suite in scripts/ai-chat.
set -euo pipefail
test_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/qml-test.sh
. "$test_dir/../../../scripts/lib/qml-test.sh"
command -v node >/dev/null 2>&1 || { echo 'skip: AI sidebar model tests (node is not installed)'; exit 0; }
node "$test_dir/model.mjs"
qml_test 'AI sidebar' "$test_dir" "$@"
