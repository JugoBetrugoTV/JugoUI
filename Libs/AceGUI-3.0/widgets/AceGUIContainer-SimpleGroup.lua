--[[-----------------------------------------------------------------------------
SimpleGroup Container
-------------------------------------------------------------------------------]]
local Type, Version = "SimpleGroup", 20
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local methods = {
    OnAcquire = function(self)
        self:SetWidth(300)
        self:SetHeight(100)
    end,

    LayoutFinished = function(self, width, height)
        if self.noAutoHeight then return end
        self:SetHeight(height or 0)
    end,

    OnWidthSet = function(self, width)
        local content = self.content
        content.width = width
    end,

    OnHeightSet = function(self, height)
        local content = self.content
        content.height = height
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT")
    content:SetPoint("BOTTOMRIGHT")

    local widget = {
        frame = frame,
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
