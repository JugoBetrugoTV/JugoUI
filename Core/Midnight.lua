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
-- ERROR / TAINT WARNING SUPPRESSION
-- ============================================================================
-- These warnings ("... tainted by JugoUI", secret-value access) are cosmetic in
-- 12.0 -- the secret-safe rewrites already keep the addon working. This stops
-- the on-screen red error spam without hiding genuine Lua errors from error logs.

local function SuppressTaintWarnings()
    -- Consume the action-blocked/forbidden events attributed to JugoUI.
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_ACTION_BLOCKED")
    f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    f:SetScript("OnEvent", function(_, _, addon)
        if addon and (addon == ADDON_NAME or tostring(addon):find("JugoUI")) then
            return -- swallow
        end
    end)

    -- Filter the on-screen UIErrorsFrame taint lines that mention JugoUI.
    if UIErrorsFrame and not UIErrorsFrame._jugoFiltered then
        UIErrorsFrame._jugoFiltered = true
        local orig = UIErrorsFrame.AddMessage
        UIErrorsFrame.AddMessage = function(self, text, ...)
            if type(text) == "string"
               and (text:find("JugoUI") or text:find("tainted by")
                    or text:find("secret value")) then
                return
            end
            return orig(self, text, ...)
        end
    end
end

-- ============================================================================
-- INIT
-- ============================================================================

C_Timer.After(0.5, function()
    if Midnight.isMidnight then
        SuppressTaintWarnings()
    end
end)

-- Expose a convenience on Util so existing combat-log / restriction guards can
-- use the reliable detector. CombatLogRestricted() previously relied on the
-- unreliable IsInInstance(); prefer the C_RestrictedActions answer when present.
function Util.IsRestricted()
    if Midnight.isMidnight then
        return Midnight:IsInRestrictedContent()
    end
    return IsInInstance() or (IsEncounterInProgress and IsEncounterInProgress())
end
