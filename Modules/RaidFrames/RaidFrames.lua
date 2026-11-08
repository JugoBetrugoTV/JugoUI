-- JugoUI Raid Frames
-- Cell-inspired Party & Raid frames with click-casting, indicators, and full customization

local ADDON_NAME, JugoUI = ...
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras

local RaidFrames = {}
JugoUI.RaidFrames = RaidFrames

local Util = JugoUI.Util

-- Storage
RaidFrames.partyFrames = {}
RaidFrames.raidFrames = {}
RaidFrames.petFrames = {}
RaidFrames.header = nil
RaidFrames.enabled = false
RaidFrames.controlPanel = nil

-- Constants
local MAX_PARTY_MEMBERS = 4
local MAX_RAID_MEMBERS = 40
local GROUPS = 8

-- Role icons
local ROLE_ICONS = {
    TANK = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES",
    HEALER = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES",
    DAMAGER = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES",
}

local ROLE_COORDS = {
    TANK = {0, 0.296875, 0.296875, 0.59375},
    HEALER = {0.296875, 0.59375, 0, 0.296875},
    DAMAGER = {0.296875, 0.59375, 0.296875, 0.59375},
}

-- Health text display modes
local HEALTH_TEXT_MODES = {
    "NONE",           -- No display
    "HEALTH",         -- Current health
    "PERCENT",        -- Percentage
    "DEFICIT",        -- Missing health
    "BOTH",           -- Current / Max
}

-- Difficulty IDs (dungeon/raid settings)
-- Difficulty options (like Blizzard UI right-click menu)
local DIFFICULTY_INFO = {
    {id = 1, name = "Normal"},
    {id = 2, name = "Heroic"},
    {id = 23, name = "Mythic"},
}

-- Ping restriction options
local PING_RESTRICTIONS = {
    {value = 0, name = "None"},
    {value = 1, name = "Leader"},
    {value = 2, name = "Assistants"},
    {value = 3, name = "Tanks/Healers"},
}

-- Default settings (all WoW options included)
local defaults = {
    enabled = true,
    hideBlizzard = true,
    -- Layout
    frameWidth = 72,
    frameHeight = 46,
    spacing = 2,
    groupSpacing = 8,
    growthDirection = "DOWN", -- DOWN, UP, LEFT, RIGHT
    groupDirection = "RIGHT", -- LEFT, RIGHT, UP, DOWN
    -- Appearance
    texture = "Interface\\Buttons\\WHITE8X8",
    powerBarHeight = 4,
    nameSize = 11,
    healthSize = 10,
    -- WoW Interface Options
    showIncomingHeals = true,       -- Show incoming heals
    showPowerBar = true,            -- Show power bar
    healerPowerBarOnly = false,     -- Healer power bar only
    showThreat = true,              -- Show threat
    classColorHealth = true,        -- Show class colors
    showPets = false,               -- Show pets
    showMainTankAssist = true,      -- Show main tank/assist
    showDebuffs = true,             -- Show debuffs
    showDispellableOnly = true,     -- Blizzard-like: only dispellable (+ boss) debuffs
    showCC = true,                  -- Big centered crowd-control icon (PvP)
    ccSize = 26,                    -- Size of the CC overlay icon
    healthTextMode = "PERCENT",     -- Health text mode
    showHealthText = true,          -- Show HP text (toggleable)
    showName = true,
    showAggro = true,
    -- Role & Indicators
    showRoleIcon = true,
    showLeaderIcon = true,
    showReadyCheck = true,
    showRaidTarget = true,
    showTargetHighlight = true,     -- Highlight current target
    -- Auras
    showBuffs = false,              -- Blizzard-like: no buffs on raid frames
    showAllBuffs = false,           -- Show ALL buffs (toggle)
    showImportantBuffsOnly = true,  -- Only show important buffs/cooldowns
    maxBuffs = 4,
    maxDebuffs = 3,
    buffSize = 18,
    debuffSize = 18,
    -- Cooldowns
    showCooldowns = true,           -- Show important cooldowns on frames
    showPartyCooldowns = true,      -- Show party member cooldowns (party only)
    partyCDSize = 18,               -- size of party-cooldown icons
    partyCDMax = 10,                -- only show for groups up to this size
    -- Range & Alpha
    rangeCheck = true,
    rangeAlpha = 0.4,
    -- Groups
    showParty = true,
    showRaid = true,
    showSolo = false,
    groupFilter = {true, true, true, true, true, true, true, true},
    -- Sorting
    sortBy = "GROUP", -- GROUP, NAME, ROLE
    -- Click casting (basic)
    enableClickCast = true,
    -- Control Panel
    showControlPanel = true,
    controlPanelCollapsed = false,
    controlPanelYOffset = 0,        -- Vertical offset for panel
}

-- Important buffs/cooldowns to track (SpellID based)
local IMPORTANT_BUFFS = {
    -- External Defensives
    [33206] = true,     -- Pain Suppression
    [47788] = true,     -- Guardian Spirit
    [102342] = true,    -- Ironbark
    [6940] = true,      -- Blessing of Sacrifice
    [1022] = true,      -- Blessing of Protection
    [204018] = true,    -- Blessing of Spellwarding
    [116849] = true,    -- Life Cocoon
    [357170] = true,    -- Time Dilation (Evoker)

    -- Raid Cooldowns (active buffs)
    [97463] = true,     -- Rallying Cry
    [98008] = true,     -- Spirit Link Totem
    [64843] = true,     -- Divine Hymn
    [740] = true,       -- Tranquility
    [115310] = true,    -- Revival
    [62618] = true,     -- Power Word: Barrier
    [31821] = true,     -- Aura Mastery
    [196718] = true,    -- Darkness
    [51052] = true,     -- Anti-Magic Zone
    [374227] = true,    -- Zephyr (Evoker)
    [363534] = true,    -- Rewind (Evoker)

    -- Personal Defensives (important to see)
    [642] = true,       -- Divine Shield
    [45438] = true,     -- Ice Block
    [186265] = true,    -- Aspect of the Turtle
    [104773] = true,    -- Unending Resolve
    [48707] = true,     -- Anti-Magic Shell
    [48792] = true,     -- Icebound Fortitude
    [871] = true,       -- Shield Wall
    [184364] = true,    -- Enraged Regeneration
    [122470] = true,    -- Touch of Karma
    [122783] = true,    -- Diffuse Magic
    [125174] = true,    -- Zen Meditation
    [22812] = true,     -- Barkskin
    [61336] = true,     -- Survival Instincts
    [5277] = true,      -- Evasion
    [31224] = true,     -- Cloak of Shadows
    [1856] = true,      -- Vanish
    [47585] = true,     -- Dispersion
    [363916] = true,    -- Obsidian Scales (Evoker)

    -- Immunities
    [196555] = true,    -- Netherwalk
    [212800] = true,    -- Blur

    -- Healing Buffs
    [194384] = true,    -- Atonement
    [774] = true,       -- Rejuvenation
    [8936] = true,      -- Regrowth
    [33763] = true,     -- Lifebloom
    [48438] = true,     -- Wild Growth
    [139] = true,       -- Renew
    [17] = true,        -- Power Word: Shield
    [41635] = true,     -- Prayer of Mending
    [61295] = true,     -- Riptide
    [119611] = true,    -- Renewing Mist
    [124682] = true,    -- Enveloping Mist
    [325209] = true,    -- Essence Font HoT
    [366155] = true,    -- Reversion (Evoker)
    [355941] = true,    -- Dream Breath HoT

    -- Battle Rez related
    [20707] = true,     -- Soulstone (buff)
    [95750] = true,     -- Soulstone Resurrection

    -- Utility
    [1044] = true,      -- Blessing of Freedom
    [10060] = true,     -- Power Infusion
}

-- Dispellable debuff types per class
local DISPEL_TYPES = {
    PRIEST = {Magic = true, Disease = true},
    PALADIN = {Magic = true, Poison = true, Disease = true},
    SHAMAN = {Magic = true, Poison = true, Curse = true},
    DRUID = {Magic = true, Poison = true, Curse = true},
    MONK = {Magic = true, Poison = true, Disease = true},
    MAGE = {Curse = true},
    EVOKER = {Magic = true, Poison = true},
}

-- Get theme color
local function GetThemeColor()
    return JugoUI.Util.GetThemeColor()
end

-- Format health value
local function FormatHealth(current, max)
    -- A secret value can't be abbreviated (no arithmetic / tostring);
    -- concatenation yields a secret string that SetText still accepts.
    if Util.IsSecret(current) then
        return "" .. current
    end
    if current >= 1000000 then
        return string.format("%.1fM", current / 1000000)
    elseif current >= 1000 then
        return string.format("%.1fK", current / 1000)
    end
    return tostring(current)
end

-- Get class color
local function GetClassColor(class)
    if class and JugoUI.Util.ClassColorTable(class) then
        local c = JugoUI.Util.ClassColorTable(class)
        return c.r, c.g, c.b
    end
    return 0.5, 0.5, 0.5
end

-- Get power color
local function GetPowerColor(powerType)
    local info = PowerBarColor[powerType]
    if info then
        return info.r or 0.5, info.g or 0.5, info.b or 0.5
    end
    return 0.5, 0.5, 0.5
end

-- Check if unit is in range. Prefers LibRangeCheck-3.0 (accurate, spell-based,
-- ~40yd friendly) and falls back to UnitInRange.
local RC = LibStub and LibStub("LibRangeCheck-3.0", true)
local rcFriendChecker
local function IsInRange(unit)
    if not UnitExists(unit) then return false end
    if UnitIsUnit(unit, "player") then return true end

    if RC then
        if rcFriendChecker == nil then
            local ok, c = pcall(function() return RC:GetFriendChecker(40) end)
            rcFriendChecker = (ok and c) or false
        end
        if rcFriendChecker then
            local ok, within = pcall(rcFriendChecker, unit)
            if ok and within ~= nil and not Util.IsSecret(within) then
                return within and true or false
            end
        end
    end

    local inRange, checkedRange = UnitInRange(unit)
    -- In arena/M+ these come back as secret booleans which can't be tested;
    -- assume in-range (full alpha) rather than erroring.
    if Util.IsSecret(checkedRange) or Util.IsSecret(inRange) then
        return true
    end
    if checkedRange then
        return inRange
    end

    return true
end

-- Check if player can dispel a debuff type
local function CanDispel(debuffType)
    if not debuffType then return false end
    local _, class = UnitClass("player")
    local dispels = DISPEL_TYPES[class]
    return dispels and dispels[debuffType]
end

-- One aura icon (buff or debuff). Shared by frame creation and the live
-- settings update so the two can never drift apart.
local function CreateAuraIcon(container, size)
    local a = CreateFrame("Frame", nil, container, "BackdropTemplate")
    a:SetSize(size, size)
    a:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    a:SetBackdropColor(0, 0, 0, 0.5)
    a:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    a:Hide()
    a:EnableMouse(true)

    local icon = a:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    a.icon = icon

    local count = a:CreateFontString(nil, "OVERLAY")
    count:SetFont("Fonts\\FRIZQT__.TTF", 8, "OUTLINE")
    count:SetPoint("BOTTOMRIGHT", 2, -2)
    a.count = count

    local duration = a:CreateFontString(nil, "OVERLAY")
    duration:SetFont("Fonts\\FRIZQT__.TTF", 8, "OUTLINE")
    duration:SetPoint("TOP", 0, -1)
    a.duration = duration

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

-- Check if unit is a healer
local function IsHealer(unit)
    local role = UnitGroupRolesAssigned(unit)
    return role == "HEALER"
end

-- Initialize module
function RaidFrames:Initialize()
    if self.initialized then return end

    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end

    self.initialized = true

    -- Setup database
    if not JugoUI.db.profile.raidframes then
        JugoUI.db.profile.raidframes = {}
    end

    local db = JugoUI.db.profile.raidframes
    for k, v in pairs(defaults) do
        if db[k] == nil then
            db[k] = v
        end
    end

    self.db = db

    -- One-time switch to Blizzard raid frames (user request): Blizzard's 12.0
    -- compact frames have the full buff/debuff/dispel display built in, so the
    -- custom frames are disabled and Blizzard's stay visible. Re-enable the
    -- custom ones any time via Settings -> Raid Frames -> "Enable Raid Frames".
    if not db._blizzModeV1 then
        db._blizzModeV1 = true
        db.enabled = false
        db.hideBlizzard = false
    end

    -- One-time switch to a minimal, Blizzard-like aura set (user request): show
    -- ONLY dispellable ("bannbare") debuffs and NO buffs at all.
    if not db._auraFilterV3 then
        db._auraFilterV3 = true
        db.showDispellableOnly = true
        db.showBuffs = false
        db.showAllBuffs = false
    end

    if not self.db.enabled then return end

    self.enabled = true

    -- Control panel removed (per user request) -- raid frames work without it.

    -- Create anchor frame
    self:CreateAnchor()

    -- Create frames (must be done before any taint-introducing operations)
    self:CreateAllFrames()

    -- Register events
    self:RegisterEvents()

    -- Hide Blizzard frames AFTER secure frame creation and in separate context
    -- to prevent taint from spreading to our secure frames
    if self.db.hideBlizzard then
        C_Timer.After(0, function()
            self:HideBlizzardFrames()
        end)
    end

    -- Initial update
    C_Timer.After(0.5, function()
        self:UpdateVisibility()
        self:UpdateAllFrames()
    end)
end

-- Hide Blizzard raid/party frames
function RaidFrames:HideBlizzardFrames()
    -- Use SetAlpha and ClearAllPoints instead of Hide() to avoid taint
    -- This approach is safer as Hide() triggers protected HideBase() in EditMode

    local function SafeHideFrame(frame)
        if not frame then return end
        -- Due to EditMode, almost all frame methods are protected on Blizzard raid frames
        -- Only SetAlpha(0) is safe - don't use pcall as it can spread taint
        if frame.SetAlpha then
            frame:SetAlpha(0)
        end
    end

    -- Hide Compact Raid Frames using safe method
    if CompactRaidFrameContainer then
        SafeHideFrame(CompactRaidFrameContainer)
    end

    if CompactRaidFrameManager then
        SafeHideFrame(CompactRaidFrameManager)
    end

    -- Hide Party Frames
    if PartyFrame then
        SafeHideFrame(PartyFrame)
    end

    -- Alternative: hook to keep them hidden
    if CompactRaidFrameManager and not self.hookedManager then
        self.hookedManager = true
        hooksecurefunc("CompactRaidFrameManager_UpdateShown", function(frame)
            if RaidFrames.enabled and RaidFrames.db and RaidFrames.db.hideBlizzard then
                SafeHideFrame(frame or CompactRaidFrameManager)
            end
        end)
    end
end

-- Create Control Panel (left side of screen) - Redesigned like Blizzard Raid Manager
function RaidFrames:CreateControlPanel()
    local tr, tg, tb = GetThemeColor()
    local db = self.db

    -- Collapse/Expand button - ALWAYS visible on screen edge (parented to UIParent)
    local collapseBtn = CreateFrame("Button", "JugoUI_RaidPanelToggle", UIParent, "BackdropTemplate")
    collapseBtn:SetSize(14, 80)
    collapseBtn:SetPoint("LEFT", UIParent, "LEFT", 0, db.controlPanelYOffset or 0)
    collapseBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    collapseBtn:SetBackdropColor(0.08, 0.08, 0.12, 0.95)
    collapseBtn:SetBackdropBorderColor(tr, tg, tb, 0.8)
    collapseBtn:SetFrameStrata("HIGH")
    collapseBtn:SetMovable(true)
    collapseBtn:EnableMouse(true)
    collapseBtn:SetClampedToScreen(true)

    local collapseArrow = collapseBtn:CreateFontString(nil, "OVERLAY")
    collapseArrow:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    collapseArrow:SetPoint("CENTER")
    collapseArrow:SetText(">")
    collapseBtn.arrow = collapseArrow

    -- Make collapse button draggable vertically
    collapseBtn:RegisterForDrag("LeftButton")
    collapseBtn:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    collapseBtn:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- Only allow vertical movement, reset X position
        local _, y = self:GetCenter()
        local screenHeight = UIParent:GetHeight()
        local yOffset = y - (screenHeight / 2)
        self:ClearAllPoints()
        self:SetPoint("LEFT", UIParent, "LEFT", 0, yOffset)
        if db then db.controlPanelYOffset = yOffset end
        -- Also move the panel
        if RaidFrames.controlPanel then
            RaidFrames.controlPanel:ClearAllPoints()
            RaidFrames.controlPanel:SetPoint("LEFT", self, "RIGHT", 0, 0)
        end
    end)

    -- Main panel container (wider for better icon display)
    local panel = CreateFrame("Frame", "JugoUI_RaidControlPanel", UIParent, "BackdropTemplate")
    panel:SetSize(220, 340)
    panel:SetPoint("LEFT", collapseBtn, "RIGHT", 0, 0)
    panel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    panel:SetBackdropColor(0.06, 0.06, 0.1, 0.97)
    panel:SetBackdropBorderColor(tr, tg, tb, 0.8)
    panel:SetFrameStrata("HIGH")
    panel:Hide()
    panel.collapsed = true

    -- Title bar
    local titleBar = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    titleBar:SetSize(218, 24)
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8"})
    titleBar:SetBackdropColor(0.1, 0.1, 0.15, 1)

    local titleText = titleBar:CreateFontString(nil, "OVERLAY")
    titleText:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    titleText:SetPoint("LEFT", 8, 0)
    titleText:SetText("Group")

    -- Member count display
    local memberCount = titleBar:CreateFontString(nil, "OVERLAY")
    memberCount:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    memberCount:SetPoint("RIGHT", -8, 0)
    memberCount:SetText("1/1")
    panel.memberCount = memberCount

    -- Settings button (gear icon)
    local settingsBtn = CreateFrame("Button", nil, titleBar, "BackdropTemplate")
    settingsBtn:SetSize(18, 18)
    settingsBtn:SetPoint("RIGHT", memberCount, "LEFT", -5, 0)
    local settingsIcon = settingsBtn:CreateTexture(nil, "ARTWORK")
    settingsIcon:SetAllPoints()
    settingsIcon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    settingsBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Settings", 1, 1, 1)
        GameTooltip:Show()
    end)
    settingsBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    settingsBtn:SetScript("OnClick", function()
        -- TODO: Open settings panel
        print("|cff00ff00JugoUI:|r Settings panel coming soon!")
    end)

    -- Tab container
    local tabContainer = CreateFrame("Frame", nil, panel)
    tabContainer:SetSize(218, 24)
    tabContainer:SetPoint("TOP", titleBar, "BOTTOM", 0, 0)

    -- Create tab buttons
    local function CreateTab(parent, text, index, total)
        local tab = CreateFrame("Button", nil, parent, "BackdropTemplate")
        local tabWidth = 218 / total
        tab:SetSize(tabWidth, 22)
        tab:SetPoint("LEFT", parent, "LEFT", (index - 1) * tabWidth, 0)
        tab:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        tab:SetBackdropColor(0.08, 0.08, 0.12, 1)
        tab:SetBackdropBorderColor(0.2, 0.2, 0.25, 1)

        local tabText = tab:CreateFontString(nil, "OVERLAY")
        tabText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
        tabText:SetPoint("CENTER")
        tabText:SetText(text)
        tab.text = tabText

        tab.SetActive = function(self, active)
            if active then
                self:SetBackdropColor(0.15, 0.15, 0.2, 1)
                self:SetBackdropBorderColor(tr, tg, tb, 1)
            else
                self:SetBackdropColor(0.08, 0.08, 0.12, 1)
                self:SetBackdropBorderColor(0.2, 0.2, 0.25, 1)
            end
        end

        return tab
    end

    local unitTab = CreateTab(tabContainer, "Unit", 1, 2)
    local floorTab = CreateTab(tabContainer, "Floor", 2, 2)
    panel.unitTab = unitTab
    panel.floorTab = floorTab

    -- Content containers
    local unitContent = CreateFrame("Frame", nil, panel)
    unitContent:SetSize(216, 260)
    unitContent:SetPoint("TOP", tabContainer, "BOTTOM", 0, -4)
    panel.unitContent = unitContent

    local floorContent = CreateFrame("Frame", nil, panel)
    floorContent:SetSize(216, 260)
    floorContent:SetPoint("TOP", tabContainer, "BOTTOM", 0, -4)
    floorContent:Hide()
    panel.floorContent = floorContent

    -- Tab switching
    unitTab:SetScript("OnClick", function()
        unitTab:SetActive(true)
        floorTab:SetActive(false)
        unitContent:Show()
        floorContent:Hide()
    end)
    floorTab:SetScript("OnClick", function()
        unitTab:SetActive(false)
        floorTab:SetActive(true)
        unitContent:Hide()
        floorContent:Show()
    end)
    unitTab:SetActive(true)

    -- ========== UNIT TAB CONTENT ==========
    -- Raid Target Markers (row of 8 colored markers)
    local markerRow = CreateFrame("Frame", nil, unitContent)
    markerRow:SetSize(216, 26)
    markerRow:SetPoint("TOP", 0, 0)

    local MARKER_COORDS = {
        {0, 0.25, 0, 0.25},      -- Star (yellow)
        {0.25, 0.5, 0, 0.25},    -- Circle (orange)
        {0.5, 0.75, 0, 0.25},    -- Diamond (purple)
        {0.75, 1, 0, 0.25},      -- Triangle (green)
        {0, 0.25, 0.25, 0.5},    -- Moon (silver)
        {0.25, 0.5, 0.25, 0.5},  -- Square (blue)
        {0.5, 0.75, 0.25, 0.5},  -- Cross (red)
        {0.75, 1, 0.25, 0.5},    -- Skull (white)
    }

    for i = 1, 8 do
        local markerBtn = CreateFrame("Button", nil, markerRow)
        markerBtn:SetSize(22, 22)
        markerBtn:SetPoint("LEFT", markerRow, "LEFT", (i - 1) * 24 + 4, 0)

        local icon = markerBtn:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
        icon:SetTexCoord(unpack(MARKER_COORDS[i]))
        markerBtn.icon = icon

        markerBtn:SetScript("OnClick", function()
            if UnitExists("target") then
                SetRaidTarget("target", i)
            end
        end)
        markerBtn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Set Raid Target " .. i, 1, 1, 1)
            GameTooltip:Show()
        end)
        markerBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end

    -- Clear marker button
    local clearMarkerBtn = CreateFrame("Button", nil, markerRow, "BackdropTemplate")
    clearMarkerBtn:SetSize(20, 20)
    clearMarkerBtn:SetPoint("RIGHT", markerRow, "RIGHT", -2, 0)
    clearMarkerBtn:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    clearMarkerBtn:SetBackdropColor(0.3, 0.1, 0.1, 1)
    clearMarkerBtn:SetBackdropBorderColor(0.5, 0.2, 0.2, 1)
    local clearText = clearMarkerBtn:CreateFontString(nil, "OVERLAY")
    clearText:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    clearText:SetPoint("CENTER")
    clearText:SetText("X")
    clearText:SetTextColor(1, 0.3, 0.3)
    clearMarkerBtn:SetScript("OnClick", function()
        if UnitExists("target") then
            SetRaidTarget("target", 0)
        end
    end)
    clearMarkerBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Clear Raid Target", 1, 1, 1)
        GameTooltip:Show()
    end)
    clearMarkerBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Action buttons row 1 (Ready Check, Role Check, Pull Timer, Countdown)
    local function CreateActionButton(parent, x, y, icon, tooltip, onClick, texCoord)
        local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
        btn:SetSize(38, 38)
        btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        btn:SetBackdropColor(0.1, 0.1, 0.15, 1)
        btn:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)

        local iconTex = btn:CreateTexture(nil, "ARTWORK")
        iconTex:SetSize(28, 28)
        iconTex:SetPoint("CENTER")
        iconTex:SetTexture(icon)
        if texCoord then
            iconTex:SetTexCoord(unpack(texCoord))
        end
        btn.icon = iconTex

        btn:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(tr, tg, tb, 1)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tooltip, 1, 1, 1)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
            GameTooltip:Hide()
        end)
        btn:SetScript("OnClick", onClick)

        return btn
    end

    -- Ready Check
    local readyCheckBtn = CreateActionButton(unitContent, 8, -30, "Interface\\RaidFrame\\ReadyCheck-Ready", "Ready Check", function()
        if IsInRaid() or IsInGroup() then
            if UnitIsGroupLeader("player") or UnitIsGroupAssistant("player") then
                DoReadyCheck()
            else
                print("|cff00ff00JugoUI:|r You must be group leader or assistant.")
            end
        else
            print("|cff00ff00JugoUI:|r You are not in a group.")
        end
    end)

    -- Role Check
    local roleCheckBtn = CreateActionButton(unitContent, 56, -30, "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES", "Role Check", function()
        if IsInRaid() or IsInGroup() then
            if UnitIsGroupLeader("player") or UnitIsGroupAssistant("player") then
                -- Use C_PartyInfo API for modern WoW
                if C_PartyInfo and C_PartyInfo.InitiateRolePoll then
                    C_PartyInfo.InitiateRolePoll()
                elseif InitiateRolePoll then
                    InitiateRolePoll()
                end
            else
                print("|cff00ff00JugoUI:|r You must be group leader or assistant.")
            end
        else
            print("|cff00ff00JugoUI:|r You are not in a group.")
        end
    end, {0.296875, 0.59375, 0, 0.296875})

    -- Pull Timer (using Blizzard countdown API)
    local pullBtn = CreateActionButton(unitContent, 104, -30, "Interface\\Icons\\Ability_Warrior_Charge", "Pull Timer", function()
        if IsInRaid() or IsInGroup() then
            -- Use Blizzard's countdown system
            C_PartyInfo.DoCountdown(10)
        else
            print("|cff00ff00JugoUI:|r You are not in a group.")
        end
    end)

    -- Convert to Raid
    local convertBtn = CreateActionButton(unitContent, 152, -30, "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", "Convert to Raid", function()
        if IsInGroup() and not IsInRaid() then
            if UnitIsGroupLeader("player") then
                C_PartyInfo.ConvertToRaid()
            else
                print("|cff00ff00JugoUI:|r You must be group leader.")
            end
        elseif IsInRaid() then
            print("|cff00ff00JugoUI:|r Already in a raid.")
        end
    end)

    -- Row 2 buttons
    -- Unlock/Lock Frames
    local unlockBtn = CreateActionButton(unitContent, 8, -72, "Interface\\Icons\\INV_Misc_Key_04", "Lock/Unlock Frames", function()
        RaidFrames:ToggleAnchor()
        if RaidFrames.anchor and RaidFrames.anchor:IsShown() then
            unlockBtn:SetBackdropColor(0.2, 0.5, 0.2, 1)
        else
            unlockBtn:SetBackdropColor(0.1, 0.1, 0.15, 1)
        end
    end)

    -- Toggle Blizzard Frames
    local blizzBtn = CreateActionButton(unitContent, 56, -72, "Interface\\Icons\\Spell_ChargeNegative", "Toggle Blizzard Frames", function()
        if db then
            db.hideBlizzard = not db.hideBlizzard
            if db.hideBlizzard then
                RaidFrames:HideBlizzardFrames()
                blizzBtn:SetBackdropColor(0.5, 0.2, 0.2, 1)
                print("|cff00ff00JugoUI:|r Blizzard Raid Frames hidden.")
            else
                print("|cff00ff00JugoUI:|r /reload to show Blizzard Frames.")
                blizzBtn:SetBackdropColor(0.1, 0.1, 0.15, 1)
            end
        end
    end)
    if db and db.hideBlizzard then
        blizzBtn:SetBackdropColor(0.5, 0.2, 0.2, 1)
    end

    -- Difficulty Dropdown
    local diffLabel = unitContent:CreateFontString(nil, "OVERLAY")
    diffLabel:SetFont("Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
    diffLabel:SetPoint("TOPLEFT", 6, -115)
    diffLabel:SetText("Difficulty:")
    diffLabel:SetTextColor(0.8, 0.8, 0.8)

    local diffDropdown = CreateFrame("Frame", "JugoUI_DifficultyDropdown", unitContent, "UIDropDownMenuTemplate")
    diffDropdown:SetPoint("TOPLEFT", -8, -125)
    UIDropDownMenu_SetWidth(diffDropdown, 180)
    UIDropDownMenu_SetText(diffDropdown, "Select Difficulty")
    UIDropDownMenu_Initialize(diffDropdown, function(self, level)
        for _, diff in ipairs(DIFFICULTY_INFO) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = diff.name
            info.notCheckable = true
            info.func = function()
                -- Set both dungeon and raid difficulty
                SetDungeonDifficultyID(diff.id)
                if diff.id == 1 then
                    SetRaidDifficultyID(14) -- Normal Raid
                elseif diff.id == 2 then
                    SetRaidDifficultyID(15) -- Heroic Raid
                elseif diff.id == 23 then
                    SetRaidDifficultyID(16) -- Mythic Raid
                end
                UIDropDownMenu_SetText(diffDropdown, diff.name)
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    -- Ping Restriction Dropdown
    local pingLabel = unitContent:CreateFontString(nil, "OVERLAY")
    pingLabel:SetFont("Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
    pingLabel:SetPoint("TOPLEFT", 6, -155)
    pingLabel:SetText("Restrict Pings to:")
    pingLabel:SetTextColor(0.8, 0.8, 0.8)

    local pingDropdown = CreateFrame("Frame", "JugoUI_PingDropdown", unitContent, "UIDropDownMenuTemplate")
    pingDropdown:SetPoint("TOPLEFT", -8, -165)
    UIDropDownMenu_SetWidth(pingDropdown, 180)
    UIDropDownMenu_SetText(pingDropdown, "None")
    UIDropDownMenu_Initialize(pingDropdown, function(self, level)
        for _, ping in ipairs(PING_RESTRICTIONS) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = ping.name
            info.notCheckable = true
            info.func = function()
                -- Note: SetPingRestriction may not exist in all WoW versions
                if C_PartyInfo and C_PartyInfo.SetRestrictPings then
                    C_PartyInfo.SetRestrictPings(ping.value)
                end
                UIDropDownMenu_SetText(pingDropdown, ping.name)
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    -- Leave Group button
    local leaveGroupBtn = CreateFrame("Button", nil, unitContent, "BackdropTemplate")
    leaveGroupBtn:SetSize(200, 22)
    leaveGroupBtn:SetPoint("TOPLEFT", 8, -200)
    leaveGroupBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    leaveGroupBtn:SetBackdropColor(0.4, 0.15, 0.15, 1)
    leaveGroupBtn:SetBackdropBorderColor(0.6, 0.2, 0.2, 1)
    local leaveGroupText = leaveGroupBtn:CreateFontString(nil, "OVERLAY")
    leaveGroupText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    leaveGroupText:SetPoint("CENTER")
    leaveGroupText:SetText("Leave Group")
    leaveGroupText:SetTextColor(1, 0.8, 0.8)
    leaveGroupBtn:SetScript("OnClick", function()
        if IsInGroup() then
            C_PartyInfo.LeaveParty()
        end
    end)
    leaveGroupBtn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1, 0.3, 0.3, 1)
    end)
    leaveGroupBtn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.6, 0.2, 0.2, 1)
    end)

    -- Leave Instance Group button
    local leaveInstanceBtn = CreateFrame("Button", nil, unitContent, "BackdropTemplate")
    leaveInstanceBtn:SetSize(200, 22)
    leaveInstanceBtn:SetPoint("TOPLEFT", 8, -226)
    leaveInstanceBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    leaveInstanceBtn:SetBackdropColor(0.4, 0.25, 0.15, 1)
    leaveInstanceBtn:SetBackdropBorderColor(0.6, 0.35, 0.2, 1)
    local leaveInstanceText = leaveInstanceBtn:CreateFontString(nil, "OVERLAY")
    leaveInstanceText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    leaveInstanceText:SetPoint("CENTER")
    leaveInstanceText:SetText("Leave Instance Group")
    leaveInstanceText:SetTextColor(1, 0.9, 0.8)
    leaveInstanceBtn:SetScript("OnClick", function()
        if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
            C_PartyInfo.LeaveParty(LE_PARTY_CATEGORY_INSTANCE)
        elseif C_PartyInfo.ConfirmLeaveParty then
            C_PartyInfo.ConfirmLeaveParty()
        else
            -- Fallback
            StaticPopup_Show("CONFIRM_LEAVE_INSTANCE_PARTY")
        end
    end)
    leaveInstanceBtn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1, 0.5, 0.3, 1)
    end)
    leaveInstanceBtn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.6, 0.35, 0.2, 1)
    end)

    -- ========== FLOOR TAB CONTENT (World/Floor Markers) ==========
    local floorMarkerLabel = floorContent:CreateFontString(nil, "OVERLAY")
    floorMarkerLabel:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    floorMarkerLabel:SetPoint("TOP", 0, -5)
    floorMarkerLabel:SetText("World Markers")

    local FLOOR_MARKER_COLORS = {
        {1, 1, 0},      -- Yellow (Star)
        {1, 0.5, 0},    -- Orange (Circle)
        {0.8, 0, 0.8},  -- Purple (Diamond)
        {0, 1, 0},      -- Green (Triangle)
        {0.7, 0.7, 0.7},-- Silver (Moon)
        {0, 0.5, 1},    -- Blue (Square)
        {1, 0, 0},      -- Red (Cross)
        {1, 1, 1},      -- White (Skull)
    }

    -- Create floor marker buttons in 2 rows of 4
    for i = 1, 8 do
        local row = math.ceil(i / 4)
        local col = ((i - 1) % 4) + 1

        local floorBtn = CreateFrame("Button", nil, floorContent, "BackdropTemplate")
        floorBtn:SetSize(48, 48)
        floorBtn:SetPoint("TOPLEFT", floorContent, "TOPLEFT", (col - 1) * 52 + 6, -20 - (row - 1) * 54)
        floorBtn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        local c = FLOOR_MARKER_COLORS[i]
        floorBtn:SetBackdropColor(c[1] * 0.3, c[2] * 0.3, c[3] * 0.3, 1)
        floorBtn:SetBackdropBorderColor(c[1], c[2], c[3], 1)

        local floorIcon = floorBtn:CreateTexture(nil, "ARTWORK")
        floorIcon:SetSize(36, 36)
        floorIcon:SetPoint("CENTER")
        floorIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
        floorIcon:SetTexCoord(unpack(MARKER_COORDS[i]))

        floorBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        -- Use Blizzard's world marker cursor system
        floorBtn:SetScript("OnClick", function(self, button)
            if InCombatLockdown() then
                print("|cff00ff00JugoUI:|r Cannot place markers in combat.")
                return
            end

            if button == "RightButton" then
                -- Clear this marker
                ClearRaidMarker(i)
            else
                -- Set cursor to world marker placement mode
                -- After clicking this, click on the ground to place
                if SetRaidTargetCursor then
                    -- Use the world marker cursor (indices 1-8)
                    SetRaidTargetCursor(i, true) -- true = world marker, not unit marker
                elseif _G["CompactRaidFrameManager"] then
                    -- Fallback: click Blizzard's button
                    local blizzBtn = _G["CompactRaidFrameManagerDisplayFrameRaidMarkersWorldMarker" .. i]
                    if blizzBtn then
                        blizzBtn:Click()
                    else
                        -- Ultimate fallback: use PlaceRaidMarker at player position
                        PlaceRaidMarker(i)
                    end
                else
                    PlaceRaidMarker(i)
                end
            end
        end)

        floorBtn:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(1, 1, 1, 1)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("World Marker " .. i, 1, 1, 1)
            GameTooltip:AddLine("Left-Click: Place marker", 0.7, 0.7, 0.7)
            GameTooltip:AddLine("Right-Click: Clear marker", 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        floorBtn:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(c[1], c[2], c[3], 1)
            GameTooltip:Hide()
        end)
    end

    -- Clear All Floor Markers button
    local clearAllFloorBtn = CreateFrame("Button", nil, floorContent, "BackdropTemplate")
    clearAllFloorBtn:SetSize(200, 26)
    clearAllFloorBtn:SetPoint("TOP", 0, -135)
    clearAllFloorBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    clearAllFloorBtn:SetBackdropColor(0.3, 0.1, 0.1, 1)
    clearAllFloorBtn:SetBackdropBorderColor(0.5, 0.2, 0.2, 1)
    local clearAllText = clearAllFloorBtn:CreateFontString(nil, "OVERLAY")
    clearAllText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    clearAllText:SetPoint("CENTER")
    clearAllText:SetText("Clear All Markers")
    clearAllText:SetTextColor(1, 0.5, 0.5)
    clearAllFloorBtn:SetScript("OnClick", function()
        if not InCombatLockdown() then
            for j = 1, 8 do
                ClearRaidMarker(j)
            end
        end
    end)
    clearAllFloorBtn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1, 0.3, 0.3, 1)
    end)
    clearAllFloorBtn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.5, 0.2, 0.2, 1)
    end)

    -- Toggle visibility
    collapseBtn:SetScript("OnClick", function()
        if panel.collapsed then
            panel:Show()
            panel.collapsed = false
            collapseArrow:SetText("<")
            if db then db.controlPanelCollapsed = false end
        else
            panel:Hide()
            panel.collapsed = true
            collapseArrow:SetText(">")
            if db then db.controlPanelCollapsed = true end
        end
    end)

    collapseBtn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(tr, tg, tb, 1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Raid Control Panel", 1, 1, 1)
        GameTooltip:AddLine("Drag to move vertically", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    collapseBtn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(tr, tg, tb, 0.8)
        GameTooltip:Hide()
    end)

    -- Apply initial collapsed state
    if not db.controlPanelCollapsed then
        panel:Show()
        panel.collapsed = false
        collapseArrow:SetText("<")
    end

    -- Update member count periodically
    local updateFrame = CreateFrame("Frame")
    updateFrame:SetScript("OnEvent", function(_, event)
        local numGroup = GetNumGroupMembers()
        local maxGroup = IsInRaid() and 40 or 5
        panel.memberCount:SetText(numGroup .. "/" .. maxGroup)
    end)
    updateFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
    updateFrame:RegisterEvent("PLAYER_ENTERING_WORLD")

    panel.collapseBtn = collapseBtn
    self.collapseBtn = collapseBtn
    self.controlPanel = panel
end

-- Create anchor frame for positioning
function RaidFrames:CreateAnchor()
    local tr, tg, tb = GetThemeColor()

    local anchor = CreateFrame("Frame", "JugoUI_RaidFramesAnchor", UIParent, "BackdropTemplate")
    anchor:SetSize(200, 30)
    anchor:SetPoint("LEFT", UIParent, "CENTER", -400, 0)
    anchor:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    anchor:SetBackdropColor(0.1, 0.1, 0.15, 0.9)
    anchor:SetBackdropBorderColor(tr, tg, tb, 1)
    anchor:SetMovable(true)
    anchor:EnableMouse(true)
    anchor:RegisterForDrag("LeftButton")
    anchor:SetClampedToScreen(true)
    anchor:Hide()

    anchor:SetScript("OnDragStart", function(self) self:StartMoving() end)
    anchor:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        if JugoUICharDB then
            JugoUICharDB.raidFramesPosition = {point = point, relPoint = relPoint, x = x, y = y}
        end
    end)

    local text = anchor:CreateFontString(nil, "OVERLAY")
    text:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    text:SetPoint("CENTER")
    text:SetText("|cff00ff00JugoUI|r Raid Frames")

    -- Load saved position
    if JugoUICharDB and JugoUICharDB.raidFramesPosition then
        local pos = JugoUICharDB.raidFramesPosition
        anchor:ClearAllPoints()
        anchor:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    end

    self.anchor = anchor

    -- Container for all unit frames
    local container = CreateFrame("Frame", "JugoUI_RaidFramesContainer", UIParent)
    container:SetAllPoints(anchor)
    self.container = container
end

-- Toggle anchor visibility
function RaidFrames:ToggleAnchor()
    if self.anchor:IsShown() then
        self.anchor:Hide()
    else
        self.anchor:Show()
    end
end

-- Unlock / Lock for the global "Unlock All" -- shows the draggable anchor.
-- Only when JugoUI raid frames are actually ENABLED; in Blizzard mode the anchor
-- would be a dead mover that moves nothing (the old buffs-mover bug pattern).
function RaidFrames:Unlock()
    local db = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.raidframes
    if not (db and db.enabled == true) then return end
    if not self.anchor then
        if self.CreateAnchor then pcall(function() self:CreateAnchor() end) end
    end
    if self.anchor then self.anchor:Show() end
end

function RaidFrames:Lock()
    if self.anchor then self.anchor:Hide() end
end

-- Create a single unit frame
function RaidFrames:CreateUnitFrame(unit, index)
    local db = self.db
    local tr, tg, tb = GetThemeColor()

    local frame = CreateFrame("Button", "JugoUI_RaidFrame" .. index, self.container, "SecureUnitButtonTemplate, BackdropTemplate")
    frame:SetSize(db.frameWidth, db.frameHeight)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(0.02, 0.02, 0.04, 0.95)
    frame:SetBackdropBorderColor(0.1, 0.1, 0.12, 1)

    frame:RegisterForClicks("AnyUp", "AnyDown")
    frame:SetAttribute("type1", "target")
    frame:SetAttribute("type2", "togglemenu")
    frame.unit = unit

    -- Click-casting via Clique (the standard the popular addon hooks into): expose
    -- the frame so Clique / any ClickCastFrames consumer can bind spells to clicks.
    -- Healers can then cast directly on the raid frames.
    if db.enableClickCast ~= false then
        ClickCastFrames = ClickCastFrames or {}
        ClickCastFrames[frame] = true
    end

    -- Health bar background
    local healthBG = frame:CreateTexture(nil, "BACKGROUND")
    healthBG:SetPoint("TOPLEFT", 1, -1)
    healthBG:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, db.showPowerBar and (db.powerBarHeight + 2) or 1)
    healthBG:SetTexture(db.texture)
    healthBG:SetVertexColor(0.1, 0.1, 0.12, 1)
    frame.healthBG = healthBG

    -- Health bar
    local health = CreateFrame("StatusBar", nil, frame)
    health:SetPoint("TOPLEFT", 1, -1)
    health:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, db.showPowerBar and (db.powerBarHeight + 2) or 1)
    health:SetStatusBarTexture(db.texture)
    health:SetStatusBarColor(0.2, 0.8, 0.2)
    health:SetMinMaxValues(0, 1)
    health:SetValue(1)
    frame.health = health

    -- Incoming heals overlay
    local incomingHeal = health:CreateTexture(nil, "ARTWORK", nil, 1)
    incomingHeal:SetTexture(db.texture)
    incomingHeal:SetVertexColor(0, 0.8, 0.3, 0.5)
    incomingHeal:SetPoint("LEFT", health:GetStatusBarTexture(), "RIGHT")
    incomingHeal:SetHeight(health:GetHeight())
    incomingHeal:Hide()
    frame.incomingHeal = incomingHeal

    -- Absorb shield overlay
    local absorbBar = health:CreateTexture(nil, "ARTWORK", nil, 2)
    absorbBar:SetTexture(db.texture)
    absorbBar:SetVertexColor(0.8, 0.8, 0, 0.6)
    absorbBar:SetPoint("LEFT", health:GetStatusBarTexture(), "RIGHT")
    absorbBar:SetHeight(health:GetHeight())
    absorbBar:Hide()
    frame.absorbBar = absorbBar

    -- Power bar (created always but shown conditionally)
    local power = CreateFrame("StatusBar", nil, frame)
    power:SetPoint("BOTTOMLEFT", 1, 1)
    power:SetPoint("BOTTOMRIGHT", -1, 1)
    power:SetHeight(db.powerBarHeight)
    power:SetStatusBarTexture(db.texture)
    power:SetStatusBarColor(0.2, 0.4, 0.8)
    power:SetMinMaxValues(0, 1)
    power:SetValue(1)
    frame.power = power

    -- Name text
    local name = health:CreateFontString(nil, "OVERLAY")
    name:SetFont("Fonts\\FRIZQT__.TTF", db.nameSize, "OUTLINE")
    name:SetPoint("TOP", health, "TOP", 0, -2)
    name:SetWidth(db.frameWidth - 20)
    name:SetHeight(db.nameSize + 2)
    name:SetJustifyH("CENTER")
    name:SetText("")
    frame.name = name

    -- Health text
    local healthText = health:CreateFontString(nil, "OVERLAY")
    healthText:SetFont("Fonts\\FRIZQT__.TTF", db.healthSize, "OUTLINE")
    healthText:SetPoint("BOTTOM", health, "BOTTOM", 0, 2)
    healthText:SetJustifyH("CENTER")
    healthText:SetText("")
    frame.healthText = healthText

    -- Role icon (bigger and more visible)
    local roleIcon = frame:CreateTexture(nil, "OVERLAY")
    roleIcon:SetSize(14, 14)
    roleIcon:SetPoint("TOPLEFT", 1, -1)
    roleIcon:Hide()
    frame.roleIcon = roleIcon

    -- Leader icon
    local leaderIcon = frame:CreateTexture(nil, "OVERLAY")
    leaderIcon:SetSize(14, 14)
    leaderIcon:SetPoint("TOPRIGHT", -1, -1)
    leaderIcon:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
    leaderIcon:Hide()
    frame.leaderIcon = leaderIcon

    -- Main Tank/Assist icon
    local tankIcon = frame:CreateTexture(nil, "OVERLAY")
    tankIcon:SetSize(12, 12)
    tankIcon:SetPoint("BOTTOMLEFT", 2, db.showPowerBar and (db.powerBarHeight + 2) or 2)
    tankIcon:SetTexture("Interface\\GroupFrame\\UI-Group-MainTankIcon")
    tankIcon:Hide()
    frame.tankIcon = tankIcon

    -- Ready check icon (big and prominent, centered on frame)
    local readyCheckFrame = CreateFrame("Frame", nil, frame)
    readyCheckFrame:SetFrameLevel(frame:GetFrameLevel() + 10)
    readyCheckFrame:SetAllPoints()
    local readyCheck = readyCheckFrame:CreateTexture(nil, "OVERLAY", nil, 7)
    readyCheck:SetSize(36, 36)
    readyCheck:SetPoint("CENTER", 0, 0)
    readyCheck:SetTexture("Interface\\RaidFrame\\ReadyCheck-Waiting")
    readyCheck:Hide()
    frame.readyCheck = readyCheck

    -- Raid target icon
    local raidTarget = frame:CreateTexture(nil, "OVERLAY")
    raidTarget:SetSize(18, 18)
    raidTarget:SetPoint("TOP", 0, 6)
    raidTarget:Hide()
    frame.raidTarget = raidTarget

    -- Target highlight border (bright white/green when this is player's target)
    local targetBorder = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    targetBorder:SetPoint("TOPLEFT", -2, 2)
    targetBorder:SetPoint("BOTTOMRIGHT", 2, -2)
    targetBorder:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
    targetBorder:SetBackdropBorderColor(1, 1, 1, 0)
    targetBorder:SetFrameLevel(frame:GetFrameLevel() + 6)
    frame.targetBorder = targetBorder

    -- Threat border (more prominent)
    local threatBorder = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    threatBorder:SetPoint("TOPLEFT", -3, 3)
    threatBorder:SetPoint("BOTTOMRIGHT", 3, -3)
    threatBorder:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 3})
    threatBorder:SetBackdropBorderColor(1, 0, 0, 0)
    threatBorder:SetFrameLevel(frame:GetFrameLevel() + 5)
    frame.threatBorder = threatBorder

    -- Aggro highlight (pulsing glow)
    local aggroHighlight = frame:CreateTexture(nil, "OVERLAY", nil, 3)
    aggroHighlight:SetAllPoints()
    aggroHighlight:SetTexture("Interface\\Buttons\\WHITE8X8")
    aggroHighlight:SetBlendMode("ADD")
    aggroHighlight:SetVertexColor(1, 0, 0, 0)
    frame.aggroHighlight = aggroHighlight

    -- Dead/Offline overlay
    local deadText = health:CreateFontString(nil, "OVERLAY")
    deadText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    deadText:SetPoint("CENTER")
    deadText:SetTextColor(1, 0.2, 0.2)
    deadText:Hide()
    frame.deadText = deadText

    -- Heal-absorb (healing blocked, e.g. Necrotic Wound): dark overlay sitting on
    -- the right end of the FILLED health (incoming heals have to eat through it).
    local healAbsorbBar = health:CreateTexture(nil, "ARTWORK", nil, 3)
    healAbsorbBar:SetTexture(db.texture)
    healAbsorbBar:SetVertexColor(0.6, 0.1, 0.65, 0.6)
    healAbsorbBar:Hide()
    frame.healAbsorbBar = healAbsorbBar

    -- Center status icon: incoming resurrection / pending summon (Blizzard-style)
    local statusIcon = frame:CreateTexture(nil, "OVERLAY", nil, 6)
    statusIcon:SetSize(22, 22)
    statusIcon:SetPoint("CENTER", 0, 0)
    statusIcon:Hide()
    frame.statusIcon = statusIcon

    -- Phase-mismatch indicator (different phase / shard / Warmode), right edge
    local phaseIcon = frame:CreateTexture(nil, "OVERLAY", nil, 6)
    phaseIcon:SetSize(16, 16)
    phaseIcon:SetPoint("RIGHT", -2, 0)
    phaseIcon:SetTexture("Interface\\TargetingFrame\\UI-PhasingIcon")
    phaseIcon:SetTexCoord(0.15625, 0.84375, 0.15625, 0.84375)
    phaseIcon:Hide()
    frame.phaseIcon = phaseIcon

    -- Dispellable debuff highlight
    local dispelHighlight = frame:CreateTexture(nil, "OVERLAY", nil, 2)
    dispelHighlight:SetAllPoints()
    dispelHighlight:SetTexture("Interface\\Buttons\\WHITE8X8")
    dispelHighlight:SetBlendMode("ADD")
    dispelHighlight:SetAlpha(0)
    frame.dispelHighlight = dispelHighlight

    -- Big centered CC icon: an ally in crowd control must be seen instantly
    local ccSize = db.ccSize or 26
    local ccOverlay = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    ccOverlay:SetSize(ccSize, ccSize)
    ccOverlay:SetPoint("CENTER", frame, "CENTER", 0, 2)
    ccOverlay:SetFrameLevel(frame:GetFrameLevel() + 8)
    ccOverlay:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
    ccOverlay:SetBackdropColor(0, 0, 0, 0.9)
    ccOverlay:SetBackdropBorderColor(0.95, 0.15, 0.15, 1)

    local ccIcon = ccOverlay:CreateTexture(nil, "ARTWORK")
    ccIcon:SetPoint("TOPLEFT", 2, -2)
    ccIcon:SetPoint("BOTTOMRIGHT", -2, 2)
    ccIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ccOverlay.icon = ccIcon

    local ccCd = CreateFrame("Cooldown", nil, ccOverlay, "CooldownFrameTemplate")
    ccCd:SetAllPoints(ccIcon)
    ccCd:SetDrawEdge(false)
    if ccCd.SetHideCountdownNumbers then ccCd:SetHideCountdownNumbers(false) end
    if Util.StyleCooldownText then Util.StyleCooldownText(ccCd, ccSize) end
    ccOverlay.cd = ccCd

    ccOverlay:Hide()
    frame.ccOverlay = ccOverlay

    -- Debuff icons container
    local debuffContainer = CreateFrame("Frame", nil, frame)
    debuffContainer:SetSize(db.debuffSize * db.maxDebuffs + 2 * (db.maxDebuffs - 1), db.debuffSize)
    debuffContainer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, db.showPowerBar and (db.powerBarHeight + 4) or 4)
    frame.debuffContainer = debuffContainer
    frame.debuffIcons = {}

    for i = 1, db.maxDebuffs do
        local debuff = CreateAuraIcon(debuffContainer, db.debuffSize)
        debuff:SetPoint("RIGHT", debuffContainer, "RIGHT", -((i - 1) * (db.debuffSize + 2)), 0)
        frame.debuffIcons[i] = debuff
    end

    -- Buff icons container
    local buffContainer = CreateFrame("Frame", nil, frame)
    buffContainer:SetSize(db.buffSize * db.maxBuffs + 2 * (db.maxBuffs - 1), db.buffSize)
    buffContainer:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, db.showPowerBar and (db.powerBarHeight + 4) or 4)
    frame.buffContainer = buffContainer
    frame.buffIcons = {}

    for i = 1, db.maxBuffs do
        local buff = CreateAuraIcon(buffContainer, db.buffSize)
        buff:SetPoint("LEFT", buffContainer, "LEFT", (i - 1) * (db.buffSize + 2), 0)
        frame.buffIcons[i] = buff
    end

    -- Hover highlight
    frame:SetScript("OnEnter", function(self)
        if self.unit and UnitExists(self.unit) then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
            GameTooltip:SetUnit(self.unit)
            GameTooltip:Show()
        end
        self:SetBackdropBorderColor(tr, tg, tb, 1)
    end)

    frame:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        self:SetBackdropBorderColor(0.1, 0.1, 0.12, 1)
    end)

    frame:Hide()
    return frame
end

-- Create all frames
function RaidFrames:CreateAllFrames()
    -- Create party frames (party1-4 + player)
    for i = 1, 5 do
        local unit = i == 1 and "player" or ("party" .. (i - 1))
        self.partyFrames[i] = self:CreateUnitFrame(unit, "Party" .. i)
    end

    -- Create raid frames (raid1-40)
    for i = 1, MAX_RAID_MEMBERS do
        self.raidFrames[i] = self:CreateUnitFrame("raid" .. i, "Raid" .. i)
    end

    -- Create pet frames if pets enabled
    if self.db.showPets then
        for i = 1, 5 do
            local unit = i == 1 and "pet" or ("partypet" .. (i - 1))
            self.petFrames[i] = self:CreateUnitFrame(unit, "Pet" .. i)
        end
    end
end

-- Position frames based on layout settings
function RaidFrames:LayoutFrames()
    local db = self.db
    local anchor = self.anchor
    local width = db.frameWidth
    local height = db.frameHeight
    local spacing = db.spacing
    local groupSpacing = db.groupSpacing

    local isRaid = IsInRaid()
    local frames = isRaid and self.raidFrames or self.partyFrames
    local maxUnits = isRaid and MAX_RAID_MEMBERS or 5

    -- Determine growth directions
    local growX, growY = 0, 0
    if db.growthDirection == "DOWN" then growY = -(height + spacing)
    elseif db.growthDirection == "UP" then growY = (height + spacing)
    elseif db.growthDirection == "LEFT" then growX = -(width + spacing)
    elseif db.growthDirection == "RIGHT" then growX = (width + spacing)
    end

    local groupX, groupY = 0, 0
    if db.groupDirection == "RIGHT" then groupX = (width + groupSpacing)
    elseif db.groupDirection == "LEFT" then groupX = -(width + groupSpacing)
    elseif db.groupDirection == "DOWN" then groupY = -(height * 5 + spacing * 4 + groupSpacing)
    elseif db.groupDirection == "UP" then groupY = (height * 5 + spacing * 4 + groupSpacing)
    end

    -- Layout party frames
    if not isRaid then
        local partyIndex = 0
        for i = 1, 5 do
            local frame = frames[i]
            if frame then
                local unit = frame.unit
                if UnitExists(unit) or (i == 1 and db.showSolo) then
                    frame:ClearAllPoints()
                    frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", growX * partyIndex, growY * partyIndex)
                    partyIndex = partyIndex + 1
                end
            end
        end
    else
        -- Layout raid frames by group
        local groupCounts = {}
        for g = 1, GROUPS do groupCounts[g] = 0 end

        for i = 1, MAX_RAID_MEMBERS do
            local frame = self.raidFrames[i]
            local unit = "raid" .. i
            if UnitExists(unit) then
                local _, _, subgroup = GetRaidRosterInfo(i)
                if subgroup and db.groupFilter[subgroup] then
                    local groupOffset = (subgroup - 1)
                    local memberIndex = groupCounts[subgroup]

                    frame:ClearAllPoints()
                    frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT",
                        groupX * groupOffset + growX * memberIndex,
                        groupY * groupOffset + growY * memberIndex)

                    groupCounts[subgroup] = groupCounts[subgroup] + 1
                end
            end
        end
    end
end

-- Update visibility of frames
-- Build the visible unit list in the configured sort order. Sort keys (name,
-- role) are resolved & plained UP FRONT so the comparator is pure -- comparing
-- secret values inside table.sort would crash.
function RaidFrames:GetSortedUnits(isRaid)
    local units = {}
    if isRaid then
        for i = 1, MAX_RAID_MEMBERS do
            local unit = "raid" .. i
            if UnitExists(unit) then
                local _, _, subgroup = GetRaidRosterInfo(i)
                if subgroup and self.db.groupFilter[subgroup] then
                    units[#units + 1] = { unit = unit, index = i, group = subgroup }
                end
            end
        end
    else
        units[#units + 1] = { unit = "player", index = 0, group = 1 }
        for i = 1, MAX_PARTY_MEMBERS do
            local unit = "party" .. i
            if UnitExists(unit) then
                units[#units + 1] = { unit = unit, index = i, group = 1 }
            end
        end
    end

    local mode = self.db.sortBy or "GROUP"
    if mode == "NAME" then
        for _, u in ipairs(units) do
            u.name = Util.Plain(UnitName(u.unit)) or ""
        end
        table.sort(units, function(a, b)
            if a.name ~= b.name then return a.name < b.name end
            return a.index < b.index
        end)
    elseif mode == "ROLE" then
        local order = { TANK = 1, HEALER = 2, DAMAGER = 3 }
        for _, u in ipairs(units) do
            local r = Util.Plain(UnitGroupRolesAssigned(u.unit))
            u.role = order[r] or 4
        end
        table.sort(units, function(a, b)
            if a.role ~= b.role then return a.role < b.role end
            return a.index < b.index
        end)
    else -- GROUP (roster order within group number)
        table.sort(units, function(a, b)
            if a.group ~= b.group then return a.group < b.group end
            return a.index < b.index
        end)
    end
    return units
end

function RaidFrames:UpdateVisibility()
    -- Defer if in combat - SetAttribute is protected
    if InCombatLockdown() then
        self.pendingVisibilityUpdate = true
        return
    end

    local db = self.db
    local isRaid = IsInRaid()
    local isParty = IsInGroup() and not isRaid
    local isSolo = not IsInGroup()

    -- Hide all first (safe outside combat)
    for i = 1, 5 do
        if self.partyFrames[i] then
            self.partyFrames[i]:Hide()
        end
        if self.petFrames[i] then
            self.petFrames[i]:Hide()
        end
    end
    for i = 1, MAX_RAID_MEMBERS do
        if self.raidFrames[i] then
            self.raidFrames[i]:Hide()
        end
    end

    if isRaid and db.showRaid then
        -- Show raid frames in the configured sort order (GROUP / NAME / ROLE)
        local units = self:GetSortedUnits(true)
        for slot, info in ipairs(units) do
            local frame = self.raidFrames[slot]
            if frame then
                frame:SetAttribute("unit", info.unit)
                frame.unit = info.unit
                frame:Show()
                self:UpdateUnitFrame(frame)
            end
        end
    elseif isParty and db.showParty then
        -- Show party frames (player included) in the configured sort order
        local units = self:GetSortedUnits(false)
        for slot, info in ipairs(units) do
            local frame = self.partyFrames[slot]
            if frame then
                frame:SetAttribute("unit", info.unit)
                frame.unit = info.unit
                frame:Show()
                self:UpdateUnitFrame(frame)
            end
        end

        -- Show pets if enabled
        if db.showPets then
            if UnitExists("pet") and self.petFrames[1] then
                self.petFrames[1]:SetAttribute("unit", "pet")
                self.petFrames[1].unit = "pet"
                self.petFrames[1]:Show()
                self:UpdateUnitFrame(self.petFrames[1])
            end
            for i = 1, MAX_PARTY_MEMBERS do
                local unit = "partypet" .. i
                if UnitExists(unit) and self.petFrames[i + 1] then
                    self.petFrames[i + 1]:SetAttribute("unit", unit)
                    self.petFrames[i + 1].unit = unit
                    self.petFrames[i + 1]:Show()
                    self:UpdateUnitFrame(self.petFrames[i + 1])
                end
            end
        end
    elseif isSolo and db.showSolo then
        -- Show player only
        self.partyFrames[1]:SetAttribute("unit", "player")
        self.partyFrames[1].unit = "player"
        self.partyFrames[1]:Show()
        self:UpdateUnitFrame(self.partyFrames[1])
    end

    self:LayoutFrames()
end

-- Update a single unit frame
-- Cheap range-only update (alpha). Used by the 0.5s ticker so it no longer
-- triggers a full per-member refresh (incl. aura rescan) every half second.
function RaidFrames:UpdateRange(frame)
    if not frame or not frame.unit then return end
    local unit = frame.unit
    if not UnitExists(unit) then return end
    if self.db.rangeCheck then
        frame:SetAlpha(IsInRange(unit) and 1 or self.db.rangeAlpha)
    else
        frame:SetAlpha(1)
    end
end

function RaidFrames:UpdateUnitFrame(frame, skipAuras)
    if not frame or not frame.unit then return end

    local unit = frame.unit
    local db = self.db

    if not UnitExists(unit) then
        -- Don't hide during combat - can cause taint
        if not InCombatLockdown() then
            frame:Hide()
        end
        return
    end

    -- Range check alpha
    if db.rangeCheck then
        if IsInRange(unit) then
            frame:SetAlpha(1)
        else
            frame:SetAlpha(db.rangeAlpha)
        end
    else
        frame:SetAlpha(1)
    end

    -- Health (UnitHealth may be secret during encounters / M+).
    -- SetMinMaxValues/SetValue accept secret values directly.
    local health = UnitHealth(unit)
    local maxHealth = UnitHealthMax(unit)
    -- healthFrac is a real 0..1 number, or nil when the values are secret.
    local healthFrac = Util.SafeFraction(health, maxHealth)

    frame.health:SetMinMaxValues(0, maxHealth)
    frame.health:SetValue(health)

    -- Health color
    if db.classColorHealth and UnitIsPlayer(unit) then
        local _, class = UnitClass(unit)
        local r, g, b = GetClassColor(class)
        frame.health:SetStatusBarColor(r, g, b)
    elseif healthFrac then
        -- Gradient based on health
        frame.health:SetStatusBarColor(1 - healthFrac, healthFrac, 0.2)
    else
        -- Health is secret: fall back to a flat colour.
        frame.health:SetStatusBarColor(0.2, 0.8, 0.2)
    end

    -- Power bar visibility based on settings
    if frame.power then
        local showPower = db.showPowerBar
        if db.healerPowerBarOnly then
            showPower = showPower and IsHealer(unit)
        end

        if showPower then
            local power = UnitPower(unit)
            local maxPower = UnitPowerMax(unit)
            local powerType = UnitPowerType(unit)

            frame.power:SetMinMaxValues(0, maxPower)
            frame.power:SetValue(power)

            local r, g, b = GetPowerColor(powerType)
            frame.power:SetStatusBarColor(r, g, b)
            frame.power:Show()
        else
            frame.power:Hide()
        end

        -- Adjust health bar position based on power bar visibility
        local bottomOffset = (showPower and db.showPowerBar) and (db.powerBarHeight + 2) or 1
        frame.healthBG:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, bottomOffset)
        frame.health:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, bottomOffset)
    end

    -- Incoming heals (Eintreffende Heilung)
    -- These textures are sized by a fraction of the bar width, which needs
    -- real numbers; when health/heal values are secret we hide the overlay.
    if db.showIncomingHeals and frame.incomingHeal then
        local incomingHeal = UnitGetIncomingHeals(unit)
        if healthFrac and healthFrac < 1 and incomingHeal
           and not Util.IsSecret(incomingHeal) and incomingHeal > 0 then
            local barWidth = frame.health:GetWidth()
            local healWidth = (incomingHeal / maxHealth) * barWidth
            local maxWidth = barWidth - (barWidth * healthFrac)
            healWidth = math.min(healWidth, maxWidth)
            frame.incomingHeal:SetWidth(math.max(healWidth, 1))
            frame.incomingHeal:Show()
        else
            frame.incomingHeal:Hide()
        end
    elseif frame.incomingHeal then
        frame.incomingHeal:Hide()
    end

    -- Absorb shields
    if frame.absorbBar then
        local absorb = UnitGetTotalAbsorbs(unit)
        if healthFrac and absorb and not Util.IsSecret(absorb) and absorb > 0 then
            local barWidth = frame.health:GetWidth()
            local absorbWidth = (absorb / maxHealth) * barWidth
            absorbWidth = math.min(absorbWidth, barWidth * 0.3) -- Cap at 30% of bar
            frame.absorbBar:SetWidth(math.max(absorbWidth, 1))
            frame.absorbBar:Show()
        else
            frame.absorbBar:Hide()
        end
    end

    -- Heal-absorb (healing blocked, e.g. Necrotic Wound)
    if frame.healAbsorbBar then
        local healAbsorb = UnitGetTotalHealAbsorbs and UnitGetTotalHealAbsorbs(unit)
        if healthFrac and healAbsorb and not Util.IsSecret(healAbsorb) and healAbsorb > 0 then
            local barWidth = frame.health:GetWidth()
            local w = math.min((healAbsorb / maxHealth) * barWidth, barWidth * healthFrac)
            frame.healAbsorbBar:ClearAllPoints()
            frame.healAbsorbBar:SetPoint("RIGHT", frame.health:GetStatusBarTexture(), "RIGHT", 0, 0)
            frame.healAbsorbBar:SetSize(math.max(w, 1), frame.health:GetHeight())
            frame.healAbsorbBar:Show()
        else
            frame.healAbsorbBar:Hide()
        end
    end

    -- Name
    if db.showName then
        local name = UnitName(unit)
        if name then
            if #name > 10 then
                name = name:sub(1, 9) .. "..."
            end
            frame.name:SetText(name)

            if db.classColorHealth and UnitIsPlayer(unit) then
                local _, class = UnitClass(unit)
                local r, g, b = GetClassColor(class)
                frame.name:SetTextColor(r, g, b)
            else
                frame.name:SetTextColor(1, 1, 1)
            end
        end
    else
        frame.name:SetText("")
    end

    -- Health text based on mode
    local healthTextMode = db.healthTextMode or "PERCENT"
    if healthTextMode == "NONE" then
        frame.healthText:SetText("")
    elseif healthTextMode == "HEALTH" then
        frame.healthText:SetText(FormatHealth(health, maxHealth))
    elseif healthTextMode == "PERCENT" then
        frame.healthText:SetText(Util.HealthPercentText(unit))
    elseif healthTextMode == "DEFICIT" then
        -- UnitHealthMissing gives the deficit directly (and stays secret-safe).
        local missing = UnitHealthMissing and UnitHealthMissing(unit) or (maxHealth - health)
        if Util.IsSecret(missing) then
            -- Can't compare against 0; show it (only "-0" at exactly full health).
            frame.healthText:SetText("-" .. missing)
            frame.healthText:SetTextColor(1, 0.3, 0.3)
        elseif missing > 0 then
            frame.healthText:SetText("-" .. FormatHealth(missing, maxHealth))
            frame.healthText:SetTextColor(1, 0.3, 0.3)
        else
            frame.healthText:SetText("")
        end
    elseif healthTextMode == "BOTH" then
        frame.healthText:SetText(FormatHealth(health, maxHealth) .. "/" .. FormatHealth(maxHealth, maxHealth))
    end

    -- Dead/Ghost/Offline
    local isDead = UnitIsDead(unit) or UnitIsGhost(unit)
    local isOffline = not UnitIsConnected(unit)

    if isOffline then
        frame.deadText:SetText("OFFLINE")
        frame.deadText:Show()
        frame.health:SetStatusBarColor(0.3, 0.3, 0.3)
    elseif isDead then
        frame.deadText:SetText("DEAD")
        frame.deadText:Show()
        frame.health:SetStatusBarColor(0.4, 0.1, 0.1)
    else
        frame.deadText:Hide()
    end

    -- Center status: incoming resurrection / pending summon (Blizzard-style)
    if frame.statusIcon then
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
    end

    -- Phase mismatch (different phase / shard / Warmode)
    if frame.phaseIcon then
        local phaseReason = UnitPhaseReason and UnitPhaseReason(unit)
        frame.phaseIcon:SetShown(phaseReason ~= nil and not isDead and not isOffline)
    end

    -- Role icon
    if db.showRoleIcon then
        local role = UnitGroupRolesAssigned(unit)
        if role and role ~= "NONE" and ROLE_ICONS[role] then
            frame.roleIcon:SetTexture(ROLE_ICONS[role])
            if ROLE_COORDS[role] then
                frame.roleIcon:SetTexCoord(unpack(ROLE_COORDS[role]))
            end
            frame.roleIcon:Show()
        else
            frame.roleIcon:Hide()
        end
    else
        frame.roleIcon:Hide()
    end

    -- Leader icon
    if db.showLeaderIcon then
        if UnitIsGroupLeader(unit) then
            frame.leaderIcon:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
            frame.leaderIcon:Show()
        elseif UnitIsGroupAssistant(unit) then
            frame.leaderIcon:SetTexture("Interface\\GroupFrame\\UI-Group-AssistantIcon")
            frame.leaderIcon:Show()
        else
            frame.leaderIcon:Hide()
        end
    else
        frame.leaderIcon:Hide()
    end

    -- Main Tank/Assist indicator
    if db.showMainTankAssist and frame.tankIcon then
        local isMainTank = GetPartyAssignment("MAINTANK", unit)
        local isMainAssist = GetPartyAssignment("MAINASSIST", unit)
        if isMainTank then
            frame.tankIcon:SetTexture("Interface\\GroupFrame\\UI-Group-MainTankIcon")
            frame.tankIcon:Show()
        elseif isMainAssist then
            frame.tankIcon:SetTexture("Interface\\GroupFrame\\UI-Group-MainAssistIcon")
            frame.tankIcon:Show()
        else
            frame.tankIcon:Hide()
        end
    elseif frame.tankIcon then
        frame.tankIcon:Hide()
    end

    -- Raid target
    if db.showRaidTarget then
        local index = GetRaidTargetIndex(unit)
        if index then
            SetRaidTargetIconTexture(frame.raidTarget, index)
            frame.raidTarget:Show()
        else
            frame.raidTarget:Hide()
        end
    else
        frame.raidTarget:Hide()
    end

    -- Threat (Bedrohungsmarkierung)
    self:UpdateThreat(frame, unit)

    -- Target highlight
    self:UpdateTargetHighlight(frame, unit)

    -- Auras (only when needed -- skipped on health/power/absorb ticks, which
    -- fire constantly in raids; a full aura rescan there was a big CPU sink).
    if not skipAuras then
        self:UpdateAuras(frame, unit)
    end
end

-- Update target highlight (show bright border when this is player's target)
function RaidFrames:UpdateTargetHighlight(frame, unit)
    local db = self.db

    if not db.showTargetHighlight or not frame.targetBorder then
        if frame.targetBorder then
            frame.targetBorder:SetBackdropBorderColor(1, 1, 1, 0)
        end
        return
    end

    if UnitExists("target") and UnitIsUnit(unit, "target") then
        -- This unit is our current target - show bright green/white border
        frame.targetBorder:SetBackdropBorderColor(0.2, 1, 0.2, 1)
    else
        frame.targetBorder:SetBackdropBorderColor(1, 1, 1, 0)
    end
end

-- Update target highlights on all frames (called on PLAYER_TARGET_CHANGED)
function RaidFrames:UpdateAllTargetHighlights()
    local isRaid = IsInRaid()
    local frames = isRaid and self.raidFrames or self.partyFrames

    for _, frame in pairs(frames) do
        if frame and frame:IsShown() and frame.unit then
            self:UpdateTargetHighlight(frame, frame.unit)
        end
    end

    -- Update pet frames
    if self.db.showPets then
        for _, frame in pairs(self.petFrames) do
            if frame and frame:IsShown() and frame.unit then
                self:UpdateTargetHighlight(frame, frame.unit)
            end
        end
    end
end

-- Update threat display (Bedrohungsmarkierung)
function RaidFrames:UpdateThreat(frame, unit)
    local db = self.db

    if not db.showThreat then
        frame.threatBorder:SetBackdropBorderColor(1, 0, 0, 0)
        if frame.aggroHighlight then
            frame.aggroHighlight:SetVertexColor(1, 0, 0, 0)
        end
        return
    end

    local status = Util.Plain(UnitThreatSituation(unit))  -- secret in arena/M+
    if status and status >= 1 then
        local r, g, b = GetThreatStatusColor(status)

        -- Different intensity based on threat level
        if status == 3 then
            -- Has aggro - bright red border
            frame.threatBorder:SetBackdropBorderColor(1, 0, 0, 1)
            if frame.aggroHighlight then
                frame.aggroHighlight:SetVertexColor(1, 0, 0, 0.25)
            end
        elseif status == 2 then
            -- High threat - orange/yellow border
            frame.threatBorder:SetBackdropBorderColor(r, g, b, 0.9)
            if frame.aggroHighlight then
                frame.aggroHighlight:SetVertexColor(1, 0.5, 0, 0.15)
            end
        else
            -- Low threat - subtle yellow
            frame.threatBorder:SetBackdropBorderColor(1, 1, 0, 0.5)
            if frame.aggroHighlight then
                frame.aggroHighlight:SetVertexColor(1, 1, 0, 0)
            end
        end
    else
        frame.threatBorder:SetBackdropBorderColor(1, 0, 0, 0)
        if frame.aggroHighlight then
            frame.aggroHighlight:SetVertexColor(1, 0, 0, 0)
        end
    end
end

-- Update auras (buffs/debuffs)
function RaidFrames:UpdateAuras(frame, unit)
    local db = self.db

    -- Lazily build the dispel-type color curve (secret-safe coloring in instances)
    if not self._dispelCurve and C_CurveUtil and C_CurveUtil.CreateColorCurve and Enum and Enum.LuaCurveType then
        pcall(function()
            local curve = C_CurveUtil.CreateColorCurve()
            curve:SetType(Enum.LuaCurveType.Step)
            local map = {
                [1] = DEBUFF_TYPE_MAGIC_COLOR,  [2] = DEBUFF_TYPE_CURSE_COLOR,
                [3] = DEBUFF_TYPE_DISEASE_COLOR, [4] = DEBUFF_TYPE_POISON_COLOR,
                [11] = DEBUFF_TYPE_BLEED_COLOR,
            }
            for t, col in pairs(map) do if col then curve:AddPoint(t, col) end end
            self._dispelCurve = curve
        end)
    end

    -- Hide all first
    for i = 1, db.maxDebuffs do
        if frame.debuffIcons[i] then
            frame.debuffIcons[i]:Hide()
        end
    end
    for i = 1, db.maxBuffs do
        if frame.buffIcons[i] then
            frame.buffIcons[i]:Hide()
        end
    end

    local dispelColor = nil

    -- Debuffs. "Only dispellable" uses the HARMFUL|RAID filter, which returns
    -- exactly the debuffs YOU can dispel (Blizzard-computed, secret-safe) -- i.e.
    -- "bannbare Schwächungszauber". Otherwise show all debuffs (per index).
    if db.showDebuffs then
        local debuffIndex = 1

        local function PlaceDebuff(auraData)
            local debuff = frame.debuffIcons[debuffIndex]
            if not debuff then return end
            debuff.icon:SetTexture(auraData.icon)
            local dApps = Util.Plain(auraData.applications)
            debuff.count:SetText((dApps and dApps > 1) and dApps or "")
            debuff.spellId = Util.Plain(auraData.spellId)
            local debuffType = Util.Plain(auraData.dispelName)
            local color = debuffType and DebuffTypeColor and DebuffTypeColor[debuffType]
            if color then
                debuff:SetBackdropBorderColor(color.r, color.g, color.b, 1)
                if CanDispel(debuffType) then dispelColor = color end
            else
                debuff:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
            end
            debuff:Show()
            debuffIndex = debuffIndex + 1
        end

        if db.showDispellableOnly and C_UnitAuras and C_UnitAuras.GetUnitAuras then
            local list = C_UnitAuras.GetUnitAuras(unit, "HARMFUL|RAID")
            if list then
                for _, auraData in ipairs(list) do
                    if debuffIndex > db.maxDebuffs then break end
                    PlaceDebuff(auraData)
                end
            end
        else
            for i = 1, 40 do
                if debuffIndex > db.maxDebuffs then break end
                local auraData = C_UnitAuras.GetDebuffDataByIndex(unit, i)
                if not auraData then break end
                PlaceDebuff(auraData)
            end
        end
    end

    -- Dispel highlight (secret-safe). The "RAID" filter returns ONLY debuffs the
    -- player can actually dispel (Blizzard decides this server-side), so we never
    -- read the SECRET dispelName -- which is what broke the old highlight in
    -- raids/M+. Color comes from the dispel-type color curve.
    if frame.dispelHighlight then
        local enabled = (db.showDispellable ~= false) and C_UnitAuras and C_UnitAuras.GetUnitAuras
        local dispellable = enabled and C_UnitAuras.GetUnitAuras(unit, "HARMFUL|RAID") or nil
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
    end

    -- Crowd control overlay (secret-safe CROWD_CONTROL filter)
    if frame.ccOverlay then
        local ccEnabled = (db.showCC ~= false) and C_UnitAuras and C_UnitAuras.GetUnitAuras
        local ccAuras = ccEnabled and C_UnitAuras.GetUnitAuras(unit, "HARMFUL|CROWD_CONTROL") or nil
        if ccAuras and ccAuras[1] then
            frame.ccOverlay.icon:SetTexture(ccAuras[1].icon)
            if Util.SetAuraCooldown then
                Util.SetAuraCooldown(frame.ccOverlay.cd, unit, ccAuras[1].auraInstanceID)
            end
            frame.ccOverlay:Show()
        else
            if frame.ccOverlay.cd.Clear then frame.ccOverlay.cd:Clear() end
            frame.ccOverlay:Hide()
        end
    end

    -- Buffs (using C_UnitAuras API for WoW 11.x)
    if db.showBuffs then
        local buffIndex = 1
        for i = 1, 40 do
            if buffIndex > db.maxBuffs then break end

            local auraData = C_UnitAuras.GetBuffDataByIndex(unit, i)
            if not auraData then break end

            local spellId = Util.Plain(auraData.spellId)
            local showThis = false

            if db.showAllBuffs then
                -- Show ALL buffs
                showThis = true
            elseif db.showImportantBuffsOnly then
                if spellId and IMPORTANT_BUFFS[spellId] then
                    showThis = true
                elseif Util.IsSecret(auraData.spellId) then
                    showThis = true  -- can't filter by importance when secret -> show it
                end
            else
                -- Show buffs from player (sourceUnit may be secret in arena)
                local src = Util.Plain(auraData.sourceUnit)
                if src == "player" or Util.IsSecret(auraData.sourceUnit) then
                    showThis = true  -- can't verify source when secret -> show it
                end
            end

            if showThis then
                local buff = frame.buffIcons[buffIndex]
                if buff then
                    buff.icon:SetTexture(auraData.icon)
                    local bApps = Util.Plain(auraData.applications)
                    buff.count:SetText((bApps and bApps > 1) and bApps or "")
                    buff.spellId = spellId  -- Store for tooltip

                    -- Highlight important cooldowns with colored border
                    if spellId and IMPORTANT_BUFFS[spellId] then
                        -- Green border for externals/defensives
                        buff:SetBackdropBorderColor(0.2, 1, 0.2, 1)
                    else
                        buff:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
                    end

                    buff:Show()
                    buffIndex = buffIndex + 1
                end
            end
        end
    end
end

-- Update all frames
function RaidFrames:UpdateAllFrames()
    local isRaid = IsInRaid()
    local frames = isRaid and self.raidFrames or self.partyFrames

    for _, frame in pairs(frames) do
        if frame and frame:IsShown() then
            self:UpdateUnitFrame(frame)
        end
    end

    -- Update pet frames
    if self.db.showPets then
        for _, frame in pairs(self.petFrames) do
            if frame and frame:IsShown() then
                self:UpdateUnitFrame(frame)
            end
        end
    end
end

-- Register events
function RaidFrames:RegisterEvents()
    local eventFrame = CreateFrame("Frame")
    self.eventFrame = eventFrame

    eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:RegisterEvent("UNIT_HEALTH")
    eventFrame:RegisterEvent("UNIT_MAXHEALTH")
    eventFrame:RegisterEvent("UNIT_POWER_UPDATE")
    eventFrame:RegisterEvent("UNIT_MAXPOWER")
    eventFrame:RegisterEvent("UNIT_AURA")
    eventFrame:RegisterEvent("UNIT_NAME_UPDATE")
    eventFrame:RegisterEvent("UNIT_CONNECTION")
    eventFrame:RegisterEvent("PARTY_LEADER_CHANGED")
    eventFrame:RegisterEvent("RAID_TARGET_UPDATE")
    eventFrame:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE")
    eventFrame:RegisterEvent("UNIT_THREAT_LIST_UPDATE")
    eventFrame:RegisterEvent("READY_CHECK")
    eventFrame:RegisterEvent("READY_CHECK_CONFIRM")
    eventFrame:RegisterEvent("READY_CHECK_FINISHED")
    eventFrame:RegisterEvent("ROLE_CHANGED_INFORM")
    eventFrame:RegisterEvent("PLAYER_ROLES_ASSIGNED")
    eventFrame:RegisterEvent("UNIT_ABSORB_AMOUNT_CHANGED")
    eventFrame:RegisterEvent("UNIT_HEAL_ABSORB_AMOUNT_CHANGED")
    eventFrame:RegisterEvent("UNIT_HEAL_PREDICTION")
    eventFrame:RegisterEvent("INCOMING_RESURRECT_CHANGED")
    pcall(eventFrame.RegisterEvent, eventFrame, "INCOMING_SUMMON_CHANGED")  -- not on all flavors
    pcall(eventFrame.RegisterEvent, eventFrame, "UNIT_PHASE")
    eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")

    eventFrame:SetScript("OnEvent", function(_, event, arg1, ...)
        if event == "PLAYER_REGEN_ENABLED" then
            -- Process pending updates after combat ends
            if self.pendingVisibilityUpdate then
                self.pendingVisibilityUpdate = nil
                self:UpdateVisibility()
            end
        elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
            self:UpdateVisibility()
            -- Blizzard re-shows its party frames when entering arenas/instances;
            -- re-hide them (deferred, out of combat) if the user wants them hidden.
            if self.db.hideBlizzard then
                C_Timer.After(0, function()
                    if not InCombatLockdown() then self:HideBlizzardFrames() end
                end)
            end
        elseif event == "PLAYER_TARGET_CHANGED" then
            -- Update target highlight on all frames
            self:UpdateAllTargetHighlights()
        elseif event == "UNIT_AURA" then
            -- Only an aura change actually needs the (expensive) aura rescan.
            self:UpdateUnitByID(arg1, false)
        elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or
               event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or
               event == "UNIT_NAME_UPDATE" or
               event == "UNIT_CONNECTION" or event == "UNIT_ABSORB_AMOUNT_CHANGED" or
               event == "UNIT_HEAL_ABSORB_AMOUNT_CHANGED" or event == "UNIT_HEAL_PREDICTION" or
               event == "UNIT_PHASE" then
            -- High-frequency in raids: refresh bars/icons but skip the aura scan.
            self:UpdateUnitByID(arg1, true)
        elseif event == "RAID_TARGET_UPDATE" or event == "PARTY_LEADER_CHANGED" or
               event == "ROLE_CHANGED_INFORM" or event == "PLAYER_ROLES_ASSIGNED" or
               event == "INCOMING_RESURRECT_CHANGED" or event == "INCOMING_SUMMON_CHANGED" then
            self:UpdateAllFrames()
            -- Role sorting: a role change must re-order the frames too
            if self.db.sortBy == "ROLE" and (event == "ROLE_CHANGED_INFORM" or event == "PLAYER_ROLES_ASSIGNED") then
                self:UpdateVisibility()
            end
        elseif event == "UNIT_THREAT_SITUATION_UPDATE" or event == "UNIT_THREAT_LIST_UPDATE" then
            self:UpdateUnitByID(arg1)
        elseif event == "READY_CHECK" then
            self:ShowReadyCheck()
        elseif event == "READY_CHECK_CONFIRM" then
            self:UpdateReadyCheck(arg1, ...)
        elseif event == "READY_CHECK_FINISHED" then
            self:HideReadyCheck()
        end
    end)

    -- Range check timer: ONLY refreshes range alpha (cheap), instead of a full
    -- per-member refresh (which rescanned every member's auras) every 0.5s.
    self.rangeTimer = C_Timer.NewTicker(0.5, function()
        if not self.enabled or not self.db.rangeCheck then return end
        for _, f in pairs(self.raidFrames) do self:UpdateRange(f) end
        for _, f in pairs(self.partyFrames) do self:UpdateRange(f) end
        if self.db.showPets then
            for _, f in pairs(self.petFrames) do self:UpdateRange(f) end
        end
    end)
end

-- Update unit by ID (find matching frame)
function RaidFrames:UpdateUnitByID(unitID, skipAuras)
    if not unitID then return end

    -- UnitIsUnit() returns a SECRET boolean when comparing against arena units;
    -- guard it (frames still refresh via the 0.5s ticker / UpdateAllFrames).
    local function matches(frameUnit)
        if not frameUnit then return false end
        local same = UnitIsUnit(frameUnit, unitID)
        if Util.IsSecret(same) then return false end
        return same
    end

    local isRaid = IsInRaid()
    local frames = isRaid and self.raidFrames or self.partyFrames

    for _, frame in pairs(frames) do
        if frame and matches(frame.unit) then
            self:UpdateUnitFrame(frame, skipAuras)
            break
        end
    end

    -- Also check pet frames
    if self.db.showPets then
        for _, frame in pairs(self.petFrames) do
            if frame and matches(frame.unit) then
                self:UpdateUnitFrame(frame, skipAuras)
                break
            end
        end
    end
end

-- Ready check functions
function RaidFrames:ShowReadyCheck()
    -- Show waiting icon on all visible frames (both party and raid)
    local function showOnFrames(frames)
        for _, frame in pairs(frames) do
            if frame and frame.readyCheck and frame:IsShown() then
                frame.readyCheck:SetTexture("Interface\\RaidFrame\\ReadyCheck-Waiting")
                frame.readyCheck:SetAlpha(1)
                frame.readyCheck:Show()
            end
        end
    end

    showOnFrames(self.partyFrames)
    showOnFrames(self.raidFrames)
end

function RaidFrames:UpdateReadyCheck(unit, ready)
    -- Update the specific unit's ready check icon
    local function updateInFrames(frames)
        for _, frame in pairs(frames) do
            if frame and frame.unit and frame.readyCheck and UnitIsUnit(frame.unit, unit) then
                if ready then
                    frame.readyCheck:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
                else
                    frame.readyCheck:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
                end
                frame.readyCheck:SetAlpha(1)
                frame.readyCheck:Show()
                return true
            end
        end
        return false
    end

    if not updateInFrames(self.partyFrames) then
        updateInFrames(self.raidFrames)
    end
end

function RaidFrames:HideReadyCheck()
    C_Timer.After(5, function()
        local function hideOnFrames(frames)
            for _, frame in pairs(frames) do
                if frame and frame.readyCheck then
                    frame.readyCheck:Hide()
                end
            end
        end

        hideOnFrames(self.partyFrames)
        hideOnFrames(self.raidFrames)
    end)
end

-- Apply settings
-- Re-apply aura size/count to an existing frame. The icon pools are built once
-- at frame creation, so without this the size and "max" sliders did nothing
-- until the next reload -- and raising a max left the extra slots missing.
function RaidFrames:ApplyAuraLayout(frame)
    local db = self.db
    if not db then return end

    local function layout(icons, container, size, maxCount, anchor, dir)
        if not icons or not container then return end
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
        -- Slots beyond the new maximum must not linger on screen.
        for i = maxCount + 1, #icons do
            if icons[i] then icons[i]:Hide() end
        end
    end

    layout(frame.debuffIcons, frame.debuffContainer, db.debuffSize, db.maxDebuffs, "RIGHT", -1)
    layout(frame.buffIcons, frame.buffContainer, db.buffSize, db.maxBuffs, "LEFT", 1)
end

function RaidFrames:ApplySettings()
    if not self.enabled then return end

    self.db = JugoUI.db.profile.raidframes

    -- Update frame sizes and appearance
    local db = self.db
    local allFrames = {}
    for _, f in pairs(self.partyFrames) do table.insert(allFrames, f) end
    for _, f in pairs(self.raidFrames) do table.insert(allFrames, f) end
    for _, f in pairs(self.petFrames) do table.insert(allFrames, f) end

    for _, frame in pairs(allFrames) do
        if frame then
            frame:SetSize(db.frameWidth, db.frameHeight)
            frame.name:SetFont("Fonts\\FRIZQT__.TTF", db.nameSize, "OUTLINE")
            frame.healthText:SetFont("Fonts\\FRIZQT__.TTF", db.healthSize, "OUTLINE")

            if frame.power then
                frame.power:SetHeight(db.powerBarHeight)
            end

            -- Update health bar bounds
            local bottomOffset = db.showPowerBar and (db.powerBarHeight + 2) or 1
            frame.healthBG:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, bottomOffset)
            frame.health:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, bottomOffset)

            if frame.ccOverlay then
                local ccSize = db.ccSize or 26
                frame.ccOverlay:SetSize(ccSize, ccSize)
                if not (db.showCC ~= false) then frame.ccOverlay:Hide() end
            end

            self:ApplyAuraLayout(frame)
        end
    end

    self:UpdateVisibility()
    self:LayoutFrames()
end

-- Register module
local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("RaidFrames", RaidFrames)
    end
end

-- Initialize on login
local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        RegisterModule()
        RaidFrames:Initialize()
    end)
end)
