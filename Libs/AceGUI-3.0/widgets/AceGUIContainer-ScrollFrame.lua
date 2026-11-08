--[[-----------------------------------------------------------------------------
ScrollFrame Container
-------------------------------------------------------------------------------]]
local Type, Version = "ScrollFrame", 25
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local function ScrollFrame_OnMouseWheel(frame, value)
    frame.obj:MoveScroll(value)
end

local function ScrollFrame_OnSizeChanged(frame)
    frame.obj:FixScroll()
end

local methods = {
    OnAcquire = function(self)
        self:SetScroll(0)
        self:SetLayout("List")
    end,

    OnRelease = function(self)
        self.status = nil
    end,

    SetScroll = function(self, value)
        local status = self.status or {}
        local viewheight = self.scrollframe:GetHeight()
        local height = self.content:GetHeight()
        local offset

        if viewheight > height then
            offset = 0
        else
            offset = math.floor((height - viewheight) / 1000 * value)
        end
        self.content:ClearAllPoints()
        self.content:SetPoint("TOPLEFT", 0, offset)
        self.content:SetPoint("TOPRIGHT", 0, offset)
        status.offset = offset
        status.scrollvalue = value
    end,

    MoveScroll = function(self, value)
        local status = self.status or {}
        local current = status.scrollvalue or 0
        local newvalue = math.max(math.min(current - value * 100, 1000), 0)
        self:SetScroll(newvalue)
    end,

    FixScroll = function(self)
        local status = self.status or {}
        local viewheight = self.scrollframe:GetHeight()
        local height = self.content:GetHeight()

        if height < viewheight then
            self.scrollbar:Hide()
            self:SetScroll(0)
        else
            self.scrollbar:Show()
            self.scrollbar:SetMinMaxValues(0, 1000)
            self.scrollbar:SetValue(status.scrollvalue or 0)
        end
    end,

    LayoutFinished = function(self, width, height)
        self.content:SetHeight(height or 0)
        self:FixScroll()
    end,

    SetStatusTable = function(self, status)
        self.status = status
        self:SetScroll(status.scrollvalue or 0)
    end,

    OnWidthSet = function(self, width)
        local content = self.content
        content.width = width - 20
    end,

    OnHeightSet = function(self, height)
        local content = self.content
        content.height = height
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()

    local scrollframe = CreateFrame("ScrollFrame", nil, frame)
    scrollframe:SetPoint("TOPLEFT")
    scrollframe:SetPoint("BOTTOMRIGHT", -20, 0)
    scrollframe:EnableMouseWheel(true)
    scrollframe:SetScript("OnMouseWheel", ScrollFrame_OnMouseWheel)
    scrollframe:SetScript("OnSizeChanged", ScrollFrame_OnSizeChanged)

    local scrollbar = CreateFrame("Slider", nil, frame, "UIPanelScrollBarTemplate")
    scrollbar:SetPoint("TOPRIGHT", -4, -16)
    scrollbar:SetPoint("BOTTOMRIGHT", -4, 16)
    scrollbar:SetWidth(16)
    scrollbar:SetMinMaxValues(0, 1000)
    scrollbar:SetValueStep(1)
    scrollbar:SetValue(0)

    scrollbar:SetScript("OnValueChanged", function(self, value)
        frame.obj:SetScroll(value)
    end)

    local content = CreateFrame("Frame", nil, scrollframe)
    content:SetPoint("TOPLEFT")
    content:SetPoint("TOPRIGHT")
    content:SetHeight(400)
    scrollframe:SetScrollChild(content)

    local widget = {
        frame = frame,
        scrollframe = scrollframe,
        scrollbar = scrollbar,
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
    scrollframe.obj = widget
    content.obj = widget

    return widget
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
