-- JugoUI Buff Reminder — glowing icons for buffs you're missing: your class's
-- raid buff, self-shields (Shaman), and weapon imbues/poisons. Scans out of
-- combat; own-player auras are readable so this is secret-safe.

local ADDON_NAME, JugoUI = ...
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras
local Util = JugoUI.Util

local BuffReminder = {}
JugoUI.BuffReminder = BuffReminder

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = "Fonts\\FRIZQT__.TTF"

local defaults = { enabled = true, iconSize = 44, spacing = 8 }

-- One raid buff per class (missing on player -> remind)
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

function BuffReminder:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.buffreminder then
        local v = JugoUI.db.profile.buffreminder[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

-- ---- aura helpers (player auras are readable / not secret) ----
local function PlayerHasBuff(spellID)
    local ok, aura = pcall(function()
        return C_UnitAuras.GetPlayerAuraBySpellID and C_UnitAuras.GetPlayerAuraBySpellID(spellID)
            or C_UnitAuras.GetUnitAuraBySpellID("player", spellID)
    end)
    return ok and aura ~= nil
end
local function PlayerHasAny(ids)
    for _, id in ipairs(ids) do if PlayerHasBuff(id) then return true end end
    return false
end
local function KnowsSpell(id) return type(IsPlayerSpell) ~= "function" or IsPlayerSpell(id) end
local function SpellIcon(id)
    return (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)) or 134400
end

-- ---- build the list of what's missing ----
function BuffReminder:ScanMissing()
    local list = {}
    if self:GetSetting("enabled") == false then return list end
    if UnitIsDeadOrGhost("player") then return list end

    local _, class = UnitClass("player")

    -- Raid buff
    local rb = CLASS_BUFFS[class]
    if rb and KnowsSpell(rb.spellID) and not PlayerHasBuff(rb.spellID) then
        list[#list + 1] = { icon = SpellIcon(rb.spellID), tip = rb.name .. " fehlt!" }
    end

    -- Self shield
    local sb = CLASS_SELF_BUFFS[class]
    if sb and not PlayerHasAny(sb.spellIDs) then
        local _, it = IsInInstance()
        if not (sb.skipPvP and (it == "arena" or it == "pvp")) then
            list[#list + 1] = { icon = SpellIcon(sb.iconSpellID), tip = sb.name .. " fehlt!" }
        end
    end

    -- Weapon enchants
    local we = CLASS_WEAPON[class]
    if we then
        local hasMH, _, _, _, hasOH = GetWeaponEnchantInfo()
        if class == "ROGUE" then
            local missing = {}
            if not PlayerHasAny(ROGUE_POISONS.lethal) then missing[#missing+1] = "Tödlich" end
            if not PlayerHasAny(ROGUE_POISONS.nonLethal) then missing[#missing+1] = "Nicht-tödlich" end
            if #missing > 0 then
                list[#list + 1] = { icon = SpellIcon(we.iconSpellID), tip = "Gifte fehlen: " .. table.concat(missing, " / ") }
            end
        else
            local mh = GetInventoryItemID("player", INVSLOT_MAINHAND or 16)
            if mh and not hasMH then
                list[#list + 1] = { icon = SpellIcon(we.iconSpellID), tip = we.name .. " (Waffenhand) fehlt!" }
            end
        end
    end

    return list
end

-- ---- icon frames with a pulsing glow ----
function BuffReminder:GetAnchor()
    if self.anchor then return self.anchor end
    local a = CreateFrame("Frame", "JugoUI_BuffReminder", UIParent)
    local size = self:GetSetting("iconSize")
    a:SetSize(size, size)
    a:SetMovable(true)
    local pos = JugoUI.db and JugoUI.db.profile.buffreminder and JugoUI.db.profile.buffreminder.position
    if pos then a:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else a:SetPoint("CENTER", UIParent, "CENTER", 0, 160) end
    a.icons = {}
    self.anchor = a
    return a
end

function BuffReminder:AcquireIcon(i)
    local a = self.anchor
    if a.icons[i] then return a.icons[i] end
    local size = self:GetSetting("iconSize")
    local f = CreateFrame("Button", nil, a, "BackdropTemplate")
    f:SetSize(size, size)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(0, 0, 0, 0.6)
    f:SetBackdropBorderColor(0, 0, 0, 0.9)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1); icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.icon = icon

    -- pulsing red glow so it nags
    local glow = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    glow:SetPoint("TOPLEFT", -10, 10); glow:SetPoint("BOTTOMRIGHT", 10, -10)
    glow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or WHITE)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.85, 0.1, 0.8)
    local ag = glow:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
    local an = ag:CreateAnimation("Alpha"); an:SetFromAlpha(0.85); an:SetToAlpha(0.2); an:SetDuration(0.6); an:SetSmoothing("IN_OUT")
    f.pulse = ag

    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() if IsShiftKeyDown() then a:StartMoving() end end)
    f:SetScript("OnDragStop", function()
        a:StopMovingOrSizing()
        local p, _, rp, x, y = a:GetPoint()
        JugoUI.db.profile.buffreminder = JugoUI.db.profile.buffreminder or {}
        JugoUI.db.profile.buffreminder.position = { p, rp, x, y }
    end)
    f:SetScript("OnEnter", function(s)
        if s.tipText then GameTooltip:SetOwner(s, "ANCHOR_TOP"); GameTooltip:SetText(s.tipText); GameTooltip:AddLine("|cff666666Shift+Ziehen|r"); GameTooltip:Show() end
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)

    a.icons[i] = f
    return f
end

function BuffReminder:Refresh()
    if not self.anchor then return end
    if InCombatLockdown() then return end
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

function BuffReminder:ApplySettings()
    if self:GetSetting("enabled") == false then
        if self.anchor then for _, f in pairs(self.anchor.icons) do f.pulse:Stop(); f:Hide() end end
        return
    end
    self:GetAnchor()
    self:Refresh()
end

function BuffReminder:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    if self:GetSetting("enabled") == false then return end
    self:GetAnchor()

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("UNIT_AURA")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    ev:SetScript("OnEvent", function(_, event, arg1)
        if event == "UNIT_AURA" and arg1 ~= "player" then return end
        C_Timer.After(0.3, function() BuffReminder:Refresh() end)
    end)
    self.eventFrame = ev

    -- Weapon imbues/poisons fire NO aura event, so poll regularly out of combat
    -- (GetWeaponEnchantInfo only updates on a fresh read).
    C_Timer.NewTicker(2, function()
        if not InCombatLockdown() then BuffReminder:Refresh() end
    end)
    C_Timer.After(1, function() BuffReminder:Refresh() end)
end

local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("BuffReminder", BuffReminder)
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1.2, function()
        RegisterModule()
        BuffReminder:Initialize()
    end)
end)
