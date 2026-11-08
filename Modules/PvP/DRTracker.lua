-- JugoUI DR (Diminishing Returns) Tracker
-- Midnight (12.0) exposes a NATIVE PvP DR system (C_SpellDiminish) that tracks
-- the 4 PvP DR categories (Stun / Incapacitate / Silence / Disorient) and renders
-- them on the enemy arena frames via Blizzard's SpellDiminishStatusTray. This is
-- the ONLY secret-safe way to show DR -- doing it by hand needs the secret spellId
-- of each CC to know its category. So we enable Blizzard's
-- native system and let it do the secret-handling for us.

local ADDON_NAME, JugoUI = ...

local DRTracker = {}
JugoUI.DRTracker = DRTracker

local function IsSupported()
    return C_SpellDiminish and C_SpellDiminish.IsSystemSupported
        and C_SpellDiminish.IsSystemSupported()
end

-- Pull in Blizzard's DR tray templates (the UI that draws the icons).
local function EnsureDRTrayUI()
    if _G.SpellDiminishStatusTrayMixin then return true end
    if InCombatLockdown and InCombatLockdown() then return false end
    -- Retail-only addon; loading it on Classic/MoP shows a "Wrong game type" popup.
    if JugoUI.IS_MAINLINE and UIParentLoadAddOn then
        pcall(UIParentLoadAddOn, "Blizzard_SpellDiminishUI")
    end
    return _G.SpellDiminishStatusTrayMixin ~= nil
end

function DRTracker:Enable()
    if not IsSupported() then return end
    if self.enabled then return end

    -- Turn on Blizzard's PvP enemy DR tracker.
    if C_CVar and C_CVar.SetCVar and not InCombatLockdown() then
        pcall(C_CVar.SetCVar, "spellDiminishPVPEnemiesEnabled", "1")
    end

    EnsureDRTrayUI()
    self.enabled = true
end

function DRTracker:Disable()
    if C_CVar and C_CVar.SetCVar and not InCombatLockdown() then
        pcall(C_CVar.SetCVar, "spellDiminishPVPEnemiesEnabled", "0")
    end
    self.enabled = false
end

function DRTracker:GetSetting(key, default)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.drtracker then
        local v = JugoUI.db.profile.drtracker[key]
        if v ~= nil then return v end
    end
    return default
end

function DRTracker:Initialize()
    if self.initialized then return end
    self.initialized = true

    if self:GetSetting("enabled", true) == false then return end

    if not IsSupported() then
        -- Pre-Midnight client: native DR unavailable; nothing secret-safe to do.
        return
    end

    self:Enable()

    -- Re-assert on world enter (entering an arena / after reload). CVar setting is
    -- skipped in combat, so re-run when we leave combat too.
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function()
        if self:GetSetting("enabled", true) == false then return end
        self:Enable()
    end)
    self.eventFrame = f
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function() DRTracker:Initialize() end)
end)
