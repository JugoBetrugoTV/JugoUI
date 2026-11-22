-- JugoUI Objective Tracker -- restyles Blizzard's quest/objective tracker into
-- the JugoUI look: clean fonts, accent headers, a movable anchor, an optional
-- combat fade, and a subtle slide-in. We skin Blizzard's tracker rather than
-- rebuilding it, so scenarios, bonus objectives and world quests keep working.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local Objectives = JugoUI.Core:CreateModule("Objectives", true)
JugoUI.Objectives = Objectives

Objectives.defaults = {
    enabled = true,
    headerScale = 1.0,
    combatFade = false,     -- fade the tracker while in combat
    accentHeaders = true,
    bottomMargin = 200,     -- the list ends this many pixels above the lower screen edge (0 = Blizzard's height)
}

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local FIND_ATTEMPTS = 20    -- x 0.5s: the tracker may not exist yet at login

local function Tracker()
    return _G.ObjectiveTrackerFrame
end

-- ---- skin -----------------------------------------------------------------------
function Objectives:StyleHeaders()
    if self:GetSetting("accentHeaders") == false then return end
    local tf = Tracker()
    if not tf then return end

    local tr, tg, tb = Util.GetThemeColor()
    local r, g, b = math.min(1, tr * 0.6 + 0.4), math.min(1, tg * 0.6 + 0.4), math.min(1, tb * 0.6 + 0.4)
    local size = 13 * (self:GetSetting("headerScale") or 1)

    local function styleHeader(header)
        if not header then return end
        local text = header.Text or (header.GetRegions and (header:GetRegions()))
        if text and text.SetFont then
            pcall(text.SetFont, text, FONT, size, "OUTLINE")
            pcall(text.SetTextColor, text, r, g, b)
        end
    end

    styleHeader(tf.Header)
    if tf.modules then      -- the modern tracker keeps its sub-modules here
        for _, sub in pairs(tf.modules) do styleHeader(sub.Header) end
    end
end

-- Blizzard re-styles on many quest events; coalesce those into one pass.
function Objectives:QueueStyle()
    if self.styleQueued then return end
    self.styleQueued = true
    C_Timer.After(0.1, function()
        self.styleQueued = false
        if self.active then self:StyleHeaders() end
    end)
end

-- ---- height limit -------------------------------------------------------------------
-- Moved away from Blizzard's own spot, the tracker still computes its height as if it sat
-- at the top of the screen: a long quest list then runs off the bottom edge and behind the
-- action bars. A second anchor point (bottom right, `bottomMargin` pixels above the lower screen
-- edge, same x as our anchor) makes the height come from the anchors, so the list ends there
-- and Blizzard's own layout fits its content into what is left. 0 = Blizzard's height.
function Objectives:LimitHeight()
    local tf, anchor = Tracker(), self.anchor
    if not (tf and anchor) then return end
    local margin = tonumber(self:GetSetting("bottomMargin")) or 0
    if margin <= 0 then return end
    local right, top = anchor:GetRight(), anchor:GetTop()
    if type(right) ~= "number" or type(top) ~= "number" then return end
    local scale = tf:GetScale()
    if type(scale) ~= "number" or scale <= 0 then scale = 1 end
    local bottom = math.min(margin, top - 120)          -- never squeeze the list below 120 px
    if bottom < 0 then bottom = 0 end
    pcall(tf.SetPoint, tf, "BOTTOMRIGHT", UIParent, "BOTTOMLEFT", right / scale, bottom / scale)
end

-- ---- movable anchor ---------------------------------------------------------------
function Objectives:SetupAnchor()
    local tf = Tracker()
    if not tf or self.anchor then return end

    local anchor = CreateFrame("Frame", "JugoUI_ObjectiveAnchor", UIParent)
    anchor:SetSize(260, 30)
    anchor:SetMovable(true)
    anchor:EnableMouse(false)
    local pos = self:GetSetting("position")
    if type(pos) == "table" and pos[1] then
        anchor:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        anchor:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -90, -260)
    end
    self.anchor = anchor

    -- Pin the tracker to our anchor. Never in combat (the tracker can be anchored
    -- to protected frames), and never while we are already pinning.
    local function pin()
        if InCombatLockdown() then return end
        self.pinning = true
        pcall(tf.ClearAllPoints, tf)
        pcall(tf.SetPoint, tf, "TOPRIGHT", anchor, "TOPRIGHT", 0, 0)
        self:LimitHeight()
        self.pinning = false
    end
    self.pin = pin
    pin()

    -- Blizzard re-anchors the tracker on some events; pull it back. Hooked once:
    -- a secure hook can't be removed, so it checks `active` instead.
    hooksecurefunc(tf, "SetPoint", function(_, _, relativeTo)
        if self.pinning or not self.active then return end
        if relativeTo ~= anchor then pin() end
    end)
end

function Objectives:Unlock()
    self:SetupAnchor()
    local a = self.anchor
    if not a then return end
    a:EnableMouse(true)
    a:RegisterForDrag("LeftButton")
    if not a.overlay then
        a.overlay = a:CreateTexture(nil, "OVERLAY")
        a.overlay:SetAllPoints()
        a.overlay:SetColorTexture(0, 0.5, 0.25, 0.4)
        local label = a:CreateFontString(nil, "OVERLAY")
        label:SetFont(FONT, 13, "OUTLINE")
        label:SetPoint("CENTER")
        label:SetText("Quest-Tracker")
    end
    a.overlay:Show()
    a:SetScript("OnDragStart", a.StartMoving)
    a:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        self:SetSetting("position", { point, relativePoint, x, y })
        if self.pin then self.pin() end                 -- the height limit follows the new place
    end)
    Util.Print("Quest-Tracker entsperrt - ziehen zum Verschieben.")
end

function Objectives:Lock()
    local a = self.anchor
    if not a then return end
    a:EnableMouse(false)
    if a.overlay then a.overlay:Hide() end
    Util.Print("Quest-Tracker fixiert.")
end

-- ---- combat fade ------------------------------------------------------------------
function Objectives:UpdateCombatFade()
    local tf = Tracker()
    if not tf then return end
    local faded = self.active and self:GetSetting("combatFade") and InCombatLockdown()
    tf:SetAlpha(faded and 0.15 or 1)
end

-- ---- lifecycle ----------------------------------------------------------------------
function Objectives:Refresh()
    self:StyleHeaders()
    self:UpdateCombatFade()
end

function Objectives:Start()
    local tf = Tracker()
    self.active = true
    self:SetupAnchor()
    self:Refresh()

    if not tf._jugoSlid then            -- slide-in on first show only
        tf._jugoSlid = true
        Util.FadeIn(tf, 0.4, 0, 1)
    end

    self:RegisterEvent("QUEST_LOG_UPDATE", "QueueStyle")
    self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "QueueStyle")
    self:RegisterEvent("PLAYER_REGEN_DISABLED", "UpdateCombatFade")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "UpdateCombatFade")
end

function Objectives:OnEnable()
    if Tracker() then
        self:Start()
        return
    end
    -- The tracker is created by Blizzard code that may run after us: poll briefly.
    local tries = 0
    local function wait()
        tries = tries + 1
        if self.active or not self:IsEnabled() then return end
        if Tracker() then
            self:Start()
        elseif tries < FIND_ATTEMPTS then
            C_Timer.After(0.5, wait)
        end
    end
    C_Timer.After(0.5, wait)
end

-- Switching the skin off stops our work and restores the alpha. The tracker
-- stays where it is; a /reload puts it back under Blizzard's layout control.
function Objectives:OnDisable()
    self.active = false
    local tf = Tracker()
    if tf then tf:SetAlpha(1) end
    if self.anchor then self.anchor:EnableMouse(false) end
end

function Objectives:OnUpdate()
    if self.active then self:Refresh() end
end

-- Called by the config widgets.
function Objectives:ApplySettings()
    if self:Sync() and self.active then
        if self.pin then self.pin() end
        self:Refresh()
    end
end
