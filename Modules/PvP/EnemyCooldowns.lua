-- JugoUI Enemy Cooldown Tracker
-- Tracks enemy interrupt / CC / defensive / burst cooldowns and shows them in
-- TWO independently togglable displays:
--   * a movable on-screen window (grouped icons), and
--   * small icon strips on the enemy nameplates.
--
-- IMPORTANT (Midnight 12.0): enemy cast spellIDs are ALWAYS secret values in
-- restricted content (arena / rated) and cannot be matched there. Reliable
-- ARENA enemy-CD tracking would need a full spec-inference engine.
-- This tracker matches the cast spellID directly, so it
-- works wherever the spellID is readable (world PvP, most battlegrounds, open
-- world) and degrades gracefully (shows nothing) where the ID is secret.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local EnemyCD = {}
JugoUI.EnemyCooldowns = EnemyCD

-- spellID -> base cooldown (seconds). Talents can change some of these; these are
-- the common base values. Icon is pulled live from C_Spell.GetSpellTexture.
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

local MAX_ARENA = 3
local defaults = {
    windowEnabled = true,    -- separate on-screen window
    nameplateEnabled = true, -- icons on enemy nameplates
    size = 30,
    locked = true,
}

-- guid -> { [spellID] = { expiry, start, duration, icon } }
EnemyCD.active = {}

local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

function EnemyCD:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.enemycd then
        local v = JugoUI.db.profile.enemycd[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

function EnemyCD:SetSetting(key, value)
    if JugoUI.db and JugoUI.db.profile then
        JugoUI.db.profile.enemycd = JugoUI.db.profile.enemycd or {}
        JugoUI.db.profile.enemycd[key] = value
    end
end

-- ---- Recording a cast ------------------------------------------------------

function EnemyCD:RecordCast(unit, spellID)
    spellID = Util.Plain(spellID)             -- secret in arena -> bail
    if not spellID then return end
    local cd = COOLDOWNS[spellID]
    if not cd or cd <= 0 then return end
    if not UnitExists(unit) or not UnitCanAttack("player", unit) or not UnitIsPlayer(unit) then
        return
    end
    local guid = UnitGUID(unit)
    if not guid then return end

    self.active[guid] = self.active[guid] or {}
    local now = GetTime()
    local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
    self.active[guid][spellID] = { start = now, duration = cd, expiry = now + cd, icon = icon }
    self:RefreshWindow()
end

-- Drop expired entries. Returns true if anything changed.
function EnemyCD:Prune()
    local now, changed = GetTime(), false
    for guid, spells in pairs(self.active) do
        for sid, info in pairs(spells) do
            if now >= info.expiry then spells[sid] = nil; changed = true end
        end
        if not next(spells) then self.active[guid] = nil end
    end
    return changed
end

-- ---- Separate window display ----------------------------------------------

function EnemyCD:CreateWindow()
    if self.window then return self.window end
    local size = self:GetSetting("size")
    local win = CreateFrame("Frame", "JugoUI_EnemyCDWindow", UIParent)
    win:SetSize(size * 6 + 20, size + 8)
    local pos = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.enemycd and JugoUI.db.profile.enemycd.position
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
        EnemyCD:SetSetting("position", { point = point, x = x, y = y })
    end)
    win.icons = {}
    self.window = win
    return win
end

function EnemyCD:AcquireWindowIcon(i)
    local win = self.window
    if win.icons[i] then return win.icons[i] end
    local size = self:GetSetting("size")
    local btn = CreateFrame("Frame", nil, win, "BackdropTemplate")
    btn:SetSize(size, size)
    btn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    btn:SetBackdropColor(0.03, 0.03, 0.05, 0.9)
    btn:SetBackdropBorderColor(0.85, 0.2, 0.2, 1)
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2); icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = icon
    local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
    cd:SetAllPoints(icon); cd:SetDrawEdge(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(cd, size)
    btn.cd = cd
    btn:Hide()
    win.icons[i] = btn
    return btn
end

function EnemyCD:RefreshWindow()
    if not self.window then return end
    if self.unlocked then return end
    if self:GetSetting("windowEnabled") == false then
        for _, b in ipairs(self.window.icons) do b:Hide() end
        return
    end

    local size = self:GetSetting("size")
    local i = 0
    for _, spells in pairs(self.active) do
        for _, info in pairs(spells) do
            i = i + 1
            local btn = self:AcquireWindowIcon(i)
            btn:SetSize(size, size)
            btn:ClearAllPoints()
            btn:SetPoint("LEFT", self.window, "LEFT", (i - 1) * (size + 2), 0)
            btn.icon:SetTexture(info.icon or 134400)
            btn.cd:SetCooldown(info.start, info.duration)
            btn:Show()
        end
    end
    for j = i + 1, #self.window.icons do self.window.icons[j]:Hide() end
end

-- ---- Nameplate display -----------------------------------------------------

function EnemyCD:UpdateNameplates()
    if self:GetSetting("nameplateEnabled") == false then
        if self._plates then
            for _, strip in pairs(self._plates) do strip:Hide() end
        end
        return
    end
    if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
    self._plates = self._plates or {}

    local seen = {}
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = plate.namePlateUnitToken
        local guid = unit and UnitGUID(unit)
        local spells = guid and self.active[guid]
        if spells and next(spells) then
            seen[plate] = true
            local strip = self._plates[plate]
            if not strip then
                strip = CreateFrame("Frame", nil, plate)
                strip:SetPoint("BOTTOM", plate, "TOP", 0, 4)
                strip.icons = {}
                self._plates[plate] = strip
            end
            strip:Show()
            local sz, i = 18, 0
            for _, info in pairs(spells) do
                i = i + 1
                local ic = strip.icons[i]
                if not ic then
                    ic = CreateFrame("Frame", nil, strip)
                    ic:SetSize(sz, sz)
                    ic:SetPoint("LEFT", strip, "LEFT", (i - 1) * (sz + 2), 0)
                    local t = ic:CreateTexture(nil, "ARTWORK")
                    t:SetAllPoints(); t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    ic.tex = t
                    local c = CreateFrame("Cooldown", nil, ic, "CooldownFrameTemplate")
                    c:SetAllPoints(); c:SetDrawEdge(false)
                    if c.SetHideCountdownNumbers then c:SetHideCountdownNumbers(false) end
                    Util.StyleCooldownText(c, sz)
                    ic.cd = c
                    strip.icons[i] = ic
                end
                ic.tex:SetTexture(info.icon or 134400)
                ic.cd:SetCooldown(info.start, info.duration)
                ic:Show()
            end
            strip:SetWidth(math.max(1, i * 20))
            for j = i + 1, #strip.icons do strip.icons[j]:Hide() end
        end
    end
    for plate, strip in pairs(self._plates) do
        if not seen[plate] then strip:Hide() end
    end
end

-- ---- Lock / unlock ---------------------------------------------------------

function EnemyCD:Unlock()
    if self.blocked then return end
    self.unlocked = true
    self:CreateWindow()
    self.window:EnableMouse(true)
    local size = self:GetSetting("size")
    for i = 1, 4 do
        local btn = self:AcquireWindowIcon(i)
        btn:SetSize(size, size)
        btn:ClearAllPoints()
        btn:SetPoint("LEFT", self.window, "LEFT", (i - 1) * (size + 2), 0)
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

function EnemyCD:ApplySettings()
    if self.window then
        local size = self:GetSetting("size")
        for _, b in ipairs(self.window.icons) do b:SetSize(size, size) end
    end
    self:RefreshWindow()
end

function EnemyCD:Initialize()
    if self.initialized then return end
    -- Blizzard hat das Tracken gegnerischer Offensiv-Cooldowns auf Retail 12.0.7
    -- gesperrt -> Modul dort komplett aus (kein Fenster, keine Nameplate-Icons,
    -- keine Events). Classic/MoP/TBC laufen normal weiter.
    if JugoUI.PVP_OFFENSIVE_BLOCKED then
        self.initialized = true
        self.blocked = true
        return
    end
    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    self:CreateWindow()

    local f = CreateFrame("Frame")
    f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(_, event, unit, _, spellID)
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            EnemyCD:RecordCast(unit, spellID)
        else
            wipe(EnemyCD.active)
            EnemyCD:RefreshWindow()
        end
    end)
    self.eventFrame = f

    -- Single shared ticker prunes expired CDs and refreshes both displays.
    C_Timer.NewTicker(0.25, function()
        local changed = EnemyCD:Prune()
        if changed then EnemyCD:RefreshWindow() end
        -- Skip the nameplate sweep entirely while no cooldown is tracked
        if changed or next(EnemyCD.active) then EnemyCD:UpdateNameplates() end
    end)
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function() EnemyCD:Initialize() end)
end)
