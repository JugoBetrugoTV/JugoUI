-- JugoUI PvE
-- Mythic+ dashboard, pull timer, raid tools, weekly vault preview, raid
-- cooldowns (battle rez + Bloodlust) and a combat timer. Built on public,
-- taint-safe APIs only (C_ChallengeMode / C_ScenarioInfo / C_PartyInfo /
-- C_WeeklyRewards / C_Spell): no combat log, no hooks into Blizzard internals.
--
-- The Core owns the lifecycle (CreateModule(name, true)). Panels are built when
-- they are first needed, the live ticker runs only while a panel that needs it is
-- on screen, and the raid-tools panel (secure world-marker buttons) is only ever
-- built and shown outside combat.

local ADDON_NAME, JugoUI = ...
local C_Spell = JugoUI.CSpell   -- never the global: see Core/Compat.lua
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras
local Util = JugoUI.Util

local PvE = JugoUI.Core:CreateModule("PvE", true)
JugoUI.PvE = PvE

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local WHITE = "Interface\\Buttons\\WHITE8X8"

PvE.defaults = {
    enabled      = true,
    mplus        = true,   -- Mythic+ dashboard
    pull         = true,   -- /pull countdown overlay
    raidTools    = true,   -- ready check / role poll / markers panel
    vault        = true,   -- weekly vault preview (on demand)
    battleRez    = true,   -- raid CDs widget (battle rez + Bloodlust)
    combatTimer  = true,   -- combat / encounter duration timer
}

local REZ_SPELLS = { 20484, 61999, 20707, 391054 } -- Rebirth, Raise Ally, Soulstone, Intercession
local LUST_BUFFS = { 2825, 32182, 80353, 264667, 390386, 466904, 146555, 90355 }
local SATED_DEBUFFS = { 57724, 57723, 80354, 95809, 264689, 390435 }

local function FmtTime(s)
    s = math.max(0, math.floor(s or 0))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function Theme()
    return Util.GetThemeColor()
end

local function Tex()
    return JugoUI.Media and JugoUI.Media.textures or {}
end

-- ===========================================================================
-- Panel building blocks
-- ===========================================================================
local function NewFS(parent, size, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size, flags or "")
    return fs
end

-- Flat card: matte body, neutral 1px line and a theme accent line on top.
local function MakePanel(name, w, h)
    local TEX = Tex()
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(w, h)
    f:SetFrameStrata("MEDIUM")

    local shadow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    shadow:SetPoint("TOPLEFT", -8, 8)
    shadow:SetPoint("BOTTOMRIGHT", 8, -8)
    shadow:SetTexture(TEX.hqShadow or TEX.glow or WHITE)
    shadow:SetVertexColor(0, 0, 0, 0)   -- flat style: no shadow
    f.shadow = shadow

    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    f:SetBackdropColor(unpack(JugoUI.Surface.frame))
    f:SetBackdropBorderColor(unpack(JugoUI.Surface.border))

    local tr, tg, tb = Theme()
    local accent = f:CreateTexture(nil, "ARTWORK", nil, 4)
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(2)
    accent:SetColorTexture(tr, tg, tb, 0.9)
    f.accent = accent

    local gloss = f:CreateTexture(nil, "ARTWORK", nil, 2)
    gloss:SetPoint("TOPLEFT", 1, -4)
    gloss:SetPoint("TOPRIGHT", -1, -4)
    gloss:SetHeight(math.floor(h * 0.45))
    gloss:SetTexture(TEX.hqGlow or WHITE)
    gloss:SetVertexColor(1, 1, 1, 0)   -- flat style: no gloss
    gloss:Hide()

    f:Hide()
    return f
end

-- Title with a theme dot and a hairline underneath. Returns the FontString.
local function PanelTitle(f, text)
    local tr, tg, tb = Theme()
    local dot = f:CreateTexture(nil, "OVERLAY")
    dot:SetSize(4, 12)
    dot:SetPoint("TOPLEFT", 10, -9)
    dot:SetColorTexture(tr, tg, tb, 1)
    local fs = NewFS(f, 14, "")
    fs:SetPoint("LEFT", dot, "RIGHT", 6, 0)
    fs:SetText(text)
    local div = f:CreateTexture(nil, "ARTWORK")
    div:SetPoint("TOPLEFT", 10, -26)
    div:SetPoint("TOPRIGHT", -10, -26)
    div:SetHeight(JugoUI.Px(1))
    div:SetColorTexture(1, 1, 1, 0.08)
    f.titleFS = fs
    return fs
end

local function StyleBar(bar)
    local TEX = Tex()
    bar:SetStatusBarTexture("Interface/AddOns/JugoUI/Textures/Flat")
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetPoint("TOPLEFT", -1, 1)
    bg:SetPoint("BOTTOMRIGHT", 1, -1)
    bg:SetColorTexture(0, 0, 0, 0.55)
    local sheen = bar:CreateTexture(nil, "OVERLAY")
    sheen:SetPoint("TOPLEFT", 0, 0)
    sheen:SetPoint("TOPRIGHT", 0, 0)
    sheen:SetHeight(2)
    sheen:SetTexture(WHITE)
    sheen:SetVertexColor(1, 1, 1, 0)
    sheen:Hide()   -- flat style
    return bar
end

local function StyleButton(btn, label)
    btn:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    btn:SetBackdropColor(0.13, 0.14, 0.16, 1)
    btn:SetBackdropBorderColor(unpack(JugoUI.Surface.border))
    local t = NewFS(btn, 11, "")
    t:SetPoint("CENTER")
    t:SetText(label)
    t:SetTextColor(0.9, 0.9, 0.92)
    btn.text = t
    btn:HookScript("OnEnter", function(s)
        local tr, tg, tb = Theme()
        s:SetBackdropColor(tr * 0.35, tg * 0.35, tb * 0.35, 1)
    end)
    btn:HookScript("OnLeave", function(s) s:SetBackdropColor(0.13, 0.14, 0.16, 1) end)
end

-- Shift+drag, position kept per panel in the profile ({ point, relPoint, x, y }).
function PvE:SavePosition(key, frame)
    local positions = self:GetSetting("positions")
    if not positions then
        positions = {}
        self:SetSetting("positions", positions)
    end
    local point, _, relPoint, x, y = frame:GetPoint()
    x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
    positions[key] = { point, relPoint, x, y }
end

function PvE:RestorePosition(frame, key, point, x, y)
    local pos = (self:GetSetting("positions") or {})[key]
    frame:ClearAllPoints()
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        frame:SetPoint(point, UIParent, point, x, y)
    end
end

function PvE:MakeMovable(frame, key)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)
    frame:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        PvE:SavePosition(key, self)
    end)
end

-- ===========================================================================
-- Mythic+ dashboard
-- ===========================================================================
function PvE:BuildMPlus()
    if self.mplusFrame then return self.mplusFrame end
    local f = MakePanel("JugoUI_MPlusDash", 268, 150)
    self:MakeMovable(f, "mplus")
    self:RestorePosition(f, "mplus", "TOP", 0, -120)
    f.title = PanelTitle(f, "Mythic+")

    -- affix icons (max 4), top right; each a hover slot with the affix tooltip
    f.affixes = {}
    for i = 1, 4 do
        local slot = CreateFrame("Frame", nil, f)
        slot:SetSize(20, 20)
        slot:SetPoint("TOPRIGHT", -10 - (i - 1) * 22, -6)
        slot:EnableMouse(true)
        local bg = slot:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.6)
        local icon = slot:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("CENTER")
        icon:SetSize(17, 17)
        icon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
        slot:SetScript("OnEnter", function(s)
            if not s.affixID then return end
            local affixName, affixDesc = C_ChallengeMode.GetAffixInfo(s.affixID)
            GameTooltip:SetOwner(s, "ANCHOR_BOTTOMLEFT")
            GameTooltip:AddLine(affixName or "", 1, 0.82, 0)
            if affixDesc then GameTooltip:AddLine(affixDesc, 0.9, 0.9, 0.9, true) end
            GameTooltip:Show()
        end)
        slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
        slot:Hide()
        f.affixes[i] = { frame = slot, icon = icon }
    end

    -- timer bar
    local timer = CreateFrame("StatusBar", nil, f)
    timer:SetPoint("TOPLEFT", 10, -36)
    timer:SetPoint("TOPRIGHT", -10, -36)
    timer:SetHeight(18)
    timer:SetMinMaxValues(0, 1)
    StyleBar(timer)
    timer:EnableMouse(true)
    timer:SetScript("OnEnter", function(s)
        if not s._limit then return end
        GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(JugoUI.T("Zielzeiten"), 1, 0.82, 0)
        GameTooltip:AddDoubleLine(JugoUI.T("+2 (im Zeitlimit)"), FmtTime(s._limit), 0.8, 0.8, 0.8, 0.9, 0.9, 0.2)
        GameTooltip:AddDoubleLine(JugoUI.T("+3 (Bestzeit)"), FmtTime(s._limit * 0.8), 0.8, 0.8, 0.8, 0.2, 0.9, 0.3)
        GameTooltip:Show()
    end)
    timer:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.timerBar = timer
    f.timerText = NewFS(timer, 11, "OUTLINE")
    f.timerText:SetPoint("CENTER")

    -- +3 threshold tick (80% of the limit)
    local tick = timer:CreateTexture(nil, "OVERLAY")
    tick:SetColorTexture(1, 1, 1, 0.55)
    tick:SetSize(1, 18)
    tick._frac = 0.8
    f.tick = tick

    -- enemy forces
    local forces = CreateFrame("StatusBar", nil, f)
    forces:SetPoint("TOPLEFT", 10, -60)
    forces:SetPoint("TOPRIGHT", -10, -60)
    forces:SetHeight(15)
    forces:SetMinMaxValues(0, 100)
    StyleBar(forces)
    forces:SetStatusBarColor(0.85, 0.65, 0.2)
    f.forcesBar = forces
    f.forcesText = NewFS(forces, 10, "OUTLINE")
    f.forcesText:SetPoint("CENTER")

    -- info row: boss progress (left) + pace forecast (right)
    f.bossText = NewFS(f, 11, "OUTLINE")
    f.bossText:SetPoint("TOPLEFT", 11, -82)
    f.bossText:SetTextColor(0.85, 0.87, 0.95)
    f.paceText = NewFS(f, 11, "OUTLINE")
    f.paceText:SetPoint("TOPRIGHT", -11, -82)

    f.deaths = NewFS(f, 11, "OUTLINE")
    f.deaths:SetPoint("BOTTOMLEFT", 11, 9)
    f.deaths:SetTextColor(0.95, 0.5, 0.5)

    f.hint = NewFS(f, 9, "")
    f.hint:SetPoint("BOTTOMRIGHT", -10, 9)
    f.hint:SetText(JugoUI.T("|cff555555Shift+Ziehen|r"))

    self.mplusFrame = f
    return f
end

-- Elapsed seconds of the running challenge-mode timer, or nil.
function PvE:GetMPlusTimer()
    local timers = GetWorldElapsedTimers and GetWorldElapsedTimers()
    if not timers then return nil end
    for _, id in ipairs(timers) do
        local _, elapsed = GetWorldElapsedTime(id)
        if elapsed and elapsed >= 0 then return elapsed end
    end
    return nil
end

function PvE:UpdateMPlus()
    local f = self.mplusFrame
    if f and f._testMode then return end
    local wanted = self.active and self:GetSetting("mplus")
    local mapID = wanted and C_ChallengeMode and C_ChallengeMode.GetActiveChallengeMapID
        and C_ChallengeMode.GetActiveChallengeMapID()
    if not mapID then
        if f then f:Hide() end
        return
    end
    f = self:BuildMPlus()

    local name, _, timeLimit = C_ChallengeMode.GetMapUIInfo(mapID)
    local level, affixes = C_ChallengeMode.GetActiveKeystoneInfo()
    local title = ("|cffffcc00+%d|r %s"):format(level or 0, name or "")
    if C_MythicPlus and C_MythicPlus.GetSeasonBestAffixScoreInfoForMap then
        local _, bestScore = C_MythicPlus.GetSeasonBestAffixScoreInfoForMap(mapID)
        if bestScore and bestScore > 0 then
            title = title .. ("  |cff8a8f99(%d)|r"):format(bestScore)
        end
    end
    f.title:SetText(title)

    for i = 1, 4 do
        local id = affixes and affixes[i]
        local slot = f.affixes[i]
        if id then
            local _, _, fileID = C_ChallengeMode.GetAffixInfo(id)
            slot.icon:SetTexture(fileID)
            slot.frame.affixID = id
            slot.frame:Show()
        else
            slot.frame:Hide()
        end
    end

    -- timer bar: shows what is left of the limit
    local elapsed = self:GetMPlusTimer() or 0
    timeLimit = timeLimit or 1
    f.timerBar._limit = timeLimit
    local frac = math.min(1, elapsed / timeLimit)
    f.timerBar:SetValue(1 - frac)
    local pace, pr, pg, pb
    if frac < 0.8 then
        f.timerBar:SetStatusBarColor(0.2, 0.8, 0.3)
        pace, pr, pg, pb = "+3 Pace", 0.3, 0.9, 0.4
    elseif frac < 1 then
        f.timerBar:SetStatusBarColor(0.9, 0.75, 0.2)
        pace, pr, pg, pb = "+2 Pace", 0.95, 0.8, 0.25
    else
        f.timerBar:SetStatusBarColor(0.85, 0.2, 0.2)
        pace, pr, pg, pb = JugoUI.T("über Zeit"), 0.95, 0.35, 0.35
    end
    f.timerText:SetText(("%s / %s"):format(FmtTime(timeLimit - elapsed), FmtTime(timeLimit)))
    f.paceText:SetText(pace)
    f.paceText:SetTextColor(pr, pg, pb)
    f.tick:ClearAllPoints()
    f.tick:SetPoint("LEFT", f.timerBar, "LEFT", f.timerBar:GetWidth() * f.tick._frac, 0)

    -- scenario criteria: enemy forces (weighted) and boss kills (the rest)
    local pct, done, mobCur, mobMax
    local bossTotal, bossDone = 0, 0
    local numCriteria = select(3, C_Scenario.GetStepInfo()) or 0
    for i = 1, numCriteria do
        local info = C_ScenarioInfo.GetCriteriaInfo(i)
        if info then
            if info.isWeightedProgress then
                if info.totalQuantity and info.totalQuantity > 0 then
                    pct = info.quantity or 0
                    if info.quantityString then
                        local num = tonumber((info.quantityString:gsub("[^%d%.]", "")))
                        if num then pct = num end
                    end
                    mobCur, mobMax = info.quantity, info.totalQuantity
                end
                done = info.completed
            else
                bossTotal = bossTotal + 1
                if info.completed then bossDone = bossDone + 1 end
            end
        end
    end

    if pct then
        pct = math.min(100, pct)
        f.forcesBar:SetValue(done and 100 or pct)
        if done then
            f.forcesText:SetText(JugoUI.T("Trash: 100%"))
        elseif mobCur and mobMax and mobMax > 1 then
            f.forcesText:SetText(("Trash: %.0f%%  (%d/%d)"):format(pct, mobCur, mobMax))
        else
            f.forcesText:SetText(("Trash: %.0f%%"):format(pct))
        end
        f.forcesBar:Show()
    else
        f.forcesBar:Hide()
    end

    if bossTotal > 0 then
        local color = (bossDone >= bossTotal) and "|cff40ff40" or "|cffe8eaf0"
        f.bossText:SetText((JugoUI.T("Bosse: %s%d/%d|r")):format(color, bossDone, bossTotal))
    else
        f.bossText:SetText("")
    end

    local count, timeLost = 0, 0
    if C_ChallengeMode.GetDeathCount then count, timeLost = C_ChallengeMode.GetDeathCount() end
    if count and count > 0 then
        f.deaths:SetText((JugoUI.T("Tode: %d  (+%ds)")):format(count, timeLost or 0))
    else
        f.deaths:SetText(JugoUI.T("Tode: 0"))
    end
    f:Show()
end

-- Eight seconds of sample data (config button / /jugomplus).
function PvE:TestMPlus()
    local f = self:BuildMPlus()
    f._testMode = true
    f.title:SetText(JugoUI.T("|cffffcc00+18|r Test-Dungeon"))
    for i = 1, 4 do
        local slot = f.affixes[i]
        if i <= 3 then
            slot.icon:SetTexture(132222)
            slot.frame.affixID = ({ 9, 10, 8 })[i]
            slot.frame:Show()
        else
            slot.frame:Hide()
        end
    end
    f.timerBar:SetValue(0.45)
    f.timerBar:SetStatusBarColor(0.2, 0.8, 0.3)
    f.timerBar._limit = 1800
    f.timerText:SetText("16:30 / 30:00")
    f.forcesBar:Show()
    f.forcesBar:SetValue(73)
    f.forcesText:SetText("Trash: 73%  (245/336)")
    f.bossText:SetText(JugoUI.T("Bosse: |cffe8eaf02/4|r"))
    f.paceText:SetText("+3 Pace")
    f.paceText:SetTextColor(0.3, 0.9, 0.4)
    f.deaths:SetText(JugoUI.T("Tode: 2  (+10s)"))
    f:Show()

    f.testToken = (f.testToken or 0) + 1
    local token = f.testToken
    C_Timer.After(8, function()
        if f.testToken ~= token then return end
        f._testMode = nil
        PvE:UpdateMPlus()
    end)
end

-- ===========================================================================
-- Pull timer (/pull N): native group countdown + a styled local overlay
-- ===========================================================================
function PvE:BuildPull()
    if self.pullFrame then return self.pullFrame end
    local TEX = Tex()
    local f = CreateFrame("Frame", "JugoUI_PullTimer", UIParent)
    f:SetSize(220, 220)
    f:SetPoint("CENTER", 0, 120)
    f:SetFrameStrata("HIGH")

    local glow = f:CreateTexture(nil, "BACKGROUND")
    glow:SetSize(220, 220)
    glow:SetPoint("CENTER", 0, 14)
    glow:SetTexture(TEX.hqGlow or TEX.glow or WHITE)
    glow:SetVertexColor(Theme())
    glow:SetAlpha(0.18)
    f.glow = glow

    f.num = NewFS(f, 96, "THICKOUTLINE")
    f.num:SetPoint("CENTER", 0, 14)
    f.label = NewFS(f, 18, "THICKOUTLINE")
    f.label:SetPoint("TOP", f.num, "BOTTOM", 0, 0)
    f.label:SetText("PULL")
    f.label:SetTextColor(Theme())
    f:Hide()
    self.pullFrame = f
    return f
end

function PvE:HidePull()
    local f = self.pullFrame
    if not f then return end
    f:SetScript("OnUpdate", nil)
    f:Hide()
end

function PvE:ShowPullCountdown(seconds)
    if not self.active or not self:GetSetting("pull") then return end
    local f = self:BuildPull()
    local endTime = GetTime() + seconds
    f:Show()
    f:SetScript("OnUpdate", function(frame)
        local left = endTime - GetTime()
        if left <= 0 then
            PvE:HidePull()
            return
        end
        local r, g, b = Theme()
        if left <= 3 then r, g, b = 0.95, 0.25, 0.25 end
        frame.num:SetTextColor(r, g, b)
        frame.num:SetText(tostring(math.ceil(left)))
        frame.num:SetScale(1 + (math.ceil(left) - left) * 0.4)
    end)
end

-- /pull N: broadcast the native countdown to the group, show ours locally.
function PvE:StartPull(seconds)
    seconds = tonumber(seconds) or 8
    if seconds <= 0 then
        if C_PartyInfo and C_PartyInfo.DoCountdown then C_PartyInfo.DoCountdown(0) end
        self:HidePull()
        return
    end
    seconds = math.min(60, math.max(3, seconds))
    if IsInGroup() and C_PartyInfo and C_PartyInfo.DoCountdown then
        C_PartyInfo.DoCountdown(seconds)
    end
    self:ShowPullCountdown(seconds)
end

local function StartTimerType()
    return Enum and Enum.StartTimerType and Enum.StartTimerType.PlayerCountdown or 3
end

function PvE:OnStartTimer(_, timerType, timeRemaining, totalTime)
    if timerType == StartTimerType() and (timeRemaining or totalTime) then
        self:ShowPullCountdown(timeRemaining or totalTime)
    end
end

function PvE:OnStopTimer(_, timerType)
    if timerType == nil or timerType == StartTimerType() then self:HidePull() end
end

-- ===========================================================================
-- Raid tools: ready check, role poll, convert, world markers
-- ===========================================================================
-- Holds secure buttons (world markers run /wm in combat): built, and shown or
-- hidden, outside combat only.
function PvE:BuildRaidTools()
    if self.raidFrame then return self.raidFrame end
    local f = MakePanel("JugoUI_RaidTools", 250, 150)
    self:MakeMovable(f, "raidtools")
    self:RestorePosition(f, "raidtools", "LEFT", 40, 0)
    f.title = PanelTitle(f, "Raid-Werkzeuge")

    local function ActionButton(label, x, y, w, onClick)
        local b = CreateFrame("Button", nil, f, "BackdropTemplate")
        b:SetSize(w, 22)
        b:SetPoint("TOPLEFT", x, y)
        StyleButton(b, label)
        b:SetScript("OnClick", onClick)
        return b
    end
    local function CanLead() return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player") end

    ActionButton(JugoUI.T("Bereit-Prüfung"), 10, -30, 112, function()
        if CanLead() then DoReadyCheck() else Util.Print(JugoUI.T("Nur Anführer/Assist.")) end
    end)
    ActionButton(JugoUI.T("Rollen-Abfrage"), 128, -30, 112, function()
        if CanLead() then InitiateRolePoll() else Util.Print(JugoUI.T("Nur Anführer/Assist.")) end
    end)
    ActionButton(JugoUI.T("In Schlachtzug umwandeln"), 10, -56, 230, function()
        if UnitIsGroupLeader("player") and not InCombatLockdown() then
            if C_PartyInfo and C_PartyInfo.ConvertToRaid then C_PartyInfo.ConvertToRaid() end
        else
            Util.Print(JugoUI.T("Nur Anführer (außerhalb des Kampfes)."))
        end
    end)

    local colors = {
        { 1, 0.92, 0 }, { 0.98, 0.57, 0 }, { 0.83, 0.22, 0.9 }, { 0.04, 0.95, 0 },
        { 0.7, 0.82, 0.875 }, { 0, 0.71, 1 }, { 1, 0.24, 0.17 }, { 0.98, 0.98, 0.98 },
    }
    local label = NewFS(f, 10, "")
    label:SetPoint("TOPLEFT", 10, -84)
    label:SetText(JugoUI.T("|cffb3b3bcWelt-Marker|r"))
    for i = 1, 8 do
        local b = CreateFrame("Button", nil, f, "SecureActionButtonTemplate,BackdropTemplate")
        b:SetSize(22, 22)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * 25, -98)
        b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
        local c = colors[i]
        b:SetBackdropColor(c[1], c[2], c[3], 0.85)
        b:SetBackdropBorderColor(0, 0, 0, 0.9)
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:SetAttribute("type", "macro")
        b:SetAttribute("macrotext", "/wm " .. i)
        local n = NewFS(b, 11, "OUTLINE")
        n:SetPoint("CENTER")
        n:SetText(i)
        n:SetTextColor(0, 0, 0, 0.85)
    end
    local clear = CreateFrame("Button", nil, f, "SecureActionButtonTemplate,BackdropTemplate")
    clear:SetSize(22, 22)
    clear:SetPoint("TOPLEFT", 10 + 8 * 25, -98)
    StyleButton(clear, "X")
    clear:SetAttribute("type", "macro")
    clear:SetAttribute("macrotext", "/cwm")

    f.hint = NewFS(f, 9, "")
    f.hint:SetPoint("BOTTOMRIGHT", -10, 6)
    f.hint:SetText(JugoUI.T("|cff666666Shift+Ziehen|r"))

    self.raidFrame = f
    return f
end

function PvE:UpdateRaidTools()
    local want = self.active and self:GetSetting("raidTools") and IsInGroup() and true or false
    if not want and not self.raidFrame then return end
    Util.AfterCombat("PvE.raidtools", function()
        local show = PvE.active and PvE:GetSetting("raidTools") and IsInGroup() and true or false
        if show then PvE:BuildRaidTools() end
        if PvE.raidFrame then PvE.raidFrame:SetShown(show) end
    end)
end

-- ===========================================================================
-- Weekly vault preview (on demand: /jugovault or the config button)
-- ===========================================================================
function PvE:BuildVault()
    if self.vaultFrame then return self.vaultFrame end
    local f = MakePanel("JugoUI_Vault", 280, 150)
    self:MakeMovable(f, "vault")
    self:RestorePosition(f, "vault", "CENTER", 0, 0)
    f:EnableMouse(true)
    f.title = PanelTitle(f, JugoUI.T("Große Truhe – Wochenbelohnung"))

    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScale(0.8)

    f.lines = {}
    self.vaultFrame = f
    return f
end

-- The category numbers differ per patch: always resolve them from the enum.
local function VaultTypes()
    local E = Enum and Enum.WeeklyRewardChestThresholdType
    if not E then return {} end
    return {
        { E.Raid, JugoUI.T("Schlachtzug") }, { E.Activities, JugoUI.T("Mythisch+") },
        { E.World, JugoUI.T("Welt") }, { E.RankedPvP, "PvP" },
    }
end

function PvE:UpdateVault()
    local f = self.vaultFrame
    if not f then return end
    for _, l in ipairs(f.lines) do l:Hide() end

    local activities = C_WeeklyRewards and C_WeeklyRewards.GetActivities and C_WeeklyRewards.GetActivities() or {}
    local byType = {}
    for _, a in ipairs(activities) do
        if a.type ~= nil then
            byType[a.type] = byType[a.type] or {}
            table.insert(byType[a.type], a)
        end
    end

    local y, shown = -34, 0
    for _, entry in ipairs(VaultTypes()) do
        local list = byType[entry[1]]
        if list then
            table.sort(list, function(a, b) return (a.index or 0) < (b.index or 0) end)
            shown = shown + 1
            local line = f.lines[shown]
            if not line then
                line = NewFS(f, 12, "")
                f.lines[shown] = line
            end
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", 12, y)
            local parts = {}
            for _, a in ipairs(list) do
                local progress = a.progress or 0
                local got = progress > 0 and progress >= (a.threshold or 0)
                parts[#parts + 1] = ("%s%d/%d|r"):format(got and "|cff40ff40" or "|cff888888", progress, a.threshold or 0)
            end
            local r, g, b = Theme()
            line:SetText(("|cff%02x%02x%02x%s:|r  %s"):format(
                math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), entry[2], table.concat(parts, "   ")))
            line:Show()
            y = y - 22
        end
    end

    if shown == 0 then
        local line = f.lines[1] or NewFS(f, 12, "")
        f.lines[1] = line
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", 12, -40)
        line:SetText(JugoUI.T("|cff999999Diese Woche noch keine Fortschritte.|r"))
        line:Show()
    end
    f:SetHeight(34 + math.max(1, shown) * 22 + 16)
end

function PvE:ToggleVault()
    local f = self:BuildVault()
    if f:IsShown() then
        f:Hide()
    elseif C_WeeklyRewards and C_WeeklyRewards.GetActivities then
        self:UpdateVault()
        f:Show()
    else
        Util.Print(JugoUI.T("Vault-Daten nicht verfügbar."))
    end
end

-- ===========================================================================
-- Raid cooldowns: battle rez + Bloodlust (no combat log)
-- ===========================================================================
local function PlayerAura(id)
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        return C_UnitAuras.GetPlayerAuraBySpellID(id)
    end
    return nil
end

function PvE:BuildBattleRez()
    if self.brezFrame then return self.brezFrame end
    local f = MakePanel("JugoUI_RaidCDs", 156, 52)
    self:MakeMovable(f, "brez")
    self:RestorePosition(f, "brez", "TOP", 0, -250)

    f.rezIcon = f:CreateTexture(nil, "ARTWORK")
    f.rezIcon:SetSize(18, 18)
    f.rezIcon:SetPoint("TOPLEFT", 8, -7)
    f.rezIcon:SetTexture(136080)
    f.rezIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.rezText = NewFS(f, 12, "OUTLINE")
    f.rezText:SetPoint("LEFT", f.rezIcon, "RIGHT", 6, 0)

    f.lustIcon = f:CreateTexture(nil, "ARTWORK")
    f.lustIcon:SetSize(18, 18)
    f.lustIcon:SetPoint("TOPLEFT", 8, -28)
    f.lustIcon:SetTexture(136012)
    f.lustIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.lustText = NewFS(f, 12, "OUTLINE")
    f.lustText:SetPoint("LEFT", f.lustIcon, "RIGHT", 6, 0)

    self.brezFrame = f
    return f
end

function PvE:GetRezSpell()
    local known = IsPlayerSpell or IsSpellKnown
    if not known then return nil end
    for _, id in ipairs(REZ_SPELLS) do
        if known(id) then return id end
    end
    return nil
end

function PvE:UpdateBattleRez()
    local _, instanceType = IsInInstance()
    local relevant = (instanceType == "party" or instanceType == "raid") and IsInGroup()
    if not (self.active and self:GetSetting("battleRez") and relevant) then
        if self.brezFrame then self.brezFrame:Hide() end
        return
    end
    local f = self:BuildBattleRez()

    -- battle rez (only when the player has a rez spell); charge data may be secret
    local spellID = self:GetRezSpell()
    local charges = spellID and C_Spell and C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(spellID)
    local current = charges and Util.Plain(charges.currentCharges)
    if charges and current then
        f.rezIcon:Show()
        if current > 0 then
            f.rezText:SetTextColor(0.5, 0.95, 0.5)
            f.rezText:SetText((JugoUI.T("Battle-Rez: %d")):format(current))
        else
            local start, duration = Util.Plain(charges.cooldownStartTime), Util.Plain(charges.cooldownDuration)
            f.rezText:SetTextColor(0.9, 0.4, 0.4)
            if start and duration then
                f.rezText:SetText((JugoUI.T("Rez in %s")):format(FmtTime(start + duration - GetTime())))
            else
                f.rezText:SetText(JugoUI.T("Rez lädt"))
            end
        end
    else
        f.rezIcon:Hide()
        f.rezText:SetText("")
    end

    local lust
    for _, id in ipairs(LUST_BUFFS) do
        lust = PlayerAura(id)
        if lust then break end
    end
    local sated = false
    if not lust then
        for _, id in ipairs(SATED_DEBUFFS) do
            if PlayerAura(id) then sated = true break end
        end
    end
    if lust then
        local expiry = Util.Plain(lust.expirationTime)
        local left = expiry and (expiry - GetTime()) or 0
        f.lustText:SetTextColor(0.4, 0.8, 1)
        f.lustText:SetText(left > 0 and (JugoUI.T("Lust aktiv (%ds)")):format(math.ceil(left)) or JugoUI.T("Lust aktiv"))
    elseif sated then
        f.lustText:SetTextColor(0.9, 0.4, 0.4)
        f.lustText:SetText(JugoUI.T("Lust verbraucht"))
    else
        f.lustText:SetTextColor(0.7, 0.72, 0.78)
        f.lustText:SetText(JugoUI.T("Lust bereit"))
    end
    f:Show()
end

-- ===========================================================================
-- Combat / encounter timer
-- ===========================================================================
function PvE:BuildCombatTimer()
    if self.ctFrame then return self.ctFrame end
    local f = MakePanel("JugoUI_CombatTimer", 116, 30)
    self:MakeMovable(f, "combattimer")
    self:RestorePosition(f, "combattimer", "TOP", 0, -300)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(16, 16)
    f.icon:SetPoint("LEFT", 8, 0)
    f.icon:SetTexture(237538)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.text = NewFS(f, 15, "OUTLINE")
    f.text:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
    f.text:SetText("0:00")
    self.ctFrame = f
    return f
end

function PvE:StartCombatTimer()
    if not (self.active and self:GetSetting("combatTimer")) then return end
    local f = self:BuildCombatTimer()
    self.combatStart = GetTime()
    self.combatRunning = true
    self.ctToken = (self.ctToken or 0) + 1
    f.text:SetText("0:00")
    f:Show()
    self:EnsureTicker()
end

function PvE:StopCombatTimer()
    self.combatRunning = false
    local f = self.ctFrame
    if not (f and f:IsShown()) then return end
    -- the final time stays up for a moment
    self.ctToken = (self.ctToken or 0) + 1
    local token = self.ctToken
    C_Timer.After(4, function()
        if PvE.ctToken == token and not PvE.combatRunning then f:Hide() end
    end)
end

function PvE:UpdateCombatTimer()
    local f = self.ctFrame
    if not (f and f:IsShown()) then return end
    f.text:SetText(FmtTime(self.combatStart and (GetTime() - self.combatStart) or 0))
end

-- ===========================================================================
-- Live ticker: alive only while something on screen needs it
-- ===========================================================================
function PvE:TickerNeeded()
    local mplus = self.mplusFrame and self.mplusFrame:IsShown() and not self.mplusFrame._testMode
    local brez = self.brezFrame and self.brezFrame:IsShown()
    return mplus or brez or self.combatRunning
end

function PvE:EnsureTicker()
    if self.ticker then return end
    self.ticker = C_Timer.NewTicker(0.5, function()
        if not PvE.active then
            PvE:StopTicker()
            return
        end
        if PvE.mplusFrame and PvE.mplusFrame:IsShown() then PvE:UpdateMPlus() end
        if PvE.brezFrame and PvE.brezFrame:IsShown() then PvE:UpdateBattleRez() end
        if PvE.combatRunning then PvE:UpdateCombatTimer() end
        if not PvE:TickerNeeded() then PvE:StopTicker() end
    end)
end

function PvE:StopTicker()
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
end

-- ===========================================================================
-- lifecycle
-- ===========================================================================
function PvE:Refresh()
    if not self.active then return end
    self:UpdateMPlus()
    self:UpdateRaidTools()
    self:UpdateBattleRez()
    if self:TickerNeeded() then self:EnsureTicker() end
end

function PvE:OnEvent()
    self:Refresh()
end

function PvE:OnWeeklyRewards()
    if self.vaultFrame and self.vaultFrame:IsShown() then self:UpdateVault() end
end

function PvE:OnEncounterStart()
    self:StartCombatTimer()          -- restarts at the boss pull
end

function PvE:OnEncounterEnd()
    self:StopCombatTimer()
end

-- The Core reports combat for enabled modules.
function PvE:OnCombatStart()
    self:StartCombatTimer()
end

function PvE:OnCombatEnd()
    self:StopCombatTimer()
    self:UpdateRaidTools()           -- whatever had to wait for the end of combat
end

function PvE:OnEnable()
    self.enabled = true
    self.active = true

    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED",
        "CHALLENGE_MODE_RESET", "SCENARIO_CRITERIA_UPDATE", "SCENARIO_UPDATE",
        "CHALLENGE_MODE_DEATH_COUNT_UPDATED", "GROUP_ROSTER_UPDATE" }) do
        self:RegisterEventSafe(event, "OnEvent")
    end
    self:RegisterEventSafe("WEEKLY_REWARDS_UPDATE", "OnWeeklyRewards")
    self:RegisterEventSafe("START_TIMER", "OnStartTimer")
    self:RegisterEventSafe("STOP_TIMER_OF_TYPE", "OnStopTimer")
    self:RegisterEvent("ENCOUNTER_START", "OnEncounterStart")
    self:RegisterEvent("ENCOUNTER_END", "OnEncounterEnd")

    -- the player's own casts and auras: rez charges and Bloodlust
    self.playerFrame = self.playerFrame or CreateFrame("Frame")
    self.playerFrame:UnregisterAllEvents()
    for _, event in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_AURA" }) do
        pcall(self.playerFrame.RegisterUnitEvent, self.playerFrame, event, "player")
    end
    self.playerFrame:SetScript("OnEvent", function()
        if PvE.active and PvE.brezFrame and PvE.brezFrame:IsShown() then PvE:UpdateBattleRez() end
    end)

    self:Refresh()
end

function PvE:OnDisable()
    self.enabled = false
    self.active = false
    self.combatRunning = false
    self:StopTicker()
    if self.playerFrame then self.playerFrame:UnregisterAllEvents() end
    self:HidePull()
    for _, frame in ipairs({ self.mplusFrame, self.brezFrame, self.ctFrame }) do
        if frame then frame:Hide() end
    end
    self:UpdateRaidTools()           -- hides it (after combat if need be)
    if self.vaultFrame then self.vaultFrame:Hide() end
end

-- Config callback.
function PvE:ApplySettings()
    if not self:Sync() or not self.active then return end
    if not self:GetSetting("combatTimer") and self.ctFrame then self.ctFrame:Hide() end
    if not self:GetSetting("pull") then self:HidePull() end
    self:Refresh()
    if self.vaultFrame and self.vaultFrame:IsShown() then self:UpdateVault() end
end

function PvE:OnUpdate()
    self:ApplySettings()
end

-- Slash commands exist from load on, independent of the module's state: /pull
-- always broadcasts the native countdown (the overlay needs the module).
SLASH_JUGOPULL1 = "/pull"
SLASH_JUGOPULL2 = "/jugopull"
SlashCmdList["JUGOPULL"] = function(msg) PvE:StartPull(msg) end
SLASH_JUGOVAULT1 = "/jugovault"
SlashCmdList["JUGOVAULT"] = function() PvE:ToggleVault() end
SLASH_JUGOMPLUS1 = "/jugomplus"
SlashCmdList["JUGOMPLUS"] = function() PvE:TestMPlus() end
