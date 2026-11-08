-- JugoUI Arena Enemy Frames
-- arena1-3 with spec icon, class-colored health, trinket cooldown and the
-- NATIVE Midnight DR tray (SpellDiminishStatusTrayTemplate + SetUnit) directly
-- on each frame. Secret-safe: health via SetBarValue (secrets allowed on
-- untainted bars), trinket via C_PvP DurationObjects, spec via
-- GetArenaOpponentSpec (works in the prep room too).
-- Click targeting via SecureUnitButtonTemplate (left = target, right = focus).

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local ArenaFrames = {}
JugoUI.ArenaFrames = ArenaFrames

local MAX = 3
local GENERIC_TRINKET_ICON = 133453
local QUESTION_ICON = 134400

-- Racial cooldowns.
-- shared = cooldown the racial puts on the PvP trinket (and vice versa).
local RACIAL_SPELLS = {
    -- Alliance
    [59752]  = {duration = 180, shared = 90},  -- Human - Will to Survive
    [20594]  = {duration = 120, shared = 30},  -- Dwarf - Stoneform
    [265221] = {duration = 120, shared = 30},  -- Dark Iron Dwarf - Fireblood
    [58984]  = {duration = 120},               -- Night Elf - Shadowmeld
    [20589]  = {duration =  60},               -- Gnome - Escape Artist
    [59542]  = {duration = 180},               -- Draenei - Gift of the Naaru
    [68992]  = {duration = 120},               -- Worgen - Darkflight
    [107079] = {duration = 120},               -- Pandaren - Quaking Palm
    [255647] = {duration = 150},               -- Lightforged - Light's Judgment
    [256948] = {duration = 180},               -- Void Elf - Spatial Rift
    [287712] = {duration = 160},               -- Kul Tiran - Haymaker
    [312924] = {duration = 180},               -- Mechagnome - H.O.L.O.
    [312411] = {duration =  90},               -- Vulpera - Bag of Tricks
    [436344] = {duration = 120},               -- Earthen - Azerite Surge
    -- Horde
    [33697]  = {duration = 120},               -- Orc - Blood Fury
    [20549]  = {duration =  90},               -- Tauren - War Stomp
    [26297]  = {duration = 180},               -- Troll - Berserking
    [274738] = {duration = 120},               -- Mag'har - Ancestral Call
    [291944] = {duration = 160},               -- Zandalari - Regeneratin'
    [202719] = {duration =  90},               -- Blood Elf - Arcane Torrent
    [69070]  = {duration =  90},               -- Goblin - Rocket Jump
    [7744]   = {duration = 120, shared = 30},  -- Undead - Will of the Forsaken
    [260364] = {duration = 180},               -- Nightborne - Arcane Pulse
    [368970] = {duration =  90},               -- Dracthyr - Tail Swipe
}

-- Race (englischer Token aus UnitRace, select 2) -> racial spellID, for the icon
local RACE_TO_SPELL = {
    Human = 59752, Dwarf = 20594, DarkIronDwarf = 265221, NightElf = 58984,
    Gnome = 20589, Draenei = 59542, Worgen = 68992, Pandaren = 107079,
    LightforgedDraenei = 255647, VoidElf = 256948, KulTiran = 287712,
    Mechagnome = 312924, Vulpera = 312411, EarthenDwarf = 436344,
    Orc = 33697, Tauren = 20549, Troll = 26297, MagharOrc = 274738,
    ZandalariTroll = 291944, BloodElf = 202719, Goblin = 69070,
    Scourge = 7744, Undead = 7744, Nightborne = 260364, Dracthyr = 368970,
}

-- PvP trinket spells (for the shared-cooldown link to racials)
local TRINKET_SPELLS = { [336126] = true, [195710] = true, [336135] = true }

-- Defensive dispels + cooldowns (offensive purges have no CD and are skipped)
local DISPEL_CDS = {
    [527]    = 8,  -- Priest - Purify
    [32375]  = 45, -- Priest - Mass Dispel
    [2782]   = 8,  -- Druid - Remove Corruption
    [88423]  = 8,  -- Druid - Nature's Cure (Resto)
    [213644] = 8,  -- Paladin - Cleanse Toxins
    [4987]   = 8,  -- Paladin - Cleanse (Holy/Prot)
    [115450] = 8,  -- Monk - Detox
    [51886]  = 8,  -- Shaman - Cleanse Spirit
    [77130]  = 8,  -- Shaman - Purify Spirit (Resto)
    [475]    = 8,  -- Mage - Remove Curse
    [360823] = 8,  -- Evoker - Naturalize
    [374251] = 45, -- Evoker - Cauterizing Flame
}

-- Expected dispel per class (healer variant when the spec is a healer)
local CLASS_DISPEL = {
    PRIEST  = { default = 527 },
    DRUID   = { default = 2782, healer = 88423 },
    PALADIN = { default = 213644, healer = 4987 },
    MONK    = { default = 115450, healer = 115450 },
    SHAMAN  = { default = 51886, healer = 77130 },
    MAGE    = { default = 475 },
    EVOKER  = { default = 360823, healer = 360823 },
}

local defaults = {
    enabled = true,
    width = 200,
    height = 46,
    spacing = 46,        -- room for castbar + DR tray between frames
    showTrinket = true,
    trinketSize = 38,
    showRacial = true,
    showDispel = true,
    showAbsorbs = true,
    showDR = true,
    showToT = true,
    showName = true,
    showCastbar = true,
    hideBlizzard = true,
}

ArenaFrames.frames = {}
ArenaFrames.unlocked = false

function ArenaFrames:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.arenaframes then
        local v = JugoUI.db.profile.arenaframes[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

function ArenaFrames:SetSetting(key, value)
    if JugoUI.db and JugoUI.db.profile then
        JugoUI.db.profile.arenaframes = JugoUI.db.profile.arenaframes or {}
        JugoUI.db.profile.arenaframes[key] = value
    end
end

-- ---- Blizzard frame hiding (reparent out of combat, guarded) ----------------
local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()

function ArenaFrames:HideBlizzard()
    if self:GetSetting("hideBlizzard") == false then return end
    if InCombatLockdown() then return end
    if CompactArenaFrame then
        pcall(CompactArenaFrame.SetParent, CompactArenaFrame, hiddenParent)
    end
    if CompactArenaFrameTitle then
        pcall(CompactArenaFrameTitle.SetParent, CompactArenaFrameTitle, hiddenParent)
    end
end

-- ---- Native DR tray ----------------------------------------------------------
local function EnsureDRTrayUI()
    if _G.SpellDiminishStatusTrayMixin then return true end
    if InCombatLockdown and InCombatLockdown() then return false end
    -- Blizzard_SpellDiminishUI only exists on retail (12.0). Loading it on
    -- Classic/MoP throws a "Wrong game type" popup -> only try on mainline.
    if JugoUI.IS_MAINLINE and UIParentLoadAddOn then
        pcall(UIParentLoadAddOn, "Blizzard_SpellDiminishUI")
    end
    return _G.SpellDiminishStatusTrayMixin ~= nil
end

-- A locally created SpellDiminishStatusTrayTemplate gets NO live DR data --
-- only Blizzard's own trays on the (hidden) CompactArenaFrame members are fed
-- by the secret-safe DR system. So, in a real arena, we
-- STEAL Blizzard's tray and reparent it onto our frame. The member frame keeps
-- receiving its unit events while hidden, so the tray stays live.
local function GetBlizzardArenaTray(i)
    local caf = _G.CompactArenaFrame
    if not caf and _G.CompactArenaFrame_Generate then
        -- Force Blizzard to build the arena frame if it doesn't exist yet
        pcall(_G.CompactArenaFrame_Generate)
        caf = _G.CompactArenaFrame
    end
    if not caf or not caf.memberUnitFrames then return nil end
    local member = caf.memberUnitFrames[i]
    return member and member.SpellDiminishStatusTray
end

function ArenaFrames:AttachDRTray(frame, unit)
    if self:GetSetting("showDR") == false then return nil end
    EnsureDRTrayUI()

    -- The native PvP enemy DR tracker must be switched on, or the trays exist
    -- but never receive data
    if C_CVar and C_CVar.SetCVar and not InCombatLockdown() then
        pcall(C_CVar.SetCVar, "spellDiminishPVPEnemiesEnabled", "1")
    end

    local i = frame.id
    local tray = GetBlizzardArenaTray(i)
    if not tray then return nil end

    if frame.drTray ~= tray then
        frame.drTray = tray
        pcall(tray.SetParent, tray, frame)
        tray:ClearAllPoints()
        tray:SetPoint("TOPLEFT", frame.castbar or frame, "BOTTOMLEFT", 0, -3)
        tray:SetFrameStrata("HIGH")
        tray:SetFrameLevel((frame:GetFrameLevel() or 10) + 20)
        if tray.RefreshTrayLayout then pcall(tray.RefreshTrayLayout, tray) end
    end
    if tray.UpdateShownState then
        pcall(tray.UpdateShownState, tray)
    else
        pcall(tray.Show, tray)
    end
    return tray
end

-- ---- Mini castbar under each frame (kick what must be kicked) -----------------
function ArenaFrames:AttachCastbar(f, unit)
    if f.castbar then return f.castbar end
    local castH = 14

    local cb = CreateFrame("Frame", nil, f, "BackdropTemplate")
    cb:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -2)
    cb:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -2)
    cb:SetHeight(castH)
    cb:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    cb:SetBackdropColor(0.04, 0.045, 0.055, 0.97)
    cb:SetBackdropBorderColor(0, 0, 0, 0.9)

    local icon = cb:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMLEFT", 1, 1)
    icon:SetWidth(castH - 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cb.icon = icon

    local bar = CreateFrame("StatusBar", nil, cb)
    bar:SetPoint("TOPLEFT", icon, "TOPRIGHT", 1, 0)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture(JugoUI.Media.textures.hqHealthBar or "Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(1, 0.62, 0.05)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    cb.bar = bar

    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    barBg:SetVertexColor(0.08, 0.08, 0.10, 1)

    local spell = bar:CreateFontString(nil, "OVERLAY")
    spell:SetFont("Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
    spell:SetPoint("LEFT", 3, 0)
    spell:SetJustifyH("LEFT")
    spell:SetWordWrap(false)
    spell:SetPoint("RIGHT", -3, 0)
    spell:SetTextColor(1, 1, 1)
    cb.spellText = spell

    -- Plain (non-secret) cast times tick via OnUpdate; secret ones run on
    -- SetTimerDuration and skip this entirely.
    cb:SetScript("OnUpdate", function(self)
        if not self.casting and not self.channeling then return end
        if not self.startTime or not self.duration then return end
        local now = GetTime()
        if self.casting then
            local p = (now - self.startTime) / self.duration
            if p >= 1 then self.casting = false; self:Hide() else self.bar:SetValue(p) end
        else
            local p = (self.endTime - now) / self.duration
            if p <= 0 then self.channeling = false; self:Hide() else self.bar:SetValue(p) end
        end
    end)

    cb:Hide()
    f.castbar = cb
    return cb
end

function ArenaFrames:UpdateCast(i)
    local f = self.frames[i]
    if not f or not f.castbar then return end
    local cb = f.castbar
    if self:GetSetting("showCastbar") == false then cb:Hide() return end
    local unit = f.unit

    local name, _, texture, startTime, endTime, _, _, notInterruptible = UnitCastingInfo(unit)
    local channeling = false
    if not name then
        name, _, texture, startTime, endTime, _, notInterruptible = UnitChannelInfo(unit)
        channeling = true
    end
    if not name then
        cb.casting, cb.channeling = false, false
        cb:Hide()
        return
    end

    cb.icon:SetTexture(texture)
    cb.spellText:SetText(name)

    if Util.IsSecret(startTime) or Util.IsSecret(endTime) then
        cb.startTime, cb.endTime, cb.duration = nil, nil, nil
        local dur = channeling and (UnitChannelDuration and UnitChannelDuration(unit))
                              or (UnitCastingDuration and UnitCastingDuration(unit))
        if dur and cb.bar.SetTimerDuration then
            pcall(cb.bar.SetTimerDuration, cb.bar, dur, 1, channeling and 1 or 0)
        end
    else
        cb.startTime = startTime / 1000
        cb.endTime = endTime / 1000
        cb.duration = cb.endTime - cb.startTime
    end
    cb.casting = not channeling
    cb.channeling = channeling

    local locked = (not Util.IsSecret(notInterruptible)) and notInterruptible
    if locked then
        cb.bar:SetStatusBarColor(0.45, 0.45, 0.50)
    elseif channeling then
        cb.bar:SetStatusBarColor(0.1, 0.75, 1)
    else
        cb.bar:SetStatusBarColor(1, 0.62, 0.05)
    end
    cb:Show()
end

-- ---- Frame creation -----------------------------------------------------------
function ArenaFrames:GetContainer()
    if self.container then return self.container end

    local c = CreateFrame("Frame", "JugoUI_ArenaFrames", UIParent)
    local w = self:GetSetting("width")
    c:SetSize(w, 3 * (self:GetSetting("height") + self:GetSetting("spacing")))
    c:SetFrameStrata("MEDIUM")
    c:SetMovable(true)
    c:SetClampedToScreen(true)

    local pos = JugoUI.db and JugoUI.db.profile.arenaframes and JugoUI.db.profile.arenaframes.position
    if pos then
        c:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        c:SetPoint("RIGHT", UIParent, "RIGHT", -120, 80)
    end

    -- Drag overlay (unlock mode)
    local overlay = CreateFrame("Frame", nil, c, "BackdropTemplate")
    overlay:SetAllPoints()
    overlay:SetFrameLevel(c:GetFrameLevel() + 50)
    overlay:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    overlay:SetBackdropColor(0, 0.5, 0.25, 0.30)
    overlay:SetBackdropBorderColor(0, 0.9, 0.5, 0.9)
    local ot = overlay:CreateFontString(nil, "OVERLAY")
    ot:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    ot:SetPoint("CENTER")
    ot:SetText("Arena Frames\n(ziehen zum Verschieben)")
    overlay:EnableMouse(true)
    overlay:RegisterForDrag("LeftButton")
    overlay:SetScript("OnDragStart", function()
        if ArenaFrames.unlocked and not InCombatLockdown() then c:StartMoving() end
    end)
    overlay:SetScript("OnDragStop", function()
        c:StopMovingOrSizing()
        local point, _, relPoint, x, y = c:GetPoint()
        if JugoUI.db and JugoUI.db.profile then
            JugoUI.db.profile.arenaframes = JugoUI.db.profile.arenaframes or {}
            JugoUI.db.profile.arenaframes.position = { point, relPoint, x, y }
        end
    end)
    overlay:Hide()
    c.overlay = overlay

    self.container = c
    return c
end

function ArenaFrames:CreateArenaFrame(i)
    if self.frames[i] then return self.frames[i] end

    local c = self:GetContainer()
    local unit = "arena" .. i
    local w = self:GetSetting("width")
    local h = self:GetSetting("height")
    local spacing = self:GetSetting("spacing")
    local tr, tg, tb = Util.GetThemeColor()

    -- Secure button: left click targets, right click focuses (works in combat)
    local f = CreateFrame("Button", "JugoUI_ArenaFrame" .. i, c, "SecureUnitButtonTemplate,BackdropTemplate")
    f:SetSize(w, h)
    f:SetPoint("TOPLEFT", 0, -(i - 1) * (h + spacing))
    f:SetAttribute("unit", unit)
    f:SetAttribute("type1", "target")
    f:SetAttribute("type2", "focus")
    f:RegisterForClicks("AnyUp")
    f.unit = unit
    f.id = i

    -- Signature look: shadow, glossy panel, black 1px border, accent top line
    Util.CreateShadow(f, 4)
    f:SetBackdrop({
        bgFile = JugoUI.Media.textures.hqPanelBG or "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    f:SetBackdropColor(0.05, 0.055, 0.065, 0.97)
    f:SetBackdropBorderColor(0, 0, 0, 0.9)

    local accent = f:CreateTexture(nil, "ARTWORK", nil, 4)
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(2)
    accent:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(accent, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.10)
    f.accent = accent

    -- Spec icon, left, full height
    local specBg = f:CreateTexture(nil, "BORDER")
    specBg:SetPoint("TOPLEFT", 1, -3)
    specBg:SetSize(h - 4, h - 4)
    specBg:SetColorTexture(0.03, 0.03, 0.05, 1)

    local spec = f:CreateTexture(nil, "ARTWORK")
    spec:SetPoint("TOPLEFT", 2, -4)
    spec:SetSize(h - 6, h - 6)
    spec:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    spec:SetTexture(134400) -- ? mark until spec known
    f.specIcon = spec

    local specDivider = f:CreateTexture(nil, "ARTWORK", nil, 4)
    specDivider:SetPoint("TOPLEFT", specBg, "TOPRIGHT", 0, 0)
    specDivider:SetPoint("BOTTOMLEFT", specBg, "BOTTOMRIGHT", 0, 0)
    specDivider:SetWidth(2)
    specDivider:SetColorTexture(tr, tg, tb, 0.9)
    f.specDivider = specDivider

    -- Health bar (class colored; secrets go straight into SetValue)
    local hp = CreateFrame("StatusBar", nil, f)
    hp:SetPoint("TOPLEFT", specBg, "TOPRIGHT", 3, 0)
    hp:SetPoint("BOTTOMRIGHT", -2, 8)
    hp:SetStatusBarTexture(JugoUI.Media.textures.hqHealthBar or "Interface\\Buttons\\WHITE8X8")
    hp:SetStatusBarColor(0.7, 0.7, 0.7)
    hp:SetMinMaxValues(0, 1)
    hp:SetValue(0)
    f.hp = hp

    local hpBg = hp:CreateTexture(nil, "BACKGROUND")
    hpBg:SetAllPoints()
    hpBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    hpBg:SetVertexColor(0.08, 0.08, 0.10, 1)

    local hpGrad = hp:CreateTexture(nil, "ARTWORK", nil, 1)
    hpGrad:SetAllPoints()
    hpGrad:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(hpGrad, "VERTICAL", 1, 1, 1, 0.10, 0, 0, 0, 0.35)

    -- Absorb overlay: translucent shield-fill statusbar over the health bar.
    -- UnitGetTotalAbsorbs is secret in PvP, but SetValue accepts secrets, so
    -- the bar length still scales with the real shield amount.
    local ab = CreateFrame("StatusBar", nil, f)
    ab:SetAllPoints(hp)
    ab:SetFrameLevel(hp:GetFrameLevel() + 1)
    ab:SetStatusBarTexture("Interface\\RaidFrame\\Shield-Fill")
    ab:SetStatusBarColor(0.55, 0.85, 1, 0.60)
    ab:SetMinMaxValues(0, 1)
    ab:SetValue(0)
    ab:EnableMouse(false)
    f.absorbBar = ab

    -- Power bar (thin, bottom)
    local pp = CreateFrame("StatusBar", nil, f)
    pp:SetPoint("TOPLEFT", hp, "BOTTOMLEFT", 0, -1)
    pp:SetPoint("BOTTOMRIGHT", -2, 2)
    pp:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    pp:SetStatusBarColor(0.25, 0.45, 0.95)
    pp:SetMinMaxValues(0, 1)
    pp:SetValue(0)
    f.pp = pp

    local ppBg = pp:CreateTexture(nil, "BACKGROUND")
    ppBg:SetAllPoints()
    ppBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    ppBg:SetVertexColor(0.06, 0.06, 0.08, 1)

    -- Name (spec name -- enemy names are hidden/secret in Midnight arenas)
    local name = hp:CreateFontString(nil, "OVERLAY")
    name:SetFont(Util.NAME_FONT, math.max(9, math.floor(h * 0.26)), "OUTLINE")
    name:SetPoint("LEFT", 5, 0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    name:SetTextColor(1, 1, 1)
    f.nameText = name

    -- Health percent (right)
    local hpText = hp:CreateFontString(nil, "OVERLAY")
    hpText:SetFont("Fonts\\FRIZQT__.TTF", math.max(9, math.floor(h * 0.26)), "OUTLINE")
    hpText:SetPoint("RIGHT", -4, 0)
    hpText:SetTextColor(1, 1, 1)
    f.hpText = hpText
    name:SetPoint("RIGHT", hpText, "LEFT", -4, 0)

    -- Arena number badge hanging off the left edge
    local num = f:CreateFontString(nil, "OVERLAY")
    num:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
    num:SetPoint("RIGHT", f, "LEFT", -4, 0)
    num:SetText(tostring(i))
    num:SetTextColor(tr, tg, tb)

    -- Target highlight border
    local targetGlow = f:CreateTexture(nil, "OVERLAY", nil, 6)
    targetGlow:SetPoint("TOPLEFT", -2, 2)
    targetGlow:SetPoint("BOTTOMRIGHT", 2, -2)
    targetGlow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or "Interface\\Buttons\\WHITE8X8")
    targetGlow:SetBlendMode("ADD")
    targetGlow:SetVertexColor(1, 1, 1, 0)
    f.targetGlow = targetGlow

    -- Target-of-Target: who is this enemy attacking? Class icon left of the
    -- frame; red pulsing border when it's YOU, green cross when your healer.
    local tot = CreateFrame("Frame", nil, f, "BackdropTemplate")
    tot:SetSize(20, 20)
    tot:SetPoint("RIGHT", f, "LEFT", -16, 0)
    tot:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    tot:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
    tot:SetBackdropBorderColor(0, 0, 0, 0.9)

    local totIcon = tot:CreateTexture(nil, "ARTWORK")
    totIcon:SetPoint("TOPLEFT", 2, -2)
    totIcon:SetPoint("BOTTOMRIGHT", -2, 2)
    tot.icon = totIcon

    local totHealer = tot:CreateTexture(nil, "OVERLAY")
    totHealer:SetSize(10, 10)
    totHealer:SetPoint("TOPRIGHT", 4, 4)
    totHealer:SetAtlas("roleicon-tiny-healer")
    totHealer:Hide()
    tot.healerMark = totHealer

    local totAg = tot:CreateAnimationGroup()
    totAg:SetLooping("BOUNCE")
    local totAnim = totAg:CreateAnimation("Alpha")
    totAnim:SetFromAlpha(1)
    totAnim:SetToAlpha(0.45)
    totAnim:SetDuration(0.4)
    tot.pulse = totAg

    tot:Hide()
    f.tot = tot

    -- Stealth eye (opponent left visibility)
    local stealth = f:CreateFontString(nil, "OVERLAY")
    stealth:SetFont("Fonts\\FRIZQT__.TTF", math.max(10, math.floor(h * 0.3)), "OUTLINE")
    stealth:SetPoint("CENTER", hp, "CENTER", 0, 0)
    stealth:SetText("|cffaaaaffStealth|r")
    stealth:Hide()
    f.stealthText = stealth

    -- Trinket, right of the frame
    local tSize = self:GetSetting("trinketSize")
    local trinket = CreateFrame("Frame", nil, f, "BackdropTemplate")
    trinket:SetSize(tSize, tSize)
    trinket:SetPoint("LEFT", f, "RIGHT", 6, 0)
    trinket:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    trinket:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
    trinket:SetBackdropBorderColor(tr, tg, tb, 0.9)

    local tIcon = trinket:CreateTexture(nil, "ARTWORK")
    tIcon:SetPoint("TOPLEFT", 1, -1)
    tIcon:SetPoint("BOTTOMRIGHT", -1, 1)
    tIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tIcon:SetTexture(GENERIC_TRINKET_ICON)
    trinket.icon = tIcon

    local tCd = CreateFrame("Cooldown", nil, trinket, "CooldownFrameTemplate")
    tCd:SetAllPoints(tIcon)
    tCd:SetDrawEdge(false)
    if tCd.SetHideCountdownNumbers then tCd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(tCd, tSize)
    trinket.cd = tCd
    f.trinket = trinket

    -- Racial, right of the trinket (side-by-side)
    local rSize = math.floor(tSize * 0.85)
    local racial = CreateFrame("Frame", nil, f, "BackdropTemplate")
    racial:SetSize(rSize, rSize)
    racial:SetPoint("LEFT", trinket, "RIGHT", 4, 0)
    racial:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    racial:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
    racial:SetBackdropBorderColor(0.65, 0.55, 0.25, 0.9)

    local rIcon = racial:CreateTexture(nil, "ARTWORK")
    rIcon:SetPoint("TOPLEFT", 1, -1)
    rIcon:SetPoint("BOTTOMRIGHT", -1, 1)
    rIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    rIcon:SetTexture(QUESTION_ICON)
    racial.icon = rIcon

    local rCd = CreateFrame("Cooldown", nil, racial, "CooldownFrameTemplate")
    rCd:SetAllPoints(rIcon)
    rCd:SetDrawEdge(false)
    if rCd.SetHideCountdownNumbers then rCd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(rCd, rSize)
    racial.cd = rCd
    f.racial = racial

    -- Dispel CD, right of the racial (teal border) -- enemy healer's dispel
    local dispel = CreateFrame("Frame", nil, f, "BackdropTemplate")
    dispel:SetSize(rSize, rSize)
    dispel:SetPoint("LEFT", racial, "RIGHT", 4, 0)
    dispel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    dispel:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
    dispel:SetBackdropBorderColor(0.20, 0.75, 0.70, 0.9)

    local dIcon = dispel:CreateTexture(nil, "ARTWORK")
    dIcon:SetPoint("TOPLEFT", 1, -1)
    dIcon:SetPoint("BOTTOMRIGHT", -1, 1)
    dIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    dIcon:SetTexture(QUESTION_ICON)
    dispel.icon = dIcon

    local dCd = CreateFrame("Cooldown", nil, dispel, "CooldownFrameTemplate")
    dCd:SetAllPoints(dIcon)
    dCd:SetDrawEdge(false)
    if dCd.SetHideCountdownNumbers then dCd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(dCd, rSize)
    dispel.cd = dCd
    dispel:Hide() -- shown once the class is known to have a dispel
    f.dispel = dispel

    -- Mini castbar first (the DR tray anchors below it)
    self:AttachCastbar(f, unit)

    -- Native DR tray under the frame
    if self:GetSetting("showDR") ~= false then
        self:AttachDRTray(f, unit)
    end

    -- C-side visibility: RegisterUnitWatch calls SetAttribute internally, which
    -- is BLOCKED in combat -> only arm it out of combat; if we're in combat now,
    -- SetWatched re-arms it on the next PLAYER_REGEN_ENABLED.
    if not InCombatLockdown() then
        RegisterUnitWatch(f)
        f.watched = true
    else
        f.watched = false
        f._needsWatch = true
    end

    f:Hide()
    self.frames[i] = f
    return f
end

-- Toggle between unit-watch (live) and manual control (prep room / test mode)
function ArenaFrames:SetWatched(f, watched)
    if InCombatLockdown() then return end
    if watched and not f.watched then
        RegisterUnitWatch(f)
        f.watched = true
    elseif not watched and f.watched then
        UnregisterUnitWatch(f)
        f.watched = false
    end
end

-- ---- Updates -------------------------------------------------------------------
function ArenaFrames:UpdateSpec(i)
    local f = self.frames[i]
    if not f then return end
    local specID = GetArenaOpponentSpec and GetArenaOpponentSpec(i)
    specID = Util.Plain(specID)
    if specID and specID > 0 and GetSpecializationInfoByID then
        local _, specName, _, icon, _, classFile = GetSpecializationInfoByID(specID)
        if icon then f.specIcon:SetTexture(icon) end
        if self:GetSetting("showName") ~= false and specName then
            f.nameText:SetText(specName)
        end
        local cc = classFile and RAID_CLASS_COLORS and JugoUI.Util.ClassColorTable(classFile)
        if cc then
            f.hp:SetStatusBarColor(cc.r, cc.g, cc.b)
            JugoUI.Util.SetGradient(f.accent, "HORIZONTAL", cc.r, cc.g, cc.b, 1, cc.r, cc.g, cc.b, 0.10)
            f.specDivider:SetColorTexture(cc.r, cc.g, cc.b, 0.9)
        end
        f.specKnown = true

        -- Expected dispel for this class/spec (icon pre-filled, CD on cast)
        local _, _, _, _, role = GetSpecializationInfoByID(specID)
        self:UpdateDispelIcon(f, classFile, role)
    end
end

function ArenaFrames:UpdateDispelIcon(f, classFile, role)
    if not f.dispel then return end
    if self:GetSetting("showDispel") == false then
        f.dispel:Hide()
        return
    end
    local cf = JugoUI.Util.Plain(classFile)  -- 12.1: secret token cannot index a table
    local entry = cf and CLASS_DISPEL[cf]
    if not entry then
        f.dispel:Hide()
        return
    end
    local spellID = (role == "HEALER" and entry.healer) or entry.default
    if spellID ~= f.dispel.spellID then
        f.dispel.spellID = spellID
        local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
        if tex and not Util.IsSecret(tex) then f.dispel.icon:SetTexture(tex) end
    end
    f.dispel:Show()
end

function ArenaFrames:UpdateAbsorb(i)
    local f = self.frames[i]
    if not f or not f.absorbBar then return end
    if self:GetSetting("showAbsorbs") == false or not UnitExists(f.unit) then
        f.absorbBar:SetValue(0)
        return
    end
    if UnitGetTotalAbsorbs then
        Util.SetBarValue(f.absorbBar, UnitGetTotalAbsorbs(f.unit), UnitHealthMax(f.unit))
    end
end

function ArenaFrames:UpdateHealth(i)
    local f = self.frames[i]
    if not f then return end
    local unit = f.unit
    if not UnitExists(unit) then return end
    Util.SetBarValue(f.hp, UnitHealth(unit), UnitHealthMax(unit))
    f.hpText:SetText(Util.HealthPercentText(unit) or "")
    local dead = Util.Plain(UnitIsDeadOrGhost(unit))
    if dead then
        f.hp:SetValue(0)
        f.hpText:SetText("TOT")
        f.specIcon:SetDesaturated(true)
    else
        f.specIcon:SetDesaturated(false)
    end
end

function ArenaFrames:UpdatePower(i)
    local f = self.frames[i]
    if not f or not UnitExists(f.unit) then return end
    Util.SetBarValue(f.pp, UnitPower(f.unit), UnitPowerMax(f.unit))
    local r, g, b = Util.GetPowerColor(Util.Plain(UnitPowerType(f.unit)) or 0)
    if r then f.pp:SetStatusBarColor(r, g, b) end
end

function ArenaFrames:UpdateTrinket(i)
    local f = self.frames[i]
    if not f then return end
    local trinket = f.trinket
    if self:GetSetting("showTrinket") == false then
        trinket:Hide()
        return
    end
    trinket:Show()
    -- Reuse the Trinkets module's icon cache (filled by ARENA_CROWD_CONTROL_SPELL_UPDATE)
    local cache = JugoUI.Trinkets and JugoUI.Trinkets.arenaIcons
    trinket.icon:SetTexture((cache and cache[i]) or GENERIC_TRINKET_ICON)
    if C_PvP and C_PvP.GetArenaCrowdControlDuration and trinket.cd.SetCooldownFromDurationObject then
        local dur = C_PvP.GetArenaCrowdControlDuration(f.unit)
        if dur then
            pcall(trinket.cd.SetCooldownFromDurationObject, trinket.cd, dur, true)
        elseif trinket.cd.Clear then
            trinket.cd:Clear()
        end
    end
end

-- Racial icon from the unit's race; the cooldown starts when we see the cast.
function ArenaFrames:UpdateRacial(i)
    local f = self.frames[i]
    if not f or not f.racial then return end
    if self:GetSetting("showRacial") == false then
        f.racial:Hide()
        return
    end
    f.racial:Show()
    local unit = f.unit
    if UnitExists(unit) then
        local raceToken = Util.Plain(select(2, UnitRace(unit)))
        local spellID = raceToken and RACE_TO_SPELL[raceToken]
        if spellID and spellID ~= f.racial.spellID then
            f.racial.spellID = spellID
            local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
            if tex and not Util.IsSecret(tex) then f.racial.icon:SetTexture(tex) end
        end
    end
end

-- A successful cast from arenaN: start racial CD / apply shared trinket<->racial CD.
-- spellID is secret in restricted instances -- then we simply can't match (same
-- limitation for every addon).
function ArenaFrames:OnArenaSpellSucceeded(i, spellID)
    local f = self.frames[i]
    if not f then return end
    local now = GetTime()

    local data = RACIAL_SPELLS[spellID]
    if data and f.racial then
        f.racial.spellID = spellID
        local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
        if tex and not Util.IsSecret(tex) then f.racial.icon:SetTexture(tex) end
        f.racial.cd:SetCooldown(now, data.duration)
        return
    end

    -- Trinket used: racials with a shared CD get locked for their shared time
    -- (the trinket CD itself comes from the authoritative C_PvP duration object)
    if TRINKET_SPELLS[spellID] and f.racial and f.racial.spellID then
        local rData = RACIAL_SPELLS[f.racial.spellID]
        if rData and rData.shared then
            f.racial.cd:SetCooldown(now, rData.shared)
        end
        return
    end

    -- Dispel used: start the dispel cooldown
    local dispelCD = DISPEL_CDS[spellID]
    if dispelCD and f.dispel and self:GetSetting("showDispel") ~= false then
        f.dispel.spellID = spellID
        local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
        if tex and not Util.IsSecret(tex) then f.dispel.icon:SetTexture(tex) end
        f.dispel:Show()
        f.dispel.cd:SetCooldown(now, dispelCD)
    end
end

-- Target-of-Target: arenaNtarget tells us who this enemy is attacking.
-- Most unit reads are secret in arena -> everything is Plain-guarded; when the
-- class can't be read we still show the question mark so the slot is visible.
function ArenaFrames:UpdateToT(i)
    local f = self.frames[i]
    if not f or not f.tot then return end
    if self:GetSetting("showToT") == false then
        f.tot.pulse:Stop()
        f.tot:Hide()
        return
    end
    local totUnit = f.unit .. "target"
    if not UnitExists(f.unit) or not UnitExists(totUnit) then
        f.tot.pulse:Stop()
        f.tot:Hide()
        return
    end

    -- Class icon of the victim
    local classFile = Util.Plain(UnitClassBase and UnitClassBase(totUnit))
        or Util.Plain(select(2, UnitClass(totUnit)))
    local atlas = classFile and GetClassAtlas and GetClassAtlas(classFile)
    if atlas then
        f.tot.icon:SetAtlas(atlas)
    else
        f.tot.icon:SetTexture(QUESTION_ICON)
        f.tot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end

    -- Red alarm border + pulse when YOU are the target
    local onMe = Util.Plain(UnitIsUnit(totUnit, "player"))
    if onMe then
        f.tot:SetBackdropBorderColor(1, 0.15, 0.15, 1)
        f.tot.pulse:Play()
    else
        f.tot:SetBackdropBorderColor(0, 0, 0, 0.9)
        f.tot.pulse:Stop()
        f.tot:SetAlpha(1)
    end

    -- Healer cross when a friendly healer is the target
    local isFriendlyHealer = Util.Plain(UnitIsFriend("player", totUnit))
        and Util.Plain(UnitGroupRolesAssigned(totUnit)) == "HEALER"
    f.tot.healerMark:SetShown(isFriendlyHealer and true or false)

    f.tot:Show()
end

-- Test-mode DR preview: the native tray only renders in a real arena, so show
-- the 4 PvP DR category icons as placeholders while unlocked.
function ArenaFrames:ShowTestDR(f, show)
    if show and not f.testDR then
        local row = CreateFrame("Frame", nil, f)
        row:SetPoint("TOPLEFT", f.castbar or f, "BOTTOMLEFT", 0, -3)
        row:SetSize(4 * 22, 20)
        local cats = Enum and Enum.SpellDiminishCategory and {
            Enum.SpellDiminishCategory.Stun, Enum.SpellDiminishCategory.Incapacitate,
            Enum.SpellDiminishCategory.Silence, Enum.SpellDiminishCategory.Disorient,
        } or {}
        for n = 1, 4 do
            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(20, 20)
            icon:SetPoint("LEFT", (n - 1) * 22, 0)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            local tex = QUESTION_ICON
            local cat = cats[n]
            if cat and C_SpellDiminish and C_SpellDiminish.GetSpellDiminishCategoryInfo then
                local ok, info = pcall(C_SpellDiminish.GetSpellDiminishCategoryInfo, cat)
                if ok and info and info.iconFileID then tex = info.iconFileID end
            end
            icon:SetTexture(tex)
        end
        f.testDR = row
    end
    if f.testDR then f.testDR:SetShown(show and self:GetSetting("showDR") ~= false) end
end

function ArenaFrames:UpdateTargetHighlight()
    for i = 1, MAX do
        local f = self.frames[i]
        if f and f:IsShown() then
            local isTarget = Util.Plain(UnitIsUnit("target", f.unit))
            f.targetGlow:SetVertexColor(1, 1, 1, isTarget and 0.55 or 0)
        end
    end
end

-- Visibility itself is owned by RegisterUnitWatch; we only style (alpha is
-- not a protected operation, so stealth dimming is combat-legal).
function ArenaFrames:UpdateVisibility(i, state)
    local f = self.frames[i]
    if not f then return end
    if state == "unseen" then
        f:SetAlpha(0.55)
        f.stealthText:Show()
    else
        f:SetAlpha(1)
        f.stealthText:Hide()
    end
end

function ArenaFrames:UpdateFrame(i)
    local f = self:CreateArenaFrame(i)
    local unit = "arena" .. i
    local specID = GetArenaOpponentSpec and Util.Plain(GetArenaOpponentSpec(i))

    -- Prep room: spec is known but the unit doesn't exist yet -> unit watch
    -- would keep the frame hidden, so take manual control (we're out of combat
    -- in the prep room by definition).
    if not UnitExists(unit) and specID and specID > 0 and not InCombatLockdown() then
        self:SetWatched(f, false)
        f:Show()
    elseif UnitExists(unit) then
        self:SetWatched(f, true)
    elseif not self.unlocked and not InCombatLockdown() then
        self:SetWatched(f, true) -- re-arm; watch hides it when no unit
    end

    self:UpdateSpec(i)
    if UnitExists(unit) then
        self:UpdateHealth(i)
        self:UpdatePower(i)
    end
    self:UpdateTrinket(i)
    self:UpdateRacial(i)
    self:UpdateAbsorb(i)
    self:UpdateToT(i)
    -- (Re-)steal Blizzard's live DR tray; cheap no-op when already attached
    self:AttachDRTray(f, unit)
end

function ArenaFrames:UpdateAll()
    if self:GetSetting("enabled") == false then return end
    local _, instanceType = IsInInstance()
    local inArena = instanceType == "arena"
    if inArena or self.unlocked then
        for i = 1, MAX do self:UpdateFrame(i) end
    end
    if inArena then
        self:HideBlizzard()
        if JugoUI.Trinkets and JugoUI.Trinkets.RequestAll then JugoUI.Trinkets:RequestAll() end
        -- Blizzard builds the member frames (and their DR trays) lazily; keep
        -- re-grabbing while in the arena so a late tray still gets attached.
        if not self._drTicker then
            self._drTicker = C_Timer.NewTicker(2, function()
                local _, t = IsInInstance()
                if t ~= "arena" then
                    if ArenaFrames._drTicker then ArenaFrames._drTicker:Cancel() end
                    ArenaFrames._drTicker = nil
                    return
                end
                for j = 1, MAX do
                    local fr = ArenaFrames.frames[j]
                    if fr then ArenaFrames:AttachDRTray(fr, fr.unit) end
                end
            end)
        end
    end
    self:UpdateTargetHighlight()
end

-- ---- Unlock / Lock / Apply ------------------------------------------------------
function ArenaFrames:Unlock()
    if self:GetSetting("enabled") == false then
        print(JugoUI.T("|cff00cc66JugoUI:|r Arena Frames sind deaktiviert (PvP-Settings)."))
        return
    end
    if InCombatLockdown() then
        print(JugoUI.T("|cff00cc66JugoUI:|r Nicht im Kampf möglich."))
        return
    end
    self.unlocked = true
    local c = self:GetContainer()
    for i = 1, MAX do
        local f = self:CreateArenaFrame(i)
        self:SetWatched(f, false)
        f.nameText:SetText("Arena " .. i)
        f.hp:SetMinMaxValues(0, 1)
        f.hp:SetValue(1 - (i - 1) * 0.25)
        f.pp:SetMinMaxValues(0, 1)
        f.pp:SetValue(0.7)
        f.racial:SetShown(self:GetSetting("showRacial") ~= false)
        if f.dispel and self:GetSetting("showDispel") ~= false then
            f.dispel:Show()
        end
        if f.absorbBar and self:GetSetting("showAbsorbs") ~= false then
            f.absorbBar:SetMinMaxValues(0, 1)
            f.absorbBar:SetValue(0.30)
        end
        if f.tot and self:GetSetting("showToT") ~= false then
            local _, myClass = UnitClass("player")
            local atlas = myClass and GetClassAtlas and GetClassAtlas(myClass)
            if atlas then f.tot.icon:SetAtlas(atlas) end
            f.tot:SetBackdropBorderColor(1, 0.15, 0.15, 1)
            f.tot:Show()
        end
        self:ShowTestDR(f, true)
        f:Show()
    end
    c.overlay:Show()
end

function ArenaFrames:Lock()
    self.unlocked = false
    local c = self.container
    if c then c.overlay:Hide() end
    if not InCombatLockdown() then
        for i = 1, MAX do
            local f = self.frames[i]
            if f then
                self:ShowTestDR(f, false)
                f:Hide()
                self:SetWatched(f, true) -- watch shows it again if a unit exists
            end
        end
    end
    self:UpdateAll()
end

function ArenaFrames:ResetPosition()
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.arenaframes then
        JugoUI.db.profile.arenaframes.position = nil
    end
    if self.container then
        self.container:ClearAllPoints()
        self.container:SetPoint("RIGHT", UIParent, "RIGHT", -120, 80)
    end
end

function ArenaFrames:ApplySettings()
    local w = self:GetSetting("width")
    local h = self:GetSetting("height")
    local spacing = self:GetSetting("spacing")
    local tSize = self:GetSetting("trinketSize")

    if self.container then
        self.container:SetSize(w, 3 * (h + spacing))
    end
    for i = 1, MAX do
        local f = self.frames[i]
        if f and not InCombatLockdown() then
            f:SetSize(w, h)
            f:SetPoint("TOPLEFT", 0, -(i - 1) * (h + spacing))
            f.trinket:SetSize(tSize, tSize)
            Util.StyleCooldownText(f.trinket.cd, tSize)
            f.trinket:SetShown(self:GetSetting("showTrinket") ~= false)
            if f.racial then
                local rSize = math.floor(tSize * 0.85)
                f.racial:SetSize(rSize, rSize)
                Util.StyleCooldownText(f.racial.cd, rSize)
                f.racial:SetShown(self:GetSetting("showRacial") ~= false)
                if f.dispel then
                    f.dispel:SetSize(rSize, rSize)
                    Util.StyleCooldownText(f.dispel.cd, rSize)
                    if self:GetSetting("showDispel") == false then f.dispel:Hide() end
                end
            end
            if f.absorbBar and self:GetSetting("showAbsorbs") == false then
                f.absorbBar:SetValue(0)
            end
            if f.tot and self:GetSetting("showToT") == false then
                f.tot.pulse:Stop()
                f.tot:Hide()
            end
            if f.drTray then f.drTray:SetShown(self:GetSetting("showDR") ~= false) end
            if f.castbar and self:GetSetting("showCastbar") == false then f.castbar:Hide() end
            f.nameText:SetFont(Util.NAME_FONT, math.max(9, math.floor(h * 0.26)), "OUTLINE")
            f.hpText:SetFont("Fonts\\FRIZQT__.TTF", math.max(9, math.floor(h * 0.26)), "OUTLINE")
        end
    end
    self:UpdateAll()
end

-- ---- Init -----------------------------------------------------------------------
function ArenaFrames:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    if self:GetSetting("enabled") == false then return end

    -- Build out of combat at login so the secure attributes are set cleanly
    self:GetContainer()
    for i = 1, MAX do self:CreateArenaFrame(i) end

    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("ARENA_OPPONENT_UPDATE")
    JugoUI.RegEvent(f, "ARENA_PREP_OPPONENT_SPECIALIZATIONS")
    JugoUI.RegEvent(f, "PVP_MATCH_STATE_CHANGED")  -- retail-only
    f:RegisterEvent("UNIT_HEALTH")
    f:RegisterEvent("UNIT_MAXHEALTH")
    f:RegisterEvent("UNIT_POWER_UPDATE")
    f:RegisterEvent("UNIT_ABSORB_AMOUNT_CHANGED")
    f:RegisterEvent("UNIT_TARGET")
    f:RegisterEvent("PLAYER_TARGET_CHANGED")
    JugoUI.RegEvent(f, "ARENA_COOLDOWNS_UPDATE")            -- not on all flavors
    JugoUI.RegEvent(f, "ARENA_CROWD_CONTROL_SPELL_UPDATE")  -- not on all flavors
    f:RegisterEvent("UNIT_SPELLCAST_START")
    f:RegisterEvent("UNIT_SPELLCAST_STOP")
    f:RegisterEvent("UNIT_SPELLCAST_FAILED")
    f:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
    f:RegisterEvent("UNIT_SPELLCAST_DELAYED")
    f:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
    f:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
    f:RegisterEvent("UNIT_SPELLCAST_CHANNEL_UPDATE")
    f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
        if event == "PLAYER_REGEN_ENABLED" then
            -- Re-arm any frame whose unit watch was blocked in combat
            for i = 1, MAX do
                local fr = ArenaFrames.frames[i]
                if fr and fr._needsWatch and not fr.watched then
                    RegisterUnitWatch(fr)
                    fr.watched = true
                    fr._needsWatch = nil
                end
            end
            return
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local i = tonumber(arg1 and tostring(arg1):match("^arena(%d)$"))
            local spellID = Util.Plain(arg3)
            if i and spellID then ArenaFrames:OnArenaSpellSucceeded(i, spellID) end
        elseif event:find("^UNIT_SPELLCAST") then
            local i = tonumber(arg1 and tostring(arg1):match("^arena(%d)$"))
            if i then ArenaFrames:UpdateCast(i) end
        elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
            local i = tonumber(arg1 and tostring(arg1):match("^arena(%d)$"))
            if i then
                ArenaFrames:UpdateHealth(i)
                if event == "UNIT_MAXHEALTH" then ArenaFrames:UpdateAbsorb(i) end
            end
        elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
            local i = tonumber(arg1 and tostring(arg1):match("^arena(%d)$"))
            if i then ArenaFrames:UpdateAbsorb(i) end
        elseif event == "UNIT_TARGET" then
            local i = tonumber(arg1 and tostring(arg1):match("^arena(%d)$"))
            if i then ArenaFrames:UpdateToT(i) end
        elseif event == "UNIT_POWER_UPDATE" then
            local i = tonumber(arg1 and tostring(arg1):match("^arena(%d)$"))
            if i then ArenaFrames:UpdatePower(i) end
        elseif event == "PLAYER_TARGET_CHANGED" then
            ArenaFrames:UpdateTargetHighlight()
        elseif event == "ARENA_OPPONENT_UPDATE" then
            local i = tonumber(arg1 and tostring(arg1):match("^arena(%d)$"))
            if i then
                ArenaFrames:UpdateFrame(i)
                ArenaFrames:UpdateVisibility(i, arg2)
            end
            ArenaFrames:HideBlizzard()
        elseif event == "ARENA_COOLDOWNS_UPDATE" or event == "ARENA_CROWD_CONTROL_SPELL_UPDATE" then
            C_Timer.After(0.2, function()
                for i = 1, MAX do ArenaFrames:UpdateTrinket(i) end
            end)
        else -- PEW / prep / match state
            C_Timer.After(0.3, function() ArenaFrames:UpdateAll() end)
        end
    end)
    self.eventFrame = f

    self:UpdateAll()
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function() ArenaFrames:Initialize() end)
end)

-- Slash for quick testing
SLASH_JUGOARENA1 = "/jugoarena"
SlashCmdList["JUGOARENA"] = function(msg)
    if msg == "unlock" or msg == "test" then
        ArenaFrames:Unlock()
    elseif msg == "lock" then
        ArenaFrames:Lock()
    elseif msg == "reset" then
        ArenaFrames:ResetPosition()
    else
        print("|cff00cc66JugoUI Arena Frames:|r /jugoarena test | lock | reset")
    end
end
