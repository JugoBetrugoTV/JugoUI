-- JugoUI Compat -- defensive API polyfills so the addon can load on the Classic
-- flavors (Classic Era / TBC / MoP / Cata / Wrath / WoW Forever) which lack some retail APIs.
--
-- RULE: this file never writes into Blizzard's tables or globals. A function we put into
-- C_Spell / C_UnitAuras or a global such as GetSpecialization is an INSECURE function that
-- Blizzard's own (secure) code finds and calls; from then on that code runs tainted by JugoUI,
-- and in Midnight-era clients a tainted secure path throws ("attempt to compare ... a secret
-- number value, while execution tainted by 'JugoUI'", ADDON_ACTION_FORBIDDEN on protected calls).
-- Instead the polyfills live in our own tables and modules reach them through proxies:
--     JugoUI.CSpell     C_Spell, plus the shims below where the client has no such function
--     JugoUI.SafeAuras  C_UnitAuras (Utilities.lua), same idea, wrapped against secret errors
--     JugoUI.API        small helpers (GetSpecialization ...)

local ADDON_NAME, JugoUI = ...

-- Safe event registration: skip events that don't exist on this client instead
-- of throwing (an unknown event aborts the whole RegisterEvents function ->
-- e.g. green, never-updated unit frames). Available on every flavor.
function JugoUI.RegEvent(frame, event)
    if C_EventUtils and C_EventUtils.IsEventValid then
        if not C_EventUtils.IsEventValid(event) then return false end
    end
    local ok = pcall(frame.RegisterEvent, frame, event)
    return ok
end

JugoUI.SpellShims = {}
JugoUI.AuraShims = {}

-- A read-only view of Blizzard's table `realName`: its own functions first, our shims for the
-- ones the client lacks. Nothing is ever assigned into the real table.
local function View(realName, shims)
    return setmetatable({}, {
        __index = function(_, key)
            local real = _G[realName]
            local value = real and real[key]
            if value ~= nil then return value end
            return shims[key]
        end,
        __newindex = function() error("JugoUI." .. realName .. " view is read-only", 2) end,
    })
end
JugoUI.CSpell = View("C_Spell", JugoUI.SpellShims)

JugoUI.API = JugoUI.API or {}
-- Specs do not exist on Classic Era / WoW Forever: nil instead of an error.
function JugoUI.API.GetSpecialization()
    if _G.GetSpecialization then return _G.GetSpecialization() end
    return nil
end
function JugoUI.API.GetSpecializationInfo(index)
    if _G.GetSpecializationInfo then return _G.GetSpecializationInfo(index) end
    return nil
end

-- Nothing further to polyfill on modern retail.
if JugoUI.IS_MAINLINE then return end

-- ---------------------------------------------------------------------------
-- C_Spell: Classic exposes the old globals GetSpellTexture/Info/Charges
-- ---------------------------------------------------------------------------
local SS = JugoUI.SpellShims
if _G.GetSpellTexture then
    SS.GetSpellTexture = function(id) return GetSpellTexture(id) end
end
if _G.GetSpellInfo then
    SS.GetSpellName = function(id) return (GetSpellInfo(id)) end
    SS.GetSpellInfo = function(id)
        local name, _, icon, castTime, minRange, maxRange, spellID = GetSpellInfo(id)
        if not name then return nil end
        return { name = name, iconID = icon, castTime = castTime,
                 minRange = minRange, maxRange = maxRange, spellID = spellID or id }
    end
end
if _G.GetSpellCharges then
    SS.GetSpellCharges = function(id)
        local cur, max, start, dur, rate = GetSpellCharges(id)
        if cur == nil then return nil end
        return { currentCharges = cur, maxCharges = max, cooldownStartTime = start,
                 cooldownDuration = dur, chargeModRate = rate }
    end
end
if _G.GetSpellCooldown then
    SS.GetSpellCooldown = function(id)
        local start, dur, enabled, rate = GetSpellCooldown(id)
        return { startTime = start, duration = dur, isEnabled = enabled, modRate = rate }
    end
end

-- ---------------------------------------------------------------------------
-- C_UnitAuras: Classic uses the old UnitAura(unit, index, filter) API.
-- (Reached through JugoUI.SafeAuras, which prefers the client's own functions.)
-- ---------------------------------------------------------------------------
local AS = JugoUI.AuraShims

local function packAura(unit, index, filter)
    if not _G.UnitAura then return nil end
    local name, icon, count, dispelType, duration, expirationTime, source,
          isStealable, _, spellId = UnitAura(unit, index, filter)
    if not name then return nil end
    return {
        name = name, icon = icon, applications = count or 0, charges = count or 0,
        dispelName = dispelType, duration = duration, expirationTime = expirationTime,
        sourceUnit = source, isStealable = isStealable, spellId = spellId,
        isHarmful = (filter == "HARMFUL"), isHelpful = (filter == "HELPFUL"),
        auraInstanceID = nil,
    }
end

AS.GetBuffDataByIndex = function(unit, i, filter) return packAura(unit, i, filter or "HELPFUL") end
AS.GetDebuffDataByIndex = function(unit, i, filter) return packAura(unit, i, filter or "HARMFUL") end
AS.GetAuraDataByIndex = function(unit, i, filter) return packAura(unit, i, filter or "HELPFUL") end

local function bySpellID(unit, spellID)
    for _, fl in ipairs({ "HELPFUL", "HARMFUL" }) do
        for i = 1, 40 do
            local a = packAura(unit, i, fl)
            if not a then break end
            if a.spellId == spellID then return a end
        end
    end
    return nil
end
AS.GetPlayerAuraBySpellID = function(spellID) return bySpellID("player", spellID) end
AS.GetUnitAuraBySpellID = function(unit, spellID) return bySpellID(unit, spellID) end

JugoUI._compatLoaded = true
