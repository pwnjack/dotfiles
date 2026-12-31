#!/bin/bash
#
# What the search bar asks other programs for (quickshell/search, see
# docs/internals/search-bar.md). One command per call:
#
#   files <query>    matching paths under the home folder and the tracked part
#                    of ~/.config, NUL-separated, folders ending in "/"
#   recent           files changed in the last two weeks, newest first, same format
#   sum <expression> the result, on one line; exit 1 when there is none
#   clip-copy        copies the `cliphist list` line on stdin again
#   clip-delete      forgets the `cliphist list` line on stdin
#   clip-preview     prints the start of the text entry on stdin
#   clip-image <file> decodes the image entry on stdin into <file>
#   clip-wipe        forgets the whole history
#   copy             copies stdin as it is
#   open <path>      opens a file or folder with its default application
#   reveal <uri>     shows a file in the file manager
#   web <query>      searches with the browser's own engine, or opens a URL
#
# Clipboard entries arrive on stdin, never in argv, where any process of the
# machine could read them.
#

set -uo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"

die() { echo "search: $1" >&2; exit "${2:-1}"; }
need() { command -v "$1" >/dev/null 2>&1 || die "$1 is not installed" 127; }

# fd skips hidden and git-ignored files. ~/.config is hidden, so it is named as
# a root of its own: this repo's whitelist .gitignore keeps the applications'
# state there out.
# find_files <exec|""> <fd argument...>
find_files() {
    need fd
    local -a roots=("$HOME")
    [ -d "$config_dir" ] && roots+=("$config_dir")
    ${1:+"$1"} fd --absolute-path --exclude node_modules --exclude __pycache__ "${@:2}" "${roots[@]}" 2>/dev/null
}

files() {
    local -a words=() args=()
    local word
    read -r -d '' -a words <<< "$1"
    [ "${#words[@]}" -gt 0 ] || return 0
    for word in "${words[@]:1}"; do args+=(--and "$word"); done
    # Every word has to be in the name. The cap keeps a common word cheap; the
    # best of what is left is chosen by model.mjs. exec, so that the bar stops
    # fd itself when the next letter is typed, not a shell in front of it.
    find_files exec -0 --ignore-case --fixed-strings --type f --type d --max-results 4000 "${args[@]}" -- "${words[0]}"
}

recent() {
    find_files '' -0 --type f --changed-within 2weeks . \
        | head -z -n 20000 | xargs -0 -r stat --printf '%Y %n\0' 2>/dev/null \
        | sort -z -rn | head -z -n 60 | cut -z -d ' ' -f 2-
    return 0
}

# Exchange rates come with libqalculate and age with it. A sum that names a
# currency refreshes them, at most once a day, from the sources qalc uses (the
# European Central Bank first); nothing else here goes online.
refresh_rates() {
    local stamp="${XDG_CACHE_HOME:-$HOME/.cache}/search-bar/rates"
    [[ ${1,,} =~ [\$€£¥]|(^|[^[:alpha:]])(eur|usd|gbp|jpy|chf|cny|cad|aud|sek|nok|dkk|pln|euros?|dollars?|pounds?|yen)([^[:alpha:]]|$) ]] || return 0
    [ -z "$(find "$stamp" -mmin -1440 2>/dev/null)" ] || return 0
    mkdir -p "${stamp%/*}" && : > "$stamp"
    timeout 4 qalc -e -t 1 </dev/null >/dev/null 2>&1 || true
}

sum() {
    need qalc
    local text=$1 result
    [ "${#text}" -le 200 ] || return 1
    refresh_rates "$text"
    # A leading minus would read as an option of qalc's; "to -mi" asks for
    # miles alone instead of miles, yards and feet.
    [[ $text != -* ]] || text="0$text"
    if [[ $text =~ ^(.+)[[:space:]]+(to|in)[[:space:]]+([[:alpha:]°\$€£¥][^[:space:]]*)$ ]]; then
        local from=${BASH_REMATCH[1]} unit=${BASH_REMATCH[3]}
        [[ ${unit,,} =~ ^(hex|hexadecimal|bin|binary|oct|octal|decimal|fraction|time|utc)$ ]] || text="$from to -$unit"
    fi
    # The caller writes numbers with a decimal point whatever the locale is.
    result=$(LC_ALL=C.UTF-8 timeout 3 qalc -s "decimal comma off" -m 1000 -t "$text" </dev/null 2>/dev/null) || return 1
    [ -n "$result" ] && [[ $result != *$'\n'* ]] || return 1
    printf '%s\n' "$result"
}

# Decoded to a file first: an entry that has gone from the history, or one that
# fails to decode, must not reach wl-copy and replace the clipboard with nothing.
clip_copy() {
    need cliphist
    need wl-copy
    local tmp
    tmp=$(mktemp) || return 1
    # shellcheck disable=SC2064  # the path as it is now
    trap "rm -f -- '$tmp'" EXIT
    cliphist decode > "$tmp" && [ -s "$tmp" ] || return 1
    wl-copy < "$tmp" >/dev/null 2>&1
}

reveal() {
    gdbus call --session --timeout 5 --dest org.freedesktop.FileManager1 --object-path /org/freedesktop/FileManager1 \
        --method org.freedesktop.FileManager1.ShowItems "['$1']" "" >/dev/null 2>&1
}

web() {
    local browser
    # shellcheck source=scripts/lib/options.sh
    . "$config_dir/scripts/lib/options.sh"
    browser=$(option "$config_dir/options/browser")
    if [[ $1 =~ ^[Hh][Tt][Tt][Pp][Ss]?://[^[:space:]]+$ ]]; then
        exec xdg-open "$1"
    fi
    # Firefox and its relatives search with the engine set in the browser.
    if [[ $browser =~ ^(firefox|zen|librewolf|waterfox) ]] && command -v "${browser%% *}" >/dev/null 2>&1; then
        exec "${browser%% *}" --search "$1"
    fi
    exec xdg-open "https://duckduckgo.com/?q=$(printf '%s' "$1" | jq -sRr @uri)"
}

command=${1:-}
[ $# -eq 0 ] || shift
case "$command:$#" in
    files:1) files "$1" ;;
    recent:0) recent ;;
    sum:1) sum "$1" ;;
    clip-copy:0) clip_copy ;;
    clip-delete:0) need cliphist; cliphist delete ;;
    clip-preview:0) need cliphist; cliphist decode | head -c 6000 | iconv -c -t UTF-8 ;;
    clip-image:1) need cliphist; (umask 077; cliphist decode > "$1") ;;
    clip-wipe:0) need cliphist; cliphist wipe ;;
    copy:0) need wl-copy; wl-copy >/dev/null 2>&1 ;;
    open:1) need xdg-open; exec xdg-open "$1" ;;
    reveal:1) reveal "$1" || exec xdg-open "${1%/*}" ;;
    web:1) web "$1" ;;
    *) echo "usage: ${0##*/} files|recent|sum|clip-copy|clip-delete|clip-preview|clip-image|clip-wipe|copy|open|reveal|web [argument]" >&2; exit 2 ;;
esac
