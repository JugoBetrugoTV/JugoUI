--[[-----------------------------------------------------------------------------
TabGroup Container
-------------------------------------------------------------------------------]]
local Type, Version = "TabGroup", 36
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local methods = {
    OnAcquire = function(self)
        self:SetTitle("")
        self.status = nil
    end,

    OnRelease = function(self)
        wipe(self.tablist)
    end,

    SetTitle = function(self, text)
        self.titletext:SetText(text or "")
    end,

    SetTabs = function(self, tabs)
        wipe(self.tablist)
        for i, tab in ipairs(tabs) do
            self.tablist[i] = tab
        end
        self:BuildTabs()
    end,

    BuildTabs = function(self)
        local tabs = self.tabs
        for i = 1, #tabs do
            tabs[i]:Hide()
        end

        local width = self.frame:GetWidth() or 0
        local tabWidth = width / math.max(#self.tablist, 1)

        for i, tabdata in ipairs(self.tablist) do
            local tab = tabs[i] or self:CreateTab(i)
            tabs[i] = tab
            tab.text:SetText(tabdata.text)
            tab.value = tabdata.value
            tab:SetWidth(tabWidth)
            tab:ClearAllPoints()
            if i == 1 then
                tab:SetPoint("BOTTOMLEFT", self.border, "TOPLEFT", 0, -1)
            else
                tab:SetPoint("LEFT", tabs[i-1], "RIGHT", -1, 0)
            end
            tab:Show()
        end
    end,

    CreateTab = function(self, id)
        local tab = CreateFrame("Button", nil, self.frame)
        tab:SetHeight(24)
        tab:SetNormalFontObject(GameFontNormalSmall)
        tab:SetHighlightFontObject(GameFontHighlightSmall)

        local left = tab:CreateTexture(nil, "BACKGROUND")
        left:SetTexture([[Interface\OptionsFrame\UI-OptionsFrame-ActiveTab]])
        left:SetWidth(20)
        left:SetHeight(24)
        left:SetPoint("BOTTOMLEFT")
        left:SetTexCoord(0, 0.15625, 0, 1)

        local right = tab:CreateTexture(nil, "BACKGROUND")
        right:SetTexture([[Interface\OptionsFrame\UI-OptionsFrame-ActiveTab]])
        right:SetWidth(20)
        right:SetHeight(24)
        right:SetPoint("BOTTOMRIGHT")
        right:SetTexCoord(0.84375, 1, 0, 1)

        local middle = tab:CreateTexture(nil, "BACKGROUND")
        middle:SetTexture([[Interface\OptionsFrame\UI-OptionsFrame-ActiveTab]])
        middle:SetHeight(24)
        middle:SetPoint("LEFT", left, "RIGHT")
        middle:SetPoint("RIGHT", right, "LEFT")
        middle:SetTexCoord(0.15625, 0.84375, 0, 1)

        local text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        text:SetPoint("CENTER")
        tab.text = text

        tab:SetScript("OnClick", function(frame)
            self:SelectTab(frame.value)
        end)

        tab.obj = self
        return tab
    end,

    SelectTab = function(self, value)
        local status = self.status or {}
        status.selected = value
        self:Fire("OnGroupSelected", value)
    end,

    SetStatusTable = function(self, status)
        self.status = status
    end,

    LayoutFinished = function(self, width, height)
        if height then
            self.border:SetHeight(height + 10)
        end
    end,

    OnWidthSet = function(self, width)
        self.content:SetWidth(width - 20)
        self:BuildTabs()
    end,

    OnHeightSet = function(self, height)
        self.content:SetHeight(height - 40)
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()

    local titletext = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titletext:SetPoint("TOPLEFT", 10, 0)
    titletext:SetJustifyH("LEFT")
    titletext:SetHeight(18)

    local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    border:SetPoint("TOPLEFT", 0, -25)
    border:SetPoint("BOTTOMRIGHT")
    border:SetBackdrop({
        bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
        edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    border:SetBackdropColor(0.1, 0.1, 0.1, 0.5)
    border:SetBackdropBorderColor(0.4, 0.4, 0.4)

    local content = CreateFrame("Frame", nil, border)
    content:SetPoint("TOPLEFT", 10, -10)
    content:SetPoint("BOTTOMRIGHT", -10, 10)

    local widget = {
        frame = frame,
        titletext = titletext,
        border = border,
        content = content,
        tablist = {},
        tabs = {},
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
    content.obj = widget

    return widget
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
