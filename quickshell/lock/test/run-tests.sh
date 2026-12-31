#!/bin/bash
# The lock screen's decisions about monitors, the clock's place and grace. What
# it draws is tested in quickshell/greet, how it is watched in
# scripts/hyprland/test-lock-screen.sh.
set -euo pipefail
test_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if command -v node >/dev/null 2>&1; then node "$test_dir/model.mjs"
else echo 'skip: lock model tests (node is not installed)'; fi
