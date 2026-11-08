-- JugoUI DR (Diminishing Returns) Tracker
--
-- Midnight (12.0) has a NATIVE PvP DR system (C_SpellDiminish) that tracks the
-- four PvP DR categories (Stun / Incapacitate / Silence / Disorient) and draws
-- them on the enemy arena frames with Blizzard's SpellDiminishStatusTray. It is
-- the only secret-safe way to show DR: doing it by hand would need the secret
-- spellId of every CC. This module just switches Blizzard's tracker on (and puts
-- the player's own setting back when it is switched off). The CVar is shared
-- with ArenaFrames through JugoUI.PvPKit.RequestDR.

local ADDON_NAME, JugoUI = ...
local Kit = JugoUI.PvPKit

local DRTracker = JugoUI.Core:CreateModule("DRTracker", true)
JugoUI.DRTracker = DRTracker

DRTracker.defaults = { enabled = true }

function DRTracker:OnEnable()
    self.enabled = true
    -- Pre-Midnight clients have no native DR: nothing secret-safe to do.
    self.supported = Kit.DRSupported()
    if not self.supported then return end

    self:Assert()
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "Assert")
end

function DRTracker:OnDisable()
    self.enabled = false
    if self.supported then Kit.RequestDR("DRTracker", false) end
    self.supported = false
end

-- Re-assert after a loading screen; the CVar write itself waits for the end of
-- combat (Kit.RequestDR).
function DRTracker:Assert()
    if not self.supported then return end
    Kit.EnsureDRTrayUI()
    Kit.RequestDR("DRTracker", true)
end

function DRTracker:OnCombatEnd()
    self:Assert()
end

function DRTracker:ApplySettings()
    self:Sync()
end
