--[[-----------------------------------------------------------------------------
DropdownGroup Container
-------------------------------------------------------------------------------]]
local Type, Version = "DropdownGroup", 21
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local methods = {
    OnAcquire = function(self)
        self:SetDropdownWidth(200)
        self:SetTitle("")
    end,

    OnRelease = function(self)
        self.dropdown:SetList({})
        self.status = nil
    end,

    SetTitle = function(self, title)
        self.titletext:SetText(title)
    end,

    SetDropdownWidth = function(self, width)
        self.dropdown:SetWidth(width)
    end,

    SetStatusTable = function(self, status)
        self.status = status
    end,

    SetGroup = function(self, group)
        self.dropdown:SetValue(group)
        local status = self.status or {}
        status.selected = group
        self:Fire("OnGroupSelected", group)
    end,

    SetGroupList = function(self, list, order)
        self.dropdown:SetList(list, order)
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetSize(200, 200)

    local titletext = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titletext:SetPoint("TOPLEFT", 10, -10)

    local dropdown = AceGUI:Create("Dropdown")
    dropdown.frame:SetParent(frame)
    dropdown.frame:SetPoint("TOPLEFT", 10, -30)

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", 10, -75)
    content:SetPoint("BOTTOMRIGHT", -10, 10)

    local widget = {
        frame = frame,
        titletext = titletext,
        dropdown = dropdown,
        content = content,
        type = Type,
        children = {},
    }

    dropdown:SetCallback("OnValueChanged", function(this, event, value)
        local status = widget.status or {}
        status.selected = value
        widget:Fire("OnGroupSelected", value)
    end)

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
