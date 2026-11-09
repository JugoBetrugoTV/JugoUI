-- JugoUI Party Cooldowns (MiniCC-style)
-- Tracks important defensive / external / immunity / utility cooldowns of your
-- GROUP members and shows them as a small icon row on each member's JugoUI raid
-- frame. Only active in small groups (<= partyCDMax, default 10), not in big raids.
--
-- Detection is UNIT_SPELLCAST_SUCCEEDED, NOT the combat log: registering
-- COMBAT_LOG_EVENT_UNFILTERED is a protected action in 12.0.7 and throws
-- ADDON_ACTION_FORBIDDEN. Friendly cast spell IDs are readable, so this is both
-- safe and accurate.
--
-- The options live in the raidframes profile section (it is a raid-frame
-- feature); the module's own on/off flag is `partycooldowns.enabled`.

local ADDON_NAME, JugoUI = ...
local C_Spell = JugoUI.CSpell   -- never the global: see Core/Compat.lua
local Util = JugoUI.Util

local PartyCD = JugoUI.Core:CreateModule("PartyCooldowns", true)
JugoUI.PartyCooldowns = PartyCD

PartyCD.defaults = { enabled = true }

local MAX_ICONS = 5
local TICK = 0.5
local OPTIONS = { showPartyCooldowns = true, partyCDSize = 18, partyCDMax = 10 }

local ownGetSetting = PartyCD.GetSetting        -- the Core's version: own section ("enabled")

function PartyCD:GetSetting(key, default)
    if OPTIONS[key] == nil then return ownGetSetting(self, key, default) end
    local db = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.raidframes
    if db and db[key] ~= nil then return db[key] end
    return OPTIONS[key]
end

-- spellID -> base cooldown (seconds). Curated set of the major group cooldowns
-- (modern Retail). Talents shift some of these; base values are good enough for
-- a "roughly ready" indicator. Icons come live from C_Spell.GetSpellTexture.
local COOLDOWNS = {
    -- Warrior
    [871]=240, [12975]=180, [118038]=180, [97462]=180, [23920]=25,
    -- Paladin
    [642]=300, [633]=600, [498]=60, [31850]=120, [86659]=300, [1022]=300,
    [6940]=120, [204018]=180, [31821]=180, [1044]=25,
    -- Death Knight
    [48792]=180, [48707]=60, [55233]=90, [51052]=120, [49028]=120,
    -- Hunter
    [186265]=180, [109304]=120, [264735]=180,
    -- Rogue
    [31224]=120, [5277]=120, [1966]=15,
    -- Priest
    [33206]=180, [62618]=180, [47788]=180, [19236]=90, [47585]=120, [64843]=180,
    -- Shaman
    [108271]=90, [98008]=180, [108280]=180, [114052]=180, [198838]=60,
    -- Mage
    [45438]=240, [110959]=120, [342245]=60, [235313]=25, [11426]=25,
    -- Warlock
    [104773]=180, [108416]=60, [110913]=120,
    -- Monk
    [115203]=180, [122470]=90, [116849]=120, [115310]=180, [122278]=120,
    -- Druid
    [61336]=180, [22812]=60, [740]=180, [102342]=90, [106898]=60, [102558]=180,
    -- Demon Hunter
    [198589]=60, [196555]=180, [196718]=300, [187827]=120,
    -- Evoker
    [363916]=90, [374348]=90, [374227]=120, [357170]=180, [370960]=120,
    -- Immunities / lust / battle res / utility
    [2825]=300, [32182]=300, [80353]=300, [90355]=300, [264667]=300, [390386]=300,
    [20484]=600, [61999]=600, [20707]=600, [391054]=600, [29166]=180,
}

PartyCD.active = {}     -- guid -> { [spellID] = { start, dur, icon } }
PartyCD.rows = {}       -- set of created icon rows (for HideAll)

-- Show only in small groups: solo (0 members) and big raids are skipped.
function PartyCD:InScope()
    if not self.running or self:GetSetting("showPartyCooldowns") == false then return false end
    local n = GetNumGroupMembers() or 0
    return n > 0 and n <= (self:GetSetting("partyCDMax") or 10)
end

-- ---- raid frame lookup --------------------------------------------------------------
function PartyCD:FrameForGUID(guid)
    local RF = JugoUI.RaidFrames
    if not RF then return nil end
    local frames = IsInRaid() and RF.raidFrames or RF.partyFrames
    if not frames then return nil end
    for _, f in pairs(frames) do
        if f and f.unit and f:IsShown() and Util.Plain(UnitGUID(f.unit)) == guid then
            return f
        end
    end
    return nil
end

-- ---- icon rows --------------------------------------------------------------------------
function PartyCD:EnsureRow(frame)
    if frame.jugoCDRow then return frame.jugoCDRow end
    local row = CreateFrame("Frame", nil, frame)
    row:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 2)
    row:SetFrameLevel(frame:GetFrameLevel() + 8)
    row.icons = {}
    frame.jugoCDRow = row
    self.rows[row] = true
    return row
end

function PartyCD:AcquireIcon(row, i)
    if row.icons[i] then return row.icons[i] end
    local size = self:GetSetting("partyCDSize")
    local ic = CreateFrame("Frame", nil, row, "BackdropTemplate")
    ic:SetSize(size, size)
    ic:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = JugoUI.Px(1) })
    ic:SetBackdropBorderColor(unpack(JugoUI.Surface.ring))
    ic.tex = ic:CreateTexture(nil, "ARTWORK")
    ic.tex:SetPoint("TOPLEFT", 1, -1)
    ic.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    ic.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local cd = CreateFrame("Cooldown", nil, ic, "CooldownFrameTemplate")
    cd:SetAllPoints(ic.tex)
    cd:SetDrawEdge(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    if Util.StyleCooldownText then Util.StyleCooldownText(cd, size) end
    ic.cd = cd
    ic:Hide()
    row.icons[i] = ic
    return ic
end

function PartyCD:HideAll()
    for row in pairs(self.rows) do
        for _, ic in ipairs(row.icons) do ic:Hide() end
    end
end

-- Cooldowns of one member, oldest first (a stable order, unlike pairs()).
local function SortedSpells(spells)
    local list = {}
    for spellID, info in pairs(spells) do
        list[#list + 1] = { id = spellID, info = info }
    end
    table.sort(list, function(a, b)
        if a.info.start ~= b.info.start then return a.info.start < b.info.start end
        return a.id < b.id
    end)
    return list
end

-- ---- refresh --------------------------------------------------------------------------------
function PartyCD:Prune()
    local now = GetTime()
    for guid, spells in pairs(self.active) do
        for spellID, info in pairs(spells) do
            if now >= info.start + info.dur then spells[spellID] = nil end
        end
        if not next(spells) then self.active[guid] = nil end
    end
end

function PartyCD:Refresh()
    self:HideAll()
    if not self:InScope() then
        self:StopTicker()
        return
    end
    self:Prune()

    local size = self:GetSetting("partyCDSize")
    for guid, spells in pairs(self.active) do
        local frame = self:FrameForGUID(guid)
        if frame then
            local row = self:EnsureRow(frame)
            for i, entry in ipairs(SortedSpells(spells)) do
                if i > MAX_ICONS then break end
                local ic = self:AcquireIcon(row, i)
                ic:SetSize(size, size)
                ic:ClearAllPoints()
                ic:SetPoint("LEFT", row, "LEFT", (i - 1) * (size + 2), 0)
                ic.tex:SetTexture(entry.info.icon or 134400)
                ic.cd:SetCooldown(entry.info.start, entry.info.dur)
                ic:Show()
            end
        end
    end

    if next(self.active) then self:StartTicker() else self:StopTicker() end
end

-- The ticker (prune + follow recycled raid frames) runs only while a cooldown
-- is actually being shown.
function PartyCD:StartTicker()
    if self.ticker then return end
    self.ticker = C_Timer.NewTicker(TICK, function() self:Refresh() end)
end

function PartyCD:StopTicker()
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
end

-- ---- events ---------------------------------------------------------------------------------------
function PartyCD:OnCast(_, unit, _, spellID)
    if not self:InScope() or not unit or Util.IsSecret(unit) then return end
    if not (unit == "player" or unit:match("^party%d$") or unit:match("^raid%d+$")) then return end
    spellID = Util.Plain(spellID)
    local cd = spellID and COOLDOWNS[spellID]
    if not cd then return end
    local guid = Util.Plain(UnitGUID(unit))
    if not guid then return end

    self.active[guid] = self.active[guid] or {}
    local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
    self.active[guid][spellID] = { start = GetTime(), dur = cd, icon = icon }
    self:Refresh()
end

function PartyCD:OnRosterChanged()
    wipe(self.active)
    self:Refresh()
    -- RaidFrames rebinds its frames right after the roster event: look again.
    C_Timer.After(0.3, function()
        if self.running then self:Refresh() end
    end)
end

-- UNIT_SPELLCAST_SUCCEEDED is global (RegisterUnitEvent takes two units at
-- most); the party / raid filter is in OnCast. It is registered only while the
-- option is on.
function PartyCD:UpdateRegistration()
    if self.running and self:GetSetting("showPartyCooldowns") ~= false then
        self:RegisterEventSafe("UNIT_SPELLCAST_SUCCEEDED", "OnCast")
    else
        self:UnregisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    end
end

-- ---- lifecycle ------------------------------------------------------------------------------------------
function PartyCD:OnEnable()
    self.running = true
    self:RegisterEventSafe("GROUP_ROSTER_UPDATE", "OnRosterChanged")
    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "OnRosterChanged")
    self:UpdateRegistration()
    self:Refresh()
end

function PartyCD:OnDisable()
    self.running = false
    self:StopTicker()
    wipe(self.active)
    self:HideAll()
end

function PartyCD:OnUpdate()
    self:UpdateRegistration()
    self:Refresh()
end

-- Called by the config widgets (raidframes options).
function PartyCD:ApplySettings()
    if not self:Sync() then return end
    self:UpdateRegistration()
    self:Refresh()
end
