#!/bin/bash
# The AI sidebar's helper against stand-in services on this machine: no key,
# no network, and a private HOME.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
command -v node >/dev/null 2>&1 || { echo 'skip: AI sidebar helper tests (node is not installed)'; exit 0; }
command -v magick >/dev/null 2>&1 || echo 'skip: AI sidebar picture tests (imagemagick is not installed)'
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
HOME="$tmp" node "$here/helper-tests.mjs" "$tmp"
