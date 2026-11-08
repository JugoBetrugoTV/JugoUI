-- JugoUI Combat Feedback (TukUI-Stil)
-- Schaden, den DU einsteckst, + Heilung auf dir schweben über dem Player-Frame,
-- mit Fountain-Animation und Schulfarben. Die Anzeige-Logik ist von TukUIs
-- oUF_FloatingCombatFeedback übernommen, ABER die Datenquelle ist UNIT_COMBAT:
-- COMBAT_LOG_EVENT_UNFILTERED zu registrieren ist für JugoUI auf 12.0.7 verboten
-- (ADDON_ACTION_FORBIDDEN -> zerschießt die Actionbars). UNIT_COMBAT liefert nur
-- eingehende Treffer/Heilung auf der Einheit, daher Player-only.

local ADDON, JugoUI = ...

local CF = {}
JugoUI.CombatFeedback = CF

local Plain = JugoUI.Util.Plain
local m_cos, m_sin, m_pi, m_random = math.cos, math.sin, math.pi, math.random
local AbbreviateNumbers = AbbreviateNumbers

local NUM_STRINGS = 12
local SCROLL_TIME = 1.2
local FADE_TIME   = 0.45
local RADIUS      = 55

local defaults = { enabled = true, fontSize = 20, scale = 1.0, abbreviate = true }

-- School-mask -> colour (from TukUI). UNIT_COMBAT's school arg is a mask number.
local function rgb(r, g, b) return { r / 255, g / 255, b / 255 } end
local SCHOOL_COLORS = {
    [1]  = rgb(255, 80, 80),   -- physical (red, readable)
    [2]  = rgb(255, 230, 128), -- holy
    [4]  = rgb(255, 128, 0),   -- fire
    [8]  = rgb(77, 255, 77),   -- nature
    [16] = rgb(128, 255, 255), -- frost
    [32] = rgb(128, 128, 255), -- shadow
    [64] = rgb(255, 128, 255), -- arcane
}
local DAMAGE_COLOR = rgb(255, 80, 80)
local HEAL_COLOR   = rgb(60, 220, 60)
local MISS_COLOR   = rgb(200, 200, 200)

local MISS_LABELS = {
    DODGE = DODGE, PARRY = PARRY, BLOCK = BLOCK, MISS = MISS, RESIST = RESIST,
    ABSORB = ABSORB, IMMUNE = IMMUNE, EVADE = EVADE, DEFLECT = DEFLECT,
}

function CF:GetSetting(key)
    local db = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.combatfeedback
    if db and db[key] ~= nil then return db[key] end
    return defaults[key]
end

function CF:SetSetting(key, value)
    if JugoUI.db and JugoUI.db.profile then
        JugoUI.db.profile.combatfeedback = JugoUI.db.profile.combatfeedback or {}
        JugoUI.db.profile.combatfeedback[key] = value
    end
end

-- ---- Anchor + string pool ---------------------------------------------------
function CF:CreateAnchor()
    if self.anchor then return self.anchor end
    local a = CreateFrame("Frame", "JugoUI_CombatFeedback", UIParent)
    a:SetSize(140, 120)
    a:SetScale(self:GetSetting("scale") or 1)

    local pos = self:GetSetting("position")
    if pos and pos.point then
        a:SetPoint(pos.point, UIParent, pos.point, pos.x or 0, pos.y or 0)
    else
        -- Default: just above the player unit frame, else a sensible screen spot.
        local pf = JugoUI.UnitFrames and JugoUI.UnitFrames.frames and JugoUI.UnitFrames.frames.player
        if pf then
            a:SetPoint("BOTTOM", pf, "TOP", 0, 40)
        else
            a:SetPoint("CENTER", UIParent, "CENTER", -250, -120)
        end
    end

    a:SetMovable(true)
    a:EnableMouse(false)
    a:RegisterForDrag("LeftButton")
    a:SetScript("OnDragStart", function(s) if CF.unlocked then s:StartMoving() end end)
    a:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local point, _, _, x, y = s:GetPoint()
        CF:SetSetting("position", { point = point, x = x, y = y })
    end)

    a.strings = {}
    local fs = self:GetSetting("fontSize") or 20
    for i = 1, NUM_STRINGS do
        local t = a:CreateFontString(nil, "OVERLAY")
        t:SetFont("Fonts\\FRIZQT__.TTF", fs, "THICKOUTLINE")
        t:SetShadowOffset(1, -1)
        t:Hide()
        a.strings[i] = t
    end
    a.animating = {}
    self.anchor = a
    return a
end

local function freeString(a, i, t)
    table.remove(a.animating, i)
    t:SetText(nil); t:SetAlpha(0); t:Hide()
end

local function getString(a)
    for i = 1, #a.strings do
        if not a.strings[i]:IsShown() then return a.strings[i] end
    end
    -- All busy: recycle the oldest.
    local oldest = a.animating[1]
    if oldest then freeString(a, 1, oldest) end
    return oldest
end

-- Fountain path (TukUI): arc out and up, easing with cos/sin.
local function onUpdate(a, elapsed)
    for i = #a.animating, 1, -1 do
        local t = a.animating[i]
        t.elapsed = t.elapsed + elapsed
        if t.elapsed >= SCROLL_TIME then
            freeString(a, i, t)
        else
            local p = t.elapsed / SCROLL_TIME
            local x = t.xDir * RADIUS * (1 - m_cos(m_pi / 2 * p))
            local y = t.yDir * RADIUS * m_sin(m_pi / 2 * p)
            t:SetPoint("CENTER", a, "CENTER", x, y)
            if t.elapsed > FADE_TIME then
                t:SetAlpha(1 - (t.elapsed - FADE_TIME) / (SCROLL_TIME - FADE_TIME))
            end
        end
    end
    if #a.animating == 0 then a:SetScript("OnUpdate", nil) end
end

function CF:Show(text, color, big)
    local a = self.anchor
    if not a then return end
    local t = getString(a)
    if not t then return end

    local fs = (self:GetSetting("fontSize") or 20) * (big and 1.35 or 1)
    t:SetFont("Fonts\\FRIZQT__.TTF", fs, "THICKOUTLINE")
    t:SetText(text)
    t:SetTextColor(color[1], color[2], color[3])
    t.elapsed = 0
    t.xDir = (self._flip and -1 or 1)
    t.yDir = 1
    self._flip = not self._flip
    t:SetAlpha(1)
    t:SetPoint("CENTER", a, "CENTER", 0, 0)
    t:Show()

    table.insert(a.animating, t)
    if not a:GetScript("OnUpdate") then a:SetScript("OnUpdate", onUpdate) end
end

-- ---- Data (UNIT_COMBAT, player only) ----------------------------------------
local function fmt(self, amount)
    if self:GetSetting("abbreviate") ~= false and AbbreviateNumbers then
        return AbbreviateNumbers(amount)
    end
    return tostring(amount)
end

function CF:OnUnitCombat(unit, action, descriptor, amount, school)
    if unit ~= "player" then return end
    amount = Plain(amount) or 0
    local big = (descriptor == "CRITICAL" or descriptor == "CRUSHING")

    if action == "WOUND" then
        if amount == 0 then return end
        local color = SCHOOL_COLORS[Plain(school) or 1] or DAMAGE_COLOR
        local text = "-" .. fmt(self, amount)
        if big then text = text .. "!" end
        self:Show(text, color, big)
    elseif action == "HEAL" then
        if amount == 0 then return end
        local text = "+" .. fmt(self, amount)
        if big then text = text .. "!" end
        self:Show(text, HEAL_COLOR, big)
    elseif MISS_LABELS[action] then
        self:Show(MISS_LABELS[action], MISS_COLOR, false)
    end
end

-- ---- Blizzard native FCT handoff ---------------------------------------------
-- Enabled: we render incoming numbers ourselves -> hide Blizzard's.
-- Disabled ("Blizzard only" in the setup): hand combat text back to Blizzard with
-- a clean preset -- without this, turning the module off left BOTH systems dark.
function CF:HideBlizzardFCT()
    local function set(c, v) pcall(SetCVar, c, v) end
    set("enableFloatingCombatText", "0")
    set("floatingCombatTextCombatDamage", "0")
    set("floatingCombatTextCombatHealing", "0")
    set("floatingCombatTextPetMeleeDamage", "0")
    set("floatingCombatTextPetSpellDamage", "0")
    set("floatingCombatTextDodgeParryMiss", "0")
    set("floatingCombatTextSpellMechanics", "0")
end

function CF:RestoreBlizzardFCT()
    local function set(c, v) pcall(SetCVar, c, v) end
    set("enableFloatingCombatText", "1")
    set("floatingCombatTextCombatDamage", "1")
    set("floatingCombatTextCombatHealing", "1")
    set("floatingCombatTextDodgeParryMiss", "1")
    set("floatingCombatTextSpellMechanics", "1")
    -- Keep the tidy preset (no auto-attack/DoT/pet spam, straight float)
    set("floatingCombatTextCombatDamageDirectional", "0")
    set("floatingCombatTextCombatDamageAllAutos", "0")
    set("floatingCombatTextCombatLogPeriodicSpells", "0")
    set("floatingCombatTextPetMeleeDamage", "0")
    set("floatingCombatTextPetSpellDamage", "0")
    set("floatingCombatTextFloatMode", "1")
    set("WorldTextScale", "0.9")
end

-- ---- Lock / unlock -----------------------------------------------------------
function CF:Unlock()
    self:CreateAnchor()
    self.unlocked = true
    local a = self.anchor
    a:EnableMouse(true)
    if not a.unlockTex then
        local t = a:CreateTexture(nil, "BACKGROUND")
        t:SetAllPoints()
        t:SetColorTexture(0.2, 0.6, 1, 0.25)
        local l = a:CreateFontString(nil, "OVERLAY")
        l:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
        l:SetPoint("CENTER")
        l:SetText("Combat Feedback")
        a.unlockTex, a.unlockLabel = t, l
    end
    a.unlockTex:Show(); a.unlockLabel:Show()
    -- demo number so the user sees the box
    self:Show("-1234", DAMAGE_COLOR, true)
end

function CF:Lock()
    self.unlocked = false
    if self.anchor then
        self.anchor:EnableMouse(false)
        if self.anchor.unlockTex then self.anchor.unlockTex:Hide() end
        if self.anchor.unlockLabel then self.anchor.unlockLabel:Hide() end
    end
end

function CF:ApplySettings()
    if self.anchor then self.anchor:SetScale(self:GetSetting("scale") or 1) end
    if self:GetSetting("enabled") == false then
        if self.anchor then self.anchor:Hide() end
        self:RestoreBlizzardFCT()
    elseif self.anchor then
        self.anchor:Show()
        self:HideBlizzardFCT()
    end
end

function CF:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    if self:GetSetting("enabled") == false then
        -- Module off = Blizzard's native FCT takes over (tidy preset).
        self:RestoreBlizzardFCT()
        return
    end

    self:CreateAnchor()
    self:HideBlizzardFCT()

    local f = CreateFrame("Frame")
    pcall(f.RegisterUnitEvent, f, "UNIT_COMBAT", "player")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(_, event, unit, action, descriptor, amount, school)
        if event == "UNIT_COMBAT" then
            CF:OnUnitCombat(unit, action, descriptor, amount, school)
        elseif event == "PLAYER_ENTERING_WORLD" then
            CF:HideBlizzardFCT()
        end
    end)
    self.eventFrame = f
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function() CF:Initialize() end)
end)
