-- Core/Midnight.lua
-- 12.0 "Midnight" compatibility: reliable restricted-content detection and
-- suppression of the cosmetic taint/secret-value warnings JugoUI can trigger.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local Midnight = {}
JugoUI.Midnight = Midnight

-- ============================================================================
-- DETECTION
-- ============================================================================

local gameVersion = select(1, GetBuildInfo())
Midnight.isMidnight = (gameVersion and gameVersion:match("^12") ~= nil) or false
if not Midnight.isMidnight then
    Midnight.isMidnight = (C_RestrictedActions ~= nil
        and C_RestrictedActions.IsAddOnRestrictionActive ~= nil)
end

-- Is the client currently in restricted content (arena match incl. Solo Shuffle,
-- rated BG, encounter, M+)? This is the RELIABLE check -- IsInInstance() is stale
-- in Solo Shuffle, which is exactly what made the old combat-log guards fail.
function Midnight:IsInRestrictedContent()
    if not self.isMidnight then return false end
    if not C_RestrictedActions or not C_RestrictedActions.IsAddOnRestrictionActive then
        return false
    end
    local t = Enum and Enum.AddOnRestrictionType
    if not t then return false end
    local ok, pvp = pcall(C_RestrictedActions.IsAddOnRestrictionActive, t.PvPMatch)
    if ok and pvp then return true end
    local ok2, combat = pcall(C_RestrictedActions.IsAddOnRestrictionActive, t.Combat)
    if ok2 and combat then return true end
    return false
end

-- ============================================================================
-- (no taint "suppression")
-- ============================================================================
-- Older versions replaced UIErrorsFrame.AddMessage with a filtering function to hide
-- "... tainted by JugoUI" lines. That is itself a taint source: Blizzard's secure code calls
-- UIErrorsFrame:AddMessage after almost every failed click or key press, ran our insecure function,
-- and every protected call after it in the same code path was then blocked
-- ("JugoUI has been blocked from an action only available to the Blizzard UI" on each click and
-- each key that opens a window or uses an action bar). Nothing is put into Blizzard's tables or
-- frames any more; blocked-action events are only recorded (Core/ErrorLog.lua).

-- Expose a convenience on Util so existing combat-log / restriction guards can
-- use the reliable detector. CombatLogRestricted() previously relied on the
-- unreliable IsInInstance(); prefer the C_RestrictedActions answer when present.
function Util.IsRestricted()
    if Midnight.isMidnight then
        return Midnight:IsInRestrictedContent()
    end
    return IsInInstance() or (IsEncounterInProgress and IsEncounterInProgress())
end
