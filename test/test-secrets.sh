#!/bin/bash
#
# No tracked file holds a credential. This repo is public, and an API key was
# committed here once. The suite runs on every commit (the pre-commit hook gives
# it the staged tree), so a key is stopped before it can be pushed.
# Only file names and rule names are printed, never the match.
#
set -uo pipefail
REPO_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$REPO_DIR/scripts/lib/assert.sh"
TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT

declare -A rules=(
    [google]='AIza[0-9A-Za-z_-]{35}'
    [openai-anthropic]='\bsk-[A-Za-z0-9_-]{32,}'
    [groq]='\bgsk_[A-Za-z0-9]{40,}'
    [github]='\b(gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{60,})'
    [aws]='\b(AKIA|ASIA)[A-Z0-9]{16}\b'
    [slack]='\bxox[abprs]-[A-Za-z0-9-]{20,}'
    [private-key]='-----BEGIN ([A-Z]+ )*PRIVATE KEY-----'
    [apple-app-password]='\b(password|secret|pw)["'\'']?[[:space:]]*[=:][[:space:]]*["'\'']?[a-z]{4}(-[a-z]{4}){3}\b'
    [env-value]='^[[:space:]]*(export[[:space:]]+)?[A-Z_]+_(API_KEY|TOKEN|SECRET)=["'\'']?(?!your)[A-Za-z0-9_-]{20,}'
)
# find_secrets <dir> -- "<rule> <file>" for each tracked file of <dir> that matches.
find_secrets() {
    local rule file
    for rule in "${!rules[@]}"; do
        while IFS= read -r -d '' file; do
            printf '%s %s\n' "$rule" "$file"
        done < <(git -C "$1" grep -zlIP -e "${rules[$rule]}" 2>/dev/null)
    done
}

# Samples are assembled here, so this file never matches itself.
git init -q "$TMP/repo"
long=$(printf 'a1B2%.0s' {1..20})
declare -A samples=(
    [google]="key: AIza${long:0:35}"
    [openai-anthropic]="sk-ant-${long:0:40}"
    [groq]="gsk_${long:0:52}"
    [github]="ghp_${long:0:36}"
    [aws]="AKIA""IOSFODNN7EXAMPLE"
    [slack]="xoxb-${long:0:30}"
    [private-key]="-----BEGIN OPENSSH ""PRIVATE KEY-----"
    [apple-app-password]="password = abcd-""efgh-ijkl-mnop"
    [env-value]="MISTRAL_API_KEY=${long:0:32}"
)
for rule in "${!rules[@]}"; do printf '%s\n' "${samples[$rule]}" > "$TMP/repo/$rule"; done
git -C "$TMP/repo" add -A
found=$(find_secrets "$TMP/repo")
for rule in "${!rules[@]}"; do assert_contains "$found" "$rule $rule" "a planted $rule credential is found"; done

if ! git -C "$REPO_DIR" rev-parse --git-dir >/dev/null 2>&1; then
    fail "the repository can be read"
fi
assert_eq "$(find_secrets "$REPO_DIR")" "" "no tracked file holds a credential"

test_summary secrets
