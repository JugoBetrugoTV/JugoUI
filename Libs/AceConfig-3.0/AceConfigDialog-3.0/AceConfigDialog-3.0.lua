--- AceConfigDialog-3.0 provides a dialog GUI for AceConfig options.
-- @class file
-- @name AceConfigDialog-3.0

local MAJOR, MINOR = "AceConfigDialog-3.0", 86
local AceConfigDialog = LibStub:NewLibrary(MAJOR, MINOR)

if not AceConfigDialog then return end

local AceGUI = LibStub("AceGUI-3.0")
local AceConfigRegistry = LibStub("AceConfigRegistry-3.0")

AceConfigDialog.OpenFrames = AceConfigDialog.OpenFrames or {}
AceConfigDialog.Status = AceConfigDialog.Status or {}
AceConfigDialog.frame = AceConfigDialog.frame or CreateFrame("Frame")

local OpenFrames = AceConfigDialog.OpenFrames
local Status = AceConfigDialog.Status

local function GetOptionsMemberValue(membername, option, options, path, appName)
    local member = option[membername]
    if type(member) == "function" then
        return member(option)
    elseif type(member) == "string" then
        local handler = options.handler or option.handler
        if handler and handler[member] then
            return handler[member](handler)
        end
    end
    return member
end

local function SetOptionsMemberValue(membername, option, options, path, appName, ...)
    local member = option[membername]
    if type(member) == "function" then
        return member(option, ...)
    elseif type(member) == "string" then
        local handler = options.handler or option.handler
        if handler and handler[member] then
            return handler[member](handler, ...)
        end
    end
end

local function FeedOptions(appName, options, container, rootframe, path, group, inline)
    local args = group.args
    if not args then return end

    local order = {}
    for key, value in pairs(args) do
        if type(value) == "table" then
            tinsert(order, key)
        end
    end

    table.sort(order, function(a, b)
        local orderA = args[a].order or 100
        local orderB = args[b].order or 100
        if orderA == orderB then
            return a < b
        end
        return orderA < orderB
    end)

    for _, key in ipairs(order) do
        local v = args[key]
        if type(v) == "table" and not v.hidden then
            local optType = v.type

            if optType == "group" then
                local groupinline = v.inline
                if groupinline then
                    local groupWidget = AceGUI:Create("InlineGroup")
                    groupWidget:SetTitle(v.name)
                    groupWidget:SetLayout("Flow")
                    groupWidget:SetFullWidth(true)
                    container:AddChild(groupWidget)
                    FeedOptions(appName, options, groupWidget, rootframe, path, v, true)
                end
            elseif optType == "execute" then
                local control = AceGUI:Create("Button")
                control:SetText(v.name)
                control:SetCallback("OnClick", function()
                    SetOptionsMemberValue("func", v, options, path, appName)
                end)
                container:AddChild(control)
            elseif optType == "toggle" then
                local control = AceGUI:Create("CheckBox")
                control:SetLabel(v.name)
                control:SetValue(GetOptionsMemberValue("get", v, options, path, appName) or false)
                control:SetCallback("OnValueChanged", function(widget, event, value)
                    SetOptionsMemberValue("set", v, options, path, appName, value)
                end)
                control:SetFullWidth(true)
                if v.desc then
                    control:SetDescription(v.desc)
                end
                container:AddChild(control)
            elseif optType == "range" then
                local control = AceGUI:Create("Slider")
                control:SetLabel(v.name)
                control:SetSliderValues(v.min or 0, v.max or 100, v.step or 1)
                control:SetValue(GetOptionsMemberValue("get", v, options, path, appName) or v.min or 0)
                control:SetIsPercent(v.isPercent)
                control:SetCallback("OnValueChanged", function(widget, event, value)
                    SetOptionsMemberValue("set", v, options, path, appName, value)
                end)
                control:SetFullWidth(true)
                container:AddChild(control)
            elseif optType == "select" then
                local control = AceGUI:Create("Dropdown")
                control:SetLabel(v.name)
                control:SetList(v.values)
                control:SetValue(GetOptionsMemberValue("get", v, options, path, appName))
                control:SetCallback("OnValueChanged", function(widget, event, value)
                    SetOptionsMemberValue("set", v, options, path, appName, value)
                end)
                control:SetFullWidth(true)
                container:AddChild(control)
            elseif optType == "input" then
                local control = AceGUI:Create("EditBox")
                control:SetLabel(v.name)
                control:SetText(GetOptionsMemberValue("get", v, options, path, appName) or "")
                control:SetCallback("OnEnterPressed", function(widget, event, value)
                    SetOptionsMemberValue("set", v, options, path, appName, value)
                end)
                control:SetFullWidth(true)
                container:AddChild(control)
            elseif optType == "color" then
                local control = AceGUI:Create("ColorPicker")
                control:SetLabel(v.name)
                control:SetHasAlpha(v.hasAlpha)
                local r, g, b, a = GetOptionsMemberValue("get", v, options, path, appName)
                control:SetColor(r or 1, g or 1, b or 1, a or 1)
                control:SetCallback("OnValueChanged", function(widget, event, r, g, b, a)
                    SetOptionsMemberValue("set", v, options, path, appName, r, g, b, a)
                end)
                control:SetFullWidth(true)
                container:AddChild(control)
            elseif optType == "description" then
                local control = AceGUI:Create("Label")
                control:SetText(v.name)
                control:SetFullWidth(true)
                container:AddChild(control)
            elseif optType == "header" then
                local control = AceGUI:Create("Heading")
                control:SetText(v.name)
                control:SetFullWidth(true)
                container:AddChild(control)
            end
        end
    end
end

local function FeedGroup(appName, options, container, rootframe, path)
    container:ReleaseChildren()

    local group = options
    if path and path ~= "" then
        for key in path:gmatch("[^\001]+") do
            if group.args and group.args[key] then
                group = group.args[key]
            end
        end
    end

    if group.type == "group" then
        container:SetLayout("Flow")
        FeedOptions(appName, options, container, rootframe, path, group, false)
    end
end

--- Open an options frame.
-- @param appName The name of the addon
-- @param container Optional container frame
function AceConfigDialog:Open(appName, container)
    local options = AceConfigRegistry:GetOptionsTable(appName, "dialog")
    if not options then
        error(MAJOR..":Open(appName): No options table registered for '"..tostring(appName).."'", 2)
    end

    local f

    if container then
        f = container
        f:ReleaseChildren()
    else
        if OpenFrames[appName] then
            local frame = OpenFrames[appName]
            frame:Show()
            return
        end

        f = AceGUI:Create("Frame")
        f:SetCallback("OnClose", function(widget)
            AceGUI:Release(widget)
            OpenFrames[appName] = nil
        end)

        OpenFrames[appName] = f
    end

    f:SetTitle(options.name or appName)
    f:SetLayout("Fill")

    if options.args then
        local tree = {}
        for key, group in pairs(options.args) do
            if type(group) == "table" and group.type == "group" and not group.inline then
                tinsert(tree, {
                    value = key,
                    text = group.name or key,
                    children = nil,
                })
            end
        end

        if #tree > 0 then
            local treeGroup = AceGUI:Create("TreeGroup")
            treeGroup:SetTree(tree)
            treeGroup:SetCallback("OnGroupSelected", function(widget, event, path)
                local scroll = AceGUI:Create("ScrollFrame")
                scroll:SetLayout("Flow")
                widget:ReleaseChildren()
                widget:AddChild(scroll)
                FeedGroup(appName, options, scroll, f, path)
            end)
            f:AddChild(treeGroup)

            if tree[1] then
                treeGroup:SelectByValue(tree[1].value)
            end
        else
            local scroll = AceGUI:Create("ScrollFrame")
            scroll:SetLayout("Flow")
            f:AddChild(scroll)
            FeedGroup(appName, options, scroll, f, nil)
        end
    end
end

--- Close an options frame.
-- @param appName The name of the addon
function AceConfigDialog:Close(appName)
    if OpenFrames[appName] then
        OpenFrames[appName]:Hide()
        AceGUI:Release(OpenFrames[appName])
        OpenFrames[appName] = nil
    end
end

--- Add the options to Blizzard's settings.
-- @param appName The name of the addon
-- @param parent Optional parent category
function AceConfigDialog:AddToBlizOptions(appName, name, parent)
    local options = AceConfigRegistry:GetOptionsTable(appName, "dialog")
    if not options then
        error(MAJOR..":AddToBlizOptions(appName): No options table registered for '"..tostring(appName).."'", 2)
    end

    name = name or options.name or appName

    local panel
    if Settings and Settings.RegisterCanvasLayoutCategory then
        -- Modern WoW (11.0+)
        local category
        panel = CreateFrame("Frame")
        panel.name = name

        panel.OnCommit = function() end
        panel.OnDefault = function() end
        panel.OnRefresh = function() end

        if parent then
            local parentCategory = Settings.GetCategory(parent)
            if parentCategory then
                category = Settings.RegisterCanvasLayoutSubcategory(parentCategory, panel, name)
            end
        else
            category = Settings.RegisterCanvasLayoutCategory(panel, name)
        end

        if category then
            Settings.RegisterAddOnCategory(category)
        end
    else
        -- Legacy settings panel
        panel = CreateFrame("Frame")
        panel.name = name
        if parent then
            panel.parent = parent
        end
        InterfaceOptions_AddCategory(panel)
    end

    panel:SetScript("OnShow", function(self)
        if not self.container then
            local container = AceGUI:Create("BlizOptionsGroup")
            container.frame:SetParent(self)
            container.frame:SetAllPoints()
            self.container = container
        end

        local scroll = AceGUI:Create("ScrollFrame")
        scroll:SetLayout("Flow")
        self.container:ReleaseChildren()
        self.container:SetLayout("Fill")
        self.container:AddChild(scroll)
        FeedGroup(appName, options, scroll, self, nil)
    end)

    return panel
end

--- Set the default size for a dialog.
-- @param appName The name of the addon
-- @param width Width
-- @param height Height
function AceConfigDialog:SetDefaultSize(appName, width, height)
    Status[appName] = Status[appName] or {}
    Status[appName].width = width
    Status[appName].height = height
end
