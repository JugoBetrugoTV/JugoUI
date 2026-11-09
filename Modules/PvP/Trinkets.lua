-- JugoUI Trinket Tracker -- anchored to the target / focus unit frames.
-- Shows the PvP trinket / medallion cooldown of your current target and focus
-- (when they are arena opponents) right at their frames. Secret-safe through
-- the C_PvP duration objects.

local ADDON_NAME, JugoUI = ...
local C_Spell = JugoUI.CSpell   -- never the global: see Core/Compat.lua
local Util = JugoUI.Util
local Kit = JugoUI.PvPKit

local Trinkets = JugoUI.Core:CreateModule("Trinkets", true)
JugoUI.Trinkets = Trinkets

local GENERIC_TRINKET_ICON = 133453 -- PvP medallion

Trinkets.defaults = { enabled = true, size = 30 }

Trinkets.slots = {}      -- ["target"/"focus"] = slot frame
Trinkets.arenaIcons = {} -- [arenaIndex] = icon texture (when readable); also read by ArenaFrames

-- ---- slots -----------------------------------------------------------------------------------------------------------------
function Trinkets:GetSlot(unit)
    if self.slots[unit] then return self.slots[unit] end
    local uf = Kit.UnitFrame(unit)
    if not uf then return nil end

    local size = self:GetSetting("size")
    local slot = Kit.CreateIconSlot(uf, "JugoUI_Trinket_" .. unit, size, { Util.IconBorderColor() })
    slot:SetPoint("LEFT", uf, "RIGHT", 6, 0)
    slot.icon:SetTexture(GENERIC_TRINKET_ICON)
    self.slots[unit] = slot
    return slot
end

-- ---- logic -----------------------------------------------------------------------------------------------------------------
function Trinkets:Update(unit)
    local slot = self:GetSlot(unit)
    if not slot then return end

    if not self.active
       or not UnitExists(unit)
       or not UnitIsPlayer(unit)
       or not UnitCanAttack("player", unit) then
        slot:Hide()
        return
    end

    local idx = Kit.ArenaIndexOf(unit)
    if not idx then
        slot:Hide()
        return
    end

    -- Only while the trinket is on COOLDOWN: a visible box means "this opponent
    -- used it". When it is ready there is nothing to track.
    local dur = C_PvP and C_PvP.GetArenaCrowdControlDuration and C_PvP.GetArenaCrowdControlDuration("arena" .. idx)
    if dur and slot.cd.SetCooldownFromDurationObject then
        slot.icon:SetTexture(self.arenaIcons[idx] or GENERIC_TRINKET_ICON)
        pcall(slot.cd.SetCooldownFromDurationObject, slot.cd, dur, true)
        slot:Show()
    else
        if slot.cd.Clear then slot.cd:Clear() end
        slot:Hide()
    end
end

function Trinkets:UpdateAll()
    self:Update("target")
    self:Update("focus")
end

function Trinkets:RequestAll()
    if not (C_PvP and C_PvP.RequestCrowdControlSpell) then return end
    for i = 1, Kit.MAX_ARENA do
        if UnitExists("arena" .. i) then
            pcall(C_PvP.RequestCrowdControlSpell, "arena" .. i)
        end
    end
end

-- ---- events ---------------------------------------------------------------------------------------------------------------
function Trinkets:OnTarget() self:Update("target") end
function Trinkets:OnFocus() self:Update("focus") end

function Trinkets:OnOpponent()
    self:RequestAll()
    self:UpdateAll()
end

-- arenaN, spellID of its trinket
function Trinkets:OnCrowdControlSpell(_, unit, spellID)
    local i = Kit.ArenaIndex(unit)
    local id = Util.Plain(spellID)
    if i and id and C_Spell and C_Spell.GetSpellTexture then
        local tex = C_Spell.GetSpellTexture(id)
        if not Util.IsSecret(tex) then self.arenaIcons[i] = tex end
    end
    self:UpdateAll()
end

-- entering the world / cooldown changes: batch bursts into one pass
function Trinkets:Soon()
    if self.soon then return end
    self.soon = true
    C_Timer.After(0.5, function()
        self.soon = nil
        if self.active then
            self:RequestAll()
            self:UpdateAll()
        end
    end)
end

function Trinkets:OnModuleEnabled(_, name)
    if name == "UnitFrames" and self.active then
        self:ApplySettings()
    end
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------------
function Trinkets:OnEnable()
    self.enabled = true
    self.active = true
    self:GetSlot("target")
    self:GetSlot("focus")

    self:RegisterEvent("PLAYER_TARGET_CHANGED", "OnTarget")
    self:RegisterEvent("PLAYER_FOCUS_CHANGED", "OnFocus")
    self:RegisterEvent("ARENA_OPPONENT_UPDATE", "OnOpponent")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "Soon")
    self:RegisterEventSafe("ARENA_COOLDOWNS_UPDATE", "Soon")
    self:RegisterEventSafe("ARENA_CROWD_CONTROL_SPELL_UPDATE", "OnCrowdControlSpell")
    self:RegisterMessage("JUGOUI_MODULE_ENABLED", "OnModuleEnabled")

    self:UpdateAll()
end

function Trinkets:OnDisable()
    self.enabled = false
    self.active = false
    for _, slot in pairs(self.slots) do
        if slot.cd.Clear then slot.cd:Clear() end
        slot:Hide()
    end
end

function Trinkets:ApplySettings()
    if not self:Sync() or not self.active then return end
    self:GetSlot("target")
    self:GetSlot("focus")
    local size = self:GetSetting("size")
    for _, slot in pairs(self.slots) do
        Kit.SetIconSlotSize(slot, size)
        slot:SetBackdropBorderColor(Util.IconBorderColor())   -- live flat-style toggle
    end
    self:UpdateAll()
end

function Trinkets:OnUpdate()
    self:ApplySettings()
end

-- Anchored to the unit frames: there is nothing to move.
function Trinkets:Unlock()
    print(JugoUI.T("|cff00cc66JugoUI:|r Trinket-Tracker ist am Target-/Focus-Frame fixiert (nicht verschiebbar)."))
end
function Trinkets:Lock() end
