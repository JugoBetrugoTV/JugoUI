-- JugoUI Custom Action Bars v4 — built on LibActionButton-1.0.
-- v3 self-rendered secure buttons with a hand-rolled paging state driver, which
-- could not reliably follow 12.0.7's vehicle / override / bonus / skyriding bars
-- (the first bar got stuck on the flight page etc.). v4 delegates the secure
-- button + paging machinery to LibActionButton-1.0 (the same library ElvUI /
-- Bartender use), which handles all of that correctly. We only own the bar
-- frames, layout, keybinds, Blizzard-bar hiding, pet/stance holders and the
-- objective-tracker offset.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util
local LAB = LibStub and LibStub("LibActionButton-1.0-JugoUI", true)

local CustomBars = {}
JugoUI.CustomBars = CustomBars

local NUM_BUTTONS = 12
local FONT = "Fonts\\FRIZQT__.TTF"

-- Page macro -> "state" for the paged main bar. Each value is an action page;
-- LibActionButton maps state N to action slot (N-1)*12 + buttonIndex.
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

local defaults = {
    enabled = true,
    size = 38,
    spacing = 4,
    bar1 = true, bar2 = true, bar3 = true, bar4 = true, bar5 = true,
    moveTracker = true,
    showEmpty = true,
    procGlow = true,
    rangeIndicator = true,   -- red tint when target is out of range (toggleable)
    positions = {},
}

CustomBars.bars = {}

function CustomBars:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.custombars then
        local v = JugoUI.db.profile.custombars[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

-- ============================================================
-- Blizzard bars: hide visually (alpha 0) + kill their mouse so the invisible
-- originals don't steal clicks from our bars. No Hide/SetParent (taints).
-- ============================================================
local BLIZZ_BARS = function()
    return { MainMenuBar, _G.MainActionBar, MultiBarBottomLeft,
             MultiBarBottomRight, MultiBarRight, MultiBarLeft }
end

local BLIZZ_BUTTON_PREFIXES = {
    "ActionButton",
    "MultiBarBottomLeftButton",
    "MultiBarBottomRightButton",
    "MultiBarRightButton",
    "MultiBarLeftButton",
}

function CustomBars:SetBlizzardButtonsMouse(enabled)
    if InCombatLockdown() then return end
    for _, prefix in ipairs(BLIZZ_BUTTON_PREFIXES) do
        for i = 1, NUM_BUTTONS do
            local btn = _G[prefix .. i]
            if btn then pcall(btn.EnableMouse, btn, enabled) end
        end
    end
end

function CustomBars:InRestrictedPvP()
    if not (C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive
            and Enum and Enum.AddOnRestrictionType) then
        return false
    end
    local ok, active = pcall(C_RestrictedActions.IsAddOnRestrictionActive,
        Enum.AddOnRestrictionType.PvPMatch)
    return ok and active == true
end

function CustomBars:HideBlizzardBars()
    if self:InRestrictedPvP() then return end
    for _, f in pairs(BLIZZ_BARS()) do
        if f then pcall(f.SetAlpha, f, 0) end
    end
    self:SetBlizzardButtonsMouse(false)
    if JugoUI.IS_CLASSIC then
        for _, f in pairs({ _G.PetActionBar, _G.PetActionBarFrame, _G.StanceBar, _G.StanceBarFrame, _G.ShapeshiftBarFrame }) do
            if f then pcall(f.SetAlpha, f, 1) end
        end
    end
end

function CustomBars:RestoreBlizzardBars()
    for _, f in pairs(BLIZZ_BARS()) do
        if f then pcall(f.SetAlpha, f, 1) end
    end
    self:SetBlizzardButtonsMouse(true)
end

function CustomBars:UpdatePvPMode()
    if InCombatLockdown() then
        self._pvpDirty = true
        return
    end
    if self:InRestrictedPvP() then
        if not self.pvpFallback then
            self.pvpFallback = true
            self:RestoreBlizzardBars()
            for _, def in ipairs(BAR_DEFS) do
                local bar = self.bars[def.key]
                if bar then bar:Hide() end
            end
            print(JugoUI.T("|cff00cc66JugoUI:|r PvP-Match erkannt - Blizzard-Bars aktiv."))
        end
    else
        if self.pvpFallback then
            self.pvpFallback = false
            for _, def in ipairs(BAR_DEFS) do
                local bar = self.bars[def.key]
                if bar then bar:SetShown(self:GetSetting(def.key) ~= false) end
            end
        end
        self:HideBlizzardBars()
    end
end

-- ============================================================
-- LibActionButton config
-- ============================================================
local function ButtonConfig()
    return {
        outOfRangeColoring = (CustomBars:GetSetting("rangeIndicator") ~= false) and "button" or "none",
        tooltip = "enabled",
        showGrid = CustomBars:GetSetting("showEmpty") ~= false,
        handleOverlay = true,  -- show spell-proc / activation overlay glows
        clickOnDown = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") or false,
        colors = {
            range = { 0.9, 0.2, 0.2 },
            mana  = { 0.35, 0.35, 0.9 },
            usable = { 1, 1, 1 },
            notUsable = { 0.4, 0.4, 0.4 },
        },
        hideElements = { equipped = false, border = false, borderIfEmpty = false },
    }
end

-- Abbreviate the hotkey label: "Shift-F" -> "S-F", "Mousewheel Up" -> "WU", etc.
-- Ordered so longer/overlapping patterns are replaced first.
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

-- Style a LibActionButton button to the JugoUI look (ElvUI-style): hide the
-- default gold border (NormalTexture) so the icon fills the button, crop the icon
-- edges, and add a dark background + thin border. LAB still owns icon/cooldown/
-- hotkey/count, we only restyle their look + placement.
function CustomBars:StyleButton(btn)
    if btn._jugoStyled then return end
    btn._jugoStyled = true
    local name = btn:GetName()
    local icon = btn.icon or (name and _G[name .. "Icon"])

    -- LAB calls postKeybind(nil, button) after it sets the hotkey text -> abbreviate it.
    btn.postKeybind = FixHotkey
    FixHotkey(nil, btn)

    -- kill the default border textures (they create the inset/gold look)
    local nt = btn.NormalTexture
    if nt then nt:SetTexture(nil); nt:SetAlpha(0); nt:Hide() end
    if btn.GetNormalTexture then
        local nt2 = btn:GetNormalTexture()
        if nt2 then nt2:SetTexture(nil); nt2:SetAlpha(0); nt2:Hide() end
    end
    if btn.Border then pcall(btn.Border.Hide, btn.Border) end
    if btn.SlotBackground then pcall(btn.SlotBackground.Hide, btn.SlotBackground) end

    -- dark backdrop + 1px border behind the icon
    if not btn.jugoBG then
        local border = btn:CreateTexture(nil, "BACKGROUND", nil, -8)
        border:SetPoint("TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", 1, -1)
        border:SetColorTexture(0, 0, 0, 1)
        btn.jugoBorder = border
        local bg = btn:CreateTexture(nil, "BACKGROUND", nil, -7)
        bg:SetPoint("TOPLEFT"); bg:SetPoint("BOTTOMRIGHT")
        bg:SetColorTexture(0.05, 0.05, 0.07, 0.9)
        btn.jugoBG = bg
    end

    -- icon: crop the ugly edges and fill the button
    if icon then
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
        icon:SetDrawLayer("ARTWORK", -1)
    end
end

-- ============================================================
-- Bar factory (header + LibActionButton buttons + native paging)
-- ============================================================
function CustomBars:CreateBar(def, index)
    local size = self:GetSetting("size")
    local spacing = self:GetSetting("spacing")
    local length = NUM_BUTTONS * (size + spacing) - spacing

    local bar = CreateFrame("Frame", "JugoUIBar" .. index, UIParent, "SecureHandlerStateTemplate")
    if def.vertical then bar:SetSize(size, length) else bar:SetSize(length, size) end
    bar:SetFrameStrata("MEDIUM")

    local pos = self:GetSetting("positions")[def.key]
    if pos and pos.point then
        bar:SetPoint(pos.point, UIParent, pos.point, pos.x, pos.y)
    else
        bar:SetPoint(def.default[1], UIParent, def.default[1], def.default[2], def.default[3])
    end
    bar:SetMovable(true)
    bar.def = def
    bar.buttons = {}

    for i = 1, NUM_BUTTONS do
        local cfg = ButtonConfig()
        -- keyBoundTarget tells LAB which native binding's key to DISPLAY as the
        -- hotkey; the actual key is routed to this button via an override binding
        -- in UpdateBindings (same trick ElvUI uses).
        cfg.keyBoundTarget = def.binding .. i
        local btn = LAB:CreateButton(i, "JugoUIBar" .. index .. "Button" .. i, bar, cfg)
        btn:SetSize(size, size)
        if def.vertical then
            btn:SetPoint("TOP", bar, "TOP", 0, -((i - 1) * (size + spacing)))
        else
            btn:SetPoint("LEFT", bar, "LEFT", (i - 1) * (size + spacing), 0)
        end
        self:StyleButton(btn)
        if def.paged then
            -- Map every page the driver can produce to its action slot. LAB then
            -- switches the secure action correctly as the page state changes.
            for p = 1, 18 do btn:SetState(p, "action", (p - 1) * NUM_BUTTONS + i) end
            btn:SetState(0, "action", i)
        else
            local slot = def.offset + i
            btn:SetState(0, "action", slot)
        end
        bar.buttons[i] = btn
    end

    if def.paged then
        bar:SetAttribute("_onstate-page", [[
            self:SetAttribute("state", newstate)
            control:ChildUpdate("state", newstate)
        ]])
        RegisterStateDriver(bar, "page", PAGE_MACRO)
    else
        bar:SetAttribute("state", 0)
    end

    self.bars[def.key] = bar
    return bar
end

-- ============================================================
-- Keybinds: bind the user's existing action-bar keys to OUR buttons via override
-- bindings (the native ACTIONBUTTONx commands drive Blizzard's hidden bar, not
-- ours). Also mirror the key text onto the LAB hotkey label.
-- ============================================================
function CustomBars:UpdateBindings()
    if InCombatLockdown() then self._bindDirty = true return end
    for _, def in ipairs(BAR_DEFS) do
        local bar = self.bars[def.key]
        if bar and bar.buttons and bar.def then
            ClearOverrideBindings(bar)
            for i, btn in ipairs(bar.buttons) do
                local name = btn:GetName()
                -- route every key bound to the native action slot to OUR button
                for _, key in ipairs({ GetBindingKey(def.binding .. i) }) do
                    if key then SetOverrideBindingClick(bar, false, key, name) end
                end
                -- LAB shows the hotkey text itself on UPDATE_BINDINGS via keyBoundTarget.
            end
        end
    end
end

-- ============================================================
-- Pet & Stance holders (Blizzard frames re-anchored; never replaced)
-- ============================================================
function CustomBars:SetupPetStance()
    if JugoUI.IS_CLASSIC then return end
    local function MakeHolder(key, w, h, default)
        if self.bars[key] then return self.bars[key] end
        local holder = CreateFrame("Frame", "JugoUIHolder_" .. key, UIParent)
        holder:SetSize(w, h)
        local p = self:GetSetting("positions")[key]
        if p and p.point then
            holder:SetPoint(p.point, UIParent, p.point, p.x, p.y)
        else
            holder:SetPoint(default[1], UIParent, default[1], default[2], default[3])
        end
        holder:SetMovable(true)
        holder.buttons = {}
        self.bars[key] = holder
        return holder
    end

    local function Attach(blizzBar, holder)
        if not blizzBar or blizzBar._jugoAttached then return end
        blizzBar._jugoAttached = true
        blizzBar._jugoHolder = holder
        pcall(blizzBar.SetParent, blizzBar, holder)
        pcall(blizzBar.ClearAllPoints, blizzBar)
        pcall(blizzBar.SetPoint, blizzBar, "CENTER", holder, "CENTER", 0, 0)
        pcall(hooksecurefunc, blizzBar, "SetPoint", function(b)
            if b._jugoPinning or InCombatLockdown() then return end
            local h = b._jugoHolder
            if not h then return end
            b._jugoPinning = true
            pcall(b.ClearAllPoints, b)
            pcall(b.SetPoint, b, "CENTER", h, "CENTER", 0, 0)
            b._jugoPinning = false
        end)
    end

    Attach(_G.PetActionBar, MakeHolder("petbar", 330, 36, { "BOTTOM", 0, 200 }))
    Attach(_G.StanceBar, MakeHolder("stancebar", 240, 36, { "BOTTOM", -330, 200 }))
end

-- ============================================================
-- Objective tracker avoidance
-- ============================================================
function CustomBars:UpdateTrackerOffset()
    local tracker = _G.ObjectiveTrackerFrame
    if not tracker then return end
    if InCombatLockdown() then self._trackerDirty = true return end

    local db = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.custombars
    local cols = 0
    if self:GetSetting("bar4") ~= false then cols = cols + 1 end
    if self:GetSetting("bar5") ~= false then cols = cols + 1 end
    if not db or db.enabled == false or self:GetSetting("moveTracker") == false or cols == 0 then
        self._trackerPinned = nil
        return
    end

    local size, spacing = self:GetSetting("size"), self:GetSetting("spacing")
    local off = 10 + cols * (size + spacing) + 8
    self._trackerPinned = off

    if not self._trackerHooked then
        self._trackerHooked = true
        hooksecurefunc(tracker, "SetPoint", function(t)
            local pin = CustomBars._trackerPinned
            if not pin or t._jugoMoving or InCombatLockdown() then return end
            t._jugoMoving = true
            pcall(t.ClearAllPoints, t)
            pcall(t.SetPoint, t, "TOPRIGHT", UIParent, "TOPRIGHT", -pin, -280)
            t._jugoMoving = nil
        end)
    end

    tracker._jugoMoving = true
    pcall(tracker.ClearAllPoints, tracker)
    pcall(tracker.SetPoint, tracker, "TOPRIGHT", UIParent, "TOPRIGHT", -off, -280)
    tracker._jugoMoving = nil
end

-- ============================================================
-- Unlock / lock (drag the bar frames to move them)
-- ============================================================
function CustomBars:Unlock()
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
            label:SetFont(FONT, 12, "OUTLINE")
            label:SetPoint("CENTER")
            label:SetText(key:upper())
            o:SetScript("OnDragStart", function() if not InCombatLockdown() then bar:StartMoving() end end)
            o:SetScript("OnDragStop", function()
                bar:StopMovingOrSizing()
                local point, _, _, x, y = bar:GetPoint()
                local db = JugoUI.db.profile.custombars
                db.positions = db.positions or {}
                db.positions[key] = { point = point, x = x, y = y }
            end)
            bar.dragOverlay = o
        end
        bar.dragOverlay:Show()
    end
    print(JugoUI.T("|cff00cc66JugoUI:|r Actionbars entsperrt - ziehen zum Verschieben, dann sperren."))
end

function CustomBars:Lock()
    self.unlocked = false
    for _, bar in pairs(self.bars) do
        if bar.dragOverlay then bar.dragOverlay:Hide() end
    end
    print(JugoUI.T("|cff00cc66JugoUI:|r Actionbars gesperrt."))
end

-- ============================================================
-- Apply settings (size / spacing / visibility)
-- ============================================================
function CustomBars:ApplySettings()
    if JugoUI.IS_CLASSIC or not self.initialized then return end
    local size = self:GetSetting("size")
    local spacing = self:GetSetting("spacing")
    local length = NUM_BUTTONS * (size + spacing) - spacing
    local cfg = ButtonConfig()
    for _, def in ipairs(BAR_DEFS) do
        local bar = self.bars[def.key]
        if bar and bar.buttons then
            if def.vertical then bar:SetSize(size, length) else bar:SetSize(length, size) end
            for i, btn in ipairs(bar.buttons) do
                btn:SetSize(size, size)
                btn:ClearAllPoints()
                if def.vertical then
                    btn:SetPoint("TOP", bar, "TOP", 0, -((i - 1) * (size + spacing)))
                else
                    btn:SetPoint("LEFT", bar, "LEFT", (i - 1) * (size + spacing), 0)
                end
                if btn.UpdateConfig then pcall(btn.UpdateConfig, btn, cfg) end
            end
            if not self.pvpFallback then bar:SetShown(self:GetSetting(def.key) ~= false) end
        end
    end
    self:UpdateBindings()
    self:UpdateTrackerOffset()
end

-- ============================================================
-- Init + events
-- ============================================================
function CustomBars:Initialize()
    if self.initialized then return end
    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true

    JugoUI.db.profile.custombars = JugoUI.db.profile.custombars or {}
    local db = JugoUI.db.profile.custombars
    for k, v in pairs(defaults) do
        if db[k] == nil then
            if type(v) == "table" then db[k] = {} else db[k] = v end
        end
    end
    if not db._defaultsV2 then
        db._defaultsV2 = true
        db.bar4 = true
        db.bar5 = true
    end

    if db.enabled == false then return end
    -- Classic/MoP/TBC: Blizzard's default bars (no custom bars there).
    if JugoUI.IS_CLASSIC then return end
    -- LibActionButton missing -> bail gracefully (Blizzard bars stay).
    if not LAB then
        print("|cffff5555JugoUI:|r LibActionButton-1.0 nicht geladen - Actionbars deaktiviert.")
        return
    end
    -- Creating the secure bars (SetAttribute/RegisterStateDriver) is protected in
    -- combat -- a /reload mid-fight would build them wrong (positions reset). Wait
    -- for combat to actually end instead of polling.
    if InCombatLockdown() then
        self.initialized = false
        if not self._combatInitWatcher then
            local w = CreateFrame("Frame")
            self._combatInitWatcher = w
            w:RegisterEvent("PLAYER_REGEN_ENABLED")
            w:SetScript("OnEvent", function(self2)
                self2:UnregisterAllEvents()
                CustomBars._combatInitWatcher = nil
                CustomBars:Initialize()
            end)
        end
        return
    end

    for index, def in ipairs(BAR_DEFS) do
        local bar = self:CreateBar(def, index)
        bar:SetShown(self:GetSetting(def.key) ~= false)
    end

    -- Native cooldown numbers (LAB shows them; works with secret/duration objects).
    if C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, "countdownForCooldowns", "1")
    elseif SetCVar then
        pcall(SetCVar, "countdownForCooldowns", "1")
    end

    self:UpdatePvPMode()
    self:SetupPetStance()
    self:UpdateBindings()
    C_Timer.After(1, function() CustomBars:UpdateTrackerOffset() end)

    -- LibActionButton drives all action/cooldown/range/glow updates itself, so we
    -- only react to binding changes, PvP restriction and zoning.
    local f = CreateFrame("Frame")
    f:RegisterEvent("UPDATE_BINDINGS")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    pcall(f.RegisterEvent, f, "ADDON_RESTRICTION_STATE_CHANGED")
    pcall(f.RegisterEvent, f, "EDIT_MODE_LAYOUTS_UPDATED")
    f:SetScript("OnEvent", function(_, event)
        if event == "UPDATE_BINDINGS" then
            CustomBars:UpdateBindings()
        elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
            CustomBars:UpdatePvPMode()
        elseif event == "PLAYER_REGEN_ENABLED" then
            if CustomBars._pvpDirty then CustomBars._pvpDirty = nil; CustomBars:UpdatePvPMode() end
            if CustomBars._bindDirty then CustomBars._bindDirty = nil; CustomBars:UpdateBindings() end
            if CustomBars._trackerDirty then CustomBars._trackerDirty = nil; CustomBars:UpdateTrackerOffset() end
            if not CustomBars.pvpFallback then CustomBars:HideBlizzardBars() end
        else -- PLAYER_ENTERING_WORLD / EDIT_MODE_LAYOUTS_UPDATED
            CustomBars:UpdatePvPMode()
            CustomBars:UpdateBindings()
            C_Timer.After(0.5, function() CustomBars:UpdateTrackerOffset() end)
        end
    end)
    self.eventFrame = f
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(0.8, function() CustomBars:Initialize() end)
end)
