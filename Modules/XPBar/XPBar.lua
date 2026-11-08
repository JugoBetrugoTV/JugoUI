--[[
    JugoUI - XP/Rep Bar Module
    Experience and Reputation tracking bar
]]

local addonName, JugoUI = ...
local XPBar = JugoUI.Core:CreateModule("XPBar")
JugoUI.XPBar = XPBar

-- Defaults
local defaults = {
    enabled = true,
    showXP = true,
    showRep = true,
    showText = true,
    showRested = true,
    height = 8,
    width = 600,
    position = nil,
    scale = 1.0,
    alpha = 1.0,
    orientation = "HORIZONTAL", -- HORIZONTAL or VERTICAL
    autoHideMaxLevel = false,
}

local mainFrame, xpBar, repBar, restedBar
local isDragging = false

-- Colors
local colors = {
    xp = {0.58, 0.0, 0.55, 1.0},        -- Purple for XP
    rested = {0.0, 0.39, 0.88, 0.5},    -- Blue for rested (semi-transparent)
    rep = {
        [1] = {0.8, 0.13, 0.13, 1.0},   -- Hated - Red
        [2] = {0.8, 0.26, 0.13, 1.0},   -- Hostile - Dark Orange
        [3] = {0.75, 0.27, 0.0, 1.0},   -- Unfriendly - Orange
        [4] = {0.9, 0.7, 0.0, 1.0},     -- Neutral - Yellow
        [5] = {0.0, 0.6, 0.0, 1.0},     -- Friendly - Green
        [6] = {0.0, 0.7, 0.3, 1.0},     -- Honored - Light Green
        [7] = {0.0, 0.6, 0.8, 1.0},     -- Revered - Cyan
        [8] = {0.58, 0.0, 0.55, 1.0},   -- Exalted - Purple
    },
    friendship = {0.0, 0.6, 0.8, 1.0},  -- Cyan for friendships
    paragon = {1.0, 0.84, 0.0, 1.0},    -- Gold for paragon
    background = {0.1, 0.1, 0.1, 0.8},
}

-- Standing names
local standingNames = {
    [1] = "Hated",
    [2] = "Hostile",
    [3] = "Unfriendly",
    [4] = "Neutral",
    [5] = "Friendly",
    [6] = "Honored",
    [7] = "Revered",
    [8] = "Exalted",
}

function XPBar:OnInitialize()
    -- Ensure profile entry exists
    if not JugoUI.db.profile.xpbar then
        JugoUI.db.profile.xpbar = {}
    end
    self.db = JugoUI.db.profile.xpbar
    -- Ensure defaults exist
    for k, v in pairs(defaults) do
        if self.db[k] == nil then
            self.db[k] = v
        end
    end
    -- On Classic/MoP the default bottom bars overlap a saved bottom position;
    -- clear the saved spot once so the top-edge default applies (XP bar moves up).
    if JugoUI.IS_CLASSIC and not self.db._posResetTop then
        self.db._posResetTop = true
        self.db.position = nil
    end
end

function XPBar:OnEnable()
    if not self.db.enabled then return end
    self:CreateBar()
    self:RegisterEvents()
    self:UpdateBars()
end

function XPBar:OnDisable()
    if mainFrame then
        mainFrame:Hide()
    end
end

function XPBar:CreateBar()
    if mainFrame then
        mainFrame:Show()
        return
    end

    -- Main container frame
    mainFrame = CreateFrame("Frame", "JugoUI_XPBar", UIParent, "BackdropTemplate")
    mainFrame:SetSize(self.db.width, self.db.height * 2 + 2)
    mainFrame:SetScale(self.db.scale)
    mainFrame:SetAlpha(self.db.alpha)
    mainFrame:SetFrameStrata("MEDIUM")
    mainFrame:SetClampedToScreen(true)

    -- Position. On Classic/MoP the bottom is occupied by the Blizzard bars, so
    -- FORCE the XP bar to the top edge regardless of any (flaky) saved position.
    -- Retail keeps the user's saved spot.
    if self.db.position and not JugoUI.IS_CLASSIC then
        mainFrame:SetPoint(self.db.position.point, UIParent, self.db.position.relativePoint, self.db.position.x, self.db.position.y)
    else
        mainFrame:SetPoint("TOP", UIParent, "TOP", 0, 0)
    end

    -- Background
    mainFrame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    mainFrame:SetBackdropColor(unpack(colors.background))
    mainFrame:SetBackdropBorderColor(0, 0, 0, 1)

    -- XP Bar container
    local xpContainer = CreateFrame("Frame", nil, mainFrame)
    xpContainer:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 1, -1)
    xpContainer:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -1, -1)
    xpContainer:SetHeight(self.db.height)

    -- Rested XP bar (background layer)
    restedBar = CreateFrame("StatusBar", nil, xpContainer)
    restedBar:SetAllPoints()
    -- Use custom high-quality rested XP bar texture
    restedBar:SetStatusBarTexture(JugoUI.Media.textures.xpBarRested or "Interface\\TargetingFrame\\UI-StatusBar")
    restedBar:SetStatusBarColor(unpack(colors.rested))
    restedBar:SetMinMaxValues(0, 1)
    restedBar:SetValue(0)

    -- XP bar (foreground layer)
    xpBar = CreateFrame("StatusBar", nil, xpContainer)
    xpBar:SetAllPoints()
    -- Use custom high-quality XP bar texture
    xpBar:SetStatusBarTexture(JugoUI.Media.textures.xpBar or "Interface\\TargetingFrame\\UI-StatusBar")
    xpBar:SetStatusBarColor(unpack(colors.xp))
    xpBar:SetMinMaxValues(0, 1)
    xpBar:SetValue(0)
    xpBar:SetFrameLevel(restedBar:GetFrameLevel() + 1)

    -- XP text
    xpBar.text = xpBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    xpBar.text:SetPoint("CENTER", xpBar, "CENTER", 0, 0)
    xpBar.text:SetTextColor(1, 1, 1, 1)
    xpBar.text:SetShadowOffset(1, -1)

    -- Rep Bar container
    local repContainer = CreateFrame("Frame", nil, mainFrame)
    repContainer:SetPoint("BOTTOMLEFT", mainFrame, "BOTTOMLEFT", 1, 1)
    repContainer:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -1, 1)
    repContainer:SetHeight(self.db.height)

    -- Reputation bar
    repBar = CreateFrame("StatusBar", nil, repContainer)
    repBar:SetAllPoints()
    repBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    repBar:SetStatusBarColor(0.5, 0.5, 0.5, 1)
    repBar:SetMinMaxValues(0, 1)
    repBar:SetValue(0)

    -- Rep text
    repBar.text = repBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    repBar.text:SetPoint("CENTER", repBar, "CENTER", 0, 0)
    repBar.text:SetTextColor(1, 1, 1, 1)
    repBar.text:SetShadowOffset(1, -1)

    -- Store references
    self.mainFrame = mainFrame
    self.xpBar = xpBar
    self.repBar = repBar
    self.restedBar = restedBar
    self.xpContainer = xpContainer
    self.repContainer = repContainer

    -- Make moveable
    mainFrame:EnableMouse(true)
    mainFrame:SetMovable(true)
    mainFrame:RegisterForDrag("LeftButton")

    mainFrame:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then
            isDragging = true
            self:StartMoving()
        end
    end)

    mainFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        isDragging = false
        XPBar:SavePosition()
    end)

    -- Tooltip
    mainFrame:SetScript("OnEnter", function(self)
        XPBar:ShowTooltip()
    end)

    mainFrame:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
    end)

    -- Mouse wheel for resize
    mainFrame:EnableMouseWheel(true)
    mainFrame:SetScript("OnMouseWheel", function(self, delta)
        if IsShiftKeyDown() then
            -- Scale
            local newScale = XPBar.db.scale + (delta * 0.1)
            newScale = math.max(0.5, math.min(2.0, newScale))
            XPBar.db.scale = newScale
            mainFrame:SetScale(newScale)
        elseif IsControlKeyDown() then
            -- Width
            local newWidth = XPBar.db.width + (delta * 50)
            newWidth = math.max(200, math.min(1200, newWidth))
            XPBar.db.width = newWidth
            mainFrame:SetWidth(newWidth)
        end
    end)

    self:UpdateVisibility()
end

function XPBar:SavePosition()
    local point, _, relativePoint, x, y = mainFrame:GetPoint()
    self.db.position = {
        point = point,
        relativePoint = relativePoint,
        x = x,
        y = y,
    }
end

function XPBar:RegisterEvents()
    mainFrame:RegisterEvent("PLAYER_XP_UPDATE")
    mainFrame:RegisterEvent("PLAYER_LEVEL_UP")
    mainFrame:RegisterEvent("UPDATE_EXHAUSTION")
    mainFrame:RegisterEvent("UPDATE_FACTION")
    mainFrame:RegisterEvent("QUEST_LOG_UPDATE")
    mainFrame:RegisterEvent("PLAYER_ENTERING_WORLD")

    if C_Reputation and C_Reputation.GetWatchedFactionData then
        -- Retail-only events: register only where they exist (Classic/MoP lack them).
        JugoUI.RegEvent(mainFrame, "MAJOR_FACTION_RENOWN_LEVEL_CHANGED")
        JugoUI.RegEvent(mainFrame, "UPDATE_EXPANSION_LEVEL")
    end

    mainFrame:SetScript("OnEvent", function(self, event, ...)
        XPBar:UpdateBars()
    end)
end

function XPBar:UpdateBars()
    self:UpdateXPBar()
    self:UpdateRepBar()
    self:UpdateVisibility()
end

function XPBar:UpdateXPBar()
    if not xpBar then return end

    local level = UnitLevel("player")
    local maxLevel = GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion() or MAX_PLAYER_LEVEL or 80

    -- At max level there is no XP -> always hide the XP portion (the old
    -- "0 / 100.00M (0.0%)" placeholder was meaningless). Rep bar expands to
    -- full height; if auto-hide is on, the whole bar is hidden.
    if level >= maxLevel then
        self.xpContainer:Hide()
        self.repContainer:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 1, -1)
        if self.db.autoHideMaxLevel and mainFrame then mainFrame:Hide() end
        return
    else
        self.xpContainer:Show()
        self.repContainer:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 1, -(self.db.height + 1))
    end

    local currentXP = UnitXP("player")
    local maxXP = UnitXPMax("player")
    local restedXP = GetXPExhaustion() or 0

    if maxXP > 0 then
        xpBar:SetMinMaxValues(0, maxXP)
        xpBar:SetValue(currentXP)

        -- Rested bar shows current + rested
        if self.db.showRested and restedXP > 0 then
            restedBar:SetMinMaxValues(0, maxXP)
            restedBar:SetValue(math.min(currentXP + restedXP, maxXP))
            restedBar:Show()
        else
            restedBar:Hide()
        end

        -- Text
        if self.db.showText then
            local percent = (currentXP / maxXP) * 100
            local remaining = maxXP - currentXP
            local restedText = ""
            if restedXP > 0 then
                restedText = string.format(" |cff0066ff(+%s rested)|r", self:FormatNumber(restedXP))
            end
            xpBar.text:SetText(string.format("XP: %s / %s (%.1f%%)%s",
                self:FormatNumber(currentXP),
                self:FormatNumber(maxXP),
                percent,
                restedText
            ))
            xpBar.text:Show()
        else
            xpBar.text:Hide()
        end
    end
end

function XPBar:UpdateRepBar()
    if not repBar then return end

    -- Try new API first (Dragonflight+)
    local factionData
    if C_Reputation and C_Reputation.GetWatchedFactionData then
        factionData = C_Reputation.GetWatchedFactionData()
    end

    if factionData then
        local name = factionData.name
        local standing = factionData.reaction
        local barMin = factionData.currentReactionThreshold or 0
        local barMax = factionData.nextReactionThreshold or 1
        local barValue = factionData.currentStanding or 0
        local factionID = factionData.factionID

        -- Check for friendship reputation
        local friendInfo = factionID and C_GossipInfo and C_GossipInfo.GetFriendshipReputation and C_GossipInfo.GetFriendshipReputation(factionID)

        -- Check for major faction (Renown)
        local majorFactionData = factionID and C_MajorFactions and C_MajorFactions.GetMajorFactionData and C_MajorFactions.GetMajorFactionData(factionID)

        if majorFactionData and majorFactionData.renownLevel then
            -- Renown reputation
            local renownLevel = majorFactionData.renownLevel
            local renownProgress = C_MajorFactions.GetRenownLevels and #C_MajorFactions.GetRenownLevels(factionID) or 0

            repBar:SetMinMaxValues(0, majorFactionData.renownLevelThreshold or 1)
            repBar:SetValue(majorFactionData.renownReputationEarned or 0)
            repBar:SetStatusBarColor(0.0, 0.6, 0.8, 1.0) -- Cyan for renown

            if self.db.showText then
                repBar.text:SetText(string.format("%s - Renown %d (%d / %d)",
                    name,
                    renownLevel,
                    majorFactionData.renownReputationEarned or 0,
                    majorFactionData.renownLevelThreshold or 1
                ))
            end
        elseif friendInfo and friendInfo.friendshipFactionID and friendInfo.friendshipFactionID > 0 then
            -- Friendship reputation
            local friendStanding = friendInfo.standing or 0
            local friendThreshold = friendInfo.nextThreshold or friendInfo.maxRep or 1
            local friendCurrent = friendInfo.standing or 0

            repBar:SetMinMaxValues(0, friendThreshold)
            repBar:SetValue(friendCurrent)
            repBar.text:SetText(string.format("%s - %s", name, friendInfo.reaction or "Friend"))
            repBar:SetStatusBarColor(unpack(colors.friendship))
        else
            -- Standard reputation
            local currentValue = barValue - barMin
            local maxValue = barMax - barMin

            if maxValue <= 0 then maxValue = 1 end

            repBar:SetMinMaxValues(0, maxValue)
            repBar:SetValue(currentValue)

            local color = colors.rep[standing] or {0.5, 0.5, 0.5, 1.0}
            repBar:SetStatusBarColor(unpack(color))

            if self.db.showText then
                local standingName = standingNames[standing] or "Unknown"
                local percent = (currentValue / maxValue) * 100
                repBar.text:SetText(string.format("%s - %s (%d / %d) %.1f%%",
                    name,
                    standingName,
                    currentValue,
                    maxValue,
                    percent
                ))
            end
        end

        repBar.text:Show()
        self.repContainer:Show()
    else
        -- No watched faction
        if self.db.showText then
            repBar.text:SetText("No faction watched")
        end
        repBar:SetValue(0)
        repBar:SetStatusBarColor(0.5, 0.5, 0.5, 1)
    end
end

function XPBar:UpdateVisibility()
    if not mainFrame then return end

    -- Show/hide based on settings
    local showXP = self.db.showXP
    local showRep = self.db.showRep

    if self.xpContainer then
        if showXP then
            self.xpContainer:Show()
        else
            self.xpContainer:Hide()
        end
    end

    if self.repContainer then
        if showRep then
            self.repContainer:Show()
        else
            self.repContainer:Hide()
        end
    end

    -- Adjust frame height based on what's visible
    local height = 2 -- Border
    if showXP then height = height + self.db.height end
    if showRep then height = height + self.db.height end
    if showXP and showRep then height = height + 1 end -- Gap between bars

    mainFrame:SetHeight(math.max(height, self.db.height + 2))
end

function XPBar:ShowTooltip()
    GameTooltip:SetOwner(mainFrame, "ANCHOR_TOP")
    GameTooltip:ClearLines()
    GameTooltip:AddLine("JugoUI XP/Rep Bar", 1, 0.82, 0)
    GameTooltip:AddLine(" ")

    -- XP Info
    local level = UnitLevel("player")
    local maxLevel = GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion() or MAX_PLAYER_LEVEL or 80
    local currentXP = UnitXP("player")
    local maxXP = UnitXPMax("player")
    local restedXP = GetXPExhaustion() or 0

    GameTooltip:AddDoubleLine("Level:", level .. " / " .. maxLevel, 1, 1, 1, 1, 1, 1)

    if level < maxLevel then
        local remaining = maxXP - currentXP
        local percent = (currentXP / maxXP) * 100

        GameTooltip:AddDoubleLine("Experience:", string.format("%s / %s (%.1f%%)",
            self:FormatNumber(currentXP), self:FormatNumber(maxXP), percent), 1, 1, 1, 0.58, 0, 0.55)
        GameTooltip:AddDoubleLine("Remaining:", self:FormatNumber(remaining), 1, 1, 1, 1, 1, 1)

        if restedXP > 0 then
            local restedPercent = (restedXP / maxXP) * 100
            GameTooltip:AddDoubleLine("Rested XP:", string.format("%s (%.1f%%)",
                self:FormatNumber(restedXP), restedPercent), 1, 1, 1, 0, 0.39, 0.88)
        end
    else
        GameTooltip:AddLine("Maximum level reached!", 0, 1, 0)
    end

    GameTooltip:AddLine(" ")

    -- Reputation Info
    local factionData
    if C_Reputation and C_Reputation.GetWatchedFactionData then
        factionData = C_Reputation.GetWatchedFactionData()
    end

    if factionData then
        local name = factionData.name
        local standing = factionData.reaction
        local barMin = factionData.currentReactionThreshold or 0
        local barMax = factionData.nextReactionThreshold or 1
        local barValue = factionData.currentStanding or 0

        local standingName = standingNames[standing] or "Unknown"
        local currentValue = barValue - barMin
        local maxValue = barMax - barMin
        if maxValue <= 0 then maxValue = 1 end

        local color = colors.rep[standing] or {0.5, 0.5, 0.5}

        GameTooltip:AddDoubleLine("Faction:", name, 1, 1, 1, color[1], color[2], color[3])
        GameTooltip:AddDoubleLine("Standing:", standingName, 1, 1, 1, color[1], color[2], color[3])
        GameTooltip:AddDoubleLine("Progress:", string.format("%d / %d", currentValue, maxValue), 1, 1, 1, 1, 1, 1)
    else
        GameTooltip:AddLine("No faction watched", 0.7, 0.7, 0.7)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Shift+Drag to move", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Shift+Scroll to scale", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Ctrl+Scroll to resize width", 0.7, 0.7, 0.7)

    GameTooltip:Show()
end

function XPBar:FormatNumber(num)
    if num >= 1000000 then
        return string.format("%.2fM", num / 1000000)
    elseif num >= 1000 then
        return string.format("%.1fK", num / 1000)
    else
        return tostring(num)
    end
end

function XPBar:Refresh()
    if mainFrame then
        mainFrame:SetWidth(self.db.width)
        mainFrame:SetScale(self.db.scale)
        mainFrame:SetAlpha(self.db.alpha)

        if self.xpContainer then
            self.xpContainer:SetHeight(self.db.height)
        end
        if self.repContainer then
            self.repContainer:SetHeight(self.db.height)
        end

        self:UpdateBars()
    end
end

function XPBar:ResetPosition()
    self.db.position = nil
    if mainFrame then
        mainFrame:ClearAllPoints()
        mainFrame:SetPoint("TOP", UIParent, "TOP", 0, 0)
    end
end

-- Apply settings (called from Config)
function XPBar:ApplySettings()
    self.db = JugoUI.db.profile.xpbar
    if not self.db then return end
    self:Refresh()
end

-- Initialize on login
local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:SetScript("OnEvent", function()
    C_Timer.After(1.5, function()
        XPBar:OnInitialize()
        if XPBar.db and XPBar.db.enabled then
            XPBar:OnEnable()
        end
    end)
end)
