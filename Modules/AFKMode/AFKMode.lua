-- JugoUI AFK Mode v2 -- modern cinematic AFK screen
-- Letterbox bars with accent line, slowly rotating full-body 3D model on the
-- left, clock / character / zone / AFK-timer block bottom-right, subtle logo.
-- Secret-safe: UnitIsAFK can return a secret boolean in restricted content.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local AFKMode = JugoUI.Core:CreateModule("AFKMode", true)
JugoUI.AFKMode = AFKMode

AFKMode.defaults = { enabled = true }

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = "Fonts\\FRIZQT__.TTF"
local FONT_BIG = "Fonts\\MORPHEUS.TTF"
local TOP_H, BOT_H = 90, 140
local BAR_COLOR = { 0.02, 0.022, 0.028, 0.97 }

local function ClassColor()
    local _, class = UnitClass("player")
    local c = class and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function Bar(parent, ...)
    local bar = parent:CreateTexture(nil, "BACKGROUND", nil, 0)
    for _, point in ipairs({ ... }) do bar:SetPoint(point) end
    bar:SetColorTexture(unpack(BAR_COLOR))
    return bar
end

local function Text(parent, font, size, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(font, size, flags)
    return fs
end

-- ---- screen construction (lazy) --------------------------------------------------
function AFKMode:Build()
    if self.screen then return self.screen end

    local s = CreateFrame("Frame", "JugoUI_AFKScreen", UIParent)
    s:SetAllPoints(UIParent)
    s:SetFrameStrata("FULLSCREEN_DIALOG")
    s:EnableMouse(false)
    s:Hide()
    self.screen = s

    -- Darken the world slightly.
    local dim = s:CreateTexture(nil, "BACKGROUND", nil, -8)
    dim:SetAllPoints()
    dim:SetColorTexture(0, 0, 0, 0.45)

    -- Cinematic letterbox bars.
    local top = Bar(s, "TOPLEFT", "TOPRIGHT")
    top:SetHeight(TOP_H)
    local bottom = Bar(s, "BOTTOMLEFT", "BOTTOMRIGHT")
    bottom:SetHeight(BOT_H)

    -- Accent lines on the inner letterbox edges (signature element). The colour
    -- is applied in ApplyTheme() so a theme change shows up on the next AFK.
    s.topLine = s:CreateTexture(nil, "ARTWORK")
    s.topLine:SetPoint("TOPLEFT", 0, -TOP_H)
    s.topLine:SetPoint("TOPRIGHT", 0, -TOP_H)
    s.topLine:SetHeight(2)
    s.topLine:SetTexture(WHITE)
    s.botLine = s:CreateTexture(nil, "ARTWORK")
    s.botLine:SetPoint("BOTTOMLEFT", 0, BOT_H)
    s.botLine:SetPoint("BOTTOMRIGHT", 0, BOT_H)
    s.botLine:SetHeight(2)
    s.botLine:SetTexture(WHITE)

    -- Slowly rotating full-body model (left half).
    local model = CreateFrame("PlayerModel", nil, s)
    model:SetPoint("TOPLEFT", 40, -TOP_H)
    model:SetPoint("BOTTOMRIGHT", s, "BOTTOM", -80, BOT_H)
    model:SetScript("OnModelLoaded", function(m)
        if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1.4) end
    end)
    s.model = model
    s.facing = 0

    s.afkTag = Text(s, FONT_BIG, 42, "OUTLINE")
    s.afkTag:SetPoint("LEFT", top, "LEFT", 40, -6)
    s.afkTag:SetText("AFK")

    local brand = Text(s, FONT, 14, "OUTLINE")
    brand:SetPoint("RIGHT", top, "RIGHT", -40, -6)
    brand:SetText("|cff00cc66Jugo|rUI")
    brand:SetAlpha(0.6)

    -- Info block inside the bottom letterbox.
    s.clock = Text(s, FONT_BIG, 52, "OUTLINE")
    s.clock:SetPoint("BOTTOMRIGHT", bottom, "TOPRIGHT", -40, -64)
    s.clock:SetTextColor(1, 1, 1)

    s.dateText = Text(s, FONT, 13, "")
    s.dateText:SetPoint("TOPRIGHT", s.clock, "BOTTOMRIGHT", -2, -4)
    s.dateText:SetTextColor(0.6, 0.62, 0.68)

    s.nameText = Text(s, FONT_BIG, 30, "OUTLINE")
    s.nameText:SetPoint("BOTTOMLEFT", bottom, "TOPLEFT", 40, -56)

    s.infoText = Text(s, FONT, 13, "")
    s.infoText:SetPoint("TOPLEFT", s.nameText, "BOTTOMLEFT", 2, -6)
    s.infoText:SetTextColor(0.7, 0.72, 0.78)

    s.timerText = Text(s, FONT, 14, "OUTLINE")
    s.timerText:SetPoint("TOPLEFT", s.infoText, "BOTTOMLEFT", 0, -10)

    local hint = Text(s, FONT, 11, "")
    hint:SetPoint("BOTTOM", bottom, "BOTTOM", 0, 16)
    hint:SetText(JugoUI.T("Bewegen oder /afk beendet den AFK-Modus"))
    hint:SetTextColor(0.45, 0.47, 0.52)

    -- Clock / timer once a second, model rotation every frame. The screen is
    -- hidden when not AFK, so none of this runs outside the AFK state.
    s:SetScript("OnUpdate", function(frame, elapsed)
        frame.facing = (frame.facing + elapsed * 0.25) % (math.pi * 2)
        pcall(frame.model.SetFacing, frame.model, frame.facing)
        frame.acc = (frame.acc or 1) + elapsed
        if frame.acc < 1 then return end
        frame.acc = 0
        frame.clock:SetText(date("%H:%M"))
        frame.dateText:SetText(date("%A, %d. %B %Y"))
        local afkFor = GetTime() - (AFKMode.afkStart or GetTime())
        frame.timerText:SetText((JugoUI.T("AFK seit %d:%02d")):format(math.floor(afkFor / 60), math.floor(afkFor % 60)))
    end)

    return s
end

function AFKMode:ApplyTheme()
    local s = self.screen
    if not s then return end
    local tr, tg, tb = Util.GetThemeColor()
    Util.SetGradient(s.topLine, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.05)
    Util.SetGradient(s.botLine, "HORIZONTAL", tr, tg, tb, 0.05, tr, tg, tb, 1)
    s.afkTag:SetTextColor(tr, tg, tb)
    s.timerText:SetTextColor(tr, tg, tb)
    s.nameText:SetTextColor(ClassColor())
end

-- ---- show / hide --------------------------------------------------------------------
function AFKMode:ShowScreen()
    if self.active or InCombatLockdown() then return end
    self.active = true
    self.afkStart = GetTime()

    local s = self:Build()
    self:ApplyTheme()
    s.nameText:SetText(UnitName("player") or "")
    s.infoText:SetText(("Level %s %s  -  %s"):format(
        UnitLevel("player") or "?", UnitClass("player") or "", GetZoneText() or ""))
    pcall(s.model.SetUnit, s.model, "player")
    s.facing = 0
    s.acc = 1               -- fill the clock immediately

    s:SetAlpha(0)
    s:Show()
    UIFrameFadeIn(s, 0.4, 0, 1)
end

function AFKMode:HideScreen()
    if not self.active then return end
    self.active = false
    local s = self.screen
    if not s then return end
    UIFrameFadeOut(s, 0.25, s:GetAlpha(), 0)
    C_Timer.After(0.3, function()
        if not self.active then s:Hide() end
    end)
end

-- ---- events -------------------------------------------------------------------------
function AFKMode:OnFlagsChanged(_, unit)
    if unit and unit ~= "player" then return end
    self:Evaluate()
end

function AFKMode:Evaluate()
    -- UnitIsAFK returns a SECRET boolean in restricted content: never test it
    -- raw. Plain() gives nil there, which we treat as "not AFK".
    if Util.Plain(UnitIsAFK("player")) then
        self:ShowScreen()
    else
        self:HideScreen()
    end
end

function AFKMode:OnEnable()
    self:RegisterEvent("PLAYER_FLAGS_CHANGED", "OnFlagsChanged")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "Evaluate")
    self:RegisterEvent("PLAYER_REGEN_DISABLED", "HideScreen")
    self:Evaluate()
end

function AFKMode:OnDisable()
    self:HideScreen()
end

function AFKMode:OnUpdate()
    if self.active then self:ApplyTheme() end
end

function AFKMode:ApplySettings()
    self:Sync()
end
