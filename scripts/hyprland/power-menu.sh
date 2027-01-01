#!/bin/bash
# power-menu.sh [logout] -- Super+Shift+L and the bar's power button: toggle
# the power menu. Super+Shift+Q opens it on the log out question. Nothing of
# it runs while it is closed. When Quickshell cannot show it, the Rofi menu
# opens instead: this is the way to shut down, so it must never be a dead key.
set -euo pipefail
[[ $# -eq 0 || $* == logout ]] || { echo 'Usage: power-menu.sh [logout]' >&2; exit 2; }
# shellcheck source=scripts/lib/qs-launch.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/qs-launch.sh"

# In a subshell, so that a failure (qs_fail notifies and exits) comes back here
# and the launch lock is let go.
if (
    qs_launch power-menu power 'Power menu' 'the power menu'
    if qs_ipc toggle >/dev/null 2>&1; then exit 0; fi
    qs_theme POWER
    POWER_UPTIME=$(uptime -p 2>/dev/null) || POWER_UPTIME=
    export POWER_UPTIME POWER_ASK="${1:-}"
    qs_start
); then exit 0; fi
command -v rofi >/dev/null 2>&1 || exit 1
exec "$config_dir/rofi/powermenu.sh"
