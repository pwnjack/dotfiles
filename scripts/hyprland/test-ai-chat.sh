#!/bin/bash
#
# Tests for scripts/hyprland/ai-chat.sh: Super+A asks a running sidebar over
# IPC first and starts one only when none answers, with the palette and the
# interface font. qs, node and notify-send are fakes; XDG_CONFIG_HOME is a
# fixture tree.
#
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$TEST_DIR/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# shellcheck source=scripts/lib/assert.sh
. "$ROOT/scripts/lib/assert.sh"

config="$TMP/config"
mkdir -p "$config/scripts/theming" "$config/quickshell/ai-chat" "$config/options" "$TMP/bin"
ln -s "$ROOT/scripts/theming/palette.sh" "$config/scripts/theming/palette.sh"
: > "$config/quickshell/ai-chat/shell.qml"
echo 'Example Sans' > "$config/options/font-gtk"
export LOG="$TMP/log"
cat > "$TMP/bin/qs" <<'EOF'
#!/bin/bash
printf 'qs %s bg=%s accent=%s green=%s font=%s\n' "$*" "${AI_CHAT_BACKGROUND-}" "${AI_CHAT_ACCENT-}" "${AI_CHAT_GREEN-}" "${AI_CHAT_TEXT_FONT-}" >> "$LOG"
case "$*" in *"ipc call ai-chat toggle"*) [ -e "$LOG.running" ]; exit ;; *ping) grep -q -- --no-duplicate "$LOG"; exit ;; esac
exit 0
EOF
printf '#!/bin/bash\nexit 0\n' | tee "$TMP/bin/notify-send" > "$TMP/bin/node"
chmod +x "$TMP/bin/"*

launch() {
    : > "$LOG"
    XDG_CONFIG_HOME="$config" XDG_CACHE_HOME="$TMP/cache" PATH="$TMP/bin:$PATH" bash "$TEST_DIR/ai-chat.sh" "$@"
}

touch "$LOG.running"
launch
assert_contains "$(cat "$LOG")" "ipc call ai-chat toggle" "a running sidebar is toggled"
case "$(cat "$LOG")" in *--no-duplicate*) fail "and not started again" ;; *) pass "and not started again" ;; esac

rm "$LOG.running"
launch
started=$(grep -- '--no-duplicate' "$LOG")
assert_contains "$started" "bg=#" "the palette reaches the sidebar"
assert_contains "$started" "accent=#" "the accent reaches the sidebar"
assert_contains "$started" "font=Example Sans" "prose uses the interface font"

launch extra 2>/dev/null; rc=$?
assert_eq "$rc" 2 "an argument is a usage error"

test_summary ai-chat
