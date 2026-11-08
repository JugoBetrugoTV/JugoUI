-- JugoUI PvE Module
-- Mythic+ dashboard, pull timer, raid tools, weekly vault preview and a
-- battle-rez readiness tracker. All built on taint-safe public APIs
-- (C_ChallengeMode / C_ScenarioInfo / C_PartyInfo / C_WeeklyRewards / C_Spell) --
-- no combat log, no secure hooks on Blizzard internals.

local ADDON_NAME, JugoUI = ...
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras
local Util = JugoUI.Util

local PvE = JugoUI.Core:CreateModule("PvE")
JugoUI.PvE = PvE
JugoUI.Core:RegisterModule("PvE", PvE)

local FONT = "Fonts\\FRIZQT__.TTF"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local defaults = {
    enabled      = true,
    mplus        = true,   -- Mythic+ dashboard
    pull         = true,   -- /pull countdown overlay
    raidTools    = true,   -- ready check / role poll / markers panel
    vault        = true,   -- weekly vault preview (on demand)
    battleRez    = true,   -- raid CDs widget (battle-rez + bloodlust)
    combatTimer  = true,   -- combat / encounter duration timer
}

-- ===========================================================================
-- Helpers
-- ===========================================================================
-- Make sure self.db exists even when the module is disabled (the config test
-- buttons can call into us before OnInitialize ever ran).
function PvE:EnsureDB()
    if self.db then return end
    JugoUI.db.profile.pve = JugoUI.db.profile.pve or {}
    self.db = JugoUI.db.profile.pve
    for k, v in pairs(defaults) do
        if self.db[k] == nil then self.db[k] = v end
    end
end

local function Theme()
    return Util.GetThemeColor()
end

local TEX = JugoUI.Media and JugoUI.Media.textures or {}

-- "JugoUI Signature" card: soft drop shadow for depth, glossy gradient body,
-- crisp 1px border, theme-colored top accent that fades to the right, and a
-- faint top gloss highlight. Matches the unit-frame look so PvE feels premium.
local function MakePanel(name, w, h)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(w, h)
    f:SetFrameStrata("MEDIUM")

    -- soft drop shadow behind everything
    local shadow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    shadow:SetPoint("TOPLEFT", -8, 8)
    shadow:SetPoint("BOTTOMRIGHT", 8, -8)
    shadow:SetTexture(TEX.hqShadow or TEX.glow or WHITE)
    shadow:SetVertexColor(0, 0, 0, 0.55)
    f.shadow = shadow

    -- glossy gradient body + crisp border
    f:SetBackdrop({ bgFile = TEX.hqPanelBG or WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(0.05, 0.055, 0.065, 0.97)
    f:SetBackdropBorderColor(0, 0, 0, 0.9)

    local tr, tg, tb = Theme()

    -- top accent line, fading toward the right
    local accent = f:CreateTexture(nil, "ARTWORK", nil, 4)
    accent:SetPoint("TOPLEFT", 1, -1); accent:SetPoint("TOPRIGHT", -1, -1); accent:SetHeight(3)
    accent:SetTexture(WHITE)
    if Util.SetGradient then
        Util.SetGradient(accent, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.10)
    else
        accent:SetColorTexture(tr, tg, tb, 0.9)
    end
    f.accent = accent

    -- faint glass highlight along the very top
    local gloss = f:CreateTexture(nil, "ARTWORK", nil, 2)
    gloss:SetPoint("TOPLEFT", 1, -4); gloss:SetPoint("TOPRIGHT", -1, -4)
    gloss:SetHeight(math.floor(h * 0.45))
    gloss:SetTexture(TEX.hqGlow or WHITE)
    gloss:SetVertexColor(1, 1, 1, 0.05)

    f:Hide()
    return f
end

local function NewFS(parent, size, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size, flags or "")
    return fs
end

-- Panel title with a theme dot + a hairline divider underneath. Returns the FS.
local function PanelTitle(f, text)
    local tr, tg, tb = Theme()
    local dot = f:CreateTexture(nil, "OVERLAY")
    dot:SetSize(4, 12); dot:SetPoint("TOPLEFT", 10, -9)
    dot:SetColorTexture(tr, tg, tb, 1)
    local fs = NewFS(f, 13, "OUTLINE")
    fs:SetPoint("LEFT", dot, "RIGHT", 6, 0)
    fs:SetText(text)
    local div = f:CreateTexture(nil, "ARTWORK")
    div:SetPoint("TOPLEFT", 10, -26); div:SetPoint("TOPRIGHT", -10, -26); div:SetHeight(1)
    div:SetColorTexture(1, 1, 1, 0.08)
    f.titleFS = fs
    return fs
end

-- Glossy status bar with border + dark backdrop.
local function StyleBar(bar)
    bar:SetStatusBarTexture(TEX.hqHealthBar or TEX.statusbar or WHITE)
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetPoint("TOPLEFT", -1, 1); bg:SetPoint("BOTTOMRIGHT", 1, -1)
    bg:SetColorTexture(0, 0, 0, 0.55)
    local sheen = bar:CreateTexture(nil, "OVERLAY")
    sheen:SetPoint("TOPLEFT", 0, 0); sheen:SetPoint("TOPRIGHT", 0, 0)
    sheen:SetHeight(2); sheen:SetTexture(WHITE); sheen:SetVertexColor(1, 1, 1, 0.10)
    return bar
end

-- Shift+drag move with saved position.
local function MakeMovable(frame, key)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)
    frame:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        PvE.db.positions = PvE.db.positions or {}
        PvE.db.positions[key] = { p, rp, x, y }
    end)
end

local function RestorePos(frame, key, defPoint, defX, defY)
    local pos = PvE.db.positions and PvE.db.positions[key]
    frame:ClearAllPoints()
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[3], pos[4])
    else
        frame:SetPoint(defPoint, UIParent, defPoint, defX, defY)
    end
end

-- ===========================================================================
-- Mythic+ Dashboard
-- ===========================================================================
function PvE:BuildMPlus()
    self:EnsureDB()
    if self.mplusFrame then return end
    local f = MakePanel("JugoUI_MPlusDash", 268, 150)
    MakeMovable(f, "mplus")
    RestorePos(f, "mplus", "TOP", 0, -120)

    f.title = PanelTitle(f, "Mythic+")

    -- Affix icon row (max 4), top-right next to the title -- each a hover slot
    -- so we can show the affix name/description in a tooltip.
    f.affixes = {}
    for i = 1, 4 do
        local slot = CreateFrame("Frame", nil, f)
        slot:SetSize(20, 20)
        slot:SetPoint("TOPRIGHT", -10 - (i - 1) * 22, -6)
        slot:EnableMouse(true)
        local bg = slot:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.6)
        local icon = slot:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("CENTER"); icon:SetSize(17, 17)
        icon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
        slot:SetScript("OnEnter", function(s)
            if not s.affixID then return end
            local an, ad = C_ChallengeMode.GetAffixInfo(s.affixID)
            GameTooltip:SetOwner(s, "ANCHOR_BOTTOMLEFT")
            GameTooltip:AddLine(an or "", 1, 0.82, 0)
            if ad then GameTooltip:AddLine(ad, 0.9, 0.9, 0.9, true) end
            GameTooltip:Show()
        end)
        slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
        slot:Hide()
        f.affixes[i] = { frame = slot, icon = icon }
    end

    -- Timer bar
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
        GameTooltip:AddLine("Zielzeiten", 1, 0.82, 0)
        GameTooltip:AddDoubleLine("+2 (im Zeitlimit)", FmtTime(s._limit), 0.8, 0.8, 0.8, 0.9, 0.9, 0.2)
        GameTooltip:AddDoubleLine("+3 (Bestzeit)", FmtTime(s._limit * 0.8), 0.8, 0.8, 0.8, 0.2, 0.9, 0.3)
        GameTooltip:Show()
    end)
    timer:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.timerBar = timer
    f.timerText = NewFS(timer, 11, "OUTLINE")
    f.timerText:SetPoint("CENTER")
    -- +2 / +3 threshold tick
    local tick = timer:CreateTexture(nil, "OVERLAY")
    tick:SetColorTexture(1, 1, 1, 0.55)
    tick:SetSize(1, 18)
    tick:SetPoint("LEFT", timer, "LEFT", 0, 0)
    tick._frac = 0.8
    f._tick = tick

    -- Enemy forces bar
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

    -- Info row: boss progress (left) + pace forecast (right)
    f.bossText = NewFS(f, 11, "OUTLINE")
    f.bossText:SetPoint("TOPLEFT", 11, -82)
    f.bossText:SetTextColor(0.85, 0.87, 0.95)
    f.paceText = NewFS(f, 11, "OUTLINE")
    f.paceText:SetPoint("TOPRIGHT", -11, -82)

    -- Deaths line
    f.deaths = NewFS(f, 11, "OUTLINE")
    f.deaths:SetPoint("BOTTOMLEFT", 11, 9)
    f.deaths:SetTextColor(0.95, 0.5, 0.5)

    f.hint = NewFS(f, 9, "")
    f.hint:SetPoint("BOTTOMRIGHT", -10, 9)
    f.hint:SetText("|cff555555Shift+Ziehen|r")

    self.mplusFrame = f
end

local function FmtTime(s)
    s = math.max(0, math.floor(s or 0))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

function PvE:GetMPlusTimer()
    -- Returns elapsed seconds for the active challenge timer, or nil.
    local timers = GetWorldElapsedTimers and GetWorldElapsedTimers() or nil
    if not timers then return nil end
    for _, id in ipairs(timers) do
        local _, elapsed = GetWorldElapsedTime(id)
        if elapsed and elapsed >= 0 then
            return elapsed
        end
    end
    return nil
end

function PvE:UpdateMPlus()
    local f = self.mplusFrame
    if not f then return end
    local mapID = C_ChallengeMode and C_ChallengeMode.GetActiveChallengeMapID and C_ChallengeMode.GetActiveChallengeMapID()
    if not mapID then
        if not f._testMode then f:Hide() end
        return
    end

    local name, _, timeLimit = C_ChallengeMode.GetMapUIInfo(mapID)
    local level = select(1, C_ChallengeMode.GetActiveKeystoneInfo()) or 0
    local titleStr = ("|cffffcc00+%d|r %s"):format(level, name or "")
    if C_MythicPlus and C_MythicPlus.GetSeasonBestAffixScoreInfoForMap then
        local _, bestScore = C_MythicPlus.GetSeasonBestAffixScoreInfoForMap(mapID)
        if bestScore and bestScore > 0 then
            titleStr = titleStr .. ("  |cff8a8f99(%d)|r"):format(bestScore)
        end
    end
    f.title:SetText(titleStr)

    -- Affixes
    local _, affixes = C_ChallengeMode.GetActiveKeystoneInfo()
    for i = 1, 4 do
        local id = affixes and affixes[i]
        local a = f.affixes[i]
        if id then
            local _, _, fileID = C_ChallengeMode.GetAffixInfo(id)
            a.icon:SetTexture(fileID)
            a.frame.affixID = id
            a.frame:Show()
        else
            a.frame:Hide()
        end
    end

    -- Timer bar (counts UP; shows remaining vs limit)
    local elapsed = self:GetMPlusTimer() or 0
    timeLimit = timeLimit or 1
    f.timerBar._limit = timeLimit
    local frac = math.min(1, elapsed / timeLimit)
    f.timerBar:SetValue(1 - frac)
    local paceText, pr, pg, pb
    if frac < 0.8 then
        f.timerBar:SetStatusBarColor(0.2, 0.8, 0.3)   -- +3 pace
        paceText, pr, pg, pb = "+3 Pace", 0.3, 0.9, 0.4
    elseif frac < 1 then
        f.timerBar:SetStatusBarColor(0.9, 0.75, 0.2)  -- +2 pace
        paceText, pr, pg, pb = "+2 Pace", 0.95, 0.8, 0.25
    else
        f.timerBar:SetStatusBarColor(0.85, 0.2, 0.2)  -- over time
        paceText, pr, pg, pb = "über Zeit", 0.95, 0.35, 0.35
    end
    f.timerText:SetText(("%s / %s"):format(FmtTime(timeLimit - elapsed), FmtTime(timeLimit)))
    if f.paceText then
        f.paceText:SetText(paceText)
        f.paceText:SetTextColor(pr, pg, pb)
    end
    if f._tick then
        local w = f.timerBar:GetWidth()
        f._tick:SetPoint("LEFT", f.timerBar, "LEFT", w * f._tick._frac, 0)
    end

    -- Scenario criteria: enemy forces (weighted) + boss kills (the rest)
    local pct, done, mobCur, mobMax = nil, false, nil, nil
    local bossTotal, bossDone = 0, 0
    local numCriteria = select(3, C_Scenario.GetStepInfo()) or 0
    for i = 1, numCriteria do
        local info = C_ScenarioInfo.GetCriteriaInfo(i)
        if info then
            if info.isWeightedProgress then
                if info.totalQuantity and info.totalQuantity > 0 then
                    pct = (info.quantity or 0)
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
        local label
        if done then
            label = "Trash: 100%"
        elseif mobCur and mobMax and mobMax > 1 then
            label = ("Trash: %.0f%%  (%d/%d)"):format(pct, mobCur, mobMax)
        else
            label = ("Trash: %.0f%%"):format(pct)
        end
        f.forcesText:SetText(label)
        f.forcesBar:Show()
    else
        f.forcesBar:Hide()
    end

    -- Boss progress
    if f.bossText then
        if bossTotal > 0 then
            local col = (bossDone >= bossTotal) and "|cff40ff40" or "|cffe8eaf0"
            f.bossText:SetText(("Bosse: %s%d/%d|r"):format(col, bossDone, bossTotal))
        else
            f.bossText:SetText("")
        end
    end

    -- Deaths + time lost
    local count, timeLost = 0, 0
    if C_ChallengeMode.GetDeathCount then
        count, timeLost = C_ChallengeMode.GetDeathCount()
    end
    if count and count > 0 then
        f.deaths:SetText(("Tode: %d  (+%ds)"):format(count, timeLost or 0))
        f.deaths:Show()
    else
        f.deaths:SetText("Tode: 0")
        f.deaths:Show()
    end

    f:Show()
end

function PvE:TestMPlus()
    self:BuildMPlus()
    local f = self.mplusFrame
    f._testMode = true
    f.title:SetText("|cffffcc00+18|r Test-Dungeon")
    local testAffix = { 9, 10, 8 }
    for i = 1, 4 do
        local a = f.affixes[i]
        if i <= 3 then
            a.icon:SetTexture(132222); a.frame.affixID = testAffix[i]; a.frame:Show()
        else
            a.frame:Hide()
        end
    end
    f.timerBar:SetValue(0.45); f.timerBar:SetStatusBarColor(0.2, 0.8, 0.3)
    f.timerBar._limit = 1800
    f.timerText:SetText("16:30 / 30:00")
    f.forcesBar:Show(); f.forcesBar:SetValue(73); f.forcesText:SetText("Trash: 73%  (245/336)")
    if f.bossText then f.bossText:SetText("Bosse: |cffe8eaf02/4|r") end
    if f.paceText then f.paceText:SetText("+3 Pace"); f.paceText:SetTextColor(0.3, 0.9, 0.4) end
    f.deaths:SetText("Tode: 2  (+10s)"); f.deaths:Show()
    f:Show()
    C_Timer.After(8, function() if f then f._testMode = nil; PvE:UpdateMPlus() end end)
end

-- ===========================================================================
-- Pull Timer (/pull N) -- broadcasts native countdown + styled overlay
-- ===========================================================================
function PvE:BuildPull()
    self:EnsureDB()
    if self.pullFrame then return end
    local f = CreateFrame("Frame", "JugoUI_PullTimer", UIParent)
    f:SetSize(220, 220)
    f:SetPoint("CENTER", 0, 120)
    f:SetFrameStrata("HIGH")

    -- soft radial glow behind the number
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
    local tr, tg, tb = Theme()
    f.label:SetTextColor(tr, tg, tb)
    f:Hide()
    self.pullFrame = f
end

function PvE:ShowPullCountdown(seconds)
    self:EnsureDB()
    if not self.db.pull then return end
    self:BuildPull()
    local f = self.pullFrame
    local endTime = GetTime() + seconds
    f:Show()
    f:SetScript("OnUpdate", function(self)
        local left = endTime - GetTime()
        if left <= 0 then
            self:Hide(); self:SetScript("OnUpdate", nil); return
        end
        local tr, tg, tb = Theme()
        if left <= 3 then tr, tg, tb = 0.95, 0.25, 0.25 end
        f.num:SetTextColor(tr, tg, tb)
        f.num:SetText(tostring(math.ceil(left)))
        local scale = 1 + (math.ceil(left) - left) * 0.4
        f.num:SetScale(scale)
    end)
end

function PvE:StartPull(seconds)
    seconds = tonumber(seconds) or 8
    if seconds <= 0 then
        if C_PartyInfo and C_PartyInfo.DoCountdown then C_PartyInfo.DoCountdown(0) end
        if self.pullFrame then self.pullFrame:Hide() end
        return
    end
    seconds = math.min(60, math.max(3, seconds))
    -- Broadcast the native countdown to the group (everyone hears/sees it)...
    if IsInGroup() and C_PartyInfo and C_PartyInfo.DoCountdown then
        C_PartyInfo.DoCountdown(seconds)
    end
    -- ...and show our own styled one locally.
    self:ShowPullCountdown(seconds)
end

-- ===========================================================================
-- Raid Tools (ready check / role poll / convert / world markers)
-- ===========================================================================
local function StyleButton(btn, label)
    btn:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    btn:SetBackdropColor(0.13, 0.14, 0.16, 1)
    btn:SetBackdropBorderColor(0, 0, 0, 0.9)
    local t = NewFS(btn, 11, "")
    t:SetPoint("CENTER"); t:SetText(label); t:SetTextColor(0.9, 0.9, 0.92)
    btn.text = t
    btn:HookScript("OnEnter", function(s)
        local tr, tg, tb = Theme(); s:SetBackdropColor(tr * 0.35, tg * 0.35, tb * 0.35, 1)
    end)
    btn:HookScript("OnLeave", function(s) s:SetBackdropColor(0.13, 0.14, 0.16, 1) end)
end

function PvE:BuildRaidTools()
    self:EnsureDB()
    if self.raidFrame then return end
    local f = MakePanel("JugoUI_RaidTools", 250, 150)
    MakeMovable(f, "raidtools")
    RestorePos(f, "raidtools", "LEFT", 40, 0)

    f.title = PanelTitle(f, "Raid-Werkzeuge")

    -- Action buttons (insecure APIs are callable directly)
    local function ActionBtn(label, x, yy, w, onClick)
        local b = CreateFrame("Button", nil, f, "BackdropTemplate")
        b:SetSize(w, 22); b:SetPoint("TOPLEFT", x, yy)
        StyleButton(b, label)
        b:SetScript("OnClick", onClick)
        return b
    end

    local function canLead() return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player") end

    ActionBtn("Bereit-Prüfung", 10, -30, 112, function()
        if canLead() then DoReadyCheck() else Util.Print("Nur Anführer/Assist.") end
    end)
    ActionBtn("Rollen-Abfrage", 128, -30, 112, function()
        if canLead() then InitiateRolePoll() else Util.Print("Nur Anführer/Assist.") end
    end)
    ActionBtn("In Schlachtzug umwandeln", 10, -56, 230, function()
        if UnitIsGroupLeader("player") and not InCombatLockdown() then
            if C_PartyInfo and C_PartyInfo.ConvertToRaid then C_PartyInfo.ConvertToRaid() end
        else
            Util.Print("Nur Anführer (außerhalb des Kampfes).")
        end
    end)

    -- World markers (secure macro buttons -> /wm work in combat, no taint)
    local markerColors = {
        {1, 0.92, 0}, {0.98, 0.57, 0}, {0.83, 0.22, 0.9}, {0.04, 0.95, 0},
        {0.7, 0.82, 0.875}, {0, 0.71, 1}, {1, 0.24, 0.17}, {0.98, 0.98, 0.98},
    }
    local mLabel = NewFS(f, 10, "")
    mLabel:SetPoint("TOPLEFT", 10, -84)
    mLabel:SetText("|cffb3b3bcWelt-Marker|r")
    for i = 1, 8 do
        local b = CreateFrame("Button", nil, f, "SecureActionButtonTemplate,BackdropTemplate")
        b:SetSize(22, 22)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * 25, -98)
        b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        local c = markerColors[i]
        b:SetBackdropColor(c[1], c[2], c[3], 0.85)
        b:SetBackdropBorderColor(0, 0, 0, 0.9)
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:SetAttribute("type", "macro")
        b:SetAttribute("macrotext", "/wm " .. i)
        local n = NewFS(b, 11, "OUTLINE"); n:SetPoint("CENTER"); n:SetText(i)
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
    f.hint:SetText("|cff666666Shift+Ziehen|r")

    self.raidFrame = f
end

function PvE:UpdateRaidTools()
    if not self.raidFrame then return end
    if self.db.raidTools and IsInGroup() then
        self.raidFrame:Show()
    else
        self.raidFrame:Hide()
    end
end

-- ===========================================================================
-- Weekly Vault preview (on demand: /jugovault or config button)
-- ===========================================================================
function PvE:BuildVault()
    self:EnsureDB()
    if self.vaultFrame then return end
    local f = MakePanel("JugoUI_Vault", 280, 150)
    MakeMovable(f, "vault")
    RestorePos(f, "vault", "CENTER", 0, 0)
    f:EnableMouse(true)

    f.title = PanelTitle(f, "Große Truhe – Wochenbelohnung")

    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScale(0.8)

    f.lines = {}
    self.vaultFrame = f
end

-- Resolve a vault category label from the real enum (values differ per patch,
-- so never hard-code the numbers -> avoids "Schlachtzug" sitting over M+ data).
local function VaultLabel(t)
    local E = Enum.WeeklyRewardChestThresholdType
    if E then
        if t == E.Raid then return "Schlachtzug" end
        if t == E.Activities then return "Mythisch+" end
        if t == E.World then return "Welt" end
        if t == E.RankedPvP then return "PvP" end
    end
    return "Belohnung"
end

-- Stable display order; only categories that actually exist are shown.
local function VaultOrder()
    local E = Enum.WeeklyRewardChestThresholdType
    if not E then return {} end
    return { E.Raid, E.Activities, E.World, E.RankedPvP }
end

function PvE:UpdateVault()
    local f = self.vaultFrame
    if not f then return end
    for _, l in ipairs(f.lines) do l:Hide() end

    local activities = C_WeeklyRewards and C_WeeklyRewards.GetActivities and C_WeeklyRewards.GetActivities() or {}
    -- Group by type, keep up to 3 thresholds each.
    local byType = {}
    for _, a in ipairs(activities) do
        if a.type ~= nil then
            byType[a.type] = byType[a.type] or {}
            table.insert(byType[a.type], a)
        end
    end

    local y = -34
    local idx = 0
    for _, t in ipairs(VaultOrder()) do
        local list = byType[t]
        if list then
            table.sort(list, function(a, b) return (a.index or 0) < (b.index or 0) end)
            idx = idx + 1
            local line = f.lines[idx]
            if not line then
                line = NewFS(f, 12, "")
                line:SetPoint("TOPLEFT", 12, y)
                f.lines[idx] = line
            end
            line:SetPoint("TOPLEFT", 12, y)
            local parts = {}
            for _, a in ipairs(list) do
                local prog = a.progress or 0
                local got = prog > 0 and prog >= (a.threshold or 0)
                local mark = got and "|cff40ff40" or "|cff888888"
                table.insert(parts, ("%s%d/%d|r"):format(mark, prog, a.threshold or 0))
            end
            local tr, tg, tb = Theme()
            line:SetText(("|cff%02x%02x%02x%s:|r  %s"):format(
                math.floor(tr * 255), math.floor(tg * 255), math.floor(tb * 255),
                VaultLabel(t), table.concat(parts, "   ")))
            line:Show()
            y = y - 22
        end
    end

    if idx == 0 then
        local line = f.lines[1] or NewFS(f, 12, "")
        f.lines[1] = line
        line:SetPoint("TOPLEFT", 12, -40)
        line:SetText("|cff999999Diese Woche noch keine Fortschritte.|r")
        line:Show()
    end
    f:SetHeight(34 + math.max(1, idx) * 22 + 16)
end

function PvE:ToggleVault()
    self:BuildVault()
    if self.vaultFrame:IsShown() then
        self.vaultFrame:Hide()
    else
        if C_WeeklyRewards and C_WeeklyRewards.GetActivities then
            self:UpdateVault()
            self.vaultFrame:Show()
        else
            Util.Print("Vault-Daten nicht verfügbar.")
        end
    end
end

-- ===========================================================================
-- Raid cooldowns: battle-rez readiness + Bloodlust state (taint-safe, no CLEU)
-- ===========================================================================
local REZ_SPELLS = { 20484, 61999, 20707, 391054 } -- Rebirth, Raise Ally, Soulstone, Intercession
local LUST_BUFFS = { 2825, 32182, 80353, 264667, 390386, 466904, 146555, 90355 }
local SATED_DEBUFFS = { 57724, 57723, 80354, 95809, 264689, 390435 }

local function PlayerAura(id)
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        return C_UnitAuras.GetPlayerAuraBySpellID(id)
    end
    return nil
end

function PvE:BuildBattleRez()
    self:EnsureDB()
    if self.brezFrame then return end
    local f = MakePanel("JugoUI_RaidCDs", 156, 52)
    MakeMovable(f, "brez")
    RestorePos(f, "brez", "TOP", 0, -250)

    -- Row 1: battle rez
    f.rezIcon = f:CreateTexture(nil, "ARTWORK")
    f.rezIcon:SetSize(18, 18); f.rezIcon:SetPoint("TOPLEFT", 8, -7)
    f.rezIcon:SetTexture(136080)
    f.rezIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.rezText = NewFS(f, 12, "OUTLINE")
    f.rezText:SetPoint("LEFT", f.rezIcon, "RIGHT", 6, 0)

    -- Row 2: bloodlust
    f.lustIcon = f:CreateTexture(nil, "ARTWORK")
    f.lustIcon:SetSize(18, 18); f.lustIcon:SetPoint("TOPLEFT", 8, -28)
    f.lustIcon:SetTexture(136012) -- bloodlust icon
    f.lustIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.lustText = NewFS(f, 12, "OUTLINE")
    f.lustText:SetPoint("LEFT", f.lustIcon, "RIGHT", 6, 0)

    self.brezFrame = f
end

function PvE:GetRezSpell()
    for _, id in ipairs(REZ_SPELLS) do
        if IsSpellKnown(id) then return id end
    end
    return nil
end

function PvE:UpdateBattleRez()
    local f = self.brezFrame
    if not f then return end
    local inInstance, instType = IsInInstance()
    local relevant = inInstance and (instType == "party" or instType == "raid") and IsInGroup()
    if not (self.db.battleRez and relevant) then
        f:Hide(); return
    end

    -- Battle rez (only if the player has a rez spell)
    local spellID = self:GetRezSpell()
    local charges = spellID and C_Spell and C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(spellID)
    if charges then
        local cur = charges.currentCharges or 0
        f.rezIcon:Show()
        if cur > 0 then
            f.rezText:SetTextColor(0.5, 0.95, 0.5)
            f.rezText:SetText(("Battle-Rez: %d"):format(cur))
        else
            local left = (charges.cooldownStartTime or 0) + (charges.cooldownDuration or 0) - GetTime()
            f.rezText:SetTextColor(0.9, 0.4, 0.4)
            f.rezText:SetText(("Rez in %s"):format(FmtTime(left)))
        end
    else
        f.rezIcon:Hide(); f.rezText:SetText("")
    end

    -- Bloodlust state
    local lustAura
    for _, id in ipairs(LUST_BUFFS) do
        local a = PlayerAura(id)
        if a then lustAura = a; break end
    end
    local sated = false
    for _, id in ipairs(SATED_DEBUFFS) do
        if PlayerAura(id) then sated = true; break end
    end
    if lustAura then
        local left = (lustAura.expirationTime or 0) - GetTime()
        f.lustText:SetTextColor(0.4, 0.8, 1)
        f.lustText:SetText(left > 0 and ("Lust aktiv (%ds)"):format(math.ceil(left)) or "Lust aktiv")
    elseif sated then
        f.lustText:SetTextColor(0.9, 0.4, 0.4)
        f.lustText:SetText("Lust verbraucht")
    else
        f.lustText:SetTextColor(0.7, 0.72, 0.78)
        f.lustText:SetText("Lust bereit")
    end

    f:Show()
end

-- ===========================================================================
-- Combat / encounter timer
-- ===========================================================================
function PvE:BuildCombatTimer()
    self:EnsureDB()
    if self.ctFrame then return end
    local f = MakePanel("JugoUI_CombatTimer", 116, 30)
    MakeMovable(f, "combattimer")
    RestorePos(f, "combattimer", "TOP", 0, -300)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(16, 16); f.icon:SetPoint("LEFT", 8, 0)
    f.icon:SetTexture(237538) -- stopwatch-ish
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.text = NewFS(f, 15, "OUTLINE")
    f.text:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
    f.text:SetText("0:00")
    self.ctFrame = f
end

function PvE:StartCombatTimer()
    if not (self.db and self.db.combatTimer and self.db.enabled) then return end
    self:BuildCombatTimer()
    self.combatStart = GetTime()
    self.combatRunning = true
    self.ctFrame:Show()
end

function PvE:StopCombatTimer()
    self.combatRunning = false
    if self.ctFrame and self.ctFrame:IsShown() then
        -- leave the final time up briefly, then fade out
        C_Timer.After(4, function()
            if self.ctFrame and not self.combatRunning then self.ctFrame:Hide() end
        end)
    end
end

function PvE:UpdateCombatTimer()
    local f = self.ctFrame
    if not f or not f:IsShown() then return end
    local elapsed = self.combatStart and (GetTime() - self.combatStart) or 0
    f.text:SetText(FmtTime(elapsed))
end

-- ===========================================================================
-- Lifecycle
-- ===========================================================================
function PvE:ApplyVisibility()
    self:EnsureDB()
    if not self.db.enabled then
        for _, fr in ipairs({ self.mplusFrame, self.raidFrame, self.brezFrame, self.pullFrame, self.vaultFrame }) do
            if fr then fr:Hide() end
        end
        return
    end
    if self.db.mplus then self:BuildMPlus(); self:UpdateMPlus() elseif self.mplusFrame then self.mplusFrame:Hide() end
    if self.db.raidTools then self:BuildRaidTools(); self:UpdateRaidTools() elseif self.raidFrame then self.raidFrame:Hide() end
    if self.db.battleRez then self:BuildBattleRez(); self:UpdateBattleRez() elseif self.brezFrame then self.brezFrame:Hide() end
    if not self.db.combatTimer and self.ctFrame then self.ctFrame:Hide() end
end

function PvE:OnInitialize()
    JugoUI.db.profile.pve = JugoUI.db.profile.pve or {}
    self.db = JugoUI.db.profile.pve
    for k, v in pairs(defaults) do
        if self.db[k] == nil then self.db[k] = v end
    end
end

function PvE:OnEnable()
    self:RegisterEvents()
    self:RegisterSlash()
    -- Pre-build everything once, out of combat, so secure world-marker buttons
    -- never get their attributes set mid-fight (would taint / get blocked).
    C_Timer.After(1, function()
        if InCombatLockdown() then
            local w = CreateFrame("Frame")
            w:RegisterEvent("PLAYER_REGEN_ENABLED")
            w:SetScript("OnEvent", function(s)
                s:UnregisterAllEvents()
                PvE:BuildMPlus(); PvE:BuildRaidTools(); PvE:BuildBattleRez()
                PvE:ApplyVisibility()
            end)
            return
        end
        self:BuildMPlus(); self:BuildRaidTools(); self:BuildBattleRez()
        self:ApplyVisibility()
    end)
end

function PvE:OnDisable()
    if self.events then self.events:UnregisterAllEvents() end
    self:ApplyVisibility()
end

function PvE:RegisterEvents()
    if self.events then return end
    local ev = CreateFrame("Frame")
    self.events = ev
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("CHALLENGE_MODE_START")
    ev:RegisterEvent("CHALLENGE_MODE_COMPLETED")
    ev:RegisterEvent("CHALLENGE_MODE_RESET")
    ev:RegisterEvent("SCENARIO_CRITERIA_UPDATE")
    ev:RegisterEvent("SCENARIO_UPDATE")
    ev:RegisterEvent("CHALLENGE_MODE_DEATH_COUNT_UPDATED")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    ev:RegisterEvent("WEEKLY_REWARDS_UPDATE")
    ev:RegisterEvent("START_TIMER")
    ev:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    ev:RegisterEvent("UNIT_AURA")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("ENCOUNTER_START")
    ev:RegisterEvent("ENCOUNTER_END")
    ev:SetScript("OnEvent", function(_, event, ...)
        if not self.db or not self.db.enabled then return end
        if event == "START_TIMER" then
            local timerType, _, total = ...
            -- timerType 3 == pull/countdown timer
            if self.db.pull and timerType == 3 and total then
                self:ShowPullCountdown(total)
            end
        elseif event == "GROUP_ROSTER_UPDATE" then
            self:UpdateRaidTools(); self:UpdateBattleRez()
        elseif event == "WEEKLY_REWARDS_UPDATE" then
            if self.vaultFrame and self.vaultFrame:IsShown() then self:UpdateVault() end
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local unit = ...
            if unit == "player" then self:UpdateBattleRez() end
        elseif event == "UNIT_AURA" then
            local unit = ...
            if unit == "player" then self:UpdateBattleRez() end
        elseif event == "PLAYER_REGEN_DISABLED" then
            self:StartCombatTimer()
        elseif event == "PLAYER_REGEN_ENABLED" then
            self:StopCombatTimer()
        elseif event == "ENCOUNTER_START" then
            self:StartCombatTimer()  -- reset to boss pull
        elseif event == "ENCOUNTER_END" then
            self:StopCombatTimer()
        else
            self:UpdateMPlus()
            self:UpdateRaidTools()
            self:UpdateBattleRez()
        end
    end)

    -- Light ticker for the live timers while shown.
    ev.ticker = C_Timer.NewTicker(0.5, function()
        if not self.db or not self.db.enabled then return end
        if self.mplusFrame and self.mplusFrame:IsShown() and not self.mplusFrame._testMode then
            self:UpdateMPlus()
        end
        if self.brezFrame and self.brezFrame:IsShown() then self:UpdateBattleRez() end
        if self.combatRunning then self:UpdateCombatTimer() end
    end)
end

function PvE:RegisterSlash()
    if self._slash then return end
    self._slash = true
    SLASH_JUGOPULL1 = "/pull"
    SLASH_JUGOPULL2 = "/jugopull"
    SlashCmdList["JUGOPULL"] = function(msg)
        PvE:StartPull(msg)
    end
    SLASH_JUGOVAULT1 = "/jugovault"
    SlashCmdList["JUGOVAULT"] = function()
        PvE:ToggleVault()
    end
    SLASH_JUGOMPLUS1 = "/jugomplus"
    SlashCmdList["JUGOMPLUS"] = function()
        PvE:TestMPlus()
    end
end

-- Called from the config panel.
function PvE:ApplySettings()
    self:ApplyVisibility()
    if self.vaultFrame and self.vaultFrame:IsShown() then self:UpdateVault() end
end

-- Register slash commands at load -- independent of the module's enabled state,
-- so /jugomplus, /pull and /jugovault always work (and EnsureDB lazily sets up
-- the DB on first use even when the PvE module itself is toggled off).
PvE:RegisterSlash()
