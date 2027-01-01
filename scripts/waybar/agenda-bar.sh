#!/bin/bash
# Waybar custom/agenda: the next event beside the clock. Reads only
# agenda.json (rendered by scripts/calendar/sync.sh, which also sends signal
# 12), options/bar-agenda and options/clock. It runs every minute of the day, so
# it starts one program, jq: dates are bash's own printf, never `date`. Empty
# text hides the module; the tooltip is the shown event in full (title, time,
# calendar, location).
#   soon   in progress, or starting within 12 h (default)
#   today  in progress, or starting before midnight
#   next   in progress, or the next one however far (a later day shows its date)
#   hidden nothing (the module does no work)
# An all-day event today shows when no timed one does.
set -euo pipefail
runtime=${CALENDAR_RUNTIME_DIR:-${XDG_RUNTIME_DIR:-/run/user/$UID}/calendar}
options=${CALENDAR_OPTIONS:-$HOME/.config/options}
icon=$'\U000F00ED'
empty() { echo '{"text":"","class":"empty"}'; exit 0; }
# shellcheck source=scripts/lib/options.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/options.sh"

mode=$(option "$options/bar-agenda" soon)
case $mode in soon|today|next) ;; hidden) empty ;; *) mode=soon ;; esac
[[ -r $runtime/agenda.json ]] || empty

# when <epoch> <format>: sets REPLY to that local time.
when() { printf -v REPLY "%($2)T" "$1"; }
# day_start <epoch>: sets REPLY to the midnight that began its local day. The
# second step puts right a day whose clock changed since then.
day_start() {
    local at=$1 h m s
    when "$at" '%H %M %S'; read -r h m s <<<"$REPLY"
    at=$((at - 10#$h * 3600 - 10#$m * 60 - 10#$s))
    when "$at" '%H %M'; read -r h m <<<"$REPLY"
    if ((10#$h >= 12)); then at=$((at + 86400)); fi
    REPLY=$((at - 10#$h * 3600 - 10#$m * 60))
}

now=${AGENDA_NOW:-$EPOCHSECONDS}
day_start "$now"; today=$REPLY
day_start $((today + 93600)); midnight=$REPLY   # 26 hours on is tomorrow, whatever the clock did
case $mode in
    soon) until=$((now + 43200)) ;;
    today) until=$((midnight - 1)) ;;
    next) until=9999999999 ;;
esac
# The event to show, one field to a unit separator (a tab would collapse an
# empty field). Words come out ready for both of their readers: escaped for
# Pango, which parses the bar text and the tooltip, then for JSON.
IFS=$'\x1f' read -r kind start end all_day title short calendar location < <(jq -r --argjson now "$now" --argjson until "$until" '
    def words: tostring | gsub("[\u001f\n]"; " ") | gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;") | tojson[1:-1];
    ([.[] | select(.allDay | not)] | sort_by(.startEpoch)) as $timed
    | [ ($timed | map(select(.startEpoch <= $now and $now < .endEpoch)) | first | select(.) | . + {kind: "now"}),
        ($timed | map(select(.startEpoch > $now and .startEpoch <= $until)) | first | select(.) | . + {kind: "soon"}),
        ([.[] | select(.allDay and .startEpoch <= $now and $now < .endEpoch)] | first | select(.) | . + {kind: "allday"}) ]
    | first // empty
    | [.kind, .startEpoch, .endEpoch, .allDay, (.title | words),
       (.title | if length > 24 then .[:23] + "…" else . end | words), (.calendar // "" | words), (.location // "" | words)]
    | map(tostring) | join("\u001f")' "$runtime/agenda.json" 2>/dev/null) || empty
[[ -n $kind ]] || empty

fmt='%H:%M'
[[ $(option "$options/clock") == 12h ]] && fmt='%I:%M %p'
when "$start" "$fmt"; from=$REPLY
when "$end" "$fmt"; to=$REPLY
when "$start" '%a %d'; first_day=$REPLY
last=$((end - 1))     # the end is exclusive: an event ending at midnight ends the day before
when "$start" '%F'; spans=$REPLY
when "$last" '%F'; if [[ $spans == "$REPLY" ]]; then spans=''; fi

case $kind in
    now) text="now · $short" ;;
    allday) text=$short ;;
    soon)
        # In "next" mode an event on a later day shows its date; every other
        # soon event shows its time, in the clock's 12/24 h.
        if [[ $mode == next ]] && (( start >= midnight )); then text="$first_day · $short"
        else text="$from $short"; fi ;;
esac
# The tooltip is the event in full: the whole title, when, and where. Days
# are named whenever the event is not within today, since the bar text may show
# only a time: a later day, or an event running past midnight either way.
if [[ $all_day == true ]]; then
    span='all day'
    if [[ $spans ]]; then when "$last" '%a %d'; span="$first_day – $REPLY · all day"; fi
elif [[ $spans ]]; then
    when "$end" '%a %d'; span="$first_day $from – $REPLY $to"
else
    span="$from–$to"
    if (( start < today || start >= midnight )); then span="$first_day · $span"; fi
fi
tooltip="<b>$title</b>\\n$span${calendar:+ · $calendar}${location:+\\n$location}"
printf '{"text":"%s %s","class":"%s","tooltip":"%s"}\n' "$icon" "$text" "$kind" "$tooltip"
