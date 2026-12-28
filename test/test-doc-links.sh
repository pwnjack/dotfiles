#!/bin/bash
#
# Tests that the documentation holds together: every relative link in a tracked
# Markdown file names a file, and a heading when it has an anchor, and every
# page under docs/ is listed in docs/README.md.
#
# It lives in test/ so the pre-commit hook runs it on every commit: renaming a
# file or a heading breaks links in pages the commit does not touch.
#
# Standalone, exit 1 on any failure. Needs python3.
#
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# shellcheck disable=SC1091 # Shared libraries are checked separately.
# shellcheck source=scripts/lib/assert.sh
. "$ROOT/scripts/lib/assert.sh"

if ! command -v python3 >/dev/null 2>&1; then
    echo "skip: documentation links (python3 is not installed)"
    exit 0
fi

# doc_problems <root> <links|index> -- one line per problem, none when clean.
doc_problems() {
    git -C "$1" ls-files -z -- '*.md' | python3 -c '
import os, re, sys
from urllib.parse import unquote

root, mode = sys.argv[1:]
pages = [p for p in sys.stdin.read().split("\0") if p]


def lines(path):
    """The lines of a page outside its fenced code blocks."""
    fence = None
    with open(os.path.join(root, path), encoding="utf-8") as page:
        for number, line in enumerate(page, 1):
            mark = re.match(r"\s*(```|~~~)", line)
            if mark and fence in (None, mark[1]):
                fence = None if fence else mark[1]
            elif not fence:
                yield number, line


def anchors(path):
    """The anchors GitHub gives the headings of a page."""
    found = set()
    for _, line in lines(path):
        heading = re.match(r"#{1,6}\s+(.*?)\s*#*\s*$", line)
        if heading:
            text = re.sub(r"\[([^]]*)\]\([^)]*\)", r"\1", heading[1])
            slug = re.sub(r"[^\w\- ]", "", text.lower()).replace(" ", "-")
            name, n = slug, 0
            while name in found:
                n += 1
                name = f"{slug}-{n}"
            found.add(name)
    return found


def links(path):
    for number, line in lines(path):
        for target in re.findall(r"\]\(([^)\s]+)\)", re.sub(r"`[^`]*`", "", line)):
            if not re.match(r"[a-z][a-z0-9+.-]*:", target):
                name, _, anchor = target.partition("#")
                base = os.path.dirname(path)
                file = os.path.normpath(os.path.join(base, unquote(name))) if name else path
                yield number, target, file, anchor


if mode == "links":
    for path in pages:
        for number, target, file, anchor in links(path):
            if not os.path.exists(os.path.join(root, file)):
                print(f"{path}:{number}: {target}: no such file")
            elif anchor and file.endswith(".md") and anchor not in anchors(file):
                print(f"{path}:{number}: {target}: no such heading")
else:
    index = "docs/README.md"
    listed = {file for _, _, file, _ in links(index)}
    for path in pages:
        if path.startswith("docs/") and path != index and path not in listed:
            print(f"{path}: not listed in {index}")
' "$1" "$2" || echo "the checker itself failed"
}

check() {
    local problems
    problems=$(doc_problems "$ROOT" "$1")
    if [ -z "$problems" ]; then pass "$2"; else fail "$2" "$problems"; fi
}
check links "every relative link in the documentation resolves"
check index "every page under docs/ is listed in docs/README.md"

# --- the checks would actually catch a problem --------------------------------

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/docs"
git -C "$TMP" init -q
cat > "$TMP/docs/README.md" <<'EOF'
# Index
[good](page.md#a-heading--more) [bad file](gone.md) [bad heading](page.md#gone)
`[code](ignored.md)` [web](https://example.com/x.md)
```
[fenced](ignored.md)
```
EOF
printf '# Page\n## A heading & more\n' > "$TMP/docs/page.md"
printf '# Orphan\n' > "$TMP/docs/orphan.md"
git -C "$TMP" add docs

assert_eq "$(doc_problems "$TMP" links)" "docs/README.md:2: gone.md: no such file
docs/README.md:2: page.md#gone: no such heading" "a missing file and a missing heading are both reported, and nothing else"
assert_eq "$(doc_problems "$TMP" index)" "docs/orphan.md: not listed in docs/README.md" \
    "a page the index leaves out is reported"

# shellcheck disable=SC2119 # No summary name is intentional.
test_summary
