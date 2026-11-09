-- JugoUI Arena Enemy Frames
-- arena1-3 with spec icon, class-coloured health, trinket / racial / dispel
-- cooldowns, a mini castbar and Blizzard's NATIVE Midnight DR tray on each frame.
-- Secret-safe: health through SetBarValue (secrets are accepted by untainted
-- bars), trinket through C_PvP duration objects, spec through
-- GetArenaOpponentSpec (works in the prep room too).
-- Click targeting through SecureUnitButtonTemplate (left = target, right = focus).
--
-- The frames are secure: everything that touches them (attributes, unit watch,
-- size, position) happens out of combat; a request made in combat waits for its
-- end (Util.AfterCombat). One state decides what they do:
--     active (module on)  x  unlocked (test mode)  x  prep (spec known, unit not yet)

local ADDON_NAME, JugoUI = ...
local C_Spell = JugoUI.CSpell   -- never the global: see Core/Compat.lua
local Util = JugoUI.Util
local Kit = JugoUI.PvPKit

local AF = JugoUI.Core:CreateModule("ArenaFrames", true)
JugoUI.ArenaFrames = AF

local MAX = Kit.MAX_ARENA
local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local GENERIC_TRINKET_ICON = 133453
local QUESTION_ICON = 134400
local CAST_HEIGHT = 14

AF.defaults = {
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

-- Racial cooldowns; shared = the cooldown the racial puts on the PvP trinket (and back).
local RACIAL_SPELLS = {
    -- Alliance
    [59752]  = { duration = 180, shared = 90 },  -- Human - Will to Survive
    [20594]  = { duration = 120, shared = 30 },  -- Dwarf - Stoneform
    [265221] = { duration = 120, shared = 30 },  -- Dark Iron Dwarf - Fireblood
    [58984]  = { duration = 120 },               -- Night Elf - Shadowmeld
    [20589]  = { duration =  60 },               -- Gnome - Escape Artist
    [59542]  = { duration = 180 },               -- Draenei - Gift of the Naaru
    [68992]  = { duration = 120 },               -- Worgen - Darkflight
    [107079] = { duration = 120 },               -- Pandaren - Quaking Palm
    [255647] = { duration = 150 },               -- Lightforged - Light's Judgment
    [256948] = { duration = 180 },               -- Void Elf - Spatial Rift
    [287712] = { duration = 160 },               -- Kul Tiran - Haymaker
    [312924] = { duration = 180 },               -- Mechagnome - H.O.L.O.
    [312411] = { duration =  90 },               -- Vulpera - Bag of Tricks
    [436344] = { duration = 120 },               -- Earthen - Azerite Surge
    -- Horde
    [33697]  = { duration = 120 },               -- Orc - Blood Fury
    [20549]  = { duration =  90 },               -- Tauren - War Stomp
    [26297]  = { duration = 180 },               -- Troll - Berserking
    [274738] = { duration = 120 },               -- Mag'har - Ancestral Call
    [291944] = { duration = 160 },               -- Zandalari - Regeneratin'
    [202719] = { duration =  90 },               -- Blood Elf - Arcane Torrent
    [69070]  = { duration =  90 },               -- Goblin - Rocket Jump
    [7744]   = { duration = 120, shared = 30 },  -- Undead - Will of the Forsaken
    [260364] = { duration = 180 },               -- Nightborne - Arcane Pulse
    [368970] = { duration =  90 },               -- Dracthyr - Tail Swipe
}

-- Race token (UnitRace, second return) -> racial spellID, for the icon
local RACE_TO_SPELL = {
    Human = 59752, Dwarf = 20594, DarkIronDwarf = 265221, NightElf = 58984,
    Gnome = 20589, Draenei = 59542, Worgen = 68992, Pandaren = 107079,
    LightforgedDraenei = 255647, VoidElf = 256948, KulTiran = 287712,
    Mechagnome = 312924, Vulpera = 312411, EarthenDwarf = 436344,
    Orc = 33697, Tauren = 20549, Troll = 26297, MagharOrc = 274738,
    ZandalariTroll = 291944, BloodElf = 202719, Goblin = 69070,
    Scourge = 7744, Undead = 7744, Nightborne = 260364, Dracthyr = 368970,
}

-- PvP trinket spells (for the shared-cooldown link to the racials)
local TRINKET_SPELLS = { [336126] = true, [195710] = true, [336135] = true }

-- Defensive dispels + cooldowns (offensive purges have no cooldown and are skipped)
local DISPEL_CDS = {
    [527] = 8, [32375] = 45,        -- Priest: Purify, Mass Dispel
    [2782] = 8, [88423] = 8,        -- Druid: Remove Corruption, Nature's Cure
    [213644] = 8, [4987] = 8,       -- Paladin: Cleanse Toxins, Cleanse
    [115450] = 8,                   -- Monk: Detox
    [51886] = 8, [77130] = 8,       -- Shaman: Cleanse Spirit, Purify Spirit
    [475] = 8,                      -- Mage: Remove Curse
    [360823] = 8, [374251] = 45,    -- Evoker: Naturalize, Cauterizing Flame
}

-- Expected dispel per class (the healer variant when the spec is a healer)
local CLASS_DISPEL = {
    PRIEST  = { default = 527 },
    DRUID   = { default = 2782, healer = 88423 },
    PALADIN = { default = 213644, healer = 4987 },
    MONK    = { default = 115450, healer = 115450 },
    SHAMAN  = { default = 51886, healer = 77130 },
    MAGE    = { default = 475 },
    EVOKER  = { default = 360823, healer = 360823 },
}

-- unit events -> what to refresh
local UNIT_EVENTS = {
    UNIT_HEALTH = "health", UNIT_MAXHEALTH = "health",
    UNIT_POWER_UPDATE = "power", UNIT_MAXPOWER = "power", UNIT_DISPLAYPOWER = "power",
    UNIT_ABSORB_AMOUNT_CHANGED = "absorb",
    UNIT_TARGET = "tot",
    UNIT_SPELLCAST_START = "cast", UNIT_SPELLCAST_STOP = "cast", UNIT_SPELLCAST_FAILED = "cast",
    UNIT_SPELLCAST_INTERRUPTED = "cast", UNIT_SPELLCAST_DELAYED = "cast",
    UNIT_SPELLCAST_CHANNEL_START = "cast", UNIT_SPELLCAST_CHANNEL_STOP = "cast",
    UNIT_SPELLCAST_CHANNEL_UPDATE = "cast",
    UNIT_SPELLCAST_INTERRUPTIBLE = "cast", UNIT_SPELLCAST_NOT_INTERRUPTIBLE = "cast",
    UNIT_SPELLCAST_SUCCEEDED = "succeeded",
}

AF.frames = {}
AF.unlocked = false
AF.built = false
AF.trayState = setmetatable({}, { __mode = "k" })   -- tray -> where Blizzard had it

-- ============================================================================
-- Blizzard's arena frame
-- ============================================================================
local function BlizzardFrames()
    return { _G.CompactArenaFrame, _G.CompactArenaFrameTitle }
end

function AF:ApplyBlizzard()
    Util.AfterCombat("ArenaFrames.blizzard", function()
        local hide = AF.active and AF:GetSetting("hideBlizzard") ~= false
        for _, frame in ipairs(BlizzardFrames()) do
            if hide then Util.HideBlizzardFrame(frame) else Util.RestoreBlizzardFrame(frame) end
        end
    end)
end

-- ============================================================================
-- Native DR tray
-- A tray built by hand gets NO live DR data: only the trays on Blizzard's own
-- CompactArenaFrame members are fed. In a real arena we therefore move Blizzard's
-- tray onto our frame (the member keeps receiving its unit events while hidden)
-- and give it back, exactly as it was, when the frames go away.
-- ============================================================================
local function BlizzardTray(i)
    local caf = _G.CompactArenaFrame
    if not caf and _G.CompactArenaFrame_Generate then
        pcall(_G.CompactArenaFrame_Generate)         -- Blizzard builds it lazily
        caf = _G.CompactArenaFrame
    end
    local member = caf and caf.memberUnitFrames and caf.memberUnitFrames[i]
    return member and member.SpellDiminishStatusTray
end

local function SnapshotTray(tray)
    local state = { parent = tray:GetParent(), points = {} }
    if tray.GetFrameStrata then state.strata = tray:GetFrameStrata() end
    if tray.GetFrameLevel then state.level = tray:GetFrameLevel() end
    for n = 1, (tray.GetNumPoints and tray:GetNumPoints() or 0) do
        state.points[n] = { tray:GetPoint(n) }
    end
    return state
end

function AF:AttachDRTray(f)
    if not self.active or self:GetSetting("showDR") == false then
        self:ReleaseTray(f)
        return
    end
    if not Kit.InArena() then return end
    Kit.EnsureDRTrayUI()

    local tray = BlizzardTray(f.id)
    if not tray then return end
    if InCombatLockdown() and tray.IsProtected and tray:IsProtected() then return end

    if f.drTray ~= tray then
        self:ReleaseTray(f)
        self.trayState[tray] = self.trayState[tray] or SnapshotTray(tray)
        f.drTray = tray
        pcall(tray.SetParent, tray, f)
        tray:ClearAllPoints()
        tray:SetPoint("TOPLEFT", f.castbar or f, "BOTTOMLEFT", 0, -3)
        tray:SetFrameStrata("HIGH")
        tray:SetFrameLevel((f:GetFrameLevel() or 10) + 20)
        if tray.RefreshTrayLayout then pcall(tray.RefreshTrayLayout, tray) end
    end
    if tray.UpdateShownState then
        pcall(tray.UpdateShownState, tray)
    else
        pcall(tray.Show, tray)
    end
end

function AF:ReleaseTray(f)
    local tray = f.drTray
    if not tray then return end
    if InCombatLockdown() and tray.IsProtected and tray:IsProtected() then return end   -- retried by the next update
    f.drTray = nil
    local state = self.trayState[tray]
    self.trayState[tray] = nil
    if not state then return end
    pcall(tray.SetParent, tray, state.parent)
    tray:ClearAllPoints()
    for _, point in ipairs(state.points) do
        pcall(tray.SetPoint, tray, unpack(point))
    end
    if state.strata then pcall(tray.SetFrameStrata, tray, state.strata) end
    if state.level then pcall(tray.SetFrameLevel, tray, state.level) end
    if tray.UpdateShownState then pcall(tray.UpdateShownState, tray) end
end

-- Blizzard builds the member frames (and their trays) lazily: keep trying while
-- we are in the arena, stop the moment we leave.
function AF:EnsureTrayTicker()
    if self.trayTicker then return end
    self.trayTicker = C_Timer.NewTicker(2, function()
        if not AF.active or not Kit.InArena() then
            AF:StopTrayTicker()
            return
        end
        for i = 1, MAX do
            local f = AF.frames[i]
            if f then AF:AttachDRTray(f) end
        end
        AF:ApplyBlizzard()
    end)
end

function AF:StopTrayTicker()
    if self.trayTicker then
        self.trayTicker:Cancel()
        self.trayTicker = nil
    end
end

function AF:SyncDR()
    Kit.RequestDR("ArenaFrames", self.active and self:GetSetting("showDR") ~= false)
end

-- ============================================================================
-- Container + frames
-- ============================================================================
function AF:GetContainer()
    if self.container then return self.container end

    local c = CreateFrame("Frame", "JugoUI_ArenaFrames", UIParent)
    c:SetSize(self:GetSetting("width"), MAX * (self:GetSetting("height") + self:GetSetting("spacing")))
    c:SetFrameStrata("MEDIUM")
    c:SetMovable(true)
    c:SetClampedToScreen(true)

    local pos = self.db and self.db.profile.arenaframes and self.db.profile.arenaframes.position
    if pos then
        c:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        c:SetPoint("RIGHT", UIParent, "RIGHT", -120, 80)
    end

    -- drag overlay (test mode)
    local overlay = CreateFrame("Frame", nil, c, "BackdropTemplate")
    overlay:SetAllPoints()
    overlay:SetFrameLevel(c:GetFrameLevel() + 50)
    overlay:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    overlay:SetBackdropColor(0, 0.5, 0.25, 0.30)
    overlay:SetBackdropBorderColor(0, 0.9, 0.5, 0.9)
    local label = overlay:CreateFontString(nil, "OVERLAY")
    label:SetFont(FONT, 12, "OUTLINE")
    label:SetPoint("CENTER")
    label:SetText(JugoUI.T("Arena Frames\n(ziehen zum Verschieben)"))
    overlay:EnableMouse(true)
    overlay:RegisterForDrag("LeftButton")
    overlay:SetScript("OnDragStart", function()
        if AF.unlocked and not InCombatLockdown() then c:StartMoving() end
    end)
    overlay:SetScript("OnDragStop", function()
        c:StopMovingOrSizing()
        local point, _, relPoint, x, y = c:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        AF:SetSetting("position", { point, relPoint, x, y })
    end)
    overlay:Hide()
    c.overlay = overlay

    self.container = c
    return c
end

-- A cooldown icon (trinket / racial / dispel)
local function MakeIcon(parent, size, border)
    local slot = Kit.CreateIconSlot(parent, nil, size, border)
    slot:Show()
    return slot
end

function AF:BuildCastbar(f)
    local cb = CreateFrame("Frame", nil, f, "BackdropTemplate")
    cb:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -2)
    cb:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -2)
    cb:SetHeight(CAST_HEIGHT)
    cb:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    cb:SetBackdropColor(0.04, 0.045, 0.055, 0.97)
    cb:SetBackdropBorderColor(0, 0, 0, 0.9)

    local icon = cb:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMLEFT", 1, 1)
    icon:SetWidth(CAST_HEIGHT - 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cb.icon = icon

    local bar = CreateFrame("StatusBar", nil, cb)
    bar:SetPoint("TOPLEFT", icon, "TOPRIGHT", 1, 0)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture(JugoUI.Media.textures.hqHealthBar or WHITE)
    bar:SetStatusBarColor(1, 0.62, 0.05)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    cb.bar = bar

    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetTexture(WHITE)
    barBg:SetVertexColor(0.08, 0.08, 0.10, 1)

    -- grey tint over casts that cannot be kicked; follows the secret boolean
    local lock = bar:CreateTexture(nil, "OVERLAY", nil, 1)
    lock:SetAllPoints(bar:GetStatusBarTexture())
    lock:SetColorTexture(0.45, 0.45, 0.50, 0.85)
    lock:SetAlpha(0)
    cb.lock = lock

    local spell = bar:CreateFontString(nil, "OVERLAY")
    spell:SetFont(FONT, 10, "OUTLINE")
    spell:SetPoint("LEFT", 3, 0)
    spell:SetPoint("RIGHT", -3, 0)
    spell:SetJustifyH("LEFT")
    spell:SetWordWrap(false)
    spell:SetTextColor(1, 1, 1)
    cb.spellText = spell

    -- Clients without cast duration objects (classic): tick plain times by hand.
    cb:SetScript("OnUpdate", function(self)
        if not self.manual then return end
        local now = GetTime()
        local p
        if self.channel then p = (self.finish - now) / self.span else p = (now - self.start) / self.span end
        if (self.channel and p <= 0) or (not self.channel and p >= 1) then
            self.manual = false
            self:Hide()
        else
            self.bar:SetValue(p)
        end
    end)

    cb:Hide()
    return cb
end

function AF:BuildFrame(i)
    local c = self:GetContainer()
    local unit = "arena" .. i
    local tr, tg, tb = Util.GetThemeColor()

    -- Secure button: left click targets, right click focuses (works in combat)
    local f = CreateFrame("Button", "JugoUI_ArenaFrame" .. i, c, "SecureUnitButtonTemplate,BackdropTemplate")
    f:SetAttribute("unit", unit)
    f:SetAttribute("type1", "target")
    f:SetAttribute("type2", "focus")
    f:RegisterForClicks("AnyUp")
    f.unit, f.id = unit, i

    -- flat look (same as the unit frames): matte panel, neutral 1px line, accent top line
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    f:SetBackdropColor(unpack(JugoUI.Surface.frame))
    f:SetBackdropBorderColor(unpack(JugoUI.Surface.border))

    local accent = f:CreateTexture(nil, "ARTWORK", nil, 4)
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(2)
    accent:SetTexture(WHITE)
    accent:SetColorTexture(tr, tg, tb, 0.9)
    f.accent = accent

    -- spec icon, left, full height
    local specBg = f:CreateTexture(nil, "BORDER")
    specBg:SetPoint("TOPLEFT", 1, -3)
    specBg:SetColorTexture(0.03, 0.03, 0.05, 1)
    f.specBg = specBg

    local spec = f:CreateTexture(nil, "ARTWORK")
    spec:SetPoint("TOPLEFT", 2, -4)
    spec:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    spec:SetTexture(QUESTION_ICON)                 -- until the spec is known
    f.specIcon = spec

    local divider = f:CreateTexture(nil, "ARTWORK", nil, 4)
    divider:SetPoint("TOPLEFT", specBg, "TOPRIGHT", 0, 0)
    divider:SetPoint("BOTTOMLEFT", specBg, "BOTTOMRIGHT", 0, 0)
    divider:SetWidth(JugoUI.Px(1))
    divider:SetColorTexture(tr, tg, tb, 0.9)
    f.specDivider = divider

    -- health bar (class coloured; secrets go straight into SetValue)
    local hp = CreateFrame("StatusBar", nil, f)
    hp:SetPoint("TOPLEFT", specBg, "TOPRIGHT", 3, 0)
    hp:SetPoint("BOTTOMRIGHT", -2, 8)
    hp:SetStatusBarTexture("Interface/AddOns/JugoUI/Textures/Flat")
    hp:SetStatusBarColor(0.7, 0.7, 0.7)
    hp:SetMinMaxValues(0, 1)
    hp:SetValue(0)
    f.hp = hp

    local hpBg = hp:CreateTexture(nil, "BACKGROUND")
    hpBg:SetAllPoints()
    hpBg:SetTexture(WHITE)
    hpBg:SetVertexColor(0.095, 0.10, 0.115, 1)

    local hpGrad = hp:CreateTexture(nil, "ARTWORK", nil, 1)
    hpGrad:SetAllPoints()
    hpGrad:SetTexture(WHITE)
    hpGrad:Hide()   -- flat style: no gloss

    -- absorb overlay: the shield amount is secret in PvP, but SetValue takes secrets
    local ab = CreateFrame("StatusBar", nil, f)
    ab:SetAllPoints(hp)
    ab:SetFrameLevel(hp:GetFrameLevel() + 1)
    ab:SetStatusBarTexture("Interface\\RaidFrame\\Shield-Fill")
    ab:SetStatusBarColor(0.55, 0.85, 1, 0.60)
    ab:SetMinMaxValues(0, 1)
    ab:SetValue(0)
    ab:EnableMouse(false)
    f.absorbBar = ab

    -- power bar (thin, bottom)
    local pp = CreateFrame("StatusBar", nil, f)
    pp:SetPoint("TOPLEFT", hp, "BOTTOMLEFT", 0, -1)
    pp:SetPoint("BOTTOMRIGHT", -2, 2)
    pp:SetStatusBarTexture(WHITE)
    pp:SetStatusBarColor(0.25, 0.45, 0.95)
    pp:SetMinMaxValues(0, 1)
    pp:SetValue(0)
    f.pp = pp
    local ppBg = pp:CreateTexture(nil, "BACKGROUND")
    ppBg:SetAllPoints()
    ppBg:SetTexture(WHITE)
    ppBg:SetVertexColor(0.06, 0.06, 0.08, 1)

    -- spec name (enemy names are hidden / secret in Midnight arenas) and health percent
    local name = hp:CreateFontString(nil, "OVERLAY")
    name:SetPoint("LEFT", 5, 0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    name:SetTextColor(1, 1, 1)
    f.nameText = name

    local hpText = hp:CreateFontString(nil, "OVERLAY")
    hpText:SetPoint("RIGHT", -4, 0)
    hpText:SetTextColor(1, 1, 1)
    f.hpText = hpText
    name:SetPoint("RIGHT", hpText, "LEFT", -4, 0)

    -- arena number, hanging off the left edge
    local num = f:CreateFontString(nil, "OVERLAY")
    num:SetFont(FONT, 13, "OUTLINE")
    num:SetPoint("RIGHT", f, "LEFT", -4, 0)
    num:SetText(tostring(i))
    num:SetTextColor(tr, tg, tb)

    -- target highlight
    local glow = f:CreateTexture(nil, "OVERLAY", nil, 6)
    glow:SetPoint("TOPLEFT", -2, 2)
    glow:SetPoint("BOTTOMRIGHT", 2, -2)
    glow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or WHITE)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 1, 1, 0)
    f.targetGlow = glow

    -- target of target: whom is this enemy attacking? class icon left of the
    -- frame; red pulsing border when it is YOU, green cross when it is your healer
    local tot = CreateFrame("Frame", nil, f, "BackdropTemplate")
    tot:SetSize(20, 20)
    tot:SetPoint("RIGHT", f, "LEFT", -16, 0)
    tot:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
    tot:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
    tot:SetBackdropBorderColor(0, 0, 0, 0.9)
    tot.icon = tot:CreateTexture(nil, "ARTWORK")
    tot.icon:SetPoint("TOPLEFT", 2, -2)
    tot.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    tot.healerMark = tot:CreateTexture(nil, "OVERLAY")
    tot.healerMark:SetSize(10, 10)
    tot.healerMark:SetPoint("TOPRIGHT", 4, 4)
    tot.healerMark:SetAtlas("roleicon-tiny-healer")
    tot.healerMark:Hide()
    local totAg = tot:CreateAnimationGroup()
    totAg:SetLooping("BOUNCE")
    local totAnim = totAg:CreateAnimation("Alpha")
    totAnim:SetFromAlpha(1)
    totAnim:SetToAlpha(0.45)
    totAnim:SetDuration(0.4)
    tot.pulse = totAg
    tot:Hide()
    f.tot = tot

    -- stealth label (opponent left visibility)
    local stealth = f:CreateFontString(nil, "OVERLAY")
    stealth:SetPoint("CENTER", hp, "CENTER", 0, 0)
    stealth:SetText("|cffaaaaffStealth|r")
    stealth:Hide()
    f.stealthText = stealth

    -- trinket, right of the frame; racial and dispel side by side after it
    f.trinket = MakeIcon(f, 30, { tr, tg, tb, 0.9 })
    f.trinket:SetPoint("LEFT", f, "RIGHT", 6, 0)
    f.trinket.icon:SetTexture(GENERIC_TRINKET_ICON)

    f.racial = MakeIcon(f, 30, { 0.65, 0.55, 0.25, 0.9 })
    f.racial:SetPoint("LEFT", f.trinket, "RIGHT", 4, 0)
    f.racial.icon:SetTexture(QUESTION_ICON)

    f.dispel = MakeIcon(f, 30, { 0.20, 0.75, 0.70, 0.9 })
    f.dispel:SetPoint("LEFT", f.racial, "RIGHT", 4, 0)
    f.dispel.icon:SetTexture(QUESTION_ICON)
    f.dispel:Hide()                      -- shown once the class is known to have a dispel

    f.castbar = self:BuildCastbar(f)

    -- this frame's own unit events
    f.events = CreateFrame("Frame")
    f.events:SetScript("OnEvent", function(_, event, _, _, spellID)
        if not AF.active then return end
        local kind = UNIT_EVENTS[event]
        if kind == "health" then
            AF:UpdateHealth(i)
            if event == "UNIT_MAXHEALTH" then AF:UpdateAbsorb(i) end
        elseif kind == "power" then AF:UpdatePower(i)
        elseif kind == "absorb" then AF:UpdateAbsorb(i)
        elseif kind == "tot" then AF:UpdateToT(i)
        elseif kind == "cast" then AF:UpdateCast(i)
        elseif kind == "succeeded" then
            local id = Util.Plain(spellID)
            if id then AF:OnArenaSpellSucceeded(i, id) end
        end
    end)

    self:LayoutFrame(f)
    f:Hide()
    return f
end

-- The one place that sizes and places a frame and its parts.
function AF:LayoutFrame(f)
    local w, h = self:GetSetting("width"), self:GetSetting("height")
    local spacing, tSize = self:GetSetting("spacing"), self:GetSetting("trinketSize")
    local rSize = math.floor(tSize * 0.85)
    local fontSize = math.max(9, math.floor(h * 0.26))

    f:SetSize(w, h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", self.container, "TOPLEFT", 0, -(f.id - 1) * (h + spacing))
    f.specBg:SetSize(h - 4, h - 4)
    f.specIcon:SetSize(h - 6, h - 6)
    f.nameText:SetFont(Util.NAME_FONT, fontSize, "OUTLINE")
    f.hpText:SetFont(FONT, fontSize, "OUTLINE")
    f.stealthText:SetFont(FONT, math.max(10, math.floor(h * 0.3)), "OUTLINE")

    Kit.SetIconSlotSize(f.trinket, tSize)
    Kit.SetIconSlotSize(f.racial, rSize)
    Kit.SetIconSlotSize(f.dispel, rSize)
end

function AF:LayoutAll()
    if not self.built then return end
    self.container:SetSize(self:GetSetting("width"),
        MAX * (self:GetSetting("height") + self:GetSetting("spacing")))
    for i = 1, MAX do self:LayoutFrame(self.frames[i]) end
end

-- ============================================================================
-- Live state: unit watch / visibility of the secure frames
-- ============================================================================
-- Out of combat only. RegisterUnitWatch makes the frame follow its unit.
function AF:SetWatched(f, watched)
    if (f.watched or false) == watched then return end
    if watched then RegisterUnitWatch(f) else UnregisterUnitWatch(f) end
    f.watched = watched
end

function AF:ApplyLive()
    if not self.built then return end
    for i = 1, MAX do
        local f = self.frames[i]
        if self.active then
            f:SetAlpha(f.stealth and 0.55 or 1)
            if self.unlocked or f.prep then
                self:SetWatched(f, false)
                f:Show()
            else
                self:SetWatched(f, true)
            end
        else
            self:SetWatched(f, false)
            f:Hide()
            f:SetAlpha(1)
        end
    end
    self.container.overlay:SetShown(self.active and self.unlocked)
end

function AF:Reconcile()
    Util.AfterCombat("ArenaFrames.live", function() AF:ApplyLive() end)
end

-- ============================================================================
-- updates
-- ============================================================================
function AF:UpdateSpec(i)
    local f = self.frames[i]
    if not f then return end
    local specID = Util.Plain(GetArenaOpponentSpec and GetArenaOpponentSpec(i))
    if not (specID and specID > 0 and GetSpecializationInfoByID) then return end

    local _, specName, _, icon, role, classFile = GetSpecializationInfoByID(specID)
    if icon then f.specIcon:SetTexture(icon) end
    if self:GetSetting("showName") ~= false and specName then f.nameText:SetText(specName) end
    local cc = classFile and Util.ClassColorTable(classFile)
    if cc then
        f.hp:SetStatusBarColor(cc.r, cc.g, cc.b)
        f.accent:SetColorTexture(cc.r, cc.g, cc.b, 0.9)
        f.specDivider:SetColorTexture(cc.r, cc.g, cc.b, 0.9)
    end
    self:UpdateDispelIcon(f, classFile, role)       -- expected dispel: icon now, cooldown on cast
end

function AF:UpdateDispelIcon(f, classFile, role)
    if self:GetSetting("showDispel") == false then
        f.dispel:Hide()
        return
    end
    local class = Util.Plain(classFile)             -- 12.1: a secret token cannot index a table
    local entry = class and CLASS_DISPEL[class]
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

function AF:UpdateAbsorb(i)
    local f = self.frames[i]
    if not f then return end
    if self:GetSetting("showAbsorbs") == false or not UnitExists(f.unit) or not UnitGetTotalAbsorbs then
        f.absorbBar:SetValue(0)
        return
    end
    Util.SetBarValue(f.absorbBar, UnitGetTotalAbsorbs(f.unit), UnitHealthMax(f.unit))
end

function AF:UpdateHealth(i)
    local f = self.frames[i]
    if not f or not UnitExists(f.unit) then return end
    local unit = f.unit
    Util.SetBarValue(f.hp, UnitHealth(unit), UnitHealthMax(unit))
    f.hpText:SetText(Util.HealthPercentText(unit) or "")
    if Util.Plain(UnitIsDeadOrGhost(unit)) then
        f.hp:SetValue(0)
        f.hpText:SetText("TOT")
        f.specIcon:SetDesaturated(true)
    else
        f.specIcon:SetDesaturated(false)
    end
end

function AF:UpdatePower(i)
    local f = self.frames[i]
    if not f or not UnitExists(f.unit) then return end
    Util.SetBarValue(f.pp, UnitPower(f.unit), UnitPowerMax(f.unit))
    local r, g, b = Util.GetPowerColor(Util.Plain(UnitPowerType(f.unit)) or 0)
    if r then f.pp:SetStatusBarColor(r, g, b) end
end

function AF:UpdateTrinket(i)
    local f = self.frames[i]
    if not f then return end
    local trinket = f.trinket
    if not self.active or self:GetSetting("showTrinket") == false then
        trinket:Hide()
        return
    end
    trinket:Show()
    -- the Trinkets module's icon cache is filled by ARENA_CROWD_CONTROL_SPELL_UPDATE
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

-- Racial icon from the unit's race; the cooldown starts when its cast is seen.
function AF:UpdateRacial(i)
    local f = self.frames[i]
    if not f then return end
    if self:GetSetting("showRacial") == false then
        f.racial:Hide()
        return
    end
    f.racial:Show()
    if UnitExists(f.unit) then
        local token = Util.Plain(select(2, UnitRace(f.unit)))
        local spellID = token and RACE_TO_SPELL[token]
        if spellID and spellID ~= f.racial.spellID then
            f.racial.spellID = spellID
            local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
            if tex and not Util.IsSecret(tex) then f.racial.icon:SetTexture(tex) end
        end
    end
end

-- A successful cast from arenaN: start the racial / dispel cooldown, link the
-- shared trinket <-> racial cooldown. In restricted instances the spellID is
-- secret and nothing matches (the same limit applies to every addon).
function AF:OnArenaSpellSucceeded(i, spellID)
    local f = self.frames[i]
    if not f then return end
    local now = GetTime()

    local racial = RACIAL_SPELLS[spellID]
    if racial then
        f.racial.spellID = spellID
        local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
        if tex and not Util.IsSecret(tex) then f.racial.icon:SetTexture(tex) end
        f.racial.cd:SetCooldown(now, racial.duration)
        return
    end

    -- trinket used: a racial with a shared cooldown is locked for that time (the
    -- trinket itself comes from the authoritative C_PvP duration object)
    if TRINKET_SPELLS[spellID] then
        local own = f.racial.spellID and RACIAL_SPELLS[f.racial.spellID]
        if own and own.shared then f.racial.cd:SetCooldown(now, own.shared) end
        return
    end

    local dispelCD = DISPEL_CDS[spellID]
    if dispelCD and self:GetSetting("showDispel") ~= false then
        f.dispel.spellID = spellID
        local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
        if tex and not Util.IsSecret(tex) then f.dispel.icon:SetTexture(tex) end
        f.dispel:Show()
        f.dispel.cd:SetCooldown(now, dispelCD)
    end
end

-- arenaNtarget says whom this enemy attacks. Most reads are secret in arena:
-- everything is Plain-guarded and an unreadable class shows the question mark.
function AF:UpdateToT(i)
    local f = self.frames[i]
    if not f then return end
    local tot, totUnit = f.tot, f.unit .. "target"
    if not self.active or self:GetSetting("showToT") == false
       or not UnitExists(f.unit) or not UnitExists(totUnit) then
        tot.pulse:Stop()
        tot:Hide()
        return
    end

    local classFile = Util.Plain(UnitClassBase and UnitClassBase(totUnit))
        or Util.Plain(select(2, UnitClass(totUnit)))
    local atlas = classFile and GetClassAtlas and GetClassAtlas(classFile)
    if atlas then
        tot.icon:SetAtlas(atlas)
    else
        tot.icon:SetTexture(QUESTION_ICON)
        tot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end

    if Util.Plain(UnitIsUnit(totUnit, "player")) then      -- red alarm when it is YOU
        tot:SetBackdropBorderColor(1, 0.15, 0.15, 1)
        tot.pulse:Play()
    else
        tot:SetBackdropBorderColor(0, 0, 0, 0.9)
        tot.pulse:Stop()
        tot:SetAlpha(1)
    end

    local healer = Util.Plain(UnitIsFriend("player", totUnit))
        and Util.Plain(UnitGroupRolesAssigned(totUnit)) == "HEALER"
    tot.healerMark:SetShown(healer and true or false)
    tot:Show()
end

-- ---- castbar -----------------------------------------------------------------------------------------------------------
function AF:UpdateCast(i)
    local f = self.frames[i]
    if not f then return end
    local cb = f.castbar
    if not self.active or self:GetSetting("showCastbar") == false then
        cb.manual = false
        cb:Hide()
        return
    end
    local unit = f.unit

    local name, _, texture, startTime, endTime, _, _, notInterruptible = UnitCastingInfo(unit)
    local channel = false
    if not name then
        name, _, texture, startTime, endTime, _, notInterruptible = UnitChannelInfo(unit)
        channel = true
    end
    if not name then
        cb.manual = false
        cb:Hide()
        return
    end

    cb.icon:SetTexture(texture)
    cb.spellText:SetText(name)

    -- Enemy times are secret in rated content: the bar then runs on the secure
    -- timer duration and nothing is computed. Without duration objects the plain
    -- times drive it from OnUpdate.
    local duration
    if channel then duration = UnitChannelDuration and UnitChannelDuration(unit)
    else duration = UnitCastingDuration and UnitCastingDuration(unit) end
    cb.channel = channel
    if duration and cb.bar.SetTimerDuration then
        cb.manual = false
        cb.bar:SetTimerDuration(duration, 1, channel and 1 or 0)
    elseif not Util.IsSecret(startTime) and not Util.IsSecret(endTime) and startTime and endTime then
        cb.start, cb.finish = startTime / 1000, endTime / 1000
        cb.span = math.max(0.001, cb.finish - cb.start)
        cb.manual = true
    else
        cb.manual = false
        cb.bar:SetValue(channel and 1 or 0)
    end

    -- grey when it cannot be kicked; the flag may be a secret boolean
    cb.bar:SetStatusBarColor(channel and 0.1 or 1, channel and 0.75 or 0.62, channel and 1 or 0.05)
    if Util.IsSecret(notInterruptible) then
        Util.SetAlphaFromBoolean(cb.lock, notInterruptible)
    else
        cb.lock:SetAlpha(notInterruptible and 1 or 0)
    end
    cb:Show()
end

-- ---- test mode DR preview ---------------------------------------------------------------------------------------
-- The native tray only renders in a real arena: show the four PvP DR categories as
-- placeholders while unlocked.
function AF:ShowTestDR(f, show)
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

function AF:UpdateTargetHighlight()
    for i = 1, MAX do
        local f = self.frames[i]
        if f and f:IsShown() then
            f.targetGlow:SetVertexColor(1, 1, 1, Util.Plain(UnitIsUnit("target", f.unit)) and 0.55 or 0)
        end
    end
end

-- Visibility itself belongs to RegisterUnitWatch; this only styles (alpha is not a
-- protected operation, so stealth dimming is legal in combat).
function AF:UpdateVisibility(i, state)
    local f = self.frames[i]
    if not f then return end
    f.stealth = (state == "unseen")
    f:SetAlpha(f.stealth and 0.55 or 1)
    f.stealthText:SetShown(f.stealth)
end

function AF:UpdateFrame(i)
    local f = self.frames[i]
    if not (f and self.active) then return end
    local unit = "arena" .. i
    local exists = UnitExists(unit)
    local specID = Util.Plain(GetArenaOpponentSpec and GetArenaOpponentSpec(i))

    -- Prep room: the spec is known, the unit does not exist yet -> unit watch would
    -- keep the frame hidden, so show it by hand (the prep room is out of combat).
    if not InCombatLockdown() and not self.unlocked then
        f.prep = (not exists and specID and specID > 0) and true or false
        if f.prep then
            self:SetWatched(f, false)
            f:Show()
        else
            self:SetWatched(f, true)               -- the watch hides it without a unit
        end
    end

    self:UpdateSpec(i)
    if exists then
        self:UpdateHealth(i)
        self:UpdatePower(i)
    end
    self:UpdateTrinket(i)
    self:UpdateRacial(i)
    self:UpdateAbsorb(i)
    self:UpdateToT(i)
    self:UpdateCast(i)
    self:AttachDRTray(f)
end

function AF:UpdateAll()
    if not (self.active and self.built) then return end
    local inArena = Kit.InArena()

    if inArena or self.unlocked then
        for i = 1, MAX do self:UpdateFrame(i) end
    else
        -- outside the arena: no prep-room leftovers
        for i = 1, MAX do self.frames[i].prep = false end
        self:Reconcile()
    end
    if inArena then
        self:ApplyBlizzard()
        if JugoUI.Trinkets and JugoUI.Trinkets.RequestAll then JugoUI.Trinkets:RequestAll() end
        self:EnsureTrayTicker()
    end
    self:UpdateTargetHighlight()
end

-- ============================================================================
-- events
-- ============================================================================
function AF:OnOpponent(_, unit, reason)
    local i = Kit.ArenaIndex(unit)
    if i then
        self:UpdateFrame(i)
        self:UpdateVisibility(i, reason)
    end
    self:ApplyBlizzard()
end

function AF:OnTrinket()
    if self.trinketSoon then return end
    self.trinketSoon = true
    C_Timer.After(0.2, function()
        self.trinketSoon = nil
        for i = 1, MAX do AF:UpdateTrinket(i) end
    end)
end

function AF:OnWorld()
    if self.worldSoon then return end
    self.worldSoon = true
    C_Timer.After(0.3, function()
        self.worldSoon = nil
        AF:UpdateAll()
    end)
end

function AF:OnCombatEnd()
    self:UpdateAll()           -- whatever was skipped in combat
end

function AF:BindUnitEvents()
    for i = 1, MAX do
        local ev = self.frames[i].events
        ev:UnregisterAllEvents()
        for event in pairs(UNIT_EVENTS) do
            pcall(ev.RegisterUnitEvent, ev, event, "arena" .. i)
        end
    end
end

function AF:UnbindUnitEvents()
    for i = 1, MAX do
        local f = self.frames[i]
        if f then f.events:UnregisterAllEvents() end
    end
end

-- ============================================================================
-- lifecycle
-- ============================================================================
function AF:Build()
    Util.AfterCombat("ArenaFrames.build", function()
        if not AF.active then return end
        if not AF.built then
            AF:GetContainer()
            for i = 1, MAX do AF.frames[i] = AF:BuildFrame(i) end
            AF.built = true
        end
        AF:BindUnitEvents()
        AF:ApplyLive()
        AF:UpdateAll()
    end)
end

function AF:OnEnable()
    self.enabled = true
    self.active = true

    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterEvent("ARENA_OPPONENT_UPDATE", "OnOpponent")
    self:RegisterEvent("PLAYER_TARGET_CHANGED", "UpdateTargetHighlight")
    self:RegisterEventSafe("ARENA_PREP_OPPONENT_SPECIALIZATIONS", "OnWorld")
    self:RegisterEventSafe("PVP_MATCH_STATE_CHANGED", "OnWorld")
    self:RegisterEventSafe("ARENA_COOLDOWNS_UPDATE", "OnTrinket")
    self:RegisterEventSafe("ARENA_CROWD_CONTROL_SPELL_UPDATE", "OnTrinket")

    self:SyncDR()
    self:ApplyBlizzard()
    self:Build()
end

function AF:OnDisable()
    self.enabled = false
    self.active = false
    self.unlocked = false
    self:UnbindUnitEvents()
    self:StopTrayTicker()
    self:SyncDR()
    for i = 1, MAX do
        local f = self.frames[i]
        if f then
            f:SetAlpha(0)                          -- gone at once, even in combat
            self:ReleaseTray(f)
            self:ShowTestDR(f, false)
            f.castbar.manual = false
            f.castbar:Hide()
            f.tot.pulse:Stop()
        end
    end
    self:ApplyBlizzard()                           -- give Blizzard's frame back
    self:Reconcile()                               -- unit watch off + hide, after combat if need be
end

function AF:ApplySettings()
    if not self:Sync() or not self.active then return end
    self:SyncDR()
    self:ApplyBlizzard()
    if not self.built then return end

    Util.AfterCombat("ArenaFrames.layout", function()
        if not AF.active then return end
        AF:LayoutAll()
        for i = 1, MAX do
            local f = AF.frames[i]
            f.trinket:SetShown(AF:GetSetting("showTrinket") ~= false)
            f.racial:SetShown(AF:GetSetting("showRacial") ~= false)
            if AF:GetSetting("showDispel") == false then f.dispel:Hide() end
            if AF:GetSetting("showDR") == false then AF:ReleaseTray(f) end
        end
        AF:UpdateAll()
    end)
end

function AF:OnUpdate()
    self:ApplySettings()
end

-- ============================================================================
-- test mode / position
-- ============================================================================
function AF:Unlock()
    if not self.active then
        print(JugoUI.T("|cff00cc66JugoUI:|r Arena Frames sind deaktiviert (PvP-Settings)."))
        return
    end
    if InCombatLockdown() or not self.built then
        print(JugoUI.T("|cff00cc66JugoUI:|r Nicht im Kampf möglich."))
        return
    end
    self.unlocked = true
    for i = 1, MAX do
        local f = self.frames[i]
        f.nameText:SetText("Arena " .. i)
        f.hp:SetMinMaxValues(0, 1)
        f.hp:SetValue(1 - (i - 1) * 0.25)
        f.pp:SetMinMaxValues(0, 1)
        f.pp:SetValue(0.7)
        f.racial:SetShown(self:GetSetting("showRacial") ~= false)
        f.dispel:SetShown(self:GetSetting("showDispel") ~= false)
        if self:GetSetting("showAbsorbs") ~= false then
            f.absorbBar:SetMinMaxValues(0, 1)
            f.absorbBar:SetValue(0.30)
        end
        if self:GetSetting("showToT") ~= false then
            local _, myClass = UnitClass("player")
            local atlas = myClass and GetClassAtlas and GetClassAtlas(myClass)
            if atlas then f.tot.icon:SetAtlas(atlas) end
            f.tot:SetBackdropBorderColor(1, 0.15, 0.15, 1)
            f.tot:Show()
        end
        self:ShowTestDR(f, true)
    end
    self:ApplyLive()
end

function AF:Lock()
    self.unlocked = false
    if self.built then
        for i = 1, MAX do self:ShowTestDR(self.frames[i], false) end
        self:Reconcile()
    end
    self:UpdateAll()
end

function AF:ResetPosition()
    if self.db and self.db.profile.arenaframes then
        self.db.profile.arenaframes.position = nil
    end
    if self.container then
        self.container:ClearAllPoints()
        self.container:SetPoint("RIGHT", UIParent, "RIGHT", -120, 80)
    end
end

-- Quick testing from the chat line
SLASH_JUGOARENA1 = "/jugoarena"
SlashCmdList["JUGOARENA"] = function(msg)
    if msg == "unlock" or msg == "test" then
        AF:Unlock()
    elseif msg == "lock" then
        AF:Lock()
    elseif msg == "reset" then
        AF:ResetPosition()
    else
        print("|cff00cc66JugoUI Arena Frames:|r /jugoarena test | lock | reset")
    end
end
