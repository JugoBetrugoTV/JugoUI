--[[-----------------------------------------------------------------------------
ColorPicker Widget
-------------------------------------------------------------------------------]]
local Type, Version = "ColorPicker", 25
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local methods = {
    OnAcquire = function(self)
        self:SetHeight(24)
        self:SetWidth(200)
        self:SetColor(1, 1, 1, 1)
        self:SetHasAlpha(false)
        self:SetDisabled(false)
        self:SetLabel()
    end,

    SetColor = function(self, r, g, b, a)
        self.r, self.g, self.b, self.a = r, g, b, a
        self.colorSwatch:SetVertexColor(r, g, b, a or 1)
    end,

    SetHasAlpha = function(self, hasAlpha)
        self.hasAlpha = hasAlpha
    end,

    SetDisabled = function(self, disabled)
        self.disabled = disabled
        if disabled then
            self.text:SetTextColor(0.5, 0.5, 0.5)
        else
            self.text:SetTextColor(1, 0.82, 0)
        end
    end,

    SetLabel = function(self, label)
        self.text:SetText(label)
    end,
}

local function ColorSwatch_OnClick(frame)
    local self = frame.obj
    if self.disabled then return end

    local r, g, b, a = self.r, self.g, self.b, self.a

    local function callback(restore)
        local newR, newG, newB, newA
        if restore then
            newR, newG, newB, newA = r, g, b, a
        else
            newA, newR, newG, newB = OpacitySliderFrame:GetValue(), ColorPickerFrame:GetColorRGB()
            if not self.hasAlpha then newA = 1 end
        end
        self:SetColor(newR, newG, newB, newA)
        self:Fire("OnValueChanged", newR, newG, newB, newA)
    end

    ColorPickerFrame:SetColorRGB(r, g, b)
    ColorPickerFrame.hasOpacity = self.hasAlpha
    ColorPickerFrame.opacity = a or 1
    ColorPickerFrame.previousValues = {r, g, b, a}
    ColorPickerFrame.func = callback
    ColorPickerFrame.opacityFunc = callback
    ColorPickerFrame.cancelFunc = callback
    ColorPickerFrame:Hide()
    ColorPickerFrame:Show()
end

local function Constructor()
    local frame = CreateFrame("Button", nil, UIParent)
    frame:Hide()
    frame:EnableMouse(true)
    frame:SetScript("OnClick", ColorSwatch_OnClick)

    local colorSwatch = frame:CreateTexture(nil, "OVERLAY")
    colorSwatch:SetWidth(19)
    colorSwatch:SetHeight(19)
    colorSwatch:SetPoint("LEFT")
    colorSwatch:SetTexture([[Interface\ChatFrame\ChatFrameColorSwatch]])

    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetJustifyH("LEFT")
    text:SetPoint("LEFT", colorSwatch, "RIGHT", 5, 0)
    text:SetPoint("RIGHT")

    local widget = {
        frame = frame,
        colorSwatch = colorSwatch,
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
