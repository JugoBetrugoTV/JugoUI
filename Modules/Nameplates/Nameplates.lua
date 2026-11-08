-- JugoUI Nameplates v3
-- Beautiful, minimal nameplates with CC tracking, threat %, and spell icons
-- WoW Retail 11.2.7

local ADDON_NAME, JugoUI = ...
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras

local Nameplates = {}
JugoUI.Nameplates = Nameplates

local Util = JugoUI.Util

local FONT = "Fonts\\FRIZQT__.TTF"
local activePlates = {}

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

-- Default settings
local defaults = {
    enabled = true,
    width = 120,
    height = 12,
    castbarHeight = 8,
    targetScale = 1.15,
    fontSize = 8,
    showName = true,
    showHealth = true,
    showCastBar = true,
    showCastIcon = true,
    showCC = true,
    showTargetIndicator = true,
    targetEmphasis = true,   -- accent glow on the current target's plate
    targetArrows = true,     -- ► ◄ arrows on the target's plate
    executeGlow = true,      -- red glow when enemy is in execute range
    executePct = 20,         -- execute health % threshold
    dimNonTargets = true,    -- fade non-target plates while a target exists
    focusHighlight = true,   -- purple bar border on the focus plate
    castAlert = true,        -- pulsing glow on kickable enemy casts
    -- Smart stacking tuning (CVars)
    stackOverlapH = 1.0,     -- horizontal spread between stacked plates
    stackOverlapV = 2.2,     -- vertical spread (room for castbar + dots)
    stackSpeed = 0.08,       -- how fast plates settle into the stack
    showThreatColors = true,
    showThreatPercent = true,
    classColors = true,
    threatColors = true,
    -- Visibility
    showEnemies = true,
    showFriendly = true,
    showNeutral = true,
    showInPvP = true,
    showInPvE = true,
    showInDungeon = true,
    showInRaid = true,
    showAlliance = true,
    showHorde = true,
    -- DoTs/Debuffs
    showDots = true,
    ownDotsOnly = true,   -- only YOUR debuffs on plates (toggle off = all)
    dotSize = 20,
    maxDots = 5,
}

-- Get theme color (uses centralized utility)
local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

-- Get faction
local function GetUnitFaction(unit)
    if not UnitExists(unit) then return nil end
    local faction = UnitFactionGroup(unit)
    return faction
end

-- Get instance type
local function GetInstanceType()
    local _, instanceType = IsInInstance()
    return instanceType
end

-- Get health color
local function GetHealthColor(unit)
    local db = Nameplates.db or defaults

    if UnitIsPlayer(unit) and db.classColors then
        local _, class = UnitClass(unit)
        if class and JugoUI.Util.ClassColorTable(class) then
            local c = JugoUI.Util.ClassColorTable(class)
            return c.r, c.g, c.b
        end
    end

    if db.threatColors and UnitCanAttack("player", unit) then
        local _, status = UnitDetailedThreatSituation("player", unit)
        status = Util.Plain(status)  -- secret in arena/M+
        if status then
            if status >= 3 then return 1, 0.2, 0.2 end
            if status >= 2 then return 1, 0.6, 0 end
            if status >= 1 then return 1, 0.9, 0.2 end
        end
    end

    -- Check reaction for proper coloring (neutral = yellow, hostile = red)
    local reaction = Util.Plain(UnitReaction(unit, "player"))
    if reaction then
        if reaction <= 2 then
            -- Hostile (red)
            return 0.85, 0.25, 0.25
        elseif reaction == 3 then
            -- Unfriendly (orange)
            return 0.9, 0.5, 0.2
        elseif reaction == 4 then
            -- Neutral (yellow)
            return 0.9, 0.8, 0.2
        else
            -- Friendly (green)
            return 0.3, 0.85, 0.3
        end
    end

    -- Fallback
    if UnitCanAttack("player", unit) then
        return 0.85, 0.25, 0.25
    elseif UnitIsFriend("player", unit) then
        return 0.3, 0.85, 0.3
    else
        return 0.9, 0.8, 0.2  -- Neutral yellow
    end
end

-- Get threat percentage
local function GetThreatPercent(unit)
    if not unit or not UnitExists(unit) then return nil end
    if not UnitCanAttack("player", unit) then return nil end

    local isTanking, status, threatPct, rawThreatPct, threatValue = UnitDetailedThreatSituation("player", unit)
    threatPct = Util.Plain(threatPct)  -- secret in arena/M+
    if threatPct then
        return math.floor(threatPct)
    end
    return nil
end

-- Should show this plate?
local function ShouldShow(unit)
    if not unit or not UnitExists(unit) then return false end
    if UnitIsUnit(unit, "player") then return false end

    local db = Nameplates.db or defaults
    local iType = GetInstanceType()

    if iType == "pvp" or iType == "arena" then
        if not db.showInPvP then return false end
    elseif iType == "party" then
        if not db.showInDungeon then return false end
    elseif iType == "raid" then
        if not db.showInRaid then return false end
    else
        if not db.showInPvE then return false end
    end

    if UnitIsPlayer(unit) then
        local faction = GetUnitFaction(unit)
        if faction == "Alliance" and not db.showAlliance then return false end
        if faction == "Horde" and not db.showHorde then return false end
    end

    if UnitCanAttack("player", unit) then
        return db.showEnemies
    elseif UnitIsFriend("player", unit) then
        return db.showFriendly
    else
        return db.showNeutral
    end
end

-- Get CC info for unit (compatible with both old and new API)
local function GetCCInfo(unit)
    if not unit or not UnitExists(unit) then return nil end

    -- Try new API first (Dragonflight+)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HARMFUL")
            if not aura then break end

            -- spellId/expirationTime are secret in arena/M+; can't match CC then
            local sid = Util.Plain(aura.spellId)
            if sid and CC_SPELLS[sid] then
                local exp = Util.Plain(aura.expirationTime)
                local remaining = exp and (exp - GetTime())
                if remaining and remaining > 0 then
                    return aura.icon, remaining, Util.Plain(aura.duration)
                end
            end
        end
    -- Fallback to AuraUtil (10.0-10.2)
    elseif AuraUtil and AuraUtil.ForEachAura then
        local ccIcon, ccRemaining, ccDuration
        AuraUtil.ForEachAura(unit, "HARMFUL", nil, function(name, icon, count, debuffType, duration, expirationTime, source, isStealable, nameplateShowPersonal, spellId)
            if spellId and CC_SPELLS[spellId] then
                local remaining = expirationTime - GetTime()
                if remaining > 0 then
                    ccIcon = icon
                    ccRemaining = remaining
                    ccDuration = duration
                    return true  -- Stop iteration
                end
            end
        end)
        if ccIcon then
            return ccIcon, ccRemaining, ccDuration
        end
    -- Fallback to old API (Classic/older retail)
    elseif UnitDebuff then
        for i = 1, 40 do
            local name, icon, _, _, duration, expirationTime, _, _, _, spellId = UnitDebuff(unit, i)
            if not name then break end

            if spellId and CC_SPELLS[spellId] then
                local remaining = expirationTime - GetTime()
                if remaining > 0 then
                    return icon, remaining, duration
                end
            end
        end
    end

    return nil
end

-- Create nameplate frame
local function CreatePlate(plate)
    local db = Nameplates.db or defaults
    local w = db.width or 120
    local h = db.height or 12
    local tr, tg, tb = GetThemeColor()

    local f = CreateFrame("Frame", nil, plate, "BackdropTemplate")
    f:SetSize(w, h + 30)
    f:SetPoint("CENTER", 0, 0)
    f:SetFrameLevel(plate:GetFrameLevel() + 10)

    -- Health bar container (clean, no hard border)
    local hpBg = CreateFrame("Frame", nil, f, "BackdropTemplate")
    hpBg:SetSize(w, h)
    hpBg:SetPoint("BOTTOM", 0, 12)
    hpBg:SetBackdrop({
        bgFile = JugoUI.Media.textures.hqPanelBG or "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    hpBg:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    hpBg:SetBackdropBorderColor(0, 0, 0, 0.9)
    f.hpBg = hpBg

    -- Soft drop shadow behind the bar (premium depth, very cheap)
    local plateShadow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    plateShadow:SetPoint("TOPLEFT", hpBg, "TOPLEFT", -4, 4)
    plateShadow:SetPoint("BOTTOMRIGHT", hpBg, "BOTTOMRIGHT", 4, -4)
    plateShadow:SetTexture(JugoUI.Media.textures.hqShadow or JugoUI.Media.textures.glow)
    plateShadow:SetVertexColor(0, 0, 0, 0.5)

    -- No shadow - clean minimal look

    -- Health bar
    local hp = CreateFrame("StatusBar", nil, hpBg)
    hp:SetPoint("TOPLEFT", 1, -1)
    hp:SetPoint("BOTTOMRIGHT", -1, 1)
    -- Use custom high-quality nameplate health bar texture
    hp:SetStatusBarTexture(JugoUI.Media.textures.npHealthBar or "Interface\\Buttons\\WHITE8X8")
    hp:SetMinMaxValues(0, 1)
    hp:SetValue(1)
    f.hp = hp

    -- Gradient overlay (3D depth)
    local grad = hp:CreateTexture(nil, "OVERLAY")
    grad:SetAllPoints()
    grad:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(grad, "VERTICAL", 1, 1, 1, 0.15, 0, 0, 0, 0.3)

    -- Glass edge along the top of the fill
    local glass = hp:CreateTexture(nil, "OVERLAY", nil, 3)
    glass:SetPoint("TOPLEFT", 0, 0)
    glass:SetPoint("TOPRIGHT", 0, 0)
    glass:SetHeight(1)
    glass:SetColorTexture(1, 1, 1, 0.16)

    -- Name text
    local name = f:CreateFontString(nil, "OVERLAY")
    name:SetFont(JugoUI.Util.NAME_FONT, db.fontSize or 8, "OUTLINE")
    name:SetPoint("BOTTOM", hpBg, "TOP", 0, 2)
    name:SetWidth(w + 30)
    name:SetShadowOffset(1, -1)
    name:SetShadowColor(0, 0, 0, 0.8)
    f.name = name

    -- PvP: big arena number ("1"/"2"/"3") next to the name
    local arenaNum = f:CreateFontString(nil, "OVERLAY")
    arenaNum:SetFont(FONT, (db.fontSize or 8) + 5, "OUTLINE")
    arenaNum:SetPoint("LEFT", name, "RIGHT", 3, 0)
    arenaNum:SetTextColor(tr, tg, tb)
    arenaNum:SetShadowOffset(1, -1)
    arenaNum:SetShadowColor(0, 0, 0, 1)
    arenaNum:Hide()
    f.arenaNum = arenaNum

    -- PvP: green healer cross ABOVE the plate (over the head), friend & foe
    local healerIcon = f:CreateTexture(nil, "OVERLAY")
    healerIcon:SetSize(22, 22)
    healerIcon:SetPoint("BOTTOM", f, "TOP", 0, 7)
    healerIcon:Hide()
    f.healerIcon = healerIcon

    -- Health % text (left side)
    local hpText = hp:CreateFontString(nil, "OVERLAY")
    hpText:SetFont(FONT, db.fontSize or 8, "OUTLINE")
    hpText:SetPoint("LEFT", 2, 0)
    hpText:SetTextColor(1, 1, 1, 0.95)
    hpText:SetShadowOffset(1, -1)
    hpText:SetShadowColor(0, 0, 0, 0.8)
    f.hpText = hpText

    -- Threat % text (right side)
    local threatText = hp:CreateFontString(nil, "OVERLAY")
    threatText:SetFont(FONT, db.fontSize or 8, "OUTLINE")
    threatText:SetPoint("RIGHT", -2, 0)
    threatText:SetTextColor(1, 0.8, 0, 0.95)
    threatText:SetShadowOffset(1, -1)
    threatText:SetShadowColor(0, 0, 0, 0.8)
    threatText:Hide()
    f.threatText = threatText

    -- No target glow - clean minimal look

    -- Classification markers: big, glowing, hung off the LEFT of the bar so they
    -- read instantly even in a crowd. Each has a colored glow backing + a crisp
    -- WoW icon (dragon ornament for elite/rare, skull for boss).
    local CLASS_SIZE = 26

    -- Shared glow backing behind whichever marker is shown
    local classGlow = f:CreateTexture(nil, "OVERLAY", nil, -1)
    classGlow:SetSize(CLASS_SIZE + 12, CLASS_SIZE + 12)
    classGlow:SetPoint("CENTER", hpBg, "LEFT", -(CLASS_SIZE / 2) - 3, 0)
    classGlow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or "Interface\\Buttons\\WHITE8X8")
    classGlow:SetBlendMode("ADD")
    classGlow:Hide()
    f.classGlow = classGlow

    -- Elite dragon (gold)
    local eliteIcon = f:CreateTexture(nil, "OVERLAY")
    eliteIcon:SetSize(CLASS_SIZE, CLASS_SIZE)
    eliteIcon:SetPoint("CENTER", classGlow, "CENTER", 0, 0)
    if not pcall(eliteIcon.SetAtlas, eliteIcon, "nameplates-icon-elite-gold") then
        eliteIcon:SetTexture("Interface\\Tooltips\\EliteNameplateIcon")
        eliteIcon:SetVertexColor(1, 0.85, 0)
    end
    eliteIcon:Hide()
    f.eliteIcon = eliteIcon

    -- Rare dragon (silver)
    local rareIcon = f:CreateTexture(nil, "OVERLAY")
    rareIcon:SetSize(CLASS_SIZE, CLASS_SIZE)
    rareIcon:SetPoint("CENTER", classGlow, "CENTER", 0, 0)
    if not pcall(rareIcon.SetAtlas, rareIcon, "nameplates-icon-elite-silver") then
        rareIcon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Rare-Star")
    end
    rareIcon:Hide()
    f.rareIcon = rareIcon

    -- Boss skull (bigger, on top of a red pulse)
    local bossIcon = f:CreateTexture(nil, "OVERLAY")
    bossIcon:SetSize(CLASS_SIZE + 4, CLASS_SIZE + 4)
    bossIcon:SetPoint("CENTER", classGlow, "CENTER", 0, 0)
    if not pcall(bossIcon.SetAtlas, bossIcon, "nameplates-icon-boss") then
        bossIcon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    end
    bossIcon:Hide()
    f.bossIcon = bossIcon

    -- Boss glow pulse
    local bossAg = classGlow:CreateAnimationGroup()
    bossAg:SetLooping("BOUNCE")
    local bossA = bossAg:CreateAnimation("Alpha")
    bossA:SetFromAlpha(0.9); bossA:SetToAlpha(0.35); bossA:SetDuration(0.6); bossA:SetSmoothing("IN_OUT")
    f.bossPulse = bossAg

    -- Quest marker ("!" = quest mob, "?" = objectives complete), left of the name
    local questIcon = f:CreateTexture(nil, "OVERLAY")
    questIcon:SetSize(14, 14)
    questIcon:SetPoint("RIGHT", name, "LEFT", -2, 0)
    questIcon:Hide()
    f.questIcon = questIcon

    -- CC Icon frame (plain frame + texture; BackdropTemplate breaks on secret
    -- nameplate dimensions in arena, see dot frames above)
    local ccFrame = CreateFrame("Frame", nil, f)
    ccFrame:SetSize(22, 22)
    ccFrame:SetPoint("LEFT", hpBg, "RIGHT", 4, 0)
    local ccBg = ccFrame:CreateTexture(nil, "BACKGROUND")
    ccBg:SetAllPoints()
    ccBg:SetColorTexture(0.02, 0.02, 0.04, 0.95)
    ccFrame:Hide()
    f.ccFrame = ccFrame

    -- No CC glow - clean minimal look

    -- CC Icon
    local ccIcon = ccFrame:CreateTexture(nil, "ARTWORK")
    ccIcon:SetPoint("TOPLEFT", 1, -1)
    ccIcon:SetPoint("BOTTOMRIGHT", -1, 1)
    ccIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.ccIcon = ccIcon

    -- CC Duration text
    local ccText = ccFrame:CreateFontString(nil, "OVERLAY")
    ccText:SetFont(FONT, 10, "OUTLINE")
    ccText:SetPoint("CENTER", 0, 0)
    ccText:SetTextColor(1, 1, 1, 1)
    f.ccText = ccText

    -- DoT icons container (above the nameplate)
    local dotSize = db.dotSize or 20
    local maxDots = db.maxDots or 5
    f.dotIcons = {}

    local dotContainer = CreateFrame("Frame", nil, f)
    dotContainer:SetSize(dotSize * maxDots + (maxDots - 1) * 2, dotSize)
    dotContainer:SetPoint("BOTTOM", f.name, "TOP", 0, 2)
    f.dotContainer = dotContainer

    for i = 1, maxDots do
        -- Plain frame + texture, NO BackdropTemplate: the NineSlice code runs
        -- arithmetic on the frame width during Show(), and on nameplates that
        -- width can be a SECRET number in arena -> 664x Backdrop.lua errors.
        local dotFrame = CreateFrame("Frame", nil, dotContainer)
        dotFrame:SetSize(dotSize, dotSize)
        dotFrame:SetPoint("LEFT", (i - 1) * (dotSize + 2), 0)
        local dotBg = dotFrame:CreateTexture(nil, "BACKGROUND")
        dotBg:SetAllPoints()
        dotBg:SetColorTexture(0.02, 0.02, 0.04, 0.95)
        dotFrame:Hide()

        -- No dot glow - clean minimal look

        local dotIcon = dotFrame:CreateTexture(nil, "ARTWORK")
        dotIcon:SetPoint("TOPLEFT", 1, -1)
        dotIcon:SetPoint("BOTTOMRIGHT", -1, 1)
        dotIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        dotFrame.icon = dotIcon

        -- Secret-safe timer (swipe + countdown numbers) via DurationObject.
        local dotCd = CreateFrame("Cooldown", nil, dotFrame, "CooldownFrameTemplate")
        dotCd:SetPoint("TOPLEFT", 1, -1)
        dotCd:SetPoint("BOTTOMRIGHT", -1, 1)
        dotCd:SetDrawEdge(false)
        dotCd:SetDrawSwipe(true)
        dotCd:SetSwipeColor(0, 0, 0, 0.55)
        if dotCd.SetHideCountdownNumbers then dotCd:SetHideCountdownNumbers(false) end
        JugoUI.Util.StyleCooldownText(dotCd, dotSize)
        dotFrame.cd = dotCd

        local dotDuration = dotFrame:CreateFontString(nil, "OVERLAY")
        dotDuration:SetFont(FONT, 8, "OUTLINE")
        dotDuration:SetPoint("BOTTOM", 0, -1)
        dotDuration:SetTextColor(1, 1, 1, 1)
        dotFrame.duration = dotDuration

        local dotStacks = dotFrame:CreateFontString(nil, "OVERLAY")
        dotStacks:SetFont(FONT, 9, "OUTLINE")
        dotStacks:SetPoint("TOPRIGHT", -1, 0)
        dotStacks:SetTextColor(1, 1, 1, 1)
        dotFrame.stacks = dotStacks

        f.dotIcons[i] = dotFrame
    end

    -- Cast bar: TALLER, bordered and bright so interrupts are easy to call.
    -- Plain frame + textures (BackdropTemplate breaks on secret plate sizes).
    local castBg = CreateFrame("Frame", nil, f)
    castBg:SetSize(w, 11)
    castBg:SetPoint("TOP", hpBg, "BOTTOM", 0, -3)
    local castBorder = castBg:CreateTexture(nil, "BACKGROUND", nil, -2)
    castBorder:SetPoint("TOPLEFT", -1, 1)
    castBorder:SetPoint("BOTTOMRIGHT", 1, -1)
    castBorder:SetColorTexture(0, 0, 0, 0.95)
    local castBgTex = castBg:CreateTexture(nil, "BACKGROUND", nil, -1)
    castBgTex:SetAllPoints()
    castBgTex:SetColorTexture(0.07, 0.07, 0.1, 0.98)
    castBg:Hide()
    f.castBg = castBg

    -- Spell icon left of the bar
    local castIcon = castBg:CreateTexture(nil, "ARTWORK")
    castIcon:SetSize(14, 14)
    castIcon:SetPoint("RIGHT", castBg, "LEFT", -3, 0)
    castIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.castIcon = castIcon

    -- Cast bar fill (bright orange, glass edge)
    local cast = CreateFrame("StatusBar", nil, castBg)
    cast:SetAllPoints()
    cast:SetStatusBarTexture(JugoUI.Media.textures.hqHealthBar or "Interface\\Buttons\\WHITE8X8")
    cast:SetStatusBarColor(1, 0.65, 0.05)
    cast:SetMinMaxValues(0, 1)
    f.cast = cast

    local castGrad = cast:CreateTexture(nil, "OVERLAY")
    castGrad:SetAllPoints()
    castGrad:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(castGrad, "VERTICAL", 1, 1, 1, 0.18, 0, 0, 0, 0.25)

    local castGlass = cast:CreateTexture(nil, "OVERLAY", nil, 2)
    castGlass:SetPoint("TOPLEFT", 0, 0)
    castGlass:SetPoint("TOPRIGHT", 0, 0)
    castGlass:SetHeight(1)
    castGlass:SetColorTexture(1, 1, 1, 0.25)

    -- Cast bar spark for animation
    local castSpark = cast:CreateTexture(nil, "OVERLAY", nil, 3)
    castSpark:SetSize(10, 18)
    castSpark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    castSpark:SetBlendMode("ADD")
    castSpark:SetVertexColor(1, 1, 1, 0.9)
    f.castSpark = castSpark

    -- Spell name ON the bar (readable, outlined)
    local spellName = cast:CreateFontString(nil, "OVERLAY", nil, 4)
    spellName:SetFont("Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
    spellName:SetPoint("CENTER", 0, 0)
    spellName:SetTextColor(1, 1, 1, 1)
    spellName:SetShadowOffset(1, -1)
    spellName:SetShadowColor(0, 0, 0, 1)
    f.spellName = spellName

    -- Pulsing alert glow on kickable casts + lock shield on uninterruptible
    local castAlert = castBg:CreateTexture(nil, "BACKGROUND", nil, -3)
    castAlert:SetPoint("TOPLEFT", -9, 9)
    castAlert:SetPoint("BOTTOMRIGHT", 9, -9)
    castAlert:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or "Interface\\Buttons\\WHITE8X8")
    castAlert:SetBlendMode("ADD")
    castAlert:SetVertexColor(1, 0.45, 0.1, 0)
    f.castAlert = castAlert

    local castAlertAg = castAlert:CreateAnimationGroup()
    castAlertAg:SetLooping("BOUNCE")
    local caAnim = castAlertAg:CreateAnimation("Alpha")
    caAnim:SetFromAlpha(0.85)
    caAnim:SetToAlpha(0.2)
    caAnim:SetDuration(0.45)
    caAnim:SetSmoothing("IN_OUT")
    f.castAlertAg = castAlertAg

    local castShield = castBg:CreateTexture(nil, "OVERLAY", nil, 5)
    castShield:SetSize(14, 16)
    castShield:SetPoint("CENTER", castIcon, "CENTER", 0, 0)
    castShield:SetTexture("Interface\\CastingBar\\UI-CastingBar-Arena-Shield")
    castShield:Hide()
    f.castShield = castShield

    -- Target emphasis: accent glow behind the health bar of your current target
    local targetGlow = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    targetGlow:SetPoint("TOPLEFT", hpBg, "TOPLEFT", -12, 12)
    targetGlow:SetPoint("BOTTOMRIGHT", hpBg, "BOTTOMRIGHT", 12, -12)
    targetGlow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or "Interface\\Buttons\\WHITE8X8")
    targetGlow:SetBlendMode("ADD")
    targetGlow:SetAlpha(0)
    f.targetGlow = targetGlow

    -- Target arrows pointing at the current target's plate from both sides.
    -- NOTE: ASCII ">" / "<" on purpose -- the unicode triangles ► ◄ are NOT in
    -- FRIZQT__.TTF and render as empty "tofu" boxes (the green squares bug).
    local arrowL = f:CreateFontString(nil, "OVERLAY")
    arrowL:SetFont("Fonts\\FRIZQT__.TTF", 22, "THICKOUTLINE")
    arrowL:SetPoint("RIGHT", hpBg, "LEFT", -4, 0)
    arrowL:SetText(">")
    arrowL:Hide()
    f.targetArrowL = arrowL
    local arrowR = f:CreateFontString(nil, "OVERLAY")
    arrowR:SetFont("Fonts\\FRIZQT__.TTF", 22, "THICKOUTLINE")
    arrowR:SetPoint("LEFT", hpBg, "RIGHT", 4, 0)
    arrowR:SetText("<")
    arrowR:Hide()
    f.targetArrowR = arrowR

    -- Execute-range glow: lights up red/orange when the enemy is below the
    -- configured execute health %.
    local execGlow = f:CreateTexture(nil, "BACKGROUND", nil, -3)
    execGlow:SetPoint("TOPLEFT", hpBg, "TOPLEFT", -10, 10)
    execGlow:SetPoint("BOTTOMRIGHT", hpBg, "BOTTOMRIGHT", 10, -10)
    execGlow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or "Interface\\Buttons\\WHITE8X8")
    execGlow:SetBlendMode("ADD")
    execGlow:SetVertexColor(1, 0.3, 0.1)
    execGlow:SetAlpha(0)
    f.execGlow = execGlow

    f:Hide()
    return f
end

-- Quest marker: scans the unit tooltip data for quest lines ("!" while
-- objectives are open, "?" when complete). Open world only -- tooltip data is
-- restricted in instances and quest mobs don't matter there. Results are
-- cached per GUID and invalidated by QUEST_LOG_UPDATE (cheap).
local QUEST_TITLE_LINE = (Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestTitle) or 17
local QUEST_OBJ_LINE   = (Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective) or 8

local function UpdateQuestIcon(f, unit)
    if not f.questIcon then return end
    local db = Nameplates.db or defaults
    if db.questIcons == false or IsInInstance() or not UnitCanAttack("player", unit) then
        f.questIcon:Hide()
        return
    end

    local guid = UnitGUID(unit)
    local tick = Nameplates._questTick or 0
    if f._questGUID == guid and f._questTick == tick then return end
    f._questGUID, f._questTick = guid, tick

    f.questIcon:Hide()
    if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return end
    local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
    if not ok or not data or not data.lines then return end

    local isQuestMob, allDone = false, true
    for _, line in ipairs(data.lines) do
        if line.type == QUEST_TITLE_LINE then
            isQuestMob = true
        elseif isQuestMob and line.type == QUEST_OBJ_LINE and type(line.leftText) == "string" then
            local cur, total = line.leftText:match("(%d+)%s*/%s*(%d+)")
            if cur and total then
                if tonumber(cur) < tonumber(total) then allDone = false end
            elseif not line.completed then
                allDone = false
            end
        end
    end

    if isQuestMob then
        local atlasOk = pcall(f.questIcon.SetAtlas, f.questIcon, allDone and "QuestTurnin" or "QuestNormal")
        if atlasOk then f.questIcon:Show() end
    end
end

-- Invalidate the quest-icon cache whenever the quest log changes
local questTicker = CreateFrame("Frame")
questTicker:RegisterEvent("QUEST_LOG_UPDATE")
questTicker:SetScript("OnEvent", function()
    Nameplates._questTick = (Nameplates._questTick or 0) + 1
end)

-- Update plate appearance
local function UpdatePlate(f, unit)
    if not f or not unit or not UnitExists(unit) then return end

    local db = Nameplates.db or defaults
    -- UnitIsUnit can return a secret boolean in arena; Plain() keeps the
    -- boolean test legal (falls back to "not my target" when unreadable).
    local isTarget = Util.Plain(UnitIsUnit(unit, "target")) or false
    local tr, tg, tb = GetThemeColor()

    -- Scale for target
    local scale = isTarget and (db.targetScale or 1.15) or 1
    f:SetScale(scale)

    -- Name
    if db.showName then
        local unitName = UnitName(unit) or ""
        -- UnitName is secret for enemy players in arena; can't measure/truncate
        -- it, but SetText accepts a secret string directly.
        if not Util.IsSecret(unitName) and #unitName > 18 then
            unitName = unitName:sub(1, 17) .. ".."
        end
        f.name:SetText(unitName)
        f.name:Show()

        local r, g, b = GetHealthColor(unit)
        f.name:SetTextColor(r, g, b)
    else
        f.name:Hide()
    end

    -- PvP markers: arena number + healer cross (resolved via the arena opponent
    -- specs; UnitIsUnit is Plain()-guarded because it can be secret in arena)
    if f.arenaNum then f.arenaNum:Hide() end
    if f.healerIcon then f.healerIcon:Hide() end

    -- Arena number on enemy plates
    if f.arenaNum and db.arenaNumbers ~= false and UnitIsPlayer(unit) and UnitCanAttack("player", unit) then
        local numSpecs = (GetNumArenaOpponentSpecs and GetNumArenaOpponentSpecs()) or 0
        for i = 1, numSpecs do
            if Util.Plain(UnitIsUnit(unit, "arena" .. i)) then
                f.arenaNum:SetText(i)
                f.arenaNum:SetTextColor(tr, tg, tb)
                f.arenaNum:Show()
                break
            end
        end
    end

    -- Healer green cross over the head -- friend AND foe.
    if f.healerIcon and db.healerIcon ~= false and UnitIsPlayer(unit) then
        local isHealer = false
        if UnitCanAttack("player", unit) then
            -- enemy: resolve role via the arena opponent spec
            local numSpecs = (GetNumArenaOpponentSpecs and GetNumArenaOpponentSpecs()) or 0
            for i = 1, numSpecs do
                if Util.Plain(UnitIsUnit(unit, "arena" .. i)) then
                    local specID = Util.Plain(GetArenaOpponentSpec and GetArenaOpponentSpec(i))
                    if specID and specID > 0 and select(5, GetSpecializationInfoByID(specID)) == "HEALER" then
                        isHealer = true
                    end
                    break
                end
            end
        elseif (UnitInParty(unit) or UnitInRaid(unit)) and UnitGroupRolesAssigned(unit) == "HEALER" then
            -- friendly group member assigned the healer role
            isHealer = true
        end
        if isHealer then
            local ok = pcall(f.healerIcon.SetAtlas, f.healerIcon, "UI-LFG-RoleIcon-Healer")
            if not ok then
                f.healerIcon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
                f.healerIcon:SetTexCoord(0.25, 0.5, 0, 0.25)
            end
            f.healerIcon:SetVertexColor(0.2, 1, 0.2)  -- green
            f.healerIcon:Show()
        end
    end

    -- Health bar color
    local r, g, b = GetHealthColor(unit)
    f.hp:SetStatusBarColor(r, g, b)

    -- Health value (UnitHealth may be secret during encounters / M+).
    -- SetMinMaxValues/SetValue accept secrets, so no fraction math here.
    local hp = UnitHealth(unit)
    local hpMax = UnitHealthMax(unit)
    Util.SetBarValue(f.hp, hp, hpMax)

    -- Execute-range glow: enemy below the configured health %.
    -- UnitCanAttack can be SECRET on arena plates -> Plain (secret = no glow;
    -- health is secret there too, so the glow is unavailable anyway).
    if f.execGlow then
        local frac = Util.SafeFraction(hp, hpMax)
        local pct = (db.executePct or 20) / 100
        if db.executeGlow ~= false and Util.Plain(UnitCanAttack("player", unit))
            and frac and frac > 0 and frac <= pct then
            f.execGlow:SetAlpha(0.8)
        else
            f.execGlow:SetAlpha(0)
        end
    end

    -- Health text (left side) -- hidden at full health for a clean look
    if db.showHealth then
        local frac = Util.SafeFraction(hp, hpMax)
        if frac == nil or frac < 1 then
            f.hpText:SetText(Util.HealthPercentText(unit))
            f.hpText:Show()
        else
            f.hpText:Hide()
        end
    else
        f.hpText:Hide()
    end

    -- Threat % (right side)
    if db.showThreatPercent then
        local threatPct = GetThreatPercent(unit)
        if threatPct and threatPct > 0 then
            f.threatText:SetText(threatPct .. "%")
            -- Color based on threat level
            if threatPct >= 100 then
                f.threatText:SetTextColor(1, 0.2, 0.2)  -- Red - has aggro
            elseif threatPct >= 80 then
                f.threatText:SetTextColor(1, 0.5, 0)    -- Orange - high threat
            elseif threatPct >= 50 then
                f.threatText:SetTextColor(1, 0.8, 0)    -- Yellow - medium threat
            else
                f.threatText:SetTextColor(0.7, 0.7, 0.7) -- Grey - low threat
            end
            f.threatText:Show()
        else
            f.threatText:Hide()
        end
    else
        f.threatText:Hide()
    end

    -- Target emphasis: accent glow on the current target, dim everything else
    -- so the kill target reads instantly in a pile of plates
    if f.targetGlow then
        local on = db.targetEmphasis ~= false and isTarget
        f.targetGlow:SetVertexColor(tr, tg, tb, on and 0.55 or 0)
    end
    -- Target arrows pointing at the current target's plate.
    if f.targetArrowL then
        local show = db.targetArrows ~= false and isTarget
        f.targetArrowL:SetShown(show)
        f.targetArrowR:SetShown(show)
        if show then
            f.targetArrowL:SetTextColor(tr, tg, tb)
            f.targetArrowR:SetTextColor(tr, tg, tb)
        end
    end
    if db.dimNonTargets ~= false and UnitExists("target") and not isTarget then
        f:SetAlpha(0.70)
    else
        f:SetAlpha(1)
    end

    -- Elite/Rare/Boss: icon + the bar BORDER tints gold/silver/red so the
    -- classification is readable at a glance even with many plates.
    if f.eliteIcon and f.rareIcon and f.bossIcon then
        f.eliteIcon:Hide()
        f.rareIcon:Hide()
        f.bossIcon:Hide()
        f.classGlow:Hide()
        f.bossPulse:Stop()

        local cls = Util.Plain(UnitClassification(unit))
        local br, bgr, bb = 0, 0, 0       -- bar border tint
        local gr, gg, gb                  -- marker glow color
        if cls == "worldboss" or cls == "boss" then
            f.bossIcon:Show()
            br, bgr, bb = 0.95, 0.12, 0.12
            gr, gg, gb = 1, 0.15, 0.15
        elseif cls == "rareelite" then
            f.rareIcon:Show()
            br, bgr, bb = 0.85, 0.85, 0.95
            gr, gg, gb = 0.7, 0.85, 1
        elseif cls == "elite" then
            f.eliteIcon:Show()
            br, bgr, bb = 1, 0.82, 0.1
            gr, gg, gb = 1, 0.75, 0.1
        elseif cls == "rare" then
            f.rareIcon:Show()
            br, bgr, bb = 0.85, 0.85, 0.95
            gr, gg, gb = 0.7, 0.85, 1
        end

        if gr then
            f.classGlow:SetVertexColor(gr, gg, gb, 0.85)
            f.classGlow:Show()
            -- bosses pulse, elites/rares glow steady
            if cls == "worldboss" or cls == "boss" then
                f.bossPulse:Play()
            end
        end
        if f.hpBg and f.hpBg.SetBackdropBorderColor then
            f.hpBg:SetBackdropBorderColor(br, bgr, bb, 0.95)
        end
    end

    -- Focus highlight: purple bar border (wins over the elite tint)
    if db.focusHighlight ~= false and Util.Plain(UnitIsUnit(unit, "focus")) then
        if f.hpBg and f.hpBg.SetBackdropBorderColor then
            f.hpBg:SetBackdropBorderColor(0.65, 0.30, 1, 1)
        end
    end

    UpdateQuestIcon(f, unit)
end

-- Update CC display
local function UpdateCC(f, unit)
    if not f or not f.ccFrame or not unit then return end

    local db = Nameplates.db or defaults
    if not db.showCC then
        f.ccFrame:Hide()
        return
    end

    local icon, remaining, duration = GetCCInfo(unit)

    if icon and remaining then
        f.ccIcon:SetTexture(icon)
        f.ccText:SetText(string.format("%.1f", remaining))
        f.ccFrame:Show()
    else
        f.ccFrame:Hide()
    end
end

-- Format DoT duration
local function FormatDotTime(seconds)
    if seconds >= 60 then
        return math.floor(seconds / 60) .. "m"
    elseif seconds >= 10 then
        return math.floor(seconds)
    else
        return string.format("%.1f", seconds)
    end
end

-- Update DoTs display (player's debuffs on target)
local function UpdateDots(f, unit)
    if not f or not f.dotIcons or not unit then return end

    local db = Nameplates.db or defaults
    if not db.showDots then
        -- Hide all dot icons
        for i = 1, #f.dotIcons do
            f.dotIcons[i]:Hide()
        end
        return
    end

    local playerGUID = UnitGUID("player")
    local dots = {}
    local maxDots = db.maxDots or 5

    -- "Nur CC" mode: show ONLY crowd-control auras (any source) on the plate,
    -- no DoTs. Uses the secret-safe CROWD_CONTROL filter + DurationObject.
    if db.ccOnly and C_UnitAuras and C_UnitAuras.GetUnitAuras then
        local ccAuras = C_UnitAuras.GetUnitAuras(unit, "HARMFUL|CROWD_CONTROL")
        if ccAuras then
            for _, aura in ipairs(ccAuras) do
                table.insert(dots, {
                    icon = aura.icon,
                    stacks = Util.Plain(aura.applications) or 0,
                    auraInstanceID = aura.auraInstanceID,
                    unit = unit,
                })
                if #dots >= maxDots then break end
            end
        end
    -- Try new API first (Dragonflight+)
    elseif C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HARMFUL")
            if not aura then break end

            -- Only show player's own debuffs. Use the non-secret
            -- isFromPlayerOrPlayerPet flag -- UnitGUID(sourceUnit) returns a
            -- SECRET string for enemy units in arena and comparing it taints
            -- execution (which then crashes Blizzard's backdrop on icon:Show()).
            -- ownDotsOnly (default true): only YOUR debuffs. Toggle off to show
            -- every harmful aura on the plate.
            if aura.isFromPlayerOrPlayerPet or db.ownDotsOnly == false then
                -- Always show the player's own dots. In combat duration/
                -- expirationTime are SECRET, so the old code that computed
                -- "remaining = exp - GetTime()" got nil and the gate
                -- "remaining > 0 or dur == 0" was false -> every dot vanished
                -- the moment combat started. The Cooldown DurationObject renders
                -- the timer instead, so we no longer gate on a computed time.
                table.insert(dots, {
                    icon = aura.icon,
                    stacks = Util.Plain(aura.applications) or 0,
                    auraInstanceID = aura.auraInstanceID,
                    unit = unit,
                })
            end

            if #dots >= maxDots then break end
        end
    -- Fallback to AuraUtil (10.0-10.2)
    elseif AuraUtil and AuraUtil.ForEachAura then
        AuraUtil.ForEachAura(unit, "HARMFUL", nil, function(name, icon, count, debuffType, duration, expirationTime, source, isStealable, nameplateShowPersonal, spellId)
            if source and UnitGUID(source) == playerGUID then
                local remaining = expirationTime and (expirationTime - GetTime()) or 0
                if remaining > 0 or duration == 0 then
                    table.insert(dots, {
                        icon = icon,
                        duration = duration,
                        remaining = remaining,
                        stacks = count or 0,
                        spellId = spellId,
                    })
                end
            end
            return #dots >= maxDots
        end)
    -- Fallback to old API
    elseif UnitDebuff then
        for i = 1, 40 do
            local name, icon, count, debuffType, duration, expirationTime, source, _, _, spellId = UnitDebuff(unit, i)
            if not name then break end

            if source and UnitGUID(source) == playerGUID then
                local remaining = expirationTime and (expirationTime - GetTime()) or 0
                if remaining > 0 or duration == 0 then
                    table.insert(dots, {
                        icon = icon,
                        duration = duration,
                        remaining = remaining,
                        stacks = count or 0,
                        spellId = spellId,
                    })
                end
            end

            if #dots >= maxDots then break end
        end
    end

    -- Update DoT icons
    for i = 1, #f.dotIcons do
        local dotFrame = f.dotIcons[i]
        local dot = dots[i]

        if dot then
            dotFrame.icon:SetTexture(dot.icon)

            -- Timer: prefer the secret-safe Cooldown (modern API path); fall back
            -- to manual text only on the legacy AuraUtil/UnitDebuff paths.
            if dot.auraInstanceID then
                Util.SetAuraCooldown(dotFrame.cd, dot.unit, dot.auraInstanceID)
                dotFrame.duration:Hide()
            else
                if dotFrame.cd then dotFrame.cd:Clear(); dotFrame.cd:Hide() end
                if dot.duration and dot.remaining and dot.duration > 0 and dot.remaining > 0 then
                    dotFrame.duration:SetText(FormatDotTime(dot.remaining))
                    dotFrame.duration:Show()
                else
                    dotFrame.duration:Hide()
                end
            end

            -- Show stacks if > 1
            if dot.stacks > 1 then
                dotFrame.stacks:SetText(dot.stacks)
                dotFrame.stacks:Show()
            else
                dotFrame.stacks:Hide()
            end

            dotFrame:Show()
        else
            if dotFrame.cd then dotFrame.cd:Clear() end
            dotFrame:Hide()
        end
    end
end

-- Update cast bar (NO icons)
local function UpdateCast(f, unit)
    if not f or not f.castBg or not unit then return end

    local db = Nameplates.db or defaults
    if not db.showCastBar then
        f.castBg:Hide()
        return
    end

    -- Enemy cast start/end times are secret in encounters / M+, so we never do
    -- arithmetic on them. castBarID (position 10/9, NeverSecret) identifies the
    -- cast; the fill is driven by SetTimerDuration, which consumes the secret
    -- duration object safely. Applied once per cast (token change) so the bar
    -- self-animates rather than being recomputed every frame.
    local name, _, texture, _, _, _, _, notInterrupt, _, castBarID = UnitCastingInfo(unit)
    local channel = false
    if not name then
        name, _, texture, _, _, _, notInterrupt, _, castBarID = UnitChannelInfo(unit)
        channel = true
    end

    if not name then
        if f.cast._casting then
            f.castBg:Hide()
            f.castSpark:Hide()
            if f.spellName then f.spellName:SetText("") end
            if f.castAlertAg then f.castAlertAg:Stop() end
            if f.castAlert then f.castAlert:SetAlpha(0) end
            f.cast._casting = false
        end
        return
    end

    -- A cast/channel is active. In arena `name`/`castBarID` can be secret, so we
    -- can't use a cast identifier to dedupe -- detect the START via our own
    -- boolean and apply the secure timer once; the bar then self-animates.
    if not f.cast._casting then
        f.cast._casting = true

        local duration = channel and (UnitChannelDuration and UnitChannelDuration(unit))
                                   or (UnitCastingDuration and UnitCastingDuration(unit))
        if duration and f.cast.SetTimerDuration then
            -- interpolation 1 = ExponentialEaseOut; direction 0 = ElapsedTime
            -- (fills up), 1 = RemainingTime (drains down, for channels).
            f.cast:SetTimerDuration(duration, 1, channel and 1 or 0)
        else
            f.cast:SetValue(channel and 1 or 0)
        end

        -- Spark follows the fill automatically via the status-bar texture edge.
        f.castSpark:ClearAllPoints()
        f.castSpark:SetPoint("CENTER", f.cast:GetStatusBarTexture(), "RIGHT", 0, 0)
        f.castSpark:Show()

        if f.spellName then
            f.spellName:SetText(name)
            f.spellName:Show()
        end
        -- Spell icon (texture may be secret -> SetTexture accepts it directly)
        if f.castIcon then f.castIcon:SetTexture(texture) end

        -- Interruptibility (notInterrupt may be secret -> assume interruptible):
        -- locked = gray fill + shield; kickable = bright fill + pulsing glow
        local locked = not JugoUI.Util.IsSecret(notInterrupt) and notInterrupt
        local enemy = UnitCanAttack("player", unit)
        if locked then
            -- NOT kickable: red + shield (clear in PvE & PvP).
            f.cast:SetStatusBarColor(0.75, 0.15, 0.15)
            if f.castShield then f.castShield:Show() end
            if f.castAlertAg then f.castAlertAg:Stop() end
            if f.castAlert then f.castAlert:SetAlpha(0) end
        elseif enemy then
            -- kickable enemy cast: GREEN.
            f.cast:SetStatusBarColor(0.15, 0.85, 0.25)
            if f.castShield then f.castShield:Hide() end
            if f.castAlert and db.castAlert ~= false then
                f.castAlert:SetAlpha(0.85)
                f.castAlertAg:Play()
            end
        else
            f.cast:SetStatusBarColor(channel and 0.15 or 1, channel and 0.7 or 0.65, channel and 1 or 0.05)
            if f.castShield then f.castShield:Hide() end
            if f.castAlert and db.castAlert ~= false and UnitCanAttack("player", unit) then
                f.castAlert:SetAlpha(0.85)
                f.castAlertAg:Play()
            end
        end

        f.castBg:Show()
    end
end

-- Suppress Blizzard (delayed to avoid conflicts with Blizzard init)
local function SuppressBlizzard(plate)
    if not plate then return end

    -- Delay suppression to let Blizzard finish its initialization
    C_Timer.After(0.01, function()
        if not plate or not plate.jugo then return end

        -- Only hide the visual elements, don't touch scale
        if plate.UnitFrame then
            plate.UnitFrame:SetAlpha(0)

            -- Hide selection highlight/glow (causes "double nameplate" effect)
            if plate.UnitFrame.selectionHighlight then
                plate.UnitFrame.selectionHighlight:SetAlpha(0)
                plate.UnitFrame.selectionHighlight:Hide()
            end
            if plate.UnitFrame.SelectionHighlight then
                plate.UnitFrame.SelectionHighlight:SetAlpha(0)
                plate.UnitFrame.SelectionHighlight:Hide()
            end
            if plate.UnitFrame.aggroHighlight then
                plate.UnitFrame.aggroHighlight:SetAlpha(0)
                plate.UnitFrame.aggroHighlight:Hide()
            end
            if plate.UnitFrame.AggroHighlight then
                plate.UnitFrame.AggroHighlight:SetAlpha(0)
                plate.UnitFrame.AggroHighlight:Hide()
            end
            if plate.UnitFrame.HighlightTexture then
                plate.UnitFrame.HighlightTexture:SetAlpha(0)
                plate.UnitFrame.HighlightTexture:Hide()
            end
            if plate.UnitFrame.SoftTargetFrame then
                plate.UnitFrame.SoftTargetFrame:SetAlpha(0)
                plate.UnitFrame.SoftTargetFrame:Hide()
            end

            -- Explicitly hide Blizzard cast bar and ALL its elements
            if plate.UnitFrame.CastBar then
                plate.UnitFrame.CastBar:SetAlpha(0)
                plate.UnitFrame.CastBar:Hide()
                -- Hide cast bar icon
                if plate.UnitFrame.CastBar.Icon then
                    plate.UnitFrame.CastBar.Icon:SetAlpha(0)
                    plate.UnitFrame.CastBar.Icon:Hide()
                end
                -- Hide shield (non-interruptible indicator) - ALL possible locations
                if plate.UnitFrame.CastBar.BorderShield then
                    plate.UnitFrame.CastBar.BorderShield:SetAlpha(0)
                    plate.UnitFrame.CastBar.BorderShield:Hide()
                    plate.UnitFrame.CastBar.BorderShield:SetTexture(nil)
                end
                if plate.UnitFrame.CastBar.Shield then
                    plate.UnitFrame.CastBar.Shield:SetAlpha(0)
                    plate.UnitFrame.CastBar.Shield:Hide()
                    plate.UnitFrame.CastBar.Shield:SetTexture(nil)
                end
                if plate.UnitFrame.CastBar.showShield then
                    plate.UnitFrame.CastBar.showShield = false
                end
                if plate.UnitFrame.CastBar.Spark then
                    plate.UnitFrame.CastBar.Spark:Hide()
                end
                -- Hide any interrupt shield textures
                if plate.UnitFrame.CastBar.InterruptShield then
                    plate.UnitFrame.CastBar.InterruptShield:SetAlpha(0)
                    plate.UnitFrame.CastBar.InterruptShield:Hide()
                    plate.UnitFrame.CastBar.InterruptShield:SetTexture(nil)
                end
                -- Hide shield texture by name
                if plate.UnitFrame.CastBar.ShieldTexture then
                    plate.UnitFrame.CastBar.ShieldTexture:SetAlpha(0)
                    plate.UnitFrame.CastBar.ShieldTexture:Hide()
                end
            end

            -- Hide Blizzard name
            if plate.UnitFrame.name then
                plate.UnitFrame.name:Hide()
            end

            -- Hide Blizzard health bar
            if plate.UnitFrame.healthBar then
                plate.UnitFrame.healthBar:SetAlpha(0)
            end
            if plate.UnitFrame.HealthBar then
                plate.UnitFrame.HealthBar:SetAlpha(0)
            end

            -- Hide Blizzard spell icon (separate from CastBar.Icon)
            if plate.UnitFrame.SpellIcon then
                plate.UnitFrame.SpellIcon:Hide()
                plate.UnitFrame.SpellIcon:SetAlpha(0)
            end

            -- Hide any additional Blizzard castbar icons
            if plate.UnitFrame.CastBar then
                -- Hide spell icon on the right side of castbar
                if plate.UnitFrame.CastBar.Text then
                    plate.UnitFrame.CastBar.Text:Hide()
                end
                -- Some nameplate addons use this
                if plate.UnitFrame.CastBar.SpellName then
                    plate.UnitFrame.CastBar.SpellName:Hide()
                end
                -- Hide ALL children of the castbar (including shield frames)
                for _, child in pairs({plate.UnitFrame.CastBar:GetChildren()}) do
                    pcall(function()
                        child:SetAlpha(0)
                        child:Hide()
                    end)
                end
                -- Hide ALL textures on the castbar (including shield textures)
                for _, region in pairs({plate.UnitFrame.CastBar:GetRegions()}) do
                    pcall(function()
                        region:SetAlpha(0)
                        region:Hide()
                        if region.SetTexture then
                            region:SetTexture(nil)
                        end
                    end)
                end
            end

            -- Keep Blizzard raid target icons visible (skull, star, etc.)
            if plate.UnitFrame.RaidTargetFrame then
                plate.UnitFrame.RaidTargetFrame:SetAlpha(1)
                plate.UnitFrame.RaidTargetFrame:Show()
                -- Make sure the icon is on top
                plate.UnitFrame.RaidTargetFrame:SetFrameStrata("HIGH")
            end

            -- Hide Blizzard level/classification badge
            if plate.UnitFrame.ClassificationFrame then
                plate.UnitFrame.ClassificationFrame:Hide()
            end

            -- Hide ALL regions on UnitFrame (glows, highlights, etc)
            for _, region in pairs({plate.UnitFrame:GetRegions()}) do
                pcall(function()
                    region:SetAlpha(0)
                    region:Hide()
                end)
            end
        end

        -- Hide other children but be careful (including soft target frames)
        for _, child in pairs({plate:GetChildren()}) do
            if child ~= plate.jugo then
                pcall(function()
                    if child.SetAlpha then
                        child:SetAlpha(0)
                    end
                    -- Also hide any highlight/glow textures on children
                    if child.GetRegions then
                        for _, region in pairs({child:GetRegions()}) do
                            pcall(function()
                                region:SetAlpha(0)
                                region:Hide()
                            end)
                        end
                    end
                end)
            end
        end
    end)
end

-- Cheap periodic re-suppression. The full SuppressBlizzard (heavy child/region
-- sweep + a per-plate 0.01s timer) runs once on plate add/create; for the
-- recurring 0.5s safety pass we only re-hide the few elements Blizzard tends to
-- re-show in combat. No table allocations, no timers -> cheap even with 40
-- plates up in a battleground.
local function SuppressBlizzardLight(plate)
    local uf = plate and plate.UnitFrame
    if not uf then return end
    uf:SetAlpha(0)
    -- 12.1: GetAlpha() on Blizzard's plate children can be a SECRET number, and
    -- comparing it throws. Only skip the (cheap) SetAlpha when the value is
    -- readable and already 0; when it's secret, just apply it.
    local cb = uf.CastBar
    if cb then
        local a = Util.Plain(cb:GetAlpha())
        if cb:IsShown() or a == nil or a > 0 then cb:SetAlpha(0); cb:Hide() end
    end
    local hl = uf.selectionHighlight or uf.SelectionHighlight
    if hl then
        local a = Util.Plain(hl:GetAlpha())
        if a == nil or a > 0 then hl:SetAlpha(0); hl:Hide() end
    end
    if uf.name and uf.name:IsShown() then uf.name:Hide() end
    if uf.healthBar then uf.healthBar:SetAlpha(0) end
    if uf.HealthBar then uf.HealthBar:SetAlpha(0) end
end

-- Suppress Blizzard nameplate floating combat text (damage/healing numbers)
local function SuppressBlizzardFCT()
    -- No-op: we used to disable nameplate damage/combat-text CVars here, which
    -- could kill the player's floating combat text entirely. Combat text is now
    -- owned by the FCT module (Blizzard's built-in FCT via CVars).
end

-- Hook Blizzard CastBar to keep it hidden
local function HookBlizzardCastBar(plate)
    if not plate or not plate.UnitFrame then return end
    local castBar = plate.UnitFrame.CastBar
    if not castBar or castBar.jugoHooked then return end
    castBar.jugoHooked = true

    -- Function to hide castbar and all its elements
    local function HideCastBar()
        castBar:SetAlpha(0)
        -- Hide all children (includes shield frames)
        for _, child in pairs({castBar:GetChildren()}) do
            pcall(function()
                child:SetAlpha(0)
                child:Hide()
            end)
        end
        -- Hide all textures (includes shield textures)
        for _, region in pairs({castBar:GetRegions()}) do
            pcall(function()
                region:SetAlpha(0)
                region:Hide()
                if region.SetTexture then
                    region:SetTexture(nil)
                end
            end)
        end
        -- Specific shield elements
        if castBar.BorderShield then
            castBar.BorderShield:SetAlpha(0)
            castBar.BorderShield:Hide()
            castBar.BorderShield:SetTexture(nil)
        end
        if castBar.Shield then
            castBar.Shield:SetAlpha(0)
            castBar.Shield:Hide()
            castBar.Shield:SetTexture(nil)
        end
        if castBar.Icon then
            castBar.Icon:SetAlpha(0)
            castBar.Icon:Hide()
        end
    end

    -- Hook OnShow to hide immediately when Blizzard tries to show it
    castBar:HookScript("OnShow", HideCastBar)

    -- Also hook OnEvent to catch any updates
    castBar:HookScript("OnEvent", HideCastBar)

    -- Belt-and-suspenders re-hide, but CHEAP + throttled. The expensive full
    -- child/region sweep (HideCastBar) only runs on OnShow/OnEvent (rare). Per
    -- frame we just nudge alpha/visibility, and only ~7x/sec -- in a busy BG
    -- with many casting enemies this avoids the old per-frame, per-plate table
    -- allocation + pcall iteration that ate CPU.
    local origOnUpdate = castBar:GetScript("OnUpdate")
    local acc = 0
    castBar:SetScript("OnUpdate", function(self, elapsed)
        if origOnUpdate then origOnUpdate(self, elapsed) end
        acc = acc + elapsed
        if acc < 0.15 then return end
        acc = 0
        if self:IsShown() or self:GetAlpha() > 0 then
            self:SetAlpha(0)
            self:Hide()
        end
    end)
end

-- Plate created
local function OnPlateCreated(plate)
    if plate.jugo then return end
    plate.jugo = CreatePlate(plate)
    activePlates[plate] = true

    -- Hook Blizzard CastBar to keep it permanently hidden
    HookBlizzardCastBar(plate)
end

-- Plate added
local function OnPlateAdded(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate then return end

    if not plate.jugo then
        OnPlateCreated(plate)
    end

    plate.jugo.unit = unit

    -- Hook Blizzard CastBar (in case it wasn't ready when plate was created)
    HookBlizzardCastBar(plate)

    SuppressBlizzard(plate)

    if ShouldShow(unit) then
        UpdatePlate(plate.jugo, unit)
        plate.jugo:Show()
    else
        plate.jugo:Hide()
    end
end

-- Plate removed
local function OnPlateRemoved(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if plate and plate.jugo then
        plate.jugo:Hide()
        plate.jugo.unit = nil
    end
end

-- Apply settings to all plates
-- Nameplate behaviour CVars (PvE/PvP readability): stacking instead of
-- overlapping, view distance, and screen-edge clamping. Unclamping the top
-- inset stops plates from piling on top of quest "!" markers and NPC icons.
function Nameplates:ApplyCVars()
    if InCombatLockdown() then return end
    local db = self.db or defaults
    if not SetCVar then return end
    -- Smart stacking: stack instead of overlap, with tuned, configurable
    -- spacing so plates spread cleanly instead of jittering on top of each
    -- other. The vertical default leaves room for our castbar + DoT row.
    if db.stacking ~= false then
        pcall(SetCVar, "nameplateMotion", "1")
        pcall(SetCVar, "nameplateOverlapH", tostring(db.stackOverlapH or 1.0))
        pcall(SetCVar, "nameplateOverlapV", tostring(db.stackOverlapV or 2.2))
        pcall(SetCVar, "nameplateMotionSpeed", tostring(db.stackSpeed or 0.08))
    else
        pcall(SetCVar, "nameplateMotion", "0")
    end
    pcall(SetCVar, "nameplateMaxDistance", tostring(db.maxDistance or 60))

    -- Uniform scale: distance-based shrinking constantly re-sorts the stack
    -- (the jitter people blame on "bad stacking"). One size = stable stacks.
    pcall(SetCVar, "nameplateMinScale", "1")
    pcall(SetCVar, "nameplateMaxScale", "1")

    -- Distance alpha off -- WE dim non-targets; double-dimming churns.
    -- Occluded plates (behind walls) stay faded for depth perception.
    pcall(SetCVar, "nameplateMinAlpha", "1")
    pcall(SetCVar, "nameplateMaxAlpha", "1")
    pcall(SetCVar, "nameplateOccludedAlphaMult", "0.4")
    if db.clampTop == false then
        pcall(SetCVar, "nameplateOtherTopInset", "-1")
        pcall(SetCVar, "nameplateLargeTopInset", "-1")
    else
        pcall(SetCVar, "nameplateOtherTopInset", "0.08")
        pcall(SetCVar, "nameplateLargeTopInset", "0.1")
    end
end

function Nameplates:ApplySettings()
    local db = self.db or defaults

    self:ApplyCVars()

    for plate in pairs(activePlates) do
        if plate.jugo then
            local w = db.width or 120
            local h = db.height or 12
            local dotSize = db.dotSize or 20
            local maxDots = db.maxDots or 5

            plate.jugo:SetSize(w, h + 30)
            plate.jugo.hpBg:SetSize(w, h)
            plate.jugo.castBg:SetWidth(w)
            plate.jugo.name:SetWidth(w + 30)
            plate.jugo.name:SetFont(JugoUI.Util.NAME_FONT, db.fontSize or 8, "OUTLINE")
            plate.jugo.hpText:SetFont(FONT, db.fontSize or 8, "OUTLINE")
            plate.jugo.threatText:SetFont(FONT, db.fontSize or 8, "OUTLINE")

            -- Update DoT icon sizes
            if plate.jugo.dotIcons then
                if plate.jugo.dotContainer then
                    plate.jugo.dotContainer:SetSize(dotSize * maxDots + (maxDots - 1) * 2, dotSize)
                end
                for i, dotFrame in ipairs(plate.jugo.dotIcons) do
                    dotFrame:SetSize(dotSize, dotSize)
                    dotFrame:SetPoint("LEFT", (i - 1) * (dotSize + 2), 0)
                end
            end

            if plate.jugo.unit then
                if ShouldShow(plate.jugo.unit) then
                    UpdatePlate(plate.jugo, plate.jugo.unit)
                    UpdateDots(plate.jugo, plate.jugo.unit)
                    plate.jugo:Show()
                else
                    plate.jugo:Hide()
                end
            end
        end
    end
end

-- Setup CVars for different content types
function Nameplates:SetupCVars()
    if InCombatLockdown() then
        C_Timer.After(1, function() self:SetupCVars() end)
        return
    end

    local set = C_CVar and C_CVar.SetCVar or SetCVar
    local _, instanceType = IsInInstance()

    -- Suppress Blizzard FCT on nameplates
    SuppressBlizzardFCT()

    pcall(function()
        -- General nameplate settings
        set("nameplateShowAll", 1)
        set("nameplateShowEnemies", 1)
        set("nameplateShowFriends", self.db.showFriendly and 1 or 0)
        set("nameplateShowFriendlyNPCs", self.db.showFriendly and 1 or 0)
        set("nameplateShowSelf", 0)
        set("nameplatePersonalShowAlways", 0)
        set("nameplatePersonalShowInCombat", 0)
        set("nameplateGlobalScale", 1)
        set("nameplateSelectedScale", 1)

        -- Arena/PvP specific CVars
        if instanceType == "arena" or instanceType == "pvp" then
            set("nameplateMaxDistance", 60)
            set("nameplateMinAlpha", 0.9)
            set("nameplateMaxAlpha", 1)
            set("nameplateOtherTopInset", 0.08)
            set("nameplateOtherBottomInset", 0.1)
            set("nameplateMotion", 1)  -- Stacking
            set("nameplateMotionSpeed", 0.025)
            set("nameplateOverlapV", 1.1)
            set("nameplateOverlapH", 0.8)
            set("nameplateShowEnemyMinions", 0)
            set("nameplateShowEnemyGuardians", 0)
            set("nameplateShowEnemyPets", 1)
            set("nameplateShowEnemyTotems", 1)

        -- Mythic+/Dungeon specific CVars
        elseif instanceType == "party" then
            set("nameplateMaxDistance", 60)
            set("nameplateMinAlpha", 0.8)
            set("nameplateMaxAlpha", 1)
            set("nameplateOtherTopInset", 0.08)
            set("nameplateOtherBottomInset", 0.1)
            set("nameplateMotion", 1)  -- Stacking
            set("nameplateMotionSpeed", 0.025)
            set("nameplateOverlapV", 1.4)
            set("nameplateOverlapH", 0.8)
            set("nameplateShowEnemyMinions", 1)
            set("nameplateShowEnemyGuardians", 1)
            set("nameplateShowEnemyPets", 1)
            set("nameplateShowEnemyTotems", 1)

        -- Raid specific CVars
        elseif instanceType == "raid" then
            set("nameplateMaxDistance", 60)
            set("nameplateMinAlpha", 0.7)
            set("nameplateMaxAlpha", 1)
            set("nameplateOtherTopInset", 0.05)
            set("nameplateOtherBottomInset", 0.08)
            set("nameplateMotion", 1)
            set("nameplateMotionSpeed", 0.05)
            set("nameplateOverlapV", 1.6)
            set("nameplateOverlapH", 1.0)
            set("nameplateShowEnemyMinions", 1)
            set("nameplateShowEnemyGuardians", 1)
            set("nameplateShowEnemyPets", 1)
            set("nameplateShowEnemyTotems", 1)

        -- Open world/PvE CVars
        else
            set("nameplateMaxDistance", 60)
            set("nameplateMinAlpha", 0.6)
            set("nameplateMaxAlpha", 1)
            set("nameplateOtherTopInset", 0.08)
            set("nameplateOtherBottomInset", 0.1)
            set("nameplateMotion", 0)  -- Overlapping
            set("nameplateOverlapV", 1.1)
            set("nameplateOverlapH", 0.8)
            set("nameplateShowEnemyMinions", 0)
            set("nameplateShowEnemyGuardians", 0)
            set("nameplateShowEnemyPets", 0)
            set("nameplateShowEnemyTotems", 1)
        end

        -- Target-related CVars
        set("nameplateSelectedAlpha", 1)
        set("nameplateNotSelectedAlpha", 0.85)
        set("nameplateTargetBehindMaxDistance", 40)
        set("nameplateTargetRadialPosition", 1)
    end)
end

-- Initialize
function Nameplates:Initialize()
    if self.initialized then return end

    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end

    self.initialized = true

    -- Setup DB
    if not JugoUI.db.profile.nameplates then
        JugoUI.db.profile.nameplates = {}
    end
    for k, v in pairs(defaults) do
        if JugoUI.db.profile.nameplates[k] == nil then
            JugoUI.db.profile.nameplates[k] = v
        end
    end
    self.db = JugoUI.db.profile.nameplates

    if not self.db.enabled then return end

    -- Setup CVars
    self:SetupCVars()
    self:ApplyCVars()

    -- Events
    local events = CreateFrame("Frame")
    events:RegisterEvent("NAME_PLATE_CREATED")
    events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    events:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterEvent("PLAYER_FOCUS_CHANGED")
    events:RegisterEvent("UNIT_HEALTH")
    events:RegisterEvent("UNIT_THREAT_LIST_UPDATE")
    events:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE")
    events:RegisterEvent("UNIT_AURA")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")

    events:SetScript("OnEvent", function(_, event, arg1)
        if event == "NAME_PLATE_CREATED" then
            OnPlateCreated(arg1)
        elseif event == "NAME_PLATE_UNIT_ADDED" then
            OnPlateAdded(arg1)
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            OnPlateRemoved(arg1)
        elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
            for plate in pairs(activePlates) do
                if plate.jugo and plate.jugo.unit and plate.jugo:IsShown() then
                    UpdatePlate(plate.jugo, plate.jugo.unit)
                end
            end
        elseif event == "UNIT_HEALTH" or event == "UNIT_THREAT_LIST_UPDATE" or event == "UNIT_THREAT_SITUATION_UPDATE" then
            -- Only nameplate unit tokens are valid here; passing e.g.
            -- "targettarget" to GetNamePlateForUnit throws a hard error (12.0).
            if arg1 and strmatch(arg1, "^nameplate%d") then
                local plate = C_NamePlate.GetNamePlateForUnit(arg1)
                if plate and plate.jugo and plate.jugo:IsShown() then
                    UpdatePlate(plate.jugo, arg1)
                end
            end
        elseif event == "UNIT_AURA" then
            if arg1 and strmatch(arg1, "^nameplate%d") then
                local plate = C_NamePlate.GetNamePlateForUnit(arg1)
                if plate and plate.jugo and plate.jugo:IsShown() then
                    UpdateCC(plate.jugo, arg1)
                    UpdateDots(plate.jugo, arg1)
                end
            end
        elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
            C_Timer.After(0.5, function()
                self:SetupCVars()
                self:ApplySettings()
            end)
        elseif event == "PLAYER_REGEN_ENABLED" then
            -- A reload IN COMBAT blocks the protected nameplate SetCVar calls, so
            -- plates could come back missing/odd. Re-apply once combat ends.
            if not self._cvarsAfterCombat then
                self._cvarsAfterCombat = true
                self:SetupCVars()
                self:ApplyCVars()
            end
        end
    end)

    -- Casts are event-driven: the bar fill self-animates via SetTimerDuration,
    -- so no per-frame polling is needed. (The old 60fps loop called
    -- UpdateCast/UpdateCC/UpdateDots + SuppressBlizzard -- which spawned a new
    -- C_Timer closure -- for EVERY plate EVERY frame and burned ~10% CPU.)
    local castEvents = CreateFrame("Frame")
    for _, ev in ipairs({
        "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED",
        "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
        "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_INTERRUPTIBLE",
        "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
    }) do castEvents:RegisterEvent(ev) end
    castEvents:SetScript("OnEvent", function(_, _, unitToken)
        if unitToken and strmatch(unitToken, "^nameplate%d") then
            local plate = C_NamePlate.GetNamePlateForUnit(unitToken)
            if plate and plate.jugo and plate.jugo:IsShown() then
                UpdateCast(plate.jugo, unitToken)
            end
        end
    end)

    -- Slow safety pass: re-suppress Blizzard plate art + catch missed casts
    -- (e.g. a cast already running when the plate appeared).
    local updateFrame = CreateFrame("Frame")
    local elapsed = 0
    updateFrame:SetScript("OnUpdate", function(self, delta)
        elapsed = elapsed + delta
        if elapsed < 0.5 then return end
        elapsed = 0
        for plate in pairs(activePlates) do
            SuppressBlizzardLight(plate)
            if plate.jugo and plate.jugo.unit and plate.jugo:IsShown() then
                UpdateCast(plate.jugo, plate.jugo.unit)
            end
        end
    end)

    -- Style existing
    C_Timer.After(0.2, function()
        for _, plate in pairs(C_NamePlate.GetNamePlates()) do
            OnPlateCreated(plate)
            if plate.namePlateUnitToken then
                OnPlateAdded(plate.namePlateUnitToken)
            end
        end
    end)
end

-- Register
local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("Nameplates", Nameplates)
    end
end

local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        RegisterModule()
        Nameplates:Initialize()
    end)
end)
