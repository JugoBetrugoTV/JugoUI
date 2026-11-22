-- JugoUI Combat Feedback (TukUI style)
-- Damage you take and healing you receive float above the player frame with a
-- fountain animation and school colours. The display logic follows TukUI's
-- oUF_FloatingCombatFeedback, but the data source is UNIT_COMBAT:
-- COMBAT_LOG_EVENT_UNFILTERED is forbidden for JugoUI on 12.0.7
-- (ADDON_ACTION_FORBIDDEN breaks the action bars). UNIT_COMBAT only reports
-- hits / heals on the unit itself, hence player only.
--
-- While the module is on, Blizzard's own floating combat text is switched off;
-- while it is off ("Blizzard only" in the setup) Blizzard's text is restored
-- with a tidy preset, so one of the two systems is always visible.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util
local Plain = Util.Plain

local CF = JugoUI.Core:CreateModule("CombatFeedback", true)
JugoUI.CombatFeedback = CF

CF.defaults = { enabled = true, fontSize = 20, scale = 1.0, abbreviate = true }

local m_cos, m_sin, m_pi = math.cos, math.sin, math.pi

local FONT = "Fonts\\FRIZQT__.TTF"
local NUM_STRINGS = 12
local SCROLL_TIME = 1.2
local FADE_TIME = 0.45
local RADIUS = 55

local function rgb(r, g, b) return { r / 255, g / 255, b / 255 } end

-- UNIT_COMBAT's school argument is a mask number.
local SCHOOL_COLORS = {
    [1] = rgb(255, 80, 80),     -- physical (red, readable)
    [2] = rgb(255, 230, 128),   -- holy
    [4] = rgb(255, 128, 0),     -- fire
    [8] = rgb(77, 255, 77),     -- nature
    [16] = rgb(128, 255, 255),  -- frost
    [32] = rgb(128, 128, 255),  -- shadow
    [64] = rgb(255, 128, 255),  -- arcane
}
local DAMAGE_COLOR = rgb(255, 80, 80)
local HEAL_COLOR = rgb(60, 220, 60)
local MISS_COLOR = rgb(200, 200, 200)

local MISS_LABELS = {
    DODGE = _G.DODGE, PARRY = _G.PARRY, BLOCK = _G.BLOCK, MISS = _G.MISS,
    RESIST = _G.RESIST, ABSORB = _G.ABSORB, IMMUNE = _G.IMMUNE,
    EVADE = _G.EVADE, DEFLECT = _G.DEFLECT,
}

-- ---- anchor + string pool -------------------------------------------------------------
local function FreeString(anchor, index)
    local text = table.remove(anchor.animating, index)
    text:SetText(nil)
    text:SetAlpha(0)
    text:Hide()
    return text
end

-- A free string, or the oldest running one when all are busy.
local function AcquireString(anchor)
    for _, text in ipairs(anchor.strings) do
        if not text:IsShown() then return text end
    end
    if anchor.animating[1] then return FreeString(anchor, 1) end
end

-- Fountain path (TukUI): arc out and up, easing with cos / sin.
local function Animate(anchor, elapsed)
    for i = #anchor.animating, 1, -1 do
        local t = anchor.animating[i]
        t.elapsed = t.elapsed + elapsed
        if t.elapsed >= SCROLL_TIME then
            FreeString(anchor, i)
        else
            local p = t.elapsed / SCROLL_TIME
            t:SetPoint("CENTER", anchor, "CENTER",
                t.xDir * RADIUS * (1 - m_cos(m_pi / 2 * p)), t.yDir * RADIUS * m_sin(m_pi / 2 * p))
            if t.elapsed > FADE_TIME then
                t:SetAlpha(1 - (t.elapsed - FADE_TIME) / (SCROLL_TIME - FADE_TIME))
            end
        end
    end
    if #anchor.animating == 0 then anchor:SetScript("OnUpdate", nil) end
end

local function PlayerFrame()
    local frames = JugoUI.UnitFrames and JugoUI.UnitFrames.frames
    return frames and frames.player
end

-- Default spot: just above the player unit frame, else a sensible screen spot.
function CF:PlaceDefault()
    local a, pf = self.anchor, PlayerFrame()
    a:ClearAllPoints()
    if pf then
        a:SetPoint("BOTTOM", pf, "TOP", 0, 40)
        self.placedOnFrame = true
    else
        a:SetPoint("CENTER", UIParent, "CENTER", -250, -120)
        self.placedOnFrame = false
    end
end

function CF:Build()
    if self.anchor then return self.anchor end
    local a = CreateFrame("Frame", "JugoUI_CombatFeedback", UIParent)
    a:SetSize(140, 120)
    a:SetScale(self:GetSetting("scale") or 1)
    self.anchor = a

    local pos = self:GetSetting("position")
    if type(pos) == "table" and pos.point then
        a:SetPoint(pos.point, UIParent, pos.point, pos.x or 0, pos.y or 0)
    else
        self:PlaceDefault()
    end

    a:SetMovable(true)
    a:EnableMouse(false)
    a:RegisterForDrag("LeftButton")
    a:SetScript("OnDragStart", function(frame)
        if self.unlocked then frame:StartMoving() end
    end)
    a:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, _, x, y = frame:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        self:SetSetting("position", { point = point, x = x, y = y })
    end)

    a.strings, a.animating = {}, {}
    for i = 1, NUM_STRINGS do
        local t = a:CreateFontString(nil, "OVERLAY")
        t:SetFont(FONT, self:GetSetting("fontSize") or 20, "THICKOUTLINE")
        t:SetShadowOffset(1, -1)
        t:Hide()
        a.strings[i] = t
    end
    return a
end

function CF:Float(text, color, big)
    local a = self.anchor
    if not a then return end
    local t = AcquireString(a)
    if not t then return end

    t:SetFont(FONT, (self:GetSetting("fontSize") or 20) * (big and 1.35 or 1), "THICKOUTLINE")
    t:SetText(text)
    t:SetTextColor(color[1], color[2], color[3])
    t.elapsed = 0
    t.xDir = self.flip and -1 or 1
    t.yDir = 1
    self.flip = not self.flip
    t:SetAlpha(1)
    t:SetPoint("CENTER", a, "CENTER", 0, 0)
    t:Show()

    a.animating[#a.animating + 1] = t
    if not a:GetScript("OnUpdate") then a:SetScript("OnUpdate", Animate) end
end

-- ---- data (UNIT_COMBAT, player only) --------------------------------------------------------
function CF:Format(amount)
    if self:GetSetting("abbreviate") ~= false and AbbreviateNumbers then
        return AbbreviateNumbers(amount)
    end
    return tostring(amount)
end

function CF:OnUnitCombat(unit, action, descriptor, amount, school)
    if not self.active or unit ~= "player" then return end
    amount = Plain(amount) or 0
    local big = descriptor == "CRITICAL" or descriptor == "CRUSHING"

    if action == "WOUND" then
        if amount == 0 then return end
        self:Float("-" .. self:Format(amount) .. (big and "!" or ""),
            SCHOOL_COLORS[Plain(school) or 1] or DAMAGE_COLOR, big)
    elseif action == "HEAL" then
        if amount == 0 then return end
        self:Float("+" .. self:Format(amount) .. (big and "!" or ""), HEAL_COLOR, big)
    elseif MISS_LABELS[action] then
        self:Float(MISS_LABELS[action], MISS_COLOR, false)
    end
end

-- ---- Blizzard native FCT handoff ----------------------------------------------------------------
local function SetCVars(list)
    for _, entry in ipairs(list) do JugoUI.Util.SetCVar(entry[1], entry[2]) end
end

function CF:HideBlizzardFCT()
    SetCVars({
        { "enableFloatingCombatText", "0" },
        { "floatingCombatTextCombatDamage", "0" },
        { "floatingCombatTextCombatHealing", "0" },
        { "floatingCombatTextPetMeleeDamage", "0" },
        { "floatingCombatTextPetSpellDamage", "0" },
        { "floatingCombatTextDodgeParryMiss", "0" },
        { "floatingCombatTextSpellMechanics", "0" },
    })
end

function CF:RestoreBlizzardFCT()
    SetCVars({
        { "enableFloatingCombatText", "1" },
        { "floatingCombatTextCombatDamage", "1" },
        { "floatingCombatTextCombatHealing", "1" },
        { "floatingCombatTextDodgeParryMiss", "1" },
        { "floatingCombatTextSpellMechanics", "1" },
        -- the tidy preset: no auto-attack / DoT / pet spam, straight float
        { "floatingCombatTextCombatDamageDirectional", "0" },
        { "floatingCombatTextCombatDamageAllAutos", "0" },
        { "floatingCombatTextCombatLogPeriodicSpells", "0" },
        { "floatingCombatTextPetMeleeDamage", "0" },
        { "floatingCombatTextPetSpellDamage", "0" },
        { "floatingCombatTextFloatMode", "1" },
        { "WorldTextScale", "0.9" },
    })
end

-- ---- lock / unlock (config) -------------------------------------------------------------------------
function CF:Unlock()
    local a = self:Build()
    self.unlocked = true
    a:Show()
    a:EnableMouse(true)
    if not a.unlockTex then
        a.unlockTex = a:CreateTexture(nil, "BACKGROUND")
        a.unlockTex:SetAllPoints()
        a.unlockTex:SetColorTexture(0.2, 0.6, 1, 0.25)
        a.unlockLabel = a:CreateFontString(nil, "OVERLAY")
        a.unlockLabel:SetFont(FONT, 11, "OUTLINE")
        a.unlockLabel:SetPoint("CENTER")
        a.unlockLabel:SetText("Combat Feedback")
    end
    a.unlockTex:Show()
    a.unlockLabel:Show()
    self:Float("-1234", DAMAGE_COLOR, true)     -- a demo number, so the box is visible
end

function CF:Lock()
    self.unlocked = false
    local a = self.anchor
    if not a then return end
    a:EnableMouse(false)
    if a.unlockTex then a.unlockTex:Hide() end
    if a.unlockLabel then a.unlockLabel:Hide() end
    if not self.active then a:Hide() end
end

-- ---- lifecycle ------------------------------------------------------------------------------------------------
-- Off from the start ("Blizzard only"): hand the combat text back right away.
function CF:OnInitialize()
    if self:GetSetting("enabled") == false then self:RestoreBlizzardFCT() end
end

function CF:OnZoned()
    self:HideBlizzardFCT()
    -- The JugoUI player frame may not have existed when the anchor was built.
    if not self.placedOnFrame and PlayerFrame() and not self:GetSetting("position") then
        self:PlaceDefault()
    end
end

function CF:OnEnable()
    self.active = true
    local a = self:Build()
    a:SetScale(self:GetSetting("scale") or 1)
    a:Show()
    self:HideBlizzardFCT()

    -- Unit-filtered: UNIT_COMBAT for every other unit would be pure noise.
    if not self.eventFrame then
        local f = CreateFrame("Frame")
        f:SetScript("OnEvent", function(_, _, unit, action, descriptor, amount, school)
            self:OnUnitCombat(unit, action, descriptor, amount, school)
        end)
        self.eventFrame = f
    end
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid("UNIT_COMBAT") then
        pcall(self.eventFrame.RegisterUnitEvent, self.eventFrame, "UNIT_COMBAT", "player")
    end
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnZoned")
end

function CF:OnDisable()
    self.active = false
    if self.eventFrame then self.eventFrame:UnregisterAllEvents() end
    if self.anchor then
        for i = #self.anchor.animating, 1, -1 do FreeString(self.anchor, i) end
        self.anchor:SetScript("OnUpdate", nil)
        if not self.unlocked then self.anchor:Hide() end
    end
    self:RestoreBlizzardFCT()
end

function CF:OnUpdate()
    if self.anchor then self.anchor:SetScale(self:GetSetting("scale") or 1) end
end

-- Called by the config widgets.
function CF:ApplySettings()
    if self.anchor then self.anchor:SetScale(self:GetSetting("scale") or 1) end
    self:Sync()
end
