-- JugoUI Enemy Cooldown Tracker
-- Tracks enemy interrupt / CC / defensive / burst cooldowns and shows them in
-- TWO independently switchable displays:
--   * a movable on-screen window (grouped icons), and
--   * small icon strips on the enemy nameplates.
--
-- Midnight (12.0): enemy cast spellIDs are ALWAYS secret in restricted content
-- (arena / rated) and cannot be matched there; since 12.0.7 Blizzard also closed
-- offensive enemy-cooldown tracking on retail altogether (JugoUI.PVP_OFFENSIVE_BLOCKED).
-- The module therefore stays inert on retail and works on the classic clients,
-- wherever the cast spellID is readable.

local ADDON_NAME, JugoUI = ...
local C_Spell = JugoUI.CSpell   -- never the global: see Core/Compat.lua
local Util = JugoUI.Util
local Kit = JugoUI.PvPKit

local EnemyCD = JugoUI.Core:CreateModule("EnemyCooldowns", true)
JugoUI.EnemyCooldowns = EnemyCD
EnemyCD.dbKey = "enemycd"

EnemyCD.defaults = {
    enabled = true,
    windowEnabled = true,    -- separate on-screen window
    nameplateEnabled = true, -- icons on enemy nameplates
    size = 30,
}

-- spellID -> base cooldown (seconds). Talents can change some of these.
local COOLDOWNS = {
    -- Interrupts
    [47528]=15,[183752]=15,[106839]=15,[78675]=60,[351338]=40,[147362]=24,[187707]=15,
    [2139]=24,[116705]=15,[96231]=15,[31935]=15,[15487]=45,[1766]=15,[57994]=12,
    [19647]=24,[132409]=24,[89766]=30,[6552]=15,
    -- Crowd control
    [853]=60,[2094]=120,[5246]=90,[8122]=60,[30283]=30,[119381]=60,[113724]=45,
    [179057]=60,[207167]=60,[19577]=60,[6789]=45,[221562]=45,[5211]=50,[20066]=15,
    [115750]=90,[207685]=90,[202137]=90,[51490]=45,[33786]=6,[605]=8,
    -- Defensives
    [642]=300,[45438]=240,[31224]=120,[186265]=180,[48707]=60,[48792]=180,[47585]=120,
    [1022]=300,[204018]=300,[196555]=180,[198589]=60,[104773]=180,[22812]=60,[61336]=180,
    [108271]=90,[184364]=120,[871]=210,[118038]=180,[122278]=120,[122783]=90,[363916]=90,
    [186008]=0,[31850]=120,[498]=60,[212295]=45,[374348]=90,
    -- Burst / offensive
    [13750]=180,[31884]=120,[1719]=90,[190319]=120,[12472]=180,[114050]=180,[51271]=45,
    [266779]=120,[152279]=120,[375087]=120,[359073]=120,
}

local QUESTION_ICON = 134400
local PLATE_ICON = 18

-- guid -> { [spellID] = { expiry, start, duration, icon } }
EnemyCD.cooldowns = {}

-- ---- recording ---------------------------------------------------------------------------------------------------------
function EnemyCD:RecordCast(unit, spellID)
    spellID = Util.Plain(spellID)             -- secret in arena -> nothing to match
    if not spellID then return end
    local cooldown = COOLDOWNS[spellID]
    if not cooldown or cooldown <= 0 then return end
    if not UnitExists(unit) or not UnitCanAttack("player", unit) or not UnitIsPlayer(unit) then return end
    local guid = Util.Plain(UnitGUID(unit))
    if not guid then return end

    local now = GetTime()
    local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
    self.cooldowns[guid] = self.cooldowns[guid] or {}
    self.cooldowns[guid][spellID] = { start = now, duration = cooldown, expiry = now + cooldown, icon = icon }

    self:EnsureTicker()
    self:RefreshWindow()
    self:UpdateNameplates()
end

-- Drop expired entries. Returns true if anything changed.
function EnemyCD:Prune()
    local now, changed = GetTime(), false
    for guid, spells in pairs(self.cooldowns) do
        for sid, info in pairs(spells) do
            if now >= info.expiry then spells[sid] = nil changed = true end
        end
        if not next(spells) then self.cooldowns[guid] = nil end
    end
    return changed
end

-- One shared ticker, alive only while something is on cooldown.
function EnemyCD:EnsureTicker()
    if self.ticker then return end
    self.ticker = C_Timer.NewTicker(0.25, function()
        local changed = EnemyCD:Prune()
        if changed then
            EnemyCD:RefreshWindow()
            EnemyCD:UpdateNameplates()
        end
        if not next(EnemyCD.cooldowns) then EnemyCD:StopTicker() end
    end)
end

function EnemyCD:StopTicker()
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
end

-- Cooldowns of everything, soonest to expire first (a stable order for the icons).
local function Sorted(spells)
    local list = {}
    for _, info in pairs(spells) do list[#list + 1] = info end
    table.sort(list, function(a, b) return a.expiry < b.expiry end)
    return list
end

-- ---- separate window ---------------------------------------------------------------------------------------------------
function EnemyCD:CreateWindow()
    if self.window then return self.window end
    local size = self:GetSetting("size")
    local win = CreateFrame("Frame", "JugoUI_EnemyCDWindow", UIParent)
    win:SetSize(size * 6 + 20, size + 8)

    local pos = self.db and self.db.profile.enemycd and self.db.profile.enemycd.position
    if pos and pos.point then
        win:SetPoint(pos.point, UIParent, pos.point, pos.x or 0, pos.y or 0)
    else
        win:SetPoint("TOP", UIParent, "TOP", 0, -200)
    end
    win:SetMovable(true)
    win:EnableMouse(false)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function(s) if EnemyCD.unlocked then s:StartMoving() end end)
    win:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local point, _, _, x, y = s:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        EnemyCD:SetSetting("position", { point = point, x = x, y = y })
    end)
    win.icons = {}
    self.window = win
    return win
end

function EnemyCD:AcquireWindowIcon(i)
    local win = self.window
    if win.icons[i] then return win.icons[i] end
    local btn = Kit.CreateIconSlot(win, nil, self:GetSetting("size"), { 0.85, 0.2, 0.2, 1 }, 2)
    win.icons[i] = btn
    return btn
end

function EnemyCD:PlaceWindowIcon(i, size)
    local btn = self:AcquireWindowIcon(i)
    Kit.SetIconSlotSize(btn, size)
    btn:ClearAllPoints()
    btn:SetPoint("LEFT", self.window, "LEFT", (i - 1) * (size + 2), 0)
    return btn
end

function EnemyCD:RefreshWindow()
    if not self.window or self.unlocked then return end
    if not self.active or self:GetSetting("windowEnabled") == false then
        for _, b in ipairs(self.window.icons) do b:Hide() end
        return
    end

    local size = self:GetSetting("size")
    local all = {}
    for _, spells in pairs(self.cooldowns) do
        for _, info in pairs(spells) do all[#all + 1] = info end
    end
    table.sort(all, function(a, b) return a.expiry < b.expiry end)

    for i, info in ipairs(all) do
        local btn = self:PlaceWindowIcon(i, size)
        btn.icon:SetTexture(info.icon or QUESTION_ICON)
        btn.cd:SetCooldown(info.start, info.duration)
        btn:Show()
    end
    for j = #all + 1, #self.window.icons do self.window.icons[j]:Hide() end
end

-- ---- nameplate strips -------------------------------------------------------------------------------------------------
function EnemyCD:HideStrips()
    for _, strip in pairs(self.strips) do strip:Hide() end
end

function EnemyCD:UpdateNameplates()
    if not self.active or self:GetSetting("nameplateEnabled") == false
       or not (C_NamePlate and C_NamePlate.GetNamePlates) then
        self:HideStrips()
        return
    end

    local seen = {}
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = plate.namePlateUnitToken
        local guid = unit and Util.Plain(UnitGUID(unit))
        local spells = guid and self.cooldowns[guid]
        if spells and next(spells) then
            seen[plate] = true
            local strip = self.strips[plate]
            if not strip then
                strip = CreateFrame("Frame", nil, plate)
                strip:SetSize(1, PLATE_ICON)
                strip:SetPoint("BOTTOM", plate, "TOP", 0, 4)
                strip.icons = {}
                self.strips[plate] = strip
            end
            strip:Show()

            local list = Sorted(spells)
            for i, info in ipairs(list) do
                local ic = strip.icons[i]
                if not ic then
                    ic = Kit.CreateIconSlot(strip, nil, PLATE_ICON, nil, 0)
                    ic:SetPoint("LEFT", strip, "LEFT", (i - 1) * (PLATE_ICON + 2), 0)
                    strip.icons[i] = ic
                end
                ic.icon:SetTexture(info.icon or QUESTION_ICON)
                ic.cd:SetCooldown(info.start, info.duration)
                ic:Show()
            end
            strip:SetWidth(math.max(1, #list * (PLATE_ICON + 2)))
            for j = #list + 1, #strip.icons do strip.icons[j]:Hide() end
        end
    end
    for plate, strip in pairs(self.strips) do
        if not seen[plate] then strip:Hide() end
    end
end

-- ---- lock / unlock ---------------------------------------------------------------------------------------------------
function EnemyCD:Unlock()
    if self.blocked or not self.active then return end
    self.unlocked = true
    self:CreateWindow()
    self.window:EnableMouse(true)
    local size = self:GetSetting("size")
    for i = 1, 4 do
        local btn = self:PlaceWindowIcon(i, size)
        btn.icon:SetTexture(135358)
        btn.cd:Clear()
        btn:Show()
    end
    print(JugoUI.T("|cff00ff00JugoUI:|r Enemy-CD-Fenster entsperrt - ziehen zum Verschieben."))
end

function EnemyCD:Lock()
    self.unlocked = false
    if self.window then self.window:EnableMouse(false) end
    self:RefreshWindow()
    print(JugoUI.T("|cff00ff00JugoUI:|r Enemy-CD-Fenster gesperrt."))
end

-- ---- events -----------------------------------------------------------------------------------------------------------------
function EnemyCD:OnSpellcast(_, unit, _, spellID)
    self:RecordCast(unit, spellID)
end

function EnemyCD:OnWorld()
    wipe(self.cooldowns)
    self:StopTicker()
    self:RefreshWindow()
    self:UpdateNameplates()
end

-- a plate that came or went: strips follow the plates
function EnemyCD:OnPlate()
    if next(self.cooldowns) then self:UpdateNameplates() end
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------------
EnemyCD.strips = {}

function EnemyCD:OnEnable()
    self.enabled = true
    -- Closed on retail 12.0.7+: no window, no strips, no events.
    if JugoUI.PVP_OFFENSIVE_BLOCKED then
        self.blocked = true
        self.active = false
        return
    end
    self.blocked = false
    self.active = true
    self:CreateWindow()

    self:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", "OnSpellcast")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterEvent("NAME_PLATE_UNIT_ADDED", "OnPlate")
    self:RegisterEvent("NAME_PLATE_UNIT_REMOVED", "OnPlate")
end

function EnemyCD:OnDisable()
    self.enabled = false
    self.active = false
    self.unlocked = false
    self:StopTicker()
    wipe(self.cooldowns)
    if self.window then
        self.window:EnableMouse(false)
        for _, b in ipairs(self.window.icons) do b:Hide() end
    end
    self:HideStrips()
end

function EnemyCD:ApplySettings()
    if not self:Sync() or not self.active then return end
    if self.window then
        local size = self:GetSetting("size")
        for _, b in ipairs(self.window.icons) do Kit.SetIconSlotSize(b, size) end
    end
    self:RefreshWindow()
    self:UpdateNameplates()
end

function EnemyCD:OnUpdate()
    self:ApplySettings()
end
