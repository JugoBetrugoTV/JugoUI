--[[-----------------------------------------------------------------------------
EditBox Widget
-------------------------------------------------------------------------------]]
local Type, Version = "EditBox", 28
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local function EditBox_OnEnterPressed(frame)
    local self = frame.obj
    local value = frame:GetText()
    self:Fire("OnEnterPressed", value)
    self:ClearFocus()
end

local function EditBox_OnEscapePressed(frame)
    frame.obj:ClearFocus()
end

local function EditBox_OnTextChanged(frame, userInput)
    if userInput then
        local self = frame.obj
        local value = frame:GetText()
        self:Fire("OnTextChanged", value)
    end
end

local methods = {
    OnAcquire = function(self)
        self:SetDisabled(false)
        self:SetHeight(26)
        self:SetWidth(200)
        self:SetText()
        self:SetLabel()
        self:SetMaxLetters(0)
    end,

    SetDisabled = function(self, disabled)
        self.disabled = disabled
        if disabled then
            self.editbox:EnableMouse(false)
            self.editbox:ClearFocus()
            self.label:SetTextColor(0.5, 0.5, 0.5)
        else
            self.editbox:EnableMouse(true)
            self.label:SetTextColor(1, 0.82, 0)
        end
    end,

    SetText = function(self, text)
        self.editbox:SetText(text or "")
    end,

    GetText = function(self)
        return self.editbox:GetText()
    end,

    SetLabel = function(self, text)
        if text then
            self.label:SetText(text)
            self.label:Show()
        else
            self.label:Hide()
        end
    end,

    SetMaxLetters = function(self, num)
        self.editbox:SetMaxLetters(num or 0)
    end,

    ClearFocus = function(self)
        self.editbox:ClearFocus()
        AceGUI:ClearFocus()
    end,

    SetFocus = function(self)
        self.editbox:SetFocus()
        AceGUI:SetFocus(self)
    end,

    HighlightText = function(self, start, finish)
        self.editbox:HighlightText(start or 0, finish)
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetHeight(44)
    frame:SetWidth(200)

    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT")
    label:SetPoint("TOPRIGHT")
    label:SetJustifyH("LEFT")
    label:SetHeight(15)

    local editbox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    editbox:SetPoint("BOTTOMLEFT", 6, 0)
    editbox:SetPoint("BOTTOMRIGHT", 0, 0)
    editbox:SetHeight(20)
    editbox:SetAutoFocus(false)
    editbox:SetScript("OnEnterPressed", EditBox_OnEnterPressed)
    editbox:SetScript("OnEscapePressed", EditBox_OnEscapePressed)
    editbox:SetScript("OnTextChanged", EditBox_OnTextChanged)

    local widget = {
        frame = frame,
        editbox = editbox,
        label = label,
        type = Type,
    }

    for method, func in pairs(methods) do
        widget[method] = func
    end

    for method, func in pairs(AceGUI.WidgetBase) do
        widget[method] = widget[method] or func
    end

    frame.obj = widget
    editbox.obj = widget

    return widget
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
