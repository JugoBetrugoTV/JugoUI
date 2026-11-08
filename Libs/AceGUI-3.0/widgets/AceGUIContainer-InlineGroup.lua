--[[-----------------------------------------------------------------------------
InlineGroup Container
-------------------------------------------------------------------------------]]
local Type, Version = "InlineGroup", 21
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local methods = {
    OnAcquire = function(self)
        self:SetWidth(300)
        self:SetHeight(100)
        self:SetTitle("")
    end,

    SetTitle = function(self, title)
        self.titletext:SetText(title)
    end,

    LayoutFinished = function(self, width, height)
        if height then
            self:SetHeight(height + 40)
        end
    end,

    OnWidthSet = function(self, width)
        local content = self.content
        local contentwidth = width - 20
        if contentwidth < 0 then contentwidth = 0 end
        content:SetWidth(contentwidth)
        content.width = contentwidth
    end,

    OnHeightSet = function(self, height)
        local content = self.content
        local contentheight = height - 20
        if contentheight < 0 then contentheight = 0 end
        content:SetHeight(contentheight)
        content.height = contentheight
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:Hide()
    frame:SetBackdrop({
        bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
        edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 3, right = 3, top = 5, bottom = 3 },
    })
    frame:SetBackdropColor(0.1, 0.1, 0.1, 0.5)
    frame:SetBackdropBorderColor(0.4, 0.4, 0.4)

    local titletext = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titletext:SetPoint("TOPLEFT", 14, 0)
    titletext:SetPoint("TOPRIGHT", -14, 0)
    titletext:SetJustifyH("LEFT")
    titletext:SetHeight(18)

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", 10, -10)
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
    content.obj = widget

    return widget
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
