-- JugoUI Kick Lockout
-- When your TARGET / FOCUS gets interrupted, an icon with the school-lockout
-- timer appears at their frame (below the trinket): "this caster is locked for X
-- seconds" -- your free-cast window. If YOUR interrupt landed, the icon and the
-- exact lockout of your own kick spell are used (small tolerance window).

local ADDON_NAME, JugoUI = ...
local C_Spell = JugoUI.CSpell   -- never the global: see Core/Compat.lua
local Util = JugoUI.Util
local Kit = JugoUI.PvPKit

local KickLockout = JugoUI.Core:CreateModule("KickLockout", true)
JugoUI.KickLockout = KickLockout

KickLockout.defaults = { enabled = true, size = 26 }

local DEFAULT_LOCKOUT = 3
local KICK_ICON = 132219 -- Ability_Kick (rogue Kick)
local OWN_KICK_WINDOW = 0.15

-- Interrupt spellID -> school lockout duration (seconds)
local LOCKOUT = {
    [1766] = 3, [6552] = 3, [47528] = 3, [183752] = 3, [116705] = 3,
    [96231] = 3, [78675] = 5, [106839] = 3, [147362] = 3, [187707] = 3,
    [2139] = 6, [57994] = 2, [351338] = 3, [132409] = 5, [119910] = 5,
}

local UNITS = { "target", "focus" }
local CAST_START = {
    UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_EMPOWER_START = true,
}
-- event -> index (after the unit) of the "interrupted by" argument
local CAST_KICKED = {
    UNIT_SPELLCAST_INTERRUPTED = 3, UNIT_SPELLCAST_CHANNEL_STOP = 3, UNIT_SPELLCAST_EMPOWER_STOP = 4,
}

KickLockout.slots = {}
local kicked = {}            -- unit -> true once this cast's interrupt was shown
local pendingPlayerKick      -- { texture, duration, time }

-- ---- slots -----------------------------------------------------------------------------------------------------------------
-- Below the trinket slot when it exists, otherwise right of the frame.
local function Place(slot, unit, uf)
    slot:ClearAllPoints()
    local trinket = JugoUI.Trinkets and JugoUI.Trinkets.slots and JugoUI.Trinkets.slots[unit]
    if trinket then
        slot:SetPoint("TOP", trinket, "BOTTOM", 0, -4)
    else
        slot:SetPoint("LEFT", uf, "RIGHT", 6, -20)
    end
end

function KickLockout:GetSlot(unit)
    if self.slots[unit] then return self.slots[unit] end
    local uf = Kit.UnitFrame(unit)
    if not uf then return nil end

    local slot = Kit.CreateIconSlot(uf, "JugoUI_KickLockout_" .. unit, self:GetSetting("size"), { 1, 0.2, 0.2, 1 })
    slot.unit = unit
    Place(slot, unit, uf)
    self.slots[unit] = slot
    return slot
end

function KickLockout:HideSlot(unit)
    local slot = self.slots[unit]
    if not slot then return end
    slot.token = (slot.token or 0) + 1       -- invalidates a pending hide timer
    slot:Hide()
end

function KickLockout:ShowLockout(unit, texture, duration)
    local slot = self:GetSlot(unit)
    if not slot or not self.active then return end
    duration = duration or DEFAULT_LOCKOUT

    Place(slot, unit, slot:GetParent())
    slot.icon:SetTexture(texture or KICK_ICON)
    slot.cd:SetCooldown(GetTime(), duration)
    slot:Show()

    slot.token = (slot.token or 0) + 1
    local token = slot.token
    C_Timer.After(duration, function()
        if slot.token == token then slot:Hide() end
    end)
end

-- ---- events ---------------------------------------------------------------------------------------------------------------
function KickLockout:OnUnitCast(event, unit, ...)
    if not self.active then return end
    if CAST_START[event] then
        kicked[unit] = false
        return
    end

    local byIndex = CAST_KICKED[event]
    local kickedBy = byIndex and select(byIndex, ...)
    if not kickedBy then return end
    if kicked[unit] then return end
    kicked[unit] = true

    -- Enemies only: your own casts being kicked is a different problem.
    if not UnitExists(unit) or not UnitCanAttack("player", unit) then return end

    local texture, duration = KICK_ICON, DEFAULT_LOCKOUT
    if pendingPlayerKick and (GetTime() - pendingPlayerKick.time) <= OWN_KICK_WINDOW then
        texture, duration = pendingPlayerKick.texture, pendingPlayerKick.duration
    end
    self:ShowLockout(unit, texture, duration)
end

-- Own interrupt casts: remember texture + exact lockout for a moment.
function KickLockout:OnPlayerCast(_, _, _, spellID)
    local id = Util.Plain(spellID)
    local duration = id and LOCKOUT[id]
    if not duration then return end
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
    pendingPlayerKick = {
        texture = (tex and not Util.IsSecret(tex)) and tex or KICK_ICON,
        duration = duration,
        time = GetTime(),
    }
end

function KickLockout:OnTarget()
    kicked.target = false
    self:HideSlot("target")
end

function KickLockout:OnFocus()
    kicked.focus = false
    self:HideSlot("focus")
end

function KickLockout:OnModuleEnabled(_, name)
    if name == "UnitFrames" and self.active then self:ApplySettings() end
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------------
function KickLockout:OnEnable()
    self.enabled = true
    self.active = true
    for _, unit in ipairs(UNITS) do self:GetSlot(unit) end

    -- target / focus casts and the player's own successful casts, nothing else
    local events = {}
    for event in pairs(CAST_START) do events[#events + 1] = event end
    for event in pairs(CAST_KICKED) do events[#events + 1] = event end
    self.castFrame = Kit.UnitEventFrame(self.castFrame, events, UNITS, function(_, event, unit, ...)
        KickLockout:OnUnitCast(event, unit, ...)
    end)
    self.playerFrame = Kit.UnitEventFrame(self.playerFrame, { "UNIT_SPELLCAST_SUCCEEDED" }, { "player" },
        function(_, event, ...) KickLockout:OnPlayerCast(event, ...) end)

    self:RegisterEvent("PLAYER_TARGET_CHANGED", "OnTarget")
    self:RegisterEvent("PLAYER_FOCUS_CHANGED", "OnFocus")
    self:RegisterMessage("JUGOUI_MODULE_ENABLED", "OnModuleEnabled")
end

function KickLockout:OnDisable()
    self.enabled = false
    self.active = false
    if self.castFrame then self.castFrame:UnregisterAllEvents() end
    if self.playerFrame then self.playerFrame:UnregisterAllEvents() end
    pendingPlayerKick = nil
    wipe(kicked)
    for _, unit in ipairs(UNITS) do self:HideSlot(unit) end
end

function KickLockout:ApplySettings()
    if not self:Sync() or not self.active then return end
    local size = self:GetSetting("size")
    for _, unit in ipairs(UNITS) do
        local slot = self:GetSlot(unit)
        if slot then Kit.SetIconSlotSize(slot, size) end
    end
end

function KickLockout:OnUpdate()
    self:ApplySettings()
end
