-- JugoUI Party Trinkets
-- Shows YOUR teammates' PvP-trinket / CC-break status as a small icon row under
-- the player frame -- you see at a glance who can still break CC. Friendly
-- spellcasts are NOT secret, so detection is exact even in arena.

local ADDON_NAME, JugoUI = ...
local C_Spell = JugoUI.CSpell   -- never the global: see Core/Compat.lua
local Util = JugoUI.Util
local Kit = JugoUI.PvPKit

local PartyTrinkets = JugoUI.Core:CreateModule("PartyTrinkets", true)
JugoUI.PartyTrinkets = PartyTrinkets

PartyTrinkets.defaults = { enabled = true, size = 24 }

local MEDALLION_ICON = 1322720 -- Gladiator's Medallion ability icon

-- spellID -> cooldown (PvP trinkets + common CC-break racials)
local TRINKETS = {
    [208683] = 120, -- Gladiator's Medallion (PvP talent)
    [336126] = 120, -- Gladiator's Medallion (legacy DPS / Healer)
    [336135] = 120, -- Gladiator's Medallion (legacy Tank)
    [42292]  = 120, -- PvP Trinket (legacy)
    [195710] = 180, -- Honorable Medallion
    [7744]   = 120, -- Will of the Forsaken
    [59752]  = 180, -- Will to Survive (Human)
    [20594]  = 120, -- Stoneform
}

local PARTY = { "party1", "party2", "party3", "party4" }

PartyTrinkets.icons = {} -- [partyIndex] = icon frame

-- ---- icons ---------------------------------------------------------------------------------------------------------------
local function Place(f, i, pf, size)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", pf, "BOTTOMLEFT", (i - 1) * (size + 4), -6)
end

function PartyTrinkets:GetIcon(i)
    if self.icons[i] then return self.icons[i] end
    local pf = Kit.UnitFrame("player")
    if not pf then return nil end

    local size = self:GetSetting("size")
    local f = Kit.CreateIconSlot(pf, "JugoUI_PartyTrinket" .. i, size, { 0, 0, 0, 0.9 })
    Place(f, i, pf, size)
    f.icon:SetTexture(MEDALLION_ICON)
    self.icons[i] = f
    return f
end

-- Who is it, and is it still the same person as when the cooldown started?
function PartyTrinkets:UpdateRoster()
    -- A PvP tool: only in arena / battleground. In PvE these medallions are clutter.
    local pvp = self.active and Kit.InPvPInstance()
    for i, unit in ipairs(PARTY) do
        local f = self:GetIcon(i)
        if f then
            if pvp and UnitExists(unit) then
                local guid = Util.Plain(UnitGUID(unit))
                if f.guid ~= guid then                 -- somebody else sits in this slot now
                    f.guid = guid
                    if f.cd.Clear then f.cd:Clear() end
                    f.icon:SetTexture(MEDALLION_ICON)
                end
                -- class-coloured border: whose trinket is it
                local _, class = UnitClass(unit)
                local c = class and Util.ClassColorTable(class)
                if c then
                    f:SetBackdropBorderColor(c.r, c.g, c.b, 0.95)
                else
                    f:SetBackdropBorderColor(0, 0, 0, 0.9)
                end
                f:Show()
            else
                f.guid = nil
                f:Hide()
            end
        end
    end
end

function PartyTrinkets:OnSpellcast(unit, spellID)
    local i = tonumber(type(unit) == "string" and unit:match("^party(%d)$") or nil)
    if not i then return end
    local id = Util.Plain(spellID)        -- friendly casts are readable, but be safe
    local cooldown = id and TRINKETS[id]
    if not cooldown then return end
    local f = self:GetIcon(i)
    if not f then return end
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
    if tex and not Util.IsSecret(tex) then f.icon:SetTexture(tex) end
    f.cd:SetCooldown(GetTime(), cooldown)
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------------
function PartyTrinkets:OnModuleEnabled(_, name)
    if name == "UnitFrames" and self.active then self:ApplySettings() end
end

function PartyTrinkets:OnEnable()
    self.enabled = true
    self.active = true
    self:RegisterEvent("GROUP_ROSTER_UPDATE", "UpdateRoster")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "UpdateRoster")
    self:RegisterMessage("JUGOUI_MODULE_ENABLED", "OnModuleEnabled")

    -- party1..4 spellcasts, two units per registration
    self.castFrames = self.castFrames or {}
    for n, group in ipairs(Kit.UnitPairs(PARTY)) do
        self.castFrames[n] = Kit.UnitEventFrame(self.castFrames[n], { "UNIT_SPELLCAST_SUCCEEDED" }, group,
            function(_, _, unit, _, spellID)
                if PartyTrinkets.active then PartyTrinkets:OnSpellcast(unit, spellID) end
            end)
    end
    self:UpdateRoster()
end

function PartyTrinkets:OnDisable()
    self.enabled = false
    self.active = false
    for _, frame in ipairs(self.castFrames or {}) do frame:UnregisterAllEvents() end
    for _, f in pairs(self.icons) do
        f.guid = nil
        f:Hide()
    end
end

function PartyTrinkets:ApplySettings()
    if not self:Sync() or not self.active then return end
    local size = self:GetSetting("size")
    local pf = Kit.UnitFrame("player")
    for i = 1, #PARTY do
        local f = self:GetIcon(i)
        if f then
            Kit.SetIconSlotSize(f, size)
            if pf then Place(f, i, pf, size) end
        end
    end
    self:UpdateRoster()
end

function PartyTrinkets:OnUpdate()
    self:ApplySettings()
end
