-- JugoUI PvP Module
-- Future-proof PvP features for WoW 12.0.0+
-- Features: Low health alerts, smart tab targeting, kill/interrupt announces

local ADDON_NAME, JugoUI = ...

local PvP = JugoUI.Core:CreateModule("PvP")
JugoUI.PvP = PvP

JugoUI.Core:RegisterModule("PvP", PvP)

-- Kill announce emotes (random selection)
local KILL_EMOTES = {
    "is on a killing spree!",
    "claims another victim!",
    "shows no mercy!",
    "dominates the battlefield!",
    "can't be stopped!",
    "is unstoppable!",
    "sends another one to the graveyard!",
    "strikes down another foe!",
    "leaves destruction in their wake!",
    "is cleaning house!",
    "proves their worth!",
    "stands victorious!",
}

-- Check if we're in a PvP instance
local function IsInPvPInstance()
    local _, instanceType = IsInInstance()
    return instanceType == "arena" or instanceType == "pvp"
end

-- Check if player is in any PvP situation
local function IsInPvPCombat()
    local _, instanceType = IsInInstance()
    if instanceType == "arena" or instanceType == "pvp" then
        return true
    end
    return UnitIsPVP("player") or UnitIsPVPFreeForAll("player")
end

-- Initialize
function PvP:OnInitialize()
    if not JugoUI.db.profile.pvp then
        JugoUI.db.profile.pvp = {
            -- Low Health Alert Settings
            lowHealthAlert = true,
            lowHealthThreshold = 30,
            lowHealthChannel = "none",      -- "none", "say", "yell", "party", "raid"
            lowHealthTrackFriends = false,
            lowHealthTrackEnemies = true,
            lowHealthTrackSelf = false,
            -- Smart Tab (players only in PvP)
            smartTabEnabled = true,
            -- Announcements
            interruptAnnounce = true,
            interruptChannel = "none",      -- "none", "say", "yell", "party", "raid"
            killAnnounce = true,
        }
    end
    self.db = JugoUI.db.profile.pvp
    self.lowHealthAnnounced = {}
    self.inPvP = false
    self.killCount = 0
end

-- Enable
function PvP:OnEnable()
    self.enabled = true
    self:CreateAlertFrame()
    self:RegisterEvents()
    self:SetupSmartTab()
end

-- Disable
function PvP:OnDisable()
    self.enabled = false
    self:RestoreDefaultTab()
end

-- Apply settings (called when settings change)
function PvP:ApplySettings()
    -- Refresh db reference
    self.db = JugoUI.db.profile.pvp
    if not self.db then return end

    -- Update PvP state and smart tab
    if self.UpdatePvPState then self:UpdatePvPState() end

    if self.db.smartTabEnabled then
        self:SetupSmartTab()
    else
        self:RestoreDefaultTab()
    end
end

-- Create alert frame for notifications
function PvP:CreateAlertFrame()
    if self.alertFrame then return end

    local frame = CreateFrame("Frame", "JugoUI_PvPAlert", UIParent)
    frame:SetSize(400, 50)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -200)
    frame:SetFrameStrata("HIGH")

    local text = frame:CreateFontString(nil, "OVERLAY")
    text:SetFont("Fonts\\FRIZQT__.TTF", 22, "OUTLINE")
    text:SetPoint("CENTER")
    frame.text = text

    frame:Hide()
    self.alertFrame = frame
end

-- Show alert on screen
function PvP:ShowAlert(message, r, g, b, duration)
    if not self.alertFrame then return end

    self.alertFrame.text:SetText(message)
    self.alertFrame.text:SetTextColor(r or 1, g or 1, b or 1)
    self.alertFrame:SetAlpha(1)
    self.alertFrame:Show()

    C_Timer.After(duration or 2, function()
        if self.alertFrame then
            UIFrameFadeOut(self.alertFrame, 0.5, 1, 0)
        end
    end)
end

-- Register events. COMBAT_LOG_EVENT_UNFILTERED is FORBIDDEN in instanced
-- content in 12.0 (this unconditional register was a hidden source of
-- ADDON_ACTION_FORBIDDEN errors in arena/M+) -- it is now restriction-aware,
-- same pattern as FCT: registered only in the open world, dropped the moment
-- restricted content activates.
function PvP:UpdateCombatLogRegistration()
    -- TRUE no-op: even UnregisterEvent for COMBAT_LOG_EVENT_UNFILTERED trips
    -- ADDON_ACTION_FORBIDDEN in 12.0 restricted content, and we never register
    -- it -- so this must do NOTHING. Combat-log extras (kill announce) stay off.
end

function PvP:RegisterEvents()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    f:RegisterEvent("UNIT_HEALTH")
    pcall(f.RegisterEvent, f, "ADDON_RESTRICTION_STATE_CHANGED")

    f:SetScript("OnEvent", function(_, event, ...)
        if not self.enabled then return end

        if event == "COMBAT_LOG_EVENT_UNFILTERED" then
            self:ProcessCombatLog(CombatLogGetCurrentEventInfo())
        elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
            self:UpdateCombatLogRegistration()
        elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
            C_Timer.After(1, function()
                self:UpdatePvPState()
                self:UpdateSmartTab()
                self:UpdateCombatLogRegistration()
            end)
        elseif event == "UNIT_HEALTH" then
            self:CheckLowHealth(...)
        end
    end)
    self.eventFrame = f
    C_Timer.After(3, function() self:UpdateCombatLogRegistration() end)
end

-- Update PvP state
function PvP:UpdatePvPState()
    if not self.enabled then return end
    self.inPvP = IsInPvPCombat()
    if self.lowHealthAnnounced then
        wipe(self.lowHealthAnnounced)
    else
        self.lowHealthAnnounced = {}
    end
    self.killCount = 0
end

-- Process combat log for announcements
function PvP:ProcessCombatLog(...)
    if not self.db then return end
    local timestamp, subEvent, hideCaster, sourceGUID, sourceName, sourceFlags = ...

    -- Interrupt announce (self only)
    if subEvent == "SPELL_INTERRUPT" and self.db.interruptAnnounce then
        if sourceGUID == UnitGUID("player") then
            local extraSpellName = select(16, ...)
            local destName = select(9, ...)

            -- Show visual alert
            self:ShowAlert("Interrupted: " .. (extraSpellName or "spell"), 0, 1, 0.5, 1.5)

            -- Send chat message if configured
            local channel = self.db.interruptChannel
            if channel and channel ~= "none" then
                local msg = "Interrupted " .. (destName or "enemy") .. "'s " .. (extraSpellName or "spell") .. "!"
                if channel == "party" and IsInGroup() then
                    SendChatMessage(msg, "PARTY")
                elseif channel == "raid" and IsInRaid() then
                    SendChatMessage(msg, "RAID")
                elseif channel == "yell" then
                    SendChatMessage(msg, "YELL")
                elseif channel == "say" then
                    SendChatMessage(msg, "SAY")
                end
            end
        end
    end

    -- Kill announce with /me emote
    if subEvent == "PARTY_KILL" and self.db.killAnnounce then
        local destName = select(9, ...)
        if sourceGUID == UnitGUID("player") then
            self.killCount = (self.killCount or 0) + 1

            -- Show visual alert
            self:ShowAlert("KILLING BLOW: " .. destName, 1, 0.2, 0.2, 2)

            -- Send random /me emote
            local emote = KILL_EMOTES[math.random(#KILL_EMOTES)]
            SendChatMessage(emote, "EMOTE")
        end
    end
end

-- Check low health and announce
function PvP:CheckLowHealth(unit)
    if not self.db or not self.db.lowHealthAlert then return end
    if not UnitExists(unit) or not UnitIsPlayer(unit) then return end

    -- Determine if we should track this unit
    local shouldTrack = false
    local unitName = UnitName(unit)
    local isPlayer = UnitIsUnit(unit, "player")
    local isFriend = UnitIsFriend("player", unit)
    local isEnemy = UnitIsEnemy("player", unit)

    if isPlayer and self.db.lowHealthTrackSelf then
        shouldTrack = true
    elseif isFriend and not isPlayer and self.db.lowHealthTrackFriends then
        shouldTrack = true
    elseif isEnemy and self.db.lowHealthTrackEnemies then
        shouldTrack = true
    end

    if not shouldTrack then return end

    -- UnitHealth is a secret value during arenas / encounters; it can't be
    -- read into a percentage there, so skip the low-HP check in that case.
    local frac = JugoUI.Util.SafeFraction(UnitHealth(unit), UnitHealthMax(unit))
    if not frac then return end
    local healthPct = frac * 100
    if healthPct <= self.db.lowHealthThreshold then
        local guid = UnitGUID(unit)
        if not self.lowHealthAnnounced[guid] then
            self.lowHealthAnnounced[guid] = true

            -- Determine message based on who it is
            local message
            local alertColor = {1, 0.8, 0}
            if isPlayer then
                message = "YOU ARE LOW HP!"
                alertColor = {1, 0.2, 0.2}
            elseif isFriend then
                message = unitName .. " (FRIENDLY) LOW HP!"
                alertColor = {0.2, 0.8, 1}
            else
                message = unitName .. " LOW HP!"
                alertColor = {1, 0.5, 0}
            end

            -- Show visual alert
            self:ShowAlert(message, alertColor[1], alertColor[2], alertColor[3], 1.5)

            -- Send chat message if configured
            local channel = self.db.lowHealthChannel
            if channel and channel ~= "none" then
                local chatMsg = "Low HP: " .. unitName .. " (" .. math.floor(healthPct) .. "%)"
                if channel == "party" and IsInGroup() then
                    SendChatMessage(chatMsg, "PARTY")
                elseif channel == "raid" and IsInRaid() then
                    SendChatMessage(chatMsg, "RAID")
                elseif channel == "yell" then
                    SendChatMessage(chatMsg, "YELL")
                elseif channel == "say" then
                    SendChatMessage(chatMsg, "SAY")
                end
            end

            -- Reset after 10 seconds
            C_Timer.After(10, function()
                self.lowHealthAnnounced[guid] = nil
            end)
        end
    end
end

-- Smart Tab Targeting: Only target players in PvP
function PvP:SetupSmartTab()
    if not self.db or not self.db.smartTabEnabled then return end

    if not self.tabFrame then
        self.tabFrame = CreateFrame("Frame")
        self.tabFrame.lastTarget = nil
        self.tabFrame.checkNext = false
        self.tabFrame:SetScript("OnUpdate", function(f, elapsed)
            if not f.checkNext then return end
            if not self.inPvP or not self.db.smartTabEnabled then
                f.checkNext = false
                return
            end

            local currentTarget = UnitGUID("target")
            if currentTarget and currentTarget ~= f.lastTarget then
                f.lastTarget = currentTarget

                if IsInPvPInstance() then
                    if UnitExists("target") and not UnitIsPlayer("target") then
                        TargetNearestEnemy()
                    else
                        f.checkNext = false
                    end
                else
                    f.checkNext = false
                end
            end
        end)
    end
end

-- Update smart tab based on zone
function PvP:UpdateSmartTab()
    if not self.tabFrame then return end

    if IsInPvPInstance() and self.db.smartTabEnabled then
        self.tabFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
        self.tabFrame:SetScript("OnEvent", function(f)
            if self.db.smartTabEnabled and IsInPvPInstance() then
                f.checkNext = true
            end
        end)
    else
        self.tabFrame:UnregisterAllEvents()
        self.tabFrame.checkNext = false
    end
end

-- Restore default tab behavior
function PvP:RestoreDefaultTab()
    if self.tabFrame then
        self.tabFrame:UnregisterAllEvents()
        self.tabFrame.checkNext = false
    end
end

