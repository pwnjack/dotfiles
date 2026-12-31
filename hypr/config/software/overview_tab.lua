-- Super+Tab. A press steps to the next window at once, as it always did; held
-- a moment longer it opens the workspace overview, and while that is open each
-- press steps through the windows there.

local M = {}

local HOLD = 180 -- ms; a tap is over well before this
local AGAIN = 20
local SCRIPT = "$HOME/.config/scripts/hyprland/overview.sh "
local waiting

function M.press(back)
    return function()
        if waiting then waiting:set_enabled(false) end
        waiting = nil
        if #hl.get_layers({ namespace = "overview" }) > 0 then
            hl.exec_cmd(SCRIPT .. (back and "back" or "tab"))
            return
        end
        hl.dispatch(hl.dsp.window.cycle_next({ next = not back }))
        -- Asked twice: when a slow frame held Hyprland up, the first timer runs
        -- before the release that is already waiting to be read.
        waiting = hl.timer(function()
            waiting = hl.is_key_down("Tab") and hl.timer(function()
                waiting = nil
                if hl.is_key_down("Tab") then hl.exec_cmd(SCRIPT .. "tab") end
            end, { timeout = AGAIN, type = "oneshot" }) or nil
        end, { timeout = HOLD, type = "oneshot" })
    end
end

return M
