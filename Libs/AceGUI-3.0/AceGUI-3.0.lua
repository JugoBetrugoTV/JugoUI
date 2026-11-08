--- AceGUI-3.0 provides GUI building blocks.
-- @class file
-- @name AceGUI-3.0

local MAJOR, MINOR = "AceGUI-3.0", 43
local AceGUI = LibStub:NewLibrary(MAJOR, MINOR)

if not AceGUI then return end

local xpcall = xpcall
local select, pairs, next, type, tostring = select, pairs, next, type, tostring
local error, assert = error, assert
local setmetatable, rawget, rawset = setmetatable, rawget, rawset
local math_max = math.max

AceGUI.WidgetRegistry = AceGUI.WidgetRegistry or {}
AceGUI.LayoutRegistry = AceGUI.LayoutRegistry or {}
AceGUI.WidgetBase = AceGUI.WidgetBase or {}
AceGUI.WidgetContainerBase = AceGUI.WidgetContainerBase or {}
AceGUI.WidgetVersions = AceGUI.WidgetVersions or {}
AceGUI.tooltip = AceGUI.tooltip or CreateFrame("GameTooltip", "AceGUITooltip", UIParent, "GameTooltipTemplate")

local WidgetRegistry = AceGUI.WidgetRegistry
local LayoutRegistry = AceGUI.LayoutRegistry
local WidgetVersions = AceGUI.WidgetVersions

local function errorhandler(err)
    return geterrorhandler()(err)
end

local function safecall(func, ...)
    if func then
        return xpcall(func, errorhandler, ...)
    end
end

AceGUI.objPools = AceGUI.objPools or {}

local function new(type)
    local pool = AceGUI.objPools[type]
    if pool then
        local obj = next(pool)
        if obj then
            pool[obj] = nil
            return obj
        end
    end
end

local function del(obj, type)
    if not AceGUI.objPools[type] then
        AceGUI.objPools[type] = {}
    end
    AceGUI.objPools[type][obj] = true
end

--- Create a new AceGUI widget.
-- @param type The type of widget to create
function AceGUI:Create(type)
    if WidgetRegistry[type] then
        local widget = new(type)
        if not widget then
            widget = WidgetRegistry[type]()
            widget.AceGUIWidgetVersion = WidgetVersions[type]
        end
        safecall(widget.OnAcquire, widget)
        return widget
    end
end

--- Release a widget back to the pool.
-- @param widget The widget to release
function AceGUI:Release(widget)
    safecall(widget.OnRelease, widget)
    widget:SetCallback("OnRelease", nil)

    if widget.children then
        for i = #widget.children, 1, -1 do
            AceGUI:Release(widget.children[i])
            widget.children[i] = nil
        end
    end

    widget.frame:ClearAllPoints()
    widget.frame:Hide()
    widget.frame:SetParent(UIParent)
    widget.frame.width = nil
    widget.frame.height = nil

    if widget.content then
        widget.content.width = nil
        widget.content.height = nil
    end

    del(widget, widget.type)
end

function AceGUI:SetFocus(widget)
    if self.focus and self.focus ~= widget then
        safecall(self.focus.ClearFocus, self.focus)
    end
    self.focus = widget
end

function AceGUI:ClearFocus()
    if self.focus then
        safecall(self.focus.ClearFocus, self.focus)
        self.focus = nil
    end
end

--- Get the version of a widget type.
-- @param name The name of the widget
function AceGUI:GetWidgetVersion(name)
    return WidgetVersions[name]
end

--- Register a widget type.
-- @param name The name of the widget
-- @param constructor The constructor function
-- @param version The version of the widget
function AceGUI:RegisterWidgetType(name, constructor, version)
    if WidgetVersions[name] and WidgetVersions[name] >= version then return end

    WidgetVersions[name] = version
    WidgetRegistry[name] = constructor
end

--- Register a layout algorithm.
-- @param name The name of the layout
-- @param func The layout function
function AceGUI:RegisterLayout(name, func)
    LayoutRegistry[name] = func
end

local WidgetBase = AceGUI.WidgetBase

WidgetBase.SetCallback = function(self, name, func)
    self.events = self.events or {}
    self.events[name] = func
end

WidgetBase.Fire = function(self, name, ...)
    if self.events and self.events[name] then
        local success, ret = safecall(self.events[name], self, name, ...)
        if success then return ret end
    end
end

WidgetBase.SetWidth = function(self, width)
    self.frame:SetWidth(width)
    self.frame.width = width
end

WidgetBase.SetRelativeWidth = function(self, width)
    self.relWidth = width
    self.width = "relative"
end

WidgetBase.SetHeight = function(self, height)
    self.frame:SetHeight(height)
    self.frame.height = height
end

WidgetBase.IsVisible = function(self)
    return self.frame:IsVisible()
end

WidgetBase.IsShown = function(self)
    return self.frame:IsShown()
end

WidgetBase.Release = function(self)
    AceGUI:Release(self)
end

WidgetBase.SetPoint = function(self, ...)
    self.frame:SetPoint(...)
end

WidgetBase.ClearAllPoints = function(self)
    self.frame:ClearAllPoints()
end

WidgetBase.GetNumPoints = function(self)
    return self.frame:GetNumPoints()
end

WidgetBase.GetPoint = function(self, ...)
    return self.frame:GetPoint(...)
end

WidgetBase.SetParent = function(self, parent)
    local frame = self.frame
    if type(parent) == "table" and parent.content then
        frame:SetParent(parent.content)
    elseif type(parent) == "table" and parent.frame then
        frame:SetParent(parent.frame)
    else
        frame:SetParent(parent)
    end
end

WidgetBase.SetFullWidth = function(self, fullWidth)
    self.fullWidth = fullWidth
end

WidgetBase.SetFullHeight = function(self, fullHeight)
    self.fullHeight = fullHeight
end

WidgetBase.GetUserDataTable = function(self)
    return self.userdata
end

WidgetBase.SetUserData = function(self, key, value)
    self.userdata = self.userdata or {}
    self.userdata[key] = value
end

WidgetBase.GetUserData = function(self, key)
    return self.userdata and self.userdata[key]
end

local WidgetContainerBase = AceGUI.WidgetContainerBase

WidgetContainerBase.AddChild = function(self, child, beforeWidget)
    if beforeWidget then
        local siblingIndex = 1
        for i, widget in pairs(self.children) do
            if widget == beforeWidget then
                siblingIndex = i
                break
            end
        end
        tinsert(self.children, siblingIndex, child)
    else
        tinsert(self.children, child)
    end
    child:SetParent(self)
    child.parent = self
    child.frame:Show()
    self:DoLayout()
end

WidgetContainerBase.AddChildren = function(self, ...)
    for i = 1, select("#", ...) do
        local child = select(i, ...)
        tinsert(self.children, child)
        child:SetParent(self)
        child.parent = self
        child.frame:Show()
    end
    self:DoLayout()
end

WidgetContainerBase.ReleaseChildren = function(self)
    local children = self.children
    for i = 1, #children do
        AceGUI:Release(children[i])
        children[i] = nil
    end
end

WidgetContainerBase.SetLayout = function(self, layout)
    self.layout = layout
end

WidgetContainerBase.DoLayout = function(self)
    local layout = self.layout or "List"
    if LayoutRegistry[layout] then
        LayoutRegistry[layout](self.content or self.frame, self.children)
    end
end

WidgetContainerBase.PauseLayout = function(self)
    self.layoutPaused = true
end

WidgetContainerBase.ResumeLayout = function(self)
    self.layoutPaused = nil
    self:DoLayout()
end

for method, func in pairs(WidgetBase) do
    WidgetContainerBase[method] = WidgetContainerBase[method] or func
end

-- Register default layouts
AceGUI:RegisterLayout("Fill", function(content, children)
    if children[1] then
        children[1]:SetWidth(content:GetWidth() or 0)
        children[1]:SetHeight(content:GetHeight() or 0)
        children[1]:ClearAllPoints()
        children[1]:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    end
end)

AceGUI:RegisterLayout("List", function(content, children)
    local height = 0
    local width = content:GetWidth() or 0

    for i = 1, #children do
        local child = children[i]

        local frame = child.frame
        frame:ClearAllPoints()

        if child.fullWidth then
            child:SetWidth(width)
        elseif child.width == "relative" then
            child:SetWidth(width * (child.relWidth or 1))
        end

        if i == 1 then
            frame:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
        else
            frame:SetPoint("TOPLEFT", children[i-1].frame, "BOTTOMLEFT", 0, 0)
        end

        height = height + (frame.height or frame:GetHeight() or 0)
    end

    safecall(content.obj.LayoutFinished, content.obj, nil, height)
end)

AceGUI:RegisterLayout("Flow", function(content, children)
    local width = content:GetWidth() or 0
    local height = 0
    local rowHeight = 0
    local usedWidth = 0

    for i = 1, #children do
        local child = children[i]
        local frame = child.frame
        local frameWidth = frame.width or frame:GetWidth() or 0
        local frameHeight = frame.height or frame:GetHeight() or 0

        if child.fullWidth then
            child:SetWidth(width)
            frameWidth = width
        elseif child.width == "relative" then
            child:SetWidth(width * (child.relWidth or 1))
            frameWidth = width * (child.relWidth or 1)
        end

        frame:ClearAllPoints()

        if usedWidth > 0 and usedWidth + frameWidth > width then
            height = height + rowHeight
            rowHeight = 0
            usedWidth = 0
        end

        if usedWidth == 0 then
            frame:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -height)
        else
            frame:SetPoint("TOPLEFT", children[i-1].frame, "TOPRIGHT", 0, 0)
        end

        rowHeight = math_max(rowHeight, frameHeight)
        usedWidth = usedWidth + frameWidth
    end

    height = height + rowHeight
    safecall(content.obj.LayoutFinished, content.obj, nil, height)
end)
