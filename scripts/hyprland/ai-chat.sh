#!/bin/bash
# Super+A: toggle the AI sidebar. Closing it while a reply is arriving hides
# it; the process exits once the reply is saved.
set -euo pipefail
[[ $# -eq 0 ]] || { echo 'Usage: ai-chat.sh' >&2; exit 2; }
# shellcheck source=scripts/lib/qs-launch.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/qs-launch.sh"
qs_launch ai-chat ai-chat 'AI sidebar' 'the AI sidebar'
if qs_ipc toggle >/dev/null 2>&1; then exit 0; fi
command -v node >/dev/null 2>&1 || qs_fail 'Install nodejs to use the AI sidebar.'
qs_theme AI_CHAT
# The terminal colours of the palette, for code.
declare -a wal=()
if wal_load; then export AI_CHAT_GREEN="${wal[2]}" AI_CHAT_YELLOW="${wal[3]}" AI_CHAT_BLUE="${wal[4]}"; fi
# Prose is easier to read in the interface font than in the terminal's.
AI_CHAT_TEXT_FONT=$(option "$config_dir/options/font-gtk" sans-serif)
export AI_CHAT_TEXT_FONT
# "Attach a picture" then opens the desktop's own file chooser.
export QT_QPA_PLATFORMTHEME=xdgdesktopportal
qs_start
