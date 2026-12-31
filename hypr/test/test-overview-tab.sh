#!/bin/bash
# Super+Tab: a tap cycles windows, a hold opens the overview (overview_tab.lua),
# run under plain Lua with a stand-in for Hyprland's API.
set -uo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
lua=$(command -v lua || command -v luajit) || { echo "skip: test-overview-tab (no lua)"; exit 0; }

LUA_PATH="$here/../?.lua;;" "$lua" - <<'LUA'
local log, timers, down, layers = {}, {}, false, {}
local function add(text) log[#log + 1] = text end
hl = {
    dsp = { window = { cycle_next = function(o) return o.next and "next" or "previous" end } },
    dispatch = add,
    exec_cmd = function(cmd) add(cmd:match("%S+$")) end,
    get_layers = function() return layers end,
    is_key_down = function() return down end,
    timer = function(fn)
        local timer = { on = true, fn = fn }
        function timer:set_enabled(on) self.on = on end
        timers[#timers + 1] = timer
        return timer
    end,
}
local function fire(once)
    repeat
        local due = timers
        timers = {}
        for _, timer in ipairs(due) do if timer.on then timer.on = false; timer.fn() end end
    until once or #timers == 0
end
local failed, checks = 0, 0
local function check(want, what)
    checks = checks + 1
    local got = table.concat(log, " ")
    if got ~= want then failed = failed + 1; print(("FAIL: %s (got '%s', want '%s')"):format(what, got, want)) end
    log = {}
end

local tab = require("config.software.overview_tab")
local press, back = tab.press(false), tab.press(true)
press(); check("next", "a press steps at once")
fire(); check("", "a tap opens nothing")
back(); fire(); check("previous", "with Shift the other way")
down = true
press(); fire(); check("next tab", "held, it opens the overview")
press(); fire(true); down = false; fire(); check("next", "a release read late is still a tap")
down = true
press(); press(); fire(); check("next next tab", "two quick presses open it once")
layers = { {} }
press(); back(); fire(); check("tab back", "in the open overview each press steps there")
print(("test-overview-tab: %d checks, %d failed"):format(checks, failed))
os.exit(failed == 0 and 0 or 1)
LUA
