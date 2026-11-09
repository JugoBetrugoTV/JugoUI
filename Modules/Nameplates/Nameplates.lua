-- JugoUI Nameplates
-- Minimal nameplates with CC tracking, threat %, execute / target / focus
-- emphasis, cast bars with interrupt colours, DoTs, quest markers and arena
-- markers. Blizzard's own plate art is held at alpha 0 while the module is on and
-- given back when it is off; the nameplate CVars JugoUI sets are remembered and
-- restored the same way.
--
-- Every plate listens to the unit events of its own plate token (RegisterUnitEvent)
-- and refreshes only the part that changed -- no polling loop.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras

local NP = JugoUI.Core:CreateModule("Nameplates", true)
JugoUI.Nameplates = NP

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local WHITE = "Interface\\Buttons\\WHITE8X8"

NP.plates = {}            -- Blizzard plate -> our frame

NP.defaults = {
    enabled = true,
    width = 80, height = 4, castbarHeight = 8, targetScale = 1.15, fontSize = 7,
    showName = true, showHealth = true, showCastBar = true, showCastIcon = true, showCC = true,
    targetEmphasis = true, targetArrows = true, executeGlow = true, executePct = 20,
    dimNonTargets = true, focusHighlight = true, castAlert = true,
    stacking = true, stackOverlapH = 1.0, stackOverlapV = 2.2, stackSpeed = 0.08,
    showThreatPercent = true, classColors = true, threatColors = true,
    showEnemies = true, showFriendly = true, showNeutral = true,
    showInPvP = true, showInPvE = true, showInDungeon = true, showInRaid = true,
    showAlliance = true, showHorde = true,
    showDots = true, ownDotsOnly = true, ccOnly = false, dotSize = 18, maxDots = 6,
    questIcons = true, clampTop = false, maxDistance = 60,
    arenaNumbers = true, healerIcon = true,
}

-- CC Spell IDs to track (comprehensive PvP/PvE CC list)
local CC_SPELLS = {
    -- === STUNS ===
    [408] = true,       -- Kidney Shot (Rogue)
    [1833] = true,      -- Cheap Shot (Rogue)
    [853] = true,       -- Hammer of Justice (Paladin)
    [5211] = true,      -- Mighty Bash (Druid)
    [22570] = true,     -- Maim (Druid)
    [30283] = true,     -- Shadowfury (Warlock)
    [89766] = true,     -- Axe Toss (Warlock Felguard)
    [46968] = true,     -- Shockwave (Warrior)
    [132169] = true,    -- Storm Bolt (Warrior)
    [179057] = true,    -- Chaos Nova (DH)
    [200166] = true,    -- Metamorphosis stun (DH)
    [221562] = true,    -- Asphyxiate (DK)
    [91797] = true,     -- Monstrous Blow (DK Ghoul)
    [108194] = true,    -- Asphyxiate (DK)
    [119381] = true,    -- Leg Sweep (Monk)
    [88625] = true,     -- Holy Word: Chastise (Holy Priest) - STUN
    [200200] = true,    -- Holy Word: Chastise (Holy Priest) - Censure talent stun
    [199804] = true,    -- Between the Eyes (Rogue)
    [1776] = true,      -- Gouge (Rogue)
    [199085] = true,    -- Warpath (Warrior PvP)
    [385954] = true,    -- Shield Charge (Warrior)
    [204437] = true,    -- Lightning Lasso (Shaman)
    [305485] = true,    -- Lightning Lasso (Shaman)
    [211015] = true,    -- Hex of Weakness stun
    [64044] = true,     -- Psychic Horror (Priest)
    [211881] = true,    -- Fel Eruption (DH)
    [217832] = true,    -- Imprison (DH)
    [221527] = true,    -- Imprison (DH, PvP)
    [202346] = true,    -- Double Barrel (Hunter)
    [24394] = true,     -- Intimidation (Hunter)
    [117526] = true,    -- Binding Shot (Hunter)
    [255941] = true,    -- Wake of Ashes (Paladin)
    [389831] = true,    -- Snowdrift (Shaman)

    -- === INCAPACITATES ===
    [6770] = true,      -- Sap (Rogue)
    [2094] = true,      -- Blind (Rogue)
    [20066] = true,     -- Repentance (Paladin)
    [9484] = true,      -- Shackle Undead (Priest)
    [6358] = true,      -- Seduction (Warlock)
    [115078] = true,    -- Paralysis (Monk)
    [107079] = true,    -- Quaking Palm (Pandaren)
    [82691] = true,     -- Ring of Frost (Mage)
    [31661] = true,     -- Dragon's Breath (Mage)
    [99] = true,        -- Incapacitating Roar (Druid)
    [19386] = true,     -- Wyvern Sting (Hunter)
    [203337] = true,    -- Freezing Trap (Hunter, PvP talent)
    [3355] = true,      -- Freezing Trap (Hunter)
    [213691] = true,    -- Scatter Shot (Hunter)
    [360806] = true,    -- Sleep Walk (Evoker)
    [370898] = true,    -- Permeating Chill (Evoker)

    -- === FEARS ===
    [5782] = true,      -- Fear (Warlock)
    [118699] = true,    -- Fear (Warlock, new)
    [130616] = true,    -- Fear (Warlock, Glyph)
    [8122] = true,      -- Psychic Scream (Priest)
    [5484] = true,      -- Howl of Terror (Warlock)
    [6789] = true,      -- Mortal Coil (Warlock)
    [261589] = true,    -- Seduction (Succubus)
    [5246] = true,      -- Intimidating Shout (Warrior)
    [316593] = true,    -- Intimidating Shout (Warrior, new)
    [316595] = true,    -- Intimidating Shout (Warrior, new)
    [316594] = true,    -- Intimidating Shout (Warrior, new)
    [198909] = true,    -- Song of Chi-Ji (Monk)

    -- === POLYMORPHS/HEX/TRANSFORMS ===
    [118] = true,       -- Polymorph (Mage)
    [28272] = true,     -- Polymorph Pig
    [28271] = true,     -- Polymorph Turtle
    [61305] = true,     -- Polymorph Black Cat
    [61721] = true,     -- Polymorph Rabbit
    [61780] = true,     -- Polymorph Turkey
    [126819] = true,    -- Polymorph Porcupine
    [161353] = true,    -- Polymorph Polar Bear
    [161354] = true,    -- Polymorph Monkey
    [161355] = true,    -- Polymorph Penguin
    [161372] = true,    -- Polymorph Peacock
    [277787] = true,    -- Polymorph Direhorn
    [277792] = true,    -- Polymorph Bumblebee
    [391622] = true,    -- Polymorph Duck
    [51514] = true,     -- Hex (Shaman)
    [211004] = true,    -- Hex Cockroach
    [211010] = true,    -- Hex Snake
    [211015] = true,    -- Hex Compy
    [269352] = true,    -- Hex Skeletal Hatchling
    [309328] = true,    -- Hex Living Honey
    [210873] = true,    -- Hex Raptor

    -- === ROOTS ===
    [339] = true,       -- Entangling Roots (Druid)
    [170855] = true,    -- Entangling Roots (Druid, Nature's Grasp)
    [102359] = true,    -- Mass Entanglement (Druid)
    [122] = true,       -- Frost Nova (Mage)
    [33395] = true,     -- Freeze (Water Elemental)
    [198121] = true,    -- Frostbite (Mage)
    [157997] = true,    -- Ice Nova (Mage)
    [228600] = true,    -- Glacial Spike root (Mage)
    [64695] = true,     -- Earthgrab (Shaman)
    [285515] = true,    -- Surge of Power (Shaman)
    [233395] = true,    -- Frozen Center (Mage, PvP)

    -- === SILENCES ===
    [15487] = true,     -- Silence (Priest)
    [1330] = true,      -- Garrote - Silence (Rogue)
    [31935] = true,     -- Avenger's Shield (Paladin)
    [47476] = true,     -- Strangulate (DK)
    [204490] = true,    -- Sigil of Silence (DH)
    [202137] = true,    -- Sigil of Silence (DH)
    [78675] = true,     -- Solar Beam (Druid)
    [202933] = true,    -- Spider Sting (Hunter)
    [356727] = true,    -- Spider Venom (Hunter)

    -- === SLEEPS ===
    [2637] = true,      -- Hibernate (Druid)

    -- === DISORIENTS ===
    [207167] = true,    -- Blinding Sleet (DK)
    [207685] = true,    -- Sigil of Misery (DH)
    [8174] = true,      -- Shadowy Duel (Rogue)
    [207684] = true,    -- Sigil of Misery (DH)

    -- === MIND CONTROL / BANISH ===
    [605] = true,       -- Mind Control (Priest)
    [710] = true,       -- Banish (Warlock)
    [187650] = true,    -- Freezing Trap (Hunter)

    -- === KNOCKDOWNS ===
    [7922] = true,      -- Warbringer (Warrior)

    -- === OTHER IMPORTANT CC ===
    [33786] = true,     -- Cyclone (Druid)
    [209753] = true,    -- Cyclone (Druid, Honor Talent)
    [410065] = true,    -- Cyclone (Druid)
    [45334] = true,     -- Immobilized (Druid Wild Charge)
    [127797] = true,    -- Ursol's Vortex (Druid)
    [102793] = true,    -- Ursol's Vortex (Druid)
    [162480] = true,    -- Steel Trap (Hunter)
    [212638] = true,    -- Tracker's Net (Hunter)
    [135373] = true,    -- Entrapment (Hunter)
    [201158] = true,    -- Super Sticky Tar (Hunter)
    [195645] = true,    -- Wing Clip (Hunter)
    [50245] = true,     -- Pin (Hunter Pet)
    [4167] = true,      -- Web (Hunter Pet)
    [90337] = true,     -- Bad Manner (Hunter Pet)
}

-- The "CROWD_CONTROL" aura filter (secret-safe, no spell IDs needed) arrived with
-- 12.0; older clients match the list above.
local HAS_CC_FILTER = (JugoUI.WOW_VERSION or 0) >= 120000

local function Theme() return Util.GetThemeColor() end
local function MediaTex(name)
    local t = JugoUI.Media and JugoUI.Media.textures
    return t and t[name]
end
local function GlowTex() return MediaTex("hqGlow") or MediaTex("glow") or WHITE end

-- UnitCanAttack is secret on arena plates: unreadable counts as an enemy there.
local function IsEnemy(unit)
    local attack = Util.Plain(UnitCanAttack("player", unit))
    if attack == nil then return true end
    return attack
end

-- ---- colours ----------------------------------------------------------------------------------
local function HealthColor(unit)
    local classColors = NP:GetSetting("classColors")
    if classColors and UnitIsPlayer(unit) then
        local _, class = UnitClass(unit)
        local c = Util.Plain(class) and Util.ClassColorTable(class)
        if c then return c.r, c.g, c.b end
    end
    if NP:GetSetting("threatColors") and Util.Plain(UnitCanAttack("player", unit)) then
        local _, status = UnitDetailedThreatSituation("player", unit)
        status = Util.Plain(status)
        if status then
            if status >= 3 then return 1, 0.2, 0.2 end
            if status >= 2 then return 1, 0.6, 0 end
            if status >= 1 then return 1, 0.9, 0.2 end
        end
    end
    local reaction = Util.Plain(UnitReaction(unit, "player"))
    if reaction then
        if reaction <= 2 then return 0.85, 0.25, 0.25 end
        if reaction == 3 then return 0.9, 0.5, 0.2 end
        if reaction == 4 then return 0.9, 0.8, 0.2 end
        return 0.3, 0.85, 0.3
    end
    local attack = Util.Plain(UnitCanAttack("player", unit))
    if attack then return 0.85, 0.25, 0.25 end
    if Util.Plain(UnitIsFriend("player", unit)) then return 0.3, 0.85, 0.3 end
    return 0.9, 0.8, 0.2
end

local function ThreatPercent(unit)
    if not (unit and UnitExists(unit) and Util.Plain(UnitCanAttack("player", unit))) then return nil end
    local _, _, pct = UnitDetailedThreatSituation("player", unit)
    pct = Util.Plain(pct)
    return pct and math.floor(pct) or nil
end

-- Per content type, per setting: should this unit get a plate?
function NP:ShouldShow(unit)
    if not unit or not UnitExists(unit) or UnitIsUnit(unit, "player") then return false end
    local _, kind = IsInInstance()
    if kind == "pvp" or kind == "arena" then
        if not self:GetSetting("showInPvP") then return false end
    elseif kind == "party" then
        if not self:GetSetting("showInDungeon") then return false end
    elseif kind == "raid" then
        if not self:GetSetting("showInRaid") then return false end
    elseif not self:GetSetting("showInPvE") then
        return false
    end
    if UnitIsPlayer(unit) then
        local faction = Util.Plain(UnitFactionGroup(unit))
        if faction == "Alliance" and not self:GetSetting("showAlliance") then return false end
        if faction == "Horde" and not self:GetSetting("showHorde") then return false end
    end
    if IsEnemy(unit) then return self:GetSetting("showEnemies") end
    if Util.Plain(UnitIsFriend("player", unit)) then return self:GetSetting("showFriendly") end
    return self:GetSetting("showNeutral")
end

-- Old clients: the first CC from the list, with its remaining time.
local function ListedCC(unit)
    for i = 1, 40 do
        local aura = C_UnitAuras.GetAuraDataByIndex and C_UnitAuras.GetAuraDataByIndex(unit, i, "HARMFUL")
        if not aura then break end
        local sid, exp = Util.Plain(aura.spellId), Util.Plain(aura.expirationTime)
        if sid and CC_SPELLS[sid] and exp and exp - GetTime() > 0 then
            return aura.icon, exp - GetTime()
        end
    end
    return nil
end

-- ---- Blizzard's plate art ---------------------------------------------------------------------------
-- Held at alpha 0 through a SetAlpha hook that only acts while we are active.
-- (A one-off SetAlpha(0) is not enough: Blizzard restores alpha on every update.)
local pinned = setmetatable({}, { __mode = "k" })

local function Pin(frame)
    if not (frame and frame.SetAlpha) then return end
    if not pinned[frame] then
        pinned[frame] = true
        hooksecurefunc(frame, "SetAlpha", function(f, a)
            if NP.active and a and not Util.IsSecret(a) and a > 0 then f:SetAlpha(0) end
        end)
    end
    frame:SetAlpha(0)
end

local PINNED_CHILDREN = { "CastBar", "selectionHighlight", "SelectionHighlight", "aggroHighlight", "AggroHighlight",
                          "SoftTargetFrame", "HealthBar", "healthBar" }

function NP:SuppressBlizzard(plate)
    local uf = plate and plate.UnitFrame
    if not uf then return end
    Pin(uf)
    for _, key in ipairs(PINNED_CHILDREN) do
        local child = uf[key]
        if type(child) == "table" and child.SetAlpha then Pin(child) end
    end
end

function NP:RestoreBlizzard()
    local list = {}
    for frame in pairs(pinned) do list[#list + 1] = frame end
    for _, frame in ipairs(list) do frame:SetAlpha(1) end
end

-- ---- CVars (remembered, restored when the module is off) ------------------------------------------------
local savedCVars = {}

local function SetTracked(name, value)
    value = tostring(value)
    if savedCVars[name] == nil then savedCVars[name] = GetCVar(name) or false end
    pcall(SetCVar, name, value)
end

local CONTENT_CVARS = {   -- minions, guardians, pets, totems, bottom inset
    arena = { 0, 0, 1, 1, 0.1 }, pvp = { 0, 0, 1, 1, 0.1 },
    party = { 1, 1, 1, 1, 0.1 }, raid = { 1, 1, 1, 1, 0.08 },
    other = { 0, 0, 0, 1, 0.1 },
}

function NP:ApplyCVars()
    Util.AfterCombat("Nameplates.cvars", function()
        if not NP.active then return end
        local function s(key) return NP:GetSetting(key) end
        local _, kind = IsInInstance()
        local c = CONTENT_CVARS[kind] or CONTENT_CVARS.other

        SetTracked("nameplateShowAll", 1)
        SetTracked("nameplateShowEnemies", 1)
        SetTracked("nameplateShowFriends", s("showFriendly") and 1 or 0)
        SetTracked("nameplateShowFriendlyNPCs", s("showFriendly") and 1 or 0)
        SetTracked("nameplateShowSelf", 0)
        SetTracked("nameplatePersonalShowAlways", 0)
        SetTracked("nameplatePersonalShowInCombat", 0)
        SetTracked("nameplateGlobalScale", 1)
        SetTracked("nameplateSelectedScale", 1)
        SetTracked("nameplateShowEnemyMinions", c[1])
        SetTracked("nameplateShowEnemyGuardians", c[2])
        SetTracked("nameplateShowEnemyPets", c[3])
        SetTracked("nameplateShowEnemyTotems", c[4])
        SetTracked("nameplateOtherBottomInset", c[5])

        -- Smart stacking: stack instead of overlap. The vertical default leaves
        -- room for the cast bar and the DoT row.
        if s("stacking") ~= false then
            SetTracked("nameplateMotion", 1)
            SetTracked("nameplateOverlapH", s("stackOverlapH"))
            SetTracked("nameplateOverlapV", s("stackOverlapV"))
            SetTracked("nameplateMotionSpeed", s("stackSpeed"))
        else
            SetTracked("nameplateMotion", 0)
        end
        SetTracked("nameplateMaxDistance", s("maxDistance"))

        -- uniform scale: distance-based shrinking constantly re-sorts the stack
        SetTracked("nameplateMinScale", 1)
        SetTracked("nameplateMaxScale", 1)
        -- WE dim the non-targets; occluded plates stay faded for depth
        SetTracked("nameplateMinAlpha", 1)
        SetTracked("nameplateMaxAlpha", 1)
        SetTracked("nameplateOccludedAlphaMult", 0.4)
        SetTracked("nameplateSelectedAlpha", 1)
        SetTracked("nameplateNotSelectedAlpha", 0.85)
        SetTracked("nameplateTargetBehindMaxDistance", 40)
        SetTracked("nameplateTargetRadialPosition", 1)
        -- unclamped: plates do not cover quest markers and NPC symbols
        if s("clampTop") == false then
            SetTracked("nameplateOtherTopInset", -1)
            SetTracked("nameplateLargeTopInset", -1)
        else
            SetTracked("nameplateOtherTopInset", 0.08)
            SetTracked("nameplateLargeTopInset", 0.1)
        end
    end)
end

function NP:RestoreCVars()
    Util.AfterCombat("Nameplates.cvars.restore", function()
        if NP.active then return end
        for name, old in pairs(savedCVars) do
            if old then pcall(SetCVar, name, old) end
        end
        wipe(savedCVars)
    end)
end

-- ---- a plate ---------------------------------------------------------------------------------------------
local function Text(parent, size, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size, flags or "OUTLINE")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
    return fs
end

function NP:BuildPlate(plate)
    local tr, tg, tb = Theme()
    local f = CreateFrame("Frame", nil, plate)
    f.plate = plate
    f:SetFrameLevel(plate:GetFrameLevel() + 10)
    f:Hide()

    local hpBg = CreateFrame("Frame", nil, f, "BackdropTemplate")
    hpBg:SetPoint("BOTTOM", 0, 12)
    hpBg:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    hpBg:SetBackdropColor(0.085, 0.09, 0.105, 0.95)
    hpBg:SetBackdropBorderColor(0, 0, 0, 0.85)
    f.hpBg = hpBg

    local shadow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    shadow:SetPoint("TOPLEFT", hpBg, "TOPLEFT", -4, 4)
    shadow:SetPoint("BOTTOMRIGHT", hpBg, "BOTTOMRIGHT", 4, -4)
    shadow:SetTexture(MediaTex("hqShadow") or MediaTex("glow"))
    shadow:SetVertexColor(0, 0, 0, 0)   -- flat style: no shadow

    local hp = CreateFrame("StatusBar", nil, hpBg)
    hp:SetPoint("TOPLEFT", 1, -1)
    hp:SetPoint("BOTTOMRIGHT", -1, 1)
    hp:SetStatusBarTexture("Interface/AddOns/JugoUI/Textures/Flat")
    hp:SetMinMaxValues(0, 1)
    hp:SetValue(1)
    f.hp = hp
    local grad = hp:CreateTexture(nil, "OVERLAY")
    grad:SetAllPoints()
    grad:SetTexture(WHITE)
    grad:Hide()   -- flat style: no gloss
    local glass = hp:CreateTexture(nil, "OVERLAY", nil, 3)
    glass:SetPoint("TOPLEFT", 0, 0)
    glass:SetPoint("TOPRIGHT", 0, 0)
    glass:SetHeight(JugoUI.Px(1))
    glass:SetColorTexture(1, 1, 1, 0.16)
    glass:Hide()

    f.name = Text(f, 8)
    f.name:SetPoint("BOTTOM", hpBg, "TOP", 0, 2)
    f.arenaNum = Text(f, 13)
    f.arenaNum:SetPoint("LEFT", f.name, "RIGHT", 3, 0)
    f.arenaNum:SetTextColor(tr, tg, tb)
    f.arenaNum:Hide()
    f.healerIcon = f:CreateTexture(nil, "OVERLAY")
    f.healerIcon:SetSize(22, 22)
    f.healerIcon:SetPoint("BOTTOM", f, "TOP", 0, 7)
    f.healerIcon:Hide()
    f.hpText = Text(hp, 8)
    f.hpText:SetPoint("LEFT", 2, 0)
    f.hpText:SetTextColor(1, 1, 1, 0.95)
    f.threatText = Text(hp, 8)
    f.threatText:SetPoint("RIGHT", -2, 0)
    f.threatText:SetTextColor(1, 0.8, 0, 0.95)
    f.threatText:Hide()

    -- classification markers, hung off the left of the bar
    local SIZE = 26
    f.classGlow = f:CreateTexture(nil, "OVERLAY", nil, -1)
    f.classGlow:SetSize(SIZE + 12, SIZE + 12)
    f.classGlow:SetPoint("CENTER", hpBg, "LEFT", -(SIZE / 2) - 3, 0)
    f.classGlow:SetTexture(GlowTex())
    f.classGlow:SetBlendMode("ADD")
    f.classGlow:Hide()
    local function marker(atlas, fallback, size)
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetSize(size, size)
        t:SetPoint("CENTER", f.classGlow, "CENTER", 0, 0)
        if not pcall(t.SetAtlas, t, atlas) then t:SetTexture(fallback) end
        t:Hide()
        return t
    end
    f.eliteIcon = marker("nameplates-icon-elite-gold", "Interface\\Tooltips\\EliteNameplateIcon", SIZE)
    f.rareIcon = marker("nameplates-icon-elite-silver", "Interface\\TargetingFrame\\UI-TargetingFrame-Rare-Star", SIZE)
    f.bossIcon = marker("nameplates-icon-boss", "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", SIZE + 4)
    local bossAg = f.classGlow:CreateAnimationGroup()
    bossAg:SetLooping("BOUNCE")
    local bossA = bossAg:CreateAnimation("Alpha")
    bossA:SetFromAlpha(0.9); bossA:SetToAlpha(0.35); bossA:SetDuration(0.6); bossA:SetSmoothing("IN_OUT")
    f.bossPulse = bossAg

    f.questIcon = f:CreateTexture(nil, "OVERLAY")
    f.questIcon:SetSize(14, 14)
    f.questIcon:SetPoint("RIGHT", f.name, "LEFT", -2, 0)
    f.questIcon:Hide()

    f.raidTarget = f:CreateTexture(nil, "OVERLAY", nil, 6)
    f.raidTarget:SetSize(20, 20)
    f.raidTarget:SetPoint("BOTTOM", f.name, "TOP", 0, 2)
    f.raidTarget:Hide()

    -- CC icon (plain frame: BackdropTemplate breaks on secret plate sizes in arena)
    local cc = CreateFrame("Frame", nil, f)
    cc:SetSize(22, 22)
    cc:SetPoint("LEFT", hpBg, "RIGHT", 4, 0)
    cc.bg = cc:CreateTexture(nil, "BACKGROUND")
    cc.bg:SetAllPoints()
    cc.bg:SetColorTexture(0.02, 0.02, 0.04, 0.95)
    cc.icon = cc:CreateTexture(nil, "ARTWORK")
    cc.icon:SetPoint("TOPLEFT", 1, -1)
    cc.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    cc.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cc.cd = CreateFrame("Cooldown", nil, cc, "CooldownFrameTemplate")
    cc.cd:SetAllPoints(cc.icon)
    cc.cd:SetDrawEdge(false)
    if cc.cd.SetHideCountdownNumbers then cc.cd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(cc.cd, 22)
    cc.text = Text(cc, 10)
    cc.text:SetPoint("CENTER", 0, 0)
    cc:Hide()
    f.cc = cc

    -- DoT row (plain frames, no backdrop, same reason)
    f.dotContainer = CreateFrame("Frame", nil, f)
    f.dotContainer:SetPoint("BOTTOM", f.name, "TOP", 0, 2)
    f.dotIcons = {}

    -- cast bar
    local castBg = CreateFrame("Frame", nil, f)
    castBg:SetPoint("TOP", hpBg, "BOTTOM", 0, -3)
    castBg:Hide()
    f.castBg = castBg
    local border = castBg:CreateTexture(nil, "BACKGROUND", nil, -2)
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0, 0, 0, 0.95)
    local bgTex = castBg:CreateTexture(nil, "BACKGROUND", nil, -1)
    bgTex:SetAllPoints()
    bgTex:SetColorTexture(0.085, 0.09, 0.105, 0.98)

    f.castIcon = castBg:CreateTexture(nil, "ARTWORK")
    f.castIcon:SetSize(14, 14)
    f.castIcon:SetPoint("RIGHT", castBg, "LEFT", -3, 0)
    f.castIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local cast = CreateFrame("StatusBar", nil, castBg)
    cast:SetAllPoints()
    cast:SetStatusBarTexture("Interface/AddOns/JugoUI/Textures/Flat")
    cast:SetStatusBarColor(1, 0.65, 0.05)
    cast:SetMinMaxValues(0, 1)
    f.cast = cast
    local castGrad = cast:CreateTexture(nil, "OVERLAY")
    castGrad:SetAllPoints()
    castGrad:SetTexture(WHITE)
    castGrad:Hide()   -- flat style: no gloss
    f.castLock = cast:CreateTexture(nil, "OVERLAY", nil, 1)     -- red tint over casts that cannot be kicked
    f.castLock:SetAllPoints()
    f.castLock:SetColorTexture(0.75, 0.15, 0.15, 0.55)
    f.castLock:SetAlpha(0)
    f.castSpark = cast:CreateTexture(nil, "OVERLAY", nil, 3)
    f.castSpark:SetSize(10, 18)
    f.castSpark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    f.castSpark:SetBlendMode("ADD")
    f.castSpark:SetVertexColor(1, 1, 1, 0)   -- flat style: no spark
    f.castSpark:SetPoint("CENTER", cast:GetStatusBarTexture(), "RIGHT", 0, 0)
    f.spellName = cast:CreateFontString(nil, "OVERLAY", nil, 4)
    f.spellName:SetFont(FONT, 10, "OUTLINE")
    f.spellName:SetPoint("CENTER", 0, 0)
    f.spellName:SetShadowOffset(1, -1)

    f.castAlert = castBg:CreateTexture(nil, "BACKGROUND", nil, -3)
    f.castAlert:SetPoint("TOPLEFT", -9, 9)
    f.castAlert:SetPoint("BOTTOMRIGHT", 9, -9)
    f.castAlert:SetTexture(GlowTex())
    f.castAlert:SetBlendMode("ADD")
    f.castAlert:SetVertexColor(1, 0.45, 0.1, 0)
    local ag = f.castAlert:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0.85); a:SetToAlpha(0.2); a:SetDuration(0.45); a:SetSmoothing("IN_OUT")
    f.castAlertAg = ag
    f.castShield = castBg:CreateTexture(nil, "OVERLAY", nil, 5)
    f.castShield:SetSize(14, 16)
    f.castShield:SetPoint("CENTER", f.castIcon, "CENTER", 0, 0)
    f.castShield:SetTexture("Interface\\CastingBar\\UI-CastingBar-Arena-Shield")
    f.castShield:Hide()

    -- target emphasis / arrows / execute range
    f.targetGlow = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    f.targetGlow:SetPoint("TOPLEFT", hpBg, "TOPLEFT", -12, 12)
    f.targetGlow:SetPoint("BOTTOMRIGHT", hpBg, "BOTTOMRIGHT", 12, -12)
    f.targetGlow:SetTexture(GlowTex())
    f.targetGlow:SetBlendMode("ADD")
    f.targetGlow:SetAlpha(0)
    -- ASCII on purpose: the unicode triangles are not in FRIZQT__.TTF ("tofu" boxes)
    f.arrowL = f:CreateFontString(nil, "OVERLAY")
    f.arrowL:SetFont(FONT, 22, "THICKOUTLINE")
    f.arrowL:SetPoint("RIGHT", hpBg, "LEFT", -4, 0)
    f.arrowL:SetText(">")
    f.arrowL:Hide()
    f.arrowR = f:CreateFontString(nil, "OVERLAY")
    f.arrowR:SetFont(FONT, 22, "THICKOUTLINE")
    f.arrowR:SetPoint("LEFT", hpBg, "RIGHT", 4, 0)
    f.arrowR:SetText("<")
    f.arrowR:Hide()
    f.execGlow = f:CreateTexture(nil, "BACKGROUND", nil, -3)
    f.execGlow:SetPoint("TOPLEFT", hpBg, "TOPLEFT", -10, 10)
    f.execGlow:SetPoint("BOTTOMRIGHT", hpBg, "BOTTOMRIGHT", 10, -10)
    f.execGlow:SetTexture(GlowTex())
    f.execGlow:SetBlendMode("ADD")
    f.execGlow:SetVertexColor(1, 0.3, 0.1)
    f.execGlow:SetAlpha(0)

    self:LayoutPlate(f)
    return f
end

-- Sizes, fonts and the DoT row from the settings.
function NP:LayoutPlate(f)
    local w, h = self:GetSetting("width"), self:GetSetting("height")
    local size, dots = self:GetSetting("fontSize"), self:GetSetting("maxDots")
    local dotSize = self:GetSetting("dotSize")
    f:SetSize(w, h + 30)
    f:ClearAllPoints()
    f:SetPoint("CENTER", f.plate, "CENTER", 0, 0)
    f.hpBg:SetSize(w, h)
    f.castBg:SetSize(w, self:GetSetting("castbarHeight") + 3)
    f.castIcon:SetShown(self:GetSetting("showCastIcon") ~= false)
    f.name:SetWidth(w + 30)
    f.name:SetFont(Util.NAME_FONT, size, "OUTLINE")
    f.hpText:SetFont(FONT, size, "OUTLINE")
    f.threatText:SetFont(FONT, size, "OUTLINE")
    f.arenaNum:SetFont(FONT, size + 5, "OUTLINE")

    f.dotContainer:SetSize(dotSize * dots + (dots - 1) * 2, dotSize)
    for i = 1, dots do
        local d = f.dotIcons[i]
        if not d then
            d = CreateFrame("Frame", nil, f.dotContainer)
            d.bg = d:CreateTexture(nil, "BACKGROUND")
            d.bg:SetAllPoints()
            d.bg:SetColorTexture(0.02, 0.02, 0.04, 0.95)
            d.icon = d:CreateTexture(nil, "ARTWORK")
            d.icon:SetPoint("TOPLEFT", 1, -1)
            d.icon:SetPoint("BOTTOMRIGHT", -1, 1)
            d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            -- timer through the DurationObject (swipe + countdown), secret-safe
            d.cd = CreateFrame("Cooldown", nil, d, "CooldownFrameTemplate")
            d.cd:SetPoint("TOPLEFT", 1, -1)
            d.cd:SetPoint("BOTTOMRIGHT", -1, 1)
            d.cd:SetDrawEdge(false)
            d.cd:SetDrawSwipe(true)
            d.cd:SetSwipeColor(0, 0, 0, 0.55)
            if d.cd.SetHideCountdownNumbers then d.cd:SetHideCountdownNumbers(false) end
            d.duration = Text(d, 8)
            d.duration:SetPoint("BOTTOM", 0, -1)
            d.stacks = Text(d, 9)
            d.stacks:SetPoint("TOPRIGHT", -1, 0)
            d:Hide()
            f.dotIcons[i] = d
        end
        d:SetSize(dotSize, dotSize)
        d:ClearAllPoints()
        d:SetPoint("LEFT", (i - 1) * (dotSize + 2), 0)
        Util.StyleCooldownText(d.cd, dotSize)
    end
    for i = dots + 1, #f.dotIcons do f.dotIcons[i]:Hide() end
end

-- ---- updating one plate ------------------------------------------------------------------------------------------
function NP:UpdateName(f, unit)
    if not self:GetSetting("showName") then f.name:Hide() return end
    local name = UnitName(unit) or ""
    -- the name is secret for enemy players in arena: SetText takes it, # does not
    if not Util.IsSecret(name) and #name > 18 then name = name:sub(1, 17) .. ".." end
    f.name:SetText(name)
    f.name:Show()
    f.name:SetTextColor(HealthColor(unit))
end

-- Arena number and the healer cross (enemy: arena specs; friendly: group role).
function NP:UpdateMarkers(f, unit)
    f.arenaNum:Hide()
    f.healerIcon:Hide()
    if not UnitIsPlayer(unit) then return end
    local tr, tg, tb = Theme()
    local enemy = Util.Plain(UnitCanAttack("player", unit))
    local numSpecs = (GetNumArenaOpponentSpecs and GetNumArenaOpponentSpecs()) or 0

    if self:GetSetting("arenaNumbers") ~= false and enemy then
        for i = 1, numSpecs do
            if Util.Plain(UnitIsUnit(unit, "arena" .. i)) then
                f.arenaNum:SetText(i)
                f.arenaNum:SetTextColor(tr, tg, tb)
                f.arenaNum:Show()
                break
            end
        end
    end

    if self:GetSetting("healerIcon") ~= false then
        local healer = false
        if enemy then
            for i = 1, numSpecs do
                if Util.Plain(UnitIsUnit(unit, "arena" .. i)) then
                    local specID = Util.Plain(GetArenaOpponentSpec and GetArenaOpponentSpec(i))
                    if specID and specID > 0 and select(5, GetSpecializationInfoByID(specID)) == "HEALER" then healer = true end
                    break
                end
            end
        elseif (UnitInParty(unit) or UnitInRaid(unit)) and UnitGroupRolesAssigned(unit) == "HEALER" then
            healer = true
        end
        if healer then
            if not pcall(f.healerIcon.SetAtlas, f.healerIcon, "UI-LFG-RoleIcon-Healer") then
                f.healerIcon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
                f.healerIcon:SetTexCoord(0.25, 0.5, 0, 0.25)
            end
            f.healerIcon:SetVertexColor(0.2, 1, 0.2)
            f.healerIcon:Show()
        end
    end
end

function NP:UpdateHealth(f, unit)
    f.hp:SetStatusBarColor(HealthColor(unit))
    local hp, hpMax = UnitHealth(unit), UnitHealthMax(unit)
    Util.SetBarValue(f.hp, hp, hpMax)
    local frac = Util.SafeFraction(hp, hpMax)

    -- execute range (health is secret in arena: no glow there)
    local pct = (self:GetSetting("executePct") or 20) / 100
    if self:GetSetting("executeGlow") ~= false and Util.Plain(UnitCanAttack("player", unit)) and frac and frac > 0 and frac <= pct then
        f.execGlow:SetAlpha(0.8)
    else
        f.execGlow:SetAlpha(0)
    end

    -- health text: hidden at full health
    if self:GetSetting("showHealth") and (frac == nil or frac < 1) then
        f.hpText:SetText(Util.HealthPercentText(unit))
        f.hpText:Show()
    else
        f.hpText:Hide()
    end

    local threat = self:GetSetting("showThreatPercent") and ThreatPercent(unit) or nil
    if threat and threat > 0 then
        f.threatText:SetText(threat .. "%")
        if threat >= 100 then f.threatText:SetTextColor(1, 0.2, 0.2)
        elseif threat >= 80 then f.threatText:SetTextColor(1, 0.5, 0)
        elseif threat >= 50 then f.threatText:SetTextColor(1, 0.8, 0)
        else f.threatText:SetTextColor(0.7, 0.7, 0.7) end
        f.threatText:Show()
    else
        f.threatText:Hide()
    end
    self:UpdateClassification(f, unit)   -- the border tint is part of the bar look
end

-- Elite / rare / boss: icon, glow and a tinted bar border; focus wins the border.
function NP:UpdateClassification(f, unit)
    f.eliteIcon:Hide(); f.rareIcon:Hide(); f.bossIcon:Hide(); f.classGlow:Hide(); f.bossPulse:Stop()
    local cls = Util.Plain(UnitClassification(unit))
    local br, bg, bb, gr, gg, gb = 0, 0, 0
    if cls == "worldboss" or cls == "boss" then
        f.bossIcon:Show(); br, bg, bb = 0.95, 0.12, 0.12; gr, gg, gb = 1, 0.15, 0.15
    elseif cls == "rareelite" or cls == "rare" then
        f.rareIcon:Show(); br, bg, bb = 0.85, 0.85, 0.95; gr, gg, gb = 0.7, 0.85, 1
    elseif cls == "elite" then
        f.eliteIcon:Show(); br, bg, bb = 1, 0.82, 0.1; gr, gg, gb = 1, 0.75, 0.1
    end
    if gr then
        f.classGlow:SetVertexColor(gr, gg, gb, 0.85)
        f.classGlow:Show()
        if cls == "worldboss" or cls == "boss" then f.bossPulse:Play() end
    end
    if self:GetSetting("focusHighlight") ~= false and Util.Plain(UnitIsUnit(unit, "focus")) then
        f.hpBg:SetBackdropBorderColor(0.65, 0.30, 1, 1)
    else
        f.hpBg:SetBackdropBorderColor(br, bg, bb, 0.95)
    end
end

-- Target scale, glow, arrows and the dimming of everything else.
function NP:UpdateTargetState(f, unit)
    local isTarget = Util.Plain(UnitIsUnit(unit, "target")) or false
    local tr, tg, tb = Theme()
    f:SetScale(isTarget and self:GetSetting("targetScale") or 1)
    f.targetGlow:SetVertexColor(tr, tg, tb, (self:GetSetting("targetEmphasis") ~= false and isTarget) and 0.55 or 0)
    local arrows = self:GetSetting("targetArrows") ~= false and isTarget
    f.arrowL:SetShown(arrows)
    f.arrowR:SetShown(arrows)
    if arrows then
        f.arrowL:SetTextColor(tr, tg, tb)
        f.arrowR:SetTextColor(tr, tg, tb)
    end
    f:SetAlpha((self:GetSetting("dimNonTargets") ~= false and UnitExists("target") and not isTarget) and 0.70 or 1)
    self:UpdateClassification(f, unit)      -- the focus border follows the focus
end

function NP:UpdateRaidTarget(f, unit)
    local index = GetRaidTargetIndex(unit)
    index = Util.Plain(index)
    if index then
        SetRaidTargetIconTexture(f.raidTarget, index)
        f.raidTarget:Show()
    else
        f.raidTarget:Hide()
    end
end

-- Quest marker from the unit tooltip ("!" open objectives, "?" complete). Open
-- world only; cached per GUID until the quest log changes.
local QUEST_TITLE = (Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestTitle) or 17
local QUEST_OBJECTIVE = (Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective) or 8

function NP:UpdateQuestIcon(f, unit)
    if self:GetSetting("questIcons") == false or IsInInstance() or not Util.Plain(UnitCanAttack("player", unit)) then
        f.questIcon:Hide()
        return
    end
    local guid = Util.Plain(UnitGUID(unit))
    if not guid then f.questIcon:Hide() return end
    if f.questGUID == guid and f.questTick == self.questTick then return end
    f.questGUID, f.questTick = guid, self.questTick

    f.questIcon:Hide()
    if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return end
    local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
    if not ok or not data or not data.lines then return end
    local isQuest, done = false, true
    for _, line in ipairs(data.lines) do
        if line.type == QUEST_TITLE then
            isQuest = true
        elseif isQuest and line.type == QUEST_OBJECTIVE and type(line.leftText) == "string" then
            local cur, total = line.leftText:match("(%d+)%s*/%s*(%d+)")
            if cur and total then
                if tonumber(cur) < tonumber(total) then done = false end
            elseif not line.completed then
                done = false
            end
        end
    end
    if isQuest and pcall(f.questIcon.SetAtlas, f.questIcon, done and "QuestTurnin" or "QuestNormal") then
        f.questIcon:Show()
    end
end

function NP:UpdateCC(f, unit)
    if not self:GetSetting("showCC") then f.cc:Hide() return end
    if HAS_CC_FILTER and C_UnitAuras.GetUnitAuras then
        -- the game decides what is crowd control; the timer is a DurationObject
        local list = C_UnitAuras.GetUnitAuras(unit, "HARMFUL|CROWD_CONTROL")
        local aura = list and list[1]
        if aura then
            f.cc.icon:SetTexture(aura.icon)
            Util.SetAuraCooldown(f.cc.cd, unit, aura.auraInstanceID)
            f.cc.text:SetText("")
            f.cc:Show()
            return
        end
    else
        local icon, remaining = ListedCC(unit)
        if icon then
            f.cc.icon:SetTexture(icon)
            if f.cc.cd.Clear then f.cc.cd:Clear() end
            f.cc.text:SetText(("%.1f"):format(remaining))
            f.cc:Show()
            return
        end
    end
    if f.cc.cd.Clear then f.cc.cd:Clear() end
    f.cc:Hide()
end

function NP:UpdateDots(f, unit)
    if not self:GetSetting("showDots") then
        for _, d in ipairs(f.dotIcons) do d:Hide() end
        return
    end
    local maxDots = self:GetSetting("maxDots")
    local dots = {}
    if self:GetSetting("ccOnly") and C_UnitAuras.GetUnitAuras then
        for _, aura in ipairs(C_UnitAuras.GetUnitAuras(unit, "HARMFUL|CROWD_CONTROL") or {}) do
            dots[#dots + 1] = aura
            if #dots >= maxDots then break end
        end
    elseif C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HARMFUL")
            if not aura then break end
            -- isFromPlayerOrPlayerPet is readable; comparing a (secret) source GUID would taint
            if aura.isFromPlayerOrPlayerPet or self:GetSetting("ownDotsOnly") == false then
                dots[#dots + 1] = aura
                if #dots >= maxDots then break end
            end
        end
    end

    for i, d in ipairs(f.dotIcons) do
        local aura = dots[i]
        if aura and i <= maxDots then
            d.icon:SetTexture(aura.icon)
            Util.SetAuraCooldown(d.cd, unit, aura.auraInstanceID)
            d.duration:Hide()
            local apps = Util.Plain(aura.applications)
            if apps and apps > 1 then
                d.stacks:SetText(apps)
                d.stacks:Show()
            else
                d.stacks:Hide()
            end
            d:Show()
        else
            if d.cd.Clear then d.cd:Clear() end
            d:Hide()
        end
    end
end

-- ---- casting ---------------------------------------------------------------------------------------------------
local function StopCast(f)
    f.casting = false
    f.castBg:Hide()
    f.spellName:SetText("")
    f.castAlertAg:Stop()
    f.castAlert:SetAlpha(0)
    f.castLock:SetAlpha(0)
    f.castShield:Hide()
end

-- Always re-read: a new cast right after an interrupt must replace the old one.
-- Enemy times are secret in encounters / M+, so the fill is driven by the secure
-- timer duration and nothing is computed.
function NP:UpdateCast(f, unit)
    if not self:GetSetting("showCastBar") then f.castBg:Hide() return end
    local name, _, texture, _, _, _, _, notInterrupt = UnitCastingInfo(unit)
    local channel = false
    if not name then
        name, _, texture, _, _, _, notInterrupt = UnitChannelInfo(unit)
        channel = true
    end
    if not name then
        if f.casting then StopCast(f) end
        return
    end

    f.casting = true
    local duration
    if channel then duration = UnitChannelDuration and UnitChannelDuration(unit)
    else duration = UnitCastingDuration and UnitCastingDuration(unit) end
    if duration and f.cast.SetTimerDuration then
        -- direction 0 = fills up, 1 = drains (channels)
        f.cast:SetTimerDuration(duration, 1, channel and 1 or 0)
    else
        f.cast:SetValue(channel and 1 or 0)
    end
    f.spellName:SetText(name)
    f.castIcon:SetTexture(texture)

    -- kickable enemy: green + pulse; locked: red + shield. The boolean can be
    -- secret: the shield and the tint then follow it through SetAlphaFromBoolean.
    local secret = Util.IsSecret(notInterrupt)
    local locked = (not secret) and notInterrupt == true
    local enemy = IsEnemy(unit)
    f.castShield:Show()
    f.castShield:SetAlpha(1)
    f.castLock:SetAlpha(0)
    if secret then
        Util.SetAlphaFromBoolean(f.castShield, notInterrupt)
        Util.SetAlphaFromBoolean(f.castLock, notInterrupt)
    elseif not locked then
        f.castShield:Hide()
    end

    f.castAlertAg:Stop()
    f.castAlert:SetAlpha(0)
    if locked then
        f.cast:SetStatusBarColor(0.75, 0.15, 0.15)
    elseif enemy then
        f.cast:SetStatusBarColor(0.15, 0.85, 0.25)
        if not secret and self:GetSetting("castAlert") ~= false then
            f.castAlert:SetAlpha(0.85)
            f.castAlertAg:Play()
        end
    else
        f.cast:SetStatusBarColor(channel and 0.15 or 1, channel and 0.7 or 0.65, channel and 1 or 0.05)
    end
    f.castBg:Show()
end

-- ---- plate lifecycle ------------------------------------------------------------------------------------------------
local UNIT_EVENTS = {
    UNIT_HEALTH = "health", UNIT_MAXHEALTH = "health",
    UNIT_THREAT_LIST_UPDATE = "health", UNIT_THREAT_SITUATION_UPDATE = "health",
    UNIT_AURA = "auras", UNIT_NAME_UPDATE = "name",
    UNIT_SPELLCAST_START = "cast", UNIT_SPELLCAST_STOP = "cast", UNIT_SPELLCAST_FAILED = "cast",
    UNIT_SPELLCAST_INTERRUPTED = "cast", UNIT_SPELLCAST_DELAYED = "cast",
    UNIT_SPELLCAST_CHANNEL_START = "cast", UNIT_SPELLCAST_CHANNEL_STOP = "cast", UNIT_SPELLCAST_CHANNEL_UPDATE = "cast",
    UNIT_SPELLCAST_INTERRUPTIBLE = "cast", UNIT_SPELLCAST_NOT_INTERRUPTIBLE = "cast",
}

function NP:BindEvents(f, unit)
    if not f.events then
        f.events = CreateFrame("Frame")
        f.events:SetScript("OnEvent", function(_, event)
            if not (NP.active and f.unit and f:IsShown()) then return end
            local kind = UNIT_EVENTS[event]
            if kind == "health" then NP:UpdateHealth(f, f.unit)
            elseif kind == "auras" then NP:UpdateCC(f, f.unit); NP:UpdateDots(f, f.unit)
            elseif kind == "name" then NP:UpdateName(f, f.unit); NP:UpdateMarkers(f, f.unit)
            elseif kind == "cast" then NP:UpdateCast(f, f.unit) end
        end)
    end
    f.events:UnregisterAllEvents()
    for event in pairs(UNIT_EVENTS) do
        pcall(f.events.RegisterUnitEvent, f.events, event, unit)
    end
end

function NP:UpdatePlate(f, unit)
    if not (f and unit and UnitExists(unit)) then return end
    self:UpdateName(f, unit)
    self:UpdateMarkers(f, unit)
    self:UpdateHealth(f, unit)
    self:UpdateTargetState(f, unit)
    self:UpdateRaidTarget(f, unit)
    self:UpdateQuestIcon(f, unit)
    self:UpdateCC(f, unit)
    self:UpdateDots(f, unit)
    self:UpdateCast(f, unit)
end

-- Nameplates can be forbidden (protected) frames; addon code may not touch them at all.
local function Forbidden(plate)
    return plate and plate.IsForbidden and plate:IsForbidden() or false
end

function NP:OnCreated(_, plate)
    if Forbidden(plate) then return end
    if not self.plates[plate] then
        self.plates[plate] = self:BuildPlate(plate)
    end
    self:SuppressBlizzard(plate)
end

function NP:OnAdded(_, unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate or Forbidden(plate) then return end
    if not self.plates[plate] then self:OnCreated(nil, plate) end
    local f = self.plates[plate]
    if not f then return end
    f.unit = unit
    self:SuppressBlizzard(plate)
    self:BindEvents(f, unit)
    if self:ShouldShow(unit) then
        f:Show()
        self:UpdatePlate(f, unit)
    else
        f:Hide()
    end
end

function NP:OnRemoved(_, unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    local f = plate and self.plates[plate]
    if not f then return end
    f:Hide()
    f.unit = nil
    f.casting = false
    if f.events then f.events:UnregisterAllEvents() end
end

local function EachShown(fn)
    for _, f in pairs(NP.plates) do
        if f.unit and f:IsShown() then fn(f, f.unit) end
    end
end

function NP:OnTargetChanged() EachShown(function(f, unit) self:UpdateTargetState(f, unit) end) end
function NP:OnRaidTargets() EachShown(function(f, unit) self:UpdateRaidTarget(f, unit) end) end
function NP:OnQuestLog()
    self.questTick = self.questTick + 1
    EachShown(function(f, unit) self:UpdateQuestIcon(f, unit) end)
end

function NP:OnWorld()
    if self.worldQueued then return end
    self.worldQueued = true
    C_Timer.After(0.5, function()
        NP.worldQueued = false
        if NP.active then
            NP:ApplyCVars()
            NP:RefreshAll()
        end
    end)
end

function NP:OnCombatEnd()
    self:ApplyCVars()      -- a reload in combat blocks the protected SetCVar calls
end

-- Re-read every plate (settings, instance change).
function NP:RefreshAll()
    for plate, f in pairs(self.plates) do
        self:LayoutPlate(f)
        local unit = f.unit
        if unit then
            if self:ShouldShow(unit) then
                f:Show()
                self:UpdatePlate(f, unit)
            else
                f:Hide()
            end
        end
    end
end

-- ---- module lifecycle ------------------------------------------------------------------------------------------------
NP.questTick = 0

function NP:OnEnable()
    self.active = true
    self:ApplyCVars()

    self:RegisterEventSafe("NAME_PLATE_CREATED", "OnCreated")
    self:RegisterEventSafe("NAME_PLATE_UNIT_ADDED", "OnAdded")
    self:RegisterEventSafe("NAME_PLATE_UNIT_REMOVED", "OnRemoved")
    self:RegisterEventSafe("PLAYER_TARGET_CHANGED", "OnTargetChanged")
    self:RegisterEventSafe("PLAYER_FOCUS_CHANGED", "OnTargetChanged")
    self:RegisterEventSafe("RAID_TARGET_UPDATE", "OnRaidTargets")
    self:RegisterEventSafe("QUEST_LOG_UPDATE", "OnQuestLog")
    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterEventSafe("ZONE_CHANGED_NEW_AREA", "OnWorld")

    -- plates that already exist (enabled in the middle of the game, or after login)
    for _, plate in pairs(C_NamePlate.GetNamePlates()) do
        self:OnCreated(nil, plate)
        if plate.namePlateUnitToken then self:OnAdded(nil, plate.namePlateUnitToken) end
    end
end

function NP:OnDisable()
    self.active = false
    for plate, f in pairs(self.plates) do
        f:Hide()
        f.unit = nil
        f.casting = false
        if f.events then f.events:UnregisterAllEvents() end
    end
    self:RestoreBlizzard()
    self:RestoreCVars()
end

-- Profile change / login.
function NP:OnUpdate()
    self:ApplySettings()
end

-- Called by the config widgets (and by Skins on a theme change).
function NP:ApplySettings()
    local wasActive = self.active
    self:Sync()
    if not (wasActive and self.active) then return end
    self:ApplyCVars()
    self:RefreshAll()
end
