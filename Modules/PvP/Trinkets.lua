-- JugoUI Trinket Tracker v2 — ANCHORED to the target/focus unit frames.
-- Shows the PvP trinket/medallion cooldown of your current target and focus
-- (when they are arena opponents) directly at their frames -- nothing floats
-- loose on the screen anymore. Secret-safe via C_PvP duration objects.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local Trinkets = {}
JugoUI.Trinkets = Trinkets

local MAX = 3
local GENERIC_TRINKET_ICON = 133453 -- PvP medallion

local defaults = {
    enabled = true,
    size = 30,
}

Trinkets.slots = {}      -- ["target"/"focus"] = slot frame
Trinkets.arenaIcons = {} -- [arenaIndex] = icon texture (when readable)

function Trinkets:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.trinkets then
        local v = JugoUI.db.profile.trinkets[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

local function GetUF(unit)
    return JugoUI.UnitFrames and JugoUI.UnitFrames.frames and JugoUI.UnitFrames.frames[unit]
end

-- ---- Slot (one per anchor unit) ---------------------------------------------
function Trinkets:GetSlot(unit)
    if self.slots[unit] then return self.slots[unit] end
    local uf = GetUF(unit)
    if not uf then return nil end
    local size = self:GetSetting("size")
    local tr, tg, tb = Util.GetThemeColor()

    local slot = CreateFrame("Frame", "JugoUI_Trinket_" .. unit, uf, "BackdropTemplate")
    slot:SetSize(size, size)
    slot:SetPoint("LEFT", uf, "RIGHT", 6, 0)
    slot:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    slot:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
    slot:SetBackdropBorderColor(Util.IconBorderColor())

    local icon = slot:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture(GENERIC_TRINKET_ICON)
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

-- ---- Logic -------------------------------------------------------------------
-- Which arena opponent is this unit? (UnitIsUnit is secret in arena -> Plain)
local function ArenaIndexOf(unit)
    for i = 1, MAX do
        if Util.Plain(UnitIsUnit(unit, "arena" .. i)) then return i end
    end
    return nil
end

function Trinkets:Update(unit)
    local slot = self:GetSlot(unit)
    if not slot then return end

    if self:GetSetting("enabled") == false
       or not UnitExists(unit)
       or not UnitIsPlayer(unit)
       or not UnitCanAttack("player", unit) then
        slot:Hide()
        return
    end

    local idx = ArenaIndexOf(unit)
    if not idx then
        slot:Hide()
        return
    end

    -- Only show the slot while the trinket is actually on COOLDOWN. When it's
    -- ready there is nothing to track, so we hide it instead of leaving an empty
    -- idle box stuck to the frame (the "komische Vierecke"). A visible box now
    -- means: this opponent has used their trinket -> CC is on the table.
    local dur = (C_PvP and C_PvP.GetArenaCrowdControlDuration)
                and C_PvP.GetArenaCrowdControlDuration("arena" .. idx) or nil
    if dur and slot.cd.SetCooldownFromDurationObject then
        slot.icon:SetTexture(self.arenaIcons[idx] or GENERIC_TRINKET_ICON)
        pcall(slot.cd.SetCooldownFromDurationObject, slot.cd, dur, true)
        slot:Show()
    else
        if slot.cd.Clear then slot.cd:Clear() end
        slot:Hide()
    end
end

function Trinkets:UpdateAll()
    self:Update("target")
    self:Update("focus")
end

function Trinkets:RequestAll()
    if not (C_PvP and C_PvP.RequestCrowdControlSpell) then return end
    for i = 1, MAX do
        if UnitExists("arena" .. i) then
            pcall(C_PvP.RequestCrowdControlSpell, "arena" .. i)
        end
    end
end

function Trinkets:ApplySettings()
    local size = self:GetSetting("size")
    for _, slot in pairs(self.slots) do
        slot:SetSize(size, size)
        slot:SetBackdropBorderColor(Util.IconBorderColor())  -- live flat-style toggle
        Util.StyleCooldownText(slot.cd, size)
    end
    self:UpdateAll()
end

-- Anchored to the unit frames -> nothing to move.
function Trinkets:Unlock()
    print("|cff00cc66JugoUI:|r Trinket-Tracker ist am Target-/Focus-Frame fixiert (nicht verschiebbar).")
end
function Trinkets:Lock() end

-- ---- Init --------------------------------------------------------------------
function Trinkets:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile and GetUF("target")) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    if self:GetSetting("enabled") == false then return end

    self:GetSlot("target")
    self:GetSlot("focus")

    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("PLAYER_TARGET_CHANGED")
    f:RegisterEvent("PLAYER_FOCUS_CHANGED")
    f:RegisterEvent("ARENA_OPPONENT_UPDATE")
    JugoUI.RegEvent(f, "ARENA_COOLDOWNS_UPDATE")            -- not on all flavors
    JugoUI.RegEvent(f, "ARENA_CROWD_CONTROL_SPELL_UPDATE")  -- not on all flavors
    f:SetScript("OnEvent", function(_, event, arg1, arg2)
        if event == "ARENA_CROWD_CONTROL_SPELL_UPDATE" then
            local i = tonumber(arg1 and tostring(arg1):match("^arena(%d)$"))
            local spellID = Util.Plain(arg2)
            if i and spellID and C_Spell and C_Spell.GetSpellTexture then
                local tex = C_Spell.GetSpellTexture(spellID)
                if not Util.IsSecret(tex) then Trinkets.arenaIcons[i] = tex end
            end
            Trinkets:UpdateAll()
        elseif event == "PLAYER_TARGET_CHANGED" then
            Trinkets:Update("target")
        elseif event == "PLAYER_FOCUS_CHANGED" then
            Trinkets:Update("focus")
        elseif event == "ARENA_OPPONENT_UPDATE" then
            Trinkets:RequestAll()
            Trinkets:UpdateAll()
        else -- PEW / ARENA_COOLDOWNS_UPDATE
            C_Timer.After(0.5, function()
                Trinkets:RequestAll()
                Trinkets:UpdateAll()
            end)
        end
    end)
    self.eventFrame = f
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1.2, function() Trinkets:Initialize() end)
end)
