--[[
    JugoUI - XP/Rep Bar Module
    Experience and reputation tracking bar.

    Settings (profile.xpbar) are read through GetSetting() with the defaults
    below -- nothing is written into the saved profile until the user changes it.
]]

local ADDON_NAME, JugoUI = ...

local XPBar = JugoUI.Core:CreateModule("XPBar", true)
JugoUI.XPBar = XPBar

XPBar.defaults = {
    enabled = true,
    showXP = true,
    showRep = true,
    showText = true,
    showRested = true,
    height = 8,
    width = 600,
    scale = 1.0,
    alpha = 1.0,
    autoHideMaxLevel = false,
}

local TEXTURE_FALLBACK = "Interface\\TargetingFrame\\UI-StatusBar"

local COLORS = {
    xp         = { 0.58, 0.0, 0.55, 1.0 },      -- purple
    rested     = { 0.0, 0.39, 0.88, 0.5 },      -- blue, semi-transparent
    friendship = { 0.0, 0.6, 0.8, 1.0 },        -- cyan
    renown     = { 0.0, 0.6, 0.8, 1.0 },        -- cyan
    unknown    = { 0.5, 0.5, 0.5, 1.0 },
    background = { 0.1, 0.1, 0.1, 0.8 },
    standing = {
        { 0.8, 0.13, 0.13, 1.0 },   -- 1 Hated
        { 0.8, 0.26, 0.13, 1.0 },   -- 2 Hostile
        { 0.75, 0.27, 0.0, 1.0 },   -- 3 Unfriendly
        { 0.9, 0.7, 0.0, 1.0 },     -- 4 Neutral
        { 0.0, 0.6, 0.0, 1.0 },     -- 5 Friendly
        { 0.0, 0.7, 0.3, 1.0 },     -- 6 Honored
        { 0.0, 0.6, 0.8, 1.0 },     -- 7 Revered
        { 0.58, 0.0, 0.55, 1.0 },   -- 8 Exalted
    },
}

local STANDING_NAMES = {
    "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted",
}

-- ---- helpers --------------------------------------------------------------------
local function FormatNumber(num)
    if num >= 1000000 then
        return ("%.2fM"):format(num / 1000000)
    elseif num >= 1000 then
        return ("%.1fK"):format(num / 1000)
    end
    return tostring(num)
end
XPBar.FormatNumber = function(_, num) return FormatNumber(num) end   -- legacy method form

local function MaxLevel()
    if GetMaxLevelForPlayerExpansion then return GetMaxLevelForPlayerExpansion() end
    return MAX_PLAYER_LEVEL or 80
end

local function WatchedFaction()
    if C_Reputation and C_Reputation.GetWatchedFactionData then
        return C_Reputation.GetWatchedFactionData()
    end
    return nil
end

-- Normalised progress of the watched faction, or nil.
--   { name, current, max, color = {r,g,b,a}, label = "<standing text>" }
local function RepProgress(data)
    local name, factionID = data.name, data.factionID

    local major = factionID and C_MajorFactions and C_MajorFactions.GetMajorFactionData
        and C_MajorFactions.GetMajorFactionData(factionID)
    if major and major.renownLevel then
        return {
            name = name,
            current = major.renownReputationEarned or 0,
            max = major.renownLevelThreshold or 1,
            color = COLORS.renown,
            text = (JugoUI.T("%s - Renown %d (%d / %d)")):format(name, major.renownLevel,
                major.renownReputationEarned or 0, major.renownLevelThreshold or 1),
        }
    end

    local friend = factionID and C_GossipInfo and C_GossipInfo.GetFriendshipReputation
        and C_GossipInfo.GetFriendshipReputation(factionID)
    if friend and friend.friendshipFactionID and friend.friendshipFactionID > 0 then
        return {
            name = name,
            current = friend.standing or 0,
            max = friend.nextThreshold or friend.maxRep or 1,
            color = COLORS.friendship,
            text = ("%s - %s"):format(name, friend.reaction or "Friend"),
        }
    end

    local standing = data.reaction
    local min = data.currentReactionThreshold or 0
    local max = (data.nextReactionThreshold or 1) - min
    if max <= 0 then max = 1 end
    local current = (data.currentStanding or 0) - min
    return {
        name = name,
        current = current,
        max = max,
        standing = standing,
        color = COLORS.standing[standing] or COLORS.unknown,
        text = ("%s - %s (%d / %d) %.1f%%"):format(name, STANDING_NAMES[standing] or "Unknown",
            current, max, current / max * 100),
    }
end

-- ---- construction ---------------------------------------------------------------
local function StatusBar(parent, texture)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetAllPoints()
    bar:SetStatusBarTexture(texture or TEXTURE_FALLBACK)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    return bar
end

local function BarText(bar)
    local text = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("CENTER", bar, "CENTER", 0, 0)
    text:SetTextColor(1, 1, 1, 1)
    text:SetShadowOffset(1, -1)
    return text
end

function XPBar:Build()
    if self.mainFrame then return self.mainFrame end

    local height = self:GetSetting("height")
    local f = CreateFrame("Frame", "JugoUI_XPBar", UIParent, "BackdropTemplate")
    f:SetSize(self:GetSetting("width"), height * 2 + 2)
    f:SetScale(self:GetSetting("scale"))
    f:SetAlpha(self:GetSetting("alpha"))
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)

    -- Classic/MoP: the bottom is taken by Blizzard's bars, so always use the top
    -- edge there. Retail keeps the user's saved spot.
    local pos = self:GetSetting("position")
    if type(pos) == "table" and pos.point and not JugoUI.IS_CLASSIC then
        f:SetPoint(pos.point, UIParent, pos.relativePoint, pos.x, pos.y)
    else
        f:SetPoint("TOP", UIParent, "TOP", 0, 0)
    end

    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = JugoUI.Px(1),
    })
    f:SetBackdropColor(unpack(COLORS.background))
    f:SetBackdropBorderColor(unpack(JugoUI.Surface.border))

    local media = JugoUI.Media and JugoUI.Media.textures or {}

    -- XP row: rested bar behind, XP bar in front.
    self.xpContainer = CreateFrame("Frame", nil, f)
    self.restedBar = StatusBar(self.xpContainer, media.xpBarRested)
    self.restedBar:SetStatusBarColor(unpack(COLORS.rested))
    self.xpBar = StatusBar(self.xpContainer, media.xpBar)
    self.xpBar:SetStatusBarColor(unpack(COLORS.xp))
    self.xpBar:SetFrameLevel(self.restedBar:GetFrameLevel() + 1)
    self.xpBar.text = BarText(self.xpBar)

    -- Reputation row.
    self.repContainer = CreateFrame("Frame", nil, f)
    self.repBar = StatusBar(self.repContainer)
    self.repBar:SetStatusBarColor(unpack(COLORS.unknown))
    self.repBar.text = BarText(self.repBar)

    -- Shift+drag moves; Shift+wheel scales; Ctrl+wheel changes the width.
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(frame)
        if IsShiftKeyDown() then frame:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        XPBar:SavePosition()
    end)
    f:SetScript("OnEnter", function() XPBar:ShowTooltip() end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(frame, delta)
        if IsShiftKeyDown() then
            local scale = math.max(0.5, math.min(2.0, XPBar:GetSetting("scale") + delta * 0.1))
            XPBar:SetSetting("scale", scale)
            frame:SetScale(scale)
        elseif IsControlKeyDown() then
            local width = math.max(200, math.min(1200, XPBar:GetSetting("width") + delta * 50))
            XPBar:SetSetting("width", width)
            frame:SetWidth(width)
        end
    end)

    self.mainFrame = f
    return f
end

function XPBar:SavePosition()
    local point, _, relativePoint, x, y = self.mainFrame:GetPoint()
    x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
    self:SetSetting("position", { point = point, relativePoint = relativePoint, x = x, y = y })
end

function XPBar:ResetPosition()
    self:SetSetting("position", nil)
    if self.mainFrame then
        self.mainFrame:ClearAllPoints()
        self.mainFrame:SetPoint("TOP", UIParent, "TOP", 0, 0)
    end
end

-- ---- layout & data --------------------------------------------------------------
-- Which rows are visible right now, and the frame/row geometry that follows.
function XPBar:Layout()
    local f = self.mainFrame
    if not f then return end

    local h = self:GetSetting("height")
    local atMax = UnitLevel("player") >= MaxLevel()
    local showXP = self:GetSetting("showXP") and not atMax
    local showRep = self:GetSetting("showRep")

    local y = -1
    self.xpContainer:ClearAllPoints()
    self.xpContainer:SetPoint("TOPLEFT", f, "TOPLEFT", 1, y)
    self.xpContainer:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, y)
    self.xpContainer:SetHeight(h)
    self.xpContainer:SetShown(showXP)
    if showXP then y = y - h - 1 end

    self.repContainer:ClearAllPoints()
    self.repContainer:SetPoint("TOPLEFT", f, "TOPLEFT", 1, y)
    self.repContainer:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, y)
    self.repContainer:SetHeight(h)
    self.repContainer:SetShown(showRep)

    local total = 2 + (showXP and h or 0) + (showRep and h or 0) + ((showXP and showRep) and 1 or 0)
    f:SetHeight(math.max(total, h + 2))

    -- At max level there is no XP; optionally hide the whole bar then.
    f:SetShown(not (atMax and self:GetSetting("autoHideMaxLevel")))
end

function XPBar:UpdateXPBar()
    local level = UnitLevel("player")
    if level >= MaxLevel() then return end

    local current, max = UnitXP("player"), UnitXPMax("player")
    if not max or max <= 0 then return end
    local rested = GetXPExhaustion() or 0

    self.xpBar:SetMinMaxValues(0, max)
    self.xpBar:SetValue(current)

    if self:GetSetting("showRested") and rested > 0 then
        self.restedBar:SetMinMaxValues(0, max)
        self.restedBar:SetValue(math.min(current + rested, max))
        self.restedBar:Show()
    else
        self.restedBar:Hide()
    end

    if self:GetSetting("showText") then
        local restedText = rested > 0
            and (JugoUI.T(" |cff0066ff(+%s rested)|r")):format(FormatNumber(rested)) or ""
        self.xpBar.text:SetText(("XP: %s / %s (%.1f%%)%s"):format(
            FormatNumber(current), FormatNumber(max), current / max * 100, restedText))
        self.xpBar.text:Show()
    else
        self.xpBar.text:Hide()
    end
end

function XPBar:UpdateRepBar()
    local data = WatchedFaction()
    local bar = self.repBar

    if not data then
        bar:SetValue(0)
        bar:SetStatusBarColor(unpack(COLORS.unknown))
        if self:GetSetting("showText") then
            bar.text:SetText(JugoUI.T("No faction watched"))
            bar.text:Show()
        else
            bar.text:Hide()
        end
        return
    end

    local rep = RepProgress(data)
    bar:SetMinMaxValues(0, rep.max)
    bar:SetValue(rep.current)
    bar:SetStatusBarColor(unpack(rep.color))
    if self:GetSetting("showText") then
        bar.text:SetText(rep.text)
        bar.text:Show()
    else
        bar.text:Hide()
    end
end

function XPBar:UpdateBars()
    if not self.mainFrame then return end
    self:Layout()
    self:UpdateXPBar()
    self:UpdateRepBar()
end

-- QUEST_LOG_UPDATE and friends fire in bursts: coalesce.
function XPBar:QueueUpdate()
    if self.queued then return end
    self.queued = true
    C_Timer.After(0.1, function()
        self.queued = false
        if self.mainFrame and self:IsEnabled() then self:UpdateBars() end
    end)
end

function XPBar:ShowTooltip()
    local tip = GameTooltip
    tip:SetOwner(self.mainFrame, "ANCHOR_TOP")
    tip:ClearLines()
    tip:AddLine("JugoUI XP/Rep Bar", 1, 0.82, 0)
    tip:AddLine(" ")

    local level, maxLevel = UnitLevel("player"), MaxLevel()
    tip:AddDoubleLine(JugoUI.T("Level:"), level .. " / " .. maxLevel, 1, 1, 1, 1, 1, 1)

    if level < maxLevel then
        local current, max = UnitXP("player"), UnitXPMax("player")
        local rested = GetXPExhaustion() or 0
        if max and max > 0 then
            tip:AddDoubleLine(JugoUI.T("Experience:"), ("%s / %s (%.1f%%)"):format(
                FormatNumber(current), FormatNumber(max), current / max * 100), 1, 1, 1, 0.58, 0, 0.55)
            tip:AddDoubleLine(JugoUI.T("Remaining:"), FormatNumber(max - current), 1, 1, 1, 1, 1, 1)
            if rested > 0 then
                tip:AddDoubleLine(JugoUI.T("Rested XP:"), ("%s (%.1f%%)"):format(
                    FormatNumber(rested), rested / max * 100), 1, 1, 1, 0, 0.39, 0.88)
            end
        end
    else
        tip:AddLine(JugoUI.T("Maximum level reached!"), 0, 1, 0)
    end

    tip:AddLine(" ")
    local data = WatchedFaction()
    if data then
        local rep = RepProgress(data)
        local c = rep.color
        tip:AddDoubleLine(JugoUI.T("Faction:"), rep.name, 1, 1, 1, c[1], c[2], c[3])
        if rep.standing then
            tip:AddDoubleLine(JugoUI.T("Standing:"), STANDING_NAMES[rep.standing] or "Unknown", 1, 1, 1, c[1], c[2], c[3])
        end
        tip:AddDoubleLine(JugoUI.T("Progress:"), ("%d / %d"):format(rep.current, rep.max), 1, 1, 1, 1, 1, 1)
    else
        tip:AddLine(JugoUI.T("No faction watched"), 0.7, 0.7, 0.7)
    end

    tip:AddLine(" ")
    tip:AddLine(JugoUI.T("Shift+Drag to move"), 0.7, 0.7, 0.7)
    tip:AddLine(JugoUI.T("Shift+Scroll to scale"), 0.7, 0.7, 0.7)
    tip:AddLine(JugoUI.T("Ctrl+Scroll to resize width"), 0.7, 0.7, 0.7)
    tip:Show()
end

-- ---- lifecycle ------------------------------------------------------------------
-- Apply size / scale / alpha, then redraw.
function XPBar:Refresh()
    local f = self.mainFrame
    if not f then return end
    f:SetWidth(self:GetSetting("width"))
    f:SetScale(self:GetSetting("scale"))
    f:SetAlpha(self:GetSetting("alpha"))
    self:UpdateBars()
end

function XPBar:OnInitialize()
    -- Classic/MoP: drop a saved bottom position once so the top-edge default applies.
    if JugoUI.IS_CLASSIC and self:GetSetting("_posResetTop") ~= true then
        self:SetSetting("_posResetTop", true)
        self:SetSetting("position", nil)
    end
end

function XPBar:OnEnable()
    self:Build()
    self:Refresh()

    for _, event in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION",
                             "UPDATE_FACTION", "PLAYER_ENTERING_WORLD" }) do
        self:RegisterEvent(event, "QueueUpdate")
    end
    self:RegisterEvent("QUEST_LOG_UPDATE", "QueueUpdate")
    -- Retail-only events: skipped where the client doesn't know them.
    self:RegisterEventSafe("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "QueueUpdate")
    self:RegisterEventSafe("UPDATE_EXPANSION_LEVEL", "QueueUpdate")
end

function XPBar:OnDisable()
    if self.mainFrame then self.mainFrame:Hide() end
end

function XPBar:OnUpdate()
    self:Refresh()
end

-- Called by the config and by Skins.
function XPBar:ApplySettings()
    if self:Sync() then self:Refresh() end
end
