--[[-----------------------------------------------------------------------------
Button Widget
-------------------------------------------------------------------------------]]
local Type, Version = "Button", 24
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local function Button_OnClick(frame, ...)
    AceGUI:ClearFocus()
    frame.obj:Fire("OnClick", ...)
end

local function Button_OnEnter(frame)
    frame.obj:Fire("OnEnter")
end

local function Button_OnLeave(frame)
    frame.obj:Fire("OnLeave")
end

local methods = {
    OnAcquire = function(self)
        self:SetHeight(24)
        self:SetWidth(200)
        self:SetDisabled(false)
        self:SetAutoWidth(false)
        self:SetText()
    end,

    SetText = function(self, text)
        self.text:SetText(text)
        if self.autoWidth then
            self:SetWidth(self.text:GetStringWidth() + 30)
        end
    end,

    SetAutoWidth = function(self, autoWidth)
        self.autoWidth = autoWidth
        if autoWidth then
            self:SetWidth(self.text:GetStringWidth() + 30)
        end
    end,

    SetDisabled = function(self, disabled)
        self.disabled = disabled
        if disabled then
            self.frame:Disable()
        else
            self.frame:Enable()
        end
    end,
}

local function Constructor()
    local frame = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
    frame:Hide()
    frame:EnableMouse(true)
    frame:SetScript("OnClick", Button_OnClick)
    frame:SetScript("OnEnter", Button_OnEnter)
    frame:SetScript("OnLeave", Button_OnLeave)

    local text = frame:GetFontString()

    local widget = {
        frame = frame,
        text = text,
        type = Type,
    }

    for method, func in pairs(methods) do
        widget[method] = func
    end

    for method, func in pairs(AceGUI.WidgetBase) do
        widget[method] = widget[method] or func
    end

    frame.obj = widget

    return widget
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
