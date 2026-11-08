--[[-----------------------------------------------------------------------------
Dropdown Widget
-------------------------------------------------------------------------------]]
local Type, Version = "Dropdown", 35
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local function Dropdown_TogglePullout(self)
    if self.open then
        self.pullout:Hide()
        self.open = nil
    else
        self.pullout:Show()
        self.open = true
    end
end

local function Dropdown_OnEnter(frame)
    frame.obj:Fire("OnEnter")
end

local function Dropdown_OnLeave(frame)
    frame.obj:Fire("OnLeave")
end

local methods = {
    OnAcquire = function(self)
        self:SetHeight(44)
        self:SetWidth(200)
        self:SetLabel()
        self:SetText()
        self:SetDisabled(false)
        self:SetMultiselect(false)
        self:SetValue(nil)
        self:SetList()
    end,

    SetValue = function(self, value)
        self.value = value
        if self.list and self.list[value] then
            self:SetText(self.list[value])
        else
            self:SetText(value)
        end
    end,

    GetValue = function(self)
        return self.value
    end,

    SetText = function(self, text)
        self.text:SetText(text or "")
    end,

    SetLabel = function(self, label)
        if label then
            self.label:SetText(label)
            self.label:Show()
        else
            self.label:Hide()
        end
    end,

    SetDisabled = function(self, disabled)
        self.disabled = disabled
        if disabled then
            self.text:SetTextColor(0.5, 0.5, 0.5)
            self.button:Disable()
        else
            self.text:SetTextColor(1, 1, 1)
            self.button:Enable()
        end
    end,

    SetMultiselect = function(self, multi)
        self.multiselect = multi
    end,

    SetList = function(self, list, order, itemType)
        self.list = list or {}
        self.order = order
        self.itemType = itemType
        self:BuildPullout()
    end,

    AddItem = function(self, key, value, itemType)
        self.list[key] = value
    end,

    SetItemValue = function(self, key, value)
        if self.multiselect then
            self.multiValues = self.multiValues or {}
            self.multiValues[key] = value
        end
    end,

    SetItemDisabled = function(self, key, disabled)
        -- Placeholder for item disabling
    end,

    BuildPullout = function(self)
        local pullout = self.pullout
        if not pullout then return end

        -- Clear existing items
        for i = 1, #pullout.items do
            pullout.items[i]:Hide()
        end
        pullout.items = {}

        local list = self.list or {}
        local order = self.order or {}

        if #order == 0 then
            for k in pairs(list) do
                tinsert(order, k)
            end
            table.sort(order)
        end

        local y = -5
        for i, key in ipairs(order) do
            local item = pullout.items[i] or CreateFrame("Button", nil, pullout)
            item:SetHeight(20)
            item:SetPoint("TOPLEFT", 5, y)
            item:SetPoint("TOPRIGHT", -5, y)

            local text = item.text or item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            text:SetPoint("LEFT", 5, 0)
            text:SetText(list[key])
            item.text = text

            item.key = key
            item.obj = self

            item:SetScript("OnClick", function(frame)
                local self = frame.obj
                self:SetValue(frame.key)
                self.pullout:Hide()
                self.open = nil
                self:Fire("OnValueChanged", frame.key)
            end)

            item:Show()
            pullout.items[i] = item
            y = y - 20
        end

        pullout:SetHeight(math.abs(y) + 10)
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:Hide()
    frame:SetHeight(44)
    frame:SetWidth(200)

    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetPoint("TOPRIGHT", 0, 0)
    label:SetJustifyH("LEFT")
    label:SetHeight(15)

    local dropdown = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    dropdown:SetPoint("BOTTOMLEFT")
    dropdown:SetPoint("BOTTOMRIGHT")
    dropdown:SetHeight(26)
    dropdown:SetBackdrop({
        bgFile = [[Interface\Tooltips\UI-Tooltip-Background]],
        edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    dropdown:SetBackdropColor(0, 0, 0)

    local text = dropdown:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", 10, 0)
    text:SetPoint("RIGHT", -25, 0)
    text:SetJustifyH("LEFT")

    local button = CreateFrame("Button", nil, dropdown)
    button:SetPoint("RIGHT", -5, 0)
    button:SetWidth(20)
    button:SetHeight(20)
    button:SetNormalTexture([[Interface\ChatFrame\UI-ChatIcon-ScrollDown-Up]])
    button:SetPushedTexture([[Interface\ChatFrame\UI-ChatIcon-ScrollDown-Down]])
    button:SetDisabledTexture([[Interface\ChatFrame\UI-ChatIcon-ScrollDown-Disabled]])
    button:SetHighlightTexture([[Interface\Buttons\UI-Common-MouseHilight]], "ADD")
    button:SetScript("OnEnter", Dropdown_OnEnter)
    button:SetScript("OnLeave", Dropdown_OnLeave)

    local pullout = CreateFrame("Frame", nil, dropdown, "BackdropTemplate")
    pullout:SetPoint("TOPLEFT", dropdown, "BOTTOMLEFT", 0, -2)
    pullout:SetPoint("TOPRIGHT", dropdown, "BOTTOMRIGHT", 0, -2)
    pullout:SetHeight(100)
    pullout:SetFrameStrata("FULLSCREEN_DIALOG")
    pullout:SetBackdrop({
        bgFile = [[Interface\Tooltips\UI-Tooltip-Background]],
        edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    pullout:SetBackdropColor(0, 0, 0, 0.9)
    pullout:Hide()
    pullout.items = {}

    button:SetScript("OnClick", function()
        Dropdown_TogglePullout(frame.obj)
    end)

    local widget = {
        frame = frame,
        dropdown = dropdown,
        label = label,
        text = text,
        button = button,
        pullout = pullout,
        type = Type,
    }

    for method, func in pairs(methods) do
        widget[method] = func
    end

    for method, func in pairs(AceGUI.WidgetBase) do
        widget[method] = widget[method] or func
    end

    frame.obj = widget
    button.obj = widget

    return widget
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
