--[[-----------------------------------------------------------------------------
TreeGroup Container
-------------------------------------------------------------------------------]]
local Type, Version = "TreeGroup", 44
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local methods = {
    OnAcquire = function(self)
        self:SetTreeWidth(175, false)
        self:EnableButtonTooltips(true)
        self.tree = {}
    end,

    OnRelease = function(self)
        self.status = nil
        wipe(self.tree)
        for i = 1, #self.buttons do
            self.buttons[i]:Hide()
        end
    end,

    SetTree = function(self, tree)
        self.tree = tree
        self:RefreshTree()
    end,

    RefreshTree = function(self)
        local buttons = self.buttons
        local tree = self.tree
        local status = self.status or {}
        local selected = status.selected

        for i = 1, #buttons do
            buttons[i]:Hide()
        end

        local offset = status.scrollvalue or 0
        local displayIndex = 1

        local function BuildLevel(level, parent, parentpath)
            for i, entry in ipairs(level) do
                local path = parentpath and (parentpath .. "\001" .. entry.value) or entry.value
                local button = buttons[displayIndex]
                if not button then
                    button = self:CreateButton()
                    buttons[displayIndex] = button
                end

                button.text:SetText(entry.text or entry.value)
                button.value = path
                button.entry = entry
                button:SetPoint("TOPLEFT", self.treeframe, "TOPLEFT", (entry.level or 0) * 18, -(displayIndex - 1) * 18)
                button:SetPoint("TOPRIGHT", self.treeframe, "TOPRIGHT", 0, -(displayIndex - 1) * 18)
                button:Show()

                if path == selected then
                    button:LockHighlight()
                else
                    button:UnlockHighlight()
                end

                displayIndex = displayIndex + 1

                if entry.children and status.groups and status.groups[path] then
                    BuildLevel(entry.children, entry, path)
                end
            end
        end

        BuildLevel(tree)
    end,

    CreateButton = function(self)
        local button = CreateFrame("Button", nil, self.treeframe)
        button:SetHeight(18)
        button:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
        button:GetHighlightTexture():SetBlendMode("ADD")

        local text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        text:SetPoint("LEFT", 4, 0)
        text:SetPoint("RIGHT")
        text:SetJustifyH("LEFT")
        button.text = text

        button:SetScript("OnClick", function(frame)
            local status = self.status or {}
            status.selected = frame.value
            self:RefreshTree()
            self:Fire("OnGroupSelected", frame.value)
        end)

        return button
    end,

    SelectByPath = function(self, ...)
        local path = table.concat({...}, "\001")
        local status = self.status or {}
        status.selected = path
        self:RefreshTree()
        self:Fire("OnGroupSelected", path)
    end,

    SelectByValue = function(self, value)
        local status = self.status or {}
        status.selected = value
        self:RefreshTree()
        self:Fire("OnGroupSelected", value)
    end,

    SetStatusTable = function(self, status)
        self.status = status
        self:RefreshTree()
    end,

    SetTreeWidth = function(self, width, resizable)
        self.treeframe:SetWidth(width)
        self.dragger:SetShown(resizable)
    end,

    EnableButtonTooltips = function(self, enable)
        self.enableTooltips = enable
    end,

    LayoutFinished = function(self, width, height)
        self.content:SetHeight(height or 0)
    end,

    OnWidthSet = function(self, width)
        local content = self.content
        local treewidth = self.treeframe:GetWidth()
        content:SetWidth(width - treewidth - 20)
    end,

    OnHeightSet = function(self, height)
        self.treeframe:SetHeight(height)
        self.content:SetHeight(height)
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()

    local treeframe = CreateFrame("Frame", nil, frame)
    treeframe:SetPoint("TOPLEFT")
    treeframe:SetPoint("BOTTOMLEFT")
    treeframe:SetWidth(175)

    local dragger = CreateFrame("Frame", nil, treeframe)
    dragger:SetPoint("TOPRIGHT")
    dragger:SetPoint("BOTTOMRIGHT")
    dragger:SetWidth(8)
    dragger:EnableMouse(true)
    dragger:Hide()

    local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    border:SetPoint("TOPLEFT", treeframe, "TOPRIGHT")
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
        treeframe = treeframe,
        dragger = dragger,
        border = border,
        content = content,
        buttons = {},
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
