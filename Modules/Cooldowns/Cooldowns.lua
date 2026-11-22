-- JugoUI Cooldown Text -- countdown numbers on every cooldown.
--
-- Uses Blizzard's BUILT-IN cooldown count (the `countdownForCooldowns` CVar)
-- instead of hooking the shared Cooldown metatable. The old metatable hook ran
-- our code inside Blizzard's secure SetCooldown calls and TAINTED the addon
-- (which then forbade the combat-log registration and blocked secure drivers).
-- The CVar gives numbers on ALL cooldowns with zero taint.

local ADDON_NAME, JugoUI = ...

local Cooldowns = JugoUI.Core:CreateModule("Cooldowns", true)
JugoUI.Cooldowns = Cooldowns

Cooldowns.defaults = { enabled = true }

-- The CVar mirrors the module state: on while enabled, off otherwise.
local function SetCountdown(on)
    JugoUI.Util.SetCVar("countdownForCooldowns", on and "1" or "0")
end

function Cooldowns:Apply()
    SetCountdown(self:GetSetting("enabled") ~= false)
end

function Cooldowns:OnEnable()
    SetCountdown(true)
    -- Re-assert after login/zoning (the account CVar sync can flip it back).
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "Apply")
end

function Cooldowns:OnDisable()
    SetCountdown(false)
end

function Cooldowns:OnUpdate()
    self:Apply()
end

-- Called by the config checkbox.
function Cooldowns:ApplySettings()
    self:Sync()
end
