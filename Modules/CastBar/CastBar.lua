-- JugoUI CastBar
-- Cast bars for player, target and focus in the JugoUI look. Blizzard's own bars
-- are parked under a hidden parent while the module is on (and come back when it
-- is switched off).
--
-- Cast times of other units are SECRET in arenas / M+: those bars are driven by
-- StatusBar:SetTimerDuration and show no remaining-time text. Readable casts
-- (your own, or outside restricted content) use a light OnUpdate that only runs
-- while the bar is actually casting.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local CastBar = JugoUI.Core:CreateModule("CastBar", true)
JugoUI.CastBar = CastBar

CastBar.bars = {}          -- unit -> bar frame
CastBar.unlocked = false

CastBar.defaults = {
    enabled = true,
    showSpark = true, castGlow = true, latencyZone = true, interruptFlash = true,
    castTicks = true,
    playerWidth = 320, playerHeight = 32, playerIcon = true, playerTimer = true,
    targetWidth = 200, targetHeight = 22, targetIcon = true, targetTimer = true,
    focusWidth = 200, focusHeight = 20, focusIcon = true, focusTimer = true,
}

local UNITS = { "player", "target", "focus" }
local SIZE_FALLBACK = { player = { 280, 26 }, target = { 250, 22 }, focus = { 200, 20 } }
local DEFAULT_POS = {
    player = { "BOTTOM", "BOTTOM", 0, 200 },
    target = { "BOTTOM", "BOTTOM", 0, 380 },
    focus = { "LEFT", "LEFT", 50, 50 },
}

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local FLAT = "Interface\\AddOns\\JugoUI\\Textures\\Flat"

-- Empowered casts (Evoker): they fill UP through discrete stages and then hold at
-- max. Coloured per reached stage so the release point is obvious.
local EMPOWER_COLORS = {
    [0] = { 0.85, 0.40, 0.10 },
    { 1.00, 0.60, 0.10 },
    { 1.00, 0.82, 0.15 },
    { 0.75, 1.00, 0.35 },
    { 0.40, 1.00, 0.85 },
}
local EMPOWER_LABEL = { [0] = "", "I", "II", "III", "IV" }

-- Channel tick counts (base values: haste / talents shift them, so this is only
-- an approximation and opt-in via castTicks). spellID -> ticks.
local CHANNEL_TICKS = {
    [15407] = 6,    -- Mind Flay
    [48045] = 5,    -- Mind Sear
    [47540] = 3,    -- Penance
    [5143] = 5,     -- Arcane Missiles
    [198013] = 10,  -- Eye Beam
    [257044] = 7,   -- Rapid Fire
    [113656] = 4,   -- Fists of Fury
    [234153] = 5,   -- Drain Life
    [198590] = 5,   -- Drain Soul
    [755] = 5,      -- Health Funnel
    [12051] = 6,    -- Evocation
    [205021] = 10,  -- Ray of Frost
    [391403] = 4,   -- placeholder common id
}

local UNIT_EVENTS = {
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
    "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_UPDATE", "UNIT_SPELLCAST_EMPOWER_STOP",
}

-- event -> what to do (START / DELAYED / UPDATE all re-read the cast)
local ACTION = {
    UNIT_SPELLCAST_START = "read", UNIT_SPELLCAST_DELAYED = "read",
    UNIT_SPELLCAST_CHANNEL_START = "read", UNIT_SPELLCAST_CHANNEL_UPDATE = "read",
    UNIT_SPELLCAST_EMPOWER_START = "read", UNIT_SPELLCAST_EMPOWER_UPDATE = "read",
    UNIT_SPELLCAST_STOP = "stop", UNIT_SPELLCAST_FAILED = "stop",
    UNIT_SPELLCAST_CHANNEL_STOP = "stop", UNIT_SPELLCAST_EMPOWER_STOP = "stop",
    UNIT_SPELLCAST_INTERRUPTED = "interrupted",
    UNIT_SPELLCAST_INTERRUPTIBLE = "kick", UNIT_SPELLCAST_NOT_INTERRUPTIBLE = "kick",
}

local BLIZZARD_BARS = { "PlayerCastingBarFrame", "CastingBarFrame", "PetCastingBarFrame", "TargetFrameSpellBar", "FocusFrameSpellBar" }

local function Theme() return Util.GetThemeColor() end

-- ---- settings ---------------------------------------------------------------------------------
function CastBar:GetSize(unit)
    local fallback = SIZE_FALLBACK[unit]
    if not fallback then return 250, 22 end
    return self:GetSetting(unit .. "Width") or fallback[1], self:GetSetting(unit .. "Height") or fallback[2]
end

function CastBar:GetShowIcon(unit) return self:GetSetting(unit .. "Icon") ~= false end
function CastBar:GetShowTimer(unit) return self:GetSetting(unit .. "Timer") ~= false end

-- ---- Blizzard's bars --------------------------------------------------------------------------
function CastBar:HideBlizzardCastBars()
    local complete = true
    for _, name in ipairs(BLIZZARD_BARS) do
        local frame = _G[name]
        if frame and not Util.HideBlizzardFrame(frame) then complete = false end
    end
    self.blizzardPending = not complete
end

function CastBar:RestoreBlizzardCastBars()
    for _, name in ipairs(BLIZZARD_BARS) do
        local frame = _G[name]
        if frame then Util.RestoreBlizzardFrame(frame) end
    end
    self.blizzardPending = false
end

-- ---- bar construction -------------------------------------------------------------------------
local function SkinTex(slot)
    local Skin = JugoUI.Skin
    return Skin and Skin:Tex("castbar", slot) or WHITE
end

function CastBar:PlaceBar(unit)
    local frame = self.bars[unit]
    if not frame then return end
    local positions = self:GetSetting("positions")
    local pos = (type(positions) == "table" and positions[unit]) or DEFAULT_POS[unit]
    frame:ClearAllPoints()
    frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
end

function CastBar:CreateBar(unit)
    local Skin = JugoUI.Skin
    local tr, tg, tb = Theme()

    local frame = CreateFrame("Frame", "JugoUI_CastBar_" .. unit, UIParent, "BackdropTemplate")
    frame.unit = unit
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(20)

    -- signature look (matches the unit frames): soft shadow, dark glossy panel, 1px border
    local shadow = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    shadow:SetPoint("TOPLEFT", -6, 6)
    shadow:SetPoint("BOTTOMRIGHT", 6, -6)
    shadow:SetTexture(SkinTex("shadow"))
    shadow:SetVertexColor(0, 0, 0, 0)   -- flat style: no shadow
    frame.dropShadow = shadow

    frame:SetBackdrop({ bgFile = SkinTex("panel"), edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    frame:SetBackdropColor(unpack(JugoUI.Surface.frame))
    frame:SetBackdropBorderColor(unpack(JugoUI.Surface.border))

    -- theme accent line across the top, fading right
    local accent = frame:CreateTexture(nil, "ARTWORK", nil, 4)
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(JugoUI.Px(1))
    accent:SetTexture(WHITE)
    frame.glow = accent

    -- icon (left, full height, dark backing + thin coloured divider)
    local iconBg = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    iconBg:SetPoint("LEFT", 4, 0)
    iconBg:SetBackdrop({ bgFile = WHITE })
    iconBg:SetBackdropColor(0.03, 0.03, 0.05, 1)
    frame.iconBg = iconBg

    local icon = iconBg:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.icon = icon

    local divider = frame:CreateTexture(nil, "ARTWORK", nil, 4)
    divider:SetPoint("TOPLEFT", iconBg, "TOPRIGHT", 0, 0)
    divider:SetPoint("BOTTOMLEFT", iconBg, "BOTTOMRIGHT", 0, 0)
    divider:SetWidth(JugoUI.Px(1))
    divider:SetColorTexture(tr, tg, tb, 0.9)
    frame.iconDivider = divider

    -- the status bar
    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetStatusBarTexture(SkinTex("fill"))
    bar:SetStatusBarColor(1, 0.7, 0)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    frame.bar = bar

    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetTexture(SkinTex("background"))
    barBg:SetVertexColor(0.08, 0.08, 0.10, 1)

    if Skin then Skin:StyleBarGloss(bar) end

    -- latency safe zone (player): red strip at the cast end
    if unit == "player" then
        local latency = bar:CreateTexture(nil, "ARTWORK", nil, 2)
        latency:SetColorTexture(0.9, 0.18, 0.18, 0.40)
        latency:SetPoint("TOPRIGHT", 0, 0)
        latency:SetPoint("BOTTOMRIGHT", 0, 0)
        latency:SetWidth(JugoUI.Px(1))
        latency:Hide()
        frame.latencyZone = latency
    end

    -- red tint over casts that cannot be interrupted (driven by a possibly secret boolean)
    local lockTint = bar:CreateTexture(nil, "ARTWORK", nil, 3)
    lockTint:SetAllPoints()
    lockTint:SetColorTexture(0.75, 0.15, 0.15, 0.55)
    lockTint:SetAlpha(0)
    frame.lockTint = lockTint

    -- the spark rides the fill edge (anchored once; the texture follows the value)
    local spark = bar:CreateTexture(nil, "OVERLAY")
    spark:SetTexture(SkinTex("spark"))
    spark:SetBlendMode("ADD")
    spark:SetPoint("CENTER", bar:GetStatusBarTexture(), "RIGHT", 0, 0)
    frame.spark = spark

    local spellName = bar:CreateFontString(nil, "OVERLAY")
    spellName:SetPoint("LEFT", 5, 0)
    spellName:SetJustifyH("LEFT")
    spellName:SetWordWrap(false)
    spellName:SetTextColor(1, 1, 1)
    spellName:SetShadowOffset(1, -1)
    spellName:SetShadowColor(0, 0, 0, 1)
    frame.spellName = spellName

    local castTime = bar:CreateFontString(nil, "OVERLAY")
    castTime:SetPoint("RIGHT", -5, 0)
    castTime:SetJustifyH("RIGHT")
    castTime:SetTextColor(1, 1, 1)
    castTime:SetShadowOffset(1, -1)
    castTime:SetShadowColor(0, 0, 0, 1)
    frame.castTime = castTime
    spellName:SetPoint("RIGHT", castTime, "LEFT", -6, 0)

    -- pulsing glow: enemy casts you can kick must catch the eye
    local alertGlow = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    alertGlow:SetPoint("TOPLEFT", -12, 12)
    alertGlow:SetPoint("BOTTOMRIGHT", 12, -12)
    alertGlow:SetTexture(SkinTex("glow"))
    alertGlow:SetBlendMode("ADD")
    alertGlow:SetVertexColor(1, 0.45, 0.1, 0)
    frame.alertGlow = alertGlow

    if Skin then Skin:AddBorderOverlay(frame, "castbar", 0) end

    local alertAg = alertGlow:CreateAnimationGroup()
    alertAg:SetLooping("BOUNCE")
    local anim = alertAg:CreateAnimation("Alpha")
    anim:SetFromAlpha(0.85)
    anim:SetToAlpha(0.2)
    anim:SetDuration(0.45)
    anim:SetSmoothing("IN_OUT")
    frame.alertAg = alertAg

    local shield = frame:CreateTexture(nil, "OVERLAY")
    shield:SetSize(20, 20)
    shield:SetPoint("CENTER", iconBg, "LEFT", -2, 0)
    shield:SetTexture("Interface\\CastingBar\\UI-CastingBar-Arena-Shield")
    shield:Hide()
    frame.shield = shield

    -- unlock overlay
    local overlay = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    overlay:SetAllPoints()
    overlay:SetColorTexture(0, 0.5, 0.25, 0.3)
    overlay:Hide()
    frame.unlockOverlay = overlay

    local unlockText = frame:CreateFontString(nil, "OVERLAY")
    unlockText:SetFont(FONT, 11, "OUTLINE")
    unlockText:SetPoint("CENTER")
    unlockText:SetText(unit:upper())
    unlockText:SetTextColor(1, 1, 1)
    unlockText:Hide()
    frame.unlockText = unlockText

    -- movable, but only takes the mouse while unlocked
    frame:SetMovable(true)
    frame:EnableMouse(false)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(f)
        if CastBar.unlocked and not InCombatLockdown() then f:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing()
        local point, _, relPoint, x, y = f:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        local positions = CastBar:GetSetting("positions")
        if type(positions) ~= "table" then positions = {} end
        positions[unit] = { point, relPoint, x, y }
        CastBar:SetSetting("positions", positions)
    end)

    frame:SetScript("OnEvent", function(f, event) CastBar:HandleEvent(f, event) end)
    frame:Hide()

    self.bars[unit] = frame
    self:Layout(frame)
    self:Style(frame)
    self:PlaceBar(unit)
    return frame
end

-- Everything that depends on the size / icon / timer options.
function CastBar:Layout(frame)
    local unit = frame.unit
    local width, height = self:GetSize(unit)
    local showIcon, showTimer = self:GetShowIcon(unit), self:GetShowTimer(unit)
    local iconSize = height

    frame:SetSize((showIcon and (width + iconSize + 6) or width) + 8, height + 8)

    frame.iconBg:SetSize(iconSize, height)
    frame.iconBg:SetShown(showIcon)
    frame.iconDivider:SetShown(showIcon)

    local bar = frame.bar
    bar:ClearAllPoints()
    if showIcon then
        bar:SetPoint("LEFT", frame.iconBg, "RIGHT", 3, 0)
    else
        bar:SetPoint("LEFT", frame, "LEFT", 4, 0)
    end
    bar:SetPoint("RIGHT", frame, "RIGHT", -4, 0)
    bar:SetHeight(height)

    frame.spark:SetSize(16, height + 8)
    frame.spark:SetShown(self:GetSetting("showSpark") ~= false)

    frame.spellName:SetFont(FONT, math.max(10, height - 11), "OUTLINE")
    frame.castTime:SetFont(FONT, math.max(9, height - 12), "OUTLINE")
    frame.castTime:SetShown(showTimer)
end

-- Flat style (action-bar look) and the theme colour.
function CastBar:Style(frame)
    local flat = Util.IsFlat()
    local bar = frame.bar
    bar:SetStatusBarTexture(flat and FLAT or SkinTex("fill"))
    if bar._gloss then bar._gloss:SetShown(not flat) end
    if bar._glass then bar._glass:SetShown(not flat) end
    frame:SetBackdropBorderColor(0, 0, 0, 0.9)

    local tr, tg, tb = Theme()
    frame.iconDivider:SetColorTexture(tr, tg, tb, 0.9)
    -- a running cast keeps its interrupt colours
    if not frame.mode then
        Util.SetGradient(frame.glow, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.12)
    end
end

function CastBar:ApplyAll()
    for _, unit in ipairs(UNITS) do
        local frame = self.bars[unit]
        if frame then
            self:Layout(frame)
            self:Style(frame)
        end
    end
end

-- ---- ticks + empower pips ----------------------------------------------------------------------------
function CastBar:HideTicks(frame)
    if frame.ticks then
        for _, t in ipairs(frame.ticks) do t:Hide() end
    end
end

-- (numTicks - 1) thin lines that divide the bar into numTicks segments.
function CastBar:SetTicks(frame, numTicks)
    self:HideTicks(frame)
    if not numTicks or numTicks <= 1 then return end
    local w = frame.bar:GetWidth()
    if not w or w <= 0 then return end
    frame.ticks = frame.ticks or {}
    local step = w / numTicks
    for i = 1, numTicks - 1 do
        local t = frame.ticks[i]
        if not t then
            t = frame.bar:CreateTexture(nil, "OVERLAY", nil, 4)
            t:SetColorTexture(0, 0, 0, 0.7)
            t:SetWidth(JugoUI.Px(1))
            frame.ticks[i] = t
        end
        t:ClearAllPoints()
        t:SetPoint("TOP", frame.bar, "TOP", 0, 0)
        t:SetPoint("BOTTOM", frame.bar, "BOTTOM", 0, 0)
        t:SetPoint("LEFT", frame.bar, "LEFT", step * i, 0)
        t:Show()
    end
end

function CastBar:HideEmpowerPips(frame)
    if frame.empowerPips then
        for _, p in ipairs(frame.empowerPips) do p:Hide() end
    end
    frame.empowerStageEnds = nil
    frame.empowerStage = nil
end

-- Stage lengths differ and the bar's total duration also covers the hold-at-max
-- window, so the pips sit at the real cumulative stage boundaries.
function CastBar:SetEmpowerStages(frame, unit, numStages)
    self:HideEmpowerPips(frame)
    if not GetUnitEmpowerStageDuration then return end
    if not numStages or numStages < 1 then return end
    local dur = frame.duration
    if not dur or dur <= 0 then return end              -- secret times -> no pips
    local w = frame.bar:GetWidth()
    if not w or w <= 0 then return end

    local ends, total = {}, 0
    for i = 1, numStages do
        -- the API is 0-indexed, like Blizzard's own casting bar
        local ok, ms = pcall(GetUnitEmpowerStageDuration, unit, i - 1)
        ms = ok and Util.Plain(ms) or nil
        if not ms or ms <= 0 then return end            -- unreliable -> skip the pips
        total = total + ms / 1000
        ends[i] = total
    end

    frame.empowerPips = frame.empowerPips or {}
    frame.empowerStageEnds = ends
    for i = 1, numStages do
        local frac = ends[i] / dur
        -- the last boundary only earns a pip when a hold-at-max window follows it
        if frac > 0 and frac < 0.999 then
            local p = frame.empowerPips[i]
            if not p then
                p = frame.bar:CreateTexture(nil, "OVERLAY", nil, 5)
                p:SetWidth(2)
                frame.empowerPips[i] = p
            end
            p:SetColorTexture(0, 0, 0, 0.85)
            p:ClearAllPoints()
            p:SetPoint("TOP", frame.bar, "TOP", 0, 0)
            p:SetPoint("BOTTOM", frame.bar, "BOTTOM", 0, 0)
            p:SetPoint("LEFT", frame.bar, "LEFT", w * frac, 0)
            p:Show()
        end
    end
end

-- Recolour once per stage change (not every frame).
function CastBar:UpdateEmpowerStage(frame, elapsed)
    local ends = frame.empowerStageEnds
    if not ends then return end
    local stage = 0
    for i = 1, #ends do
        if elapsed >= ends[i] then stage = i else break end
    end
    if stage == frame.empowerStage then return end
    frame.empowerStage = stage
    local c = EMPOWER_COLORS[math.min(stage, #EMPOWER_COLORS)] or EMPOWER_COLORS[0]
    frame.bar:SetStatusBarColor(c[1], c[2], c[3])
    if stage > 0 and frame.empowerPips and frame.empowerPips[stage] then
        frame.empowerPips[stage]:SetColorTexture(1, 1, 1, 0.9)
    end
end

-- ---- running a cast -------------------------------------------------------------------------------------
-- Per-frame progress for readable casts; installed only while one is running.
local function Tick(frame)
    local mode = frame.mode
    if not (mode and frame.startTime and frame.duration) then
        frame:SetScript("OnUpdate", nil)
        return
    end
    local now = GetTime()
    local progress
    if mode == "channel" then
        progress = (frame.endTime - now) / frame.duration
        if progress <= 0 then
            frame.bar:SetValue(0)
            CastBar:Finish(frame)
            return
        end
    else
        progress = (now - frame.startTime) / frame.duration
        if progress >= 1 then
            frame.bar:SetValue(1)
            CastBar:Finish(frame)
            return
        end
    end
    frame.bar:SetValue(progress)

    if frame.castTime:IsShown() then
        if mode == "empower" then
            -- the reached stage is what you act on, not the remaining seconds
            CastBar:UpdateEmpowerStage(frame, now - frame.startTime)
            frame.castTime:SetText(EMPOWER_LABEL[frame.empowerStage or 0] or "")
        else
            frame.castTime:SetText(("%.1f"):format(frame.endTime - now))
        end
    elseif mode == "empower" then
        CastBar:UpdateEmpowerStage(frame, now - frame.startTime)
    end
end

-- A readable cast ran to its end by itself.
function CastBar:Finish(frame)
    frame.mode = nil
    frame:SetScript("OnUpdate", nil)
    if not self.unlocked then frame:Hide() end
end

-- Forget everything about a running cast (the frame itself stays as it is).
function CastBar:ResetCast(frame)
    frame.mode = nil
    frame.empowered = nil
    frame:SetScript("OnUpdate", nil)
    if frame.alertAg then frame.alertAg:Stop() end
    if frame.alertGlow then frame.alertGlow:SetAlpha(0) end
    if frame.latencyZone then frame.latencyZone:Hide() end
    frame.lockTint:SetAlpha(0)
    self:HideTicks(frame)
    self:HideEmpowerPips(frame)
end

-- name, texture, startMs, endMs, notInterruptible, spellID, channeling, isEmpowered, stages
local function ReadCast(unit)
    local name, _, texture, startTime, endTime, _, _, notInterruptible, spellID = UnitCastingInfo(unit)
    if name then
        return name, texture, startTime, endTime, notInterruptible, spellID, false
    end
    -- empowered casts arrive as channels with two extra return values
    local isEmpowered, stages
    name, _, texture, startTime, endTime, _, notInterruptible, spellID, isEmpowered, stages = UnitChannelInfo(unit)
    if name then
        return name, texture, startTime, endTime, notInterruptible, spellID, true, isEmpowered, stages
    end
    return nil
end

-- Read the unit's cast / channel and (re)start the bar. Also used for DELAYED /
-- UPDATE: the cast is simply read again.
function CastBar:StartCast(unit)
    local frame = self.bars[unit]
    if not frame then return end

    local name, texture, startTime, endTime, notInterruptible, spellID, channeling, isEmpowered, stages = ReadCast(unit)
    if not name then
        self:ResetCast(frame)
        if not self.unlocked then frame:Hide() end
        return
    end

    stages = Util.Plain(stages)
    local empowered = channeling and Util.Plain(isEmpowered) == true and stages ~= nil and stages > 0

    -- a new cast ends a pending interrupt flash and resets the look
    frame.flashing = false
    frame._flashToken = (frame._flashToken or 0) + 1
    self:ResetCast(frame)

    frame.icon:SetTexture(texture)
    frame.spellName:SetText(name)
    frame.empowered = empowered or nil
    frame.mode = empowered and "empower" or (channeling and "channel" or "cast")
    frame.bar:SetMinMaxValues(0, 1)

    if Util.IsSecret(startTime) or Util.IsSecret(endTime) then
        -- Enemy cast times are secret (arena / M+): the secure timer drives the
        -- fill; no manual progress, no remaining-time text.
        frame.startTime, frame.endTime, frame.duration = nil, nil, nil
        local dur
        if channeling then
            dur = UnitChannelDuration and UnitChannelDuration(unit)
        else
            dur = UnitCastingDuration and UnitCastingDuration(unit)
        end
        if dur and frame.bar.SetTimerDuration then
            -- an empower fills up like a cast although it is a channel
            frame.bar:SetTimerDuration(dur, 1, (channeling and not empowered) and 1 or 0)
        end
        frame.castTime:SetText("")
    else
        frame.startTime = startTime / 1000
        frame.endTime = endTime / 1000
        frame.duration = frame.endTime - frame.startTime
        frame.bar:SetValue(frame.mode == "channel" and 1 or 0)
        if frame.duration > 0 then frame:SetScript("OnUpdate", Tick) end
    end

    -- base colour per kind of cast (the interrupt look below may override it)
    if empowered then
        local c = EMPOWER_COLORS[0]
        frame.bar:SetStatusBarColor(c[1], c[2], c[3])
    elseif channeling then
        frame.bar:SetStatusBarColor(0, 0.7, 1)
    else
        frame.bar:SetStatusBarColor(1, 0.7, 0)
    end

    -- latency zone: your own plain casts only
    if frame.latencyZone then
        if self:GetSetting("latencyZone") ~= false and frame.duration and not channeling and GetNetStats then
            local _, _, home, world = GetNetStats()
            local ms = math.max(home or 0, world or 0)
            local frac = math.min(0.4, (ms / 1000) / math.max(0.1, frame.duration))
            frame.latencyZone:SetWidth(math.max(1, frame.bar:GetWidth() * frac))
            frame.latencyZone:Show()
        else
            frame.latencyZone:Hide()
        end
    end

    -- stage pips for empowers, channel ticks otherwise (approximate)
    if empowered then
        self:SetEmpowerStages(frame, unit, stages)
    elseif channeling and self:GetSetting("castTicks") ~= false then
        local sid = Util.Plain(spellID)
        local n = sid and CHANNEL_TICKS[sid]
        if n then self:SetTicks(frame, n) end
    end

    self:ApplyInterruptLook(frame, notInterruptible, channeling)
    frame:Show()
end

-- Interruptibility: kickable enemy casts pulse and are green, locked casts are red
-- with a shield. notInterruptible is a SECRET boolean for enemies in arenas, so
-- the shield and the red tint are driven by SetAlphaFromBoolean in that case.
function CastBar:ApplyInterruptLook(frame, notInterruptible, channeling)
    local tr, tg, tb = Theme()
    local secret = Util.IsSecret(notInterruptible)
    local locked = (not secret) and notInterruptible == true
    local isEnemy = frame.unit ~= "player"

    frame.shield:Show()
    frame.shield:SetAlpha(1)
    frame.lockTint:SetAlpha(0)

    if secret then
        Util.SetAlphaFromBoolean(frame.shield, notInterruptible)
        Util.SetAlphaFromBoolean(frame.lockTint, notInterruptible)
    elseif not locked then
        frame.shield:Hide()
    end

    if locked then
        -- NOT kickable: unmistakable red bar + shield
        Util.SetGradient(frame.glow, "HORIZONTAL", 0.8, 0.15, 0.15, 1, 0.8, 0.15, 0.15, 0.12)
        frame.bar:SetStatusBarColor(0.75, 0.15, 0.15)
        frame.alertAg:Stop()
        frame.alertGlow:SetAlpha(0)
        return
    end

    if isEnemy then
        -- kickable (or unknown) enemy cast: green
        frame.bar:SetStatusBarColor(0.15, 0.85, 0.25)
        Util.SetGradient(frame.glow, "HORIZONTAL", 0.15, 0.85, 0.25, 1, 0.15, 0.85, 0.25, 0.12)
    else
        -- your own cast: channel / theme colours (you do not interrupt yourself)
        Util.SetGradient(frame.glow, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.12)
        if channeling then
            frame.bar:SetStatusBarColor(0.1, 0.75, 1)
        elseif frame.mode ~= "empower" then
            frame.bar:SetStatusBarColor(1, 0.62, 0.05)
        end
    end

    -- the pulse only on kickable enemy bars; with a secret boolean we cannot tell
    if isEnemy and not secret and self:GetSetting("castGlow") ~= false then
        frame.alertGlow:SetAlpha(0.85)
        frame.alertAg:Play()
    else
        frame.alertAg:Stop()
        frame.alertGlow:SetAlpha(0)
    end
end

-- Interrupt feedback: the bar flashes red with "Interrupted" before it hides, so
-- a successful kick (yours or the enemy's) is unmistakable.
function CastBar:OnInterrupted(unit)
    local frame = self.bars[unit]
    if not frame or not frame:IsShown() then return end
    if self:GetSetting("interruptFlash") == false then
        self:StopCast(unit)
        return
    end
    self:ResetCast(frame)
    frame.flashing = true
    frame.shield:Hide()
    frame.bar:SetValue(1)
    frame.bar:SetStatusBarColor(0.85, 0.15, 0.15)
    frame.spellName:SetText(_G.INTERRUPTED or "Unterbrochen")
    frame.castTime:SetText("")

    local token = (frame._flashToken or 0) + 1
    frame._flashToken = token
    C_Timer.After(0.8, function()
        if frame._flashToken == token then
            frame.flashing = false
            if not CastBar.unlocked then frame:Hide() end
        end
    end)
end

function CastBar:StopCast(unit)
    local frame = self.bars[unit]
    -- the STOP that follows an interrupt must not cut the flash short
    if not frame or frame.flashing then return end
    self:ResetCast(frame)
    if not self.unlocked then frame:Hide() end
end

-- Interruptibility changed during the cast.
function CastBar:UpdateInterruptible(unit)
    local frame = self.bars[unit]
    if not (frame and frame.mode) then return end
    local name, _, _, _, notInterruptible, _, channeling = ReadCast(unit)
    if name then self:ApplyInterruptLook(frame, notInterruptible, channeling) end
end

-- Is the unit casting right now? (target / focus changed, login, enable)
function CastBar:UpdateCastBar(unit)
    local frame = self.bars[unit]
    if not frame then return end
    frame.flashing = false
    if UnitCastingInfo(unit) or UnitChannelInfo(unit) then
        self:StartCast(unit)
    else
        self:StopCast(unit)
    end
end

function CastBar:HandleEvent(frame, event)
    local action, unit = ACTION[event], frame.unit
    if action == "read" then
        self:StartCast(unit)
    elseif action == "interrupted" then
        self:OnInterrupted(unit)
    elseif action == "stop" then
        -- a STOP / FAILED of some other spell must not hide a bar that is still casting
        if UnitCastingInfo(unit) or UnitChannelInfo(unit) then
            self:StartCast(unit)
        else
            self:StopCast(unit)
        end
    elseif action == "kick" then
        self:UpdateInterruptible(unit)
    end
end

-- ---- unlock / lock / reset --------------------------------------------------------------------------------
function CastBar:Unlock()
    self.unlocked = true
    for _, frame in pairs(self.bars) do
        frame:EnableMouse(true)
        frame.unlockOverlay:Show()
        frame.unlockText:Show()
        frame:Show()
        if not frame.mode then
            frame.bar:SetValue(0.5)
            frame.spellName:SetText(JugoUI.T("Drag to move"))
        end
    end
    Util.Print("Castbars entsperrt - ziehen zum Verschieben.")
end

function CastBar:Lock(silent)
    self.unlocked = false
    for _, frame in pairs(self.bars) do
        frame:EnableMouse(false)
        frame.unlockOverlay:Hide()
        frame.unlockText:Hide()
        frame.flashing = false
        self:ResetCast(frame)
        frame:Hide()
    end
    if silent ~= true then Util.Print("Castbars gesperrt.") end
end

-- The default spots are stored explicitly: that is what survives the next login.
function CastBar:ResetPositions()
    local positions = {}
    for _, unit in ipairs(UNITS) do
        local p = DEFAULT_POS[unit]
        positions[unit] = { p[1], p[2], p[3], p[4] }
    end
    self:SetSetting("positions", positions)
    for _, unit in ipairs(UNITS) do self:PlaceBar(unit) end
    Util.Print("Castbar-Positionen zurückgesetzt.")
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------
function CastBar:OnTargetChanged() self:UpdateCastBar("target") end
function CastBar:OnFocusChanged() self:UpdateCastBar("focus") end

function CastBar:OnWorld()
    self:HideBlizzardCastBars()
    for _, unit in ipairs(UNITS) do self:UpdateCastBar(unit) end
end

function CastBar:OnCombatEnd()
    if self.blizzardPending then self:HideBlizzardCastBars() end
end

function CastBar:OnEnable()
    self.active = true
    self:HideBlizzardCastBars()

    for _, unit in ipairs(UNITS) do
        local frame = self.bars[unit] or self:CreateBar(unit)
        for _, event in ipairs(UNIT_EVENTS) do
            -- newer events (empower) do not exist on every client
            pcall(frame.RegisterUnitEvent, frame, event, unit)
        end
    end
    self:ApplyAll()

    self:RegisterEventSafe("PLAYER_TARGET_CHANGED", "OnTargetChanged")
    self:RegisterEventSafe("PLAYER_FOCUS_CHANGED", "OnFocusChanged")
    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "OnWorld")

    -- enabled in the middle of a cast
    for _, unit in ipairs(UNITS) do self:UpdateCastBar(unit) end
end

function CastBar:OnDisable()
    self.active = false
    for _, frame in pairs(self.bars) do
        frame:UnregisterAllEvents()
        frame.flashing = false
        self:ResetCast(frame)
        frame:EnableMouse(false)
        frame.unlockOverlay:Hide()
        frame.unlockText:Hide()
        frame:Hide()
    end
    self.unlocked = false
    self:RestoreBlizzardCastBars()
end

-- Profile change / login.
function CastBar:OnUpdate()
    for _, unit in ipairs(UNITS) do self:PlaceBar(unit) end
    self:ApplyAll()
end

-- Called by the config widgets.
function CastBar:ApplySettings()
    local wasActive = self.active
    self:Sync()
    -- a fresh enable has just applied everything; a running module re-reads
    if wasActive and self.active then self:ApplyAll() end
end

-- ---- slash command --------------------------------------------------------------------------------------------------
SLASH_JUGOCASTBAR1 = "/jugocastbar"
SlashCmdList["JUGOCASTBAR"] = function(msg)
    if msg == "unlock" then
        CastBar:Unlock()
    elseif msg == "lock" then
        CastBar:Lock()
    elseif msg == "reset" then
        CastBar:ResetPositions()
    else
        print("|cff00ff00JugoUI CastBar:|r")
        print("  /jugocastbar unlock - Unlock for moving")
        print("  /jugocastbar lock - Lock in place")
        print("  /jugocastbar reset - Reset positions")
    end
end
