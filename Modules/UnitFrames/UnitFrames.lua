-- JugoUI Unit Frames
-- Player / target / target-of-target / focus / focus-target / pet / boss1-5 as
-- secure unit buttons in the JugoUI look.
--
--   UnitFrames.lua          this file: module, frame factory + layout, the plain
--                           updates (health / power / name / portrait / threat ...)
--   UnitFrameAuras.lua      aura icons + movers, the target / focus cast bars
--   UnitFrameResources.lua  class power, totems, alternate mana, stagger
--
-- The frames are built once (out of combat) and then only shown / hidden; the
-- module can be switched off and on again at any time. Everything that touches
-- protected frames waits for the end of combat (Util.AfterCombat).

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local UF = JugoUI.Core:CreateModule("UnitFrames", true)
JugoUI.UnitFrames = UF

UF.frames = {}          -- unit -> frame (other modules anchor to these)
UF.unlocked = false

UF.defaults = {
    enabled = true,
    portraitStyle = "class",
    showHP = true, showHPMax = false, showPercent = true,
    showPowerText = true, showPowerMax = false, showPowerPercent = false,
    showHealPrediction = true, showSpecIcon = true, healerIcon = true,
    mouseoverHighlight = true, circularPortrait = false, accentStripe = true,
    showTargetToT = true, showFocusToT = false, showBoss = true,
    aggroWarning = true, threatBar = true, purgeHighlight = true,
    showPlayerBuffs = true, showPlayerDebuffs = true,
    showTargetBuffs = true, showTargetDebuffs = true,
    showFocusBuffs = true, showFocusDebuffs = true,
    ownDebuffsOnly = false, clipAurasToBounds = true, auraFilterMode = "off",
}

local ORDER = { "player", "target", "targettarget", "focus", "focustarget", "pet",
                "boss1", "boss2", "boss3", "boss4", "boss5" }
UF.order = ORDER

local PORTRAIT_UNITS = { player = true, target = true, focus = true,
                         boss1 = true, boss2 = true, boss3 = true, boss4 = true, boss5 = true }
local SIZES = { player = { 220, 55 }, target = { 220, 55 }, focus = { 180, 45 }, boss = { 170, 40 },
                targettarget = { 100, 28 }, focustarget = { 100, 28 }, pet = { 110, 34 } }
local DEFAULT_POS = {
    player = { "BOTTOM", "BOTTOM", -200, 280 },
    target = { "BOTTOM", "BOTTOM", 200, 280 },
    focus = { "LEFT", "LEFT", 50, 100 },
    boss1 = { "RIGHT", "RIGHT", -40, 160 },
}
local BLIZZARD = { "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "TargetFrameToT", "PlayerFrameAlternateManaBar" }
local BLIZZARD_BOSS = { "BossTargetFrameContainer", "Boss1TargetFrame", "Boss2TargetFrame", "Boss3TargetFrame",
                        "Boss4TargetFrame", "Boss5TargetFrame" }

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or Util.NAME_FONT
local WHITE = "Interface\\Buttons\\WHITE8X8"
local FLAT = "Interface\\AddOns\\JugoUI\\Textures\\Flat"
local TOP_ACCENT = 0       -- (no stripe: the frame is a cell, see UF:PaintBorder)
local PORTRAIT_PAD = 52          -- the portrait block that CreateBaseFrame adds to a "bar width"

local CLASS_ICON_TCOORDS = _G.CLASS_ICON_TCOORDS or {
    WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.5, 0, 0.25 }, ROGUE = { 0.5, 0.75, 0, 0.25 },
    DRUID = { 0.75, 1, 0, 0.25 }, HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.5, 0.25, 0.5 },
    PRIEST = { 0.5, 0.75, 0.25, 0.5 }, WARLOCK = { 0.75, 1, 0.25, 0.5 }, PALADIN = { 0, 0.25, 0.5, 0.75 },
    DEATHKNIGHT = { 0.25, 0.5, 0.5, 0.75 }, MONK = { 0.5, 0.75, 0.5, 0.75 },
    DEMONHUNTER = { 0.75, 1, 0.5, 0.75 }, EVOKER = { 0, 0.25, 0.75, 1 },
}

local function Theme() return Util.GetThemeColor() end

local function Tex(slot)
    local Skin = JugoUI.Skin
    return Skin and Skin:Tex("unitframe", slot) or WHITE
end

local function MediaTex(name)
    local t = JugoUI.Media and JugoUI.Media.textures
    return t and t[name]
end

local function UnitColor(unit)
    if UnitIsPlayer(unit) then
        local _, class = UnitClass(unit)
        local c = Util.Plain(class) and Util.ClassColorTable(class)
        if c then return c.r, c.g, c.b end
        return 0.5, 0.5, 0.5
    end
    local reaction = Util.Plain(UnitReaction(unit, "player"))   -- secret for enemies in arena
    if reaction then
        if reaction <= 3 then return 0.8, 0.2, 0.2 end
        if reaction == 4 then return 0.9, 0.7, 0 end
        return 0.2, 0.8, 0.2
    end
    return 0.5, 0.5, 0.5
end
UF.UnitColor = UnitColor

local function SizeKey(unit) return unit:match("^boss") and "boss" or unit end

-- The configured size (full frame width for portrait frames, see Layout).
function UF:GetFrameSize(unit)
    local d = SIZES[SizeKey(unit)]
    local sizes = self:GetSetting("frameSize")
    local s = type(sizes) == "table" and sizes[SizeKey(unit)] or nil
    return (s and s.width) or d[1], (s and s.height) or d[2]
end

-- ---- building ------------------------------------------------------------------------------
local function Region(parent, kind, layer, sub)
    if kind == "font" then return parent:CreateFontString(nil, layer or "OVERLAY") end
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    return t
end

local function Gradient(tex, orient, ...) Util.SetGradient(tex, orient, ...) end

-- Flat Dark Minimal: no outline, a one-pixel drop shadow keeps text readable.
local function Shadowed(fs, size, _, r, g, b)
    fs:SetFont(FONT, size, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
    if r then fs:SetTextColor(r, g, b) end
end

-- All regions of one frame; sizes and anchors are set by Layout().
function UF:BuildFrame(unit)
    local hasPortrait = PORTRAIT_UNITS[unit] or false
    local tr, tg, tb = Theme()
    local round = self:GetSetting("circularPortrait") == true
    local useAccent = self:GetSetting("accentStripe") ~= false

    local frame = CreateFrame("Button", "JugoUI_" .. unit .. "Frame", UIParent, "SecureUnitButtonTemplate,BackdropTemplate")
    frame.unit = unit
    frame.hasPortrait = hasPortrait
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(10)
    frame:RegisterForClicks("AnyUp")
    frame:SetAttribute("type", "target")
    frame:SetAttribute("unit", unit)
    -- right click: Blizzard's unit menu (setting focus is an ARENA frame behaviour)
    frame:SetAttribute("type2", "togglemenu")
    frame._unitWatch = unit ~= "player"

    frame.dropShadow = Region(frame, "tex", "BACKGROUND", -8)
    frame.dropShadow:SetPoint("TOPLEFT", -7, 7)
    frame.dropShadow:SetPoint("BOTTOMRIGHT", 7, -7)
    frame.dropShadow:SetTexture(Tex("shadow"))
    frame.dropShadow:SetVertexColor(0, 0, 0, 0)   -- no drop shadow in the flat style

    frame:SetBackdrop({ bgFile = Tex("panel"), edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    frame:SetBackdropColor(unpack(JugoUI.Surface.frame))
    frame:SetBackdropBorderColor(unpack(JugoUI.Surface.border))

    -- mouseover highlight driven natively by the button (no script conflicts)
    local hover = Region(frame, "tex", "OVERLAY")
    hover:SetAllPoints(frame)
    hover:SetColorTexture(1, 1, 1, 0.08)
    hover:SetBlendMode("ADD")
    if self:GetSetting("mouseoverHighlight") ~= false then frame:SetHighlightTexture(hover) end
    frame.hoverHL = hover

    local accent = Region(frame, "tex", "ARTWORK", 4)   -- hidden: kept so older code paths still find it
    accent:SetTexture(WHITE)
    accent:Hide()
    frame.accentStripe = accent

    if hasPortrait then
        local pf = CreateFrame("Frame", nil, frame)
        pf:SetFrameLevel(frame:GetFrameLevel() + 5)
        frame.portraitFrame = pf

        local pbg = Region(pf, "tex", "BACKGROUND")
        pbg:SetAllPoints()
        pbg:SetColorTexture(0.045, 0.05, 0.06, 1)
        frame.portraitBgTex = pbg

        -- kept for compatibility: ring colour by classification
        local ring = CreateFrame("Frame", nil, pf, "BackdropTemplate")
        ring:SetAllPoints()
        ring:SetBackdrop({ edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
        ring:SetBackdropBorderColor(0, 0, 0, 0)   -- tinted for elite / rare / boss only
        frame.portraitBg = ring

        local portrait = Region(pf, "tex", "ARTWORK")
        portrait:SetAllPoints()
        frame.portrait = portrait

        local classIcon = Region(pf, "tex", "ARTWORK")
        classIcon:SetAllPoints()
        classIcon:SetTexture(round and "Interface\\TargetingFrame\\UI-Classes-Circles"
            or "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        classIcon:Hide()
        frame.classIcon = classIcon

        if round and portrait.SetMask then
            pcall(portrait.SetMask, portrait, "Interface\\Masks\\CircleMaskScalable")
            pcall(pbg.SetMask, pbg, "Interface\\Masks\\CircleMaskScalable")
        else
            portrait:SetTexCoord(0.10, 0.90, 0.10, 0.90)
        end

        local model = CreateFrame("PlayerModel", nil, pf)
        model:SetAllPoints()
        -- 3D models render black when the camera is set before the model loaded
        model:SetScript("OnModelLoaded", function(m)
            pcall(m.SetPortraitZoom, m, 1)
            if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1) end
        end)
        model:Hide()
        frame.portraitModel = model

        -- no vignette / glass line in the flat style (kept as a hidden region for Layout)
        local vignette = Region(pf, "tex", "OVERLAY", 2)
        vignette:SetPoint("BOTTOMLEFT", 0, 0)
        vignette:SetPoint("BOTTOMRIGHT", 0, 0)
        vignette:SetColorTexture(0, 0, 0, 0)
        vignette:Hide()
        frame.portraitVignette = vignette

        local divider = Region(frame, "tex", "ARTWORK", 4)
        divider:SetPoint("TOPLEFT", pf, "TOPRIGHT", 0, 0)
        divider:SetPoint("BOTTOMLEFT", pf, "BOTTOMRIGHT", 0, 0)
        divider:SetWidth(JugoUI.Px(1))
        divider:SetColorTexture(tr, tg, tb, 0.9)
        divider:Hide()   -- no divider: the portrait cell and the health cell are separated by a gap
        frame.portraitRing = divider

        local rare = Region(frame, "tex", "OVERLAY")
        rare:SetSize(16, 16)
        rare:SetPoint("CENTER", pf, "TOP", 0, 3)
        rare:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Rare-Star")
        rare:Hide()
        frame.rareIndicator = rare
    end

    -- health
    local hbg = CreateFrame("Frame", nil, frame)
    frame.healthBg = hbg
    local hbgTex = Region(hbg, "tex", "BACKGROUND")
    hbgTex:SetAllPoints()
    hbgTex:SetColorTexture(unpack(JugoUI.Surface.barBg))

    local hb = CreateFrame("StatusBar", nil, hbg)
    hb:SetAllPoints()
    hb:SetStatusBarTexture(Tex("healthFill"))
    hb:SetStatusBarColor(0.2, 0.8, 0.3)
    hb:SetMinMaxValues(0, 1)
    hb:SetValue(1)
    frame.healthBar = hb

    frame.healthGrad = Region(hb, "tex", "ARTWORK", 1)
    frame.healthGrad:SetAllPoints()
    frame.healthGrad:SetTexture(WHITE)
    Gradient(frame.healthGrad, "VERTICAL", 1, 1, 1, 0.10, 0, 0, 0, 0.42)

    frame.healthShine = Region(hb, "tex", "OVERLAY", 1)
    frame.healthShine:SetPoint("TOPLEFT", 0, 0)
    frame.healthShine:SetPoint("TOPRIGHT", 0, 0)
    frame.healthShine:SetTexture(WHITE)
    Gradient(frame.healthShine, "VERTICAL", 1, 1, 1, 0.16, 1, 1, 1, 0)

    frame.healthSpark = Region(hb, "tex", "OVERLAY", 2)
    frame.healthSpark:SetPoint("CENTER", hb:GetStatusBarTexture(), "RIGHT", 0, 0)
    frame.healthSpark:SetTexture(Tex("spark"))
    frame.healthSpark:SetBlendMode("ADD")
    frame.healthSpark:SetVertexColor(1, 1, 1, 0.6)
    frame.healthSpark:Hide()   -- no spark in the flat style

    -- heal prediction / absorbs
    local function overlay(sub, r, g, b, a, blend)
        local t = Region(hb, "tex", sub == 4 and "OVERLAY" or "ARTWORK", sub)
        t:SetTexture(WHITE)
        t:SetVertexColor(r, g, b, a)
        if blend then t:SetBlendMode(blend) end
        t:Hide()
        return t
    end
    frame.healPredTex = overlay(2, 0.2, 0.9, 0.35, 0.35)
    frame.absorbTex = overlay(3, 0.75, 0.85, 1, 0.45)
    frame.absorbEdge = overlay(4, 1, 1, 1, 0.8, "ADD")
    frame.absorbEdge:SetWidth(2)
    frame.healAbsorbTex = overlay(4, 0.6, 0.1, 0.12, 0.55)

    -- power
    local pbgF = CreateFrame("Frame", nil, frame)
    frame.powerBg = pbgF
    local pbgTex = Region(pbgF, "tex", "BACKGROUND")
    pbgTex:SetAllPoints()
    pbgTex:SetColorTexture(unpack(JugoUI.Surface.powerBg))
    local pb = CreateFrame("StatusBar", nil, pbgF)
    pb:SetAllPoints()
    pb:SetStatusBarTexture(Tex("powerFill"))
    pb:SetStatusBarColor(0.2, 0.4, 0.8)
    pb:SetMinMaxValues(0, 1)
    pb:SetValue(1)
    frame.powerBar = pb
    frame.powerShine = Region(pb, "tex", "OVERLAY", 1)
    frame.powerShine:SetPoint("TOPLEFT", 0, 0)
    frame.powerShine:SetPoint("TOPRIGHT", 0, 0)
    frame.powerShine:SetTexture(WHITE)
    Gradient(frame.powerShine, "VERTICAL", 1, 1, 1, 0.18, 1, 1, 1, 0)

    -- texts (above everything)
    local to = CreateFrame("Frame", nil, frame)
    to:SetPoint("TOPLEFT", hb, "TOPLEFT", 0, 0)
    to:SetPoint("BOTTOMRIGHT", hb, "BOTTOMRIGHT", 0, 0)
    to:SetFrameLevel(frame:GetFrameLevel() + 10)
    frame.textOverlay = to

    frame.healthText = Region(to, "font")
    frame.healthText:SetPoint("TOPRIGHT", -8, -3)
    frame.healthText:SetJustifyH("RIGHT")
    Shadowed(frame.healthText, 14, "OUTLINE", 1, 1, 1)

    frame.healthSubText = Region(to, "font")
    frame.healthSubText:SetPoint("TOPRIGHT", frame.healthText, "BOTTOMRIGHT", 0, -1)
    frame.healthSubText:SetJustifyH("RIGHT")
    Shadowed(frame.healthSubText, 9, "OUTLINE", 0.75, 1, 0.78)

    frame.nameText = Region(to, "font")
    frame.nameText:SetPoint("TOPLEFT", 6, -4)
    frame.nameText:SetPoint("RIGHT", frame.healthText, "LEFT", -8, 0)
    frame.nameText:SetJustifyH("LEFT")
    frame.nameText:SetWordWrap(false)
    Shadowed(frame.nameText, 12, "OUTLINE")

    frame.levelText = Region(to, "font")
    Shadowed(frame.levelText, 10, "OUTLINE", tr, tg, tb)

    frame.powerText = Region(to, "font")
    frame.powerText:SetPoint("RIGHT", pb, "RIGHT", -5, 0)
    Shadowed(frame.powerText, 9, "OUTLINE", 0.82, 0.86, 1)

    frame.threatText = Region(to, "font")
    frame.threatText:SetPoint("BOTTOMLEFT", 6, 2)
    Shadowed(frame.threatText, 10, "OUTLINE", 1, 0.6, 0)
    frame.threatText:Hide()

    frame.factionIcon = Region(to, "tex", "OVERLAY", 4)
    frame.factionIcon:SetPoint("CENTER", frame, "RIGHT", 2, 0)
    frame.factionIcon:Hide()

    frame.specIcon = Region(to, "tex", "OVERLAY", 5)
    frame.specIcon:SetPoint("TOPLEFT", frame.portraitFrame or frame, "TOPLEFT", 1, -1)
    frame.specIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.specIcon:Hide()
    frame.specBorder = Region(to, "tex", "OVERLAY", 4)
    frame.specBorder:SetPoint("TOPLEFT", frame.specIcon, "TOPLEFT", -1, 1)
    frame.specBorder:SetPoint("BOTTOMRIGHT", frame.specIcon, "BOTTOMRIGHT", 1, -1)
    frame.specBorder:SetColorTexture(0, 0, 0, 0.85)
    frame.specBorder:Hide()

    frame.skullIcon = Region(frame, "tex", "OVERLAY")
    frame.skullIcon:SetSize(14, 14)
    frame.skullIcon:SetPoint("RIGHT", frame.levelText, "LEFT", -3, 0)
    frame.skullIcon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    frame.skullIcon:Hide()

    if JugoUI.Skin then JugoUI.Skin:AddBorderOverlay(frame, "unitframe", 0) end

    -- tooltip + dragging (only while unlocked)
    frame:SetScript("OnEnter", function(f)
        GameTooltip:SetOwner(f, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetUnit(unit)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(f)
        if UF.unlocked and not InCombatLockdown() then f:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing()
        local point, _, relPoint, x, y = f:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        local positions = UF:GetSetting("positions")
        if type(positions) ~= "table" then positions = {} end
        positions[unit] = { point, relPoint, x, y }
        UF:SetSetting("positions", positions)
    end)

    self.frames[unit] = frame
    self:Layout(frame)
    self:ApplyBarStyle(frame)
    return frame
end

-- Sizes, anchors and fonts from the configured frame size. Shared by creation
-- and live resizing (protected: out of combat only).
function UF:Layout(frame, width, height)
    local unit = frame.unit
    if not width then width, height = self:GetFrameSize(unit) end
    local hasPortrait = frame.hasPortrait
    -- portrait frames: the configured width is the full width (bar width + 50),
    -- the portrait block adds 52 -- exactly how the frames were always built
    local total = hasPortrait and (width - 50 + PORTRAIT_PAD) or width
    frame.cfgW, frame.cfgH = width, height
    frame:SetSize(total, height)

    -- cell geometry: ring (1) | portrait cell + 1px gap | health cell; a slim power bar underneath,
    -- separated by a 1px gap. Everything one pixel from the ring, like the icon in an action button.
    local powerH = math.max(3, math.floor(height * 0.09))
    local GAP = 1
    local bodyH = height - 2 - powerH - GAP
    local pW = hasPortrait and bodyH or 0
    local bodyLeft = hasPortrait and (1 + pW + GAP) or 1

    frame.accentStripe:ClearAllPoints()
    frame.accentStripe:SetPoint("TOPLEFT", 1, -1)
    frame.accentStripe:SetPoint("TOPRIGHT", -1, -1)
    frame.accentStripe:SetHeight(1)
    frame.accentStripe:Hide()

    if hasPortrait then
        frame.portraitFrame:SetSize(pW, bodyH)
        frame.portraitFrame:ClearAllPoints()
        frame.portraitFrame:SetPoint("TOPLEFT", 1, -(1 + TOP_ACCENT))
        frame.portraitVignette:SetHeight(math.max(8, math.floor(bodyH * 0.42)))
    end

    frame.healthBg:ClearAllPoints()
    frame.healthBg:SetPoint("TOPLEFT", frame, "TOPLEFT", bodyLeft, -(1 + TOP_ACCENT))
    frame.healthBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1 + powerH + GAP)
    frame.powerBg:ClearAllPoints()
    frame.powerBg:SetPoint("BOTTOMLEFT", 1, 1)
    frame.powerBg:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.powerBg:SetHeight(powerH)

    frame.healthSpark:SetSize(12, bodyH + 6)
    frame.healthShine:SetHeight(math.max(4, math.floor(bodyH * 0.42)))
    frame.powerShine:SetHeight(math.max(2, math.floor(powerH * 0.5)))

    local nameFS = math.min(14, math.max(10, math.floor(height * 0.24)))
    local levelFS = math.min(11, math.max(9, math.floor(height * 0.18 + 0.5)))
    local hpFS = math.min(19, math.max(13, math.floor(height * 0.30) + 1))
    local pwFS = math.min(11, math.max(9, math.floor(height * 0.17) + 1))
    frame.nameText:SetFont(FONT, nameFS + 1, "")
    frame.levelText:SetFont(FONT, levelFS + 1, "")
    -- The text block sits vertically centred in the bar: name (left) and health (right)
    -- share one line, level and the small health line hang underneath. Frames too low
    -- for two lines keep a single centred line.
    local twoLine = height >= 40
    local up = twoLine and math.floor((levelFS + 2) / 2) or 0
    frame.healthText:ClearAllPoints()
    frame.healthText:SetPoint("RIGHT", frame.healthBar, "RIGHT", -8, up)
    frame.nameText:ClearAllPoints()
    frame.nameText:SetPoint("LEFT", frame.healthBar, "LEFT", 6, up)
    frame.nameText:SetPoint("RIGHT", frame.healthText, "LEFT", -8, 0)
    frame.levelText:ClearAllPoints()
    frame.levelText:SetPoint("TOPLEFT", frame.nameText, "BOTTOMLEFT", 0, -1)
    frame.healthText:SetFont(FONT, hpFS, "")
    frame.healthSubText:SetFont(FONT, math.max(10, hpFS - 5), "")
    frame.powerText:SetFont(FONT, pwFS, "")
    local fi = math.max(16, math.floor(height * 0.36))
    frame.factionIcon:SetSize(fi, fi)
    local spec = math.max(14, math.floor(height * 0.34))
    frame.specIcon:SetSize(spec, spec)
end

-- The ring of a frame: the unit colour while "accentStripe" is on, the neutral ring otherwise;
-- yellow while the frames are unlocked for moving.
function UF:PaintBorder(frame)
    if self.unlocked then
        frame:SetBackdropBorderColor(1, 1, 0, 1)
    elseif self:GetSetting("accentStripe") ~= false and frame.unitColor then
        frame:SetBackdropBorderColor(frame.unitColor[1], frame.unitColor[2], frame.unitColor[3], 0.8)
    else
        frame:SetBackdropBorderColor(unpack(JugoUI.Surface.border))
    end
end

-- Live resize from the config sliders. `width` is the configured (full) width.
function UF:ResizeFrame(unit, width, height)
    local frame = self.frames[unit]
    if not frame then return end
    Util.AfterCombat("UnitFrames.resize." .. unit, function()
        if self.frames[unit] then self:Layout(self.frames[unit], width, height) end
    end)
end

-- Flat style: plain fills, the gloss overlays hidden.
function UF:ApplyBarStyle(frame)
    local flat = Util.IsFlat()
    frame.healthBar:SetStatusBarTexture(flat and FLAT or Tex("healthFill"))
    frame.powerBar:SetStatusBarTexture(flat and FLAT or Tex("powerFill"))
    frame.healthGrad:SetShown(not flat)
    frame.healthShine:SetShown(not flat)
    frame.powerShine:SetShown(not flat)
end

-- ---- positions -----------------------------------------------------------------------------------
function UF:PlaceFrame(unit)
    local frame = self.frames[unit]
    if not frame then return end
    local positions = self:GetSetting("positions")
    local pos = type(positions) == "table" and positions[unit] or nil
    frame:ClearAllPoints()
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    elseif DEFAULT_POS[unit] then
        local p = DEFAULT_POS[unit]
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif unit == "targettarget" then
        frame:SetPoint("TOPLEFT", self.frames.target, "BOTTOMRIGHT", -10, -5)
    elseif unit == "focustarget" then
        frame:SetPoint("TOPLEFT", self.frames.focus, "BOTTOMRIGHT", -10, -5)
    elseif unit == "pet" then
        frame:SetPoint("TOPLEFT", self.frames.player, "BOTTOMLEFT", 5, -5)
    else   -- boss2..5 stack below the previous one
        local i = tonumber(unit:match("^boss(%d)$"))
        frame:SetPoint("TOP", self.frames["boss" .. (i - 1)], "BOTTOM", 0, -16)
    end
end

-- ---- which frames are on -------------------------------------------------------------------------------
function UF:IsWanted(unit)
    if unit == "targettarget" then return self:GetSetting("showTargetToT") ~= false end
    if unit == "focustarget" then return self:GetSetting("showFocusToT") == true end
    if unit:match("^boss") then return self:GetSetting("showBoss") ~= false end
    return true
end

-- Show / hide according to the settings (unit watch drives the rest, securely).
function UF:ApplyVisibility()
    Util.AfterCombat("UnitFrames.visibility", function()
        for _, unit in ipairs(ORDER) do
            local frame = self.frames[unit]
            if frame then
                if not self.live or not self:IsWanted(unit) then
                    if frame._unitWatch and frame._watching then
                        UnregisterUnitWatch(frame)
                        frame._watching = false
                    end
                    frame:Hide()
                elseif frame._unitWatch then
                    if not frame._watching then
                        RegisterUnitWatch(frame)
                        frame._watching = true
                    end
                    if not UnitExists(unit) then frame:Hide() end   -- no empty frames before the first event
                else
                    frame:Show()
                end
            end
        end
    end)
end

function UF:SetToTEnabled(unit, enabled)
    if InCombatLockdown() then
        Util.Print("Target-of-Target wirkt nach dem Kampf (oder /reload).")
    end
    self:ApplyVisibility()
end

function UF:SetBossEnabled(enabled)
    if InCombatLockdown() then
        Util.Print("Boss-Frames wirken nach dem Kampf (oder /reload).")
    end
    self:ApplyVisibility()
    self:HideBlizzard()
end

-- ---- Blizzard's frames ---------------------------------------------------------------------------------
-- Parked under a hidden parent (reversible). Boss frames only while ours are on.
function UF:HideBlizzard()
    local complete = true
    local function park(name)
        local f = _G[name]
        if f and not Util.HideBlizzardFrame(f) then complete = false end
    end
    for _, name in ipairs(BLIZZARD) do park(name) end
    for _, name in ipairs(BLIZZARD_BOSS) do
        local f = _G[name]
        if f then
            if self:GetSetting("showBoss") ~= false then
                if not Util.HideBlizzardFrame(f) then complete = false end
            elseif Util.IsBlizzardFrameHidden(f) then
                Util.RestoreBlizzardFrame(f)
            end
        end
    end
    self.blizzardPending = not complete
end

function UF:RestoreBlizzard()
    for _, name in ipairs(BLIZZARD) do
        local f = _G[name]
        if f then Util.RestoreBlizzardFrame(f) end
    end
    for _, name in ipairs(BLIZZARD_BOSS) do
        local f = _G[name]
        if f then Util.RestoreBlizzardFrame(f) end
    end
    self.blizzardPending = false
end

-- ---- updates ------------------------------------------------------------------------------------------------
function UF:UpdatePortrait(unit)
    local frame = self.frames[unit]
    if not frame or not frame.portrait then return end
    local style = self:GetSetting("portraitStyle") or "2d"

    if frame.portraitModel and style ~= "3d" then frame.portraitModel:Hide() end

    if style == "3d" then
        frame.portrait:Hide()
        frame.classIcon:Hide()
        frame.portraitModel:Show()
        frame.portraitModel:ClearModel()
        if UnitExists(unit) then
            pcall(frame.portraitModel.SetUnit, frame.portraitModel, unit)
            pcall(frame.portraitModel.SetPortraitZoom, frame.portraitModel, 1)
            if frame.portraitModel.SetCamDistanceScale then
                pcall(frame.portraitModel.SetCamDistanceScale, frame.portraitModel, 1)
            end
        end
    elseif style == "class" then
        frame.portrait:Hide()
        local class
        if UnitIsPlayer(unit) then class = Util.Plain(select(2, UnitClass(unit))) end
        if class and CLASS_ICON_TCOORDS[class] then
            frame.classIcon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[class]))
            frame.classIcon:Show()
        else
            frame.classIcon:Hide()
            frame.portrait:Show()
            SetPortraitTexture(frame.portrait, unit)
        end
    elseif style == "none" then
        frame.portrait:Hide()
        frame.classIcon:Hide()
    else
        frame.classIcon:Hide()
        frame.portrait:Show()
        SetPortraitTexture(frame.portrait, unit)
    end

    -- faction emblem for PvP-flagged players (values can be secret -> Plain)
    local isPvP = Util.Plain(UnitIsPVP(unit))
    local faction = Util.Plain(UnitFactionGroup(unit))
    if isPvP and UnitIsPlayer(unit) and (faction == "Horde" or faction == "Alliance") then
        local atlas = faction == "Horde" and "UI-HUD-UnitFrame-Player-PVP-HordeIcon" or "UI-HUD-UnitFrame-Player-PVP-AllianceIcon"
        if not pcall(frame.factionIcon.SetAtlas, frame.factionIcon, atlas) then
            frame.factionIcon:SetTexture("Interface\\TargetingFrame\\UI-PVP-" .. faction)
            frame.factionIcon:SetTexCoord(0.02, 0.60, 0.02, 0.60)
        end
        frame.factionIcon:Show()
    else
        frame.factionIcon:Hide()
    end
end

-- Enemy spec badge in the arena (target / focus). Everything is secret-guarded.
function UF:UpdateSpecIcon(unit)
    local frame = self.frames[unit]
    if not frame then return end
    local function off() frame.specIcon:Hide(); frame.specBorder:Hide() end
    if (unit ~= "target" and unit ~= "focus") or self:GetSetting("showSpecIcon") == false
       or not UnitExists(unit) or not Util.Plain(UnitIsPlayer(unit)) then return off() end
    if Util.Plain(UnitCanAttack("player", unit)) == false then return off() end

    local icon
    if GetArenaOpponentSpec and GetSpecializationInfoByID then
        for i = 1, 5 do
            if Util.Plain(UnitIsUnit(unit, "arena" .. i)) then
                local specID = Util.Plain(GetArenaOpponentSpec(i))
                if specID and specID > 0 then icon = select(4, GetSpecializationInfoByID(specID)) end
                break
            end
        end
    end
    if icon and not Util.IsSecret(icon) then
        frame.specIcon:SetTexture(icon)
        frame.specIcon:Show()
        frame.specBorder:Show()
    else
        off()
    end
end

-- Healer icon on target / focus: enemies through the arena specs, friends through
-- their assigned group role.
function UF:UpdateRoleIcon(unit)
    local frame = self.frames[unit]
    if not frame or (unit ~= "target" and unit ~= "focus") then return end
    if not frame.roleIcon then
        local icon = frame.textOverlay:CreateTexture(nil, "OVERLAY", nil, 5)
        icon:SetSize(15, 15)
        icon:SetPoint("TOPRIGHT", frame.portraitFrame, "TOPRIGHT", 2, 2)
        icon:Hide()
        frame.roleIcon = icon
    end
    if self:GetSetting("healerIcon") == false or not UnitExists(unit) or not UnitIsPlayer(unit) then
        frame.roleIcon:Hide()
        return
    end

    local healer = false
    if UnitCanAttack("player", unit) then
        local numSpecs = (GetNumArenaOpponentSpecs and GetNumArenaOpponentSpecs()) or 0
        for i = 1, numSpecs do
            if Util.Plain(UnitIsUnit(unit, "arena" .. i)) then
                local specID = Util.Plain(GetArenaOpponentSpec and GetArenaOpponentSpec(i))
                if specID and specID > 0 then healer = select(5, GetSpecializationInfoByID(specID)) == "HEALER" end
                break
            end
        end
    else
        healer = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) == "HEALER"
    end

    if healer then
        if not pcall(frame.roleIcon.SetAtlas, frame.roleIcon, "UI-LFG-RoleIcon-Healer") then
            frame.roleIcon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
            frame.roleIcon:SetTexCoord(0.25, 0.5, 0, 0.25)
        end
        frame.roleIcon:Show()
    else
        frame.roleIcon:Hide()
    end
end

-- Incoming heals (green), absorbs (blue), heal absorbs (red). Unreadable (secret)
-- values hide the overlays.
function UF:UpdateHealPrediction(unit)
    local frame = self.frames[unit]
    if not frame then return end
    local function off()
        frame.healPredTex:Hide(); frame.absorbTex:Hide(); frame.absorbEdge:Hide(); frame.healAbsorbTex:Hide()
    end
    if self:GetSetting("showHealPrediction") == false then return off() end

    local hp, hpMax = Util.Plain(UnitHealth(unit)), Util.Plain(UnitHealthMax(unit))
    local barW, barH = frame.healthBar:GetWidth() or 0, frame.healthBar:GetHeight() or 0
    if not hp or not hpMax or hpMax <= 0 or barW <= 0 then return off() end

    local incoming = (UnitGetIncomingHeals and Util.Plain(UnitGetIncomingHeals(unit))) or 0
    local absorb = (UnitGetTotalAbsorbs and Util.Plain(UnitGetTotalAbsorbs(unit))) or 0
    local healAbs = (UnitGetTotalHealAbsorbs and Util.Plain(UnitGetTotalHealAbsorbs(unit))) or 0
    local startX = barW * math.min(1, hp / hpMax)
    local hb = frame.healthBar

    local w = math.min(startX, barW * (healAbs / hpMax))
    if healAbs > 0 and w > 0.5 then
        frame.healAbsorbTex:ClearAllPoints()
        frame.healAbsorbTex:SetPoint("RIGHT", hb, "LEFT", startX, 0)
        frame.healAbsorbTex:SetSize(w, barH)
        frame.healAbsorbTex:Show()
    else
        frame.healAbsorbTex:Hide()
    end

    w = math.min(barW - startX, barW * (incoming / hpMax))
    if incoming > 0 and w > 0.5 then
        frame.healPredTex:ClearAllPoints()
        frame.healPredTex:SetPoint("LEFT", hb, "LEFT", startX, 0)
        frame.healPredTex:SetSize(w, barH)
        frame.healPredTex:Show()
        startX = startX + w
    else
        frame.healPredTex:Hide()
    end

    w = math.min(barW - startX, barW * (absorb / hpMax))
    if absorb > 0 and w > 0.5 then
        frame.absorbTex:ClearAllPoints()
        frame.absorbTex:SetPoint("LEFT", hb, "LEFT", startX, 0)
        frame.absorbTex:SetSize(w, barH)
        frame.absorbTex:Show()
        frame.absorbEdge:ClearAllPoints()
        frame.absorbEdge:SetPoint("LEFT", hb, "LEFT", math.min(barW - 2, startX + w - 1), 0)
        frame.absorbEdge:SetHeight(barH)
        frame.absorbEdge:Show()
    else
        frame.absorbTex:Hide()
        frame.absorbEdge:Hide()
    end
end

function UF:UpdateHealth(unit)
    local frame = self.frames[unit]
    if not frame then return end

    -- SetMinMaxValues / SetValue accept secret values: no fraction is computed
    Util.SetBarValue(frame.healthBar, UnitHealth(unit), UnitHealthMax(unit), Util.SmoothFor(frame, "smoothHealthGUID", unit))
    local r, g, b = UnitColor(unit)
    frame.healthBar:SetStatusBarColor(r, g, b)
    self:UpdateHealPrediction(unit)

    -- the ring follows the unit colour (setting "Klassenfarben-Akzente")
    frame.unitColor = { r, g, b }
    self:PaintBorder(frame)

    -- big abbreviated value + small percent line; a secret value shows percent only
    if unit == "targettarget" or unit == "focustarget" then
        frame.healthText:SetText(Util.HealthPercentText(unit))
        frame.healthText:Show()
        frame.healthSubText:SetText("")
        return
    end
    local short
    if self:GetSetting("showHP") then
        short = (self:GetSetting("showHPMax") and Util.HealthCurMaxText(unit)) or Util.HealthShortText(unit)
    end
    local pct = self:GetSetting("showPercent") and Util.HealthPercentText(unit) or nil
    if short then
        frame.healthText:SetText(short)
        frame.healthText:Show()
        frame.healthSubText:SetText(pct or "")
    elseif pct then
        frame.healthText:SetText(pct)
        frame.healthText:Show()
        frame.healthSubText:SetText("")
    else
        frame.healthText:Hide()
        frame.healthSubText:SetText("")
    end
end

function UF:UpdatePower(unit)
    local frame = self.frames[unit]
    if not frame then return end
    Util.SetBarValue(frame.powerBar, UnitPower(unit), UnitPowerMax(unit), Util.SmoothFor(frame, "smoothPowerGUID", unit))
    local _, token = UnitPowerType(unit)
    local color = token and _G.PowerBarColor and _G.PowerBarColor[token]
    if color then frame.powerBar:SetStatusBarColor(color.r, color.g, color.b) end

    if self:GetSetting("showPowerText") ~= false and Util.MaxIsPositive(UnitPowerMax(unit)) then
        local txt
        if unit == "targettarget" or unit == "focustarget" or self:GetSetting("showPowerPercent") then
            txt = Util.PowerPercentText(unit)
        elseif self:GetSetting("showPowerMax") then
            txt = Util.PowerCurMaxText(unit) or Util.PowerPercentText(unit)
        else
            txt = Util.PowerShortText(unit) or Util.PowerPercentText(unit)
        end
        frame.powerText:SetText(txt)
        frame.powerText:Show()
    else
        frame.powerText:Hide()
    end
    if unit == "player" then
        self:UpdateClassResources()
        self:UpdateAlternateManaBar()
    end
end

function UF:UpdateName(unit)
    local frame = self.frames[unit]
    if not frame then return end
    local name = UnitName(unit)
    if not name then return end
    -- the name is secret for enemy players in the arena: SetText takes it, but
    -- only a readable one can be measured
    if not Util.IsSecret(name) and #name > 12 then name = name:sub(1, 11) .. ".." end
    frame.nameText:SetText(name)
    frame.nameText:SetTextColor(UnitColor(unit))
end

function UF:UpdateLevel(unit)
    local frame = self.frames[unit]
    if not frame then return end
    if unit == "targettarget" or unit == "focustarget" then
        frame.levelText:Hide()
        return
    end
    frame.levelText:Show()
    local level = UnitLevel(unit)
    local class = UnitClassification(unit)
    local str = level > 0 and tostring(level) or "??"
    local elite, rare = false, false
    if class == "elite" then str = str .. "+"; elite = true
    elseif class == "rareelite" then str = str .. "++"; elite, rare = true, true
    elseif class == "rare" then str = "R" .. str; rare = true
    elseif class == "worldboss" then str = "Boss"; elite = true end
    frame.levelText:SetText(str)
    local c = GetCreatureDifficultyColor(level)
    frame.levelText:SetTextColor(c.r, c.g, c.b)

    if frame.rareIndicator then frame.rareIndicator:SetShown(rare and not elite) end
    frame.skullIcon:SetShown(class == "worldboss" or class == "boss" or elite)

    if frame.portraitBg then
        if class == "worldboss" then frame.portraitBg:SetBackdropBorderColor(1, 0.1, 0.1, 1)
        elseif rare and elite then frame.portraitBg:SetBackdropBorderColor(0.8, 0.4, 1, 1)
        elseif elite then frame.portraitBg:SetBackdropBorderColor(1, 0.85, 0, 1)
        elseif rare then frame.portraitBg:SetBackdropBorderColor(0.7, 0.7, 1, 1)
        else
            frame.portraitBg:SetBackdropBorderColor(0, 0, 0, 0)
        end
    end
end

-- ---- threat ----------------------------------------------------------------------------------------------------
local function ThreatColor(status, tanking)
    if tanking then return 1, 0.2, 0.2 end
    if status == 2 then return 1, 0.5, 0 end
    if status == 1 then return 1, 0.85, 0 end
    return 0.75, 0.75, 0.78
end

-- Your threat / the highest OTHER group member's threat, uncapped (the API's own
-- percentage stops at 255). Falls back to the supplied value when threat values
-- are unavailable (solo, or secret in instanced content).
local function RelativeThreat(mob, fallback)
    local mine = Util.Plain(select(5, UnitDetailedThreatSituation("player", mob)))
    if mine and mine > 0 then
        local top = 0
        local function consider(u)
            if UnitExists(u) and not UnitIsUnit(u, "player") then
                local v = Util.Plain(select(5, UnitDetailedThreatSituation(u, mob)))
                if v and v > top then top = v end
            end
        end
        if IsInRaid() then
            for i = 1, 40 do consider("raid" .. i) end
        elseif IsInGroup() then
            for i = 1, 4 do consider("party" .. i) end
        end
        if top > 0 then return mine / top * 100 end
    end
    return fallback
end

function UF:UpdateThreat(unit)
    local frame = self.frames[unit]
    if not frame then return end

    if unit == "player" then
        -- aggro warning: you (non-tank, in a group) just pulled aggro
        local glow = frame.aggroGlow
        local warn = false
        if self:GetSetting("aggroWarning") ~= false then
            local has = UnitExists("target") and UnitCanAttack("player", "target") and UnitAffectingCombat("target")
            if has then
                local tanking = Util.Plain(UnitDetailedThreatSituation("player", "target"))
                warn = tanking and IsInGroup() and UnitGroupRolesAssigned("player") ~= "TANK"
            end
        end
        if warn and not glow then
            glow = frame:CreateTexture(nil, "OVERLAY")
            glow:SetPoint("TOPLEFT", -7, 7)
            glow:SetPoint("BOTTOMRIGHT", 7, -7)
            glow:SetTexture(MediaTex("hqGlow") or MediaTex("glow") or WHITE)
            glow:SetBlendMode("ADD")
            local ag = glow:CreateAnimationGroup()
            ag:SetLooping("BOUNCE")
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(0.75); a:SetToAlpha(0.15); a:SetDuration(0.5); a:SetSmoothing("IN_OUT")
            glow.pulse = ag
            frame.aggroGlow = glow
        end
        if warn and not glow.on then
            glow.on = true
            glow:SetVertexColor(1, 0.1, 0.1, 1)
            glow.pulse:Play()
        elseif not warn and glow and glow.on then
            glow.on = false
            glow.pulse:Stop()
            glow:SetVertexColor(1, 0.1, 0.1, 0)
        end
        return
    end

    if unit ~= "target" and unit ~= "focus" then return end
    local function off()
        if frame.threatBar then frame.threatBar:Hide() end
        frame.threatText:Hide()
    end
    if not (UnitExists(unit) and UnitCanAttack("player", unit) and UnitAffectingCombat(unit)) then return off() end

    local tanking, status, scaled, raw = UnitDetailedThreatSituation("player", unit)
    tanking, scaled, raw = Util.Plain(tanking), Util.Plain(scaled), Util.Plain(raw)
    local r, g, b = ThreatColor(status, tanking)
    local pct = RelativeThreat(unit, raw or scaled)
    if pct and pct > 0 then
        frame.threatText:SetTextColor(r, g, b)
        frame.threatText:SetText(math.floor(pct) .. (tanking and "% AGGRO" or "%"))
        frame.threatText:Show()
    else
        frame.threatText:Hide()
    end

    if self:GetSetting("threatBar") == false or not scaled then
        if frame.threatBar then frame.threatBar:Hide() end
        return
    end
    if not frame.threatBar then
        local bar = CreateFrame("StatusBar", nil, frame)
        bar:SetStatusBarTexture(Tex("healthFill"))
        bar:SetMinMaxValues(0, 100)
        bar:SetHeight(3)
        bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
        bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
        bar:SetFrameLevel(frame:GetFrameLevel() + 6)
        local bg = bar:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.45)
        frame.threatBar = bar
    end
    frame.threatBar:SetValue(math.min(100, scaled))
    frame.threatBar:SetStatusBarColor(r, g, b)
    frame.threatBar:Show()
end

-- ---- full refresh ----------------------------------------------------------------------------------------------------
function UF:UpdateFrame(unit)
    local frame = self.frames[unit]
    if not frame then return end
    if UnitExists(unit) then
        -- watched frames are shown by the unit watch; only the player frame is ours to show
        if not frame._unitWatch and self.live and not InCombatLockdown() then frame:Show() end
        frame:SetAlpha(1)
        self:UpdatePortrait(unit)
        self:UpdateHealth(unit)
        self:UpdatePower(unit)
        self:UpdateName(unit)
        self:UpdateLevel(unit)
        self:UpdateThreat(unit)
        self:UpdateAuras(unit)
        if unit == "target" or unit == "focus" then
            self:UpdateRoleIcon(unit)
            self:UpdateCastBar(unit)
            self:UpdateSpecIcon(unit)
        end
    else
        if not frame._unitWatch then
            if not InCombatLockdown() then frame:Hide() else frame:SetAlpha(0) end
        end
        self:UpdateAuras(unit)
    end
end

function UF:UpdateAllFrames()
    if not self.live then return end
    for _, unit in ipairs(ORDER) do self:UpdateFrame(unit) end
    self:UpdateClassResources()
end

-- ---- events -------------------------------------------------------------------------------------------------------------
-- Per-unit events, registered on a helper frame per unit (RegisterUnitEvent takes
-- the unit, so a frame only hears about its own unit).
local UNIT_EVENTS = {
    UNIT_HEALTH = "UpdateHealth", UNIT_MAXHEALTH = "UpdateHealth",
    UNIT_POWER_UPDATE = "UpdatePower", UNIT_POWER_FREQUENT = "UpdatePower",
    UNIT_DISPLAYPOWER = "UpdatePower", UNIT_MAXPOWER = "UpdatePower",
    UNIT_HEAL_PREDICTION = "UpdateHealPrediction", UNIT_ABSORB_AMOUNT_CHANGED = "UpdateAbsorbs",
    UNIT_HEAL_ABSORB_AMOUNT_CHANGED = "UpdateHealPrediction",
    UNIT_AURA = "UpdateAuras",
    UNIT_MODEL_CHANGED = "UpdatePortrait", UNIT_PORTRAIT_UPDATE = "UpdatePortrait",
    UNIT_NAME_UPDATE = "UpdateName", UNIT_LEVEL = "UpdateLevel", UNIT_CLASSIFICATION_CHANGED = "UpdateLevel",
    UNIT_FACTION = "UpdatePortrait",
    UNIT_THREAT_LIST_UPDATE = "UpdateThreat", UNIT_THREAT_SITUATION_UPDATE = "UpdateThreat",
}

function UF:UpdateAbsorbs(unit)
    self:UpdateHealPrediction(unit)
    if unit == "player" then self:UpdateStaggerBar() end
end

function UF:RegisterUnitEvents(frame)
    local unit = frame.unit
    if not frame.events then
        frame.events = CreateFrame("Frame")
        frame.events:SetScript("OnEvent", function(_, event)
            if not UF.live then return end
            local method = UNIT_EVENTS[event]
            if method then
                UF[method](UF, unit)
                if unit == "player" and (event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH") then UF:UpdateStaggerBar() end
            else
                UF:HandleCastEvent(unit, event)
            end
        end)
    end
    for event in pairs(UNIT_EVENTS) do
        pcall(frame.events.RegisterUnitEvent, frame.events, event, unit)
    end
    if unit == "target" or unit == "focus" then self:RegisterCastEvents(frame) end
end

function UF:UnregisterUnitEvents(frame)
    if frame.events then
        frame.events:UnregisterAllEvents()
        frame.events:SetScript("OnUpdate", nil)
    end
end

function UF:OnTargetChanged()
    for _, unit in ipairs({ "target", "targettarget" }) do self:UpdateFrame(unit) end
    self:UpdateThreat("player")
    self:UpdateClassResources()
end

function UF:OnFocusChanged()
    for _, unit in ipairs({ "focus", "focustarget" }) do self:UpdateFrame(unit) end
end

function UF:OnUnitTarget(_, unit)
    if unit == "target" then self:UpdateFrame("targettarget")
    elseif unit == "focus" then self:UpdateFrame("focustarget") end
end

function UF:OnPet() self:UpdateFrame("pet") end

function UF:OnBosses()
    for i = 1, 5 do self:UpdateFrame("boss" .. i) end
end

function UF:OnArena()
    self:UpdateSpecIcon("target")
    self:UpdateSpecIcon("focus")
end

function UF:OnWorld()
    self:HideBlizzard()
    self:ApplyVisibility()
    self:UpdateAllFrames()
    self:UpdateTotemBar()
end

function UF:OnSpec()
    self:UpdateClassResources()
    self:UpdateAlternateManaBar()
    self:UpdateTotemBar()
end

function UF:OnCombatEnd()
    if self.blizzardPending then self:HideBlizzard() end
    local f = self.frames.player
    if f and f.combatIcon then f.combatIcon:Hide() end
    self:UpdateAllFrames()
end

function UF:OnCombatStart()
    local f = self.frames.player
    if f and f.combatIcon then f.combatIcon:Show() end
end

function UF:OnResting()
    local f = self.frames.player
    if f and f.restingIcon then f.restingIcon:SetShown(IsResting()) end
end

function UF:OnThreat()
    for _, unit in ipairs({ "player", "target", "focus" }) do self:UpdateThreat(unit) end
end

-- Target-of-target frames get no reliable unit events: a light poll while shown.
local function PollFrame(unit)
    local acc = 0
    return function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.25 then return end
        acc = 0
        if UF.live and UF.frames[unit] and UF.frames[unit]:IsShown() and UnitExists(unit) then
            UF:UpdateHealth(unit)
            UF:UpdatePower(unit)
            UF:UpdateName(unit)
        end
    end
end

-- ---- building / going live ------------------------------------------------------------------------------------
function UF:EnsureBuilt()
    if self.built then return end
    self.built = true
    for _, unit in ipairs(ORDER) do self:BuildFrame(unit) end
    for _, unit in ipairs(ORDER) do self:PlaceFrame(unit) end

    local player = self.frames.player
    local combat = player:CreateTexture(nil, "OVERLAY")
    combat:SetSize(14, 14)
    combat:SetPoint("BOTTOMLEFT", player.portraitBg, "BOTTOMLEFT", -2, -2)
    combat:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    combat:SetTexCoord(0.5, 1, 0, 0.5)
    combat:Hide()
    player.combatIcon = combat
    local rest = player:CreateTexture(nil, "OVERLAY")
    rest:SetSize(12, 12)
    rest:SetPoint("TOPLEFT", player.portraitBg, "TOPLEFT", -2, 2)
    rest:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    rest:SetTexCoord(0, 0.5, 0, 0.5)
    rest:Hide()
    player.restingIcon = rest

    self:BuildClassResources(player)
    self:BuildAlternateMana(player)
    for _, unit in ipairs({ "targettarget", "focustarget" }) do
        self.frames[unit].events = CreateFrame("Frame")
        self.frames[unit].events:SetScript("OnUpdate", PollFrame(unit))
    end
end

function UF:GoLive()
    self.live = true
    self:EnsureBuilt()
    self:HideBlizzard()
    self:ApplyVisibility()
    for _, unit in ipairs(ORDER) do
        local frame = self.frames[unit]
        if frame.events and (unit == "targettarget" or unit == "focustarget") then
            frame.events:SetScript("OnUpdate", PollFrame(unit))
        else
            self:RegisterUnitEvents(frame)
        end
    end
    self:UpdateCastBarMode()
    self:UpdateAllFrames()
    self:OnResting()
    C_Timer.After(0.5, function()
        if self.live then self:UpdateClassResources() end
    end)
end

function UF:GoDark()
    self.live = false
    self:LockFrames()
    self:LockAuras(true)
    self:LockCastbars(true)
    self:HideAuraUI()
    for _, unit in ipairs(ORDER) do
        local frame = self.frames[unit]
        if frame then
            self:UnregisterUnitEvents(frame)
            self:HideUnitCast(frame)
        end
    end
    self:ApplyVisibility()
    self:RestoreBlizzard()
end

function UF:Reconcile()
    Util.AfterCombat("UnitFrames.reconcile", function()
        if UF.active and not UF.live then UF:GoLive()
        elseif not UF.active and UF.live then UF:GoDark() end
    end)
end

-- ---- unlock / lock ----------------------------------------------------------------------------------------------
function UF:UnlockFrames()
    self.unlocked = true
    for unit, frame in pairs(self.frames) do
        if not frame.unlockOverlay then
            local o = frame:CreateFontString(nil, "OVERLAY")
            o:SetFont(FONT, 11, "OUTLINE")
            o:SetPoint("CENTER")
            o:SetText(unit:upper())
            o:SetTextColor(1, 1, 0)
            frame.unlockOverlay = o
        end
        frame.unlockOverlay:Show()
        frame:SetBackdropBorderColor(1, 1, 0, 1)
        -- boss and target-of-target frames are empty by themselves: show them for placing
        if not InCombatLockdown() and frame._unitWatch and self.live and not frame:IsShown() then
            UnregisterUnitWatch(frame)
            frame._watching = false
            frame:Show()
            frame._unlockShown = true
        end
    end
end

function UF:LockFrames()
    self.unlocked = false
    local tr, tg, tb = Theme()
    for _, frame in pairs(self.frames) do
        if frame.unlockOverlay then frame.unlockOverlay:Hide() end
        self:PaintBorder(frame)
        if frame._unlockShown then
            frame._unlockShown = nil
            self:ApplyVisibility()
        end
    end
end

-- ---- lifecycle ------------------------------------------------------------------------------------------------------
function UF:OnModuleChanged(_, name)
    if name == "CastBar" then self:UpdateCastBarMode() end
end

function UF:OnEnable()
    self.active = true
    self:RegisterEventSafe("PLAYER_TARGET_CHANGED", "OnTargetChanged")
    self:RegisterEventSafe("PLAYER_FOCUS_CHANGED", "OnFocusChanged")
    self:RegisterEventSafe("UNIT_TARGET", "OnUnitTarget")
    self:RegisterEventSafe("UNIT_PET", "OnPet")
    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterEventSafe("PLAYER_UPDATE_RESTING", "OnResting")
    self:RegisterEventSafe("INSTANCE_ENCOUNTER_ENGAGE_UNIT", "OnBosses")
    self:RegisterEventSafe("UNIT_TARGETABLE_CHANGED", "OnBosses")
    self:RegisterEventSafe("ARENA_PREP_OPPONENT_SPECIALIZATIONS", "OnArena")
    self:RegisterEventSafe("ARENA_OPPONENT_UPDATE", "OnArena")
    self:RegisterEventSafe("PLAYER_SPECIALIZATION_CHANGED", "OnSpec")
    self:RegisterEventSafe("RUNE_POWER_UPDATE", "UpdateClassResources")
    self:RegisterEventSafe("PLAYER_TOTEM_UPDATE", "UpdateTotemBar")
    self:RegisterMessage("JUGOUI_MODULE_ENABLED", "OnModuleChanged")
    self:RegisterMessage("JUGOUI_MODULE_DISABLED", "OnModuleChanged")
    self:Reconcile()
end

function UF:OnDisable()
    self.active = false
    self:Reconcile()
end

-- Profile change / login: positions, sizes and every option may differ.
function UF:OnUpdate()
    if not self.live then return end
    Util.AfterCombat("UnitFrames.place", function()
        for _, unit in ipairs(ORDER) do
            local frame = UF.frames[unit]
            if frame then
                UF:Layout(frame)
                UF:PlaceFrame(unit)
            end
        end
        UF:ApplyVisibility()
        UF:HideBlizzard()
        UF:RefreshAuraLayout()
        UF:UpdateAllFrames()
    end)
end

-- Called by the config widgets (and by Skins on a theme change).
function UF:ApplySettings()
    local wasLive = self.live
    self:Sync()
    if not (wasLive and self.live) then return end
    local tr, tg, tb, ta = Theme()
    for unit, frame in pairs(self.frames) do
        self:PaintBorder(frame)
        self:ApplyBarStyle(frame)
    end
    self:ApplyVisibility()
    self:HideBlizzard()
    self:RefreshAuraLayout()
    self:UpdateAllFrames()
end
