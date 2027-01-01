#!/bin/bash
# Sourced by record.sh and screenshot.sh: the windows slurp offers to pick from.

# window_rects -> one "X,Y WxH" box per window on a visible workspace (a monitor's
# shown special workspace included), for slurp -r. Workspaces are compared by
# address: since Hyprland 0.57 a named or special one has no id. Before that there
# is only the id. A monitor showing no special workspace has "" (or id 0).
window_rects() {
    local visible
    visible=$(hyprctl monitors -j 2>/dev/null \
        | jq -c '[.[] | .activeWorkspace, .specialWorkspace | .address // .id] | map(select(. != null and . != "" and . != 0))' 2>/dev/null) || return 1
    hyprctl clients -j 2>/dev/null | jq -r --argjson ws "$visible" '
        .[] | select(.mapped and (.hidden | not) and (.workspace | (.address // .id) as $w | any($ws[]; . == $w)))
        | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"'
}
