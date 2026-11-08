--[[-----------------------------------------------------------------------------
Label Widget
-------------------------------------------------------------------------------]]
local Type, Version = "Label", 27
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local methods = {
    OnAcquire = function(self)
        self:SetHeight(18)
        self:SetWidth(200)
        self:SetText()
        self:SetImage(nil)
        self:SetColor()
        self:SetFont()
        self:SetFontObject()
        self:SetJustifyH("LEFT")
        self:SetJustifyV("TOP")
    end,

    SetText = function(self, text)
        self.label:SetText(text)
    end,

    SetColor = function(self, r, g, b)
        if r then
            self.label:SetTextColor(r, g, b)
        else
            self.label:SetTextColor(1, 1, 1)
        end
    end,

    SetFont = function(self, font, height, flags)
        if font then
            self.label:SetFont(font, height, flags)
        else
            self.label:SetFontObject(GameFontHighlightSmall)
        end
    end,

    SetFontObject = function(self, font)
        self.label:SetFontObject(font or GameFontHighlightSmall)
    end,

    SetImage = function(self, path, ...)
        local image = self.image
        if path then
            image:SetTexture(path)
            if select("#", ...) > 0 then
                image:SetTexCoord(...)
            else
                image:SetTexCoord(0, 1, 0, 1)
            end
            image:Show()
        else
            image:Hide()
        end
    end,

    SetImageSize = function(self, width, height)
        self.image:SetWidth(width)
        self.image:SetHeight(height)
    end,

    SetJustifyH = function(self, justifyH)
        self.label:SetJustifyH(justifyH)
    end,

    SetJustifyV = function(self, justifyV)
        self.label:SetJustifyV(justifyV)
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()

    local image = frame:CreateTexture(nil, "BACKGROUND")
    image:SetWidth(16)
    image:SetHeight(16)
    image:SetPoint("TOPLEFT")
    image:Hide()

    local label = frame:CreateFontString(nil, "BACKGROUND", "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", image, "TOPRIGHT", 4, 0)
    label:SetPoint("BOTTOMRIGHT")
    label:SetJustifyH("LEFT")
    label:SetJustifyV("TOP")

    local widget = {
        frame = frame,
        label = label,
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
