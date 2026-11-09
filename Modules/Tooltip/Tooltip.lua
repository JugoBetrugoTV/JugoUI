-- JugoUI Tooltip -- themed tooltips with class / reaction / quality borders and
-- a few extra info lines (health, realm, target, own ilvl / spec / M+ / PvP).
--
-- All hooks are installed ONCE and check `self.active` and the live settings, so
-- switching the module or an option off takes effect at once (a secure hook can't
-- be removed). Secret-safe: in arena / M+ the unit and its data can be secret.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local Tooltip = JugoUI.Core:CreateModule("Tooltip", true)
JugoUI.Tooltip = Tooltip

Tooltip.defaults = {
    enabled = true,
    scale = 100,
    darkBg = true,
    classBorder = false,
    itemBorder = true,
    anchorCursor = false,
    showIlvl = true,
    showSpec = true,
    showGuild = true,
    showTarget = true,
    showRealm = true,
    showPvP = true,
    showMplus = true,
    showHealthValue = true,
    hideInCombat = false,
}

-- Tooltips we restyle. Missing globals are skipped.
local TOOLTIP_NAMES = {
    "GameTooltip", "ItemRefTooltip", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
    "ShoppingTooltip1", "ShoppingTooltip2", "WorldMapTooltip", "EmbeddedItemTooltip",
}

-- Blizzard's own look, restored when the module is switched off.
local BLIZZ_BG = { 0.09, 0.09, 0.19, 0.9 }
local JUGO_BG = { 0.055, 0.058, 0.066, 0.97 }

local EQUIP_SLOTS = {
    INVTYPE_HEAD = true, INVTYPE_NECK = true, INVTYPE_SHOULDER = true,
    INVTYPE_CHEST = true, INVTYPE_ROBE = true, INVTYPE_WAIST = true,
    INVTYPE_LEGS = true, INVTYPE_FEET = true, INVTYPE_WRIST = true,
    INVTYPE_HAND = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true,
    INVTYPE_CLOAK = true, INVTYPE_WEAPON = true, INVTYPE_SHIELD = true,
    INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND = true, INVTYPE_HOLDABLE = true,
    INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true,
}

-- PvP brackets for the "highest rating" line (GetPersonalRatedInfo indices).
local BRACKETS = {
    { index = 7, name = "Solo Shuffle" },
    { index = 1, name = "2v2" },
    { index = 2, name = "3v3" },
    { index = 4, name = "10v10 RBG" },
}

local function Tooltips()
    local list = {}
    for _, name in ipairs(TOOLTIP_NAMES) do
        local tt = _G[name]
        if tt then list[#list + 1] = tt end
    end
    return list
end

local function QualityColor(quality)
    local fn = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor
    if fn then return fn(quality) end
    return 1, 1, 1
end

local function HexColor(color)
    return ("|cff%02x%02x%02x"):format(color.r * 255, color.g * 255, color.b * 255)
end

local function RatingColor(rating)
    if rating >= 2400 then return "|cffff8000"      -- Gladiator
    elseif rating >= 2100 then return "|cffa335ee"  -- Duelist
    elseif rating >= 1800 then return "|cff0070dd"  -- Rival
    elseif rating >= 1600 then return "|cff1eff00"  -- Challenger
    end
    return "|cffffffff"
end

local function HighestPvPRating()
    if not GetPersonalRatedInfo then return 0 end
    local best, bestName = 0, ""
    for _, bracket in ipairs(BRACKETS) do
        local rating = Util.Plain(GetPersonalRatedInfo(bracket.index)) or 0
        if rating > best then best, bestName = rating, bracket.name end
    end
    return best, bestName
end

-- ---- styling ------------------------------------------------------------------
-- Colours only (nothing is created): safe to re-run at any time. No BackdropTemplate
-- glow frame on purpose -- in arena the tooltip width can be secret and Blizzard's
-- Backdrop code would error on it.
function Tooltip:Style(tooltip)
    local slice = tooltip and tooltip.NineSlice
    if not slice then return end
    local bg = self:GetSetting("darkBg") == false and BLIZZ_BG or JUGO_BG
    local tr, tg, tb = Util.GetThemeColor()
    slice:SetCenterColor(bg[1], bg[2], bg[3], bg[4])
    -- flat style: a neutral hairline (unit class / item quality override it per tooltip)
    slice:SetBorderColor(0.24, 0.25, 0.29, 1)
end

function Tooltip:Restore(tooltip)
    local slice = tooltip and tooltip.NineSlice
    if not slice then return end
    local border = _G.TOOLTIP_DEFAULT_COLOR
    local bg = _G.TOOLTIP_DEFAULT_BACKGROUND_COLOR
    slice:SetCenterColor(bg and bg.r or BLIZZ_BG[1], bg and bg.g or BLIZZ_BG[2],
                         bg and bg.b or BLIZZ_BG[3], BLIZZ_BG[4])
    slice:SetBorderColor(border and border.r or 1, border and border.g or 1, border and border.b or 1, 1)
end

local function SetBorder(tooltip, r, g, b)
    if tooltip.NineSlice then tooltip.NineSlice:SetBorderColor(r, g, b, 1) end
end

-- ---- unit tooltip -------------------------------------------------------------
local function TargetLine(tooltip, unit)
    local targetUnit = unit .. "target"
    if not UnitExists(targetUnit) then return end
    -- Another unit's target can be secret (PvP restriction): skip rather than
    -- test a secret boolean (taint) or print a secret string.
    local name = UnitName(targetUnit)
    if not name or Util.IsSecret(name) then return end

    local color = "|cffffffff"
    if Util.Plain(UnitIsPlayer(targetUnit)) then
        local _, class = UnitClass(targetUnit)
        local c = Util.ClassColorTable(class)
        if c then color = HexColor(c) end
    end
    if Util.Plain(UnitIsUnit(targetUnit, "player")) then
        color = "|cffff0000"
        name = name .. JugoUI.T(" |cffff0000<YOU>|r")
    end
    tooltip:AddLine((JugoUI.T("Target: %s%s|r")):format(color, name))
end

local function UnitBorderColor(unit)
    if Util.Plain(UnitIsPlayer(unit)) then
        local _, class = UnitClass(unit)
        local c = Util.ClassColorTable(class)
        if c then return c.r, c.g, c.b end
        return 0.15, 0.15, 0.2
    end
    local reaction = Util.Plain(UnitReaction(unit, "player"))   -- secret for enemies in arena
    if not reaction then return 0.15, 0.15, 0.2 end
    if reaction >= 5 then return 0.2, 0.8, 0.2 end
    if reaction == 4 then return 1, 1, 0 end
    return 0.8, 0.2, 0.2
end

-- Append the guild rank to Blizzard's "<Guild>" line (lines 2-3 of a player).
function Tooltip:AddGuildRank(tooltip, unit)
    local guild, rank = GetGuildInfo(unit)
    guild, rank = Util.Plain(guild), Util.Plain(rank)
    if not guild or not rank or rank == "" then return end
    local base = tooltip:GetName()
    if not base then return end
    for i = 2, math.min(tooltip:NumLines(), 4) do
        local line = _G[base .. "TextLeft" .. i]
        local text = line and Util.Plain(line:GetText())
        if text and text:find(guild, 1, true) then
            if not text:find(rank, 1, true) then
                line:SetText(text .. " - " .. rank)
            end
            return
        end
    end
end

function Tooltip:AddSelfInfo(tooltip)
    if self:GetSetting("showIlvl") then
        local _, equipped = GetAverageItemLevel()
        if equipped and equipped > 0 then
            tooltip:AddLine((JugoUI.T("Item Level: |cff00ff00%d|r")):format(math.floor(equipped)))
        end
    end

    if self:GetSetting("showSpec") then
        local index = JugoUI.API.GetSpecialization()
        if index then
            local _, name = JugoUI.API.GetSpecializationInfo(index)
            if name then tooltip:AddLine((JugoUI.T("Spec: |cff00ff00%s|r")):format(name)) end
        end
    end

    if self:GetSetting("showMplus") and C_ChallengeMode and C_ChallengeMode.GetOverallDungeonScore then
        local score = C_ChallengeMode.GetOverallDungeonScore() or 0
        if score > 0 then
            local color = C_ChallengeMode.GetDungeonScoreRarityColor
                and C_ChallengeMode.GetDungeonScoreRarityColor(score)
            tooltip:AddLine((JugoUI.T("M+ Rating: %s%d|r")):format(color and HexColor(color) or "|cff00ff00", score))
        end
    end

    if self:GetSetting("showPvP") then
        local rating, bracket = HighestPvPRating()
        if rating > 0 then
            tooltip:AddLine(("PvP: %s%d|r |cff888888(%s)|r"):format(RatingColor(rating), rating, bracket))
        end
    end
end

function Tooltip:OnUnitTooltip(tooltip, data)
    local _, unit = tooltip:GetUnit()
    if not unit or Util.IsSecret(unit) then return end

    -- The post-call can run more than once for the same data without the lines
    -- being rebuilt. A rebuilt tooltip has fewer lines than we left behind.
    local lines = tooltip:NumLines()
    if tooltip.jugoData == data and data ~= nil and lines >= (tooltip.jugoLines or math.huge) then return end

    if self:GetSetting("classBorder") ~= false then
        SetBorder(tooltip, UnitBorderColor(unit))
    end

    local isPlayer = Util.Plain(UnitIsPlayer(unit))

    -- Health as a number. Enemy health is a SECRET value in arena/M+: plain both
    -- values first and skip the line when unreadable.
    if self:GetSetting("showHealthValue") ~= false then
        local cur, max = Util.Plain(UnitHealth(unit)), Util.Plain(UnitHealthMax(unit))
        if cur and max and max > 0 then
            local fmt = AbbreviateNumbers or tostring
            tooltip:AddLine(("%s: %s / %s (%d%%)"):format(
                _G.HEALTH or "Health", fmt(cur), fmt(max), math.floor(cur / max * 100 + 0.5)),
                0.8, 0.8, 0.8)
        end
    end

    if isPlayer then
        if self:GetSetting("showRealm") ~= false then
            local _, realm = UnitName(unit)
            realm = Util.Plain(realm)
            if realm and realm ~= "" then tooltip:AddLine(realm, 0.6, 0.6, 0.6) end
        end
        if self:GetSetting("showGuild") ~= false then self:AddGuildRank(tooltip, unit) end
        -- Comparing an enemy player to "player" can be a secret boolean.
        if Util.Plain(UnitIsUnit(unit, "player")) then self:AddSelfInfo(tooltip) end
    end

    if self:GetSetting("showTarget") ~= false then TargetLine(tooltip, unit) end

    tooltip:Show()      -- re-layout for the added lines
    tooltip.jugoData, tooltip.jugoLines = data, tooltip:NumLines()
end

-- ---- item / spell tooltip ---------------------------------------------------------
local function ItemLevelShown(tooltip)
    local base = tooltip:GetName()
    if not base then return false end
    for i = 2, tooltip:NumLines() do
        local line = _G[base .. "TextLeft" .. i]
        local text = line and Util.Plain(line:GetText())
        if text and text:find("Item Level", 1, true) then return true end
    end
    return false
end

function Tooltip:OnItemTooltip(tooltip)
    local _, link = tooltip:GetItem()
    if not link then return end

    -- 12.1.5 removed the global item functions; C_Item is the only source there.
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

    if self:GetSetting("itemBorder") ~= false then
        local quality = select(3, getInfo(link))
        if quality and quality > 1 then
            SetBorder(tooltip, QualityColor(quality))
        end
    end

    if not self:GetSetting("showIlvl") then return end
    -- Only real equipment: weapons (class 2) and armor (class 4) with a valid slot.
    local _, _, _, equipLoc, _, classID = getInstant(link)
    if not ((classID == 2 or classID == 4) and equipLoc and EQUIP_SLOTS[equipLoc]) then return end

    local level = C_Item and C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(link)
    level = level or select(4, getInfo(link))
    if level and level > 1 and not ItemLevelShown(tooltip) then
        tooltip:AddLine((JugoUI.T("|cff00ff00Item Level:|r %d")):format(level), 1, 1, 1)
    end
end

function Tooltip:OnSpellTooltip(tooltip)
    SetBorder(tooltip, 0.3, 0.5, 0.8)
end

-- ---- hooks (installed once) ---------------------------------------------------------
function Tooltip:OnShow(tooltip)
    if not self.active then return end
    self:Style(tooltip)
    if self:GetSetting("hideInCombat") and InCombatLockdown() then
        tooltip:Hide()
    end
end

function Tooltip:InstallHooks()
    if self.hooked then return end
    self.hooked = true

    GameTooltip:HookScript("OnShow", function(tt) self:OnShow(tt) end)

    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        local types = Enum.TooltipDataType
        local function post(kind, handler)
            if not kind then return end
            TooltipDataProcessor.AddTooltipPostCall(kind, function(tt, data)
                if self.active and tt == GameTooltip then handler(self, tt, data) end
            end)
        end
        post(types.Unit, self.OnUnitTooltip)
        post(types.Item, self.OnItemTooltip)
        post(types.Spell, self.OnSpellTooltip)
    end

    if hooksecurefunc and _G.GameTooltip_SetDefaultAnchor then
        hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tt, parent)
            if self.active and self:GetSetting("anchorCursor") then
                tt:SetOwner(parent, "ANCHOR_CURSOR")
            end
        end)
    end
end

-- ---- lifecycle ----------------------------------------------------------------------
function Tooltip:ApplyScale()
    GameTooltip:SetScale((self:GetSetting("scale") or 100) / 100)
end

-- Dispatched by the Core on PLAYER_REGEN_DISABLED.
function Tooltip:OnCombatStart()
    if self.active and self:GetSetting("hideInCombat") then GameTooltip:Hide() end
end

function Tooltip:OnEnable()
    self.active = true
    self:InstallHooks()
    for _, tt in ipairs(Tooltips()) do self:Style(tt) end
    self:ApplyScale()
end

function Tooltip:OnDisable()
    self.active = false
    for _, tt in ipairs(Tooltips()) do self:Restore(tt) end
    GameTooltip:SetScale(1)
end

function Tooltip:OnUpdate()
    if self.active then self:ApplySettings() end
end

-- Called by the config widgets.
function Tooltip:ApplySettings()
    if not self:Sync() then return end
    for _, tt in ipairs(Tooltips()) do self:Style(tt) end
    self:ApplyScale()
end
