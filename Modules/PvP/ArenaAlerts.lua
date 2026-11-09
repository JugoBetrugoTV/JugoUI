-- JugoUI Arena Alerts
-- Healer-CC, stealth, feign, precognition, gear and queue alerts, built
-- secret-safe for 12.x:
--   * "DEIN HEALER IST IN CC!"    (red banner + sound)
--   * "GEGNER-HEALER IN CC - GO!" (green banner + sound)
--   * stealth alert: an arena opponent vanishes -> banner + eye on its frame
--   * feign death / precognition tags on the target and focus frame
--   * SafeQueue: countdown, pop sound and gear reminder on the queue dialog
-- CC detection uses the HARMFUL|CROWD_CONTROL filter (no secret spellIds).

local ADDON_NAME, JugoUI = ...
local C_Spell = JugoUI.CSpell   -- never the global: see Core/Compat.lua
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras
local Util = JugoUI.Util
local Kit = JugoUI.PvPKit

local Alerts = JugoUI.Core:CreateModule("ArenaAlerts", true)
JugoUI.ArenaAlerts = Alerts

Alerts.defaults = {
    enabled = true,
    healerAlerts = true,
    alertSounds = true,
    stealthAlert = true,
    safeQueue = true,
    feignAlert = true,
    gearReminder = true,
    queueSound = true,
    precogAlert = true,
    autoMark = true,   -- raid-mark friendly players on arena entry (not possible on retail 12.0.7+)
}

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local PARTY = { "party1", "party2", "party3", "party4" }
local ARENA = { "arena1", "arena2", "arena3" }
local TARGETS = { "target", "focus" }

Alerts.ccState = {}      -- unit -> was in CC
Alerts.unseen = {}       -- arenaIndex -> true while stealthed
Alerts.feignState = {}
Alerts.precogState = {}

-- ============================================================================
-- Banner
-- ============================================================================
function Alerts:Banner(text, r, g, b, sound)
    Kit.Banner(text, r, g, b, 2.2)
    if sound and self:GetSetting("alertSounds") ~= false then
        Kit.PlayAlertSound(type(sound) == "string" and sound or nil)
    end
end

-- ============================================================================
-- Healer in CC (your own healer + the enemy healer)
-- ============================================================================
local function UnitHasCC(unit)
    if not (C_UnitAuras and C_UnitAuras.GetUnitAuras) then return false end
    local auras = C_UnitAuras.GetUnitAuras(unit, "HARMFUL|CROWD_CONTROL")
    return auras ~= nil and auras[1] ~= nil
end

local function IsEnemyHealerIndex(i)
    local specID = Util.Plain(GetArenaOpponentSpec and GetArenaOpponentSpec(i))
    if specID and specID > 0 then
        return select(5, GetSpecializationInfoByID(specID)) == "HEALER"
    end
    return false
end

-- The unit token tells the side: partyN is ours, arenaN is theirs.
function Alerts:CheckHealerCC(unit)
    if self:GetSetting("healerAlerts") == false then return end
    if not UnitExists(unit) then
        self.ccState[unit] = nil
        return
    end

    local arenaIndex = Kit.ArenaIndex(unit)
    local friendlyHealer, enemyHealer = false, false
    if arenaIndex then
        enemyHealer = IsEnemyHealerIndex(arenaIndex)
    else
        friendlyHealer = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) == "HEALER"
    end
    if not (friendlyHealer or enemyHealer) then return end

    local inCC = UnitHasCC(unit)
    local was = self.ccState[unit]
    self.ccState[unit] = inCC
    if not inCC or was then return end

    local now = GetTime()
    if (self.lastAlert or 0) + 1.5 > now then return end
    self.lastAlert = now
    if friendlyHealer then
        self:Banner("DEIN HEALER IST IN CC!", 1, 0.25, 0.25, "AirHorn")
    else
        self:Banner("GEGNER-HEALER IN CC - GO!", 0.2, 1, 0.4, "Sonar")
    end
end

-- ============================================================================
-- Stealth (arena opponents vanishing)
-- ============================================================================
function Alerts:EnsureEye(unit)
    local uf = Kit.UnitFrame(unit)
    if not uf then return nil end
    if not uf.stealthEye then
        local eye = uf:CreateTexture(nil, "OVERLAY", nil, 6)
        eye:SetSize(18, 18)
        eye:SetPoint("TOPRIGHT", uf, "TOPRIGHT", -2, 14)
        eye:SetTexture("Interface\\ICONS\\Ability_Stealth")
        eye:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        eye:Hide()
        uf.stealthEye = eye
    end
    return uf.stealthEye
end

function Alerts:UpdateStealthMarkers()
    for _, unit in ipairs(TARGETS) do
        local eye = self:EnsureEye(unit)
        if eye then
            local show = false
            if self.active and UnitExists(unit) then
                for i = 1, Kit.MAX_ARENA do
                    if self.unseen[i] and Util.Plain(UnitIsUnit(unit, "arena" .. i)) then
                        show = true
                        break
                    end
                end
            end
            eye:SetShown(show)
        end
    end
end

function Alerts:OnOpponent(_, unit, reason)
    local i = Kit.ArenaIndex(unit)
    if not i then return end
    if reason == "unseen" then
        self.unseen[i] = true
        if self:GetSetting("stealthAlert") ~= false then
            self:Banner(string.format(JugoUI.T("ARENA %d IN STEALTH!"), i), 1, 0.85, 0.2, "WatchOut")
        end
    elseif reason == "seen" or reason == "cleared" or reason == "destroyed" then
        self.unseen[i] = nil
    end
    self:UpdateStealthMarkers()
end

-- ============================================================================
-- Feign death: the hunter "dies" but is feigning. Aura 5384 by NAME (the
-- spellId is secret), UnitIsFeignDeath as fallback.
-- ============================================================================
local FEIGN_NAME = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(5384))
    or (GetSpellInfo and GetSpellInfo(5384))

local function IsFeigning(unit)
    if FEIGN_NAME and AuraUtil and AuraUtil.FindAuraByName then
        local ok, aura = pcall(AuraUtil.FindAuraByName, FEIGN_NAME, unit, "HELPFUL")
        if ok and aura then return true end
    end
    if UnitIsFeignDeath then
        local ok, v = pcall(UnitIsFeignDeath, unit)
        if ok and Util.Plain(v) then return true end
    end
    return false
end

local function MakeTag(uf, text, r, g, b, y)
    local tag = (uf.textOverlay or uf):CreateFontString(nil, "OVERLAY", nil, 6)
    tag:SetFont(FONT, 14, "OUTLINE")
    tag:SetPoint("CENTER", uf, "CENTER", 0, y)
    tag:SetText(text)
    tag:SetTextColor(r, g, b)
    tag:Hide()
    return tag
end

function Alerts:CheckFeign(unit)
    local uf = Kit.UnitFrame(unit)
    local enabled = self.active and self:GetSetting("feignAlert") ~= false
    if not enabled or not UnitExists(unit) or not UnitCanAttack("player", unit) or not UnitIsPlayer(unit) then
        self.feignState[unit] = nil
        if uf and uf.feignTag then uf.feignTag:Hide() end
        return
    end

    local feigning = IsFeigning(unit)
    local was = self.feignState[unit]
    self.feignState[unit] = feigning
    if uf then
        uf.feignTag = uf.feignTag or MakeTag(uf, "FEIGN!", 1, 0.55, 0.1, 0)
        uf.feignTag:SetShown(feigning)
    end
    if feigning and not was then
        self:Banner("TOTSTELLEN - NICHT TOT!", 1, 0.55, 0.1, "WatchOut")
    end
end

-- ============================================================================
-- Precognition: the enemy got the buff because your interrupt hit a fake cast:
-- 4 s of kick immunity + haste -> "do not cast into it".
-- ============================================================================
local PRECOG_NAME = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(377362))
    or (GetSpellInfo and GetSpellInfo(377362))

-- Step curve: an aura's TOTAL duration -> 1 only inside the precog windows (4 s,
-- and 3 s for the Evoker's Nullifying Shroud), else 0. With the secret "is
-- important" flag this finds precog by duration + importance without ever reading
-- the (secret) spellId, which 12.0.7 still permits.
local precogCurve
local function GetPrecogCurve()
    if precogCurve ~= nil then return precogCurve or nil end
    if not (C_CurveUtil and C_CurveUtil.CreateColorCurve and Enum and Enum.LuaCurveType) then
        precogCurve = false
        return nil
    end
    local ok, curve = pcall(function()
        local c = C_CurveUtil.CreateColorCurve()
        c:SetType(Enum.LuaCurveType.Step)
        c:AddPoint(0, 0)
        c:AddPoint(2.9, 0); c:AddPoint(3, 1); c:AddPoint(3.1, 0)   -- Evoker 3 s
        c:AddPoint(3.9, 0); c:AddPoint(4, 1); c:AddPoint(4.1, 0)   -- 4 s
        return c
    end)
    precogCurve = (ok and curve) or false
    return precogCurve or nil
end

local function PrecogGuessAvailable()
    return C_UnitAuras and C_UnitAuras.GetUnitAuras and C_UnitAuras.GetAuraDuration
        and C_Spell and C_Spell.IsSpellImportant
        and C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean
        and GetPrecogCurve() ~= nil
end

function Alerts:HidePrecog(uf)
    if uf.precogTag then uf.precogTag:Hide() end
    for _, tag in ipairs(uf.precogTags or {}) do tag:Hide() end
end

function Alerts:CheckPrecog(unit)
    local uf = Kit.UnitFrame(unit)
    if not uf then return end
    if not self.active or self:GetSetting("precogAlert") == false then
        self:HidePrecog(uf)
        return
    end
    local gone = not (UnitExists(unit) and UnitCanAttack("player", unit) and UnitIsPlayer(unit))

    -- Retail 12.0.7: the buff cannot be read, so one overlapping tag per HELPFUL
    -- aura is stacked and each tag's alpha follows the secret AND of
    -- "important" and "about 4 s / 3 s total duration". Only a real precog aura
    -- makes its tag opaque. No banner (reading the result would taint).
    if JugoUI.PVP_OFFENSIVE_BLOCKED and PrecogGuessAvailable() then
        uf.precogTags = uf.precogTags or {}
        if gone then
            self:HidePrecog(uf)
            return
        end
        local curve = GetPrecogCurve()
        local ok, count = pcall(function()
            local auras = C_UnitAuras.GetUnitAuras(unit, "HELPFUL")
            local n = auras and #auras or 0
            for i = 1, n do
                local aura = auras[i]
                local tag = uf.precogTags[i] or MakeTag(uf, "PRECOG!", 0.75, 0.45, 1, 12)
                uf.precogTags[i] = tag
                local alpha = 0
                if aura.auraInstanceID then
                    local dur = C_UnitAuras.GetAuraDuration(unit, aura.auraInstanceID)
                    if dur and dur.EvaluateTotalDuration then
                        alpha = C_CurveUtil.EvaluateColorValueFromBoolean(
                            C_Spell.IsSpellImportant(aura.spellId), dur:EvaluateTotalDuration(curve), 0)
                    end
                end
                tag:Show()
                Util.SetAlphaFromBoolean(tag, alpha)
            end
            return n
        end)
        count = ok and count or 0
        for i = count + 1, #uf.precogTags do uf.precogTags[i]:Hide() end
        return
    end

    -- Classic clients: spellIds are readable -> detect by name, with a banner.
    uf.precogTag = uf.precogTag or MakeTag(uf, "PRECOG!", 0.75, 0.45, 1, 12)
    if gone or not PRECOG_NAME then
        self.precogState[unit] = nil
        uf.precogTag:Hide()
        return
    end
    local active = false
    if AuraUtil and AuraUtil.FindAuraByName then
        local ok, aura = pcall(AuraUtil.FindAuraByName, PRECOG_NAME, unit, "HELPFUL")
        active = ok and aura ~= nil
    end
    local was = self.precogState[unit]
    self.precogState[unit] = active
    uf.precogTag:SetAlpha(1)
    uf.precogTag:SetShown(active)
    if active and not was then
        self:Banner("PRECOG AKTIV - NICHT CASTEN!", 0.75, 0.45, 1, "WatchOut")
    end
end

-- ============================================================================
-- SafeQueue: countdown, pop sound and gear reminder on the PvP ready dialog
-- ============================================================================
function Alerts:QueueConfirming()
    for idx = 1, (GetMaxBattlefieldID and GetMaxBattlefieldID() or 3) do
        if GetBattlefieldStatus and GetBattlefieldStatus(idx) == "confirm" then
            return idx
        end
    end
    return nil
end

function Alerts:StopQueueCountdown()
    if self.sqTicker then
        self.sqTicker:Cancel()
        self.sqTicker = nil
    end
    if self.sqText then self.sqText:SetText("") end
end

function Alerts:GearReminder()
    if self:GetSetting("gearReminder") == false then return end
    if (GetTime() - (self.lastGearWarn or -1000)) <= 30 then return end
    for slot = 1, 18 do
        local cur, max = GetInventoryItemDurability(slot)
        if cur and max and max > 0 and (cur / max) < 0.25 then
            self.lastGearWarn = GetTime()
            self:Banner("AUSRÜSTUNG BESCHÄDIGT - REPARIEREN!", 1, 0.8, 0.2, true)
            return
        end
    end
end

function Alerts:StartQueueCountdown()
    if not self.active or self:GetSetting("safeQueue") == false then return end
    local dialog = _G.PVPReadyDialog
    if not dialog then return end

    self:GearReminder()
    if not self.sqText then
        local fs = dialog:CreateFontString(nil, "OVERLAY")
        fs:SetFont(FONT, 14, "OUTLINE")
        fs:SetPoint("BOTTOM", dialog, "BOTTOM", 0, 12)
        self.sqText = fs
    end
    self:StopQueueCountdown()
    self.sqTicker = C_Timer.NewTicker(0.5, function()
        if not dialog:IsShown() or not Alerts.active then
            Alerts:StopQueueCountdown()
            return
        end
        local idx = Alerts:QueueConfirming()
        local expiry = idx and GetBattlefieldPortExpiration and GetBattlefieldPortExpiration(idx)
        if expiry and expiry > 0 then
            local r, g = 0.2, 1
            if expiry <= 10 then r, g = 1, 0.25 elseif expiry <= 20 then r, g = 1, 0.8 end
            Alerts.sqText:SetFormattedText("|cff%02x%02x40" .. JugoUI.T("Verbleibend: %ds") .. "|r", r * 255, g * 255, expiry)
        else
            Alerts.sqText:SetText("")
        end
    end)
end

-- The dialog may only exist after the first queue; hook it once, whenever it shows up.
function Alerts:HookQueueDialog()
    local dialog = _G.PVPReadyDialog
    if self.sqHooked or not dialog then return end
    self.sqHooked = true
    dialog:HookScript("OnShow", function() Alerts:StartQueueCountdown() end)
    dialog:HookScript("OnHide", function() Alerts:StopQueueCountdown() end)
end

-- Queue pop: loud sound + taskbar flash so an alt-tabbed player never misses it.
function Alerts:OnQueueStatus()
    if not self.active then return end
    self:HookQueueDialog()

    local confirming = self:QueueConfirming() ~= nil
    if confirming and not self.queuePopped then
        self.queuePopped = true
        if self:GetSetting("queueSound") ~= false then
            local ok = pcall(PlaySoundFile, "Interface\\AddOns\\JugoUI\\Media\\Sounds\\AlertToastWarm.ogg", "Master")
            if not ok then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.PVP_THROUGH_QUEUE) or 8459, "Master") end
        end
        if FlashClientIcon then pcall(FlashClientIcon) end
    elseif not confirming then
        self.queuePopped = nil
    end

    local dialog = _G.PVPReadyDialog
    if dialog and dialog:IsShown() then self:StartQueueCountdown() end
end

-- ============================================================================
-- Auto-marker: tag friendly players with raid markers on arena entry
-- ============================================================================
function Alerts:AutoMarkParty()
    if not self.active or self:GetSetting("autoMark") == false then return end
    -- 12.0.7: SetRaidTarget is PROTECTED. Off a timer (no hardware event) it raises
    -- ADDON_ACTION_FORBIDDEN, which pcall cannot catch -- no insecure way exists.
    if JugoUI.IS_MAINLINE and (JugoUI.WOW_VERSION or 0) >= 120007 then return end
    if Kit.InstanceType() ~= "arena" or InCombatLockdown() then return end

    local idx = 0
    for _, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
        if UnitExists(unit) then
            idx = idx + 1
            local mark = Util.Plain(GetRaidTargetIndex(unit))
            if mark == nil or mark == 0 then pcall(SetRaidTarget, unit, idx) end   -- don't fight a manual setup
        end
    end
end

-- ============================================================================
-- events
-- ============================================================================
function Alerts:OnAura(unit)
    if Kit.ArenaIndex(unit) or unit:match("^party%d$") then
        self:CheckHealerCC(unit)
    elseif unit == "target" or unit == "focus" then
        self:CheckFeign(unit)
        self:CheckPrecog(unit)
    end
end

function Alerts:OnTarget()
    self:UpdateStealthMarkers()
    self:CheckFeign("target")
    self:CheckPrecog("target")
end

function Alerts:OnFocus()
    self:UpdateStealthMarkers()
    self:CheckFeign("focus")
    self:CheckPrecog("focus")
end

function Alerts:OnWorld()
    wipe(self.ccState)
    wipe(self.unseen)
    wipe(self.feignState)
    wipe(self.precogState)
    self:UpdateStealthMarkers()
    -- the roster is only complete a moment after zoning in
    C_Timer.After(2, function() Alerts:AutoMarkParty() end)
end

function Alerts:OnModuleEnabled(_, name)
    if name == "UnitFrames" and self.active then
        self:UpdateStealthMarkers()
        self:CheckFeign("target"); self:CheckPrecog("target")
        self:CheckFeign("focus");  self:CheckPrecog("focus")
    end
end

-- ============================================================================
-- lifecycle
-- ============================================================================
function Alerts:BindAuraFrames()
    local units = {}
    for _, group in ipairs({ PARTY, ARENA, TARGETS }) do
        for _, unit in ipairs(group) do units[#units + 1] = unit end
    end
    self.auraFrames = self.auraFrames or {}
    for n, group in ipairs(Kit.UnitPairs(units)) do
        self.auraFrames[n] = Kit.UnitEventFrame(self.auraFrames[n], { "UNIT_AURA" }, group,
            function(_, _, unit) if Alerts.active and unit then Alerts:OnAura(unit) end end)
    end
end

function Alerts:OnEnable()
    self.enabled = true
    self.active = true
    self:BindAuraFrames()

    self:RegisterEvent("ARENA_OPPONENT_UPDATE", "OnOpponent")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterEvent("PLAYER_TARGET_CHANGED", "OnTarget")
    self:RegisterEvent("PLAYER_FOCUS_CHANGED", "OnFocus")
    self:RegisterEvent("UPDATE_BATTLEFIELD_STATUS", "OnQueueStatus")
    self:RegisterMessage("JUGOUI_MODULE_ENABLED", "OnModuleEnabled")
    self:HookQueueDialog()
end

-- Everything this module drew goes away with it.
function Alerts:OnDisable()
    self.enabled = false
    self.active = false
    for _, frame in ipairs(self.auraFrames or {}) do frame:UnregisterAllEvents() end
    self:StopQueueCountdown()
    Kit.HideBanner()
    wipe(self.ccState); wipe(self.unseen); wipe(self.feignState); wipe(self.precogState)
    self.queuePopped = nil
    for _, unit in ipairs(TARGETS) do
        local uf = Kit.UnitFrame(unit)
        if uf then
            if uf.stealthEye then uf.stealthEye:Hide() end
            if uf.feignTag then uf.feignTag:Hide() end
            self:HidePrecog(uf)
        end
    end
end

function Alerts:ApplySettings()
    if not self:Sync() or not self.active then return end
    for _, unit in ipairs(TARGETS) do
        self:CheckFeign(unit)
        self:CheckPrecog(unit)
    end
    if self:GetSetting("safeQueue") == false then self:StopQueueCountdown() end
end

function Alerts:OnUpdate()
    self:ApplySettings()
end
