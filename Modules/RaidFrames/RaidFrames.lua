-- JugoUI Raid Frames
-- Party and raid frames with click casting (Clique), role / leader / raid target /
-- ready check indicators, dispel and crowd-control highlights, and a configurable
-- sort. A frame is bound to a unit by a secure attribute; the bar and aura
-- updates arrive as unit events of exactly that unit.
--
-- By default (profile flag _blizzModeV1) Blizzard's own compact frames are kept
-- and this module is OFF; it can be switched on in the settings at any time.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras

local RF = JugoUI.Core:CreateModule("RaidFrames", true)
JugoUI.RaidFrames = RF

RF.partyFrames = {}      -- 5: player + party1-4 (other modules look frames up here)
RF.raidFrames = {}       -- 40
RF.petFrames = {}        -- 5, created when pets are first wanted
RF.unlocked = false

RF.defaults = {
    enabled = false, hideBlizzard = false,   -- Blizzard's frames stay the standard (see _blizzModeV1)
    frameWidth = 72, frameHeight = 46, spacing = 2, groupSpacing = 8,
    growthDirection = "DOWN", groupDirection = "RIGHT",
    powerBarHeight = 4, nameSize = 11, healthSize = 10,
    showIncomingHeals = true, showPowerBar = true, healerPowerBarOnly = false,
    showThreat = true, classColorHealth = true, showPets = false, showMainTankAssist = true,
    showDebuffs = true, showDispellableOnly = true, showCC = true, ccSize = 26,
    healthTextMode = "PERCENT", showName = true,
    showRoleIcon = true, showLeaderIcon = true, showReadyCheck = true, showRaidTarget = true,
    showTargetHighlight = true, showDispellable = true,
    showBuffs = false, showAllBuffs = false, showImportantBuffsOnly = true,
    maxBuffs = 4, maxDebuffs = 3, buffSize = 18, debuffSize = 18,
    rangeCheck = true, rangeAlpha = 0.4,
    showParty = true, showRaid = true, showSolo = false,
    groupFilter = { true, true, true, true, true, true, true, true },
    sortBy = "GROUP", enableClickCast = true,
}

local MAX_RAID, MAX_PARTY, GROUPS = 40, 4, 8
local TEXTURE = "Interface\\Buttons\\WHITE8X8"
local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local CHAR_POSITION_KEY = "raidFramesPosition"

local ROLE_TEXTURE = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLE_COORDS = {
    TANK = { 0, 0.296875, 0.296875, 0.59375 },
    HEALER = { 0.296875, 0.59375, 0, 0.296875 },
    DAMAGER = { 0.296875, 0.59375, 0.296875, 0.59375 },
}

-- Buffs worth showing when "important only" is on (external defensives, raid
-- cooldowns, personal defensives, immunities, HoTs, utility).
local IMPORTANT_BUFFS = {
    [33206] = true, [47788] = true, [102342] = true, [6940] = true, [1022] = true, [204018] = true,
    [116849] = true, [357170] = true,
    [97463] = true, [98008] = true, [64843] = true, [740] = true, [115310] = true, [62618] = true,
    [31821] = true, [196718] = true, [51052] = true, [374227] = true, [363534] = true,
    [642] = true, [45438] = true, [186265] = true, [104773] = true, [48707] = true, [48792] = true,
    [871] = true, [184364] = true, [122470] = true, [122783] = true, [125174] = true, [22812] = true,
    [61336] = true, [5277] = true, [31224] = true, [1856] = true, [47585] = true, [363916] = true,
    [196555] = true, [212800] = true,
    [194384] = true, [774] = true, [8936] = true, [33763] = true, [48438] = true, [139] = true,
    [17] = true, [41635] = true, [61295] = true, [119611] = true, [124682] = true, [325209] = true,
    [366155] = true, [355941] = true,
    [20707] = true, [95750] = true, [1044] = true, [10060] = true,
}

local DISPEL_TYPES = {
    PRIEST = { Magic = true, Disease = true },
    PALADIN = { Magic = true, Poison = true, Disease = true },
    SHAMAN = { Magic = true, Poison = true, Curse = true },
    DRUID = { Magic = true, Poison = true, Curse = true },
    MONK = { Magic = true, Poison = true, Disease = true },
    MAGE = { Curse = true },
    EVOKER = { Magic = true, Poison = true },
}

local function Theme() return Util.GetThemeColor() end

local function ClassColor(unit)
    local _, class = UnitClass(unit)
    local c = Util.Plain(class) and Util.ClassColorTable(class)
    if c then return c.r, c.g, c.b end
    return 0.5, 0.5, 0.5
end

-- A secret value cannot be abbreviated; a concatenation yields a secret string
-- that SetText still accepts.
local function FormatHealth(value)
    if Util.IsSecret(value) then return "" .. value end
    return Util.FormatNumber(value)
end

-- LibRangeCheck first (accurate, spell based), UnitInRange as the fallback.
local RC = LibStub and LibStub("LibRangeCheck-3.0", true)
local friendChecker
local function InRange(unit)
    if not UnitExists(unit) then return false end
    if UnitIsUnit(unit, "player") then return true end
    if RC then
        if friendChecker == nil then
            local ok, c = pcall(function() return RC:GetFriendChecker(40) end)
            friendChecker = (ok and c) or false
        end
        if friendChecker then
            local ok, within = pcall(friendChecker, unit)
            if ok and within ~= nil and not Util.IsSecret(within) then return within and true or false end
        end
    end
    local inRange, checked = UnitInRange(unit)
    -- secret booleans in arena / M+ cannot be tested: assume in range
    if Util.IsSecret(checked) or Util.IsSecret(inRange) then return true end
    if checked then return inRange end
    return true
end

local function CanDispel(debuffType)
    if not debuffType then return false end
    local _, class = UnitClass("player")
    local d = DISPEL_TYPES[class]
    return d and d[debuffType] and true or false
end

-- ---- aura icons -------------------------------------------------------------------------------
local function CreateAuraIcon(container, size)
    local a = CreateFrame("Frame", nil, container, "BackdropTemplate")
    a:SetSize(size, size)
    a:SetBackdrop({ bgFile = TEXTURE, edgeFile = TEXTURE, edgeSize = JugoUI.Px(1) })
    a:SetBackdropColor(unpack(JugoUI.Surface.cell))
    a:SetBackdropBorderColor(unpack(JugoUI.Surface.ring))
    a:Hide()
    a:EnableMouse(true)
    a.icon = a:CreateTexture(nil, "ARTWORK")
    a.icon:SetPoint("TOPLEFT", 1, -1)
    a.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    a.count = a:CreateFontString(nil, "OVERLAY")
    a.count:SetFont(FONT, 9, "OUTLINE")
    a.count:SetPoint("BOTTOMRIGHT", 2, -2)
    a:SetScript("OnEnter", function(self)
        if self.spellId then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetSpellByID(self.spellId)
            GameTooltip:Show()
        end
    end)
    a:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return a
end

-- (Re)size the icon row, creating icons for a raised maximum.
function RF:ApplyAuraLayout(frame)
    local function layout(icons, container, size, maxCount, anchor, dir)
        container:SetSize(size * maxCount + 2 * math.max(0, maxCount - 1), size)
        for i = 1, maxCount do
            local a = icons[i]
            if not a then
                a = CreateAuraIcon(container, size)
                icons[i] = a
            end
            a:SetSize(size, size)
            a:ClearAllPoints()
            a:SetPoint(anchor, container, anchor, dir * ((i - 1) * (size + 2)), 0)
        end
        for i = maxCount + 1, #icons do icons[i]:Hide() end
    end
    layout(frame.debuffIcons, frame.debuffContainer, self:GetSetting("debuffSize"), self:GetSetting("maxDebuffs"), "RIGHT", -1)
    layout(frame.buffIcons, frame.buffContainer, self:GetSetting("buffSize"), self:GetSetting("maxBuffs"), "LEFT", 1)
end

-- ---- one unit frame -----------------------------------------------------------------------------------
function RF:BuildUnitFrame(unit, name)
    local frame = CreateFrame("Button", "JugoUI_RaidFrame" .. name, self.container, "SecureUnitButtonTemplate, BackdropTemplate")
    frame.unit = unit
    frame:SetBackdrop({ bgFile = TEXTURE, edgeFile = TEXTURE, edgeSize = JugoUI.Px(1) })
    frame:SetBackdropColor(unpack(JugoUI.Surface.frame))
    frame:SetBackdropBorderColor(unpack(JugoUI.Surface.border))
    frame:RegisterForClicks("AnyUp", "AnyDown")
    frame:SetAttribute("type1", "target")
    frame:SetAttribute("type2", "togglemenu")
    frame:SetAttribute("unit", unit)

    -- Clique and other click-casting addons look frames up here
    if self:GetSetting("enableClickCast") ~= false then
        _G.ClickCastFrames = _G.ClickCastFrames or {}
        _G.ClickCastFrames[frame] = true
    end

    local function tex(parent, layer, sub)
        return parent:CreateTexture(nil, layer, nil, sub)
    end
    local function text(parent, size)
        local fs = parent:CreateFontString(nil, "OVERLAY")
        fs:SetFont(FONT, size, "")   -- flat style: no outline, a one-pixel shadow instead
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, 0.9)
        return fs
    end

    frame.healthBG = tex(frame, "BACKGROUND")
    frame.healthBG:SetTexture(TEXTURE)
    frame.healthBG:SetVertexColor(0.095, 0.10, 0.115, 1)

    local health = CreateFrame("StatusBar", nil, frame)
    health:SetStatusBarTexture(TEXTURE)
    health:SetStatusBarColor(0.2, 0.8, 0.2)
    health:SetMinMaxValues(0, 1)
    health:SetValue(1)
    frame.health = health

    local function overlay(sub, r, g, b, a)
        local t = tex(health, "ARTWORK", sub)
        t:SetTexture(TEXTURE)
        t:SetVertexColor(r, g, b, a)
        t:Hide()
        return t
    end
    frame.incomingHeal = overlay(1, 0, 0.8, 0.3, 0.5)
    frame.incomingHeal:SetPoint("LEFT", health:GetStatusBarTexture(), "RIGHT")
    frame.absorbBar = overlay(2, 0.8, 0.8, 0, 0.6)
    frame.absorbBar:SetPoint("LEFT", health:GetStatusBarTexture(), "RIGHT")
    frame.healAbsorbBar = overlay(3, 0.6, 0.1, 0.65, 0.6)

    local power = CreateFrame("StatusBar", nil, frame)
    power:SetPoint("BOTTOMLEFT", 1, 1)
    power:SetPoint("BOTTOMRIGHT", -1, 1)
    power:SetStatusBarTexture(TEXTURE)
    power:SetStatusBarColor(0.2, 0.4, 0.8)
    power:SetMinMaxValues(0, 1)
    power:SetValue(1)
    frame.power = power

    frame.name = text(health, 11)
    frame.name:SetPoint("TOP", health, "TOP", 0, -2)
    frame.name:SetJustifyH("CENTER")
    frame.healthText = text(health, 10)
    frame.healthText:SetPoint("BOTTOM", health, "BOTTOM", 0, 2)
    frame.healthText:SetJustifyH("CENTER")
    frame.deadText = text(health, 10)
    frame.deadText:SetPoint("CENTER")
    frame.deadText:SetTextColor(1, 0.2, 0.2)
    frame.deadText:Hide()

    frame.roleIcon = tex(frame, "OVERLAY")
    frame.roleIcon:SetSize(14, 14)
    frame.roleIcon:SetPoint("TOPLEFT", 1, -1)
    frame.roleIcon:SetTexture(ROLE_TEXTURE)
    frame.roleIcon:Hide()
    frame.leaderIcon = tex(frame, "OVERLAY")
    frame.leaderIcon:SetSize(14, 14)
    frame.leaderIcon:SetPoint("TOPRIGHT", -1, -1)
    frame.leaderIcon:Hide()
    frame.tankIcon = tex(frame, "OVERLAY")
    frame.tankIcon:SetSize(12, 12)
    frame.tankIcon:Hide()
    frame.raidTarget = tex(frame, "OVERLAY")
    frame.raidTarget:SetSize(18, 18)
    frame.raidTarget:SetPoint("TOP", 0, 6)
    frame.raidTarget:Hide()

    local rcFrame = CreateFrame("Frame", nil, frame)
    rcFrame:SetFrameLevel(frame:GetFrameLevel() + 10)
    rcFrame:SetAllPoints()
    frame.readyCheck = rcFrame:CreateTexture(nil, "OVERLAY", nil, 7)
    frame.readyCheck:SetSize(36, 36)
    frame.readyCheck:SetPoint("CENTER", 0, 0)
    frame.readyCheck:Hide()

    frame.targetBorder = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    frame.targetBorder:SetPoint("TOPLEFT", -2, 2)
    frame.targetBorder:SetPoint("BOTTOMRIGHT", 2, -2)
    frame.targetBorder:SetBackdrop({ edgeFile = TEXTURE, edgeSize = 2 })
    frame.targetBorder:SetBackdropBorderColor(1, 1, 1, 0)
    frame.targetBorder:SetFrameLevel(frame:GetFrameLevel() + 6)
    frame.threatBorder = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    frame.threatBorder:SetPoint("TOPLEFT", -3, 3)
    frame.threatBorder:SetPoint("BOTTOMRIGHT", 3, -3)
    frame.threatBorder:SetBackdrop({ edgeFile = TEXTURE, edgeSize = 3 })
    frame.threatBorder:SetBackdropBorderColor(1, 0, 0, 0)
    frame.threatBorder:SetFrameLevel(frame:GetFrameLevel() + 5)

    frame.aggroHighlight = tex(frame, "OVERLAY", 3)
    frame.aggroHighlight:SetAllPoints()
    frame.aggroHighlight:SetTexture(TEXTURE)
    frame.aggroHighlight:SetBlendMode("ADD")
    frame.aggroHighlight:SetVertexColor(1, 0, 0, 0)
    frame.dispelHighlight = tex(frame, "OVERLAY", 2)
    frame.dispelHighlight:SetAllPoints()
    frame.dispelHighlight:SetTexture(TEXTURE)
    frame.dispelHighlight:SetBlendMode("ADD")
    frame.dispelHighlight:SetAlpha(0)

    frame.statusIcon = tex(frame, "OVERLAY", 6)
    frame.statusIcon:SetSize(22, 22)
    frame.statusIcon:SetPoint("CENTER", 0, 0)
    frame.statusIcon:Hide()
    frame.phaseIcon = tex(frame, "OVERLAY", 6)
    frame.phaseIcon:SetSize(16, 16)
    frame.phaseIcon:SetPoint("RIGHT", -2, 0)
    frame.phaseIcon:SetTexture("Interface\\TargetingFrame\\UI-PhasingIcon")
    frame.phaseIcon:SetTexCoord(0.15625, 0.84375, 0.15625, 0.84375)
    frame.phaseIcon:Hide()

    -- a big centred crowd-control icon: an ally in CC must be seen at once
    local cc = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    cc:SetPoint("CENTER", frame, "CENTER", 0, 2)
    cc:SetFrameLevel(frame:GetFrameLevel() + 8)
    cc:SetBackdrop({ bgFile = TEXTURE, edgeFile = TEXTURE, edgeSize = 2 })
    cc:SetBackdropColor(0, 0, 0, 0.9)
    cc:SetBackdropBorderColor(0.95, 0.15, 0.15, 1)
    cc.icon = cc:CreateTexture(nil, "ARTWORK")
    cc.icon:SetPoint("TOPLEFT", 2, -2)
    cc.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    cc.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cc.cd = CreateFrame("Cooldown", nil, cc, "CooldownFrameTemplate")
    cc.cd:SetAllPoints(cc.icon)
    cc.cd:SetDrawEdge(false)
    if cc.cd.SetHideCountdownNumbers then cc.cd:SetHideCountdownNumbers(false) end
    cc:Hide()
    frame.ccOverlay = cc

    frame.debuffContainer = CreateFrame("Frame", nil, frame)
    frame.buffContainer = CreateFrame("Frame", nil, frame)
    frame.debuffIcons, frame.buffIcons = {}, {}

    frame:SetScript("OnEnter", function(self)
        if self.unit and UnitExists(self.unit) then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
            GameTooltip:SetUnit(self.unit)
            GameTooltip:Show()
        end
        local tr, tg, tb = Theme()
        self:SetBackdropBorderColor(tr, tg, tb, 1)
    end)
    frame:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        self:SetBackdropBorderColor(unpack(JugoUI.Surface.border))
    end)

    frame:Hide()
    self:LayoutUnitFrame(frame)
    return frame
end

-- Sizes and anchors from the settings (protected: out of combat only).
function RF:LayoutUnitFrame(frame)
    local width, height = self:GetSetting("frameWidth"), self:GetSetting("frameHeight")
    local showPower = self:GetSetting("showPowerBar")
    local powerH = self:GetSetting("powerBarHeight")
    local bottom = showPower and (powerH + 2) or 1
    frame:SetSize(width, height)
    frame.powerShown = nil          -- the bars are re-anchored below: forget the cached state

    for _, region in ipairs({ frame.healthBG, frame.health }) do
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", 1, -1)
        region:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, bottom)
    end
    frame.healthBottom = bottom
    frame.power:SetHeight(powerH)
    frame.incomingHeal:SetHeight(math.max(1, height - bottom - 1))
    frame.absorbBar:SetHeight(math.max(1, height - bottom - 1))

    local nameSize = self:GetSetting("nameSize")
    frame.name:SetFont(FONT, nameSize + 1, "")
    frame.name:SetWidth(width - 20)
    frame.name:SetHeight(nameSize + 2)
    frame.healthText:SetFont(FONT, self:GetSetting("healthSize") + 1, "")
    frame.tankIcon:ClearAllPoints()
    frame.tankIcon:SetPoint("BOTTOMLEFT", 2, bottom)

    local cc = self:GetSetting("ccSize")
    frame.ccOverlay:SetSize(cc, cc)
    if Util.StyleCooldownText then Util.StyleCooldownText(frame.ccOverlay.cd, cc) end
    frame.debuffContainer:ClearAllPoints()
    frame.debuffContainer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, bottom + 2)
    frame.buffContainer:ClearAllPoints()
    frame.buffContainer:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, bottom + 2)
    self:ApplyAuraLayout(frame)
end

-- Power bar on / off moves the bottom of the health bar; only touched on change.
local function SetPowerShown(frame, shown, rf)
    if frame.powerShown == shown then return end
    frame.powerShown = shown
    frame.power:SetShown(shown)
    local bottom = shown and (rf:GetSetting("powerBarHeight") + 2) or 1
    frame.healthBottom = bottom
    for _, region in ipairs({ frame.healthBG, frame.health }) do
        region:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, bottom)
    end
end

-- ---- anchor + container ----------------------------------------------------------------------------
function RF:EnsureAnchor()
    if self.anchor then return end
    local tr, tg, tb = Theme()
    local anchor = CreateFrame("Frame", "JugoUI_RaidFramesAnchor", UIParent, "BackdropTemplate")
    anchor:SetSize(200, 30)
    anchor:SetPoint("LEFT", UIParent, "CENTER", -400, 0)
    anchor:SetBackdrop({ bgFile = TEXTURE, edgeFile = TEXTURE, edgeSize = JugoUI.Px(1) })
    anchor:SetBackdropColor(0.1, 0.1, 0.15, 0.9)
    anchor:SetBackdropBorderColor(tr, tg, tb, 1)
    anchor:SetMovable(true)
    anchor:EnableMouse(true)
    anchor:RegisterForDrag("LeftButton")
    anchor:SetClampedToScreen(true)
    anchor:Hide()
    anchor:SetScript("OnDragStart", function(f) f:StartMoving() end)
    anchor:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing()
        local point, _, relPoint, x, y = f:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        if _G.JugoUICharDB then
            _G.JugoUICharDB[CHAR_POSITION_KEY] = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)
    local label = anchor:CreateFontString(nil, "OVERLAY")
    label:SetFont(FONT, 12, "OUTLINE")
    label:SetPoint("CENTER")
    label:SetText("|cff00ff00JugoUI|r Raid Frames")
    self.anchor = anchor

    self.container = CreateFrame("Frame", "JugoUI_RaidFramesContainer", UIParent)
    self.container:SetAllPoints(anchor)
    self:PlaceAnchor()
end

function RF:PlaceAnchor()
    local pos = _G.JugoUICharDB and _G.JugoUICharDB[CHAR_POSITION_KEY]
    if not (self.anchor and pos) then return end
    self.anchor:ClearAllPoints()
    self.anchor:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

function RF:ToggleAnchor()
    self:EnsureAnchor()
    self.anchor:SetShown(not self.anchor:IsShown())
end

-- "Unlock all" shows the anchor -- only while the JugoUI frames are on; in Blizzard
-- mode it would be a mover that moves nothing.
function RF:Unlock()
    if not self.live then return end
    self.unlocked = true
    self.anchor:Show()
end

function RF:Lock()
    self.unlocked = false
    if self.anchor then self.anchor:Hide() end
end

-- ---- Blizzard's frames ------------------------------------------------------------------------------------
-- Only alpha is safe on the EditMode-managed compact frames (Hide / SetParent
-- run into protected EditMode code). The alpha is remembered and given back.
local blizzAlpha = setmetatable({}, { __mode = "k" })
local function FadeBlizzard(name)
    local f = _G[name]
    if not f then return end
    if blizzAlpha[f] == nil then blizzAlpha[f] = f:GetAlpha() end
    f:SetAlpha(0)
end

function RF:HideBlizzardFrames()
    FadeBlizzard("CompactRaidFrameContainer")
    FadeBlizzard("CompactRaidFrameManager")
    FadeBlizzard("PartyFrame")
    -- Blizzard shows its manager again by itself: keep it quiet while we hide
    if _G.CompactRaidFrameManager and not self.hookedManager and type(_G.CompactRaidFrameManager_UpdateShown) == "function" then
        self.hookedManager = true
        hooksecurefunc("CompactRaidFrameManager_UpdateShown", function(frame)
            if RF.live and RF:GetSetting("hideBlizzard") then
                local f = frame or _G.CompactRaidFrameManager
                if f then f:SetAlpha(0) end
            end
        end)
    end
end

function RF:RestoreBlizzardFrames()
    for _, name in ipairs({ "CompactRaidFrameContainer", "CompactRaidFrameManager", "PartyFrame" }) do
        local f = _G[name]
        if f and blizzAlpha[f] ~= nil then
            f:SetAlpha(blizzAlpha[f])
            blizzAlpha[f] = nil
        end
    end
end

function RF:ApplyBlizzardVisibility()
    if self.live and self:GetSetting("hideBlizzard") then
        self:HideBlizzardFrames()
    else
        self:RestoreBlizzardFrames()
    end
end

-- ---- unit events (per frame, rebound with the unit) --------------------------------------------------------
local UNIT_EVENTS = {
    UNIT_HEALTH = "UpdateBars", UNIT_MAXHEALTH = "UpdateBars", UNIT_CONNECTION = "UpdateBars",
    UNIT_ABSORB_AMOUNT_CHANGED = "UpdateBars", UNIT_HEAL_ABSORB_AMOUNT_CHANGED = "UpdateBars",
    UNIT_HEAL_PREDICTION = "UpdateBars", UNIT_POWER_UPDATE = "UpdateBars", UNIT_MAXPOWER = "UpdateBars",
    UNIT_NAME_UPDATE = "UpdateText", UNIT_PHASE = "UpdateStatus",
    UNIT_AURA = "UpdateAuras",
    UNIT_THREAT_SITUATION_UPDATE = "UpdateThreat", UNIT_THREAT_LIST_UPDATE = "UpdateThreat",
}

function RF:BindEvents(frame, unit)
    if not frame.events then
        frame.events = CreateFrame("Frame")
        frame.events:SetScript("OnEvent", function(_, event)
            if RF.live and frame:IsShown() then
                local method = UNIT_EVENTS[event]
                if method == "UpdateBars" then
                    RF:UpdateBars(frame)
                    RF:UpdateText(frame)
                    RF:UpdateStatus(frame)
                else
                    RF[method](RF, frame)
                end
            end
        end)
    end
    frame.events:UnregisterAllEvents()
    for event in pairs(UNIT_EVENTS) do
        pcall(frame.events.RegisterUnitEvent, frame.events, event, unit)
    end
end

-- Point a frame at a unit (secure attribute: out of combat only).
function RF:Bind(frame, unit)
    frame:SetAttribute("unit", unit)
    frame.unit = unit
    self:BindEvents(frame, unit)
end

-- ---- updates ----------------------------------------------------------------------------------------------
function RF:UpdateRange(frame)
    local unit = frame.unit
    if not (unit and UnitExists(unit)) then return end
    if self:GetSetting("rangeCheck") then
        frame:SetAlpha(InRange(unit) and 1 or self:GetSetting("rangeAlpha"))
    else
        frame:SetAlpha(1)
    end
end

function RF:UpdateBars(frame)
    local unit = frame.unit
    if not (unit and UnitExists(unit)) then return end
    local health, maxHealth = UnitHealth(unit), UnitHealthMax(unit)
    -- a real 0..1 number, or nil when the values are secret
    local frac = Util.SafeFraction(health, maxHealth)

    -- SetMinMaxValues / SetValue accept secret values directly
    frame.health:SetMinMaxValues(0, maxHealth)
    frame.health:SetValue(health)

    if self:GetSetting("classColorHealth") and UnitIsPlayer(unit) then
        frame.health:SetStatusBarColor(ClassColor(unit))
    else
        local cr, cg, cb = Util.HealthColorCurve(unit)     -- engine-evaluated: fine with secret health
        if cr then
            frame.health:SetStatusBarColor(cr, cg, cb)
        elseif frac then
            frame.health:SetStatusBarColor(1 - frac, frac, 0.2)
        else
            frame.health:SetStatusBarColor(0.2, 0.8, 0.2)
        end
    end

    -- power bar
    local showPower = self:GetSetting("showPowerBar")
    if showPower and self:GetSetting("healerPowerBarOnly") then
        showPower = UnitGroupRolesAssigned(unit) == "HEALER"
    end
    SetPowerShown(frame, showPower and true or false, self)
    if showPower then
        frame.power:SetMinMaxValues(0, UnitPowerMax(unit))
        frame.power:SetValue(UnitPower(unit))
        local info = _G.PowerBarColor and _G.PowerBarColor[select(1, UnitPowerType(unit))]
        if info then frame.power:SetStatusBarColor(info.r or 0.5, info.g or 0.5, info.b or 0.5) end
    end

    -- overlays need real numbers: secret values hide them
    local barW = frame.health:GetWidth()
    local function plain(fn) return fn and Util.Plain(fn(unit)) or nil end
    local heal, absorb, healAbs = plain(UnitGetIncomingHeals), plain(UnitGetTotalAbsorbs), plain(UnitGetTotalHealAbsorbs)
    local maxPlain = Util.Plain(maxHealth)

    if self:GetSetting("showIncomingHeals") and frac and frac < 1 and heal and heal > 0 and maxPlain then
        frame.incomingHeal:SetWidth(math.max(math.min((heal / maxPlain) * barW, barW - barW * frac), 1))
        frame.incomingHeal:Show()
    else
        frame.incomingHeal:Hide()
    end
    if frac and absorb and absorb > 0 and maxPlain then
        frame.absorbBar:SetWidth(math.max(math.min((absorb / maxPlain) * barW, barW * 0.3), 1))
        frame.absorbBar:Show()
    else
        frame.absorbBar:Hide()
    end
    if frac and healAbs and healAbs > 0 and maxPlain then
        frame.healAbsorbBar:ClearAllPoints()
        frame.healAbsorbBar:SetPoint("RIGHT", frame.health:GetStatusBarTexture(), "RIGHT", 0, 0)
        frame.healAbsorbBar:SetSize(math.max(math.min((healAbs / maxPlain) * barW, barW * frac), 1), frame.health:GetHeight())
        frame.healAbsorbBar:Show()
    else
        frame.healAbsorbBar:Hide()
    end
end

function RF:UpdateText(frame)
    local unit = frame.unit
    if not (unit and UnitExists(unit)) then return end

    if self:GetSetting("showName") then
        local name = UnitName(unit)
        if name then
            if not Util.IsSecret(name) and #name > 10 then name = name:sub(1, 9) .. "..." end
            frame.name:SetText(name)
            if self:GetSetting("classColorHealth") and UnitIsPlayer(unit) then
                frame.name:SetTextColor(ClassColor(unit))
            else
                frame.name:SetTextColor(1, 1, 1)
            end
        end
    else
        frame.name:SetText("")
    end

    local mode = self:GetSetting("healthTextMode") or "PERCENT"
    local health, maxHealth = UnitHealth(unit), UnitHealthMax(unit)
    frame.healthText:SetTextColor(1, 1, 1)
    if mode == "NONE" then
        frame.healthText:SetText("")
    elseif mode == "HEALTH" then
        frame.healthText:SetText(FormatHealth(health))
    elseif mode == "PERCENT" then
        frame.healthText:SetText(Util.HealthPercentText(unit))
    elseif mode == "BOTH" then
        frame.healthText:SetText(FormatHealth(health) .. "/" .. FormatHealth(maxHealth))
    elseif mode == "DEFICIT" then
        -- UnitHealthMissing gives the deficit directly and stays secret-safe
        local missing = UnitHealthMissing and UnitHealthMissing(unit)
        if missing == nil and not (Util.IsSecret(health) or Util.IsSecret(maxHealth)) then missing = maxHealth - health end
        if missing == nil then
            frame.healthText:SetText("")
        elseif Util.IsSecret(missing) then
            frame.healthText:SetText("-" .. missing)
            frame.healthText:SetTextColor(1, 0.3, 0.3)
        elseif missing > 0 then
            frame.healthText:SetText("-" .. FormatHealth(missing))
            frame.healthText:SetTextColor(1, 0.3, 0.3)
        else
            frame.healthText:SetText("")
        end
    end
end

-- Dead / offline / incoming resurrection or summon / phase.
function RF:UpdateStatus(frame)
    local unit = frame.unit
    if not (unit and UnitExists(unit)) then return end
    local dead = UnitIsDead(unit) or UnitIsGhost(unit)
    local offline = not UnitIsConnected(unit)

    if offline then
        frame.deadText:SetText("OFFLINE")
        frame.deadText:Show()
        frame.health:SetStatusBarColor(0.3, 0.3, 0.3)
    elseif dead then
        frame.deadText:SetText("DEAD")
        frame.deadText:Show()
        frame.health:SetStatusBarColor(0.4, 0.1, 0.1)
    else
        frame.deadText:Hide()
    end

    if UnitHasIncomingResurrection and UnitHasIncomingResurrection(unit) then
        frame.statusIcon:SetTexture("Interface\\RaidFrame\\Raid-Icon-Rez")
        frame.statusIcon:Show()
    elseif C_IncomingSummon and C_IncomingSummon.HasIncomingSummon and C_IncomingSummon.HasIncomingSummon(unit) then
        local s = C_IncomingSummon.IncomingSummonStatus(unit)
        local tex = "Interface\\RaidFrame\\Raid-Icon-SummonPending"
        if Enum and Enum.SummonStatus then
            if s == Enum.SummonStatus.Accepted then tex = "Interface\\RaidFrame\\Raid-Icon-SummonAccepted"
            elseif s == Enum.SummonStatus.Declined then tex = "Interface\\RaidFrame\\Raid-Icon-SummonDeclined" end
        end
        frame.statusIcon:SetTexture(tex)
        frame.statusIcon:Show()
    else
        frame.statusIcon:Hide()
    end

    local phase = UnitPhaseReason and UnitPhaseReason(unit)
    frame.phaseIcon:SetShown(phase ~= nil and not dead and not offline)
end

-- Role, leader / assistant, main tank / assist, raid target.
function RF:UpdateIndicators(frame)
    local unit = frame.unit
    if not (unit and UnitExists(unit)) then return end

    local role = self:GetSetting("showRoleIcon") and UnitGroupRolesAssigned(unit)
    if role and ROLE_COORDS[role] then
        frame.roleIcon:SetTexCoord(unpack(ROLE_COORDS[role]))
        frame.roleIcon:Show()
    else
        frame.roleIcon:Hide()
    end

    if self:GetSetting("showLeaderIcon") and UnitIsGroupLeader(unit) then
        frame.leaderIcon:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
        frame.leaderIcon:Show()
    elseif self:GetSetting("showLeaderIcon") and UnitIsGroupAssistant(unit) then
        frame.leaderIcon:SetTexture("Interface\\GroupFrame\\UI-Group-AssistantIcon")
        frame.leaderIcon:Show()
    else
        frame.leaderIcon:Hide()
    end

    local tank, assist
    if self:GetSetting("showMainTankAssist") and GetPartyAssignment then
        tank, assist = GetPartyAssignment("MAINTANK", unit), GetPartyAssignment("MAINASSIST", unit)
    end
    if tank then
        frame.tankIcon:SetTexture("Interface\\GroupFrame\\UI-Group-MainTankIcon")
        frame.tankIcon:Show()
    elseif assist then
        frame.tankIcon:SetTexture("Interface\\GroupFrame\\UI-Group-MainAssistIcon")
        frame.tankIcon:Show()
    else
        frame.tankIcon:Hide()
    end

    local index = self:GetSetting("showRaidTarget") and GetRaidTargetIndex(unit)
    if index then
        SetRaidTargetIconTexture(frame.raidTarget, index)
        frame.raidTarget:Show()
    else
        frame.raidTarget:Hide()
    end
end

function RF:UpdateTarget(frame)
    local unit = frame.unit
    if self:GetSetting("showTargetHighlight") and unit and UnitExists("target") and UnitIsUnit(unit, "target") then
        frame.targetBorder:SetBackdropBorderColor(0.2, 1, 0.2, 1)
    else
        frame.targetBorder:SetBackdropBorderColor(1, 1, 1, 0)
    end
end

function RF:UpdateThreat(frame)
    local unit = frame.unit
    local status = self:GetSetting("showThreat") and unit and Util.Plain(UnitThreatSituation(unit))   -- secret in arena / M+
    if status and status >= 1 then
        local r, g, b = GetThreatStatusColor(status)
        if status == 3 then
            frame.threatBorder:SetBackdropBorderColor(1, 0, 0, 1)
            frame.aggroHighlight:SetVertexColor(1, 0, 0, 0.25)
        elseif status == 2 then
            frame.threatBorder:SetBackdropBorderColor(r, g, b, 0.9)
            frame.aggroHighlight:SetVertexColor(1, 0.5, 0, 0.15)
        else
            frame.threatBorder:SetBackdropBorderColor(1, 1, 0, 0.5)
            frame.aggroHighlight:SetVertexColor(1, 1, 0, 0)
        end
    else
        frame.threatBorder:SetBackdropBorderColor(1, 0, 0, 0)
        frame.aggroHighlight:SetVertexColor(1, 0, 0, 0)
    end
end

-- Dispel-type colours without ever reading the secret dispel type.
function RF:EnsureDispelCurve()
    if self._dispelCurve or not (C_CurveUtil and C_CurveUtil.CreateColorCurve and Enum and Enum.LuaCurveType) then return end
    pcall(function()
        local curve = C_CurveUtil.CreateColorCurve()
        curve:SetType(Enum.LuaCurveType.Step)
        local map = {
            [1] = _G.DEBUFF_TYPE_MAGIC_COLOR, [2] = _G.DEBUFF_TYPE_CURSE_COLOR,
            [3] = _G.DEBUFF_TYPE_DISEASE_COLOR, [4] = _G.DEBUFF_TYPE_POISON_COLOR, [11] = _G.DEBUFF_TYPE_BLEED_COLOR,
        }
        for t, color in pairs(map) do if color then curve:AddPoint(t, color) end end
        self._dispelCurve = curve
    end)
end

function RF:UpdateAuras(frame)
    local unit = frame.unit
    if not (unit and UnitExists(unit)) then return end
    self:EnsureDispelCurve()
    for _, icon in ipairs(frame.debuffIcons) do icon:Hide() end
    for _, icon in ipairs(frame.buffIcons) do icon:Hide() end

    local maxDebuffs, maxBuffs = self:GetSetting("maxDebuffs"), self:GetSetting("maxBuffs")
    local canList = C_UnitAuras and C_UnitAuras.GetUnitAuras

    if self:GetSetting("showDebuffs") then
        local n = 1
        local function place(data)
            local icon = frame.debuffIcons[n]
            if not icon then return end
            icon.icon:SetTexture(data.icon)
            local apps = Util.Plain(data.applications)
            icon.count:SetText((apps and apps > 1) and apps or "")
            icon.spellId = Util.Plain(data.spellId)
            local dt = Util.Plain(data.dispelName)
            local color = dt and _G.DebuffTypeColor and _G.DebuffTypeColor[dt]
            if color then icon:SetBackdropBorderColor(color.r, color.g, color.b, 1) else icon:SetBackdropBorderColor(0.5, 0.5, 0.5, 1) end
            icon:Show()
            n = n + 1
        end
        -- "HARMFUL|RAID" is exactly the debuffs YOU can dispel (computed by the game, secret-safe)
        if self:GetSetting("showDispellableOnly") and canList then
            for _, data in ipairs(C_UnitAuras.GetUnitAuras(unit, "HARMFUL|RAID") or {}) do
                if n > maxDebuffs then break end
                place(data)
            end
        else
            for i = 1, 40 do
                if n > maxDebuffs then break end
                local data = C_UnitAuras.GetDebuffDataByIndex(unit, i)
                if not data then break end
                place(data)
            end
        end
    end

    -- dispel highlight
    local dispellable = (self:GetSetting("showDispellable") ~= false) and canList and C_UnitAuras.GetUnitAuras(unit, "HARMFUL|RAID") or nil
    if dispellable and dispellable[1] then
        local r, g, b = 0.78, 0.30, 0.92
        if self._dispelCurve and C_UnitAuras.GetAuraDispelTypeColor then
            local c = C_UnitAuras.GetAuraDispelTypeColor(unit, dispellable[1].auraInstanceID, self._dispelCurve)
            if c then
                if c.GetRGB then r, g, b = c:GetRGB() else r, g, b = c.r or r, c.g or g, c.b or b end
            end
        end
        frame.dispelHighlight:SetVertexColor(r, g, b, 0.4)
        frame.dispelHighlight:SetAlpha(0.4)
    else
        frame.dispelHighlight:SetAlpha(0)
    end

    -- crowd control
    local cc = (self:GetSetting("showCC") ~= false) and canList and C_UnitAuras.GetUnitAuras(unit, "HARMFUL|CROWD_CONTROL") or nil
    if cc and cc[1] then
        frame.ccOverlay.icon:SetTexture(cc[1].icon)
        Util.SetAuraCooldown(frame.ccOverlay.cd, unit, cc[1].auraInstanceID)
        frame.ccOverlay:Show()
    else
        if frame.ccOverlay.cd.Clear then frame.ccOverlay.cd:Clear() end
        frame.ccOverlay:Hide()
    end

    if self:GetSetting("showBuffs") then
        local n = 1
        for i = 1, 40 do
            if n > maxBuffs then break end
            local data = C_UnitAuras.GetBuffDataByIndex(unit, i)
            if not data then break end
            local spellId = Util.Plain(data.spellId)
            local show
            if self:GetSetting("showAllBuffs") then
                show = true
            elseif self:GetSetting("showImportantBuffsOnly") then
                show = (spellId and IMPORTANT_BUFFS[spellId]) or Util.IsSecret(data.spellId)   -- unreadable: show
            else
                show = Util.Plain(data.sourceUnit) == "player" or Util.IsSecret(data.sourceUnit)
            end
            local icon = show and frame.buffIcons[n]
            if icon then
                icon.icon:SetTexture(data.icon)
                local apps = Util.Plain(data.applications)
                icon.count:SetText((apps and apps > 1) and apps or "")
                icon.spellId = spellId
                if spellId and IMPORTANT_BUFFS[spellId] then icon:SetBackdropBorderColor(0.2, 1, 0.2, 1) else icon:SetBackdropBorderColor(0.5, 0.5, 0.5, 1) end
                icon:Show()
                n = n + 1
            end
        end
    end
end

function RF:UpdateUnitFrame(frame, skipAuras)
    if not (frame and frame.unit) then return end
    if not UnitExists(frame.unit) then
        if not InCombatLockdown() then frame:Hide() end
        return
    end
    self:UpdateRange(frame)
    self:UpdateBars(frame)
    self:UpdateText(frame)
    self:UpdateStatus(frame)
    self:UpdateIndicators(frame)
    self:UpdateThreat(frame)
    self:UpdateTarget(frame)
    if not skipAuras then self:UpdateAuras(frame) end
end

local function EachShown(self, fn)
    for _, list in ipairs({ self.partyFrames, self.raidFrames, self.petFrames }) do
        for _, frame in pairs(list) do
            if frame:IsShown() and frame.unit then fn(frame) end
        end
    end
end

function RF:UpdateAllFrames()
    if not self.live then return end
    EachShown(self, function(frame) self:UpdateUnitFrame(frame) end)
end

function RF:UpdateAllTargetHighlights()
    EachShown(self, function(frame) self:UpdateTarget(frame) end)
end

-- ---- sorting + layout ---------------------------------------------------------------------------------------------
-- Sort keys are resolved and made plain UP FRONT so the comparator is pure
-- (comparing secret values inside table.sort would throw).
function RF:GetSortedUnits(isRaid)
    local units = {}
    local filter = self:GetSetting("groupFilter") or {}
    if isRaid then
        for i = 1, MAX_RAID do
            local unit = "raid" .. i
            if UnitExists(unit) then
                local _, _, subgroup = GetRaidRosterInfo(i)
                if subgroup and filter[subgroup] ~= false then
                    units[#units + 1] = { unit = unit, index = i, group = subgroup }
                end
            end
        end
    else
        units[#units + 1] = { unit = "player", index = 0, group = 1 }
        for i = 1, MAX_PARTY do
            local unit = "party" .. i
            if UnitExists(unit) then units[#units + 1] = { unit = unit, index = i, group = 1 } end
        end
    end

    local mode = self:GetSetting("sortBy") or "GROUP"
    if mode == "NAME" then
        for _, u in ipairs(units) do u.name = Util.Plain(UnitName(u.unit)) or "" end
        table.sort(units, function(a, b)
            if a.name ~= b.name then return a.name < b.name end
            return a.index < b.index
        end)
    elseif mode == "ROLE" then
        local order = { TANK = 1, HEALER = 2, DAMAGER = 3 }
        for _, u in ipairs(units) do u.role = order[Util.Plain(UnitGroupRolesAssigned(u.unit))] or 4 end
        table.sort(units, function(a, b)
            if a.role ~= b.role then return a.role < b.role end
            return a.index < b.index
        end)
    else
        table.sort(units, function(a, b)
            if a.group ~= b.group then return a.group < b.group end
            return a.index < b.index
        end)
    end
    return units
end

function RF:LayoutFrames()
    if not self.live then return end
    Util.AfterCombat("RaidFrames.layout", function()
        if not RF.live then return end
        local width, height = RF:GetSetting("frameWidth"), RF:GetSetting("frameHeight")
        local spacing, groupSpacing = RF:GetSetting("spacing"), RF:GetSetting("groupSpacing")
        local growth, groupDir = RF:GetSetting("growthDirection"), RF:GetSetting("groupDirection")

        local gx, gy = 0, 0
        if growth == "DOWN" then gy = -(height + spacing) elseif growth == "UP" then gy = height + spacing
        elseif growth == "LEFT" then gx = -(width + spacing) elseif growth == "RIGHT" then gx = width + spacing end
        local sx, sy = 0, 0
        if groupDir == "RIGHT" then sx = width + groupSpacing elseif groupDir == "LEFT" then sx = -(width + groupSpacing)
        elseif groupDir == "DOWN" then sy = -(height * 5 + spacing * 4 + groupSpacing)
        elseif groupDir == "UP" then sy = height * 5 + spacing * 4 + groupSpacing end

        local function put(frame, groupOffset, index)
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", RF.anchor, "BOTTOMLEFT", sx * groupOffset + gx * index, sy * groupOffset + gy * index)
        end

        if IsInRaid() then
            local counts = {}
            for g = 1, GROUPS do counts[g] = 0 end
            for _, frame in ipairs(RF.raidFrames) do
                if frame:IsShown() and frame.group then
                    put(frame, frame.group - 1, counts[frame.group])
                    counts[frame.group] = counts[frame.group] + 1
                end
            end
        else
            local n = 0
            for _, frame in ipairs(RF.partyFrames) do
                if frame:IsShown() then
                    put(frame, 0, n)
                    n = n + 1
                end
            end
        end
    end)
end

-- ---- which frames show --------------------------------------------------------------------------------------------
function RF:EnsurePets()
    if self.petFrames[1] or not self.built then return end
    for i = 1, 5 do
        local unit = i == 1 and "pet" or ("partypet" .. (i - 1))
        self.petFrames[i] = self:BuildUnitFrame(unit, "Pet" .. i)
    end
end

function RF:UpdateVisibility()
    if not self.live then return end
    if InCombatLockdown() then
        self.pendingVisibility = true
        return
    end
    self.pendingVisibility = false

    for _, list in ipairs({ self.partyFrames, self.raidFrames, self.petFrames }) do
        for _, frame in ipairs(list) do frame:Hide() end
    end

    local raid, party, solo = IsInRaid(), IsInGroup() and not IsInRaid(), not IsInGroup()
    local function show(frame, unit, group)
        self:Bind(frame, unit)
        frame.group = group
        frame:Show()
        self:UpdateUnitFrame(frame)
    end

    if raid and self:GetSetting("showRaid") then
        for slot, info in ipairs(self:GetSortedUnits(true)) do
            if self.raidFrames[slot] then show(self.raidFrames[slot], info.unit, info.group) end
        end
    elseif party and self:GetSetting("showParty") then
        for slot, info in ipairs(self:GetSortedUnits(false)) do
            if self.partyFrames[slot] then show(self.partyFrames[slot], info.unit, 1) end
        end
        if self:GetSetting("showPets") then
            self:EnsurePets()
            if UnitExists("pet") and self.petFrames[1] then show(self.petFrames[1], "pet", 1) end
            for i = 1, MAX_PARTY do
                local unit = "partypet" .. i
                if UnitExists(unit) and self.petFrames[i + 1] then show(self.petFrames[i + 1], unit, 1) end
            end
        end
    elseif solo and self:GetSetting("showSolo") then
        show(self.partyFrames[1], "player", 1)
    end

    self:LayoutFrames()
    self:UpdateRangeTicker()
end

-- The range poll only runs while frames are visible and the option is on.
function RF:UpdateRangeTicker()
    local anyShown = false
    EachShown(self, function() anyShown = true end)
    if self.live and anyShown and self:GetSetting("rangeCheck") then
        if not self.rangeTicker then
            self.rangeTicker = C_Timer.NewTicker(0.5, function()
                EachShown(RF, function(frame) RF:UpdateRange(frame) end)
            end)
        end
    elseif self.rangeTicker then
        self.rangeTicker:Cancel()
        self.rangeTicker = nil
    end
end

-- ---- ready check ----------------------------------------------------------------------------------------------------
local function EachFrame(self, fn)
    for _, list in ipairs({ self.partyFrames, self.raidFrames }) do
        for _, frame in ipairs(list) do fn(frame) end
    end
end

function RF:OnReadyCheck()
    if self:GetSetting("showReadyCheck") == false then return end
    EachFrame(self, function(frame)
        if frame:IsShown() then
            frame.readyCheck:SetTexture("Interface\\RaidFrame\\ReadyCheck-Waiting")
            frame.readyCheck:SetAlpha(1)
            frame.readyCheck:Show()
        end
    end)
end

function RF:OnReadyCheckConfirm(_, unit, ready)
    if self:GetSetting("showReadyCheck") == false or Util.IsSecret(unit) then return end
    local done
    EachFrame(self, function(frame)
        if not done and frame.unit and UnitIsUnit(frame.unit, unit) then
            frame.readyCheck:SetTexture(ready and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-NotReady")
            frame.readyCheck:SetAlpha(1)
            frame.readyCheck:Show()
            done = true
        end
    end)
end

function RF:OnReadyCheckFinished()
    C_Timer.After(5, function()
        EachFrame(RF, function(frame) frame.readyCheck:Hide() end)
    end)
end

-- ---- module events --------------------------------------------------------------------------------------------------
function RF:OnRoster()
    self:UpdateVisibility()
    if self.live and self:GetSetting("hideBlizzard") then
        -- Blizzard shows its party frames again when entering arenas / instances
        C_Timer.After(0, function() if RF.live then RF:ApplyBlizzardVisibility() end end)
    end
end

function RF:OnTarget() self:UpdateAllTargetHighlights() end

function RF:OnIndicatorsChanged(event)
    self:UpdateAllFrames()
    if self:GetSetting("sortBy") == "ROLE" and (event == "ROLE_CHANGED_INFORM" or event == "PLAYER_ROLES_ASSIGNED") then
        self:UpdateVisibility()
    end
end

function RF:OnCombatEnd()
    if self.pendingVisibility then self:UpdateVisibility() end
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------------
function RF:EnsureBuilt()
    if self.built then return end
    self.built = true
    self:EnsureAnchor()
    for i = 1, 5 do
        self.partyFrames[i] = self:BuildUnitFrame(i == 1 and "player" or ("party" .. (i - 1)), "Party" .. i)
    end
    for i = 1, MAX_RAID do
        self.raidFrames[i] = self:BuildUnitFrame("raid" .. i, "Raid" .. i)
    end
end

function RF:GoLive()
    self.live = true
    self:EnsureBuilt()
    self:ApplyBlizzardVisibility()
    self:UpdateVisibility()
end

function RF:GoDark()
    self.live = false
    self:Lock()
    if self.rangeTicker then self.rangeTicker:Cancel(); self.rangeTicker = nil end
    for _, list in ipairs({ self.partyFrames, self.raidFrames, self.petFrames }) do
        for _, frame in ipairs(list) do
            if frame.events then frame.events:UnregisterAllEvents() end
            frame:Hide()
        end
    end
    self:RestoreBlizzardFrames()
end

function RF:Reconcile()
    Util.AfterCombat("RaidFrames.reconcile", function()
        if RF.active and not RF.live then RF:GoLive()
        elseif not RF.active and RF.live then RF:GoDark() end
    end)
end

-- Profile flags from older versions. Blizzard's own compact frames became the
-- default once; the aura set was reduced to dispellable debuffs and no buffs once.
function RF:OnInitialize()
    local profile = JugoUI.db and JugoUI.db.profile
    if not profile then return end
    if type(profile.raidframes) ~= "table" then profile.raidframes = {} end
    local db = profile.raidframes
    if not db._blizzModeV1 then
        db._blizzModeV1 = true
        db.enabled = false
        db.hideBlizzard = false
    end
    if not db._auraFilterV3 then
        db._auraFilterV3 = true
        db.showDispellableOnly = true
        db.showBuffs = false
        db.showAllBuffs = false
    end
end

function RF:OnEnable()
    self.active = true
    for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }) do
        self:RegisterEventSafe(event, "OnRoster")
    end
    self:RegisterEventSafe("PLAYER_TARGET_CHANGED", "OnTarget")
    for _, event in ipairs({ "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "ROLE_CHANGED_INFORM", "PLAYER_ROLES_ASSIGNED",
                             "INCOMING_RESURRECT_CHANGED", "INCOMING_SUMMON_CHANGED" }) do
        self:RegisterEventSafe(event, "OnIndicatorsChanged")
    end
    self:RegisterEventSafe("READY_CHECK", "OnReadyCheck")
    self:RegisterEventSafe("READY_CHECK_CONFIRM", "OnReadyCheckConfirm")
    self:RegisterEventSafe("READY_CHECK_FINISHED", "OnReadyCheckFinished")
    self:Reconcile()
end

function RF:OnDisable()
    self.active = false
    self:Reconcile()
end

-- Profile change / login.
function RF:OnUpdate()
    self:ApplySettings()
end

-- Called by the config widgets.
function RF:ApplySettings()
    local wasLive = self.live
    self:Sync()
    if not (wasLive and self.live) then return end
    Util.AfterCombat("RaidFrames.settings", function()
        if not RF.live then return end
        if RF:GetSetting("showPets") then RF:EnsurePets() end
        for _, list in ipairs({ RF.partyFrames, RF.raidFrames, RF.petFrames }) do
            for _, frame in ipairs(list) do RF:LayoutUnitFrame(frame) end
        end
        RF:ApplyBlizzardVisibility()
        RF:UpdateVisibility()
    end)
end
