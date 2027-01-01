#!/bin/bash
#
# GPU usage + temperature for waybar: one JSON line, or with --follow one line
# per change for as long as the bar runs.
#
# The only program it starts is nvidia-smi: every reading used to cost five
# (a shell, nvidia-smi, head, tr and jq), twelve times a minute, all day. The
# pause is a read timeout, and a line is printed only when it differs from the
# last, so a steady GPU does not redraw the bar.
#
# The GPU name is vendor-supplied free text, so it is escaped for Pango and
# for JSON before it goes into the tooltip. The glyph is a \U escape:
# private-use characters vanish when retyped.
#
# The glyph is wrapped in <span size='large'> to match the bar's scale: every
# module sits at 14px and promotes its glyph by 20%. See waybar/style.css.
#
# Usage: gpu.sh [WARNING CRITICAL] [--follow]. The alert thresholds come from
# config.jsonc so they sit beside the cpu/memory/disk "states" -- waybar's
# custom modules ignore "states", so this script sets the class itself, and
# style.css colours .warning / .critical the same way for all four readouts.
#

# The Bar page's mode (options/bar-gpu): always, high, or hidden. Read before
# nvidia-smi so a hidden module costs one file read, not a driver probe. A
# change reloads the bar, which starts this again.
BAR_OPTIONS="${BAR_OPTIONS:-$HOME/.config/options}"
# shellcheck source=scripts/lib/options.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/options.sh"
mode=$(option "$BAR_OPTIONS/bar-gpu")
[ "$mode" = hidden ] && exit 0

command -v nvidia-smi >/dev/null 2>&1 || exit 0

warning=${1:-70}
critical=${2:-90}
GLYPH=$'\U0000e266'

# reading -- OUT = the module's JSON, or empty when there is nothing to show.
# No reading means no GPU to report. The same goes for one that is not a
# number: [N/A] from a GPU that does not report utilization, or the error text
# nvidia-smi prints on stdout when the driver is unreachable. Classifying
# either would call an unknown state healthy.
reading() {
    local usage='' temp='' used='' total='' name='' class=ok
    OUT=
    # A GPU is one line; a second GPU's line is left unread.
    IFS=, read -r usage temp used total name < <(
        exec nvidia-smi \
            --query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total,name \
            --format=csv,noheader,nounits 2>/dev/null)
    usage=${usage// /} temp=${temp// /} used=${used// /} total=${total// /} name=${name# }
    [[ $usage =~ ^[0-9]+$ ]] || return 0

    if [ "$usage" -ge "$critical" ]; then class=critical
    elif [ "$usage" -ge "$warning" ]; then class=warning
    fi
    # "high" shows the readout only once it is worth a colour.
    [ "$mode" = high ] && [ "$class" = ok ] && return 0

    # Quoted replacements: bash 5.2 reads a bare & as the matched text.
    name=${name//[[:cntrl:]]/}
    name=${name//&/'&amp;'} name=${name//</'&lt;'} name=${name//>/'&gt;'}
    # shellcheck disable=SC1003 # a literal backslash, not an escaped quote
    name=${name//\\/'\\'} name=${name//\"/'\"'}
    OUT="{\"class\":\"$class\",\"text\":\"<span size='large' letter_spacing='4096'>$GLYPH</span> $usage%\""
    OUT+=",\"tooltip\":\"GPU $usage% [$temp°C]\\n\\n$name\\nVRAM: ${used}MB / ${total}MB\"}"
}

if [ "${3:-}" != --follow ]; then
    reading
    [ -z "$OUT" ] || printf '%s\n' "$OUT"
    exit 0
fi

# A read on a pipe nobody writes is the pause: it times out without a sleep.
exec {tick}<> <(:)
parent=$PPID last='' beat=0
while :; do
    reading
    OUT=${OUT:-'{"text":""}'}
    # Re-sent once a minute unchanged: a closed bar is only noticed on a write.
    beat=$((beat + 1))
    if [ "$OUT" != "$last" ] || ((beat >= 12)); then
        printf '%s\n' "$OUT" || exit 0
        last=$OUT beat=0
    fi
    read -r -t "${GPU_INTERVAL:-5}" -u "$tick" _
    # Re-parented: the bar died without stopping this script.
    { read -r _ _ _ ppid _ < "/proc/$BASHPID/stat"; } 2>/dev/null && [ "$ppid" = "$parent" ] || exit 0
done
