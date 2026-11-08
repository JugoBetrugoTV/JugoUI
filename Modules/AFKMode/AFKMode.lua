-- JugoUI AFK Mode v2 — modern cinematic AFK screen
-- Letterbox bars with accent line, slowly rotating full-body 3D model on the
-- left, clock / character / zone / AFK-timer block bottom-right, subtle logo.
-- Secret-safe: UnitIsAFK can return a secret boolean in restricted content.

local ADDON_NAME, JugoUI = ...

local AFKMode = {}
JugoUI.AFKMode = AFKMode

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = "Fonts\\FRIZQT__.TTF"
local FONT_BIG = "Fonts\\MORPHEUS.TTF"

local isActive = false
local afkStart = 0

local function ThemeColor() return JugoUI.Util.GetThemeColor() end

local function ClassColor()
    local _, class = UnitClass("player")
    local c = RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

function AFKMode:GetSetting(key, default)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.afkmode then
        local v = JugoUI.db.profile.afkmode[key]
        if v ~= nil then return v end
    end
    return default
end

-- ============================================================
-- Screen construction (lazy)
-- ============================================================
function AFKMode:Build()
    if self.screen then return self.screen end
    local tr, tg, tb = ThemeColor()
    local cr, cg, cb = ClassColor()

    local s = CreateFrame("Frame", "JugoUI_AFKScreen", UIParent)
    s:SetAllPoints(UIParent)
    s:SetFrameStrata("FULLSCREEN_DIALOG")
    s:EnableMouse(false)
    s:Hide()
    self.screen = s

    -- Darken the world slightly
    local dim = s:CreateTexture(nil, "BACKGROUND", nil, -8)
    dim:SetAllPoints()
    dim:SetColorTexture(0, 0, 0, 0.45)

    -- Cinematic letterbox bars
    local TOP_H, BOT_H = 90, 140
    local top = s:CreateTexture(nil, "BACKGROUND", nil, 0)
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT")
    top:SetHeight(TOP_H)
    top:SetColorTexture(0.02, 0.022, 0.028, 0.97)
    local bottom = s:CreateTexture(nil, "BACKGROUND", nil, 0)
    bottom:SetPoint("BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT")
    bottom:SetHeight(BOT_H)
    bottom:SetColorTexture(0.02, 0.022, 0.028, 0.97)

    -- Accent lines on the inner letterbox edges (signature element)
    local topLine = s:CreateTexture(nil, "ARTWORK")
    topLine:SetPoint("TOPLEFT", 0, -TOP_H)
    topLine:SetPoint("TOPRIGHT", 0, -TOP_H)
    topLine:SetHeight(2)
    topLine:SetTexture(WHITE)
    JugoUI.Util.SetGradient(topLine, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.05)
    local botLine = s:CreateTexture(nil, "ARTWORK")
    botLine:SetPoint("BOTTOMLEFT", 0, BOT_H)
    botLine:SetPoint("BOTTOMRIGHT", 0, BOT_H)
    botLine:SetHeight(2)
    botLine:SetTexture(WHITE)
    JugoUI.Util.SetGradient(botLine, "HORIZONTAL", tr, tg, tb, 0.05, tr, tg, tb, 1)

    -- Slowly rotating full-body model (left half)
    local model = CreateFrame("PlayerModel", nil, s)
    model:SetPoint("TOPLEFT", 40, -TOP_H)
    model:SetPoint("BOTTOMRIGHT", s, "BOTTOM", -80, BOT_H)
    model:SetScript("OnModelLoaded", function(m)
        if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1.4) end
    end)
    s.model = model
    s.facing = 0

    -- "AFK" tag, top-left in the letterbox
    local afkTag = s:CreateFontString(nil, "OVERLAY")
    afkTag:SetFont(FONT_BIG, 42, "OUTLINE")
    afkTag:SetPoint("LEFT", top, "LEFT", 40, -6)
    afkTag:SetText("AFK")
    afkTag:SetTextColor(tr, tg, tb)
    s.afkTag = afkTag

    -- Logo hint, top-right
    local brand = s:CreateFontString(nil, "OVERLAY")
    brand:SetFont(FONT, 14, "OUTLINE")
    brand:SetPoint("RIGHT", top, "RIGHT", -40, -6)
    brand:SetText("|cff00cc66Jugo|rUI")
    brand:SetAlpha(0.6)

    -- Info block, bottom-right inside the letterbox
    local clock = s:CreateFontString(nil, "OVERLAY")
    clock:SetFont(FONT_BIG, 52, "OUTLINE")
    clock:SetPoint("BOTTOMRIGHT", bottom, "TOPRIGHT", -40, -64)
    clock:SetTextColor(1, 1, 1)
    s.clock = clock

    local dateText = s:CreateFontString(nil, "OVERLAY")
    dateText:SetFont(FONT, 13, "")
    dateText:SetPoint("TOPRIGHT", clock, "BOTTOMRIGHT", -2, -4)
    dateText:SetTextColor(0.6, 0.62, 0.68)
    s.dateText = dateText

    local nameText = s:CreateFontString(nil, "OVERLAY")
    nameText:SetFont(FONT_BIG, 30, "OUTLINE")
    nameText:SetPoint("BOTTOMLEFT", bottom, "TOPLEFT", 40, -56)
    nameText:SetTextColor(cr, cg, cb)
    s.nameText = nameText

    local infoText = s:CreateFontString(nil, "OVERLAY")
    infoText:SetFont(FONT, 13, "")
    infoText:SetPoint("TOPLEFT", nameText, "BOTTOMLEFT", 2, -6)
    infoText:SetTextColor(0.7, 0.72, 0.78)
    s.infoText = infoText

    local timerText = s:CreateFontString(nil, "OVERLAY")
    timerText:SetFont(FONT, 14, "OUTLINE")
    timerText:SetPoint("TOPLEFT", infoText, "BOTTOMLEFT", 0, -10)
    timerText:SetTextColor(tr, tg, tb)
    s.timerText = timerText

    local hint = s:CreateFontString(nil, "OVERLAY")
    hint:SetFont(FONT, 11, "")
    hint:SetPoint("BOTTOM", bottom, "BOTTOM", 0, 16)
    hint:SetText("Bewegen oder /afk beendet den AFK-Modus")
    hint:SetTextColor(0.45, 0.47, 0.52)

    -- Ticker: clock / timer / model rotation
    s:SetScript("OnUpdate", function(self2, elapsed)
        self2.facing = (self2.facing + elapsed * 0.25) % (math.pi * 2)
        pcall(self2.model.SetFacing, self2.model, self2.facing)
        self2._acc = (self2._acc or 1) + elapsed
        if self2._acc >= 1 then
            self2._acc = 0
            self2.clock:SetText(date("%H:%M"))
            self2.dateText:SetText(date("%A, %d. %B %Y"))
            local mins = math.floor((GetTime() - afkStart) / 60)
            local secs = math.floor((GetTime() - afkStart) % 60)
            self2.timerText:SetText(("AFK seit %d:%02d"):format(mins, secs))
        end
    end)

    return s
end

-- ============================================================
-- Show / hide
-- ============================================================
function AFKMode:Show()
    if isActive then return end
    if InCombatLockdown() then return end
    isActive = true
    afkStart = GetTime()

    local s = self:Build()
    -- Fill live data
    local cr, cg, cb = ClassColor()
    s.nameText:SetText(UnitName("player") or "")
    s.nameText:SetTextColor(cr, cg, cb)
    local _, classLoc = UnitClassBase and UnitClass("player") or nil, UnitClass("player")
    local className = UnitClass("player")
    s.infoText:SetText(("Level %s %s  —  %s"):format(
        UnitLevel("player") or "?", className or "", GetZoneText() or ""))
    pcall(s.model.SetUnit, s.model, "player")
    s.facing = 0
    s._acc = 1 -- force immediate clock fill

    s:SetAlpha(0)
    s:Show()
    UIFrameFadeIn(s, 0.4, 0, 1)
end

function AFKMode:Hide()
    if not isActive then return end
    isActive = false
    local s = self.screen
    if s then
        UIFrameFadeOut(s, 0.25, s:GetAlpha(), 0)
        C_Timer.After(0.3, function()
            if not isActive and s then s:Hide() end
        end)
    end
end

-- ============================================================
-- Events
-- ============================================================
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_FLAGS_CHANGED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_REGEN_DISABLED" then
        AFKMode:Hide()
        return
    end
    if event == "PLAYER_FLAGS_CHANGED" and unit ~= "player" then return end
    if AFKMode:GetSetting("enabled", true) == false then
        AFKMode:Hide()
        return
    end
    -- UnitIsAFK returns a SECRET boolean in restricted content -- never
    -- boolean-test it raw. Plain() gives nil there; treat as "not AFK".
    local afk = JugoUI.Util.Plain(UnitIsAFK("player"))
    if afk then
        AFKMode:Show()
    else
        AFKMode:Hide()
    end
end)
