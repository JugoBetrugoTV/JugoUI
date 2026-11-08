-- JugoUI Cooldown Text — countdown numbers on every cooldown.
-- We use Blizzard's BUILT-IN cooldown count (the `countdownForCooldowns` CVar)
-- instead of hooking the shared Cooldown metatable. The old metatable hook ran
-- our code inside Blizzard's secure SetCooldown calls and TAINTED the addon
-- (which then forbade the combat-log registration and blocked secure drivers).
-- The CVar gives numbers on ALL cooldowns with zero taint.

local ADDON_NAME, JugoUI = ...

local Cooldowns = {}
JugoUI.Cooldowns = Cooldowns

local defaults = {
    enabled = true,
}

function Cooldowns:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.cooldowns then
        local v = JugoUI.db.profile.cooldowns[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

function Cooldowns:Apply()
    local on = self:GetSetting("enabled") ~= false
    -- Blizzard's native countdown numbers on all cooldown swipes
    pcall(SetCVar, "countdownForCooldowns", on and "1" or "0")
end

Cooldowns.ApplySettings = Cooldowns.Apply

function Cooldowns:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    self:Apply()

    -- Re-assert after login/zoning (account CVar sync can flip it)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function() Cooldowns:Apply() end)
end

local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("Cooldowns", Cooldowns)
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(0.3, function()
        RegisterModule()
        Cooldowns:Initialize()
    end)
end)
