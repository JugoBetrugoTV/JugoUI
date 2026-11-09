-- JugoUI Action Bars
-- Restyles Blizzard's own action buttons (main bars, stance, pet): look, sizes,
-- hotkey / macro-name visibility, optional fade out of combat, and the removal of
-- the bar artwork. The JugoUI bars themselves are the CustomBars module; this one
-- keeps working for the buttons that remain Blizzard's (stance / pet, or all of
-- them when CustomBars is off).
--
-- Everything is reversible: before a button is touched, its original look is
-- remembered, and switching the module off puts it all back.
--
-- NOTE: no HookScript on the (secure) Blizzard buttons. An insecure script hook
-- taints the button's OnEnter and blocks the native SetAttribute in
-- UpdatePressAndHoldAction (ADDON_ACTION_BLOCKED on hover). The hover test for
-- the fade is polled instead.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local AB = JugoUI.Core:CreateModule("ActionBars", true)
JugoUI.ActionBars = AB

AB.defaults = {
    enabled = true,
    buttonSize = 44, stanceSize = 30, petSize = 30,
    showHotkeys = true, showMacroNames = true, showGryphons = true,
    fadeOutOfCombat = false, fadeAlpha = 100,
    hideFlash = false,
}

AB.styledButtons = {}    -- button -> remembered original state
AB.allButtons = {}       -- main bars
AB.stanceButtons = {}
AB.petButtons = {}
AB.inCombat = false

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local FADE_POLL = 0.1
local FADE_SPEED = 3

local MAIN_PREFIXES = {
    "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
    "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button",
}

local function Theme() return Util.GetThemeColor() end

local function MediaTex(name)
    local t = JugoUI.Media and JugoUI.Media.textures
    return t and t[name]
end

-- ---- remembering / restoring regions ----------------------------------------------------------
local function PointsOf(region)
    local points = {}
    for i = 1, region:GetNumPoints() do points[i] = { region:GetPoint(i) } end
    return points
end

local function SetPoints(region, points)
    region:ClearAllPoints()
    for _, p in ipairs(points) do region:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
end

local function SnapText(fs)
    if not fs then return nil end
    return {
        points = PointsOf(fs), font = { fs:GetFont() }, color = { fs:GetTextColor() },
        alpha = fs:GetAlpha(), shown = fs:IsShown(),
    }
end

local function RestoreText(fs, s)
    if not (fs and s) then return end
    SetPoints(fs, s.points)
    if s.font[1] then fs:SetFont(s.font[1], s.font[2], s.font[3]) end
    fs:SetTextColor(s.color[1] or 1, s.color[2] or 1, s.color[3] or 1)
    fs:SetAlpha(s.alpha or 1)
    fs:SetShown(s.shown)
end

local function PartsOf(button)
    local name = button:GetName()
    local function child(suffix) return name and _G[name .. suffix] or nil end
    return {
        icon = child("Icon") or button.icon,
        cooldown = child("Cooldown") or button.cooldown,
        hotkey = child("HotKey") or button.HotKey,
        count = child("Count") or button.Count,
        border = child("Border") or button.Border,
        normal = child("NormalTexture") or button.NormalTexture or (button.GetNormalTexture and button:GetNormalTexture()),
        flash = child("Flash") or button.Flash,
        macro = child("Name") or button.Name,
        highlight = button.GetHighlightTexture and button:GetHighlightTexture() or nil,
        pushed = button.GetPushedTexture and button:GetPushedTexture() or nil,
        checked = button.GetCheckedTexture and button:GetCheckedTexture() or nil,
    }
end

local function AlphaOf(region) return region and region:GetAlpha() or nil end

local function Snapshot(button, parts)
    local s = { parts = parts }
    if parts.icon then
        s.icon = { points = PointsOf(parts.icon), coords = { parts.icon:GetTexCoord() } }
    end
    s.hotkey, s.count, s.macro = SnapText(parts.hotkey), SnapText(parts.count), SnapText(parts.macro)
    s.normalAlpha, s.borderAlpha = AlphaOf(parts.normal), AlphaOf(parts.border)
    s.flashAlpha, s.highlightAlpha, s.pushedAlpha = AlphaOf(parts.flash), AlphaOf(parts.highlight), AlphaOf(parts.pushed)
    if parts.checked then s.checkedColor = { parts.checked:GetVertexColor() } end
    if parts.cooldown then
        s.cooldown = {
            edge = parts.cooldown.GetDrawEdge and parts.cooldown:GetDrawEdge(),
            bling = parts.cooldown.GetDrawBling and parts.cooldown:GetDrawBling(),
        }
    end
    return s
end

-- ---- styling one button ------------------------------------------------------------------------
function AB:StyleButton(button)
    if not button then return end
    local parts = PartsOf(button)
    local s = self.styledButtons[button]
    if not s then
        s = Snapshot(button, parts)
        self.styledButtons[button] = s
    end
    local tr, tg, tb = Theme()

    -- soft outer shadow, theme glow and dark background (all ours, hidden again on restore)
    if not button.jugoUIShadow then
        local shadow = button:CreateTexture(nil, "BACKGROUND", nil, -2)
        shadow:SetPoint("TOPLEFT", -4, 4)
        shadow:SetPoint("BOTTOMRIGHT", 4, -4)
        shadow:SetTexture(MediaTex("hqShadow") or MediaTex("glow"))
        shadow:SetVertexColor(0, 0, 0, 0.5)
        button.jugoUIShadow = shadow

        local glow = button:CreateTexture(nil, "BACKGROUND", nil, -1)
        glow:SetPoint("TOPLEFT", -2, 2)
        glow:SetPoint("BOTTOMRIGHT", 2, -2)
        glow:SetTexture(MediaTex("hqGlow") or MediaTex("glow"))
        button.jugoUIGlow = glow

        local bg = button:CreateTexture(nil, "BACKGROUND", nil, 0)
        bg:SetAllPoints()
        bg:SetTexture(MediaTex("abButtonNormalHQ") or MediaTex("hqButtonNormal") or "Interface\\Buttons\\WHITE8X8")
        bg:SetVertexColor(0.06, 0.06, 0.09, 0.95)
        button.jugoUIBg = bg
    end
    button.jugoUIShadow:Show(); button.jugoUIGlow:Show(); button.jugoUIBg:Show()
    button.jugoUIGlow:SetVertexColor(tr, tg, tb, 0.15)

    if parts.icon then
        parts.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        parts.icon:ClearAllPoints()
        parts.icon:SetPoint("TOPLEFT", 1, -1)
        parts.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    end

    -- Blizzard's frame art and hover effects off
    if parts.normal then parts.normal:SetAlpha(0) end
    if parts.border then parts.border:SetAlpha(0) end
    if parts.highlight then parts.highlight:SetAlpha(0) end
    if parts.pushed then parts.pushed:SetAlpha(0) end
    if parts.checked then parts.checked:SetVertexColor(tr, tg, tb, 0.35) end

    if parts.hotkey then
        parts.hotkey:ClearAllPoints()
        parts.hotkey:SetPoint("TOPRIGHT", -2, -2)
        parts.hotkey:SetFont(FONT, 11, "OUTLINE")
        parts.hotkey:SetTextColor(0.9, 0.9, 0.9)
        parts.hotkey:SetJustifyH("RIGHT")
    end
    if parts.count then
        parts.count:ClearAllPoints()
        parts.count:SetPoint("BOTTOMRIGHT", -2, 2)
        parts.count:SetFont(FONT, 13, "OUTLINE")
        parts.count:SetTextColor(1, 1, 1)
    end
    if parts.macro then parts.macro:SetFont(FONT, 10, "OUTLINE") end
    if parts.cooldown then
        parts.cooldown:SetDrawEdge(false)
        parts.cooldown:SetDrawBling(false)
    end
end

function AB:UnstyleButton(button)
    local s = self.styledButtons[button]
    if not s then return end
    self.styledButtons[button] = nil
    local p = s.parts

    if p.icon and s.icon then
        p.icon:SetTexCoord(unpack(s.icon.coords, 1, 8))
        SetPoints(p.icon, s.icon.points)
    end
    RestoreText(p.hotkey, s.hotkey)
    RestoreText(p.count, s.count)
    RestoreText(p.macro, s.macro)
    if p.normal and s.normalAlpha then p.normal:SetAlpha(s.normalAlpha) end
    if p.border and s.borderAlpha then p.border:SetAlpha(s.borderAlpha) end
    if p.flash and s.flashAlpha then p.flash:SetAlpha(s.flashAlpha) end
    if p.highlight and s.highlightAlpha then p.highlight:SetAlpha(s.highlightAlpha) end
    if p.pushed and s.pushedAlpha then p.pushed:SetAlpha(s.pushedAlpha) end
    if p.checked and s.checkedColor then p.checked:SetVertexColor(unpack(s.checkedColor, 1, 4)) end
    if p.cooldown and s.cooldown then
        if s.cooldown.edge ~= nil then p.cooldown:SetDrawEdge(s.cooldown.edge) end
        if s.cooldown.bling ~= nil then p.cooldown:SetDrawBling(s.cooldown.bling) end
    end
    if button.jugoUIShadow then button.jugoUIShadow:Hide() end
    if button.jugoUIGlow then button.jugoUIGlow:Hide() end
    if button.jugoUIBg then button.jugoUIBg:Hide() end
    button:SetAlpha(1)
end

-- ---- collecting + sizing ----------------------------------------------------------------------------
-- Which Blizzard buttons exist right now; new ones get styled (once).
function AB:CollectButtons()
    wipe(self.allButtons); wipe(self.stanceButtons); wipe(self.petButtons)
    local function ensure(button)
        if not self.styledButtons[button] then self:StyleButton(button) end
    end

    for _, prefix in ipairs(MAIN_PREFIXES) do
        for i = 1, 12 do
            local btn = _G[prefix .. i]
            if btn then
                ensure(btn)
                self.allButtons[#self.allButtons + 1] = btn
            end
        end
    end
    for i = 1, 10 do
        local btn = _G["PetActionButton" .. i]
        if btn then
            ensure(btn)
            self.petButtons[#self.petButtons + 1] = btn
        end
        btn = _G["StanceButton" .. i]
        if btn then
            ensure(btn)
            self.stanceButtons[#self.stanceButtons + 1] = btn
        end
    end
end

local function SizeButtons(list, size, remember)
    for _, button in ipairs(list) do
        if button:GetObjectType() == "CheckButton" then
            local s = remember[button]
            if s and not s.size then s.size = { button:GetSize() } end
            button:SetSize(size, size)
        end
    end
end

-- Protected: out of combat only (the caller takes care of that).
function AB:ApplyButtonSettings()
    SizeButtons(self.allButtons, self:GetSetting("buttonSize"), self.styledButtons)
    SizeButtons(self.stanceButtons, self:GetSetting("stanceSize"), self.styledButtons)
    SizeButtons(self.petButtons, self:GetSetting("petSize"), self.styledButtons)
end

-- Hotkeys, macro names and the flash follow their options (alpha, not Show/Hide:
-- Blizzard shows / hides the hotkey itself whenever the range state changes).
function AB:RefreshVisuals()
    local showHotkeys = self:GetSetting("showHotkeys") ~= false
    local showMacro = self:GetSetting("showMacroNames") and true or false
    local hideFlash = self:GetSetting("hideFlash") and true or false
    for _, s in pairs(self.styledButtons) do
        local p = s.parts
        if p.hotkey then p.hotkey:SetAlpha(showHotkeys and 1 or 0) end
        if p.macro then p.macro:SetAlpha(showMacro and 1 or 0) end
        if p.flash then p.flash:SetAlpha(hideFlash and 0 or (s.flashAlpha or 1)) end
    end
end

-- ---- Blizzard bar artwork --------------------------------------------------------------------------------
-- What we changed about the decoration, so it can be put back.
local held = setmetatable({}, { __mode = "k" })

local function Hold(region)
    if region and not held[region] then
        held[region] = {
            alpha = region:GetAlpha(), shown = region:IsShown(),
            mouse = region.IsMouseEnabled and region:IsMouseEnabled() or nil,
        }
    end
    return region
end

local function SetRegion(region, alpha, shown, mouse)
    if not Hold(region) then return end
    if alpha ~= nil then region:SetAlpha(alpha) end
    if shown ~= nil then region:SetShown(shown) end
    if mouse ~= nil and region.EnableMouse then region:EnableMouse(mouse) end
end

local ART_FRAMES = {
    "MainMenuBarArtFrameBackground", "StatusTrackingBarManager", "MainMenuBarPerformanceBar",
    "ActionBarUpButton", "ActionBarDownButton",
}

-- Hide the decoration, keep the functional buttons (micro menu and bags stay).
function AB:ApplyArt()
    local gryphons = self:GetSetting("showGryphons") and true or false

    for _, name in ipairs(ART_FRAMES) do
        SetRegion(_G[name], 0, nil, false)
    end

    local bar = _G.MainMenuBar
    if bar then
        local art = bar.ArtFrame or _G.MainMenuBarArtFrame
        if art then
            if gryphons then
                -- keep the end caps, drop only the background
                SetRegion(art, 1)
                SetRegion(art.Background, 0)
                SetRegion(art.BackgroundLarge, 0)
                SetRegion(art.BackgroundSmall, 0)
            else
                SetRegion(art, 0)
            end
        end
        SetRegion(bar.ActionBarPageNumber, nil, false)

        local caps = bar.EndCaps
        if caps then
            SetRegion(caps, gryphons and 1 or 0, gryphons)
            SetRegion(caps.LeftEndCap, gryphons and 1 or nil, gryphons and true or nil)
            SetRegion(caps.RightEndCap, gryphons and 1 or nil, gryphons and true or nil)
        end
    end

    -- older UI versions
    for _, name in ipairs({ "MainMenuBarLeftEndCap", "MainMenuBarRightEndCap" }) do
        local cap = _G[name]
        if cap then SetRegion(cap, gryphons and 1 or 0, gryphons, false) end
    end
end

function AB:ReleaseArt()
    local list = {}
    for region in pairs(held) do list[#list + 1] = region end
    for _, region in ipairs(list) do
        local s = held[region]
        held[region] = nil
        region:SetAlpha(s.alpha or 1)
        region:SetShown(s.shown)
        if s.mouse ~= nil and region.EnableMouse then region:EnableMouse(s.mouse) end
    end
end

-- ---- fade ------------------------------------------------------------------------------------------------------
function AB:IsMouseOverBars()
    for _, list in ipairs({ self.allButtons, self.stanceButtons, self.petButtons }) do
        for _, button in ipairs(list) do
            if button:IsMouseOver() then return true end
        end
    end
    local bar = _G.MainMenuBar
    return bar ~= nil and bar:IsMouseOver()
end

function AB:UpdateFadeState()
    if not self:GetSetting("fadeOutOfCombat") or self.inCombat
       or self:IsMouseOverBars() or UnitExists("target") then
        self.targetAlpha = 1
        return
    end
    self.targetAlpha = (self:GetSetting("fadeAlpha") or 30) / 100
end

function AB:SetBarsAlpha(alpha)
    for _, list in ipairs({ self.allButtons, self.stanceButtons, self.petButtons }) do
        for _, button in ipairs(list) do button:SetAlpha(alpha) end
    end
end

local function FadeTick(frame, elapsed)
    AB.fadeClock = AB.fadeClock + elapsed
    if AB.fadeClock >= FADE_POLL then
        AB.fadeClock = 0
        AB:UpdateFadeState()
    end
    if AB.currentAlpha ~= AB.targetAlpha then
        local step = elapsed * FADE_SPEED
        if AB.currentAlpha < AB.targetAlpha then
            AB.currentAlpha = math.min(AB.currentAlpha + step, AB.targetAlpha)
        else
            AB.currentAlpha = math.max(AB.currentAlpha - step, AB.targetAlpha)
        end
        AB:SetBarsAlpha(AB.currentAlpha)
    end
end

-- The polling frame exists only while the fade option is on.
function AB:ApplyFade()
    local on = self.active and self:GetSetting("fadeOutOfCombat") and true or false
    if on then
        if not self.fadeFrame then
            self.fadeFrame = CreateFrame("Frame")
            self.currentAlpha, self.targetAlpha, self.fadeClock = 1, 1, 0
        end
        self:UpdateFadeState()
        self.fadeFrame:SetScript("OnUpdate", FadeTick)
    else
        if self.fadeFrame then self.fadeFrame:SetScript("OnUpdate", nil) end
        self.targetAlpha, self.currentAlpha = 1, 1
        self:SetBarsAlpha(1)
    end
end

-- ---- apply / restore --------------------------------------------------------------------------------------------
function AB:Apply()
    if not self.active then return end
    self:ApplyFade()
    -- sizes of protected buttons: out of combat only (queued otherwise)
    Util.AfterCombat("ActionBars.apply", function()
        if not AB.active then return end
        AB:CollectButtons()
        AB:ApplyButtonSettings()
        AB:RefreshVisuals()
        AB:ApplyArt()
    end)
end

function AB:Restore()
    local list = {}
    for button in pairs(self.styledButtons) do list[#list + 1] = button end
    for _, button in ipairs(list) do
        local s = self.styledButtons[button]
        if s and s.size then button:SetSize(s.size[1], s.size[2]) end
        self:UnstyleButton(button)
    end
    self:ReleaseArt()
    wipe(self.allButtons); wipe(self.stanceButtons); wipe(self.petButtons)
end

-- Theme colour: the glow behind the buttons and the checked state.
function AB:ApplyThemeBorder()
    local tr, tg, tb = Theme()
    for button, s in pairs(self.styledButtons) do
        if button.jugoUIGlow then button.jugoUIGlow:SetVertexColor(tr, tg, tb, 0.15) end
        if s.parts.checked then s.parts.checked:SetVertexColor(tr, tg, tb, 0.35) end
    end
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------
function AB:OnWorld() self:Apply() end
function AB:OnFadeEvent() if self.fadeFrame and self.fadeFrame:GetScript("OnUpdate") then self:UpdateFadeState() end end

function AB:OnCombatStart()
    self.inCombat = true
    self:UpdateFadeState()
end

function AB:OnCombatEnd()
    self.inCombat = false
    self:Apply()                         -- buttons that appeared in combat get styled now
end

function AB:OnEnable()
    self.active = true
    self.inCombat = InCombatLockdown() and true or false
    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterEventSafe("ACTIONBAR_SHOWGRID", "OnFadeEvent")
    self:RegisterEventSafe("ACTIONBAR_HIDEGRID", "OnFadeEvent")
    self:RegisterEventSafe("PLAYER_TARGET_CHANGED", "OnFadeEvent")
    self:Apply()
end

function AB:OnDisable()
    self.active = false
    self:ApplyFade()                     -- stops the poller, alpha back to 1
    Util.AfterCombat("ActionBars.restore", function()
        if not AB.active then AB:Restore() end
    end)
end

-- Profile change / login.
function AB:OnUpdate()
    self:Apply()
end

-- Called by the config widgets.
function AB:ApplySettings()
    local wasActive = self.active
    self:Sync()
    -- a fresh enable has just applied everything; a running module re-reads
    if wasActive and self.active then self:Apply() end
end
