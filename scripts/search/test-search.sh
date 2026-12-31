#!/bin/bash
# The search bar's helper, with the desktop's programs stubbed and a private HOME.
set -uo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(cd -- "$here/../.." && pwd)
# shellcheck source=scripts/lib/assert.sh
. "$root/scripts/lib/assert.sh"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home/.config/options" "$tmp/home/.config/scripts/lib"
cp "$root/scripts/lib/options.sh" "$tmp/home/.config/scripts/lib/"
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" XDG_CACHE_HOME="$tmp/cache" LOG="$tmp/log"
real_path=$PATH
export PATH="$tmp/bin:$PATH"

stub() { printf '#!/bin/bash\n%s\n' "$2" > "$tmp/bin/$1"; chmod +x "$tmp/bin/$1"; }
log_args='{ printf "%s" "${0##*/}"; printf " [%s]" "$@"; echo; } >> "$LOG"'
search() { : > "$LOG"; bash "$here/search.sh" "$@"; }

# Clipboard: the entry travels on stdin only, and a failed decode copies nothing.
stub cliphist "$log_args"$'\n[ "$1" = decode ] && { read -r line; [ "$line" = "$(printf "1\\thello")" ] && printf "hello in full"; }; exit 0'
stub wl-copy "$log_args"$'\ncat > "$LOG.copied"'
printf '1\thello' | search clip-copy
assert_eq "$(cat "$LOG.copied")" "hello in full" "a chosen entry is decoded and copied"
assert_not_contains "$(cat "$LOG")" "hello" "its text is never an argument"
rm -f "$LOG.copied"
printf '9\tgone' | search clip-copy
check_status=$?
assert_eq "$check_status" "1" "an entry that is gone fails"
assert_eq "$(ls "$LOG.copied" 2>/dev/null)" "" "and leaves the clipboard alone"
printf '1\thello' | search clip-delete
assert_contains "$(cat "$LOG")" "cliphist [delete]" "deleting goes to cliphist"
assert_eq "$(printf '👍' | search copy; cat "$LOG.copied")" "👍" "an emoji is copied as it is"

# The calculator: what qalc is asked.
stub qalc "$log_args"$'\n[ "$*" = "-e -t 1" ] || echo 42'
asked() { sed -n 's/.* \[-t\] \[\(.*\)\]$/\1/p' "$LOG" | tail -1; }
assert_eq "$(search sum '6*7')" "42" "a sum is answered"
assert_eq "$(asked)" "6*7" "and asked as typed"
search sum '-5+3' >/dev/null; assert_eq "$(asked)" "0-5+3" "a leading minus is not an option"
search sum '5 ft 3 in to cm' >/dev/null; assert_eq "$(asked)" "5 ft 3 in to -cm" "a conversion asks for one unit"
search sum '255 to hex' >/dev/null; assert_eq "$(asked)" "255 to hex" "a number base is left alone"
assert_not_contains "$(cat "$LOG")" "[-e]" "a plain sum does not go online"
search sum '20 eur to usd' >/dev/null; assert_contains "$(cat "$LOG")" "[-e]" "a currency refreshes the rates"
search sum '20 eur to usd' >/dev/null; assert_not_contains "$(cat "$LOG")" "[-e]" "once a day"
stub qalc 'printf "error: x\nmore\n"'
assert_eq "$(search sum '2+'; echo $?)" "1" "two lines are not a result"

# The web: the browser's own engine where it can be asked.
stub xdg-open "$log_args"; stub zen-browser "$log_args"; stub chromium "$log_args"
echo zen-browser > "$XDG_CONFIG_HOME/options/browser"
search web 'a & b'; assert_eq "$(cat "$LOG")" "zen-browser [--search] [a & b]" "Zen searches with its own engine"
echo chromium > "$XDG_CONFIG_HOME/options/browser"
search web 'https://example.org/x'; assert_eq "$(cat "$LOG")" "xdg-open [https://example.org/x]" "a URL is opened"
if command -v jq >/dev/null 2>&1; then
    search web 'a & b'; assert_eq "$(cat "$LOG")" "xdg-open [https://duckduckgo.com/?q=a%20%26%20b]" "another browser gets an escaped URL"
else
    echo 'skip: escaped search URL (jq is not installed)'
fi

# Files, with the real fd.
if PATH=$real_path command -v fd >/dev/null 2>&1; then
    mkdir -p "$HOME/Documents" "$HOME/.local" "$HOME/p/node_modules" "$HOME/[x]"
    touch "$HOME/Documents/Tax Report.pdf" "$HOME/.local/report" "$HOME/p/node_modules/report.js" "$HOME/.config/report.lua" "$HOME/[x]/-odd *.txt" "$HOME/Documents/report old"
    touch -d '2 months ago' "$HOME/Documents/report old"
    found=$(search files 'report' | tr '\0' '\n' | sort)
    assert_contains "$found" "$HOME/Documents/Tax Report.pdf" "a file is found by part of its name, in any case"
    assert_contains "$found" "$HOME/.config/report.lua" "the config folder is searched"
    assert_not_contains "$found" ".local/" "other hidden folders are not"
    assert_not_contains "$found" "node_modules" "nor are package folders"
    assert_eq "$(search files 'report tax' | tr '\0' '\n')" "$HOME/Documents/Tax Report.pdf" "every word has to match, in any order"
    assert_eq "$(search files '[x]' | tr '\0' '\n')" "$HOME/[x]/" "a pattern character is itself, and a folder ends in a slash"
    assert_eq "$(search files '-odd *' | tr '\0' '\n')" "$HOME/[x]/-odd *.txt" "a leading dash is no option"
    recent=$(search recent | tr '\0' '\n')
    assert_contains "$recent" "Tax Report.pdf" "recent files are listed"
    assert_not_contains "$recent" "report old" "old ones are not"
else
    echo 'skip: file search (fd is not installed)'
fi
assert_eq "$(search nonsense 2>/dev/null; echo $?)" "2" "an unknown command is a usage error"

test_summary search
