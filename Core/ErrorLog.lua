-- Core/ErrorLog.lua
-- Session error log shown in Settings -> Debug.
-- Chains into the current Lua error handler (works alongside !BugGrabber) and
-- records every error with a timestamp so the addon can be debugged in-game.

local ADDON_NAME, JugoUI = ...

JugoUI.ErrorLog = { entries = {}, count = 0 }
local log = JugoUI.ErrorLog
local MAX = 60

local function capture(err)
    log.count = log.count + 1
    local e = log.entries
    e[#e + 1] = ("[%s] #%d\n%s"):format(date("%H:%M:%S"), log.count, tostring(err))
    if #e > MAX then table.remove(e, 1) end
end

-- Chain: keep whatever handler is installed (BugGrabber etc.) working.
local orig = geterrorhandler()
seterrorhandler(function(err)
    pcall(capture, err)
    if orig then return orig(err) end
end)

function log:GetText()
    if #self.entries == 0 then
        return "Keine Lua-Fehler in dieser Session aufgezeichnet."
    end
    return table.concat(self.entries, "\n\n------------------------------\n\n")
end

function log:Clear()
    wipe(self.entries)
    self.count = 0
end
