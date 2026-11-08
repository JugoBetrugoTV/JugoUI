--[[-----------------------------------------------------------------------------
Window Container
-------------------------------------------------------------------------------]]
local Type, Version = "Window", 6
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local function Window_OnMouseDown(frame)
    frame:StartMoving()
end

local function Window_OnMouseUp(frame)
    frame:StopMovingOrSizing()
end

local function CloseButton_OnClick(frame)
    frame.obj:Hide()
    frame.obj:Fire("OnClose")
end

local methods = {
    OnAcquire = function(self)
        self:SetTitle()
        self:Show()
    end,

    SetTitle = function(self, title)
        self.titletext:SetText(title or "")
    end,

    Hide = function(self)
        self.frame:Hide()
    end,

    Show = function(self)
        self.frame:Show()
    end,

    OnWidthSet = function(self, width)
        local content = self.content
        content:SetWidth(width - 20)
    end,

    OnHeightSet = function(self, height)
        local content = self.content
        content:SetHeight(height - 40)
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:Hide()
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetBackdrop({
        bgFile = [[Interface\DialogFrame\UI-DialogBox-Background]],
        edgeFile = [[Interface\DialogFrame\UI-DialogBox-Border]],
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    frame:SetBackdropColor(0, 0, 0, 1)
    frame:SetClampedToScreen(true)
    frame:SetScript("OnMouseDown", Window_OnMouseDown)
    frame:SetScript("OnMouseUp", Window_OnMouseUp)

    local closebutton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closebutton:SetPoint("TOPRIGHT", -6, -6)
    closebutton:SetScript("OnClick", CloseButton_OnClick)

    local titletext = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titletext:SetPoint("TOPLEFT", 14, -14)
    titletext:SetPoint("TOPRIGHT", -35, -14)
    titletext:SetHeight(18)
    titletext:SetJustifyH("LEFT")

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", 10, -30)
    content:SetPoint("BOTTOMRIGHT", -10, 10)

    local widget = {
        frame = frame,
        titletext = titletext,
        content = content,
        type = Type,
        children = {},
    }

    for method, func in pairs(methods) do
        widget[method] = func
    end

    for method, func in pairs(AceGUI.WidgetContainerBase) do
        widget[method] = widget[method] or func
    end

    for method, func in pairs(AceGUI.WidgetBase) do
        widget[method] = widget[method] or func
    end

    frame.obj = widget
    closebutton.obj = widget
    content.obj = widget

    return widget
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
