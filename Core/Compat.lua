-- JugoUI Compat — defensive API polyfills so the addon can load on the Classic
-- flavors (Classic Era 1.15 / TBC 2.5 / MoP 5.5) which lack many retail-12.0
-- APIs. RULE: only fill a gap when the API is MISSING; never override an
-- existing one. On modern retail every function below already exists, so this
-- file is a complete no-op there and cannot change retail behaviour.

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

-- Nothing further to polyfill on modern retail.
if JugoUI.IS_MAINLINE then return end

-- ---------------------------------------------------------------------------
-- C_Spell.* (Classic exposes the old globals GetSpellTexture/Info/Charges)
-- ---------------------------------------------------------------------------
_G.C_Spell = _G.C_Spell or {}
local CS = _G.C_Spell
if not CS.GetSpellTexture and _G.GetSpellTexture then
    CS.GetSpellTexture = function(id) return GetSpellTexture(id) end
end
if not CS.GetSpellName and _G.GetSpellInfo then
    CS.GetSpellName = function(id) return (GetSpellInfo(id)) end
end
if not CS.GetSpellInfo and _G.GetSpellInfo then
    CS.GetSpellInfo = function(id)
        local name, _, icon, castTime, minRange, maxRange, spellID = GetSpellInfo(id)
        if not name then return nil end
        return { name = name, iconID = icon, castTime = castTime,
                 minRange = minRange, maxRange = maxRange, spellID = spellID or id }
    end
end
if not CS.GetSpellCharges and _G.GetSpellCharges then
    CS.GetSpellCharges = function(id)
        local cur, max, start, dur, rate = GetSpellCharges(id)
        if cur == nil then return nil end
        return { currentCharges = cur, maxCharges = max, cooldownStartTime = start,
                 cooldownDuration = dur, chargeModRate = rate }
    end
end
if not CS.GetSpellCooldown and _G.GetSpellCooldown then
    CS.GetSpellCooldown = function(id)
        local start, dur, enabled, rate = GetSpellCooldown(id)
        return { startTime = start, duration = dur, isEnabled = enabled, modRate = rate }
    end
end

-- ---------------------------------------------------------------------------
-- C_UnitAuras.* — Classic uses the old UnitAura(unit, index, filter) API.
-- ---------------------------------------------------------------------------
_G.C_UnitAuras = _G.C_UnitAuras or {}
local CUA = _G.C_UnitAuras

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

if not CUA.GetBuffDataByIndex then
    CUA.GetBuffDataByIndex = function(unit, i, filter) return packAura(unit, i, filter or "HELPFUL") end
end
if not CUA.GetDebuffDataByIndex then
    CUA.GetDebuffDataByIndex = function(unit, i, filter) return packAura(unit, i, filter or "HARMFUL") end
end
if not CUA.GetAuraDataByIndex then
    CUA.GetAuraDataByIndex = function(unit, i, filter) return packAura(unit, i, filter or "HELPFUL") end
end
if not CUA.GetPlayerAuraBySpellID then
    CUA.GetPlayerAuraBySpellID = function(spellID)
        for _, fl in ipairs({ "HELPFUL", "HARMFUL" }) do
            for i = 1, 40 do
                local a = packAura("player", i, fl)
                if not a then break end
                if a.spellId == spellID then return a end
            end
        end
        return nil
    end
end
if not CUA.GetUnitAuraBySpellID then
    CUA.GetUnitAuraBySpellID = function(unit, spellID)
        for _, fl in ipairs({ "HELPFUL", "HARMFUL" }) do
            for i = 1, 40 do
                local a = packAura(unit, i, fl)
                if not a then break end
                if a.spellId == spellID then return a end
            end
        end
        return nil
    end
end

-- ---------------------------------------------------------------------------
-- Misc small gaps. Add more here as Classic errors surface (per client).
-- ---------------------------------------------------------------------------
-- Specs don't exist on Classic Era; provide a harmless stub so spec lookups
-- (used by some PvE/PvP modules) just return nil instead of erroring.
if not _G.GetSpecialization then
    _G.GetSpecialization = function() return nil end
end
if not _G.GetSpecializationInfo then
    _G.GetSpecializationInfo = function() return nil end
end

JugoUI._compatLoaded = true
