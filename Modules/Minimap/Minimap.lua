-- JugoUI Minimap -- clean square minimap with a zone bar above and a
-- coordinates / clock bar below. We restyle Blizzard's Minimap frame instead of
-- replacing it, so pings, tracking and queue status keep working.
--
-- Switching the module off hides everything JugoUI added and brings the
-- toggleable Blizzard buttons back. The square mask and the legacy chrome we
-- hid return only after a /reload (Blizzard offers no way to read them back).

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local MinimapMod = JugoUI.Core:CreateModule("Minimap", true)
JugoUI.Minimap = MinimapMod

MinimapMod.defaults = {
    enabled = true,
    size = 180,
    scale = 1.05,
    hideBorder = false,
    showClock = true,
    showZone = true,
    showCoords = true,
    showRealTime = true,
    hideTracking = false,
    hideMail = false,
    hideCalendar = false,
    hideGarrison = false,
}

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SQUARE_MASK = "Interface\\ChatFrame\\ChatFrameBackground"
local BAR_H = 18
local INFO_INTERVAL = 0.2

-- Legacy chrome the square skin always replaces (most only exist on older clients).
local CHROME = {
    "MinimapBorder", "MinimapBorderTop", "MinimapZoomIn", "MinimapZoomOut",
    "MiniMapWorldMapButton", "MinimapNorthTag", "MinimapZoneTextButton",
    "MinimapZoneText", "MiniMapMailBorder", "MinimapBackdrop",
    "MiniMapInstanceDifficulty", "GuildInstanceDifficulty", "MiniMapChallengeMode",
    "TimeManagerClockButton",
}

local function Map()
    return _G.Minimap
end

local function Media()
    return (JugoUI.Media and JugoUI.Media.textures) or {}
end

-- First existing frame of the given global names (the children were renamed in
-- Retail 10.0, Classic still uses the old globals).
local function Resolve(...)
    for i = 1, select("#", ...) do
        local f = _G[(select(i, ...))]
        if f then return f end
    end
end

-- Hide / show a Blizzard element without touching its events. Remembers whether
-- Blizzard had it shown, so bringing it back never forces a button that Blizzard
-- keeps hidden (landing page not unlocked, no new mail) onto the screen.
local function SetElementShown(frame, shown)
    if not frame then return end
    if shown then
        frame:SetAlpha(1)
        if frame.jugoSize then frame:SetSize(frame.jugoSize[1], frame.jugoSize[2]) end
        if frame.jugoWasShown then frame:Show() end
    else
        if frame.jugoWasShown == nil then
            frame.jugoWasShown = frame:IsShown() and true or false
            local w, h = frame:GetSize()
            if w and h and w > 1 then frame.jugoSize = { w, h } end
        end
        frame:SetAlpha(0)
        frame:Hide()
    end
end

local function MakeBar(parent, point, relPoint, y)
    local bar = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    bar:SetHeight(BAR_H)
    bar:SetPoint(point, parent, relPoint, 0, y)
    bar:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    bar:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    bar:SetBackdropBorderColor(0.1, 0.1, 0.1, 1)
    return bar
end

-- ---- construction (once) ---------------------------------------------------------------
function MinimapMod:BuildDecor()
    local minimap = Map()
    local tex = Media()
    local decor = {}
    self.decor = decor

    decor.shadow = minimap:CreateTexture(nil, "BACKGROUND", nil, -3)
    decor.shadow:SetPoint("TOPLEFT", -10, 10)
    decor.shadow:SetPoint("BOTTOMRIGHT", 10, -10)
    decor.shadow:SetTexture(tex.hqShadow or tex.glow)
    decor.shadow:SetVertexColor(0, 0, 0, 0)   -- flat style: no shadow

    decor.glow = minimap:CreateTexture(nil, "BACKGROUND", nil, -2)
    decor.glow:SetPoint("TOPLEFT", -5, 5)
    decor.glow:SetPoint("BOTTOMRIGHT", 5, -5)
    decor.glow:SetTexture(tex.hqGlow or tex.glow)

    local border = CreateFrame("Frame", nil, minimap, "BackdropTemplate")
    border:SetPoint("TOPLEFT", -2, 2)
    border:SetPoint("BOTTOMRIGHT", 2, -2)
    border:SetFrameLevel(math.max(1, minimap:GetFrameLevel() - 1))
    border:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    border:SetBackdropColor(0.05, 0.055, 0.065, 0.95)
    border:SetBackdropBorderColor(unpack(JugoUI.Surface.border))
    decor.border = border

    decor.topGrad = border:CreateTexture(nil, "OVERLAY", nil, 7)
    decor.topGrad:SetHeight(JugoUI.Px(1))
    decor.topGrad:SetPoint("TOPLEFT")
    decor.topGrad:SetPoint("TOPRIGHT")
    decor.topGrad:SetTexture(WHITE)

    decor.corners = {}
    for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local c = border:CreateTexture(nil, "OVERLAY", nil, 6)
        c:SetSize(10, 10)
        c:SetPoint(corner)
        c:SetColorTexture(0, 0, 0, 0)   -- flat style: no corner ornaments
        c:Hide()
        decor.corners[#decor.corners + 1] = c
    end
end

function MinimapMod:BuildInfoBar()
    local bar = MakeBar(Map(), "TOP", "BOTTOM", -4)
    self.infoBar = bar

    self.coordsText = bar:CreateFontString(nil, "OVERLAY")
    self.coordsText:SetFont(FONT, 11, "")
    self.coordsText:SetPoint("LEFT", 6, 0)
    self.coordsText:SetTextColor(0.7, 0.9, 0.7)

    self.separator = bar:CreateTexture(nil, "OVERLAY")
    self.separator:SetSize(1, 12)
    self.separator:SetPoint("CENTER")
    self.separator:SetColorTexture(0.3, 0.3, 0.3, 0.5)

    self.clockText = bar:CreateFontString(nil, "OVERLAY")
    self.clockText:SetFont(FONT, 11, "")
    self.clockText:SetPoint("RIGHT", -6, 0)
    self.clockText:SetTextColor(0.9, 0.9, 0.9)

    -- Only runs while the bar is shown; throttled.
    local acc = 0
    bar:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < INFO_INTERVAL then return end
        acc = 0
        self:UpdateInfo()
    end)

    bar:EnableMouse(true)
    bar:SetScript("OnEnter", function(frame)
        GameTooltip:SetOwner(frame, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("|cff00ff00JugoUI Minimap|r", 1, 1, 1)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(JugoUI.T("|cffffffffReal Time:|r ") .. date("%H:%M:%S"), 0.8, 0.8, 0.8)
        GameTooltip:AddLine(JugoUI.T("|cffffffffDate:|r ") .. date("%A, %B %d"), 0.8, 0.8, 0.8)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(JugoUI.T("|cff888888Shift+Drag minimap to move|r"), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and ToggleCalendar then ToggleCalendar() end
    end)
end

function MinimapMod:BuildZoneBar()
    local bar = MakeBar(Map(), "BOTTOM", "TOP", 4)
    self.zoneFrame = bar

    self.zoneText = bar:CreateFontString(nil, "OVERLAY")
    self.zoneText:SetFont(FONT, 12, "")
    self.zoneText:SetPoint("CENTER")
    self.zoneText:SetJustifyH("CENTER")

    bar:EnableMouse(true)
    bar:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and ToggleWorldMap then ToggleWorldMap() end
    end)
    bar:SetScript("OnEnter", function(frame)
        GameTooltip:SetOwner(frame, "ANCHOR_TOP")
        GameTooltip:AddLine(GetRealZoneText() or "", 1, 1, 1)
        GameTooltip:AddLine(JugoUI.T("|cff888888Click to open World Map|r"), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Mouse handling on Blizzard's frame. HookScript keeps Blizzard's own handlers
-- (left-click ping, right-click tracking); every hook checks `active` because it
-- can't be removed.
function MinimapMod:HookInput()
    local minimap = Map()
    minimap:SetMovable(true)
    minimap:EnableMouse(true)
    minimap:RegisterForDrag("LeftButton")

    minimap:HookScript("OnDragStart", function(frame)
        if self.active and IsShiftKeyDown() and not InCombatLockdown() then
            self.moving = true
            frame:StartMoving()
        end
    end)
    minimap:HookScript("OnDragStop", function(frame)
        if not self.moving then return end
        self.moving = false
        frame:StopMovingOrSizing()
        local point, relativeTo, relPoint, x, y = frame:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        local relName = relativeTo and relativeTo.GetName and relativeTo:GetName() or nil
        self:SetSetting("position", { point, relPoint, x, y, relName })
    end)
    minimap:HookScript("OnMouseUp", function(_, button)
        if self.active and button == "MiddleButton" and ToggleCalendar then ToggleCalendar() end
    end)

    -- Blizzard zooms on the wheel already; only add it where it's missing.
    if not minimap:GetScript("OnMouseWheel") then
        minimap:EnableMouseWheel(true)
        minimap:SetScript("OnMouseWheel", function(_, delta)
            if not self.active then return end
            if delta > 0 then
                if Minimap_ZoomIn then Minimap_ZoomIn() end
            elseif Minimap_ZoomOut then
                Minimap_ZoomOut()
            end
        end)
    end
end

-- ---- layout / theme / visibility -----------------------------------------------------
function MinimapMod:ApplyLayout()
    local minimap = Map()
    local size = self:GetSetting("size") or 180
    minimap:SetSize(size, size)
    minimap:SetScale(self:GetSetting("scale") or 1)
    minimap:SetMaskTexture(SQUARE_MASK)

    local pos = self:GetSetting("position")
    if type(pos) == "table" and pos[1] then
        local relativeTo = (pos[5] and _G[pos[5]]) or UIParent
        minimap:ClearAllPoints()
        minimap:SetPoint(pos[1], relativeTo, pos[2], pos[3], pos[4])
    end

    self.infoBar:SetWidth(size)
    self.zoneFrame:SetWidth(size)
    self.zoneText:SetWidth(size - 10)
end

function MinimapMod:ApplyTheme()
    local tr, tg, tb = Util.GetThemeColor()
    local d = self.decor
    d.glow:SetVertexColor(tr, tg, tb, 0)
    d.topGrad:SetColorTexture(tr, tg, tb, 0.8)   -- a single accent hairline on top
    self.infoBar:SetBackdropBorderColor(unpack(JugoUI.Surface.border))
    self.zoneFrame:SetBackdropBorderColor(unpack(JugoUI.Surface.border))
end

function MinimapMod:ApplyVisibility()
    local d = self.decor
    d.shadow:Hide()
    d.glow:Hide()
    d.border:SetShown(not self:GetSetting("hideBorder"))

    local coords, clock = self:GetSetting("showCoords"), self:GetSetting("showClock")
    self.zoneFrame:SetShown(self:GetSetting("showZone") and true or false)
    self.infoBar:SetShown((coords or clock) and true or false)
    self.coordsText:SetShown(coords and true or false)
    self.clockText:SetShown(clock and true or false)
    self.separator:SetShown((coords and clock) and true or false)
end

-- Blizzard buttons. `restore` brings the toggleable ones back (module off).
function MinimapMod:ApplyElements(restore)
    for _, name in ipairs(CHROME) do
        local frame = _G[name]
        if frame and not restore then
            frame:SetAlpha(0)
            frame:Hide()
            -- Once: keeps the frame from re-showing itself. Not undoable without a reload.
            if frame.UnregisterAllEvents and not frame.jugoSilenced then
                frame.jugoSilenced = true
                frame:UnregisterAllEvents()
            end
        end
    end

    local function hide(setting) return not restore and self:GetSetting(setting) end

    local tracking = Resolve("MiniMapTracking")
    if not tracking and _G.MinimapCluster then tracking = _G.MinimapCluster.Tracking end
    SetElementShown(tracking, not hide("hideTracking"))
    SetElementShown(Resolve("GameTimeFrame"), not hide("hideCalendar"))
    SetElementShown(Resolve("ExpansionLandingPageMinimapButton"), not hide("hideGarrison"))

    local mail = Resolve("MiniMapMailFrame")
    if not mail and _G.MinimapCluster and _G.MinimapCluster.IndicatorFrame then
        mail = _G.MinimapCluster.IndicatorFrame.MailFrame
    end
    if mail then
        if not restore then
            mail:ClearAllPoints()
            mail:SetPoint("BOTTOMRIGHT", Map(), "BOTTOMRIGHT", -2, 2)
            mail:SetScale(0.9)
        end
        if hide("hideMail") then
            SetElementShown(mail, false)
        else
            mail:SetAlpha(1)        -- Blizzard decides whether there is mail to show
            if HasNewMail and HasNewMail() then mail:Show() end
        end
    end

    local queue = _G.QueueStatusMinimapButton
    if queue and not restore then
        queue:ClearAllPoints()
        queue:SetPoint("BOTTOMLEFT", Map(), "BOTTOMLEFT", 2, 2)
        queue:SetScale(0.8)
    end
end

-- Addon buttons (LibDBIcon & friends) follow the square edge.
function MinimapMod:RepositionAddonButtons()
    local minimap = Map()
    local size = self:GetSetting("size") or 180
    local buttonSize, padding = 24, 2
    local step = buttonSize + padding

    local buttons = {}
    for _, child in ipairs({ minimap:GetChildren() }) do
        if child:IsObjectType("Button") then
            local name = child:GetName()
            if name and not name:find("JugoUI") and not name:find("Minimap") then
                buttons[#buttons + 1] = child
            end
        end
    end
    local LDBIcon = LibStub and LibStub:GetLibrary("LibDBIcon-1.0", true)
    local list = LDBIcon and LDBIcon:GetButtonList()
    if list then
        for _, name in ipairs(list) do
            local btn = LDBIcon:GetMinimapButton(name)
            if btn then
                local known = false
                for _, b in ipairs(buttons) do
                    if b == btn then known = true break end
                end
                if not known then buttons[#buttons + 1] = btn end
            end
        end
    end

    local half = size / 2 - buttonSize / 2 - padding
    local perSide = math.max(1, math.floor(size / step))
    for i, btn in ipairs(buttons) do
        local index = i - 1
        local side, n = math.floor(index / perSide), index % perSide
        local x, y
        if side == 0 then x, y = -half + n * step, half             -- top, left to right
        elseif side == 1 then x, y = half, half - n * step          -- right, top to bottom
        elseif side == 2 then x, y = half - n * step, -half         -- bottom, right to left
        else x, y = -half, -half + n * step end                     -- left, bottom to top
        btn:ClearAllPoints()
        btn:SetPoint("CENTER", minimap, "CENTER", x, y)
    end
end

-- Late-registering addons: look again shortly after login, coalesced.
function MinimapMod:QueueReposition(delay)
    if self.repositionQueued then return end
    self.repositionQueued = true
    C_Timer.After(delay or 2, function()
        self.repositionQueued = false
        if self.active then self:RepositionAddonButtons() end
    end)
end

-- ---- live info -----------------------------------------------------------------------------
function MinimapMod:UpdateInfo()
    if self:GetSetting("showCoords") then
        local text = "--"
        local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        local pos = map and C_Map.GetPlayerMapPosition(map, "player")
        -- Position is restricted (nil / secret) inside some instances.
        local x, y = pos and Util.Plain(pos.x), pos and Util.Plain(pos.y)
        if x and y then text = ("%.1f, %.1f"):format(x * 100, y * 100) end
        self.coordsText:SetText(text)
    end
    if self:GetSetting("showClock") then
        if self:GetSetting("showRealTime") then
            self.clockText:SetText(date("%H:%M"))
        else
            local hour, minute = GetGameTime()
            self.clockText:SetText(("%02d:%02d"):format(hour or 0, minute or 0))
        end
    end
end

local ZONE_COLORS = {
    sanctuary = { 0.4, 0.8, 0.94 },
    arena = { 1, 0.1, 0.1 },
    hostile = { 1, 0.1, 0.1 },
    contested = { 1, 0.7, 0 },
    friendly = { 0.1, 1, 0.1 },
}

function MinimapMod:UpdateZone()
    if not self.zoneText then return end
    local getZonePvP = (C_PvP and C_PvP.GetZonePVPInfo) or GetZonePVPInfo
    local pvpType = getZonePvP and getZonePvP()
    local c = ZONE_COLORS[pvpType] or { 1, 0.82, 0 }
    self.zoneText:SetTextColor(c[1], c[2], c[3])
    self.zoneText:SetText(GetMinimapZoneText() or "")
end

-- ---- lifecycle ---------------------------------------------------------------------------------
function MinimapMod:Refresh()
    if not (self.active and self.decor) then return end
    self:ApplyLayout()
    self:ApplyTheme()
    self:ApplyVisibility()
    self:ApplyElements(false)
    self:UpdateZone()
    self:UpdateInfo()
    if JugoUI.MinimapButton and JugoUI.MinimapButton.UpdatePosition then
        JugoUI.MinimapButton:UpdatePosition()
    end
end

function MinimapMod:OnEnable()
    local minimap = Map()
    if not minimap then return end

    if not self.decor then
        self:BuildDecor()
        self:BuildInfoBar()
        self:BuildZoneBar()
        self:HookInput()
    end
    self.active = true

    self:RegisterEvent("ZONE_CHANGED", "UpdateZone")
    self:RegisterEvent("ZONE_CHANGED_INDOORS", "UpdateZone")
    self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "UpdateZone")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnEnteringWorld")

    self:Refresh()
    self:QueueReposition(1)
end

function MinimapMod:OnEnteringWorld()
    self:UpdateZone()
    self:QueueReposition(2)
end

function MinimapMod:OnDisable()
    self.active = false
    self.moving = false
    if self.decor then
        self.decor.shadow:Hide()
        self.decor.glow:Hide()
        self.decor.border:Hide()
    end
    if self.infoBar then self.infoBar:Hide() end
    if self.zoneFrame then self.zoneFrame:Hide() end
    if Map() then self:ApplyElements(true) end
end

function MinimapMod:OnUpdate()
    self:Refresh()
end

-- Called by the config widgets and by the theme change in Skins.
function MinimapMod:ApplySettings()
    if self:Sync() then self:Refresh() end
end

-- The minimap is square. Addon minimap buttons (LibDBIcon & friends) honour the
-- GetMinimapShape() convention: declaring SQUARE makes them slide along the
-- rectangular edge instead of orbiting an imaginary circle.
function _G.GetMinimapShape()
    return MinimapMod.active and "SQUARE" or "ROUND"
end
