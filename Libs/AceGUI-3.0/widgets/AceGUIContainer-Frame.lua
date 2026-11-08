--[[-----------------------------------------------------------------------------
Frame Container
-------------------------------------------------------------------------------]]
local Type, Version = "Frame", 26
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local function Button_OnClick(frame)
    frame.obj:Hide()
    frame.obj:Fire("OnClose")
end

local function Frame_OnShow(frame)
    frame.obj:Fire("OnShow")
end

local function Frame_OnHide(frame)
    frame.obj:Fire("OnHide")
end

local function Frame_OnMouseDown(frame)
    frame:StartMoving()
    frame.obj.moving = true
end

local function Frame_OnMouseUp(frame)
    frame:StopMovingOrSizing()
    frame.obj.moving = nil
end

local function StatusBar_OnMouseDown(frame)
    frame.obj.frame:StartSizing("BOTTOMRIGHT")
    frame.obj.frame:SetUserPlaced(false)
end

local methods = {
    OnAcquire = function(self)
        self.frame:SetParent(UIParent)
        self.frame:SetFrameStrata("FULLSCREEN_DIALOG")
        self:SetTitle()
        self:SetStatusText()
        self:ApplyStatus()
        self:Show()
    end,

    OnRelease = function(self)
        self.status = nil
    end,

    SetTitle = function(self, title)
        self.titletext:SetText(title or "")
    end,

    SetStatusText = function(self, text)
        self.statustext:SetText(text or "")
    end,

    ApplyStatus = function(self)
        local status = self.status or {}
        local frame = self.frame
        self:SetWidth(status.width or 700)
        self:SetHeight(status.height or 500)
        if status.top and status.left then
            frame:ClearAllPoints()
            frame:SetPoint("TOP", UIParent, "BOTTOM", 0, status.top)
            frame:SetPoint("LEFT", UIParent, "LEFT", status.left, 0)
        else
            frame:ClearAllPoints()
            frame:SetPoint("CENTER")
        end
    end,

    SetStatusTable = function(self, status)
        self.status = status
        self:ApplyStatus()
    end,

    OnWidthSet = function(self, width)
        local content = self.content
        local contentwidth = width - 34
        if contentwidth < 0 then contentwidth = 0 end
        content:SetWidth(contentwidth)
        content.width = contentwidth
    end,

    OnHeightSet = function(self, height)
        local content = self.content
        local contentheight = height - 57
        if contentheight < 0 then contentheight = 0 end
        content:SetHeight(contentheight)
        content.height = contentheight
    end,

    Hide = function(self)
        self.frame:Hide()
    end,

    Show = function(self)
        self.frame:Show()
    end,

    EnableResize = function(self, state)
        self.sizer_se:SetShown(state)
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:Hide()
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetBackdrop({
        bgFile = [[Interface\DialogFrame\UI-DialogBox-Background]],
        edgeFile = [[Interface\DialogFrame\UI-DialogBox-Border]],
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    frame:SetBackdropColor(0, 0, 0, 1)
    frame:SetMinResize(400, 200)
    frame:SetClampedToScreen(true)
    frame:SetScript("OnShow", Frame_OnShow)
    frame:SetScript("OnHide", Frame_OnHide)

    local closebutton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closebutton:SetPoint("TOPRIGHT", -6, -6)
    closebutton:SetScript("OnClick", Button_OnClick)

    local titlebar = CreateFrame("Frame", nil, frame)
    titlebar:SetPoint("TOPLEFT", 14, -14)
    titlebar:SetPoint("TOPRIGHT", -35, -14)
    titlebar:SetHeight(20)
    titlebar:EnableMouse(true)
    titlebar:SetScript("OnMouseDown", Frame_OnMouseDown)
    titlebar:SetScript("OnMouseUp", Frame_OnMouseUp)

    local titletext = titlebar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titletext:SetPoint("TOPLEFT")
    titletext:SetPoint("TOPRIGHT")
    titletext:SetHeight(20)
    titletext:SetJustifyH("CENTER")

    local statusbg = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    statusbg:SetPoint("BOTTOMLEFT", 15, 15)
    statusbg:SetPoint("BOTTOMRIGHT", -132, 15)
    statusbg:SetHeight(24)
    statusbg:SetBackdrop({
        bgFile = [[Interface\Tooltips\UI-Tooltip-Background]],
        edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    statusbg:SetBackdropColor(0.1, 0.1, 0.1, 1)

    local statustext = statusbg:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    statustext:SetPoint("TOPLEFT", 7, -2)
    statustext:SetPoint("BOTTOMRIGHT", -7, 2)
    statustext:SetJustifyH("LEFT")

    local sizer_se = CreateFrame("Frame", nil, frame)
    sizer_se:SetPoint("BOTTOMRIGHT")
    sizer_se:SetWidth(25)
    sizer_se:SetHeight(25)
    sizer_se:EnableMouse(true)
    sizer_se:SetScript("OnMouseDown", StatusBar_OnMouseDown)
    sizer_se:SetScript("OnMouseUp", Frame_OnMouseUp)

    local line1 = sizer_se:CreateTexture(nil, "BACKGROUND")
    line1:SetWidth(14)
    line1:SetHeight(14)
    line1:SetPoint("BOTTOMRIGHT", -8, 8)
    line1:SetTexture([[Interface\Tooltips\UI-Tooltip-Border]])
    line1:SetTexCoord(0.05, 0.95, 0.05, 0.95)

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", 17, -35)
    content:SetPoint("BOTTOMRIGHT", -17, 48)

    local widget = {
        frame = frame,
        titlebar = titlebar,
        titletext = titletext,
        statusbg = statusbg,
        statustext = statustext,
        sizer_se = sizer_se,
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
