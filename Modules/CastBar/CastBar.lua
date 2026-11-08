-- JugoUI CastBar
-- Clean, modern cast bars with full customization

local ADDON_NAME, JugoUI = ...

local CastBar = {}
JugoUI.CastBar = CastBar

CastBar.bars = {}
CastBar.unlocked = false

-- Default sizes
local DEFAULTS = {
    player = { width = 280, height = 26 },
    target = { width = 250, height = 22 },
    focus = { width = 200, height = 20 },
}

-- Empowered casts (Evoker): channels that fill UP through discrete stages and
-- then hold at max. Coloured per reached stage so the release point is obvious.
-- Declared up here because the bar's OnUpdate closure is built further below.
local EMPOWER_STAGE_COLORS = {
    [0] = { 0.85, 0.40, 0.10 },   -- not yet at stage I
    { 1.00, 0.60, 0.10 },
    { 1.00, 0.82, 0.15 },
    { 0.75, 1.00, 0.35 },
    { 0.40, 1.00, 0.85 },         -- stage IV (Font of Magic)
}
local EMPOWER_STAGE_LABEL = { [0] = "", "I", "II", "III", "IV" }

-- Get theme color (uses centralized utility)
local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

-- Initialize
function CastBar:Initialize()
    if self.initialized then return end
    self.initialized = true

    -- Wait for database
    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end

    local db = JugoUI.db.profile.castbar
    if type(db) ~= "table" then
        JugoUI.db.profile.castbar = {
            enabled = true,
            positions = {},
            -- Player settings
            playerWidth = 280,
            playerHeight = 26,
            playerIcon = true,
            playerTimer = true,
            -- Target settings
            targetWidth = 250,
            targetHeight = 22,
            targetIcon = true,
            targetTimer = true,
            -- Focus settings
            focusWidth = 200,
            focusHeight = 20,
            focusIcon = true,
            focusTimer = true,
            -- General
            showSpark = true,
            castGlow = true,
            latencyZone = true,
            interruptFlash = true,
            castTicks = true,
        }
        db = JugoUI.db.profile.castbar
    end
    self.db = db

    if db.enabled == false then return end

    -- IMPORTANT: Hide Blizzard cast bars first
    self:HideBlizzardCastBars()

    -- Create our cast bars with sizes from db
    self:CreateCastBar("player")
    self:CreateCastBar("target")
    self:CreateCastBar("focus")

    -- Register events
    self:RegisterEvents()

    -- Keep hiding Blizzard bars
    self:SetupBlizzardHooks()
end

-- Get size for unit from db
function CastBar:GetSize(unit)
    local db = self.db
    if unit == "player" then
        return db.playerWidth or DEFAULTS.player.width, db.playerHeight or DEFAULTS.player.height
    elseif unit == "target" then
        return db.targetWidth or DEFAULTS.target.width, db.targetHeight or DEFAULTS.target.height
    elseif unit == "focus" then
        return db.focusWidth or DEFAULTS.focus.width, db.focusHeight or DEFAULTS.focus.height
    end
    return 250, 22
end

-- Get icon setting for unit
function CastBar:GetShowIcon(unit)
    local db = self.db
    if unit == "player" then
        return db.playerIcon ~= false
    elseif unit == "target" then
        return db.targetIcon ~= false
    elseif unit == "focus" then
        return db.focusIcon ~= false
    end
    return true
end

-- Get timer setting for unit
function CastBar:GetShowTimer(unit)
    local db = self.db
    if unit == "player" then
        return db.playerTimer ~= false
    elseif unit == "target" then
        return db.targetTimer ~= false
    elseif unit == "focus" then
        return db.focusTimer ~= false
    end
    return true
end

-- Hide Blizzard cast bars completely
function CastBar:HideBlizzardCastBars()
    -- Player cast bar (retail)
    if PlayerCastingBarFrame then
        PlayerCastingBarFrame:UnregisterAllEvents()
        PlayerCastingBarFrame:SetScript("OnEvent", nil)
        PlayerCastingBarFrame:SetScript("OnUpdate", nil)
        PlayerCastingBarFrame:SetScript("OnShow", function(self) self:Hide() end)
        PlayerCastingBarFrame:Hide()
        PlayerCastingBarFrame:SetAlpha(0)
        PlayerCastingBarFrame:ClearAllPoints()
        PlayerCastingBarFrame:SetPoint("TOP", UIParent, "BOTTOM", 0, -500)
    end

    -- Classic cast bar
    if CastingBarFrame then
        CastingBarFrame:UnregisterAllEvents()
        CastingBarFrame:SetScript("OnEvent", nil)
        CastingBarFrame:SetScript("OnUpdate", nil)
        CastingBarFrame:SetScript("OnShow", function(self) self:Hide() end)
        CastingBarFrame:Hide()
    end

    -- Pet cast bar
    if PetCastingBarFrame then
        PetCastingBarFrame:UnregisterAllEvents()
        PetCastingBarFrame:SetScript("OnShow", function(self) self:Hide() end)
        PetCastingBarFrame:Hide()
    end

    -- Target cast bar
    if TargetFrameSpellBar then
        TargetFrameSpellBar:UnregisterAllEvents()
        TargetFrameSpellBar:SetScript("OnShow", function(self) self:Hide() end)
        TargetFrameSpellBar:Hide()
    end

    -- Focus cast bar
    if FocusFrameSpellBar then
        FocusFrameSpellBar:UnregisterAllEvents()
        FocusFrameSpellBar:SetScript("OnShow", function(self) self:Hide() end)
        FocusFrameSpellBar:Hide()
    end
end

-- Setup hooks to keep Blizzard bars hidden
function CastBar:SetupBlizzardHooks()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function()
        C_Timer.After(0.1, function()
            self:HideBlizzardCastBars()
        end)
    end)
end

-- Register events
function CastBar:RegisterEvents()
    local f = CreateFrame("Frame")

    local events = {
        "UNIT_SPELLCAST_START",
        "UNIT_SPELLCAST_STOP",
        "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_INTERRUPTED",
        "UNIT_SPELLCAST_DELAYED",
        "UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_CHANNEL_STOP",
        "UNIT_SPELLCAST_CHANNEL_UPDATE",
        "UNIT_SPELLCAST_INTERRUPTIBLE",
        "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
        "PLAYER_TARGET_CHANGED",
        "PLAYER_FOCUS_CHANGED",
    }

    -- Empowered casts (Evoker, Retail 10.0+). Registering an event the client
    -- does not know throws, so gate on the API that ships with the feature.
    -- The dispatcher below already routes by name (START/UPDATE/STOP).
    if GetUnitEmpowerStageDuration then
        tinsert(events, "UNIT_SPELLCAST_EMPOWER_START")
        tinsert(events, "UNIT_SPELLCAST_EMPOWER_UPDATE")
        tinsert(events, "UNIT_SPELLCAST_EMPOWER_STOP")
    end

    for _, event in ipairs(events) do
        f:RegisterEvent(event)
    end

    f:SetScript("OnEvent", function(_, event, unit, ...)
        if event == "PLAYER_TARGET_CHANGED" then
            self:UpdateCastBar("target")
        elseif event == "PLAYER_FOCUS_CHANGED" then
            self:UpdateCastBar("focus")
        elseif unit and self.bars[unit] then
            if event:find("START") then
                self:StartCast(unit)
            elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
                self:OnInterrupted(unit)
            elseif event:find("STOP") or event:find("FAILED") then
                self:StopCast(unit)
            elseif event:find("DELAYED") or event:find("UPDATE") then
                self:UpdateCast(unit)
            elseif event:find("INTERRUPTIBLE") then
                self:UpdateInterruptible(unit)
            end
        end
    end)

    self.eventFrame = f
end

-- Create cast bar
function CastBar:CreateCastBar(unit)
    local width, height = self:GetSize(unit)
    local showIcon = self:GetShowIcon(unit)
    local showTimer = self:GetShowTimer(unit)
    local tr, tg, tb = GetThemeColor()

    local iconSize = height
    local totalWidth = showIcon and (width + iconSize + 6) or width

    local frame = CreateFrame("Frame", "JugoUI_CastBar_"..unit, UIParent, "BackdropTemplate")
    frame:SetSize(totalWidth + 8, height + 8)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(20)

    -- ===== Signature look (matches the new unit frames) =====
    -- Soft drop shadow
    local Skin = JugoUI.Skin
    local dropShadow = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    dropShadow:SetPoint("TOPLEFT", -6, 6)
    dropShadow:SetPoint("BOTTOMRIGHT", 6, -6)
    dropShadow:SetTexture(Skin:Tex("castbar", "shadow"))
    dropShadow:SetVertexColor(0, 0, 0, 0.6)
    frame.dropShadow = dropShadow

    -- Dark glossy panel + crisp 1px border
    frame:SetBackdrop({
        bgFile = Skin:Tex("castbar", "panel"),
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(0.05, 0.055, 0.065, 0.97)
    frame:SetBackdropBorderColor(0, 0, 0, 0.9)

    -- Theme accent line across the top, fading right (signature element)
    local accent = frame:CreateTexture(nil, "ARTWORK", nil, 4)
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(2)
    accent:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(accent, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.12)
    frame.glow = accent -- kept under the old field name for ApplySettings compat

    -- Icon (left, full height, dark backing + thin colored divider)
    local iconBg = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    iconBg:SetSize(iconSize, height)
    iconBg:SetPoint("LEFT", 4, 0)
    iconBg:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    iconBg:SetBackdropColor(0.03, 0.03, 0.05, 1)
    iconBg:SetShown(showIcon)
    frame.iconBg = iconBg

    local icon = iconBg:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.icon = icon

    local iconDivider = frame:CreateTexture(nil, "ARTWORK", nil, 4)
    iconDivider:SetPoint("TOPLEFT", iconBg, "TOPRIGHT", 0, 0)
    iconDivider:SetPoint("BOTTOMLEFT", iconBg, "BOTTOMRIGHT", 0, 0)
    iconDivider:SetWidth(2)
    iconDivider:SetColorTexture(tr, tg, tb, 0.9)
    iconDivider:SetShown(showIcon)
    frame.iconDivider = iconDivider

    -- Status bar
    local bar = CreateFrame("StatusBar", nil, frame)
    if showIcon then
        bar:SetPoint("LEFT", iconBg, "RIGHT", 3, 0)
    else
        bar:SetPoint("LEFT", 4, 0)
    end
    bar:SetPoint("RIGHT", -4, 0)
    bar:SetHeight(height)
    bar:SetStatusBarTexture(Skin:Tex("castbar", "fill"))
    bar:SetStatusBarColor(1, 0.7, 0)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    frame.bar = bar

    -- Bar background
    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetTexture(Skin:Tex("castbar", "background"))
    barBg:SetVertexColor(0.08, 0.08, 0.10, 1)

    -- Shared glass treatment (gloss + top highlight) -- one place for all frames
    Skin:StyleBarGloss(bar)

    -- Latency safe-zone (player only): red strip at the cast end -- inside it
    -- you can already queue the next spell / your cast finishes despite moving
    if unit == "player" then
        local latency = bar:CreateTexture(nil, "ARTWORK", nil, 2)
        latency:SetColorTexture(0.9, 0.18, 0.18, 0.40)
        latency:SetPoint("TOPRIGHT", 0, 0)
        latency:SetPoint("BOTTOMRIGHT", 0, 0)
        latency:SetWidth(1)
        latency:Hide()
        frame.latencyZone = latency
    end

    -- Spark riding the fill edge
    local spark = bar:CreateTexture(nil, "OVERLAY")
    spark:SetSize(16, height + 8)
    spark:SetTexture(Skin:Tex("castbar", "spark"))
    spark:SetBlendMode("ADD")
    spark:SetPoint("CENTER", bar:GetStatusBarTexture(), "RIGHT", 0, 0)
    spark:SetShown(self.db.showSpark ~= false)
    frame.spark = spark

    -- Spell name (bold, left)
    local spellName = bar:CreateFontString(nil, "OVERLAY")
    spellName:SetFont("Fonts\\FRIZQT__.TTF", math.max(10, height - 11), "OUTLINE")
    spellName:SetPoint("LEFT", 5, 0)
    spellName:SetJustifyH("LEFT")
    spellName:SetWordWrap(false)
    spellName:SetTextColor(1, 1, 1)
    spellName:SetShadowOffset(1, -1)
    spellName:SetShadowColor(0, 0, 0, 1)
    frame.spellName = spellName

    -- Cast time (right); the name truncates before reaching it
    local castTime = bar:CreateFontString(nil, "OVERLAY")
    castTime:SetFont("Fonts\\FRIZQT__.TTF", math.max(9, height - 12), "OUTLINE")
    castTime:SetPoint("RIGHT", -5, 0)
    castTime:SetJustifyH("RIGHT")
    castTime:SetTextColor(1, 1, 1)
    castTime:SetShadowOffset(1, -1)
    castTime:SetShadowColor(0, 0, 0, 1)
    castTime:SetShown(showTimer)
    frame.castTime = castTime
    spellName:SetPoint("RIGHT", castTime, "LEFT", -6, 0)

    -- Pulsing alert glow: enemy casts you can kick must catch the eye
    local alertGlow = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    alertGlow:SetPoint("TOPLEFT", -12, 12)
    alertGlow:SetPoint("BOTTOMRIGHT", 12, -12)
    alertGlow:SetTexture(Skin:Tex("castbar", "glow"))
    alertGlow:SetBlendMode("ADD")
    alertGlow:SetVertexColor(1, 0.45, 0.1, 0)
    frame.alertGlow = alertGlow

    -- Ornate painted border overlay (no-op until painted hollow art + flag)
    Skin:AddBorderOverlay(frame, "castbar", 0)

    local alertAg = alertGlow:CreateAnimationGroup()
    alertAg:SetLooping("BOUNCE")
    local alertAnim = alertAg:CreateAnimation("Alpha")
    alertAnim:SetFromAlpha(0.85)
    alertAnim:SetToAlpha(0.2)
    alertAnim:SetDuration(0.45)
    alertAnim:SetSmoothing("IN_OUT")
    frame.alertAg = alertAg

    -- Not interruptible shield
    local shield = frame:CreateTexture(nil, "OVERLAY")
    shield:SetSize(20, 20)
    shield:SetPoint("CENTER", iconBg, "LEFT", -2, 0)
    shield:SetTexture("Interface\\CastingBar\\UI-CastingBar-Arena-Shield")
    shield:Hide()
    frame.shield = shield

    -- Unlock overlay (shown when unlocked)
    local unlockOverlay = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    unlockOverlay:SetAllPoints()
    unlockOverlay:SetColorTexture(0, 0.5, 0.25, 0.3)
    unlockOverlay:Hide()
    frame.unlockOverlay = unlockOverlay

    local unlockText = frame:CreateFontString(nil, "OVERLAY")
    unlockText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    unlockText:SetPoint("CENTER")
    unlockText:SetText(unit:upper())
    unlockText:SetTextColor(1, 1, 1)
    unlockText:Hide()
    frame.unlockText = unlockText

    -- Make movable
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if CastBar.unlocked and not InCombatLockdown() then
            self:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        CastBar.db.positions = CastBar.db.positions or {}
        CastBar.db.positions[unit] = {point, relPoint, x, y}
    end)

    -- Position
    local pos = self.db.positions and self.db.positions[unit]
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        if unit == "player" then
            frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 200)
        elseif unit == "target" then
            frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 380)
        elseif unit == "focus" then
            frame:SetPoint("LEFT", UIParent, "LEFT", 50, 50)
        end
    end

    -- Update function
    frame:SetScript("OnUpdate", function(self, elapsed)
        if not self.casting and not self.channeling then return end
        -- When cast times are secret the bar is driven by SetTimerDuration;
        -- skip the manual progress math.
        if not self.startTime or not self.duration then return end

        local now = GetTime()

        if self.casting then
            local progress = (now - self.startTime) / self.duration
            if progress >= 1 then
                self.bar:SetValue(1)
                if not CastBar.unlocked then self:Hide() end
                self.casting = false
            else
                self.bar:SetValue(progress)
                if self.empowered then
                    CastBar:UpdateEmpowerStage(self, now - self.startTime)
                end
                if self.castTime:IsShown() then
                    if self.empowered then
                        -- The reached empower stage is what you act on, not the
                        -- remaining seconds.
                        self.castTime:SetText(EMPOWER_STAGE_LABEL[self.empowerStage or 0] or "")
                    else
                        self.castTime:SetText(format("%.1f", self.endTime - now))
                    end
                end
                self.spark:SetPoint("CENTER", self.bar:GetStatusBarTexture(), "RIGHT", 0, 0)
            end
        elseif self.channeling then
            local progress = (self.endTime - now) / self.duration
            if progress <= 0 then
                self.bar:SetValue(0)
                if not CastBar.unlocked then self:Hide() end
                self.channeling = false
            else
                self.bar:SetValue(progress)
                if self.castTime:IsShown() then
                    self.castTime:SetText(format("%.1f", self.endTime - now))
                end
                self.spark:SetPoint("CENTER", self.bar:GetStatusBarTexture(), "RIGHT", 0, 0)
            end
        end
    end)

    frame.unit = unit
    frame:Hide()

    self.bars[unit] = frame
    return frame
end

-- Apply settings (real-time update)
function CastBar:ApplySettings()
    local tr, tg, tb = GetThemeColor()

    local flat = JugoUI.Util.IsFlat()
    for unit, frame in pairs(self.bars) do
        local width, height = self:GetSize(unit)
        local showIcon = self:GetShowIcon(unit)
        local showTimer = self:GetShowTimer(unit)

        -- Flat style: plain fill + hidden gloss (matches the action-bar look)
        if frame.bar then
            frame.bar:SetStatusBarTexture(flat and "Interface\\AddOns\\JugoUI\\Textures\\Flat"
                or Skin:Tex("castbar", "fill"))
            if frame.bar._gloss then frame.bar._gloss:SetShown(not flat) end
            if frame.bar._glass then frame.bar._glass:SetShown(not flat) end
        end

        local iconSize = height
        local totalWidth = showIcon and (width + iconSize + 6) or width

        -- Update frame size
        frame:SetSize(totalWidth + 8, height + 8)

        -- Update colors (border stays black; accent line + divider get theme color)
        frame:SetBackdropBorderColor(0, 0, 0, 0.9)
        if frame.glow then
            JugoUI.Util.SetGradient(frame.glow, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.12)
        end
        if frame.iconDivider then
            frame.iconDivider:SetColorTexture(tr, tg, tb, 0.9)
            frame.iconDivider:SetShown(showIcon)
        end

        -- Update icon (full bar height, signature style)
        frame.iconBg:SetSize(iconSize, height)
        frame.iconBg:SetShown(showIcon)

        -- Update bar position and size
        if showIcon then
            frame.bar:SetPoint("LEFT", frame.iconBg, "RIGHT", 3, 0)
        else
            frame.bar:ClearAllPoints()
            frame.bar:SetPoint("LEFT", 4, 0)
            frame.bar:SetPoint("RIGHT", -4, 0)
        end
        frame.bar:SetHeight(height)

        -- Update spark size
        frame.spark:SetSize(16, height + 8)
        frame.spark:SetShown(self.db.showSpark ~= false)

        -- Update font sizes
        frame.spellName:SetFont("Fonts\\FRIZQT__.TTF", math.max(9, height - 12), "OUTLINE")
        frame.castTime:SetFont("Fonts\\FRIZQT__.TTF", math.max(8, height - 14), "OUTLINE")
        frame.castTime:SetShown(showTimer)
    end
end

-- Unlock castbars for moving
function CastBar:Unlock()
    self.unlocked = true
    for unit, frame in pairs(self.bars) do
        frame.unlockOverlay:Show()
        frame.unlockText:Show()
        frame:Show()
        frame.bar:SetValue(0.5)
        frame.spellName:SetText("Drag to move")
    end
    print("|cff00ff00JugoUI|r: CastBars unlocked - drag to reposition")
end

-- Lock castbars
function CastBar:Lock()
    self.unlocked = false
    for unit, frame in pairs(self.bars) do
        frame.unlockOverlay:Hide()
        frame.unlockText:Hide()
        frame:Hide()
        frame.casting = false
        frame.channeling = false
        frame.empowered = nil
        self:HideEmpowerPips(frame)
    end
    print("|cff00ff00JugoUI|r: CastBars locked")
end

-- Reset positions
function CastBar:ResetPositions()
    self.db.positions = {}
    for unit, frame in pairs(self.bars) do
        frame:ClearAllPoints()
        if unit == "player" then
            frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 200)
        elseif unit == "target" then
            frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 380)
        elseif unit == "focus" then
            frame:SetPoint("LEFT", UIParent, "LEFT", 50, 50)
        end
    end
    print("|cff00ff00JugoUI|r: CastBar positions reset")
end

-- Start cast
-- Channel tick counts (base; haste/talents can shift these, so it is approximate
-- and opt-in via db.castTicks). spellID -> number of ticks.
local CHANNEL_TICKS = {
    [15407] = 6,    -- Mind Flay
    [48045] = 5,    -- Mind Sear
    [47540] = 3,    -- Penance
    [5143]  = 5,    -- Arcane Missiles
    [198013] = 10,  -- Eye Beam (DH)
    [257044] = 7,   -- Rapid Fire (Hunter)
    [113656] = 4,   -- Fists of Fury (Monk)
    [234153] = 5,   -- Drain Life (Warlock)
    [198590] = 5,   -- Drain Soul
    [755]   = 5,    -- Health Funnel
    [12051] = 6,    -- Evocation (Mage)
    [205021] = 10,  -- Ray of Frost (Mage)
    [391403] = 4,   -- Maelstrom-ish channels (placeholder common id)
}

function CastBar:HideTicks(frame)
    if frame.ticks then
        for _, t in ipairs(frame.ticks) do t:Hide() end
    end
end

-- Draw (numTicks-1) thin vertical lines dividing the bar into numTicks segments.
function CastBar:SetTicks(frame, numTicks)
    self:HideTicks(frame)
    if not numTicks or numTicks <= 1 then return end
    frame.ticks = frame.ticks or {}
    local w = frame.bar:GetWidth()
    if not w or w <= 0 then return end
    local offset = w / numTicks
    for i = 1, numTicks - 1 do
        local t = frame.ticks[i]
        if not t then
            t = frame.bar:CreateTexture(nil, "OVERLAY", nil, 4)
            t:SetColorTexture(0, 0, 0, 0.7)
            t:SetWidth(1)
            frame.ticks[i] = t
        end
        t:ClearAllPoints()
        t:SetPoint("TOP", frame.bar, "TOP", 0, 0)
        t:SetPoint("BOTTOM", frame.bar, "BOTTOM", 0, 0)
        t:SetPoint("LEFT", frame.bar, "LEFT", offset * i, 0)
        t:Show()
    end
end

-- ============================ EMPOWERED CASTS ============================
function CastBar:HideEmpowerPips(frame)
    if frame.empowerPips then
        for _, p in ipairs(frame.empowerPips) do p:Hide() end
    end
    frame.empowerStageEnds = nil
    frame.empowerStage = nil
end

-- Stage lengths differ and the bar's total duration also covers the
-- hold-at-max window, so the pips sit at the real cumulative stage boundaries
-- instead of even divisions like the channel ticks.
function CastBar:SetEmpowerStages(frame, unit, numStages)
    self:HideEmpowerPips(frame)
    if not GetUnitEmpowerStageDuration then return end
    if not numStages or numStages < 1 then return end

    local dur = frame.duration
    if not dur or dur <= 0 then return end          -- secret times -> no pips
    local w = frame.bar:GetWidth()
    if not w or w <= 0 then return end

    local ends, total = {}, 0
    for i = 1, numStages do
        -- The API is 0-indexed, matching Blizzard's own casting bar.
        local ok, ms = pcall(GetUnitEmpowerStageDuration, unit, i - 1)
        ms = ok and JugoUI.Util.Plain(ms) or nil
        if not ms or ms <= 0 then return end        -- unreliable -> skip pips
        total = total + ms / 1000
        ends[i] = total
    end

    frame.empowerPips = frame.empowerPips or {}
    frame.empowerStageEnds = ends

    for i = 1, numStages do
        local frac = ends[i] / dur
        -- The final boundary only earns a pip when a hold-at-max window follows
        -- it; otherwise it coincides with the end of the bar.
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
    local c = EMPOWER_STAGE_COLORS[math.min(stage, #EMPOWER_STAGE_COLORS)] or EMPOWER_STAGE_COLORS[0]
    frame.bar:SetStatusBarColor(c[1], c[2], c[3])
    -- Light up the boundary that was just crossed.
    if stage > 0 and frame.empowerPips and frame.empowerPips[stage] then
        frame.empowerPips[stage]:SetColorTexture(1, 1, 1, 0.9)
    end
end

function CastBar:StartCast(unit)
    local frame = self.bars[unit]
    if not frame then return end

    local name, text, texture, startTime, endTime, isTradeSkill, castID, notInterruptible, spellID
    local channeling, isEmpowered, numEmpowerStages = false

    -- Try casting first
    name, text, texture, startTime, endTime, isTradeSkill, castID, notInterruptible, spellID = UnitCastingInfo(unit)

    -- If not casting, try channeling (empowered casts arrive as channels and
    -- carry two extra return values on Retail)
    if not name then
        name, text, texture, startTime, endTime, isTradeSkill, notInterruptible, spellID,
            isEmpowered, numEmpowerStages = UnitChannelInfo(unit)
        channeling = true
    end

    numEmpowerStages = JugoUI.Util.Plain(numEmpowerStages)
    local empowered = channeling and JugoUI.Util.Plain(isEmpowered) == true
                      and numEmpowerStages ~= nil and numEmpowerStages > 0

    if not name then
        if not self.unlocked then frame:Hide() end
        return
    end

    frame.icon:SetTexture(texture)
    frame.spellName:SetText(name)
    if JugoUI.Util.IsSecret(startTime) or JugoUI.Util.IsSecret(endTime) then
        -- Enemy cast times are secret (arena/M+): drive the fill with the secure
        -- timer API and skip manual progress math / remaining-time text.
        frame.startTime, frame.endTime, frame.duration = nil, nil, nil
        local dur = channeling and (UnitChannelDuration and UnitChannelDuration(unit))
                              or (UnitCastingDuration and UnitCastingDuration(unit))
        if dur and frame.bar.SetTimerDuration then
            -- Empowers fill up like a cast even though they are channels, so
            -- only a plain channel gets the draining direction.
            frame.bar:SetTimerDuration(dur, 1, (channeling and not empowered) and 1 or 0)
        end
        frame.spark:SetPoint("CENTER", frame.bar:GetStatusBarTexture(), "RIGHT", 0, 0)
        frame.castTime:SetText("")
    else
        frame.startTime = startTime / 1000
        frame.endTime = endTime / 1000
        frame.duration = frame.endTime - frame.startTime
    end

    -- New cast invalidates a pending interrupt flash and resets the look
    frame._flashToken = (frame._flashToken or 0) + 1

    -- Latency zone (player, plain cast times only)
    if frame.latencyZone then
        if self.db.latencyZone ~= false and frame.duration and not channeling and GetNetStats then
            local _, _, home, world = GetNetStats()
            local ms = math.max(home or 0, world or 0)
            local frac = math.min(0.4, (ms / 1000) / math.max(0.1, frame.duration))
            frame.latencyZone:SetWidth(math.max(1, frame.bar:GetWidth() * frac))
            frame.latencyZone:Show()
        else
            frame.latencyZone:Hide()
        end
    end

    frame.empowered = empowered or nil

    if empowered then
        -- An empower builds UP toward max power rather than draining like a
        -- normal channel, so it runs on the cast branch of the OnUpdate math.
        local c = EMPOWER_STAGE_COLORS[0]
        frame.bar:SetStatusBarColor(c[1], c[2], c[3])
        frame.casting = true
        frame.channeling = false
        if frame.startTime then frame.bar:SetValue(0) end
    elseif channeling then
        frame.bar:SetStatusBarColor(0, 0.7, 1)
        frame.channeling = true
        frame.casting = false
        if frame.startTime then frame.bar:SetValue(1) end
    else
        frame.bar:SetStatusBarColor(1, 0.7, 0)
        frame.casting = true
        frame.channeling = false
        if frame.startTime then frame.bar:SetValue(0) end
    end

    -- Stage pips for empowers, channel ticks otherwise (opt-in; approximate due
    -- to haste/talents). The two never apply at the same time.
    self:HideTicks(frame)
    if empowered then
        self:SetEmpowerStages(frame, unit, numEmpowerStages)
    else
        self:HideEmpowerPips(frame)
        if channeling and self.db.castTicks then
            local sid = JugoUI.Util.Plain(spellID)
            local n = sid and CHANNEL_TICKS[sid]
            if n then self:SetTicks(frame, n) end
        end
    end

    self:ApplyInterruptLook(frame, notInterruptible, channeling)

    frame:Show()
end

-- Interruptibility styling: kickable enemy casts pulse with an alert glow and
-- keep their bright fill; locked casts go gray (shield + gray accent + fill).
-- notInterruptible is a secret boolean for enemies in arena; assume
-- interruptible when we can't read it.
function CastBar:ApplyInterruptLook(frame, notInterruptible, channeling)
    local tr, tg, tb = GetThemeColor()
    local locked = (not JugoUI.Util.IsSecret(notInterruptible)) and notInterruptible
    local isEnemy = frame.unit and frame.unit ~= "player"
    if locked then
        -- NOT kickable: unmistakable RED bar + shield. (PvE & PvP.)
        frame.shield:Show()
        if frame.glow then JugoUI.Util.SetGradient(frame.glow, "HORIZONTAL", 0.8, 0.15, 0.15, 1, 0.8, 0.15, 0.15, 0.12) end
        frame.bar:SetStatusBarColor(0.75, 0.15, 0.15)
        frame.alertAg:Stop()
        frame.alertGlow:SetAlpha(0)
    else
        frame.shield:Hide()
        if isEnemy then
            -- KICKABLE enemy cast: unmistakable GREEN bar.
            frame.bar:SetStatusBarColor(0.15, 0.85, 0.25)
            if frame.glow then JugoUI.Util.SetGradient(frame.glow, "HORIZONTAL", 0.15, 0.85, 0.25, 1, 0.15, 0.85, 0.25, 0.12) end
        else
            -- Player's own cast: theme/channel colors (you don't interrupt yourself).
            if frame.glow then JugoUI.Util.SetGradient(frame.glow, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.12) end
            if channeling then
                frame.bar:SetStatusBarColor(0.1, 0.75, 1)
            else
                frame.bar:SetStatusBarColor(1, 0.62, 0.05)
            end
        end
        -- Pulse only on enemy bars (target/focus) and only if enabled
        if isEnemy and self.db.castGlow ~= false then
            frame.alertGlow:SetAlpha(0.85)
            frame.alertAg:Play()
        else
            frame.alertAg:Stop()
            frame.alertGlow:SetAlpha(0)
        end
    end
end

-- Interrupt feedback: bar flashes red with "Unterbrochen" before hiding, so a
-- successful kick (yours or the enemy's) is unmistakable
function CastBar:OnInterrupted(unit)
    local frame = self.bars[unit]
    if not frame or not frame:IsShown() then return end
    if self.db.interruptFlash == false then
        self:StopCast(unit)
        return
    end
    frame.casting, frame.channeling, frame.empowered = false, false, nil
    self:HideEmpowerPips(frame)
    if frame.alertAg then frame.alertAg:Stop() end
    if frame.alertGlow then frame.alertGlow:SetAlpha(0) end
    if frame.latencyZone then frame.latencyZone:Hide() end
    frame.bar:SetValue(1)
    frame.bar:SetStatusBarColor(0.85, 0.15, 0.15)
    frame.spellName:SetText(_G.INTERRUPTED or "Unterbrochen")
    frame.castTime:SetText("")

    local token = (frame._flashToken or 0) + 1
    frame._flashToken = token
    C_Timer.After(0.8, function()
        if frame._flashToken == token and not CastBar.unlocked then
            frame:Hide()
        end
    end)
end

-- Stop cast
function CastBar:StopCast(unit)
    local frame = self.bars[unit]
    if not frame then return end

    frame.casting = false
    frame.channeling = false
    frame.empowered = nil
    if frame.alertAg then frame.alertAg:Stop() end
    if frame.alertGlow then frame.alertGlow:SetAlpha(0) end
    self:HideTicks(frame)
    self:HideEmpowerPips(frame)
    if not self.unlocked then frame:Hide() end
end

-- Update cast (delayed/updated)
function CastBar:UpdateCast(unit)
    self:StartCast(unit) -- Re-read cast info
end

-- Update interruptible status
function CastBar:UpdateInterruptible(unit)
    local frame = self.bars[unit]
    if not frame then return end

    local _, _, _, _, _, _, _, notInterruptible = UnitCastingInfo(unit)
    local channeling = false
    if notInterruptible == nil then
        _, _, _, _, _, _, notInterruptible = UnitChannelInfo(unit)
        channeling = true
    end
    self:ApplyInterruptLook(frame, notInterruptible, channeling)
end

-- Update cast bar for unit (check if still casting)
function CastBar:UpdateCastBar(unit)
    local frame = self.bars[unit]
    if not frame then return end

    if UnitCastingInfo(unit) or UnitChannelInfo(unit) then
        self:StartCast(unit)
    else
        self:StopCast(unit)
    end
end

-- Register module
local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("CastBar", CastBar)
    end
end

-- Initialize on PLAYER_LOGIN
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(0.5, function()
        RegisterModule()
        CastBar:Initialize()
    end)
end)

-- Slash commands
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
