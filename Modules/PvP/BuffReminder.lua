-- JugoUI Buff Reminder -- glowing icons for buffs you are missing: your class's
-- raid buff, self-shields (Shaman) and weapon imbues / poisons. It scans out of
-- combat; the player's own auras are readable, so this is secret-safe.

local ADDON_NAME, JugoUI = ...
local C_Spell = JugoUI.CSpell   -- never the global: see Core/Compat.lua
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras
local Util = JugoUI.Util

local BuffReminder = JugoUI.Core:CreateModule("BuffReminder", true)
JugoUI.BuffReminder = BuffReminder

BuffReminder.defaults = { enabled = true, iconSize = 44, spacing = 8 }

local WHITE = "Interface\\Buttons\\WHITE8X8"

-- One raid buff per class (missing on the player -> remind)
local CLASS_BUFFS = {
    DRUID   = { spellID = 1126,   name = "Mal der Wildnis" },
    MAGE    = { spellID = 1459,   name = "Arkane Intelligenz" },
    PRIEST  = { spellID = 21562,  name = "Macht: Seelenstärke" },
    WARRIOR = { spellID = 6673,   name = "Schlachtruf" },
    EVOKER  = { spellID = 381748, name = "Segen der Bronze" },
}

-- Self-shields etc. (any of the spellIDs counts as covered)
local CLASS_SELF_BUFFS = {
    SHAMAN = { spellIDs = { 52127, 79949, 79950, 192106 }, iconSpellID = 192106, name = "Wasser-/Blitzschild" },
}

-- Weapon enchant / imbue reminders
local CLASS_WEAPON = {
    SHAMAN = { iconSpellID = 318038, name = "Waffen-Imbue" },
    ROGUE  = { iconSpellID = 2823,   name = "Gifte" },
}
local ROGUE_POISONS = {
    lethal    = { 2823, 8679, 315584, 381664 },
    nonLethal = { 3408, 5761, 381637 },
}

-- ---- aura helpers (the player's auras are readable) ------------------------------------------------------
local function PlayerHasBuff(spellID)
    local ok, aura = pcall(function()
        return C_UnitAuras.GetPlayerAuraBySpellID and C_UnitAuras.GetPlayerAuraBySpellID(spellID)
            or C_UnitAuras.GetUnitAuraBySpellID("player", spellID)
    end)
    return ok and aura ~= nil
end

local function PlayerHasAny(ids)
    for _, id in ipairs(ids) do
        if PlayerHasBuff(id) then return true end
    end
    return false
end

local function KnowsSpell(id)
    return type(IsPlayerSpell) ~= "function" or IsPlayerSpell(id)
end

local function SpellIcon(id)
    return (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)) or 134400
end

-- ---- what is missing ---------------------------------------------------------------------------------------------------
function BuffReminder:ScanMissing()
    local list = {}
    if not self.active or UnitIsDeadOrGhost("player") then return list end

    local _, class = UnitClass("player")

    -- raid buff
    local raidBuff = CLASS_BUFFS[class]
    if raidBuff and KnowsSpell(raidBuff.spellID) and not PlayerHasBuff(raidBuff.spellID) then
        list[#list + 1] = { icon = SpellIcon(raidBuff.spellID), tip = JugoUI.T(raidBuff.name) .. JugoUI.T(" fehlt!") }
    end

    -- self shield
    local shield = CLASS_SELF_BUFFS[class]
    if shield and not PlayerHasAny(shield.spellIDs) then
        list[#list + 1] = { icon = SpellIcon(shield.iconSpellID), tip = JugoUI.T(shield.name) .. JugoUI.T(" fehlt!") }
    end

    -- weapon enchants
    local weapon = CLASS_WEAPON[class]
    if weapon then
        if class == "ROGUE" then
            local missing = {}
            if not PlayerHasAny(ROGUE_POISONS.lethal) then missing[#missing + 1] = JugoUI.T("Tödlich") end
            if not PlayerHasAny(ROGUE_POISONS.nonLethal) then missing[#missing + 1] = JugoUI.T("Nicht-tödlich") end
            if #missing > 0 then
                list[#list + 1] = { icon = SpellIcon(weapon.iconSpellID), tip = JugoUI.T("Gifte fehlen: ") .. table.concat(missing, " / ") }
            end
        else
            local hasMainHand = GetWeaponEnchantInfo()
            if GetInventoryItemID("player", INVSLOT_MAINHAND or 16) and not hasMainHand then
                list[#list + 1] = { icon = SpellIcon(weapon.iconSpellID), tip = JugoUI.T(weapon.name) .. JugoUI.T(" (Waffenhand) fehlt!") }
            end
        end
    end
    return list
end

-- Imbues fire no aura event: only those classes need the poll.
function BuffReminder:NeedsPolling()
    local _, class = UnitClass("player")
    return CLASS_WEAPON[class] ~= nil and class ~= "ROGUE"
end

-- ---- icons with a pulsing glow ----------------------------------------------------------------------------------
function BuffReminder:GetAnchor()
    if self.anchor then return self.anchor end
    local a = CreateFrame("Frame", "JugoUI_BuffReminder", UIParent)
    local size = self:GetSetting("iconSize")
    a:SetSize(size, size)
    a:SetMovable(true)

    local pos = self.db and self.db.profile.buffreminder and self.db.profile.buffreminder.position
    if pos then
        a:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        a:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
    end
    a.icons = {}
    self.anchor = a
    return a
end

function BuffReminder:AcquireIcon(i)
    local anchor = self.anchor
    if anchor.icons[i] then return anchor.icons[i] end
    local size = self:GetSetting("iconSize")

    local f = CreateFrame("Button", nil, anchor, "BackdropTemplate")
    f:SetSize(size, size)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    f:SetBackdropColor(0, 0, 0, 0.6)
    f:SetBackdropBorderColor(0, 0, 0, 0.9)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.icon = icon

    -- a pulsing glow so it nags
    local glow = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    glow:SetPoint("TOPLEFT", -10, 10)
    glow:SetPoint("BOTTOMRIGHT", 10, -10)
    glow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or WHITE)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.85, 0.1, 0.8)
    local ag = glow:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local an = ag:CreateAnimation("Alpha")
    an:SetFromAlpha(0.85)
    an:SetToAlpha(0.2)
    an:SetDuration(0.6)
    an:SetSmoothing("IN_OUT")
    f.pulse = ag

    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() if IsShiftKeyDown() then anchor:StartMoving() end end)
    f:SetScript("OnDragStop", function()
        anchor:StopMovingOrSizing()
        local point, _, relPoint, x, y = anchor:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        BuffReminder:SetSetting("position", { point, relPoint, x, y })
    end)
    f:SetScript("OnEnter", function(s)
        if s.tipText then
            GameTooltip:SetOwner(s, "ANCHOR_TOP")
            GameTooltip:SetText(s.tipText)
            GameTooltip:AddLine(JugoUI.T("|cff666666Shift+Ziehen|r"))
            GameTooltip:Show()
        end
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)

    anchor.icons[i] = f
    return f
end

function BuffReminder:HideIcons()
    if not self.anchor then return end
    for _, f in ipairs(self.anchor.icons) do
        f.pulse:Stop()
        f:Hide()
    end
end

function BuffReminder:Refresh()
    if not self.active or not self.anchor then return end
    if InCombatLockdown() then
        self.stale = true            -- the end of combat repeats it
        return
    end
    self.stale = nil

    local list = self:ScanMissing()
    local size = self:GetSetting("iconSize")
    local spacing = self:GetSetting("spacing")
    for i, item in ipairs(list) do
        local f = self:AcquireIcon(i)
        f:SetSize(size, size)
        f:ClearAllPoints()
        f:SetPoint("LEFT", self.anchor, "LEFT", (i - 1) * (size + spacing), 0)
        f.icon:SetTexture(item.icon)
        f.tipText = item.tip
        f.pulse:Play()
        f:Show()
    end
    for i = #list + 1, #self.anchor.icons do
        self.anchor.icons[i].pulse:Stop()
        self.anchor.icons[i]:Hide()
    end
    self.anchor:SetWidth(math.max(size, #list * (size + spacing)))
end

-- Several events arrive in a burst: one scan.
function BuffReminder:Soon()
    if self.soon then return end
    self.soon = true
    C_Timer.After(0.3, function()
        self.soon = nil
        self:Refresh()
    end)
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------------
function BuffReminder:OnEnable()
    self.enabled = true
    self.active = true
    self:GetAnchor()

    self:RegisterEvent("PLAYER_ENTERING_WORLD", "Soon")
    self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "Soon")
    self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", "Soon")
    self:RegisterEvent("PLAYER_DEAD", "Soon")
    self:RegisterEvent("PLAYER_UNGHOST", "Soon")
    self.auraFrame = self.auraFrame or CreateFrame("Frame")
    self.auraFrame:UnregisterAllEvents()
    pcall(self.auraFrame.RegisterUnitEvent, self.auraFrame, "UNIT_AURA", "player")
    self.auraFrame:SetScript("OnEvent", function() if BuffReminder.active then BuffReminder:Soon() end end)

    if self:NeedsPolling() then
        self.ticker = C_Timer.NewTicker(2, function()
            if BuffReminder.active and not InCombatLockdown() then BuffReminder:Refresh() end
        end)
    end
    self:Refresh()
end

function BuffReminder:OnDisable()
    self.enabled = false
    self.active = false
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
    if self.auraFrame then self.auraFrame:UnregisterAllEvents() end
    self:HideIcons()
end

function BuffReminder:OnCombatEnd()
    if self.stale then self:Refresh() end
end

function BuffReminder:ApplySettings()
    if not self:Sync() or not self.active then return end
    self:Refresh()
end

function BuffReminder:OnUpdate()
    self:ApplySettings()
end
