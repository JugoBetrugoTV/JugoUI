-- JugoUI Kick Lockout
-- When your TARGET/FOCUS gets interrupted, an icon with the school-lockout
-- timer appears at their frame (below the trinket): "this caster is locked
-- for X seconds" -- your free-cast window. If YOUR interrupt landed, the icon
-- and exact lockout of your own kick spell are used (small tolerance window).

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local KickLockout = {}
JugoUI.KickLockout = KickLockout

local DEFAULT_LOCKOUT = 3
local KICK_ICON = 132219 -- Ability_Kick (rogue Kick)

-- Interrupt spellID -> school lockout duration (seconds)
local LOCKOUT = {
    [1766] = 3, [6552] = 3, [47528] = 3, [183752] = 3, [116705] = 3,
    [96231] = 3, [78675] = 5, [106839] = 3, [147362] = 3, [187707] = 3,
    [2139] = 6, [57994] = 2, [351338] = 3, [132409] = 5, [119910] = 5,
}

local defaults = { enabled = true, size = 26 }

KickLockout.slots = {}
local pendingPlayerKick = nil -- { texture, duration, time }

function KickLockout:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.kicklockout then
        local v = JugoUI.db.profile.kicklockout[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

local function GetUF(unit)
    return JugoUI.UnitFrames and JugoUI.UnitFrames.frames and JugoUI.UnitFrames.frames[unit]
end

function KickLockout:GetSlot(unit)
    if self.slots[unit] then return self.slots[unit] end
    local uf = GetUF(unit)
    if not uf then return nil end
    local size = self:GetSetting("size")

    local slot = CreateFrame("Frame", "JugoUI_KickLockout_" .. unit, uf, "BackdropTemplate")
    slot:SetSize(size, size)
    -- Below the trinket slot when it exists, otherwise right of the frame
    local trinket = JugoUI.Trinkets and JugoUI.Trinkets.slots and JugoUI.Trinkets.slots[unit]
    if trinket then
        slot:SetPoint("TOP", trinket, "BOTTOM", 0, -4)
    else
        slot:SetPoint("LEFT", uf, "RIGHT", 6, -20)
    end
    slot:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    slot:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
    slot:SetBackdropBorderColor(1, 0.2, 0.2, 1)

    local icon = slot:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    slot.icon = icon

    local cd = CreateFrame("Cooldown", nil, slot, "CooldownFrameTemplate")
    cd:SetAllPoints(icon)
    cd:SetDrawEdge(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(cd, size)
    slot.cd = cd

    slot:Hide()
    self.slots[unit] = slot
    return slot
end

function KickLockout:ShowLockout(unit, texture, duration)
    local slot = self:GetSlot(unit)
    if not slot or self:GetSetting("enabled") == false then return end
    slot.icon:SetTexture(texture or KICK_ICON)
    slot.cd:SetCooldown(GetTime(), duration or DEFAULT_LOCKOUT)
    slot:Show()
    if slot._hideTimer then slot._hideTimer:Cancel() end
    slot._hideTimer = C_Timer.NewTimer(duration or DEFAULT_LOCKOUT, function()
        slot:Hide()
    end)
end

local kicked = {} -- anti double-trigger per unit

local function OnUnitEvent(unit, event, ...)
    if unit ~= "target" and unit ~= "focus" then return end

    if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START"
       or event == "UNIT_SPELLCAST_EMPOWER_START" then
        kicked[unit] = false
        return
    end

    local kickedBy
    if event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        kickedBy = select(3, ...)
    elseif event == "UNIT_SPELLCAST_EMPOWER_STOP" then
        kickedBy = select(4, ...)
    end
    if not kickedBy then return end
    if kicked[unit] then return end
    kicked[unit] = true

    -- Only for enemies (your own casts being kicked is a different problem...)
    if not UnitExists(unit) or not UnitCanAttack("player", unit) then return end

    local texture, duration = KICK_ICON, DEFAULT_LOCKOUT
    if pendingPlayerKick and (GetTime() - pendingPlayerKick.time) <= 0.15 then
        texture, duration = pendingPlayerKick.texture, pendingPlayerKick.duration
    end
    KickLockout:ShowLockout(unit, texture, duration)
end

function KickLockout:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile and GetUF("target")) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    if self:GetSetting("enabled") == false then return end

    -- Own interrupt casts: remember texture + exact lockout for 0.15s
    local pf = CreateFrame("Frame")
    pf:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    pf:SetScript("OnEvent", function(_, _, _, _, spellID)
        local sid = Util.Plain(spellID)
        local dur = sid and LOCKOUT[sid]
        if not dur then return end
        local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(sid)
        pendingPlayerKick = { texture = (not Util.IsSecret(tex)) and tex or KICK_ICON,
                              duration = dur, time = GetTime() }
    end)

    local f = CreateFrame("Frame")
    for _, ev in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START",
                          "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_INTERRUPTED",
                          "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_EMPOWER_STOP" }) do
        pcall(f.RegisterUnitEvent, f, ev, "target", "focus")
    end
    f:RegisterEvent("PLAYER_TARGET_CHANGED")
    f:RegisterEvent("PLAYER_FOCUS_CHANGED")
    f:SetScript("OnEvent", function(_, event, unit, ...)
        if event == "PLAYER_TARGET_CHANGED" then
            kicked.target = false
            if self.slots.target then self.slots.target:Hide() end
        elseif event == "PLAYER_FOCUS_CHANGED" then
            kicked.focus = false
            if self.slots.focus then self.slots.focus:Hide() end
        else
            OnUnitEvent(unit, event, ...)
        end
    end)
    self.eventFrame = f
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1.4, function() KickLockout:Initialize() end)
end)
