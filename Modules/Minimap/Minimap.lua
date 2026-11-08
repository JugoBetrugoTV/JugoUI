-- JugoUI Minimap
-- Clean square minimap with modern styling

local ADDON_NAME, JugoUI = ...

local MinimapMod = JugoUI.Core:CreateModule("Minimap")
JugoUI.Minimap = MinimapMod

-- Register module immediately
JugoUI.Core:RegisterModule("Minimap", MinimapMod)

-- Get theme color (uses centralized utility)
local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

-- Default settings
local defaults = {
    enabled = true,
    size = 180,
    scale = 1.0,
    hideBorder = false,
    showClock = true,
    showZone = true,
    showCoords = true,
    showRealTime = false,
    squareShape = true,
    hideTracking = true,
    hideMail = false,
    hideCalendar = true,
    hideGarrison = true,
    position = nil,
}

-- Initialize the module
function MinimapMod:OnInitialize()
    -- Ensure db table exists with defaults
    if not JugoUI.db.profile.minimap or type(JugoUI.db.profile.minimap) ~= "table" then
        JugoUI.db.profile.minimap = {}
    end

    -- Apply defaults for missing keys
    for key, value in pairs(defaults) do
        if JugoUI.db.profile.minimap[key] == nil then
            JugoUI.db.profile.minimap[key] = value
        end
    end

    self.db = JugoUI.db.profile.minimap
end

-- Enable the module
function MinimapMod:OnEnable()
    self.enabled = true
    self:SetupMinimap()
end

-- Disable the module
function MinimapMod:OnDisable()
    self.enabled = false
end

-- Apply settings (called when settings change) - REALTIME
function MinimapMod:ApplySettings()
    if not self.enabled then return end

    local minimap = _G.Minimap
    if not minimap then return end

    -- Re-read db in case it changed
    self.db = JugoUI.db.profile.minimap

    -- Apply size
    local size = self.db.size or 180
    minimap:SetSize(size, size)

    -- Apply scale
    local scale = self.db.scale or 1.0
    minimap:SetScale(scale)

    -- Always square shape
    minimap:SetMaskTexture("Interface\\ChatFrame\\ChatFrameBackground")

    -- Get theme color for borders
    local tr, tg, tb, ta = GetThemeColor()

    -- Border visibility and color
    if minimap.JugoBorder then
        if self.db.hideBorder then
            minimap.JugoBorder:Hide()
            if minimap.JugoGlow then minimap.JugoGlow:Hide() end
        else
            minimap.JugoBorder:Show()
            minimap.JugoBorder:SetBackdropBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)
            if minimap.JugoGlow then
                minimap.JugoGlow:Show()
                minimap.JugoGlow:SetBackdropBorderColor(tr, tg, tb, 0.4)
            end
        end
    end

    -- Apply theme color to info bar and zone frame
    if self.infoBar then
        self.infoBar:SetBackdropBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)
    end
    if self.zoneFrame then
        self.zoneFrame:SetBackdropBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)
    end

    -- Zone text visibility
    if self.zoneFrame then
        if self.db.showZone then
            self.zoneFrame:Show()
        else
            self.zoneFrame:Hide()
        end
    end

    -- Info bar (coordinates + clock)
    if self.infoBar then
        local showBar = self.db.showCoords or self.db.showClock
        if showBar then
            self.infoBar:Show()
        else
            self.infoBar:Hide()
        end

        -- Coords visibility
        if self.coordsText then
            if self.db.showCoords then
                self.coordsText:Show()
            else
                self.coordsText:Hide()
            end
        end

        -- Clock visibility
        if self.clockText then
            if self.db.showClock then
                self.clockText:Show()
            else
                self.clockText:Hide()
            end
        end

        -- Separator visibility
        if self.separator then
            if self.db.showCoords and self.db.showClock then
                self.separator:Show()
            else
                self.separator:Hide()
            end
        end
    end

    -- Update info bar and zone frame sizes to match minimap
    if self.infoBar then
        self.infoBar:SetWidth(size)
    end
    if self.zoneFrame then
        self.zoneFrame:SetWidth(size)
        if self.zoneText then
            self.zoneText:SetWidth(size - 10)
        end
    end

    -- Re-apply the per-element toggles (tracking / calendar / garrison / mail),
    -- otherwise those checkboxes would only take effect after a reload.
    if self.minimapSetup then
        self:HideBlizzardElements()
    end

    -- Update minimap button position
    if JugoUI.MinimapButton then
        JugoUI.MinimapButton:UpdatePosition()
    end
end

-- Setup minimap
function MinimapMod:SetupMinimap()
    local minimap = _G.Minimap
    if not minimap then return end

    -- Apply initial size
    local size = self.db.size or 180
    minimap:SetSize(size, size)

    -- Make it movable with shift+drag
    minimap:SetMovable(true)
    minimap:EnableMouse(true)
    minimap:RegisterForDrag("LeftButton")

    minimap:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() and not InCombatLockdown() then
            self:StartMoving()
        end
    end)

    minimap:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        JugoUI.db.profile.minimap.position = {point, relPoint, x, y}
    end)

    -- Restore position
    local pos = self.db.position
    if pos then
        minimap:ClearAllPoints()
        minimap:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    end

    -- Apply scale
    local scale = self.db.scale or 1.0
    minimap:SetScale(scale)

    -- Always square shape
    minimap:SetMaskTexture("Interface\\ChatFrame\\ChatFrameBackground")

    -- Get theme color
    local tr, tg, tb, ta = GetThemeColor()

    -- Create custom styling with soft shadows (no hard borders)
    if not minimap.JugoBorder then
        -- Soft outer shadow
        local shadowTex = minimap:CreateTexture(nil, "BACKGROUND", nil, -3)
        shadowTex:SetPoint("TOPLEFT", -10, 10)
        shadowTex:SetPoint("BOTTOMRIGHT", 10, -10)
        shadowTex:SetTexture(JugoUI.Media.textures.hqShadow or JugoUI.Media.textures.glow)
        shadowTex:SetVertexColor(0, 0, 0, 0.6)
        minimap.JugoShadowTex = shadowTex

        -- Theme glow (subtle)
        local glowTex = minimap:CreateTexture(nil, "BACKGROUND", nil, -2)
        glowTex:SetPoint("TOPLEFT", -5, 5)
        glowTex:SetPoint("BOTTOMRIGHT", 5, -5)
        glowTex:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow)
        glowTex:SetVertexColor(tr, tg, tb, 0.2)
        minimap.JugoGlowTex = glowTex

        -- Clean backdrop (no border)
        local border = CreateFrame("Frame", nil, minimap, "BackdropTemplate")
        border:SetPoint("TOPLEFT", -2, 2)
        border:SetPoint("BOTTOMRIGHT", 2, -2)
        border:SetFrameLevel(math.max(1, minimap:GetFrameLevel() - 1))
        border:SetBackdrop({
            bgFile = JugoUI.Media.textures.hqPanelBG or "Interface\\Buttons\\WHITE8X8",
        })
        border:SetBackdropColor(0.02, 0.02, 0.04, 0.9)
        minimap.JugoBorder = border

        -- Top gradient accent
        local topGrad = border:CreateTexture(nil, "OVERLAY", nil, 7)
        topGrad:SetHeight(3)
        topGrad:SetPoint("TOPLEFT", 0, 0)
        topGrad:SetPoint("TOPRIGHT", 0, 0)
        topGrad:SetTexture("Interface\\Buttons\\WHITE8X8")
        JugoUI.Util.SetGradient(topGrad, "VERTICAL", tr, tg, tb, 0.5, tr, tg, tb, 0)

        -- Corner accents (subtle)
        local corners = {"TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT"}
        for _, corner in ipairs(corners) do
            local cornerTex = border:CreateTexture(nil, "OVERLAY", nil, 6)
            cornerTex:SetSize(10, 10)
            local xOff = corner:find("LEFT") and 0 or 0
            local yOff = corner:find("TOP") and 0 or 0
            cornerTex:SetPoint(corner, xOff, yOff)
            cornerTex:SetTexture(JugoUI.Media.textures.hqCorner or "Interface\\Buttons\\WHITE8X8")
            cornerTex:SetVertexColor(tr, tg, tb, 0.3)
        end

        minimap.JugoGlow = border -- For compatibility with ApplySettings
    end

    -- Apply border visibility
    if self.db.hideBorder then
        minimap.JugoBorder:Hide()
        if minimap.JugoGlow then minimap.JugoGlow:Hide() end
    end

    -- Hide Blizzard elements
    self.minimapSetup = true
    self:HideBlizzardElements()

    -- Enable mouse wheel zoom
    minimap:EnableMouseWheel(true)
    minimap:SetScript("OnMouseWheel", function(self, delta)
        if delta > 0 then
            Minimap_ZoomIn()
        else
            Minimap_ZoomOut()
        end
    end)

    -- Right-click for tracking
    minimap:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            if MiniMapTrackingDropDown then
                ToggleDropDownMenu(1, nil, MiniMapTrackingDropDown, self, 0, 0)
            end
        elseif button == "MiddleButton" then
            if ToggleCalendar then ToggleCalendar() end
        end
    end)

    -- Create info bar below minimap (coordinates + clock in one bar)
    self:CreateInfoBar()

    -- Create zone text above minimap
    self:CreateZoneText()

    -- Position addon buttons along square edge
    self:RepositionAddonButtons()

    -- Apply all settings after creation
    self:ApplySettings()
end

-- Reposition addon buttons to follow square minimap edge
function MinimapMod:RepositionAddonButtons()
    local minimap = _G.Minimap
    if not minimap then return end

    local size = self.db.size or 180
    local buttonSize = 24
    local padding = 2

    -- Collect all addon buttons around minimap
    local buttons = {}
    for _, child in ipairs({minimap:GetChildren()}) do
        if child:IsObjectType("Button") and child ~= self.hideButton then
            local name = child:GetName()
            -- Skip our own elements and Blizzard elements we hide
            if name and not name:find("JugoUI") and not name:find("Minimap") then
                table.insert(buttons, child)
            end
        end
    end

    -- Also check for LibDBIcon buttons
    if LibStub then
        local LDB = LibStub:GetLibrary("LibDataBroker-1.1", true)
        local LDBIcon = LibStub:GetLibrary("LibDBIcon-1.0", true)
        if LDBIcon then
            local iconList = LDBIcon:GetButtonList()
            if iconList then
                for _, name in ipairs(iconList) do
                    local btn = LDBIcon:GetMinimapButton(name)
                    if btn and not tContains(buttons, btn) then
                        table.insert(buttons, btn)
                    end
                end
            end
        end
    end

    -- Position buttons along the top edge of the minimap
    local startX = -size/2 + buttonSize/2 + padding
    local topY = size/2 - buttonSize/2 - padding

    for i, btn in ipairs(buttons) do
        btn:ClearAllPoints()
        -- Position along top edge, then right edge, then bottom, then left
        local index = i - 1
        local perSide = math.floor(size / (buttonSize + padding))

        if index < perSide then
            -- Top edge (left to right)
            btn:SetPoint("CENTER", minimap, "CENTER", startX + index * (buttonSize + padding), topY)
        elseif index < perSide * 2 then
            -- Right edge (top to bottom)
            local rightIndex = index - perSide
            btn:SetPoint("CENTER", minimap, "CENTER", size/2 - buttonSize/2 - padding, topY - rightIndex * (buttonSize + padding))
        elseif index < perSide * 3 then
            -- Bottom edge (right to left)
            local bottomIndex = index - perSide * 2
            btn:SetPoint("CENTER", minimap, "CENTER", size/2 - buttonSize/2 - padding - bottomIndex * (buttonSize + padding), -size/2 + buttonSize/2 + padding)
        else
            -- Left edge (bottom to top)
            local leftIndex = index - perSide * 3
            btn:SetPoint("CENTER", minimap, "CENTER", -size/2 + buttonSize/2 + padding, -size/2 + buttonSize/2 + padding + leftIndex * (buttonSize + padding))
        end
    end
end

-- Hide Blizzard elements
-- Resolve the first frame that exists -- the minimap children were renamed in
-- Retail 10.0 (MinimapCluster.*), while Classic still uses the old globals.
local function ResolveFrame(...)
    for i = 1, select("#", ...) do
        local ref = select(i, ...)
        if type(ref) == "string" then
            local f = _G[ref]
            if f then return f end
        elseif ref then
            return ref
        end
    end
end

-- Show/hide without touching events. HideBlizzardElements used to call
-- UnregisterAllEvents on everything, which cannot be undone without a reload --
-- fatal for anything the user is allowed to toggle back on.
local function SetElementShown(frame, shown)
    if not frame then return end
    if shown then
        frame:SetAlpha(1)
        frame:Show()
    else
        frame:SetAlpha(0)
        frame:Hide()
    end
end

function MinimapMod:HideBlizzardElements()
    local db = self.db or JugoUI.db.profile.minimap or {}

    -- Chrome that the square skin always replaces (never user-toggleable).
    local elements = {
        "MinimapBorder",
        "MinimapBorderTop",
        "MinimapZoomIn",
        "MinimapZoomOut",
        "MiniMapWorldMapButton",
        "MinimapNorthTag",
        "MinimapZoneTextButton",
        "MinimapZoneText",
        "MiniMapMailBorder",
        "MinimapBackdrop",
        "MiniMapInstanceDifficulty",
        "GuildInstanceDifficulty",
        "MiniMapChallengeMode",
        "TimeManagerClockButton",
    }

    for _, name in ipairs(elements) do
        local frame = _G[name]
        if frame then
            frame:SetAlpha(0)
            frame:Hide()
            if frame.UnregisterAllEvents then
                frame:UnregisterAllEvents()
            end
        end
    end

    -- Tracking button
    local tracking = ResolveFrame("MiniMapTracking", "MinimapCluster")
    if tracking == _G.MinimapCluster then tracking = MinimapCluster.Tracking end
    SetElementShown(tracking, not db.hideTracking)

    -- Calendar
    SetElementShown(ResolveFrame("GameTimeFrame"), not db.hideCalendar)

    -- Garrison / expansion landing page button
    local garrison = ResolveFrame("ExpansionLandingPageMinimapButton")
    if garrison then
        if db.hideGarrison then
            garrison:SetAlpha(0)
            garrison:SetSize(1, 1)
            garrison:Hide()
        else
            garrison:SetAlpha(1)
            garrison:SetSize(36, 36)
            garrison:Show()
        end
    end

    -- Reposition queue status button to bottom of minimap
    if QueueStatusMinimapButton then
        QueueStatusMinimapButton:ClearAllPoints()
        QueueStatusMinimapButton:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMLEFT", 2, 2)
        QueueStatusMinimapButton:SetScale(0.8)
    end

    -- Mail icon: repositioned into the minimap corner, shown unless hidden.
    local mail = ResolveFrame("MiniMapMailFrame")
    if not mail and MinimapCluster and MinimapCluster.IndicatorFrame then
        mail = MinimapCluster.IndicatorFrame.MailFrame
    end
    if mail then
        mail:ClearAllPoints()
        mail:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", -2, 2)
        mail:SetScale(0.9)
        SetElementShown(mail, not db.hideMail)
    end
end

-- Create combined info bar (coordinates and clock side by side)
function MinimapMod:CreateInfoBar()
    if self.infoBar then return end

    local size = self.db.size or 180

    local infoBar = CreateFrame("Frame", nil, Minimap, "BackdropTemplate")
    infoBar:SetSize(size, 18)
    infoBar:SetPoint("TOP", Minimap, "BOTTOM", 0, -4)
    infoBar:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    infoBar:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    infoBar:SetBackdropBorderColor(0.1, 0.1, 0.1, 1)
    self.infoBar = infoBar

    -- Coordinates on the left
    local coordsText = infoBar:CreateFontString(nil, "OVERLAY")
    coordsText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    coordsText:SetPoint("LEFT", 6, 0)
    coordsText:SetTextColor(0.7, 0.9, 0.7)
    self.coordsText = coordsText

    -- Separator
    local sep = infoBar:CreateTexture(nil, "OVERLAY")
    sep:SetSize(1, 12)
    sep:SetPoint("CENTER", 0, 0)
    sep:SetColorTexture(0.3, 0.3, 0.3, 0.5)
    self.separator = sep

    -- Clock on the right
    local clockText = infoBar:CreateFontString(nil, "OVERLAY")
    clockText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    clockText:SetPoint("RIGHT", -6, 0)
    clockText:SetTextColor(0.9, 0.9, 0.9)
    self.clockText = clockText

    -- Update function
    infoBar:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed >= 0.2 then
            self.elapsed = 0

            -- Update coordinates
            if MinimapMod.db.showCoords and MinimapMod.coordsText:IsShown() then
                local map = C_Map.GetBestMapForUnit("player")
                if map then
                    local pos = C_Map.GetPlayerMapPosition(map, "player")
                    if pos then
                        MinimapMod.coordsText:SetFormattedText("%.1f, %.1f", pos.x * 100, pos.y * 100)
                    else
                        MinimapMod.coordsText:SetText("--")
                    end
                else
                    MinimapMod.coordsText:SetText("--")
                end
            end

            -- Update clock. "showRealTime" switches from server/game time to the
            -- computer's local clock.
            if MinimapMod.db.showClock and MinimapMod.clockText:IsShown() then
                if MinimapMod.db.showRealTime then
                    MinimapMod.clockText:SetText(date("%H:%M"))
                else
                    local hour, minute = GetGameTime()
                    MinimapMod.clockText:SetFormattedText("%02d:%02d", hour, minute)
                end
            end
        end
    end)

    -- Tooltip
    infoBar:EnableMouse(true)
    infoBar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("|cff00ff00JugoUI Minimap|r", 1, 1, 1)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffffffffReal Time:|r " .. date("%H:%M:%S"), 0.8, 0.8, 0.8)
        GameTooltip:AddLine("|cffffffffDate:|r " .. date("%A, %B %d"), 0.8, 0.8, 0.8)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cff888888Shift+Drag minimap to move|r", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)

    infoBar:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Click to open calendar
    infoBar:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" then
            if ToggleCalendar then ToggleCalendar() end
        end
    end)

    -- Apply initial visibility
    if not self.db.showCoords then
        coordsText:Hide()
    end
    if not self.db.showClock then
        clockText:Hide()
    end
    if not (self.db.showCoords and self.db.showClock) then
        sep:Hide()
    end
    if not self.db.showCoords and not self.db.showClock then
        infoBar:Hide()
    end
end

-- Create zone text
function MinimapMod:CreateZoneText()
    if self.zoneFrame then return end

    local size = self.db.size or 180

    local zoneFrame = CreateFrame("Frame", nil, Minimap, "BackdropTemplate")
    zoneFrame:SetSize(size, 18)
    zoneFrame:SetPoint("BOTTOM", Minimap, "TOP", 0, 4)
    zoneFrame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    zoneFrame:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    zoneFrame:SetBackdropBorderColor(0.1, 0.1, 0.1, 1)
    self.zoneFrame = zoneFrame

    local text = zoneFrame:CreateFontString(nil, "OVERLAY")
    text:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    text:SetPoint("CENTER")
    text:SetWidth(size - 10)
    text:SetJustifyH("CENTER")
    self.zoneText = text

    -- Update zone text
    local function UpdateZone()
        local zone = GetMinimapZoneText()
        local pvpType = GetZonePVPInfo()

        if pvpType == "sanctuary" then
            MinimapMod.zoneText:SetTextColor(0.4, 0.8, 0.94)
        elseif pvpType == "arena" or pvpType == "hostile" then
            MinimapMod.zoneText:SetTextColor(1, 0.1, 0.1)
        elseif pvpType == "contested" then
            MinimapMod.zoneText:SetTextColor(1, 0.7, 0)
        elseif pvpType == "friendly" then
            MinimapMod.zoneText:SetTextColor(0.1, 1, 0.1)
        else
            MinimapMod.zoneText:SetTextColor(1, 0.82, 0)
        end

        MinimapMod.zoneText:SetText(zone)
    end

    zoneFrame:RegisterEvent("ZONE_CHANGED")
    zoneFrame:RegisterEvent("ZONE_CHANGED_INDOORS")
    zoneFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    zoneFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    zoneFrame:SetScript("OnEvent", UpdateZone)

    UpdateZone()

    -- Make zone text clickable to show world map
    zoneFrame:EnableMouse(true)
    zoneFrame:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" then
            ToggleWorldMap()
        end
    end)

    zoneFrame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(GetRealZoneText(), 1, 1, 1)
        GameTooltip:AddLine("|cff888888Click to open World Map|r", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)

    zoneFrame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Apply initial visibility
    if not self.db.showZone then
        zoneFrame:Hide()
    end
end

-- JugoUI: the minimap is square. Addon minimap buttons (LibDBIcon & friends)
-- honour the GetMinimapShape() convention -- declaring SQUARE makes them slide
-- along the rectangular edge instead of orbiting an imaginary circle.
function GetMinimapShape()
    return "SQUARE"
end
