--[[-----------------------------------------------------------------------------
CheckBox Widget
-------------------------------------------------------------------------------]]
local Type, Version = "CheckBox", 26
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local function CheckBox_OnEnter(frame)
    frame.obj:Fire("OnEnter")
end

local function CheckBox_OnLeave(frame)
    frame.obj:Fire("OnLeave")
end

local function CheckBox_OnMouseUp(frame)
    local self = frame.obj
    if not self.disabled then
        self:ToggleChecked()
        self:Fire("OnValueChanged", self.checked)
    end
end

local methods = {
    OnAcquire = function(self)
        self:SetType()
        self:SetValue(false)
        self:SetTriState(false)
        self:SetDisabled(false)
        self:SetHeight(24)
        self:SetWidth(200)
        self:SetLabel()
        self:SetDescription()
        self:SetImage()
    end,

    SetValue = function(self, value)
        self.checked = value
        if value then
            self.check:Show()
        else
            self.check:Hide()
        end
        self:SetDisabled(self.disabled)
    end,

    GetValue = function(self)
        return self.checked
    end,

    SetType = function(self, type)
        self.checktype = type or "checkbox"
    end,

    ToggleChecked = function(self)
        self:SetValue(not self.checked)
    end,

    SetTriState = function(self, enabled)
        self.tristate = enabled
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

    SetDescription = function(self, desc)
        if desc then
            self.desc:SetText(desc)
            self.desc:Show()
        else
            self.desc:Hide()
        end
    end,

    SetImage = function(self, path, ...)
        local image = self.image
        if path then
            image:SetTexture(path)
            image:Show()
        else
            image:Hide()
        end
    end,
}

local function Constructor()
    local frame = CreateFrame("Button", nil, UIParent)
    frame:Hide()
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", CheckBox_OnEnter)
    frame:SetScript("OnLeave", CheckBox_OnLeave)
    frame:SetScript("OnMouseUp", CheckBox_OnMouseUp)

    local checkbg = frame:CreateTexture(nil, "ARTWORK")
    checkbg:SetWidth(24)
    checkbg:SetHeight(24)
    checkbg:SetPoint("TOPLEFT")
    checkbg:SetTexture([[Interface\Buttons\UI-CheckBox-Up]])

    local check = frame:CreateTexture(nil, "OVERLAY")
    check:SetWidth(24)
    check:SetHeight(24)
    check:SetPoint("CENTER", checkbg, "CENTER")
    check:SetTexture([[Interface\Buttons\UI-CheckBox-Check]])

    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetJustifyH("LEFT")
    text:SetHeight(18)
    text:SetPoint("LEFT", checkbg, "RIGHT", 4, 0)
    text:SetPoint("RIGHT")

    local desc = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetHeight(18)
    desc:SetJustifyH("LEFT")
    desc:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -1)
    desc:SetPoint("RIGHT")
    desc:Hide()

    local image = frame:CreateTexture(nil, "OVERLAY")
    image:SetHeight(16)
    image:SetWidth(16)
    image:SetPoint("LEFT", check, "RIGHT", 2, 0)
    image:Hide()

    local widget = {
        frame = frame,
        checkbg = checkbg,
        check = check,
        text = text,
        desc = desc,
        image = image,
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
