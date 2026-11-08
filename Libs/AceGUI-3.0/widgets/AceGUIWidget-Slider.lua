--[[-----------------------------------------------------------------------------
Slider Widget
-------------------------------------------------------------------------------]]
local Type, Version = "Slider", 23
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local function Slider_OnValueChanged(frame, value)
    local self = frame.obj
    if not self.disabled then
        value = math.floor((value - self.min) / self.step + 0.5) * self.step + self.min
        if value ~= self.value then
            self.value = value
            self:UpdateText()
            self:Fire("OnValueChanged", value)
        end
    end
end

local function Slider_OnMouseUp(frame)
    local self = frame.obj
    if not self.disabled then
        self:Fire("OnMouseUp", self.value)
    end
end

local methods = {
    OnAcquire = function(self)
        self:SetWidth(200)
        self:SetHeight(44)
        self:SetLabel()
        self:SetSliderValues(0, 100, 1)
        self:SetValue(0)
        self:SetDisabled(false)
        self:SetIsPercent(false)
    end,

    SetSliderValues = function(self, min, max, step)
        self.min = min
        self.max = max
        self.step = step
        self.slider:SetMinMaxValues(min, max)
        self.slider:SetValueStep(step)
        self:UpdateText()
    end,

    SetValue = function(self, value)
        self.value = value
        self.slider:SetValue(value)
        self:UpdateText()
    end,

    GetValue = function(self)
        return self.value
    end,

    SetLabel = function(self, text)
        self.label:SetText(text or "")
    end,

    SetIsPercent = function(self, isPercent)
        self.isPercent = isPercent
        self:UpdateText()
    end,

    UpdateText = function(self)
        local value = self.value or 0
        if self.isPercent then
            self.valuetext:SetText(string.format("%.0f%%", value * 100))
        else
            self.valuetext:SetText(string.format("%.1f", value))
        end
    end,

    SetDisabled = function(self, disabled)
        self.disabled = disabled
        if disabled then
            self.slider:EnableMouse(false)
            self.label:SetTextColor(0.5, 0.5, 0.5)
        else
            self.slider:EnableMouse(true)
            self.label:SetTextColor(1, 0.82, 0)
        end
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetHeight(44)

    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT")
    label:SetPoint("TOPRIGHT")
    label:SetHeight(15)
    label:SetJustifyH("CENTER")

    local slider = CreateFrame("Slider", nil, frame, "OptionsSliderTemplate")
    slider:SetPoint("TOP", label, "BOTTOM", 0, -2)
    slider:SetPoint("LEFT", 3, 0)
    slider:SetPoint("RIGHT", -3, 0)
    slider:SetHeight(17)
    slider:SetScript("OnValueChanged", Slider_OnValueChanged)
    slider:SetScript("OnMouseUp", Slider_OnMouseUp)

    local lowtext = slider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lowtext:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, 3)

    local hightext = slider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hightext:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", 0, 3)

    local valuetext = slider:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    valuetext:SetPoint("BOTTOM", slider, "TOP", 0, 2)

    local widget = {
        frame = frame,
        slider = slider,
        label = label,
        lowtext = lowtext,
        hightext = hightext,
        valuetext = valuetext,
        type = Type,
    }

    for method, func in pairs(methods) do
        widget[method] = func
    end

    for method, func in pairs(AceGUI.WidgetBase) do
        widget[method] = widget[method] or func
    end

    frame.obj = widget
    slider.obj = widget

    return widget
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
