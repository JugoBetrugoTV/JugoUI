-- JugoUI Party Cooldowns (MiniCC-style)
-- Tracks important defensive / external / immunity / utility cooldowns of your
-- GROUP members and shows them as a small icon row on each member's JugoUI raid
-- frame. Only active in small groups (<= maxPlayers, default 10) -- not in big
-- raids. Detection is via the combat log (SPELL_CAST_SUCCESS), which is reliable
-- for group members.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local PartyCD = {}
JugoUI.PartyCooldowns = PartyCD

local MAX_ICONS = 5

-- Settings live under the raidframes profile (it's a raid-frame feature).
local DEF = { showPartyCooldowns = true, partyCDSize = 18, partyCDMax = 10 }
function PartyCD:GetSetting(key)
    local db = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.raidframes
    if db and db[key] ~= nil then return db[key] end
    return DEF[key]
end

-- spellID -> base cooldown (seconds). Curated set of the major group cooldowns
-- (modern Retail). Talents shift some of these; base values are good enough for
-- a "roughly ready" indicator. Icons pulled live from C_Spell.GetSpellTexture.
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

PartyCD.active = {}    -- guid -> { [spellID] = { start, dur, icon } }
PartyCD.guids = {}     -- guid -> true (current group members)
PartyCD._rows = {}     -- set of created icon rows (for HideAll)

-- ---- Roster ----------------------------------------------------------------
function PartyCD:RebuildRoster()
    wipe(self.guids)
    if IsInRaid() then
        for i = 1, 40 do
            local g = UnitGUID("raid" .. i)
            if g then self.guids[g] = true end
        end
    else
        local g = UnitGUID("player")
        if g then self.guids[g] = true end
        for i = 1, 4 do
            g = UnitGUID("party" .. i)
            if g then self.guids[g] = true end
        end
    end
end

local function GroupSize()
    return GetNumGroupMembers() or 0
end

function PartyCD:Active()
    if self:GetSetting("showPartyCooldowns") == false then return false end
    local n = GroupSize()
    return n > 0 and n <= (self:GetSetting("partyCDMax") or 10)
end

-- ---- Find the raid frame for a GUID ----------------------------------------
function PartyCD:FrameForGUID(guid)
    local RF = JugoUI.RaidFrames
    if not RF then return nil end
    local frames = IsInRaid() and RF.raidFrames or RF.partyFrames
    if not frames then return nil end
    for _, f in pairs(frames) do
        if f and f.unit and f:IsShown() and UnitGUID(f.unit) == guid then
            return f
        end
    end
    return nil
end

-- ---- Icon row --------------------------------------------------------------
function PartyCD:EnsureRow(frame)
    if frame.jugoCDRow then return frame.jugoCDRow end
    local row = CreateFrame("Frame", nil, frame)
    row:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 2)
    row:SetFrameLevel(frame:GetFrameLevel() + 8)
    row.icons = {}
    frame.jugoCDRow = row
    self._rows[row] = true
    return row
end

function PartyCD:AcquireIcon(row, i)
    if row.icons[i] then return row.icons[i] end
    local size = self:GetSetting("partyCDSize") or 18
    local ic = CreateFrame("Frame", nil, row, "BackdropTemplate")
    ic:SetSize(size, size)
    ic:SetPoint("LEFT", row, "LEFT", (i - 1) * (size + 2), 0)
    ic:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    ic:SetBackdropBorderColor(0, 0, 0, 0.9)
    local tex = ic:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 1, -1); tex:SetPoint("BOTTOMRIGHT", -1, 1)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ic.tex = tex
    local cd = CreateFrame("Cooldown", nil, ic, "CooldownFrameTemplate")
    cd:SetAllPoints(tex); cd:SetDrawEdge(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    if Util.StyleCooldownText then Util.StyleCooldownText(cd, size) end
    ic.cd = cd
    ic:Hide()
    row.icons[i] = ic
    return ic
end

function PartyCD:HideAll()
    for row in pairs(self._rows) do
        if row.icons then
            for _, ic in ipairs(row.icons) do ic:Hide() end
        end
    end
end

-- ---- Refresh ---------------------------------------------------------------
function PartyCD:Refresh()
    if not self:Active() then self:HideAll(); return end

    local now = GetTime()
    -- prune expired
    for guid, spells in pairs(self.active) do
        for sid, info in pairs(spells) do
            if now >= info.start + info.dur then spells[sid] = nil end
        end
        if not next(spells) then self.active[guid] = nil end
    end

    self:HideAll()

    local size = self:GetSetting("partyCDSize") or 18
    for guid, spells in pairs(self.active) do
        local frame = self:FrameForGUID(guid)
        if frame then
            local row = self:EnsureRow(frame)
            local i = 0
            for sid, info in pairs(spells) do
                i = i + 1
                if i > MAX_ICONS then break end
                local ic = self:AcquireIcon(row, i)
                ic:SetSize(size, size)
                ic:ClearAllPoints()
                ic:SetPoint("LEFT", row, "LEFT", (i - 1) * (size + 2), 0)
                ic.tex:SetTexture(info.icon or 134400)
                ic.cd:SetCooldown(info.start, info.dur)
                ic:Show()
            end
        end
    end
end

-- ---- Cast recording --------------------------------------------------------
-- Driven by UNIT_SPELLCAST_SUCCEEDED (per-unit) -- NOT the combat log: in 12.0.7
-- registering COMBAT_LOG_EVENT_UNFILTERED is a protected action and throws
-- ADDON_ACTION_FORBIDDEN. Friendly cast spell IDs are readable, so this is both
-- safe and accurate.
function PartyCD:OnCast(unit, spellID)
    if not self:Active() then return end
    if not unit then return end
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

function PartyCD:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    self:RebuildRoster()

    local f = CreateFrame("Frame")
    -- UNIT_SPELLCAST_SUCCEEDED is global here (RegisterUnitEvent only takes 2
    -- units); we filter to party/raid tokens in OnCast.
    JugoUI.RegEvent(f, "UNIT_SPELLCAST_SUCCEEDED")
    JugoUI.RegEvent(f, "GROUP_ROSTER_UPDATE")
    JugoUI.RegEvent(f, "PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(_, event, unit, _, spellID)
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            PartyCD:OnCast(unit, spellID)
        else
            wipe(PartyCD.active)
            PartyCD:RebuildRoster()
            PartyCD:Refresh()
        end
    end)
    self.eventFrame = f

    -- Prune + reposition (frames recycle as the roster changes) on a light ticker.
    C_Timer.NewTicker(0.5, function() PartyCD:Refresh() end)
end

function PartyCD:ApplySettings()
    self:Refresh()
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function() PartyCD:Initialize() end)
end)
