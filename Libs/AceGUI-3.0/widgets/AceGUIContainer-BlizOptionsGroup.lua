--[[-----------------------------------------------------------------------------
BlizOptionsGroup Container
-------------------------------------------------------------------------------]]
local Type, Version = "BlizOptionsGroup", 22
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local methods = {
    OnAcquire = function(self)
        self:SetName()
        self:SetTitle()
    end,

    OnRelease = function(self)
        self.frame:ClearAllPoints()
        self.frame:Hide()
    end,

    SetName = function(self, name, parent)
        self.name = name
        self.parent = parent
    end,

    SetTitle = function(self, title)
        self.title:SetText(title or "")
    end,

    OnWidthSet = function(self, width)
        self.content:SetWidth(width)
    end,

    OnHeightSet = function(self, height)
        self.content:SetHeight(height - 20)
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetSize(200, 200)

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetPoint("TOPRIGHT", -16, -16)
    title:SetJustifyH("LEFT")

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", 16, -36)
    content:SetPoint("BOTTOMRIGHT", -16, 16)
    content.obj = frame

    local widget = {
        frame = frame,
        title = title,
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
