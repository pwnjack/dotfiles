#!/bin/bash
#
# Media status for waybar with --follow, and for hyprlock with --plain.
#
# --follow runs for as long as the bar: playerctl reports every change on the
# bus, and each report is only a wake-up. The player is then chosen afresh, and
# a line is printed when the chosen one differs from the last, so an idle bar
# runs nothing. playerctl 2.4.1 says nothing when one of several players quits
# (only when the last one does), so with two or more the choice is also checked
# again every MEDIA_RECHECK seconds. Without either flag, one JSON line is
# printed, or nothing.
#
# Emits JSON so the module can carry a tooltip. Built with jq because track
# titles are arbitrary text -- a quote or backslash in a song name would
# break hand-written JSON and blank the module.
#
# hyprlock labels take one line of plain text, not JSON, so it calls this with
# --plain: same icon and truncation, no tooltip, no <span> (the lock screen
# has its own font_size and does not share waybar's scale). Both modes still
# escape Pango entities -- hyprlock parses label markup exactly as waybar does.
#
# The glyph is wrapped in <span size='large'> to match the bar scale: every
# module sits at 14px and promotes its glyph by a fifth. See waybar/style.css.
# Because the markup counts toward waybar's max-length, that key is deliberately
# absent from the module config -- truncation happens here instead, on the
# rendered "Artist - Title" label.
#
# Which player is shown is decided by medialib.sh, not by a stored preference.
# A left click opens the media card (media-popover.sh); the middle click and
# the scroll bindings are transport controls (mediactl.sh).
#

# shellcheck source=./medialib.sh
. "$(dirname "${BASH_SOURCE[0]}")/medialib.sh"

MAXLEN=38
DEFAULT_ICON=$'\U000f075a'

# Tooltip line markers. Deliberately not the bar's own glyph: a quarter note
# against the bar's beamed note reads as "this line is the song" rather than
# as a repeat of the module icon. Each was rendered and looked at before being
# chosen -- nf-md-disc, the obvious first pick for the album line, is absent
# from FiraCode Nerd Font and came out as a literal "H#" despite fc-list
# reporting the codepoint as covered.
ICON_SONG=$'\U000f0388'      # music-note
ICON_ARTIST=$'\U000f0803'    # account-music
ICON_ALBUM=$'\U000f0025'     # album

ICON_PLAYING=$'\U000f040a'   # play
ICON_PAUSED=$'\U000f03e4'    # pause
ICON_STOPPED=$'\U000f04db'   # stop

mode="json"
case "${1:-}" in
    --plain) mode="plain" ;;
    --follow) mode="follow" ;;
esac

# & must be replaced first or it would re-escape the entities produced by the
# other two. The backslashes are required: since bash 5.2 a bare & in a ${//}
# replacement expands to the matched text, so "&lt;" would yield "<lt;".
pango() {
    local s=${1//&/\&amp;}
    s=${s//</\&lt;}
    printf '%s' "${s//>/\&gt;}"
}

# The glyph is not configurable. There used to be an options/mediaicon, but it
# was only ever consulted when the module was pinned to a single player, and
# the module was always in "all" mode -- so for its whole life it was read by
# nothing. Wiring it up during a rewrite silently swapped the bar's note glyph
# for whatever stale value the file held. One icon, in one place, is the honest
# arrangement.
icon="$DEFAULT_ICON"

# render <line> -- the chosen player's line from medialib.sh as this mode's output.
render() {
    local name status title artist album label short status_icon

    # MEDIA_SEP, not a tab: see the comment on it in medialib.sh.
    IFS="$MEDIA_SEP" read -r name status title artist album <<< "$1"

    # Nothing playing: stay silent so waybar hides the module.
    [ -z "$title" ] && return 0

    # "Artist - Title" when the player gives an artist, which for music is the half
    # that identifies the song -- Spotify titles like "Before Taxes (feat. The
    # 1978ers)" say nothing about who made it. Browsers put the channel here, so a
    # YouTube tab reads "Smoke - Inside Alcatraz", which is also what you want.
    label="$title"
    [ -n "$artist" ] && label="$artist - $title"

    # Truncate the whole label, not the title alone: the artist is part of the
    # width now, and the bar's budget is the same either way. Truncating before
    # escaping is what keeps a cut from landing inside an &amp;.
    short="$label"
    [ "${#short}" -gt "$MAXLEN" ] && short="${short:0:$MAXLEN}…"

    # playerctl reports Playing, Paused or Stopped. Anything else it ever invents
    # gets the stop glyph rather than no glyph, so the status line never loses its
    # left margin and the block stays aligned.
    case "$status" in
        Playing) status_icon="$ICON_PLAYING" ;;
        Paused)  status_icon="$ICON_PAUSED" ;;
        *)       status_icon="$ICON_STOPPED" ;;
    esac

    if [ "$mode" = "plain" ]; then
        printf '%s  %s\n' "$(pango "$icon")" "$(pango "$short")"
        return 0
    fi

    jq -nc \
        --arg icon "$icon" \
        --arg short "$short" \
        --arg title "$title" \
        --arg artist "$artist" \
        --arg album "$album" \
        --arg status "$status" \
        --arg name "$name" \
        --arg i_song "$ICON_SONG" \
        --arg i_artist "$ICON_ARTIST" \
        --arg i_album "$ICON_ALBUM" \
        --arg i_status "$status_icon" '
        # Waybar parses every label as Pango markup, so an ampersand in a track
        # name -- "Simon & Garfunkel" -- is malformed markup and blanks the
        # module. Escape before embedding, same order as the shell pango() above.
        def pango: gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;");
        {
            text: ("<span size=\"large\">" + ($icon | pango) + "</span>  "
                   + ($short | pango)),
            # A glyph per line, so the three values are told apart by what they
            # are rather than by the order they happen to be in. Absent fields
            # still drop out entirely -- a lone album glyph beside nothing would
            # be worse than the plain list this replaces.
            tooltip: ([($i_song + "  " + ($title | pango)),
                       (if $artist == "" then empty
                        else ($i_artist + "  " + ($artist | pango)) end),
                       (if $album  == "" then empty
                        else ($i_album  + "  " + ($album  | pango)) end)]
                      | join("\n")
                      + "\n\n" + $i_status + "  " + ($status | pango)
                      + " · " + ($name | pango)),
            class: ($status | ascii_downcase)
        }'
}

# follow -- one JSON line per change, for as long as Waybar reads them. Waybar
# hides the module on an empty text.
follow() {
    local events watcher parent=$PPID ppid _ now last=none out wait status i
    local -a players
    command -v playerctl >/dev/null 2>&1 || return 0

    exec {events}< <(exec playerctl -a -F metadata \
        --format '{{playerName}}{{status}}{{title}}{{artist}}{{album}}' 2>/dev/null)
    watcher=$!
    # shellcheck disable=SC2064 # the pid as it is now
    trap "kill $watcher 2>/dev/null" EXIT
    trap 'exit 0' TERM INT HUP PIPE

    while :; do
        mapfile -t players < <(_media_snapshot_all)
        now=$(printf '%s\n' "${players[@]}" | media_pick)
        if [ "$now" != "$last" ]; then
            out=$(render "$now")
            printf '%s\n' "${out:-{\"text\":\"\"\}}" || return 0
            last=$now
        fi

        wait=60
        (( ${#players[@]} > 1 )) && wait=${MEDIA_RECHECK:-5}
        read -r -t "$wait" -u "$events" _
        status=$?
        if (( status > 128 )); then
            # Re-parented: Waybar died without stopping this script.
            read -r _ _ _ ppid _ < "/proc/$BASHPID/stat" && [ "$ppid" = "$parent" ] || return 0
        elif (( status != 0 )); then
            # playerctl is gone; clear the bar and let restart-interval retry.
            echo '{"text":""}'
            return 0
        else
            # A track change is a burst of reports: take them as one, but never
            # wait on a player that does not stop.
            for (( i = 0; i < 10; i++ )); do
                read -r -t 0.05 -u "$events" _ || break
            done
        fi
    done
}

if [ "$mode" = follow ]; then
    follow
else
    render "$(media_snapshot)"
fi
