--[[
LibDBIcon-1.0 - Library to handle minimap icons.
Minimal implementation for JugoUI.
]]

local MAJOR, MINOR = "LibDBIcon-1.0", 54
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.objects = lib.objects or {}
lib.callbackRegistered = lib.callbackRegistered or nil
lib.callbacks = lib.callbacks or LibStub("CallbackHandler-1.0"):New(lib)
lib.radius = lib.radius or 5
lib.tooltip = lib.tooltip or GameTooltip

local LibDataBroker = LibStub("LibDataBroker-1.1")

local minimapShapes = {
    ["ROUND"] = {true, true, true, true},
    ["SQUARE"] = {false, false, false, false},
    ["CORNER-TOPLEFT"] = {false, false, false, true},
    ["CORNER-TOPRIGHT"] = {false, false, true, false},
    ["CORNER-BOTTOMLEFT"] = {false, true, false, false},
    ["CORNER-BOTTOMRIGHT"] = {true, false, false, false},
    ["SIDE-LEFT"] = {false, true, false, true},
    ["SIDE-RIGHT"] = {true, false, true, false},
    ["SIDE-TOP"] = {false, false, true, true},
    ["SIDE-BOTTOM"] = {true, true, false, false},
    ["TRICORNER-TOPLEFT"] = {false, true, true, true},
    ["TRICORNER-TOPRIGHT"] = {true, false, true, true},
    ["TRICORNER-BOTTOMLEFT"] = {true, true, false, true},
    ["TRICORNER-BOTTOMRIGHT"] = {true, true, true, false},
}

local function getAngle(x, y)
    return math.deg(math.atan2(y, x))
end

local function updatePosition(button)
    local db = button.db
    if not db then return end

    local minimapAngle = db.minimapPos or 225
    local radius = 80

    if db.lock then
        radius = radius + lib.radius
    end

    local radian = math.rad(minimapAngle)
    local x = math.cos(radian) * radius
    local y = math.sin(radian) * radius

    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function onDragStart(self)
    self:LockHighlight()
    self.isMouseDown = true
    self:SetScript("OnUpdate", function(self)
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        cx, cy = cx / scale, cy / scale
        self.db.minimapPos = getAngle(cx - mx, cy - my)
        updatePosition(self)
    end)
end

local function onDragStop(self)
    self:SetScript("OnUpdate", nil)
    self.isMouseDown = nil
    self:UnlockHighlight()
end

local function onClick(self, b)
    local obj = self.dataObject
    if obj.OnClick then
        obj.OnClick(self, b)
    end
end

local function onEnter(self)
    if self.isMouseDown then return end

    local obj = self.dataObject
    if obj.OnTooltipShow then
        lib.tooltip:SetOwner(self, "ANCHOR_LEFT")
        obj.OnTooltipShow(lib.tooltip)
        lib.tooltip:Show()
    elseif obj.OnEnter then
        obj.OnEnter(self)
    end
end

local function onLeave(self)
    local obj = self.dataObject
    if obj.OnTooltipShow then
        lib.tooltip:Hide()
    elseif obj.OnLeave then
        obj.OnLeave(self)
    end
end

local function createButton(name, object, db)
    local button = CreateFrame("Button", "LibDBIcon10_"..name, Minimap)
    button.dataObject = object
    button.db = db
    button:SetFrameStrata("MEDIUM")
    button:SetSize(31, 31)
    button:SetFrameLevel(8)
    button:RegisterForClicks("anyUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture(136477) -- Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight

    local overlay = button:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture(136430) -- Interface\\Minimap\\MiniMap-TrackingBorder
    overlay:SetPoint("TOPLEFT")
    button.overlay = overlay

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(24, 24)
    background:SetTexture(136467) -- Interface\\Minimap\\UI-Minimap-Background
    background:SetPoint("CENTER")
    button.background = background

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    button.icon = icon

    button:SetScript("OnEnter", onEnter)
    button:SetScript("OnLeave", onLeave)
    button:SetScript("OnClick", onClick)
    button:SetScript("OnDragStart", onDragStart)
    button:SetScript("OnDragStop", onDragStop)

    button:SetMovable(true)

    lib.objects[name] = button

    if object.icon then
        icon:SetTexture(object.icon)
    end

    lib.callbacks:Fire("LibDBIcon_IconCreated", button, name)

    return button
end

function lib:Register(name, object, db)
    if not db or not db.hide then
        db = db or {}
        db.minimapPos = db.minimapPos or 225
    end

    local button = createButton(name, object, db)
    updatePosition(button)

    if not db.hide then
        button:Show()
    else
        button:Hide()
    end
end

function lib:Lock(name)
    if lib.objects[name] then
        lib.objects[name]:SetScript("OnDragStart", nil)
        lib.objects[name]:SetScript("OnDragStop", nil)
    end
end

function lib:Unlock(name)
    if lib.objects[name] then
        lib.objects[name]:SetScript("OnDragStart", onDragStart)
        lib.objects[name]:SetScript("OnDragStop", onDragStop)
    end
end

function lib:Hide(name)
    if lib.objects[name] then
        lib.objects[name]:Hide()
    end
end

function lib:Show(name)
    if lib.objects[name] then
        lib.objects[name]:Show()
        updatePosition(lib.objects[name])
    end
end

function lib:IsRegistered(name)
    return lib.objects[name] and true or false
end

function lib:GetMinimapButton(name)
    return lib.objects[name]
end

function lib:Refresh(name, db)
    local button = lib.objects[name]
    if button then
        button.db = db
        updatePosition(button)
    end
end

function lib:GetButtonList()
    local list = {}
    for name in pairs(lib.objects) do
        list[#list + 1] = name
    end
    return list
end

lib.RegisterCallback = lib.callbacks.RegisterCallback
lib.UnregisterCallback = lib.callbacks.UnregisterCallback
lib.UnregisterAllCallbacks = lib.callbacks.UnregisterAllCallbacks
