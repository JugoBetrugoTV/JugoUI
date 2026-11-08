-- JugoUI Combat Fade — fades action bars, bags and the micro menu out of combat
-- and brings them back instantly in combat or on mouseover, for a clean PvP UI.
-- Pure SetAlpha (no secure ops, no taint). Also bundles two small QoL toggles:
-- hide the player hit indicator and filter the spammy red error text.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local CombatFade = {}
JugoUI.CombatFade = CombatFade

local defaults = {
    enabled = false,        -- off by default (opt-in)
    fadedAlpha = 0.0,       -- alpha when faded out
    fadeDuration = 0.25,
    fadeBars = true,
    fadeBags = true,
    fadeMicroMenu = true,
    hideHitIndicator = false,
    hideErrors = false,
}

function CombatFade:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.combatfade then
        local v = JugoUI.db.profile.combatfade[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

-- ---- collect the frames we fade -------------------------------------------
function CombatFade:GetTargets()
    local t = {}
    if self:GetSetting("fadeBars") then
        if JugoUI.CustomBars and JugoUI.CustomBars.bars then
            for _, bar in pairs(JugoUI.CustomBars.bars) do t[#t+1] = bar end
        else
            for _, name in ipairs({ "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft" }) do
                if _G[name] then t[#t+1] = _G[name] end
            end
        end
    end
    if self:GetSetting("fadeBags") then
        if _G.BagsBar then t[#t+1] = _G.BagsBar
        elseif _G.MainMenuBarBackpackButton then t[#t+1] = _G.MainMenuBarBackpackButton end
    end
    if self:GetSetting("fadeMicroMenu") then
        if _G.MicroMenuContainer then t[#t+1] = _G.MicroMenuContainer
        elseif _G.MicroMenu then t[#t+1] = _G.MicroMenu end
    end
    return t
end

local function FadeTo(frame, target, duration)
    if not frame then return end
    local cur = frame:GetAlpha() or 1
    if math.abs(cur - target) < 0.02 then frame:SetAlpha(target); return end
    if target > cur then
        UIFrameFadeIn(frame, duration, cur, target)
    else
        UIFrameFadeOut(frame, duration, cur, target)
    end
end

function CombatFade:SetState(faded)
    if self._faded == faded then return end
    self._faded = faded
    local alpha = faded and self:GetSetting("fadedAlpha") or 1
    local dur = self:GetSetting("fadeDuration") or 0.25
    for _, frame in ipairs(self:GetTargets()) do
        FadeTo(frame, alpha, dur)
    end
end

function CombatFade:MouseOverTargets()
    for _, frame in ipairs(self._targets or {}) do
        if frame.IsMouseOver and frame:IsMouseOver() then return true end
        if frame.GetChildren then
            for _, c in ipairs({ frame:GetChildren() }) do
                if c.IsMouseOver and c:IsMouseOver() then return true end
            end
        end
    end
    return false
end

function CombatFade:Evaluate()
    if self:GetSetting("enabled") == false then
        self:SetState(false)
        return
    end
    -- Never fade while editing the layout
    if EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive
       and EditModeManagerFrame:IsEditModeActive() then
        self:SetState(false)
        return
    end
    -- In combat or mousing over -> full; otherwise faded
    if InCombatLockdown() or self:MouseOverTargets() then
        self:SetState(false)
    else
        self:SetState(true)
    end
end

-- ---- hit indicator + error frame ------------------------------------------
function CombatFade:ApplyHitIndicator()
    if self:GetSetting("hideHitIndicator") == false then return end
    pcall(function()
        local hi = PlayerFrame and PlayerFrame.PlayerFrameContent
            and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
            and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.HitIndicator
        if hi then hi:Hide() end
        if PetHitIndicator and not self._petHooked then
            self._petHooked = true
            hooksecurefunc(PetHitIndicator, "Show", PetHitIndicator.Hide)
        end
    end)
end

function CombatFade:ApplyErrorFilter()
    if self._errHooked then return end
    if self:GetSetting("hideErrors") == false then return end
    self._errHooked = true
    local f = _G.UIErrorsFrame
    if not f or not f.AddMessage then return end
    local orig = f.AddMessage
    f.AddMessage = function(self2, msg, ...)
        if CombatFade:GetSetting("hideErrors") then
            -- Suppress the spammy combat error lines; let real info through
            if type(msg) == "string" and (
                msg:find(SPELL_FAILED_NOT_YET_RECOVERED or "noch nicht bereit", 1, true)
                or msg == (ERR_OUT_OF_RANGE or "Außer Reichweite")
                or msg == (ERR_OUT_OF_ENERGY or "")
                or msg == (ERR_OUT_OF_RAGE or "")
                or msg == (ERR_OUT_OF_FOCUS or "")
                or msg == (ERR_OUT_OF_MANA or "")
                or msg == (ERR_SPELL_COOLDOWN or "")
                or msg == (SPELL_FAILED_NOT_BEHIND or "")
                or msg == (SPELL_FAILED_UNIT_NOT_INFRONT or "")
            ) then
                return
            end
        end
        return orig(self2, msg, ...)
    end
end

function CombatFade:ApplySettings()
    self._targets = self:GetTargets()
    self:ApplyHitIndicator()
    self:ApplyErrorFilter()
    self._faded = nil   -- force re-evaluate
    self:Evaluate()
end

function CombatFade:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    self._targets = self:GetTargets()
    self:ApplyHitIndicator()
    self:ApplyErrorFilter()

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function() CombatFade:Evaluate() end)

    -- Mouseover polling (throttled); only matters when fading is on + out of combat
    local acc = 0
    ev:SetScript("OnUpdate", function(_, e)
        acc = acc + e
        if acc < 0.2 then return end
        acc = 0
        if CombatFade:GetSetting("enabled") and not InCombatLockdown() then
            CombatFade:Evaluate()
        end
    end)
    self.eventFrame = ev

    self:Evaluate()
end

local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("CombatFade", CombatFade)
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        RegisterModule()
        CombatFade:Initialize()
    end)
end)
