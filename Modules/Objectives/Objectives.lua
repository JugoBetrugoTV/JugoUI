-- JugoUI Objective Tracker — restyles Blizzard's quest/objective tracker into
-- the JugoUI look: clean fonts, accent headers, a movable anchor, an optional
-- combat fade, and a subtle slide-in. We skin Blizzard's tracker rather than
-- rebuilding it, so scenarios, bonus objectives and world quests keep working.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local Objectives = {}
JugoUI.Objectives = Objectives

local FONT = "Fonts\\FRIZQT__.TTF"

local defaults = {
    enabled = true,
    headerScale = 1.0,
    combatFade = false,     -- fade the tracker while in combat
    accentHeaders = true,
}

function Objectives:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.objectives then
        local v = JugoUI.db.profile.objectives[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

local function Tracker()
    return _G.ObjectiveTrackerFrame
end

-- Recolor a module header text to the accent color + our font
function Objectives:StyleHeaders()
    if self:GetSetting("accentHeaders") == false then return end
    local tr, tg, tb = Util.GetThemeColor()
    local tf = Tracker()
    if not tf then return end

    local function styleHeader(h)
        if not h then return end
        local text = h.Text or (h.GetRegions and select(1, h:GetRegions()))
        if text and text.SetFont then
            pcall(text.SetFont, text, FONT, 13 * (self:GetSetting("headerScale") or 1), "OUTLINE")
            pcall(text.SetTextColor, text, math.min(1, tr * 0.6 + 0.4), math.min(1, tg * 0.6 + 0.4), math.min(1, tb * 0.6 + 0.4))
        end
    end

    styleHeader(tf.Header)
    -- Modern tracker keeps its sub-modules in .modules
    if tf.modules then
        for _, m in pairs(tf.modules) do styleHeader(m.Header) end
    end
end

-- Movable anchor: detach the tracker and let the user drag it
function Objectives:SetupAnchor()
    local tf = Tracker()
    if not tf or self.anchor then return end

    local anchor = CreateFrame("Frame", "JugoUI_ObjectiveAnchor", UIParent)
    anchor:SetSize(260, 30)
    anchor:SetMovable(true)
    anchor:EnableMouse(false)
    local pos = JugoUI.db and JugoUI.db.profile.objectives and JugoUI.db.profile.objectives.position
    if pos then anchor:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else anchor:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -90, -260) end
    self.anchor = anchor

    -- Pin the tracker to our anchor (guarded; never in combat)
    local function pin()
        if InCombatLockdown() then return end
        pcall(tf.ClearAllPoints, tf)
        pcall(tf.SetPoint, tf, "TOPRIGHT", anchor, "TOPRIGHT", 0, 0)
    end
    self._pin = pin
    pin()
    -- Blizzard re-anchors on some events; re-pin after combat
    if not self._pinHooked then
        self._pinHooked = true
        hooksecurefunc(tf, "SetPoint", function(_, _, rel)
            if self._pinning then return end
            if rel ~= anchor and not InCombatLockdown() then
                self._pinning = true
                pin()
                self._pinning = false
            end
        end)
    end
end

function Objectives:Unlock()
    self:SetupAnchor()
    local a = self.anchor
    if not a then return end
    a:EnableMouse(true)
    a:RegisterForDrag("LeftButton")
    if not a.overlay then
        local o = a:CreateTexture(nil, "OVERLAY")
        o:SetAllPoints(); o:SetColorTexture(0, 0.5, 0.25, 0.4)
        local t = a:CreateFontString(nil, "OVERLAY")
        t:SetFont(FONT, 11, "OUTLINE"); t:SetPoint("CENTER"); t:SetText("Quest-Tracker")
        a.overlay = o
    end
    a.overlay:Show()
    a:SetScript("OnDragStart", a.StartMoving)
    a:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local p, _, rp, x, y = s:GetPoint()
        JugoUI.db.profile.objectives = JugoUI.db.profile.objectives or {}
        JugoUI.db.profile.objectives.position = { p, rp, x, y }
    end)
    print(JugoUI.T("|cff00cc66JugoUI:|r Quest-Tracker entsperrt — ziehen zum Verschieben."))
end

function Objectives:Lock()
    local a = self.anchor
    if not a then return end
    a:EnableMouse(false)
    if a.overlay then a.overlay:Hide() end
    print("|cff00cc66JugoUI:|r Quest-Tracker fixiert.")
end

function Objectives:UpdateCombatFade()
    local tf = Tracker()
    if not tf then return end
    if self:GetSetting("combatFade") and InCombatLockdown() then
        tf:SetAlpha(0.15)
    else
        tf:SetAlpha(1)
    end
end

function Objectives:ApplySettings()
    self:StyleHeaders()
    self:UpdateCombatFade()
    local tf = Tracker()
    if tf then tf:SetShown(self:GetSetting("enabled") ~= false) end
end

function Objectives:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile and Tracker()) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    if self:GetSetting("enabled") == false then return end

    self:SetupAnchor()
    self:StyleHeaders()

    -- Slide-in on first show
    local tf = Tracker()
    if tf and not tf._jugoSlid then
        tf._jugoSlid = true
        Util.FadeIn(tf, 0.4, 0, 1)
    end

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("QUEST_LOG_UPDATE")
    ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
            Objectives:UpdateCombatFade()
        else
            C_Timer.After(0.1, function() Objectives:StyleHeaders() end)
        end
    end)
    self.eventFrame = ev
end

local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("Objectives", Objectives)
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1.5, function()
        RegisterModule()
        Objectives:Initialize()
    end)
end)
