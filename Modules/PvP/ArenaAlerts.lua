-- JugoUI Arena Alerts
-- Healer-CC, stealth, feign, precognition, gear and queue alerts,
-- built secret-safe for 12.0:
--   * "DEIN HEALER IST IN CC!"  (red banner + sound)
--   * "GEGNER-HEALER IN CC - GO!" (green banner + sound)
--   * Stealth alert: arena opponent vanishes -> banner + eye marker on frame
--   * SafeQueue: countdown on the queue-accept dialog
-- CC detection uses the HARMFUL|CROWD_CONTROL filter (no secret spellIds).

local ADDON_NAME, JugoUI = ...
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras
local Util = JugoUI.Util

local Alerts = {}
JugoUI.ArenaAlerts = Alerts

local defaults = {
    healerAlerts = true,
    alertSounds = true,
    stealthAlert = true,
    safeQueue = true,
    feignAlert = true,
    gearReminder = true,
    queueSound = true,
    precogAlert = true,
    autoMark = true,   -- auto raid-mark friendly players on arena entry
}

function Alerts:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.arenaalerts then
        local v = JugoUI.db.profile.arenaalerts[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

-- ============================================================
-- Banner (shared, top-center)
-- ============================================================
function Alerts:Banner(text, r, g, b, sound)
    if JugoUI.T then text = JugoUI.T(text) end
    if not self.banner then
        local f = CreateFrame("Frame", "JugoUI_ArenaAlert", UIParent)
        f:SetSize(600, 60)
        f:SetPoint("TOP", UIParent, "TOP", 0, -160)
        f:SetFrameStrata("HIGH")
        local fs = f:CreateFontString(nil, "OVERLAY")
        fs:SetFont("Fonts\\FRIZQT__.TTF", 26, "OUTLINE")
        fs:SetPoint("CENTER")
        fs:SetShadowOffset(2, -2)
        fs:SetShadowColor(0, 0, 0, 1)
        f.text = fs
        f:Hide()
        self.banner = f
    end
    local f = self.banner
    f.text:SetText(text)
    f.text:SetTextColor(r, g, b)
    f:SetAlpha(1)
    f:Show()
    if self._bannerTimer then self._bannerTimer:Cancel() end
    self._bannerTimer = C_Timer.NewTimer(2.2, function()
        UIFrameFadeOut(f, 0.5, 1, 0)
        C_Timer.After(0.55, function() f:Hide() end)
    end)
    if sound and self:GetSetting("alertSounds") ~= false then
        -- Alert sounds (JugoUI\Media\Sounds); string = file
        if type(sound) == "string" then
            local ok = pcall(PlaySoundFile,
                "Interface\\AddOns\\JugoUI\\Media\\Sounds\\" .. sound .. ".ogg", "Master")
            if ok then return end
        end
        pcall(PlaySound, SOUNDKIT.RAID_WARNING or 8959, "Master")
    end
end

-- ============================================================
-- Healer-CC alerts (own healer + enemy healer)
-- ============================================================
local function UnitHasCC(unit)
    if not (C_UnitAuras and C_UnitAuras.GetUnitAuras) then return false end
    local auras = C_UnitAuras.GetUnitAuras(unit, "HARMFUL|CROWD_CONTROL")
    return auras and auras[1] ~= nil
end

local function IsEnemyHealerIndex(i)
    local specID = Util.Plain(GetArenaOpponentSpec and GetArenaOpponentSpec(i))
    if specID and specID > 0 then
        local role = select(5, GetSpecializationInfoByID(specID))
        return role == "HEALER"
    end
    return false
end

Alerts.ccState = {} -- unit -> boolean (was in CC)

function Alerts:CheckHealerCC(unit)
    if self:GetSetting("healerAlerts") == false then return end
    if not UnitExists(unit) then self.ccState[unit] = nil return end

    local isFriendlyHealer, isEnemyHealer = false, false
    if not UnitCanAttack("player", unit) then
        isFriendlyHealer = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) == "HEALER"
    else
        local i = tonumber(unit:match("^arena(%d)$"))
        isEnemyHealer = i and IsEnemyHealerIndex(i) or false
    end
    if not (isFriendlyHealer or isEnemyHealer) then return end

    local inCC = UnitHasCC(unit)
    local was = self.ccState[unit]
    self.ccState[unit] = inCC

    if inCC and not was then
        local now = GetTime()
        if (self._lastAlert or 0) + 1.5 > now then return end
        self._lastAlert = now
        if isFriendlyHealer then
            self:Banner("DEIN HEALER IST IN CC!", 1, 0.25, 0.25, "AirHorn")
        else
            self:Banner("GEGNER-HEALER IN CC - GO!", 0.2, 1, 0.4, "Sonar")
        end
    end
end

-- ============================================================
-- Stealth alert (arena opponents vanishing)
-- ============================================================
Alerts.unseen = {} -- arenaIndex -> true while stealthed

function Alerts:EnsureEye(unit)
    local uf = JugoUI.UnitFrames and JugoUI.UnitFrames.frames and JugoUI.UnitFrames.frames[unit]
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
    for _, unit in ipairs({ "target", "focus" }) do
        local eye = self:EnsureEye(unit)
        if eye then
            local show = false
            if UnitExists(unit) then
                for i = 1, 3 do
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

function Alerts:OnArenaOpponentUpdate(unit, reason)
    local i = tonumber(unit and tostring(unit):match("^arena(%d)$"))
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

-- ============================================================
-- Feign Death detection
-- Hunter "dies" but is feigning: aura 5384 by NAME (avoids the secret
-- spellId), with UnitIsFeignDeath as fallback. Banner + FEIGN tag on frame.
-- ============================================================
local FEIGN_NAME = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(5384))
    or (GetSpellInfo and GetSpellInfo(5384))

Alerts.feignState = {}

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

function Alerts:CheckFeign(unit)
    if self:GetSetting("feignAlert") == false then return end
    if not UnitExists(unit) or not UnitCanAttack("player", unit) or not UnitIsPlayer(unit) then
        self.feignState[unit] = nil
        local uf = JugoUI.UnitFrames and JugoUI.UnitFrames.frames and JugoUI.UnitFrames.frames[unit]
        if uf and uf.feignTag then uf.feignTag:Hide() end
        return
    end

    local feigning = IsFeigning(unit)
    local was = self.feignState[unit]
    self.feignState[unit] = feigning

    local uf = JugoUI.UnitFrames and JugoUI.UnitFrames.frames and JugoUI.UnitFrames.frames[unit]
    if uf then
        if not uf.feignTag then
            local tag = (uf.textOverlay or uf):CreateFontString(nil, "OVERLAY", nil, 6)
            tag:SetFont("Fonts\\FRIZQT__.TTF", 13, "OUTLINE")
            tag:SetPoint("CENTER", uf, "CENTER", 0, 0)
            tag:SetText("FEIGN!")
            tag:SetTextColor(1, 0.55, 0.1)
            tag:Hide()
            uf.feignTag = tag
        end
        uf.feignTag:SetShown(feigning)
    end

    if feigning and not was then
        self:Banner("TOTSTELLEN - NICHT TOT!", 1, 0.55, 0.1, "WatchOut")
    end
end

-- ============================================================
-- Precognition alert
-- Enemy gets the Precognition buff (your interrupt hit a fake cast):
-- 4 seconds of kick immunity + haste -> "DO NOT CAST INTO IT".
-- Name-based aura lookup avoids the secret spellId.
-- ============================================================
local PRECOG_NAME = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(377362))
    or (GetSpellInfo and GetSpellInfo(377362))

Alerts.precogState = {}

-- Step curve: an aura's TOTAL duration -> 1 only inside the precog windows (4s,
-- and 3s for Evoker's Nullifying Shroud), else 0. Combined with the secret
-- "is important" flag this detects precog by duration+importance WITHOUT ever
-- reading the (secret) spellId, which is what 12.0.7 still permits.
local precogCurve
local function GetPrecogCurve()
    if precogCurve ~= nil then return precogCurve or nil end
    if not (C_CurveUtil and C_CurveUtil.CreateColorCurve and Enum and Enum.LuaCurveType) then
        precogCurve = false; return nil
    end
    local ok, c = pcall(function()
        local cur = C_CurveUtil.CreateColorCurve()
        cur:SetType(Enum.LuaCurveType.Step)
        cur:AddPoint(0, 0)
        cur:AddPoint(2.9, 0); cur:AddPoint(3, 1); cur:AddPoint(3.1, 0)   -- Evoker 3s
        cur:AddPoint(3.9, 0); cur:AddPoint(4, 1); cur:AddPoint(4.1, 0)   -- 4s
        return cur
    end)
    precogCurve = (ok and c) or false
    return precogCurve or nil
end

local function PrecogGuessAvailable()
    return C_UnitAuras and C_UnitAuras.GetUnitAuras and C_UnitAuras.GetAuraDuration
        and C_Spell and C_Spell.IsSpellImportant
        and C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean
        and GetPrecogCurve() ~= nil
end

local function MakePrecogTag(uf)
    local t = (uf.textOverlay or uf):CreateFontString(nil, "OVERLAY", nil, 6)
    t:SetFont("Fonts\\FRIZQT__.TTF", 13, "OUTLINE")
    t:SetPoint("CENTER", uf, "CENTER", 0, 12)
    t:SetText("PRECOG!")
    t:SetTextColor(0.75, 0.45, 1)
    t:Hide()
    return t
end

function Alerts:CheckPrecog(unit)
    if self:GetSetting("precogAlert") == false then return end
    local uf = JugoUI.UnitFrames and JugoUI.UnitFrames.frames and JugoUI.UnitFrames.frames[unit]
    if not uf then return end

    local gone = not (UnitExists(unit) and UnitCanAttack("player", unit) and UnitIsPlayer(unit))

    -- Retail 12.0.7 path: secret-safe guesser. We can't read whether precog is up,
    -- so we stack one overlapping tag per HELPFUL aura and drive each tag's alpha
    -- from the secret AND of (important) and (~4s/3s total duration). Only a real
    -- precog aura makes its tag opaque. No banner here (reading the result would
    -- taint). pcall-guarded so any API quirk just hides the tags.
    if JugoUI.PVP_OFFENSIVE_BLOCKED and PrecogGuessAvailable() then
        uf.precogTags = uf.precogTags or {}
        if gone then
            for _, t in ipairs(uf.precogTags) do t:Hide() end
            return
        end
        local curve = GetPrecogCurve()
        local ok, n = pcall(function()
            local auras = C_UnitAuras.GetUnitAuras(unit, "HELPFUL")
            local count = auras and #auras or 0
            for i = 1, count do
                local a = auras[i]
                local t = uf.precogTags[i] or MakePrecogTag(uf)
                uf.precogTags[i] = t
                local alpha = 0
                if a.auraInstanceID then
                    local dur = C_UnitAuras.GetAuraDuration(unit, a.auraInstanceID)
                    if dur and dur.EvaluateTotalDuration then
                        alpha = C_CurveUtil.EvaluateColorValueFromBoolean(
                            C_Spell.IsSpellImportant(a.spellId),
                            dur:EvaluateTotalDuration(curve), 0)
                    end
                end
                t:Show(); Util.SetAlphaFromBoolean(t, alpha)
            end
            return count
        end)
        local count = ok and n or 0
        for i = count + 1, #uf.precogTags do uf.precogTags[i]:Hide() end
        return
    end

    -- Classic / MoP / TBC: spellIds aren't secret -> detect by name + banner.
    if not uf.precogTag then uf.precogTag = MakePrecogTag(uf) end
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

-- ============================================================
-- SafeQueue: countdown on the PvP ready dialog
-- ============================================================
function Alerts:SetupSafeQueue()
    if self._safeQueue then return end
    self._safeQueue = true
    local ticker
    local function Stop()
        if ticker then ticker:Cancel(); ticker = nil end
        if self.sqText then self.sqText:SetText("") end
    end
    local function Start()
        if self:GetSetting("safeQueue") == false then return end
        local dialog = _G.PVPReadyDialog
        if not dialog then return end
        -- Gear reminder: warn once per
        -- queue pop when equipment is badly damaged.
        if self:GetSetting("gearReminder") ~= false and (GetTime() - (self._lastGearWarn or 0)) > 30 then
            for slotId = 1, 18 do
                local cur, max = GetInventoryItemDurability(slotId)
                if cur and max and max > 0 and (cur / max) < 0.25 then
                    self._lastGearWarn = GetTime()
                    self:Banner("AUSRÜSTUNG BESCHÄDIGT - REPARIEREN!", 1, 0.8, 0.2, true)
                    break
                end
            end
        end
        if not self.sqText then
            local fs = dialog:CreateFontString(nil, "OVERLAY")
            fs:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
            fs:SetPoint("BOTTOM", dialog, "BOTTOM", 0, 12)
            self.sqText = fs
        end
        Stop()
        ticker = C_Timer.NewTicker(0.5, function()
            if not dialog:IsShown() then Stop() return end
            local expiry
            for idx = 1, (GetMaxBattlefieldID and GetMaxBattlefieldID() or 3) do
                local status = GetBattlefieldStatus and GetBattlefieldStatus(idx)
                if status == "confirm" then
                    expiry = GetBattlefieldPortExpiration and GetBattlefieldPortExpiration(idx)
                    break
                end
            end
            if expiry and expiry > 0 then
                local r, g = 0.2, 1
                if expiry <= 10 then r, g = 1, 0.25 elseif expiry <= 20 then r, g = 1, 0.8 end
                self.sqText:SetFormattedText("|cff%02x%02x40" .. JugoUI.T("Verbleibend: %ds") .. "|r", r * 255, g * 255, expiry)
            else
                self.sqText:SetText("")
            end
        end)
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
    f:SetScript("OnEvent", function()
        -- Queue-pop notification: loud sound +
        -- taskbar flash so an alt-tabbed player never misses the pop.
        local confirming = false
        for idx = 1, (GetMaxBattlefieldID and GetMaxBattlefieldID() or 3) do
            if GetBattlefieldStatus and GetBattlefieldStatus(idx) == "confirm" then
                confirming = true
                break
            end
        end
        if confirming and not Alerts._queuePopped then
            Alerts._queuePopped = true
            if Alerts:GetSetting("queueSound") ~= false then
                local ok = pcall(PlaySoundFile,
                    "Interface\\AddOns\\JugoUI\\Media\\Sounds\\AlertToastWarm.ogg", "Master")
                if not ok then pcall(PlaySound, SOUNDKIT.PVP_THROUGH_QUEUE or 8459, "Master") end
                pcall(PlaySound, SOUNDKIT.PVP_THROUGH_QUEUE or 8459, "Master")
            end
            if FlashClientIcon then pcall(FlashClientIcon) end
        elseif not confirming then
            Alerts._queuePopped = nil
        end

        local dialog = _G.PVPReadyDialog
        if dialog and dialog:IsShown() then Start() end
    end)
    if _G.PVPReadyDialog then
        _G.PVPReadyDialog:HookScript("OnShow", Start)
        _G.PVPReadyDialog:HookScript("OnHide", Stop)
    end
end

-- ============================================================
-- Init
-- ============================================================
function Alerts:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true

    self:SetupSafeQueue()

    local f = CreateFrame("Frame")
    f:RegisterEvent("UNIT_AURA")
    f:RegisterEvent("ARENA_OPPONENT_UPDATE")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("PLAYER_TARGET_CHANGED")
    f:RegisterEvent("PLAYER_FOCUS_CHANGED")
    f:SetScript("OnEvent", function(_, event, arg1, arg2)
        if event == "UNIT_AURA" then
            if type(arg1) == "string" then
                if arg1:match("^party%d$") or arg1:match("^arena%d$") then
                    Alerts:CheckHealerCC(arg1)
                end
                if arg1 == "target" or arg1 == "focus" then
                    Alerts:CheckFeign(arg1)
                    Alerts:CheckPrecog(arg1)
                end
            end
        elseif event == "ARENA_OPPONENT_UPDATE" then
            Alerts:OnArenaOpponentUpdate(arg1, arg2)
        elseif event == "PLAYER_TARGET_CHANGED" then
            Alerts:UpdateStealthMarkers()
            Alerts:CheckFeign("target")
            Alerts:CheckPrecog("target")
        elseif event == "PLAYER_FOCUS_CHANGED" then
            Alerts:UpdateStealthMarkers()
            Alerts:CheckFeign("focus")
            Alerts:CheckPrecog("focus")
        else -- PEW
            wipe(Alerts.ccState)
            wipe(Alerts.unseen)
            wipe(Alerts.feignState)
            wipe(Alerts.precogState)
            Alerts:UpdateStealthMarkers()
            -- Entering an arena: auto raid-mark friendly players (slight delay so
            -- the party roster is populated).
            C_Timer.After(2, function() Alerts:AutoMarkParty() end)
        end
    end)
    self.eventFrame = f
end

-- ============================================================
-- Arena auto-marker: tag friendly players with raid markers on entry so you can
-- instantly tell teammates apart on frames/plates. In a party (incl. solo
-- shuffle / 2v2 / 3v3) any member may set raid markers, so SetRaidTarget works;
-- pcall-guarded in case it's restricted. Only runs inside an arena.
-- ============================================================
function Alerts:AutoMarkParty()
    if self:GetSetting("autoMark") == false then return end
    -- 12.0.7: SetRaidTarget is a PROTECTED function now. Calling it off a timer
    -- (no hardware event) raises ADDON_ACTION_FORBIDDEN -- and pcall catches the
    -- Lua error but NOT the taint event, so it spammed 5x per arena entry. There
    -- is no insecure way to auto-mark anymore, so skip it on mainline 12.0.7+.
    if JugoUI.IS_MAINLINE and (JugoUI.WOW_VERSION or 0) >= 120007 then return end
    local _, it = IsInInstance()
    if it ~= "arena" then return end
    if InCombatLockdown() then return end

    -- Skip if markers are already assigned (don't fight a manual setup).
    local units = { "player", "party1", "party2", "party3", "party4" }
    local idx = 0
    for _, u in ipairs(units) do
        if UnitExists(u) then
            idx = idx + 1
            -- 1=star 2=circle 3=diamond 4=triangle 5=moon ...
            if Util.Plain(GetRaidTargetIndex(u)) == nil or Util.Plain(GetRaidTargetIndex(u)) == 0 then
                pcall(SetRaidTarget, u, idx)
            end
        end
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function() Alerts:Initialize() end)
end)
