-- JugoUI Defensive / Immunity Tracker
-- Warns when the target / focus pops a major defensive or immunity (don't waste
-- burst). Secret-safe: it uses Blizzard's "HELPFUL|BIG_DEFENSIVE" aura filter, so
-- the (secret) spellId is never needed to know that it is a big defensive. When
-- the spellId IS readable (open world, battlegrounds) immunities are colour-coded.

local ADDON_NAME, JugoUI = ...
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras
local Util = JugoUI.Util
local Kit = JugoUI.PvPKit

local Immunities = JugoUI.Core:CreateModule("Immunities", true)
JugoUI.Immunities = Immunities

Immunities.defaults = { enabled = true, size = 34 }

local MAGIC_IMMUNITIES = {
    [31224] = true, [204018] = true, [48707] = true, [212295] = true, [47585] = true,
    [213602] = true, [204336] = true,
}
local TOTAL_IMMUNITIES = {
    [642] = true, [45438] = true, [186265] = true, [196555] = true, [1022] = true,
}

local UNITS = { "target", "focus" }
local FILTERS = { "HELPFUL|BIG_DEFENSIVE", "HELPFUL|EXTERNAL_DEFENSIVE" }  -- strongest first

Immunities.frames = {}

-- ---- frames ------------------------------------------------------------------------------------------------------------
-- Anchored to the unit frame, left side (the trinket sits on the right).
function Immunities:GetFrame(unit)
    if self.frames[unit] then return self.frames[unit] end
    local uf = Kit.UnitFrame(unit)
    if not uf then return nil end

    local tr, tg, tb = Util.GetThemeColor()
    local frame = Kit.CreateIconSlot(uf, "JugoUI_Immunity_" .. unit, self:GetSetting("size"), { tr, tg, tb, 1 }, 2)
    frame:SetFrameStrata("MEDIUM")
    frame:SetPoint("RIGHT", uf, "LEFT", -6, 0)
    frame.unit = unit
    Util.CreateShadow(frame, 4)
    self.frames[unit] = frame
    return frame
end

-- The most relevant big defensive / immunity on an enemy. Secret-safe.
function Immunities:GetDefensive(unit)
    if not UnitExists(unit) then return nil end
    -- Enemies only: a "don't waste burst" warning, not a PvE readout.
    if not UnitCanAttack("player", unit) then return nil end
    if not (C_UnitAuras and C_UnitAuras.GetUnitAuras) then return nil end

    for _, filter in ipairs(FILTERS) do
        local auras = C_UnitAuras.GetUnitAuras(unit, filter)
        local aura = auras and auras[1]
        if aura then
            return { icon = aura.icon, auraInstanceID = aura.auraInstanceID, spellID = Util.Plain(aura.spellId) }
        end
    end
    return nil
end

function Immunities:UpdateFrame(unit)
    local frame = self:GetFrame(unit)
    if not frame then return end
    if not self.active then frame:Hide() return end

    local def = self:GetDefensive(unit)
    if not def then
        if frame.cd.Clear then frame.cd:Clear() end
        frame:Hide()
        return
    end

    frame.icon:SetTexture(def.icon)
    Util.SetAuraCooldown(frame.cd, unit, def.auraInstanceID)

    -- Border colour only when the spell is a known immunity (readable only).
    if def.spellID and TOTAL_IMMUNITIES[def.spellID] then
        frame:SetBackdropBorderColor(1, 1, 1, 1)             -- total immunity
    elseif def.spellID and MAGIC_IMMUNITIES[def.spellID] then
        frame:SetBackdropBorderColor(0.2, 0.9, 0.4, 1)       -- magic immunity
    else
        frame:SetBackdropBorderColor(0.95, 0.55, 0.15, 1)    -- generic defensive
    end
    frame:Show()
end

function Immunities:UpdateAll()
    for _, unit in ipairs(UNITS) do self:UpdateFrame(unit) end
end

-- ---- events ---------------------------------------------------------------------------------------------------------------
function Immunities:OnTarget() self:UpdateFrame("target") end
function Immunities:OnFocus() self:UpdateFrame("focus") end
function Immunities:OnWorld() self:UpdateAll() end

function Immunities:OnModuleEnabled(_, name)
    if name == "UnitFrames" and self.active then self:ApplySettings() end
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------------
function Immunities:OnEnable()
    self.enabled = true
    self.active = true
    for _, unit in ipairs(UNITS) do self:GetFrame(unit) end

    -- Auras of the target and focus only.
    self.auraFrame = Kit.UnitEventFrame(self.auraFrame, { "UNIT_AURA" }, UNITS, function(_, _, unit)
        if Immunities.active then Immunities:UpdateFrame(unit) end
    end)
    self:RegisterEvent("PLAYER_TARGET_CHANGED", "OnTarget")
    self:RegisterEvent("PLAYER_FOCUS_CHANGED", "OnFocus")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterMessage("JUGOUI_MODULE_ENABLED", "OnModuleEnabled")

    self:UpdateAll()
end

function Immunities:OnDisable()
    self.enabled = false
    self.active = false
    if self.auraFrame then self.auraFrame:UnregisterAllEvents() end
    for _, frame in pairs(self.frames) do
        if frame.cd.Clear then frame.cd:Clear() end
        frame:Hide()
    end
end

function Immunities:ApplySettings()
    if not self:Sync() or not self.active then return end
    local size = self:GetSetting("size")
    for _, unit in ipairs(UNITS) do
        local frame = self:GetFrame(unit)
        if frame then Kit.SetIconSlotSize(frame, size) end
    end
    self:UpdateAll()
end

function Immunities:OnUpdate()
    self:ApplySettings()
end

-- Anchored to the unit frames: there is nothing to move.
function Immunities:Unlock()
    print(JugoUI.T("|cff00cc66JugoUI:|r Immunity-Tracker ist am Target-/Focus-Frame fixiert (nicht verschiebbar)."))
end

function Immunities:Lock()
    self:UpdateAll()
end
