-- JugoUI Custom Action Bars (built on LibActionButton-1.0)
-- Five JugoUI bars (main bar with paging + four multi bars) plus holders for
-- Blizzard's pet and stance bars. The secure buttons and the paging machinery are
-- LibActionButton's (the same library ElvUI / Bartender use: it follows the
-- vehicle / override / bonus / skyriding bars correctly); this module owns the
-- bar frames, the layout, the keybinds, the hiding of Blizzard's bars and the
-- objective tracker offset.
--
-- "Live" means: the JugoUI bars are shown and Blizzard's are hidden. Everything
-- that touches protected frames runs out of combat only (Util.AfterCombat), and
-- switching the module off hands everything back -- Blizzard's bars, the pet /
-- stance bars, the tracker position and the keybinds.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local CB = JugoUI.Core:CreateModule("CustomBars", true)
JugoUI.CustomBars = CB

CB.bars = {}        -- "bar1".."bar5" + the pet / stance holders
CB.live = false
CB.unlocked = false

CB.defaults = {
    enabled = true,
    size = 38, spacing = 4,
    bar1 = true, bar2 = true, bar3 = true, bar4 = true, bar5 = true,
    moveTracker = true,
    showEmpty = true,
    procGlow = true,
    rangeIndicator = true,   -- red tint when the target is out of range
}

local NUM_BUTTONS = 12
local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"

-- Page macro -> state for the paged main bar. Each state is an action page;
-- LibActionButton maps state N to the action slot (N-1)*12 + buttonIndex.
local PAGE_MACRO = "[overridebar] 18; [vehicleui][possessbar] 16; [shapeshift] 17; "
    .. "[bonusbar:5] 11; [bonusbar:1] 7; [bonusbar:2] 8; [bonusbar:3] 9; [bonusbar:4] 10; "
    .. "[bar:2] 2; [bar:3] 3; [bar:4] 4; [bar:5] 5; [bar:6] 6; 1"

local BAR_DEFS = {
    { key = "bar1", paged = true,  binding = "ACTIONBUTTON",          default = { "BOTTOM", 0, 70 } },
    { key = "bar2", offset = 60,   binding = "MULTIACTIONBAR1BUTTON", default = { "BOTTOM", 0, 112 } },
    { key = "bar3", offset = 48,   binding = "MULTIACTIONBAR2BUTTON", default = { "BOTTOM", 0, 154 } },
    { key = "bar4", offset = 24,   binding = "MULTIACTIONBAR3BUTTON", default = { "RIGHT", -4, 0 },  vertical = true },
    { key = "bar5", offset = 36,   binding = "MULTIACTIONBAR4BUTTON", default = { "RIGHT", -46, 0 }, vertical = true },
}

local HOLDERS = {
    { key = "petbar",    name = "JugoUIHolder_petbar",    w = 330, h = 36, default = { "BOTTOM", 0, 200 },    frame = function() return _G.PetActionBar end },
    { key = "stancebar", name = "JugoUIHolder_stancebar", w = 240, h = 36, default = { "BOTTOM", -330, 200 }, frame = function() return _G.StanceBar end },
}

local BLIZZ_BUTTON_PREFIXES = {
    "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton", "MultiBarLeftButton",
}

local lib                  -- LibActionButton, looked up when the module starts
local blizzAlpha = setmetatable({}, { __mode = "k" })   -- Blizzard bar -> its alpha before we hid it
local attached = setmetatable({}, { __mode = "k" })     -- Blizzard pet / stance bar -> { holder, parent, points }
local trackerState = { moving = false }

local function PointsOf(region)
    local points = {}
    for i = 1, region:GetNumPoints() do points[i] = { region:GetPoint(i) } end
    return points
end

local function IsClassic() return JugoUI.IS_CLASSIC end

-- ---- saved positions ----------------------------------------------------------------------------
function CB:Positions()
    local positions = self:GetSetting("positions")
    if type(positions) ~= "table" then
        positions = {}
        self:SetSetting("positions", positions)
    end
    return positions
end

-- { point = , relPoint = , x = , y = }  (older saves have no relPoint)
function CB:PlaceFrame(frame, key, default)
    local pos = self:Positions()[key]
    frame:ClearAllPoints()
    if type(pos) == "table" and pos.point then
        frame:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x, pos.y)
    else
        frame:SetPoint(default[1], UIParent, default[1], default[2], default[3])
    end
end

function CB:SavePosition(key, frame)
    local point, _, relPoint, x, y = frame:GetPoint()
    x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
    self:Positions()[key] = { point = point, relPoint = relPoint, x = x, y = y }
    self:SetSetting("positions", self:Positions())
end

-- ---- Blizzard's bars ------------------------------------------------------------------------------
-- Hidden by alpha 0 and by switching their buttons' mouse off, so the invisible
-- originals do not steal clicks. No Hide / SetParent (taints).
local function BlizzardBars()
    return { _G.MainMenuBar, _G.MainActionBar, _G.MultiBarBottomLeft, _G.MultiBarBottomRight,
             _G.MultiBarRight, _G.MultiBarLeft }
end

function CB:SetBlizzardButtonsMouse(enabled)
    if InCombatLockdown() then return end
    for _, prefix in ipairs(BLIZZ_BUTTON_PREFIXES) do
        for i = 1, NUM_BUTTONS do
            local btn = _G[prefix .. i]
            if btn then pcall(btn.EnableMouse, btn, enabled) end
        end
    end
end

function CB:InRestrictedPvP()
    if not (C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive
            and Enum and Enum.AddOnRestrictionType) then
        return false
    end
    local ok, active = pcall(C_RestrictedActions.IsAddOnRestrictionActive, Enum.AddOnRestrictionType.PvPMatch)
    return ok and active == true
end

function CB:HideBlizzardBars()
    if self:InRestrictedPvP() then return end
    for _, f in pairs(BlizzardBars()) do
        if blizzAlpha[f] == nil then blizzAlpha[f] = f:GetAlpha() end
        pcall(f.SetAlpha, f, 0)
    end
    self:SetBlizzardButtonsMouse(false)
end

function CB:RestoreBlizzardBars()
    for _, f in pairs(BlizzardBars()) do
        pcall(f.SetAlpha, f, blizzAlpha[f] or 1)
        blizzAlpha[f] = nil
    end
    self:SetBlizzardButtonsMouse(true)
end

-- In a rated PvP match addons are restricted: give Blizzard's bars back for the
-- duration and hide ours.
function CB:UpdatePvPMode()
    if not self.live then return end
    Util.AfterCombat("CustomBars.pvp", function()
        if not CB.live then return end
        if CB:InRestrictedPvP() then
            if not CB.pvpFallback then
                CB.pvpFallback = true
                CB:RestoreBlizzardBars()
                for _, def in ipairs(BAR_DEFS) do
                    local bar = CB.bars[def.key]
                    if bar then bar:Hide() end
                end
                Util.Print("PvP-Match erkannt - Blizzard-Bars aktiv.")
            end
        else
            if CB.pvpFallback then
                CB.pvpFallback = false
                for _, def in ipairs(BAR_DEFS) do
                    local bar = CB.bars[def.key]
                    if bar then bar:SetShown(CB:GetSetting(def.key) ~= false) end
                end
            end
            CB:HideBlizzardBars()
        end
    end)
end

-- ---- buttons -------------------------------------------------------------------------------------------
-- keyBoundTarget has to be part of EVERY config handed to LAB: UpdateConfig merges
-- with LAB's defaults only, so a config without it would drop the hotkey display.
local function ButtonConfig(binding)
    return {
        keyBoundTarget = binding,
        outOfRangeColoring = (CB:GetSetting("rangeIndicator") ~= false) and "button" or "none",
        tooltip = "enabled",
        showGrid = CB:GetSetting("showEmpty") ~= false,
        handleOverlay = CB:GetSetting("procGlow") ~= false,   -- spell-proc / activation glows
        clickOnDown = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") or false,
        colors = {
            range = { 0.9, 0.2, 0.2 },
            mana = { 0.35, 0.35, 0.9 },
            usable = { 1, 1, 1 },
            notUsable = { 0.4, 0.4, 0.4 },
        },
        hideElements = { equipped = false, border = false, borderIfEmpty = false },
    }
end

-- "Shift-F" -> "S-F", "Mousewheel Up" -> "WU" ... (longer patterns first)
local KEY_ABBR = {
    { "SHIFT%-", "S-" }, { "CTRL%-", "C-" }, { "ALT%-", "A-" }, { "META%-", "M-" },
    { "MOUSEWHEELUP", "WU" }, { "MOUSEWHEELDOWN", "WD" },
    { "NUMPAD", "N" }, { "BUTTON", "M" }, { "SPACE", "SPC" },
}

local function FixHotkey(_, button)
    local hk = button.HotKey
    if not hk then return end
    local text = hk:GetText()
    if not text or text == "" or text == _G.RANGE_INDICATOR then return end
    for _, p in ipairs(KEY_ABBR) do text = text:gsub(p[1], p[2]) end
    hk:SetText(text)
end

-- JugoUI look (ElvUI style): no gold border, cropped icon, dark backdrop with a
-- 1px frame. LAB still owns icon / cooldown / hotkey / count; only their look and
-- placement are changed here. These buttons are ours, so nothing has to be undone.
function CB:StyleButton(btn)
    if btn._jugoStyled then return end
    btn._jugoStyled = true
    local name = btn:GetName()
    local icon = btn.icon or (name and _G[name .. "Icon"])

    -- LAB calls postKeybind(nil, button) after it sets the hotkey text
    btn.postKeybind = FixHotkey
    FixHotkey(nil, btn)

    local nt = btn.NormalTexture
    if nt then nt:SetTexture(nil); nt:SetAlpha(0); nt:Hide() end
    if btn.GetNormalTexture then
        local nt2 = btn:GetNormalTexture()
        if nt2 then nt2:SetTexture(nil); nt2:SetAlpha(0); nt2:Hide() end
    end
    if btn.Border then pcall(btn.Border.Hide, btn.Border) end
    if btn.SlotBackground then pcall(btn.SlotBackground.Hide, btn.SlotBackground) end

    if not btn.jugoBG then
        local border = btn:CreateTexture(nil, "BACKGROUND", nil, -8)
        border:SetPoint("TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", 1, -1)
        border:SetColorTexture(0, 0, 0, 1)
        btn.jugoBorder = border
        local bg = btn:CreateTexture(nil, "BACKGROUND", nil, -7)
        bg:SetPoint("TOPLEFT")
        bg:SetPoint("BOTTOMRIGHT")
        bg:SetColorTexture(0.05, 0.05, 0.07, 0.9)
        btn.jugoBG = bg
    end

    if icon then
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
        icon:SetDrawLayer("ARTWORK", -1)
    end
end

local function PlaceButton(btn, bar, def, i, size, spacing)
    btn:SetSize(size, size)
    btn:ClearAllPoints()
    if def.vertical then
        btn:SetPoint("TOP", bar, "TOP", 0, -((i - 1) * (size + spacing)))
    else
        btn:SetPoint("LEFT", bar, "LEFT", (i - 1) * (size + spacing), 0)
    end
end

-- ---- bar factory ------------------------------------------------------------------------------------------
function CB:CreateBar(def, index)
    local size, spacing = self:GetSetting("size"), self:GetSetting("spacing")
    local length = NUM_BUTTONS * (size + spacing) - spacing

    local bar = CreateFrame("Frame", "JugoUIBar" .. index, UIParent, "SecureHandlerStateTemplate")
    if def.vertical then bar:SetSize(size, length) else bar:SetSize(length, size) end
    bar:SetFrameStrata("MEDIUM")
    bar:SetMovable(true)
    bar.def = def
    bar.buttons = {}
    self:PlaceFrame(bar, def.key, def.default)

    for i = 1, NUM_BUTTONS do
        -- keyBoundTarget tells LAB which native binding's key to DISPLAY as the
        -- hotkey; the actual key is routed to the button by an override binding
        -- (UpdateBindings), the same trick ElvUI uses
        local cfg = ButtonConfig(def.binding .. i)
        local btn = lib:CreateButton(i, "JugoUIBar" .. index .. "Button" .. i, bar, cfg)
        PlaceButton(btn, bar, def, i, size, spacing)
        self:StyleButton(btn)
        if def.paged then
            -- every page the driver can produce -> its action slot
            for p = 1, 18 do btn:SetState(p, "action", (p - 1) * NUM_BUTTONS + i) end
            btn:SetState(0, "action", i)
        else
            btn:SetState(0, "action", def.offset + i)
        end
        bar.buttons[i] = btn
    end

    if def.paged then
        bar:SetAttribute("_onstate-page", [[
            self:SetAttribute("state", newstate)
            control:ChildUpdate("state", newstate)
        ]])
    else
        bar:SetAttribute("state", 0)
    end

    self.bars[def.key] = bar
    return bar
end

function CB:CreateHolder(def)
    local holder = CreateFrame("Frame", def.name, UIParent)
    holder:SetSize(def.w, def.h)
    holder:SetMovable(true)
    holder.buttons = {}
    self:PlaceFrame(holder, def.key, def.default)
    self.bars[def.key] = holder
    return holder
end

-- Created once, the first time the module goes live (out of combat).
function CB:EnsureBuilt()
    if self.built then return end
    self.built = true
    for index, def in ipairs(BAR_DEFS) do self:CreateBar(def, index) end
    if not IsClassic() then
        for _, def in ipairs(HOLDERS) do self:CreateHolder(def) end
    end
end

-- ---- keybinds -----------------------------------------------------------------------------------------------
-- The user's action-bar keys are bound to OUR buttons through override bindings
-- (the native ACTIONBUTTONx commands drive Blizzard's hidden bar).
function CB:UpdateBindings()
    if not self.live then return end
    Util.AfterCombat("CustomBars.bindings", function()
        if not CB.live then return end
        for _, def in ipairs(BAR_DEFS) do
            local bar = CB.bars[def.key]
            if bar then
                ClearOverrideBindings(bar)
                for i, btn in ipairs(bar.buttons) do
                    for _, key in ipairs({ GetBindingKey(def.binding .. i) }) do
                        if key then SetOverrideBindingClick(bar, false, key, btn:GetName()) end
                    end
                end
            end
        end
    end)
end

-- ---- pet + stance holders --------------------------------------------------------------------------------------
-- Blizzard's bars are re-anchored into our holders, never replaced; the original
-- parent and anchors are remembered so they can be given back.
local pinHooked = setmetatable({}, { __mode = "k" })

function CB:AttachPetStance()
    if IsClassic() then return end
    for _, def in ipairs(HOLDERS) do
        local blizz, holder = def.frame(), self.bars[def.key]
        if blizz and holder then
            if not attached[blizz] then
                attached[blizz] = { holder = holder, parent = blizz:GetParent(), points = PointsOf(blizz) }
            end
            attached[blizz].holder = holder
            holder:Show()
            pcall(blizz.SetParent, blizz, holder)
            pcall(blizz.ClearAllPoints, blizz)
            pcall(blizz.SetPoint, blizz, "CENTER", holder, "CENTER", 0, 0)
            if not pinHooked[blizz] then
                pinHooked[blizz] = true
                -- Edit Mode re-anchors managed bars: pin it back
                hooksecurefunc(blizz, "SetPoint", function(b)
                    local a = attached[b]
                    if not a or a.pinning or InCombatLockdown() then return end
                    a.pinning = true
                    pcall(b.ClearAllPoints, b)
                    pcall(b.SetPoint, b, "CENTER", a.holder, "CENTER", 0, 0)
                    a.pinning = false
                end)
            end
        end
    end
end

function CB:DetachPetStance()
    for _, def in ipairs(HOLDERS) do
        local blizz = def.frame()
        local a = blizz and attached[blizz]
        if a then
            attached[blizz] = nil
            pcall(blizz.SetParent, blizz, a.parent or UIParent)
            pcall(blizz.ClearAllPoints, blizz)
            for _, p in ipairs(a.points) do pcall(blizz.SetPoint, blizz, p[1], p[2], p[3], p[4], p[5]) end
        end
        local holder = self.bars[def.key]
        if holder then holder:Hide() end
    end
end

-- ---- objective tracker ---------------------------------------------------------------------------------------------
-- Moved left of the right-hand bars; its original anchors are remembered.
function CB:UpdateTrackerOffset()
    local tracker = _G.ObjectiveTrackerFrame
    if not tracker then return end
    if not self.live then return end
    Util.AfterCombat("CustomBars.tracker", function()
        if not CB.live then return end
        local cols = 0
        if CB:GetSetting("bar4") ~= false then cols = cols + 1 end
        if CB:GetSetting("bar5") ~= false then cols = cols + 1 end
        if CB:GetSetting("moveTracker") == false or cols == 0 then
            CB:ReleaseTracker()
            return
        end

        local size, spacing = CB:GetSetting("size"), CB:GetSetting("spacing")
        local off = 10 + cols * (size + spacing) + 8
        if not trackerState.points then trackerState.points = PointsOf(tracker) end
        CB._trackerPinned = off

        if not CB._trackerHooked then
            CB._trackerHooked = true
            hooksecurefunc(tracker, "SetPoint", function(t)
                local pin = CB._trackerPinned
                if not pin or trackerState.moving or InCombatLockdown() then return end
                trackerState.moving = true
                pcall(t.ClearAllPoints, t)
                pcall(t.SetPoint, t, "TOPRIGHT", UIParent, "TOPRIGHT", -pin, -280)
                trackerState.moving = false
            end)
        end

        trackerState.moving = true
        pcall(tracker.ClearAllPoints, tracker)
        pcall(tracker.SetPoint, tracker, "TOPRIGHT", UIParent, "TOPRIGHT", -off, -280)
        trackerState.moving = false
    end)
end

function CB:ReleaseTracker()
    local tracker = _G.ObjectiveTrackerFrame
    local points = trackerState.points
    self._trackerPinned = nil
    trackerState.points = nil
    if tracker and points then
        trackerState.moving = true
        pcall(tracker.ClearAllPoints, tracker)
        for _, p in ipairs(points) do pcall(tracker.SetPoint, tracker, p[1], p[2], p[3], p[4], p[5]) end
        trackerState.moving = false
    end
end

-- ---- unlock / lock -------------------------------------------------------------------------------------------------
function CB:Unlock()
    if not self.live then
        Util.Print("Eigene Actionbars sind nicht aktiv.")
        return
    end
    self.unlocked = true
    for key, bar in pairs(self.bars) do
        if not bar.dragOverlay then
            local o = CreateFrame("Frame", nil, bar)
            o:SetAllPoints()
            o:SetFrameStrata("HIGH")
            o:SetFrameLevel(bar:GetFrameLevel() + 20)
            o:EnableMouse(true)
            o:RegisterForDrag("LeftButton")
            local tex = o:CreateTexture(nil, "OVERLAY")
            tex:SetAllPoints()
            tex:SetColorTexture(0, 0.6, 0.3, 0.3)
            local label = o:CreateFontString(nil, "OVERLAY")
            label:SetFont(FONT, 13, "OUTLINE")
            label:SetPoint("CENTER")
            label:SetText(key:upper())
            o:SetScript("OnDragStart", function()
                if not InCombatLockdown() then bar:StartMoving() end
            end)
            o:SetScript("OnDragStop", function()
                bar:StopMovingOrSizing()
                CB:SavePosition(key, bar)
            end)
            bar.dragOverlay = o
        end
        bar.dragOverlay:Show()
    end
    Util.Print("Actionbars entsperrt - ziehen zum Verschieben, dann sperren.")
end

function CB:Lock(silent)
    self.unlocked = false
    for _, bar in pairs(self.bars) do
        if bar.dragOverlay then bar.dragOverlay:Hide() end
    end
    if silent ~= true then Util.Print("Actionbars gesperrt.") end
end

-- ---- layout --------------------------------------------------------------------------------------------------------
-- Size, spacing, visibility, button options (protected: out of combat only).
function CB:ApplyLayout()
    if not self.live then return end
    Util.AfterCombat("CustomBars.layout", function()
        if not CB.live then return end
        local size, spacing = CB:GetSetting("size"), CB:GetSetting("spacing")
        local length = NUM_BUTTONS * (size + spacing) - spacing
        for _, def in ipairs(BAR_DEFS) do
            local bar = CB.bars[def.key]
            if bar then
                if def.vertical then bar:SetSize(size, length) else bar:SetSize(length, size) end
                for i, btn in ipairs(bar.buttons) do
                    PlaceButton(btn, bar, def, i, size, spacing)
                    if btn.UpdateConfig then pcall(btn.UpdateConfig, btn, ButtonConfig(def.binding .. i)) end
                end
                if not CB.pvpFallback then bar:SetShown(CB:GetSetting(def.key) ~= false) end
            end
        end
        CB:UpdateBindings()
        CB:UpdateTrackerOffset()
    end)
end

-- ---- going live / dark ----------------------------------------------------------------------------------------------
function CB:GoLive()
    self.live = true
    self:EnsureBuilt()
    RegisterStateDriver(self.bars.bar1, "page", PAGE_MACRO)
    for _, def in ipairs(BAR_DEFS) do
        local bar = self.bars[def.key]
        bar:SetShown(self:GetSetting(def.key) ~= false)
    end
    self:UpdatePvPMode()
    self:AttachPetStance()
    self:ApplyLayout()
end

function CB:GoDark()
    self.live = false
    self:Lock(true)
    if self.bars.bar1 then UnregisterStateDriver(self.bars.bar1, "page") end
    for _, def in ipairs(BAR_DEFS) do
        local bar = self.bars[def.key]
        if bar then
            ClearOverrideBindings(bar)
            bar:Hide()
        end
    end
    self:DetachPetStance()
    self:RestoreBlizzardBars()
    self:ReleaseTracker()
    self.pvpFallback = false
end

-- Make the secure state match "active": the module is on and supported here.
function CB:Reconcile()
    Util.AfterCombat("CustomBars.reconcile", function()
        local want = CB.active and CB.supported
        if want and not CB.live then
            CB:GoLive()
        elseif not want and CB.live then
            CB:GoDark()
        end
    end)
end

-- ---- lifecycle -----------------------------------------------------------------------------------------------------------
function CB:OnInitialize()
    -- one-time migration of old profiles: bars 4 and 5 default to on
    local profile = JugoUI.db and JugoUI.db.profile
    if not profile then return end
    if type(profile.custombars) ~= "table" then profile.custombars = {} end
    local section = profile.custombars
    if not section._defaultsV2 then
        section._defaultsV2 = true
        section.bar4 = true
        section.bar5 = true
    end
end

function CB:OnBindings() self:UpdateBindings() end
function CB:OnRestriction() self:UpdatePvPMode() end

function CB:OnWorld()
    self:UpdatePvPMode()
    self:UpdateBindings()
    C_Timer.After(0.5, function()
        if CB.live then CB:UpdateTrackerOffset() end
    end)
end

function CB:OnCombatEnd()
    -- Blizzard may have brought its bars back during the fight
    if self.live and not self.pvpFallback then self:HideBlizzardBars() end
end

function CB:OnEnable()
    self.active = true
    -- Classic flavours keep Blizzard's bars; without LibActionButton there is nothing to build
    if IsClassic() then return end
    lib = lib or (LibStub and LibStub("LibActionButton-1.0-JugoUI", true))
    if not lib then
        if not self.warned then
            self.warned = true
            print("|cffff5555JugoUI:|r LibActionButton-1.0 nicht geladen - Actionbars deaktiviert.")
        end
        return
    end
    self.supported = true

    self:RegisterEventSafe("UPDATE_BINDINGS", "OnBindings")
    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterEventSafe("EDIT_MODE_LAYOUTS_UPDATED", "OnWorld")
    self:RegisterEventSafe("ADDON_RESTRICTION_STATE_CHANGED", "OnRestriction")
    self:Reconcile()
end

function CB:OnDisable()
    self.active = false
    self:Reconcile()
end

-- Profile change / login: positions and sizes may differ.
function CB:OnUpdate()
    if not self.live then return end
    Util.AfterCombat("CustomBars.place", function()
        if not CB.live then return end
        for _, def in ipairs(BAR_DEFS) do
            local bar = CB.bars[def.key]
            if bar then CB:PlaceFrame(bar, def.key, def.default) end
        end
        for _, def in ipairs(HOLDERS) do
            local holder = CB.bars[def.key]
            if holder then CB:PlaceFrame(holder, def.key, def.default) end
        end
        CB:ApplyLayout()
    end)
end

-- Called by the config widgets.
function CB:ApplySettings()
    local wasLive = self.live
    self:Sync()
    if wasLive and self.live then self:ApplyLayout() end
end
