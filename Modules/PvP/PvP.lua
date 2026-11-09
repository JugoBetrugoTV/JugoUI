-- JugoUI PvP
--
-- Two things live here:
--   * JugoUI.PvPKit: the small helpers every PvP module shares (banner, icon
--     slot, unit-frame lookup, DR switch). PvP.lua loads first.
--   * the PvP module itself: low-health warning, "players only" Tab targeting
--     and (classic clients) interrupt / kill announcements.
--
-- Module lifecycle is owned by the Core (CreateModule(name, true)): turning the
-- module off in the config really switches it off, nothing bootstraps itself.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local WHITE = "Interface\\Buttons\\WHITE8X8"

-- ============================================================================
-- Shared kit
-- ============================================================================
local Kit = {}
JugoUI.PvPKit = Kit

Kit.MAX_ARENA = 3

function Kit.UnitFrame(unit)
    local UF = JugoUI.UnitFrames
    return UF and UF.frames and UF.frames[unit]
end

function Kit.InstanceType()
    local _, instanceType = IsInInstance()
    return instanceType
end

function Kit.InPvPInstance()
    local t = Kit.InstanceType()
    return t == "arena" or t == "pvp"
end

function Kit.InArena()
    return Kit.InstanceType() == "arena"
end

-- Which arena opponent is this unit? UnitIsUnit is secret in arena, so an
-- unreadable answer counts as "no".
function Kit.ArenaIndexOf(unit)
    for i = 1, Kit.MAX_ARENA do
        if Util.Plain(UnitIsUnit(unit, "arena" .. i)) then return i end
    end
    return nil
end

-- arena3 -> 3, anything else -> nil
function Kit.ArenaIndex(unit)
    return tonumber(type(unit) == "string" and unit:match("^arena(%d)$") or nil)
end

-- Split a unit list into pairs: RegisterUnitEvent takes at most two units.
function Kit.UnitPairs(units)
    local pairsOut = {}
    for i = 1, #units, 2 do
        pairsOut[#pairsOut + 1] = { units[i], units[i + 1] }
    end
    return pairsOut
end

-- A frame whose events fire only for `units` (up to two). Returns the frame.
function Kit.UnitEventFrame(frame, events, units, handler)
    frame = frame or CreateFrame("Frame")
    frame:UnregisterAllEvents()
    for _, event in ipairs(events) do
        pcall(frame.RegisterUnitEvent, frame, event, units[1], units[2])
    end
    frame:SetScript("OnEvent", handler)
    return frame
end

-- ---- icon slot: backdrop + icon + cooldown --------------------------------------------------------------------
function Kit.CreateIconSlot(parent, name, size, border, edge)
    edge = edge or 1
    local slot = CreateFrame("Frame", name, parent, "BackdropTemplate")
    slot:SetSize(size, size)
    slot:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = edge })
    slot:SetBackdropColor(unpack(JugoUI.Surface.cell))
    if border then slot:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1) end

    local icon = slot:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", edge, -edge)
    icon:SetPoint("BOTTOMRIGHT", -edge, edge)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    slot.icon = icon

    local cd = CreateFrame("Cooldown", nil, slot, "CooldownFrameTemplate")
    cd:SetAllPoints(icon)
    cd:SetDrawEdge(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(cd, size)
    slot.cd = cd

    slot:Hide()
    return slot
end

function Kit.SetIconSlotSize(slot, size)
    if not slot then return end
    slot:SetSize(size, size)
    Util.StyleCooldownText(slot.cd, size)
end

-- ---- banner (shared, top-centre) -------------------------------------------------------------------------------------
local banner

function Kit.Banner(text, r, g, b, duration, yOffset)
    if JugoUI.T and type(text) == "string" then text = JugoUI.T(text) end
    if not banner then
        local f = CreateFrame("Frame", "JugoUI_PvPBanner", UIParent)
        f:SetSize(600, 60)
        f:SetFrameStrata("HIGH")
        local fs = f:CreateFontString(nil, "OVERLAY")
        fs:SetFont((JugoUI.Design and JugoUI.Design.font.normal or "Fonts/ARIALN.TTF"), 26, "OUTLINE")
        fs:SetPoint("CENTER")
        fs:SetShadowOffset(2, -2)
        fs:SetShadowColor(0, 0, 0, 1)
        f.text = fs
        f.token = 0
        f:Hide()
        banner = f
    end
    local f = banner
    f:ClearAllPoints()
    f:SetPoint("TOP", UIParent, "TOP", 0, yOffset or -160)
    f.text:SetText(text)
    f.text:SetTextColor(r or 1, g or 1, b or 1)
    f:SetAlpha(1)
    f:Show()

    f.token = f.token + 1
    local token = f.token
    C_Timer.After(duration or 2.2, function()
        if f.token ~= token then return end          -- a newer banner owns the frame
        UIFrameFadeOut(f, 0.5, 1, 0)
        C_Timer.After(0.55, function()
            if f.token == token then f:Hide() end
        end)
    end)
    return f
end

function Kit.HideBanner()
    if banner then
        banner.token = banner.token + 1
        banner:Hide()
    end
end

-- Alert sounds (JugoUI\Media\Sounds\<name>.ogg); anything else falls back to the
-- raid warning.
function Kit.PlayAlertSound(name)
    if type(name) == "string" then
        local ok = pcall(PlaySoundFile, "Interface\\AddOns\\JugoUI\\Media\\Sounds\\" .. name .. ".ogg", "Master")
        if ok then return end
    end
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
end

-- ---- Blizzard's native PvP DR tracker -------------------------------------------------------------------------------
-- DRTracker and ArenaFrames both need the CVar on; it is switched on while at
-- least one of them asks for it and put back to what the player had afterwards.
local DR_CVAR = "spellDiminishPVPEnemiesEnabled"
local drOwners, drOriginal = {}, nil

function Kit.DRSupported()
    return (C_SpellDiminish and C_SpellDiminish.IsSystemSupported and C_SpellDiminish.IsSystemSupported()) and true or false
end

function Kit.EnsureDRTrayUI()
    if _G.SpellDiminishStatusTrayMixin then return true end
    if InCombatLockdown() then return false end
    -- Blizzard_SpellDiminishUI exists on retail only; loading it elsewhere pops
    -- up a "Wrong game type" dialog.
    if JugoUI.IS_MAINLINE and UIParentLoadAddOn then
        pcall(UIParentLoadAddOn, "Blizzard_SpellDiminishUI")
    end
    return _G.SpellDiminishStatusTrayMixin ~= nil
end

function Kit.RequestDR(owner, on)
    if not Kit.DRSupported() then return end          -- no native DR on this client
    drOwners[owner] = on and true or nil
    Util.AfterCombat("PvPKit.DR", function()
        if not (C_CVar and C_CVar.SetCVar) then return end
        if next(drOwners) then
            if drOriginal == nil then
                local current = C_CVar.GetCVar and C_CVar.GetCVar(DR_CVAR)
                drOriginal = current or false
            end
            pcall(C_CVar.SetCVar, DR_CVAR, "1")
        elseif drOriginal ~= nil then
            if drOriginal then pcall(C_CVar.SetCVar, DR_CVAR, drOriginal) end
            drOriginal = nil
        end
    end)
end

-- ---- chat ----------------------------------------------------------------------------------------------------------------------
function Kit.Say(channel, message)
    if not channel or channel == "none" or type(message) ~= "string" then return false end
    if channel == "party" then
        if IsInGroup() then SendChatMessage(message, "PARTY") return true end
    elseif channel == "raid" then
        if IsInRaid() then SendChatMessage(message, "RAID") return true end
    elseif channel == "yell" then
        SendChatMessage(message, "YELL") return true
    elseif channel == "say" then
        SendChatMessage(message, "SAY") return true
    end
    return false
end

-- ============================================================================
-- PvP module
-- ============================================================================
local PvP = JugoUI.Core:CreateModule("PvP", true)
JugoUI.PvP = PvP

PvP.defaults = {
    enabled = true,
    -- low health warning
    lowHealthAlert = true,
    lowHealthThreshold = 20,
    lowHealthChannel = "say",      -- none / say / yell / party / raid
    lowHealthTrackFriends = false,
    lowHealthTrackEnemies = true,
    lowHealthTrackSelf = false,
    -- Tab targets players only
    smartTabEnabled = true,
    -- announcements (need the combat log: classic clients only)
    interruptAnnounce = true,
    interruptChannel = "say",
    killAnnounce = true,
}

-- Kill announce emotes (random selection)
local KILL_EMOTES = {
    "is on a killing spree!", "claims another victim!", "shows no mercy!",
    "dominates the battlefield!", "can't be stopped!", "is unstoppable!",
    "sends another one to the graveyard!", "strikes down another foe!",
    "leaves destruction in their wake!", "is cleaning house!",
    "proves their worth!", "stands victorious!",
}

PvP.lowHealthAnnounced = {}
PvP.inPvP = false
PvP.killCount = 0

local function InPvPSituation()
    if Kit.InPvPInstance() then return true end
    return (UnitIsPVP("player") or UnitIsPVPFreeForAll("player")) and true or false
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------------
function PvP:OnEnable()
    self.enabled = true
    self.active = true

    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "OnWorld")
    self:UpdateState()
    self:RegisterHealthWatch()
    self:UpdateCombatLog()
end

function PvP:OnDisable()
    self.enabled = false
    self.active = false
    for _, frame in ipairs(self.healthFrames or {}) do frame:UnregisterAllEvents() end
    if self.combatLog then self.combatLog:UnregisterAllEvents() end
    self:ApplyTab()                       -- gives Tab back
    Kit.HideBanner()
    wipe(self.lowHealthAnnounced)
end

function PvP:OnCombatEnd()
    self:ApplyTab()                       -- a binding change that had to wait
end

function PvP:ApplySettings()
    if not self:Sync() or not self.active then return end
    self:RegisterHealthWatch()
    self:UpdateCombatLog()
    self:ApplyTab()
end

function PvP:OnUpdate()
    self:ApplySettings()
end

-- The instance type is stale for a moment after a loading screen.
function PvP:OnWorld()
    if self.stateTimer then return end
    self.stateTimer = true
    C_Timer.After(1, function()
        self.stateTimer = nil
        if self.active then self:UpdateState() end
    end)
end

function PvP:UpdateState()
    self.inPvP = InPvPSituation()
    wipe(self.lowHealthAnnounced)
    self.killCount = 0
    self:ApplyTab()
end

-- ---- Tab targets players only ----------------------------------------------------------------------------------
-- Instead of re-targeting after the fact, Tab is bound to Blizzard's own
-- "target nearest enemy PLAYER" command while we are in arena / battleground.
-- The override lives on a private frame and is removed again on leaving or
-- switching the option off; binding changes wait for the end of combat.
local TAB_COMMANDS = {
    TARGETNEARESTENEMY = "TARGETNEARESTENEMYPLAYER",
    TARGETPREVIOUSENEMY = "TARGETPREVIOUSENEMYPLAYER",
}

function PvP:WantsTab()
    return self.active and self:GetSetting("smartTabEnabled") ~= false and Kit.InPvPInstance()
end

function PvP:ApplyTab()
    Util.AfterCombat("PvP.tab", function()
        local want = self:WantsTab() and true or false
        if want == (self.tabBound or false) then return end
        self.tabOwner = self.tabOwner or CreateFrame("Frame")
        if want then
            for command, replacement in pairs(TAB_COMMANDS) do
                for _, key in ipairs({ GetBindingKey(command) }) do
                    SetOverrideBinding(self.tabOwner, true, key, replacement)
                end
            end
        else
            ClearOverrideBindings(self.tabOwner)
        end
        self.tabBound = want
    end)
end

-- ---- low health warning ----------------------------------------------------------------------------------------------
-- Only the units the player asked about are watched; UNIT_HEALTH is not
-- registered globally any more.
function PvP:TrackedUnits()
    local units = {}
    if self:GetSetting("lowHealthAlert") == false then return units end
    if self:GetSetting("lowHealthTrackEnemies") then
        for _, u in ipairs({ "target", "focus", "arena1", "arena2", "arena3" }) do units[#units + 1] = u end
    end
    if self:GetSetting("lowHealthTrackFriends") then
        for _, u in ipairs({ "party1", "party2", "party3", "party4" }) do units[#units + 1] = u end
    end
    if self:GetSetting("lowHealthTrackSelf") then units[#units + 1] = "player" end
    return units
end

function PvP:RegisterHealthWatch()
    self.healthFrames = self.healthFrames or {}
    local groups = Kit.UnitPairs(self:TrackedUnits())
    for i, group in ipairs(groups) do
        self.healthFrames[i] = Kit.UnitEventFrame(self.healthFrames[i], { "UNIT_HEALTH" }, group,
            function(_, _, unit) if PvP.active then PvP:CheckLowHealth(unit) end end)
    end
    for i = #groups + 1, #self.healthFrames do self.healthFrames[i]:UnregisterAllEvents() end
end

function PvP:ShowAlert(message, r, g, b, duration)
    Kit.Banner(message, r, g, b, duration or 2, -200)
end

function PvP:CheckLowHealth(unit)
    if self:GetSetting("lowHealthAlert") == false then return end
    if not UnitExists(unit) or not UnitIsPlayer(unit) then return end

    local isSelf = Util.Plain(UnitIsUnit(unit, "player"))
    local isFriend = Util.Plain(UnitIsFriend("player", unit))
    local isEnemy = Util.Plain(UnitIsEnemy("player", unit))

    local track = (isSelf and self:GetSetting("lowHealthTrackSelf"))
        or (isFriend and not isSelf and self:GetSetting("lowHealthTrackFriends"))
        or (isEnemy and self:GetSetting("lowHealthTrackEnemies"))
    if not track then return end

    -- Health is a secret value in arena / encounters: no percentage, no alert.
    local frac = Util.SafeFraction(UnitHealth(unit), UnitHealthMax(unit))
    if not frac then return end
    local pct = frac * 100
    if pct > self:GetSetting("lowHealthThreshold") then return end

    local key = Util.Plain(UnitGUID(unit)) or unit
    if self.lowHealthAnnounced[key] then return end
    self.lowHealthAnnounced[key] = true
    C_Timer.After(10, function() PvP.lowHealthAnnounced[key] = nil end)

    local name = Util.Plain(UnitName(unit)) or "?"
    local message, r, g, b
    if isSelf then
        message, r, g, b = "YOU ARE LOW HP!", 1, 0.2, 0.2
    elseif isFriend then
        message, r, g, b = name .. " (FRIENDLY) LOW HP!", 0.2, 0.8, 1
    else
        message, r, g, b = name .. " LOW HP!", 1, 0.5, 0
    end
    self:ShowAlert(message, r, g, b, 1.5)
    Kit.Say(self:GetSetting("lowHealthChannel"), "Low HP: " .. name .. " (" .. math.floor(pct) .. "%)")
end

-- ---- interrupt / kill announcements ----------------------------------------------------------------------------
-- The combat log is closed to addons on retail 12.x (and registering it there
-- raises ADDON_ACTION_FORBIDDEN), so these two only exist on classic clients.
function PvP:CombatLogAvailable()
    return not JugoUI.IS_MAINLINE
end

function PvP:UpdateCombatLog()
    local want = self.active and self:CombatLogAvailable()
        and (self:GetSetting("interruptAnnounce") or self:GetSetting("killAnnounce"))
    if want then
        self.combatLog = self.combatLog or CreateFrame("Frame")
        if not self.combatLog.__registered then
            self.combatLog:SetScript("OnEvent", function()
                if PvP.active then PvP:ProcessCombatLog(CombatLogGetCurrentEventInfo()) end
            end)
        end
        pcall(self.combatLog.RegisterEvent, self.combatLog, "COMBAT_LOG_EVENT_UNFILTERED")
        self.combatLog.__registered = true
    elseif self.combatLog then
        self.combatLog:UnregisterAllEvents()
        self.combatLog.__registered = false
    end
end

function PvP:ProcessCombatLog(...)
    local _, subEvent, _, sourceGUID = ...
    if sourceGUID ~= UnitGUID("player") then return end

    if subEvent == "SPELL_INTERRUPT" and self:GetSetting("interruptAnnounce") then
        local destName = select(9, ...)
        local spellName = select(16, ...)
        self:ShowAlert("Interrupted: " .. (spellName or "spell"), 0, 1, 0.5, 1.5)
        Kit.Say(self:GetSetting("interruptChannel"),
            "Interrupted " .. (destName or "enemy") .. "'s " .. (spellName or "spell") .. "!")
    elseif subEvent == "PARTY_KILL" and self:GetSetting("killAnnounce") then
        local destName = select(9, ...)
        self.killCount = (self.killCount or 0) + 1
        self:ShowAlert("KILLING BLOW: " .. (destName or "?"), 1, 0.2, 0.2, 2)
        SendChatMessage(KILL_EMOTES[math.random(#KILL_EMOTES)], "EMOTE")
    end
end
