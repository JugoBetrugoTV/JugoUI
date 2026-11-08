--[[-----------------------------------------------------------------------------
Icon Widget
-------------------------------------------------------------------------------]]
local Type, Version = "Icon", 21
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local function Icon_OnClick(frame, button)
    frame.obj:Fire("OnClick", button)
    AceGUI:ClearFocus()
end

local function Icon_OnEnter(frame)
    frame.obj:Fire("OnEnter")
end

local function Icon_OnLeave(frame)
    frame.obj:Fire("OnLeave")
end

local methods = {
    OnAcquire = function(self)
        self:SetHeight(110)
        self:SetWidth(110)
        self:SetImage()
        self:SetLabel()
        self:SetImageSize(64, 64)
        self:SetDisabled(false)
    end,

    SetImage = function(self, path, ...)
        self.image:SetTexture(path)
        if select("#", ...) > 0 then
            self.image:SetTexCoord(...)
        else
            self.image:SetTexCoord(0, 1, 0, 1)
        end
    end,

    SetImageSize = function(self, width, height)
        self.image:SetWidth(width)
        self.image:SetHeight(height)
    end,

    SetLabel = function(self, text)
        self.label:SetText(text or "")
    end,

    SetDisabled = function(self, disabled)
        self.disabled = disabled
        if disabled then
            self.image:SetVertexColor(0.5, 0.5, 0.5, 0.5)
            self.frame:EnableMouse(false)
        else
            self.image:SetVertexColor(1, 1, 1, 1)
            self.frame:EnableMouse(true)
        end
    end,
}

local function Constructor()
    local frame = CreateFrame("Button", nil, UIParent)
    frame:Hide()
    frame:EnableMouse(true)
    frame:SetScript("OnClick", Icon_OnClick)
    frame:SetScript("OnEnter", Icon_OnEnter)
    frame:SetScript("OnLeave", Icon_OnLeave)

    local image = frame:CreateTexture(nil, "BACKGROUND")
    image:SetWidth(64)
    image:SetHeight(64)
    image:SetPoint("TOP", 0, -5)

    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetJustifyH("CENTER")
    label:SetJustifyV("TOP")
    label:SetPoint("TOPLEFT", image, "BOTTOMLEFT", -10, -5)
    label:SetPoint("TOPRIGHT", image, "BOTTOMRIGHT", 10, -5)
    label:SetPoint("BOTTOM")
    label:SetWordWrap(true)

    local widget = {
        frame = frame,
        image = image,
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

    return widget
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
