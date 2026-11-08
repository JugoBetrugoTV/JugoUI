--- AceGUI-3.0-SharedMediaWidgets provides widgets for LibSharedMedia-3.0.
-- @class file
-- @name AceGUI-3.0-SharedMediaWidgets

local AceGUI = LibStub("AceGUI-3.0")
local LSM = LibStub("LibSharedMedia-3.0")

if not AceGUI or not LSM then return end

-- LSM Dropdown for Fonts
do
    local Type = "LSM30_Font"
    local Version = 14

    local function SetValue(self, value)
        self.value = value
        self.text:SetText(value or "")
        local fontPath = LSM:Fetch("font", value)
        if fontPath then
            self.text:SetFont(fontPath, 12)
        end
    end

    local function Constructor()
        local widget = AceGUI:Create("Dropdown")
        widget.type = Type

        local oldSetValue = widget.SetValue
        widget.SetValue = function(self, value)
            SetValue(self, value)
            if oldSetValue then oldSetValue(self, value) end
        end

        widget.SetList = function(self, list, order)
            local fontList = LSM:List("font")
            local newList = {}
            for _, key in ipairs(fontList) do
                newList[key] = key
            end
            self.list = newList
            self:BuildPullout()
        end

        widget:SetList()
        return widget
    end

    AceGUI:RegisterWidgetType(Type, Constructor, Version)
end

-- LSM Dropdown for Statusbars
do
    local Type = "LSM30_Statusbar"
    local Version = 14

    local function Constructor()
        local widget = AceGUI:Create("Dropdown")
        widget.type = Type

        widget.SetList = function(self, list, order)
            local barList = LSM:List("statusbar")
            local newList = {}
            for _, key in ipairs(barList) do
                newList[key] = key
            end
            self.list = newList
            self:BuildPullout()
        end

        widget:SetList()
        return widget
    end

    AceGUI:RegisterWidgetType(Type, Constructor, Version)
end

-- LSM Dropdown for Backgrounds
do
    local Type = "LSM30_Background"
    local Version = 14

    local function Constructor()
        local widget = AceGUI:Create("Dropdown")
        widget.type = Type

        widget.SetList = function(self, list, order)
            local bgList = LSM:List("background")
            local newList = {}
            for _, key in ipairs(bgList) do
                newList[key] = key
            end
            self.list = newList
            self:BuildPullout()
        end

        widget:SetList()
        return widget
    end

    AceGUI:RegisterWidgetType(Type, Constructor, Version)
end

-- LSM Dropdown for Borders
do
    local Type = "LSM30_Border"
    local Version = 14

    local function Constructor()
        local widget = AceGUI:Create("Dropdown")
        widget.type = Type

        widget.SetList = function(self, list, order)
            local borderList = LSM:List("border")
            local newList = {}
            for _, key in ipairs(borderList) do
                newList[key] = key
            end
            self.list = newList
            self:BuildPullout()
        end

        widget:SetList()
        return widget
    end

    AceGUI:RegisterWidgetType(Type, Constructor, Version)
end

-- LSM Dropdown for Sounds
do
    local Type = "LSM30_Sound"
    local Version = 14

    local function Constructor()
        local widget = AceGUI:Create("Dropdown")
        widget.type = Type

        widget.SetList = function(self, list, order)
            local soundList = LSM:List("sound")
            local newList = {}
            for _, key in ipairs(soundList) do
                newList[key] = key
            end
            self.list = newList
            self:BuildPullout()
        end

        widget:SetList()
        return widget
    end

    AceGUI:RegisterWidgetType(Type, Constructor, Version)
end
