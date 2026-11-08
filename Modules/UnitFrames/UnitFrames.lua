-- JugoUI Unit Frames
-- Clean, modern unit frames with static portraits and configurable auras

local ADDON_NAME, JugoUI = ...
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras

local UnitFrames = {}
JugoUI.UnitFrames = UnitFrames

local Util = JugoUI.Util

UnitFrames.frames = {}
UnitFrames.enabled = false

-- Class icon textures
local CLASS_ICON_TCOORDS = CLASS_ICON_TCOORDS or {
    ["WARRIOR"] = {0, 0.25, 0, 0.25},
    ["MAGE"] = {0.25, 0.5, 0, 0.25},
    ["ROGUE"] = {0.5, 0.75, 0, 0.25},
    ["DRUID"] = {0.75, 1, 0, 0.25},
    ["HUNTER"] = {0, 0.25, 0.25, 0.5},
    ["SHAMAN"] = {0.25, 0.5, 0.25, 0.5},
    ["PRIEST"] = {0.5, 0.75, 0.25, 0.5},
    ["WARLOCK"] = {0.75, 1, 0.25, 0.5},
    ["PALADIN"] = {0, 0.25, 0.5, 0.75},
    ["DEATHKNIGHT"] = {0.25, 0.5, 0.5, 0.75},
    ["MONK"] = {0.5, 0.75, 0.5, 0.75},
    ["DEMONHUNTER"] = {0.75, 1, 0.5, 0.75},
    ["EVOKER"] = {0, 0.25, 0.75, 1},
}

-- Get theme color (uses centralized utility)
local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

-- Utility functions
local function FormatNumber(num)
    if num >= 1000000 then
        return format("%.1fM", num / 1000000)
    elseif num >= 1000 then
        return format("%.1fK", num / 1000)
    end
    return tostring(num)
end

local function GetClassColor(class)
    if class and JugoUI.Util.ClassColorTable(class) then
        local c = JugoUI.Util.ClassColorTable(class)
        return c.r, c.g, c.b
    end
    return 0.5, 0.5, 0.5
end

local function GetUnitColor(unit)
    if UnitIsPlayer(unit) then
        local _, class = UnitClass(unit)
        return GetClassColor(class)
    else
        local reaction = Util.Plain(UnitReaction(unit, "player"))  -- secret for enemies in arena
        if reaction then
            if reaction <= 3 then return 0.8, 0.2, 0.2 end
            if reaction == 4 then return 0.9, 0.7, 0 end
            return 0.2, 0.8, 0.2
        end
    end
    return 0.5, 0.5, 0.5
end

local function FormatAuraTime(seconds)
    if seconds > 60 then
        return string.format("%dm", math.ceil(seconds / 60))
    elseif seconds > 5 then
        return string.format("%d", math.ceil(seconds))
    elseif seconds > 0 then
        return string.format("%.1f", seconds)
    end
    return ""
end

-- Initialize
function UnitFrames:Initialize()
    if self.initialized then return end

    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end

    -- Building SecureUnitButtons (SetAttribute "unit"/"type", RegisterUnitWatch) is
    -- PROTECTED in combat. A /reload mid-fight would otherwise create half-tainted
    -- frames: target/focus/boss frames stuck visible, and clicking one fires the
    -- forbidden TargetUnit(). Defer the WHOLE setup to combat end.
    if InCombatLockdown() then
        if not self._combatInitWatcher then
            local w = CreateFrame("Frame")
            self._combatInitWatcher = w
            w:RegisterEvent("PLAYER_REGEN_ENABLED")
            w:SetScript("OnEvent", function(self2)
                self2:UnregisterAllEvents()
                UnitFrames._combatInitWatcher = nil
                UnitFrames:Initialize()
            end)
        end
        return
    end

    self.initialized = true

    -- Ensure defaults exist
    if not JugoUI.db.profile.unitframes then
        JugoUI.db.profile.unitframes = {}
    end

    local db = JugoUI.db.profile.unitframes

    -- Set defaults if missing
    if db.enabled == nil then db.enabled = true end
    if db.positions == nil then db.positions = {} end
    if db.auraPositions == nil then db.auraPositions = {} end
    if db.portraitStyle == nil then db.portraitStyle = "class" end
    if db.showPlayerBuffs == nil then db.showPlayerBuffs = false end
    if db.showPlayerDebuffs == nil then db.showPlayerDebuffs = true end
    if db.showTargetBuffs == nil then db.showTargetBuffs = true end
    if db.showTargetDebuffs == nil then db.showTargetDebuffs = true end
    if db.showFocusBuffs == nil then db.showFocusBuffs = true end
    if db.showFocusDebuffs == nil then db.showFocusDebuffs = true end
    if db.auraSize == nil then db.auraSize = 24 end
    if db.aurasPerRow == nil then db.aurasPerRow = 8 end
    if db.showHP == nil then db.showHP = true end
    if db.showPercent == nil then db.showPercent = true end

    -- Per-unit aura size defaults
    if db.playerBuffSize == nil then db.playerBuffSize = 20 end
    if db.playerDebuffSize == nil then db.playerDebuffSize = 22 end
    if db.playerAurasPerRow == nil then db.playerAurasPerRow = 8 end
    if db.targetBuffSize == nil then db.targetBuffSize = 24 end
    if db.targetDebuffSize == nil then db.targetDebuffSize = 26 end
    if db.targetAurasPerRow == nil then db.targetAurasPerRow = 8 end
    if db.focusBuffSize == nil then db.focusBuffSize = 20 end
    if db.focusDebuffSize == nil then db.focusDebuffSize = 22 end
    if db.focusAurasPerRow == nil then db.focusAurasPerRow = 6 end
    if db.maxPlayerBuffs == nil then db.maxPlayerBuffs = 8 end
    if db.maxPlayerDebuffs == nil then db.maxPlayerDebuffs = 8 end
    if db.maxTargetBuffs == nil then db.maxTargetBuffs = 16 end
    if db.maxTargetDebuffs == nil then db.maxTargetDebuffs = 16 end
    if db.maxFocusBuffs == nil then db.maxFocusBuffs = 8 end
    if db.maxFocusDebuffs == nil then db.maxFocusDebuffs = 8 end
    if db.clipAurasToBounds == nil then db.clipAurasToBounds = true end
    if db.auraSizes == nil then db.auraSizes = {} end

    self.db = db

    if db.enabled == false then return end

    -- Check if separate CastBar module is enabled (avoid duplicate castbars)
    local castbarDB = JugoUI.db.profile.castbar
    self.useSeparateCastBar = castbarDB and castbarDB.enabled ~= false

    self.enabled = true
    self:HideBlizzard()
    self:CreatePlayerFrame()
    self:CreateTargetFrame()
    self:CreateTargetTargetFrame()
    self:CreateFocusFrame()
    -- Focus's target-of-target: off by default (only the dedicated PvP crowd
    -- wants two ToT frames). Created either way so the toggle works live.
    self:CreateFocusTargetFrame()
    self:CreatePetFrame()
    self:CreateBossFrames()

    -- Only create player castbar if separate CastBar module is NOT enabled
    if not self.useSeparateCastBar then
        self:CreatePlayerCastBar()
    end

    -- Apply ToT visibility from config (target ToT on, focus ToT off by default)
    self:SetToTEnabled("targettarget", self.db.showTargetToT ~= false)
    self:SetToTEnabled("focustarget", self.db.showFocusToT == true)

    self:RegisterEvents()
    self:StartAuraTimer()

    -- Initial class resources update (delayed to ensure everything is ready)
    C_Timer.After(0.5, function()
        self:UpdateClassResources()
    end)
end

-- Hide Blizzard unit frames
function UnitFrames:HideBlizzard()
    local frames = {
        PlayerFrame,
        TargetFrame,
        FocusFrame,
        PetFrame,
        TargetFrameToT,
        PlayerFrameAlternateManaBar,
    }

    -- Boss frames (replaced by our boss1-5). Handled separately, NOT in the array
    -- above: a nil entry would truncate the ipairs loop. The retail container hides
    -- all children at once; older layouts (MoP) have no container, only the
    -- individual BossNTargetFrame globals -> hide each that exists. Only hide them
    -- when OUR boss frames are enabled; otherwise leave Blizzard's intact.
    if self.db and self.db.showBoss ~= false then
        for _, bf in ipairs({ "BossTargetFrameContainer",
                              "Boss1TargetFrame", "Boss2TargetFrame", "Boss3TargetFrame",
                              "Boss4TargetFrame", "Boss5TargetFrame" }) do
            local f = _G[bf]
            if f then
                pcall(f.UnregisterAllEvents, f)
                pcall(f.SetAlpha, f, 0)
            end
        end
    end

    for _, frame in ipairs(frames) do
        if frame then
            -- Use pcall because some frames are protected in modern WoW
            pcall(function()
                frame:UnregisterAllEvents()
            end)
            -- Don't call ClearAllPoints/SetPoint/SetScale - they're protected in EditMode
            -- Just set alpha to 0 to make invisible
            pcall(function()
                frame:SetAlpha(0)
            end)
        end
    end

    -- Hide Blizzard player castbar (these are not protected)
    if PlayerCastingBarFrame then
        pcall(function()
            PlayerCastingBarFrame:UnregisterAllEvents()
            PlayerCastingBarFrame:SetAlpha(0)
        end)
    end

    -- Also hide the classic/retail variants
    if CastingBarFrame then
        pcall(function()
            CastingBarFrame:UnregisterAllEvents()
            CastingBarFrame:SetAlpha(0)
        end)
    end
end

-- Register events
function UnitFrames:RegisterEvents()
    local f = CreateFrame("Frame")
    -- Use the safe registrar: an event that doesn't exist on this client
    -- (Classic/MoP) is skipped instead of throwing -- a raw RegisterEvent throw
    -- here would abort the whole function and leave green, never-updated frames.
    local reg = JugoUI.RegEvent or function(fr, e) fr:RegisterEvent(e) end
    for _, e in ipairs({
        "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_HEALTH", "UNIT_MAXHEALTH",
        "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_DISPLAYPOWER", "RUNE_POWER_UPDATE",
        "PLAYER_TOTEM_UPDATE", "UNIT_MODEL_CHANGED", "UNIT_PORTRAIT_UPDATE", "UNIT_AURA",
        "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "UNIT_PET",
        "UNIT_TARGET", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_THREAT_LIST_UPDATE",
        "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_SPECIALIZATION_CHANGED", "UNIT_ABSORB_AMOUNT_CHANGED",
        "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "UNIT_TARGETABLE_CHANGED",
        "UNIT_HEAL_PREDICTION", "UNIT_HEAL_ABSORB_AMOUNT_CHANGED",
        "ARENA_PREP_OPPONENT_SPECIALIZATIONS", "ARENA_OPPONENT_UPDATE",
    }) do
        reg(f, e)
    end

    f:SetScript("OnEvent", function(_, event, unit, ...)
        if event == "PLAYER_SPECIALIZATION_CHANGED" then
            -- Refresh class resources on spec change (Warlock soul shards, etc.)
            self:UpdateClassResources()
            self:UpdateAlternateManaBar()
            self:UpdateTotemBar()
            return
        end
        if event == "PLAYER_TOTEM_UPDATE" then
            self:UpdateTotemBar()
            return
        end
        if event == "RUNE_POWER_UPDATE" then
            -- DK rune update
            self:UpdateClassResources()
        elseif event == "PLAYER_TARGET_CHANGED" then
            self:UpdateFrame("target")
            self:UpdateFrame("targettarget")
            self:UpdateThreat("player")  -- Update player threat when target changes
            self:UpdateThreat("target")  -- Update target's threat bar
            self:UpdateCastBar("target")
            self:UpdateClassResources()  -- Update combo points on target change
        elseif event == "PLAYER_FOCUS_CHANGED" then
            self:UpdateFrame("focus")
            self:UpdateThreat("focus")
            self:UpdateFrame("focustarget")
            self:UpdateCastBar("focus")
        elseif event == "ARENA_PREP_OPPONENT_SPECIALIZATIONS" or event == "ARENA_OPPONENT_UPDATE" then
            self:UpdateSpecIcon("target")
            self:UpdateSpecIcon("focus")
        elseif event == "UNIT_PET" then
            self:UpdateFrame("pet")
        elseif event == "UNIT_TARGET" and unit == "target" then
            self:UpdateFrame("targettarget")
        elseif event == "UNIT_TARGET" and unit == "focus" then
            self:UpdateFrame("focustarget")
        elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then
            self:HideBlizzard()
            self:UpdateAllFrames()
            self:UpdateClassResources()
            self:UpdateTotemBar()
        elseif event:find("SPELLCAST") then
            -- Handle player castbar
            if unit == "player" then
                if event:find("START") or event:find("CHANNEL_START") then
                    self:StartPlayerCast()
                elseif event:find("STOP") or event:find("FAILED") or event:find("INTERRUPTED") then
                    self:StopPlayerCast()
                else
                    self:UpdatePlayerCast()
                end
            end
            -- Handle target/focus castbars
            if unit == "target" or unit == "focus" then
                if event:find("START") or event:find("CHANNEL_START") then
                    self:StartCast(unit)
                elseif event:find("STOP") or event:find("FAILED") or event:find("INTERRUPTED") then
                    self:StopCast(unit)
                else
                    self:UpdateCast(unit)
                end
            end
        elseif event == "UNIT_THREAT_LIST_UPDATE" or event == "UNIT_THREAT_SITUATION_UPDATE" then
            -- Update threat for all frames when threat situation changes
            for frameUnit in pairs(self.frames) do
                self:UpdateThreat(frameUnit)
            end
        elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" or event == "UNIT_TARGETABLE_CHANGED" then
            -- Boss units engaged / changed targetability: refresh all boss frames.
            for i = 1, 5 do self:UpdateFrame("boss" .. i) end
        elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
            -- Stagger update for Brewmaster Monk
            if unit == "player" then
                self:UpdateStaggerBar()
            end
        elseif unit then
            if self.frames[unit] then
                if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
                    self:UpdateHealth(unit)
                    -- Also update stagger since it's based on max health
                    if unit == "player" then
                        self:UpdateStaggerBar()
                    end
                elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" or event == "UNIT_DISPLAYPOWER" then
                    self:UpdatePower(unit)
                    -- Update class resources for player power changes
                    if unit == "player" then
                        self:UpdateClassResources()
                        self:UpdateAlternateManaBar()
                    end
                elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" or event == "UNIT_HEAL_PREDICTION"
                    or event == "UNIT_HEAL_ABSORB_AMOUNT_CHANGED" then
                    self:UpdateHealPrediction(unit)
                elseif event == "UNIT_AURA" then
                    self:UpdateAuras(unit)
                elseif event == "UNIT_MODEL_CHANGED" or event == "UNIT_PORTRAIT_UPDATE" then
                    -- Re-render the (3D) portrait; fixes black models after
                    -- loading screens / shapeshifts / unit swaps.
                    self:UpdatePortrait(unit)
                end
            end
        end
    end)

    self.eventFrame = f
end

-- Aura timers render themselves (Cooldown frames + DurationObjects), so no
-- polling loop is needed. UpdateAuraDurations is a documented no-op -- the old
-- 10Hz timer here did nothing but burn CPU.
function UnitFrames:StartAuraTimer()
end

-- Get aura settings for a specific unit
function UnitFrames:GetAuraSettings(unit)
    local db = self.db
    local defaults = {
        player = { buffSize = 20, debuffSize = 22, perRow = 8, maxBuffs = 8, maxDebuffs = 8 },
        target = { buffSize = 24, debuffSize = 26, perRow = 8, maxBuffs = 16, maxDebuffs = 16 },
        focus = { buffSize = 20, debuffSize = 22, perRow = 6, maxBuffs = 8, maxDebuffs = 8 },
    }

    local unitDefaults = defaults[unit] or defaults.target

    return {
        buffSize = db[unit .. "BuffSize"] or unitDefaults.buffSize,
        debuffSize = db[unit .. "DebuffSize"] or unitDefaults.debuffSize,
        perRow = db[unit .. "AurasPerRow"] or unitDefaults.perRow,
        maxBuffs = db["max" .. unit:sub(1,1):upper() .. unit:sub(2) .. "Buffs"] or unitDefaults.maxBuffs,
        maxDebuffs = db["max" .. unit:sub(1,1):upper() .. unit:sub(2) .. "Debuffs"] or unitDefaults.maxDebuffs,
    }
end

-- Create movable aura container
function UnitFrames:CreateAuraContainer(parent, unit, isDebuff, width, height)
    local tr, tg, tb = GetThemeColor()
    local containerType = isDebuff and "debuff" or "buff"
    local containerName = "JugoUI_" .. unit .. "_" .. containerType .. "Container"
    local posKey = unit .. (isDebuff and "Debuffs" or "Buffs")
    local sizeKey = posKey .. "Size"

    -- Get saved size or use defaults
    local savedSize = self.db.auraSizes and self.db.auraSizes[sizeKey]
    local containerWidth = savedSize and savedSize.width or width
    local containerHeight = savedSize and savedSize.height or height

    -- Create mover frame
    local mover = CreateFrame("Frame", containerName, UIParent, "BackdropTemplate")
    mover:SetSize(containerWidth, containerHeight)
    mover:SetFrameStrata("MEDIUM")
    mover:SetFrameLevel(15)
    mover:SetClampedToScreen(true)
    mover:SetResizable(true)
    mover:SetResizeBounds(50, 30, 400, 200)

    -- Position from saved or default
    local pos = self.db.auraPositions and self.db.auraPositions[posKey]
    if pos then
        mover:ClearAllPoints()
        mover:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    end

    -- Make movable
    mover:SetMovable(true)
    mover:EnableMouse(false) -- Only enable when unlocked
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", function(self)
        if UnitFrames.aurasUnlocked and not InCombatLockdown() then
            self:StartMoving()
        end
    end)
    mover:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        UnitFrames.db.auraPositions = UnitFrames.db.auraPositions or {}
        UnitFrames.db.auraPositions[posKey] = {point, relPoint, x, y}
    end)

    -- Resize handle
    local resizeHandle = CreateFrame("Frame", nil, mover)
    resizeHandle:SetSize(16, 16)
    resizeHandle:SetPoint("BOTTOMRIGHT", -2, 2)
    resizeHandle:EnableMouse(true)
    resizeHandle:SetFrameLevel(mover:GetFrameLevel() + 5)
    resizeHandle:Hide()

    local resizeTex = resizeHandle:CreateTexture(nil, "OVERLAY")
    resizeTex:SetAllPoints()
    resizeTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")

    resizeHandle:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            mover:StartSizing("BOTTOMRIGHT")
        end
    end)
    resizeHandle:SetScript("OnMouseUp", function(self, button)
        mover:StopMovingOrSizing()
        UnitFrames.db.auraSizes = UnitFrames.db.auraSizes or {}
        UnitFrames.db.auraSizes[sizeKey] = {
            width = mover:GetWidth(),
            height = mover:GetHeight()
        }
        -- Update aura clipping
        UnitFrames:UpdateAuraClipping()
    end)
    resizeHandle:SetScript("OnEnter", function(self)
        resizeTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    end)
    resizeHandle:SetScript("OnLeave", function(self)
        resizeTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    end)
    mover.resizeHandle = resizeHandle

    -- Unlock overlay (hidden by default)
    local overlay = mover:CreateTexture(nil, "BACKGROUND")
    overlay:SetAllPoints()
    if isDebuff then
        overlay:SetColorTexture(0.5, 0.15, 0.15, 0.4)
    else
        overlay:SetColorTexture(0.1, 0.4, 0.2, 0.4)
    end
    overlay:Hide()
    mover.overlay = overlay

    -- Label (hidden by default)
    local label = mover:CreateFontString(nil, "OVERLAY")
    label:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    label:SetPoint("CENTER")
    label:SetText(unit:upper() .. " " .. (isDebuff and "DEBUFFS" or "BUFFS") .. "\n(Resize: Bottom-Right)")
    label:SetTextColor(1, 1, 1)
    label:Hide()
    mover.label = label

    -- Border when unlocked
    mover:SetBackdrop({
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    mover:SetBackdropBorderColor(0, 0, 0, 0)

    -- Store position key for later use
    mover.posKey = posKey
    mover.sizeKey = sizeKey

    return mover
end

-- Create aura icon
function UnitFrames:CreateAuraIcon(parent, size, isDebuff)
    local iconSize = size or self.db.auraSize or 24
    local tr, tg, tb = GetThemeColor()

    local icon = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    icon:SetSize(iconSize, iconSize)
    icon:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
    })
    icon:SetBackdropColor(0.03, 0.03, 0.05, 0.9)

    -- Soft shadow instead of hard border
    local shadow = icon:CreateTexture(nil, "BACKGROUND", nil, -2)
    shadow:SetPoint("TOPLEFT", -3, 3)
    shadow:SetPoint("BOTTOMRIGHT", 3, -3)
    shadow:SetTexture(JugoUI.Media.textures.hqShadow or JugoUI.Media.textures.glow)
    shadow:SetVertexColor(0, 0, 0, 0.5)
    icon.shadow = shadow

    -- Colored glow for debuffs/buffs (subtle)
    local glowColor = icon:CreateTexture(nil, "BACKGROUND", nil, -1)
    glowColor:SetPoint("TOPLEFT", -2, 2)
    glowColor:SetPoint("BOTTOMRIGHT", 2, -2)
    glowColor:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow)
    if isDebuff then
        glowColor:SetVertexColor(0.8, 0.15, 0.15, 0.4)
    else
        glowColor:SetVertexColor(tr, tg, tb, 0.25)
    end
    icon.glowColor = glowColor

    -- "Important" highlight (12.0.7): a bright gold glow whose alpha is driven by
    -- the SECRET C_Spell.IsSpellImportant result via SetAlphaFromBoolean, so it
    -- only lights up on auras the game flags important (e.g. enemy cooldowns we
    -- can no longer detect by spellID). Hidden when the API is unavailable.
    local impGlow = icon:CreateTexture(nil, "OVERLAY", nil, 5)
    impGlow:SetPoint("TOPLEFT", -4, 4)
    impGlow:SetPoint("BOTTOMRIGHT", 4, -4)
    impGlow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow)
    impGlow:SetBlendMode("ADD")
    impGlow:SetVertexColor(1, 0.85, 0.1)
    impGlow:SetAlpha(0)
    icon.impGlow = impGlow

    local texture = icon:CreateTexture(nil, "ARTWORK")
    texture:SetPoint("TOPLEFT", 1, -1)
    texture:SetPoint("BOTTOMRIGHT", -1, 1)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon.texture = texture

    -- Cooldown swipe + countdown numbers. This is the ONLY secret-safe way to
    -- show an aura timer in combat: expirationTime/duration become secret values
    -- (can't be subtracted or formatted), but Cooldown:SetCooldownFromDurationObject
    -- accepts the DurationObject from C_UnitAuras.GetAuraDuration and renders the
    -- countdown for us.
    local cd = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    cd:SetAllPoints(texture)
    cd:SetDrawEdge(false)
    cd:SetDrawSwipe(true)
    cd:SetSwipeColor(0, 0, 0, 0.55)
    cd:SetReverse(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(cd, iconSize)
    icon.cd = cd

    -- Glass overlay
    local overlay = icon:CreateTexture(nil, "OVERLAY", nil, 1)
    overlay:SetPoint("TOPLEFT", 1, -1)
    overlay:SetPoint("BOTTOMRIGHT", -1, 1)
    overlay:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(overlay, "VERTICAL", 1, 1, 1, 0.15, 0, 0, 0, 0)
    icon.overlay = overlay

    local duration = icon:CreateFontString(nil, "OVERLAY")
    duration:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    duration:SetPoint("BOTTOM", 0, 0)
    duration:SetTextColor(1, 1, 0.9)
    duration:SetShadowOffset(1, -1)
    duration:SetShadowColor(0, 0, 0, 1)
    icon.duration = duration

    local stacks = icon:CreateFontString(nil, "OVERLAY")
    stacks:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    stacks:SetPoint("TOPRIGHT", 1, 1)
    stacks:SetTextColor(1, 1, 1)
    stacks:SetShadowOffset(1, -1)
    stacks:SetShadowColor(0, 0, 0, 1)
    icon.stacks = stacks

    icon:EnableMouse(true)
    icon:SetScript("OnEnter", function(self)
        if self.auraIndex and self.unit then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
            if self.isDebuff then
                GameTooltip:SetUnitDebuff(self.unit, self.auraIndex)
            else
                GameTooltip:SetUnitBuff(self.unit, self.auraIndex)
            end
            GameTooltip:Show()
        end
    end)
    icon:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return icon
end

-- Create base frame
function UnitFrames:CreateBaseFrame(unit, width, height, hasPortrait, hasCastBar)
    local portraitSize = hasPortrait and 48 or 0
    local totalWidth = width + portraitSize + (hasPortrait and 4 or 0)

    local frame = CreateFrame("Button", "JugoUI_"..unit.."Frame", UIParent, "SecureUnitButtonTemplate,BackdropTemplate")
    frame:SetSize(totalWidth, height)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(10)

    frame:RegisterForClicks("AnyUp")
    frame:SetAttribute("type", "target")
    frame:SetAttribute("unit", unit)
    -- Right-click opens Blizzard's unit dropdown on every unit frame (player,
    -- target, focus, pet, boss). Setting focus on right-click is an ARENA-frame
    -- behaviour and lives in ArenaFrames.lua -- it does not belong here.
    frame:SetAttribute("type2", "togglemenu")

    -- Secondary frames auto-show/hide via the unit's existence (C-side, immune
    -- to Lua errors in the update path). This stops empty green target/focus
    -- frames lingering when nothing is targeted. Player is always shown.
    if unit ~= "player" then
        frame._unitWatch = true
        if not InCombatLockdown() then
            RegisterUnitWatch(frame)
        else
            -- Created in combat (e.g. /reload mid-fight): RegisterUnitWatch is
            -- protected now, so DEFER it to combat end. Without this the frame
            -- stays shown empty (the green unit frame / permanent boss frame bug).
            local w = CreateFrame("Frame")
            w:RegisterEvent("PLAYER_REGEN_ENABLED")
            w:SetScript("OnEvent", function(self)
                if not InCombatLockdown() then
                    RegisterUnitWatch(frame)
                    if not UnitExists(unit) then frame:Hide() end
                    self:UnregisterAllEvents()
                end
            end)
        end
    end

    local tr, tg, tb, ta = GetThemeColor()

    -- ===== JugoUI Signature design: depth, gloss, accent stripe, round portrait =====
    local useCircular = not (self.db and self.db.circularPortrait == false)
    local useAccent   = not (self.db and self.db.accentStripe == false)
    local CIRCLE_MASK = "Interface\\Masks\\CircleMaskScalable"

    -- Soft drop shadow behind the whole frame (premium depth)
    local dropShadow = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    dropShadow:SetPoint("TOPLEFT", -7, 7)
    dropShadow:SetPoint("BOTTOMRIGHT", 7, -7)
    dropShadow:SetTexture(JugoUI.Skin:Tex("unitframe", "shadow"))
    dropShadow:SetVertexColor(0, 0, 0, 0.6)
    frame.dropShadow = dropShadow

    -- Glossy gradient panel background + crisp 1px definition border
    frame:SetBackdrop({
        bgFile = JugoUI.Skin:Tex("unitframe", "panel"),
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(0.05, 0.055, 0.065, 0.97)
    frame:SetBackdropBorderColor(0, 0, 0, 0.9)

    -- Subtle ElvUI-style mouseover highlight. Driven natively by the button (no
    -- OnEnter/OnLeave script -> no conflict with the secure unit handlers).
    local hoverHL = frame:CreateTexture(nil, "OVERLAY")
    hoverHL:SetAllPoints(frame)
    hoverHL:SetColorTexture(1, 1, 1, 0.08)
    hoverHL:SetBlendMode("ADD")
    if not (self.db and self.db.mouseoverHighlight == false) then
        frame:SetHighlightTexture(hoverHL)
    end
    frame.hoverHL = hoverHL

    -- ===== "JugoUI Signature" layout =====
    -- Portrait LEFT (full body height) with cinematic bottom vignette and glass
    -- edge, class-colored top accent line that fades out to the right, a colored
    -- divider between portrait and bars, bold name top-left, big health value
    -- right, thin full-width power bar at the bottom, faction emblem hanging off
    -- the right edge. Toggles: circularPortrait (round portrait), accentStripe.
    local roundPortrait = self.db and self.db.circularPortrait == true
    local TOP_ACCENT = 3
    local POWER_H    = math.max(5, math.floor(height * 0.14))
    local bodyH      = height - 2 - TOP_ACCENT - POWER_H
    local pW         = hasPortrait and bodyH or 0
    local bodyLeft   = hasPortrait and (1 + pW + 2) or 1

    -- Font sizes scale with the frame height (so ToT stays readable)
    local nameFS  = math.min(14, math.max(10, math.floor(height * 0.24)))
    local levelFS = math.min(11, math.max(9,  math.floor(height * 0.18 + 0.5)))
    local hpFS    = math.min(18, math.max(12, math.floor(height * 0.30)))
    local pwFS    = math.min(10, math.max(8,  math.floor(height * 0.17)))

    -- Class/theme accent line across the top, fading toward the right
    local accentStripe = frame:CreateTexture(nil, "ARTWORK", nil, 4)
    accentStripe:SetPoint("TOPLEFT", 1, -1)
    accentStripe:SetPoint("TOPRIGHT", -1, -1)
    accentStripe:SetHeight(TOP_ACCENT)
    accentStripe:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(accentStripe, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.12)
    accentStripe:SetShown(useAccent)
    frame.accentStripe = accentStripe

    -- ===== Portrait block (LEFT, full body height) =====
    if hasPortrait then
        local portraitFrame = CreateFrame("Frame", nil, frame)
        portraitFrame:SetSize(pW, bodyH)
        portraitFrame:SetPoint("TOPLEFT", 1, -(1 + TOP_ACCENT))
        if portraitFrame.SetFrameLevel then portraitFrame:SetFrameLevel(frame:GetFrameLevel() + 5) end
        frame.portraitFrame = portraitFrame

        -- Dark backing
        local portraitBgTex = portraitFrame:CreateTexture(nil, "BACKGROUND")
        portraitBgTex:SetAllPoints()
        portraitBgTex:SetColorTexture(0.045, 0.05, 0.06, 1)
        if roundPortrait and portraitBgTex.SetMask then pcall(portraitBgTex.SetMask, portraitBgTex, CIRCLE_MASK) end
        frame.portraitBgTex = portraitBgTex

        -- Transparent frame kept for compatibility (UpdatePortrait references it)
        local portraitBg = CreateFrame("Frame", nil, portraitFrame, "BackdropTemplate")
        portraitBg:SetAllPoints()
        portraitBg:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
        portraitBg:SetBackdropColor(0, 0, 0, 0)
        frame.portraitBg = portraitBg

        local portrait = portraitFrame:CreateTexture(nil, "ARTWORK")
        portrait:SetAllPoints()
        if roundPortrait and portrait.SetMask then
            pcall(portrait.SetMask, portrait, CIRCLE_MASK)
        else
            portrait:SetTexCoord(0.10, 0.90, 0.10, 0.90)
        end
        frame.portrait = portrait

        local classIcon = portraitFrame:CreateTexture(nil, "ARTWORK")
        classIcon:SetAllPoints()
        classIcon:SetTexture(roundPortrait and "Interface\\TargetingFrame\\UI-Classes-Circles"
            or "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        classIcon:Hide()
        frame.classIcon = classIcon

        local portraitModel = CreateFrame("PlayerModel", nil, portraitFrame)
        portraitModel:SetAllPoints()
        -- 3D models render BLACK when the camera/zoom is set before the model
        -- finished loading -- re-apply the portrait camera once it's ready.
        portraitModel:SetScript("OnModelLoaded", function(m)
            pcall(m.SetPortraitZoom, m, 1)
            if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1) end
        end)
        portraitModel:Hide()
        frame.portraitModel = portraitModel

        -- Cinematic vignette: the portrait fades into the frame at the bottom
        local vignette = portraitFrame:CreateTexture(nil, "OVERLAY", nil, 2)
        vignette:SetPoint("BOTTOMLEFT", 0, 0)
        vignette:SetPoint("BOTTOMRIGHT", 0, 0)
        vignette:SetHeight(math.max(8, math.floor(bodyH * 0.42)))
        vignette:SetTexture("Interface\\Buttons\\WHITE8X8")
        JugoUI.Util.SetGradient(vignette, "VERTICAL", 0, 0, 0, 0.55, 0, 0, 0, 0)
        frame.portraitVignette = vignette

        -- Glass edge across the portrait top
        local pGlass = portraitFrame:CreateTexture(nil, "OVERLAY", nil, 3)
        pGlass:SetPoint("TOPLEFT", 0, 0)
        pGlass:SetPoint("TOPRIGHT", 0, 0)
        pGlass:SetHeight(1)
        pGlass:SetColorTexture(1, 1, 1, 0.14)

        -- Colored divider between portrait and bars (recolored per unit color,
        -- reusing the portraitRing field UpdateHealth already recolors)
        local divider = frame:CreateTexture(nil, "ARTWORK", nil, 4)
        divider:SetPoint("TOPLEFT", portraitFrame, "TOPRIGHT", 0, 0)
        divider:SetPoint("BOTTOMLEFT", portraitFrame, "BOTTOMRIGHT", 0, 0)
        divider:SetWidth(2)
        divider:SetColorTexture(tr, tg, tb, 0.9)
        divider:SetShown(useAccent)
        frame.portraitRing = divider
    end

    -- ===== Health bar (right of the portrait, fills the body) =====
    local healthBg = CreateFrame("Frame", nil, frame)
    healthBg:SetPoint("TOPLEFT", frame, "TOPLEFT", bodyLeft, -(1 + TOP_ACCENT))
    healthBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1 + POWER_H)
    frame.healthBg = healthBg

    local healthBgTex = healthBg:CreateTexture(nil, "BACKGROUND")
    healthBgTex:SetAllPoints()
    healthBgTex:SetColorTexture(0.07, 0.07, 0.09, 0.95)
    frame.healthBgTex = healthBgTex

    local healthBar = CreateFrame("StatusBar", nil, healthBg)
    healthBar:SetAllPoints()
    healthBar:SetStatusBarTexture(JugoUI.Skin:Tex("unitframe", "healthFill"))
    healthBar:SetStatusBarColor(0.2, 0.8, 0.3)
    healthBar:SetMinMaxValues(0, 1)
    healthBar:SetValue(1)
    frame.healthBar = healthBar

    -- Custom depth: light from above, shade below (3D bar feel)
    local healthGrad = healthBar:CreateTexture(nil, "ARTWORK", nil, 1)
    healthGrad:SetAllPoints()
    healthGrad:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(healthGrad, "VERTICAL", 1, 1, 1, 0.10, 0, 0, 0, 0.42)
    frame.healthGrad = healthGrad

    local healthShine = healthBar:CreateTexture(nil, "OVERLAY", nil, 1)
    healthShine:SetPoint("TOPLEFT", 0, 0)
    healthShine:SetPoint("TOPRIGHT", 0, 0)
    healthShine:SetHeight(math.max(4, math.floor(bodyH * 0.42)))
    healthShine:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(healthShine, "VERTICAL", 1, 1, 1, 0.16, 1, 1, 1, 0)
    frame.healthShine = healthShine

    -- Bright spark riding the fill edge
    local healthSpark = healthBar:CreateTexture(nil, "OVERLAY", nil, 2)
    healthSpark:SetSize(12, bodyH + 6)
    healthSpark:SetPoint("CENTER", healthBar:GetStatusBarTexture(), "RIGHT", 0, 0)
    healthSpark:SetTexture(JugoUI.Skin:Tex("unitframe", "spark"))
    healthSpark:SetBlendMode("ADD")
    healthSpark:SetVertexColor(1, 1, 1, 0.6)
    frame.healthSpark = healthSpark

    -- Glass edge along the top of the health bar
    local healthTopLine = healthBar:CreateTexture(nil, "OVERLAY", nil, 3)
    healthTopLine:SetPoint("TOPLEFT", 0, 0)
    healthTopLine:SetPoint("TOPRIGHT", 0, 0)
    healthTopLine:SetHeight(1)
    healthTopLine:SetColorTexture(1, 1, 1, 0.18)
    frame.healthTopLine = healthTopLine

    -- Heal-prediction overlay: incoming heals (green) then absorb shield (white
    -- stripes), drawn on top of the fill from the current-health edge rightward.
    local healPred = healthBar:CreateTexture(nil, "ARTWORK", nil, 2)
    healPred:SetTexture("Interface\\Buttons\\WHITE8X8")
    healPred:SetVertexColor(0.2, 0.9, 0.35, 0.35)
    healPred:Hide()
    frame.healPredTex = healPred

    local absorbTex = healthBar:CreateTexture(nil, "ARTWORK", nil, 3)
    absorbTex:SetTexture("Interface\\Buttons\\WHITE8X8")
    absorbTex:SetVertexColor(0.75, 0.85, 1, 0.45)
    absorbTex:Hide()
    frame.absorbTex = absorbTex

    -- Thin bright line at the leading edge of an absorb (Blizzard-style)
    local absorbEdge = healthBar:CreateTexture(nil, "OVERLAY", nil, 4)
    absorbEdge:SetTexture("Interface\\Buttons\\WHITE8X8")
    absorbEdge:SetVertexColor(1, 1, 1, 0.8)
    absorbEdge:SetBlendMode("ADD")
    absorbEdge:SetWidth(2)
    absorbEdge:Hide()
    frame.absorbEdge = absorbEdge

    -- Heal-absorb (e.g. Necrotic Wound / Brittle): healing that is blocked. Drawn
    -- as a dark/red overlay on the RIGHT part of the current health fill, since
    -- incoming healing has to eat through it first.
    local healAbsorbTex = healthBar:CreateTexture(nil, "ARTWORK", nil, 4)
    healAbsorbTex:SetTexture("Interface\\Buttons\\WHITE8X8")
    healAbsorbTex:SetVertexColor(0.6, 0.1, 0.12, 0.55)
    healAbsorbTex:Hide()
    frame.healAbsorbTex = healAbsorbTex

    -- ===== Power bar (thin, full width, at the very bottom) =====
    local powerBg = CreateFrame("Frame", nil, frame)
    powerBg:SetPoint("BOTTOMLEFT", 1, 1)
    powerBg:SetPoint("BOTTOMRIGHT", -1, 1)
    powerBg:SetHeight(POWER_H)
    frame.powerBg = powerBg

    local powerBgTex = powerBg:CreateTexture(nil, "BACKGROUND")
    powerBgTex:SetAllPoints()
    powerBgTex:SetColorTexture(0.04, 0.04, 0.06, 0.95)
    frame.powerBgTex = powerBgTex

    local powerBar = CreateFrame("StatusBar", nil, powerBg)
    powerBar:SetAllPoints()
    powerBar:SetStatusBarTexture(JugoUI.Skin:Tex("unitframe", "powerFill"))
    powerBar:SetStatusBarColor(0.2, 0.4, 0.8)
    powerBar:SetMinMaxValues(0, 1)
    powerBar:SetValue(1)
    frame.powerBar = powerBar

    local powerShine = powerBar:CreateTexture(nil, "OVERLAY", nil, 1)
    powerShine:SetPoint("TOPLEFT", 0, 0)
    powerShine:SetPoint("TOPRIGHT", 0, 0)
    powerShine:SetHeight(math.max(2, math.floor(POWER_H * 0.5)))
    powerShine:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(powerShine, "VERTICAL", 1, 1, 1, 0.18, 1, 1, 1, 0)
    frame.powerShine = powerShine

    -- ===== Text overlay (above everything, keeps text crisp) =====
    local textOverlay = CreateFrame("Frame", nil, frame)
    textOverlay:SetPoint("TOPLEFT", healthBar, "TOPLEFT", 0, 0)
    textOverlay:SetPoint("BOTTOMRIGHT", healthBar, "BOTTOMRIGHT", 0, 0)
    if textOverlay.SetFrameLevel then textOverlay:SetFrameLevel(frame:GetFrameLevel() + 10) end
    frame.textOverlay = textOverlay

    -- Big health value (right side, slightly high)
    local healthText = textOverlay:CreateFontString(nil, "OVERLAY")
    healthText:SetFont("Fonts\\FRIZQT__.TTF", hpFS, "OUTLINE")
    healthText:SetPoint("TOPRIGHT", -8, -3)
    healthText:SetJustifyH("RIGHT")
    healthText:SetTextColor(1, 1, 1)
    healthText:SetShadowOffset(1, -1)
    healthText:SetShadowColor(0, 0, 0, 1)
    frame.healthText = healthText

    -- Small percent line under the big value
    local healthSubText = textOverlay:CreateFontString(nil, "OVERLAY")
    healthSubText:SetFont("Fonts\\FRIZQT__.TTF", math.max(9, hpFS - 6), "OUTLINE")
    healthSubText:SetPoint("TOPRIGHT", healthText, "BOTTOMRIGHT", 0, -1)
    healthSubText:SetJustifyH("RIGHT")
    healthSubText:SetTextColor(0.75, 1, 0.78)
    healthSubText:SetShadowOffset(1, -1)
    healthSubText:SetShadowColor(0, 0, 0, 1)
    frame.healthSubText = healthSubText

    -- Name (bold, top-left, truncates before it can touch the health value)
    local nameText = textOverlay:CreateFontString(nil, "OVERLAY")
    nameText:SetFont(JugoUI.Util.NAME_FONT, nameFS, "OUTLINE")
    nameText:SetPoint("TOPLEFT", 6, -4)
    nameText:SetPoint("RIGHT", healthText, "LEFT", -8, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(false)
    nameText:SetShadowOffset(1, -1)
    nameText:SetShadowColor(0, 0, 0, 1)
    frame.nameText = nameText

    -- Level (under the name, themed)
    local levelText = textOverlay:CreateFontString(nil, "OVERLAY")
    levelText:SetFont("Fonts\\FRIZQT__.TTF", levelFS, "OUTLINE")
    levelText:SetPoint("TOPLEFT", 6, -(4 + nameFS + 3))
    levelText:SetTextColor(tr, tg, tb)
    levelText:SetShadowOffset(1, -1)
    levelText:SetShadowColor(0, 0, 0, 1)
    frame.levelText = levelText

    -- Power value (right, on the bottom power bar)
    local powerText = textOverlay:CreateFontString(nil, "OVERLAY")
    powerText:SetFont("Fonts\\FRIZQT__.TTF", pwFS, "OUTLINE")
    powerText:SetPoint("RIGHT", powerBar, "RIGHT", -5, 0)
    powerText:SetTextColor(0.82, 0.86, 1)
    powerText:SetShadowOffset(1, -1)
    powerText:SetShadowColor(0, 0, 0, 1)
    frame.powerText = powerText

    -- Threat text (bottom-left of the bar area)
    local threatText = textOverlay:CreateFontString(nil, "OVERLAY")
    threatText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    threatText:SetPoint("BOTTOMLEFT", 6, 2)
    threatText:SetTextColor(1, 0.6, 0)
    threatText:SetShadowOffset(1, -1)
    threatText:SetShadowColor(0, 0, 0, 1)
    threatText:Hide()
    frame.threatText = threatText

    -- Faction emblem hanging off the right edge (like the reference)
    local factionIcon = textOverlay:CreateTexture(nil, "OVERLAY", nil, 4)
    factionIcon:SetSize(math.max(16, math.floor(height * 0.36)), math.max(16, math.floor(height * 0.36)))
    factionIcon:SetPoint("CENTER", frame, "RIGHT", 2, 0)
    factionIcon:Hide()
    frame.factionIcon = factionIcon

    -- Enemy spec badge (arena): small spec icon in the top-left corner. Shows
    -- which spec the target/focus is at a glance (target/focus frames only).
    local specSize = math.max(14, math.floor(height * 0.34))
    local specIcon = textOverlay:CreateTexture(nil, "OVERLAY", nil, 5)
    specIcon:SetSize(specSize, specSize)
    specIcon:SetPoint("TOPLEFT", frame.portraitFrame or frame, "TOPLEFT", 1, -1)
    specIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    specIcon:Hide()
    frame.specIcon = specIcon
    local specBorder = textOverlay:CreateTexture(nil, "OVERLAY", nil, 4)
    specBorder:SetPoint("TOPLEFT", specIcon, "TOPLEFT", -1, 1)
    specBorder:SetPoint("BOTTOMRIGHT", specIcon, "BOTTOMRIGHT", 1, -1)
    specBorder:SetColorTexture(0, 0, 0, 0.85)
    specBorder:Hide()
    frame.specBorder = specBorder

    -- Rare star indicator (over the portrait)
    if hasPortrait then
        local rareIndicator = frame:CreateTexture(nil, "OVERLAY")
        rareIndicator:SetSize(16, 16)
        rareIndicator:SetPoint("CENTER", frame.portraitFrame, "TOP", 0, 3)
        rareIndicator:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Rare-Star")
        rareIndicator:Hide()
        frame.rareIndicator = rareIndicator
    end

    -- Boss/Elite skull icon (in the header, left of the level)
    local skullIcon = frame:CreateTexture(nil, "OVERLAY")
    skullIcon:SetSize(14, 14)
    skullIcon:SetPoint("RIGHT", frame.levelText, "LEFT", -3, 0)
    skullIcon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    skullIcon:Hide()
    frame.skullIcon = skullIcon

    -- Castbar for target/focus (BELOW the frame, not inside)
    if hasCastBar then
        self:CreateUnitCastBar(frame, unit, width)
    end

    -- Aura containers for target/focus (BOTH buffs and debuffs)
    if unit == "target" or unit == "focus" then
        local auraSettings = self:GetAuraSettings(unit)
        local containerWidth = auraSettings.perRow * (auraSettings.buffSize + 2)
        local containerHeight = 80

        -- Create movable buff container
        local buffMover = self:CreateAuraContainer(frame, unit, false, containerWidth, containerHeight)
        if not (self.db.auraPositions and self.db.auraPositions[unit .. "Buffs"]) then
            buffMover:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", hasPortrait and 46 or 0, -26)
        end
        frame.buffMover = buffMover

        -- Actual buff container inside mover
        local buffContainer = CreateFrame("Frame", nil, buffMover)
        buffContainer:SetAllPoints()
        frame.buffContainer = buffContainer
        frame.buffIcons = {}

        -- Create buff icon pool
        local maxBuffPool = auraSettings.maxBuffs
        for i = 1, maxBuffPool do
            local icon = self:CreateAuraIcon(buffContainer, auraSettings.buffSize, false)
            icon:Hide()
            frame.buffIcons[i] = icon
        end

        -- Create movable debuff container
        local debuffMover = self:CreateAuraContainer(frame, unit, true, containerWidth, containerHeight)
        if not (self.db.auraPositions and self.db.auraPositions[unit .. "Debuffs"]) then
            debuffMover:SetPoint("TOPLEFT", buffMover, "BOTTOMLEFT", 0, -4)
        end
        frame.debuffMover = debuffMover

        -- Actual debuff container inside mover
        local debuffContainer = CreateFrame("Frame", nil, debuffMover)
        debuffContainer:SetAllPoints()
        frame.debuffContainer = debuffContainer
        frame.debuffIcons = {}

        -- Create debuff icon pool
        local maxDebuffPool = auraSettings.maxDebuffs
        for i = 1, maxDebuffPool do
            local icon = self:CreateAuraIcon(debuffContainer, auraSettings.debuffSize, true)
            icon:Hide()
            frame.debuffIcons[i] = icon
        end

        -- Store mover references
        self.auraMovers = self.auraMovers or {}
        self.auraMovers[unit .. "Buffs"] = buffMover
        self.auraMovers[unit .. "Debuffs"] = debuffMover
    end

    -- Aura containers for player frame
    if unit == "player" then
        local auraSettings = self:GetAuraSettings(unit)
        local containerWidth = auraSettings.perRow * (auraSettings.buffSize + 2)
        local containerHeight = 50

        -- Create movable buff container (above player frame)
        local buffMover = self:CreateAuraContainer(frame, unit, false, containerWidth, containerHeight)
        if not (self.db.auraPositions and self.db.auraPositions[unit .. "Buffs"]) then
            buffMover:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", hasPortrait and 46 or 0, 20)
        end
        frame.buffMover = buffMover

        -- Actual buff container
        local buffContainer = CreateFrame("Frame", nil, buffMover)
        buffContainer:SetAllPoints()
        frame.buffContainer = buffContainer
        frame.buffIcons = {}

        for i = 1, auraSettings.maxBuffs do
            local icon = self:CreateAuraIcon(buffContainer, auraSettings.buffSize, false)
            icon:Hide()
            frame.buffIcons[i] = icon
        end

        -- Create movable debuff container (above buffs)
        local debuffMover = self:CreateAuraContainer(frame, unit, true, containerWidth, containerHeight)
        if not (self.db.auraPositions and self.db.auraPositions[unit .. "Debuffs"]) then
            debuffMover:SetPoint("BOTTOMLEFT", buffMover, "TOPLEFT", 0, 4)
        end
        frame.debuffMover = debuffMover

        -- Actual debuff container
        local debuffContainer = CreateFrame("Frame", nil, debuffMover)
        debuffContainer:SetAllPoints()
        frame.debuffContainer = debuffContainer
        frame.debuffIcons = {}

        for i = 1, auraSettings.maxDebuffs do
            local icon = self:CreateAuraIcon(debuffContainer, auraSettings.debuffSize, true)
            icon:Hide()
            frame.debuffIcons[i] = icon
        end

        -- Store mover references
        self.auraMovers = self.auraMovers or {}
        self.auraMovers[unit .. "Buffs"] = buffMover
        self.auraMovers[unit .. "Debuffs"] = debuffMover
    end

    -- Tooltip
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetUnit(unit)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Make movable
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if not InCombatLockdown() then self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        if InCombatLockdown() then return end
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        UnitFrames.db.positions = UnitFrames.db.positions or {}
        UnitFrames.db.positions[unit] = {point, relPoint, x, y}
    end)

    -- Ornate painted border overlay (no-op until painted hollow art + flag)
    JugoUI.Skin:AddBorderOverlay(frame, "unitframe", 0)

    self.frames[unit] = frame
    self:ApplyBarStyle(frame)  -- flat / glossy bar look per the global toggle
    return frame
end

-- Create unit castbar (BELOW the unit frame)
function UnitFrames:CreateUnitCastBar(frame, unit, width)
    -- Get saved size from db or use defaults
    local savedWidth = self.db.castbarWidth and self.db.castbarWidth[unit]
    local savedHeight = self.db.castbarHeight and self.db.castbarHeight[unit]
    local castWidth = savedWidth or width
    local castHeight = savedHeight or ((unit == "focus") and 20 or 18)

    local tr, tg, tb, ta = GetThemeColor()

    local castBg = CreateFrame("Frame", "JugoUI_" .. unit .. "_CastBar", UIParent, "BackdropTemplate")
    castBg:SetSize(castWidth, castHeight)

    -- Restore saved position or default below unit frame
    local savedPos = self.db.castbarPositions and self.db.castbarPositions[unit]
    if savedPos then
        castBg:SetPoint(savedPos[1], UIParent, savedPos[2], savedPos[3], savedPos[4])
    else
        castBg:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 46, -2)
    end

    castBg:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    castBg:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    castBg:SetBackdropBorderColor(tr, tg, tb, 0.8)
    castBg:SetFrameStrata("MEDIUM")
    castBg:Hide()
    frame.castBg = castBg

    -- Make castbar movable
    castBg:SetMovable(true)
    castBg:EnableMouse(true)
    castBg:SetResizable(true)
    castBg:RegisterForDrag("LeftButton")
    castBg:SetScript("OnDragStart", function(self)
        if not InCombatLockdown() and UnitFrames.castbarsUnlocked then
            self:StartMoving()
        end
    end)
    castBg:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        UnitFrames.db.castbarPositions = UnitFrames.db.castbarPositions or {}
        UnitFrames.db.castbarPositions[unit] = {point, relPoint, x, y}
    end)

    -- Add resize handle
    local resizeHandle = CreateFrame("Button", nil, castBg)
    resizeHandle:SetSize(12, 12)
    resizeHandle:SetPoint("BOTTOMRIGHT", 0, 0)
    resizeHandle:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeHandle:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeHandle:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeHandle:Hide()
    castBg.resizeHandle = resizeHandle

    resizeHandle:SetScript("OnMouseDown", function(self)
        if UnitFrames.castbarsUnlocked then
            castBg:StartSizing("BOTTOMRIGHT")
        end
    end)
    resizeHandle:SetScript("OnMouseUp", function(self)
        castBg:StopMovingOrSizing()
        -- Save new size
        UnitFrames.db.castbarWidth = UnitFrames.db.castbarWidth or {}
        UnitFrames.db.castbarHeight = UnitFrames.db.castbarHeight or {}
        UnitFrames.db.castbarWidth[unit] = castBg:GetWidth()
        UnitFrames.db.castbarHeight[unit] = castBg:GetHeight()
    end)

    castBg:SetResizeBounds(100, 14, 400, 40)

    -- Handle resize to update icon size
    castBg:SetScript("OnSizeChanged", function(self, w, h)
        if frame.castIcon then
            frame.castIcon:SetSize(h, h)
        end
    end)

    local castBar = CreateFrame("StatusBar", nil, castBg)
    castBar:SetPoint("TOPLEFT", 1, -1)
    castBar:SetPoint("BOTTOMRIGHT", -1, 1)
    castBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    castBar:SetStatusBarColor(1, 0.7, 0)
    castBar:SetMinMaxValues(0, 1)
    castBar:SetValue(0)
    frame.castBar = castBar

    -- Bigger font for better visibility
    local castName = castBar:CreateFontString(nil, "OVERLAY")
    castName:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    castName:SetPoint("LEFT", 3, 0)
    castName:SetTextColor(1, 1, 1)
    frame.castName = castName

    local castTime = castBar:CreateFontString(nil, "OVERLAY")
    castTime:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    castTime:SetPoint("RIGHT", -3, 0)
    castTime:SetTextColor(1, 1, 1)
    frame.castTime = castTime

    -- Icon
    local castIcon = castBg:CreateTexture(nil, "ARTWORK")
    castIcon:SetSize(castHeight, castHeight)
    castIcon:SetPoint("RIGHT", castBg, "LEFT", -2, 0)
    castIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.castIcon = castIcon

    -- Shield for uninterruptible
    local shield = castBg:CreateTexture(nil, "OVERLAY")
    shield:SetSize(12, 12)
    shield:SetPoint("LEFT", castBg, "RIGHT", 2, 0)
    shield:SetTexture("Interface\\CastingBar\\UI-CastingBar-Arena-Shield")
    shield:Hide()
    frame.castShield = shield

    -- OnUpdate for casting
    castBg:SetScript("OnUpdate", function(self, elapsed)
        if not frame.isCasting and not frame.isChanneling then return end
        -- Secret enemy cast times (arena/M+) are driven by SetTimerDuration; skip math.
        if not frame.castStart or not frame.castDuration then return end

        local now = GetTime()

        if frame.isCasting then
            local progress = (now - frame.castStart) / frame.castDuration
            if progress >= 1 then
                castBar:SetValue(1)
                self:Hide()
                frame.isCasting = false
            else
                castBar:SetValue(progress)
                frame.castTime:SetText(format("%.1f", frame.castEnd - now))
            end
        elseif frame.isChanneling then
            local progress = (frame.castEnd - now) / frame.castDuration
            if progress <= 0 then
                castBar:SetValue(0)
                self:Hide()
                frame.isChanneling = false
            else
                castBar:SetValue(progress)
                frame.castTime:SetText(format("%.1f", frame.castEnd - now))
            end
        end
    end)
end

-- Start cast for unit
function UnitFrames:StartCast(unit)
    local frame = self.frames[unit]
    if not frame or not frame.castBg then return end

    local name, text, texture, startTime, endTime, isTradeSkill, castID, notInterruptible, spellID
    local channeling = false

    name, text, texture, startTime, endTime, isTradeSkill, castID, notInterruptible, spellID = UnitCastingInfo(unit)

    if not name then
        name, text, texture, startTime, endTime, isTradeSkill, notInterruptible, spellID = UnitChannelInfo(unit)
        channeling = true
    end

    if not name then
        frame.castBg:Hide()
        return
    end

    frame.castIcon:SetTexture(texture)
    frame.castName:SetText(name)
    if Util.IsSecret(startTime) or Util.IsSecret(endTime) then
        -- Enemy cast times are secret (arena/M+): drive via the secure timer.
        frame.castStart, frame.castEnd, frame.castDuration = nil, nil, nil
        local dur = channeling and (UnitChannelDuration and UnitChannelDuration(unit))
                              or (UnitCastingDuration and UnitCastingDuration(unit))
        if dur and frame.castBar.SetTimerDuration then
            frame.castBar:SetTimerDuration(dur, 1, channeling and 1 or 0)
        end
        if frame.castTime then frame.castTime:SetText("") end
    else
        frame.castStart = startTime / 1000
        frame.castEnd = endTime / 1000
        frame.castDuration = frame.castEnd - frame.castStart
    end

    if channeling then
        frame.castBar:SetStatusBarColor(0, 0.7, 1)
        frame.isChanneling = true
        frame.isCasting = false
        if frame.castStart then frame.castBar:SetValue(1) end
    else
        frame.castBar:SetStatusBarColor(1, 0.7, 0)
        frame.isCasting = true
        frame.isChanneling = false
        if frame.castStart then frame.castBar:SetValue(0) end
    end

    if notInterruptible then
        frame.castShield:Show()
        frame.castBg:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    else
        frame.castShield:Hide()
        frame.castBg:SetBackdropBorderColor(0.1, 0.1, 0.12, 1)
    end

    frame.castBg:Show()
end

-- Stop cast
function UnitFrames:StopCast(unit)
    local frame = self.frames[unit]
    if not frame or not frame.castBg then return end

    frame.isCasting = false
    frame.isChanneling = false
    frame.castBg:Hide()
end

-- Update cast
function UnitFrames:UpdateCast(unit)
    self:StartCast(unit)
end

-- Update castbar for unit
function UnitFrames:UpdateCastBar(unit)
    local frame = self.frames[unit]
    if not frame then return end

    if UnitCastingInfo(unit) or UnitChannelInfo(unit) then
        self:StartCast(unit)
    else
        self:StopCast(unit)
    end
end

-- Create player frame
function UnitFrames:CreatePlayerFrame()
    -- Get saved frame size
    local sizeDB = self.db.frameSize and self.db.frameSize.player or {}
    local frameWidth = sizeDB.width or 220
    local frameHeight = sizeDB.height or 55
    -- Account for portrait being included in CreateBaseFrame
    local barWidth = frameWidth - 46 - 4 -- portrait size + padding
    local frame = self:CreateBaseFrame("player", barWidth, frameHeight, true, false)

    local pos = self.db.positions and self.db.positions.player
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        frame:SetPoint("BOTTOM", UIParent, "BOTTOM", -200, 280)
    end

    -- Combat indicator
    local combat = frame:CreateTexture(nil, "OVERLAY")
    combat:SetSize(14, 14)
    combat:SetPoint("BOTTOMLEFT", frame.portraitBg or frame, "BOTTOMLEFT", -2, -2)
    combat:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    combat:SetTexCoord(0.5, 1, 0, 0.5)
    combat:Hide()
    frame.combatIcon = combat

    -- Resting indicator
    local resting = frame:CreateTexture(nil, "OVERLAY")
    resting:SetSize(12, 12)
    resting:SetPoint("TOPLEFT", frame.portraitBg or frame, "TOPLEFT", -2, 2)
    resting:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    resting:SetTexCoord(0, 0.5, 0, 0.5)
    resting:Hide()
    frame.restingIcon = resting

    -- Class resources (ABOVE the player frame with proper spacing)
    self:CreateClassResources(frame)

    -- Alternate mana bar for specs that use mana as secondary resource (Balance Druid, etc.)
    self:CreateAlternateManaBar(frame)

    -- Cooldown trackers (racial, trinket, PvP insignia)
    -- Cooldown trackers (racial/PvP-trinket) REMOVED: duplicate of the
    -- frame-anchored Trinket tracker in Modules/PvP/Trinkets.lua.
    -- self:CreateCooldownTrackers(frame)

    -- Events
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:RegisterEvent("PLAYER_UPDATE_RESTING")
    frame:SetScript("OnEvent", function(self, event)
        if event == "PLAYER_REGEN_DISABLED" then
            if self.combatIcon then self.combatIcon:Show() end
        elseif event == "PLAYER_REGEN_ENABLED" then
            if self.combatIcon then self.combatIcon:Hide() end
        elseif event == "PLAYER_UPDATE_RESTING" then
            if self.restingIcon then
                self.restingIcon:SetShown(IsResting())
            end
        end
    end)

    frame:Show()
    self:UpdateFrame("player")
    self:UpdateClassResources()
    self:UpdateTotemBar()
end

-- Class-power accent colors. (The old ClassResources/*.tga art was blank
-- placeholders -- that's why the pips looked "missing". We now draw clean
-- colored segments instead, which also work with secret values in combat.)
local CLASS_POWER_COLOR = {
    ROGUE       = { 0.95, 0.86, 0.32 }, -- combo gold
    DRUID       = { 0.96, 0.55, 0.20 }, -- combo orange
    PALADIN     = { 0.96, 0.91, 0.56 }, -- holy power
    WARLOCK     = { 0.64, 0.46, 0.96 }, -- soul shard purple
    MONK        = { 0.30, 0.96, 0.78 }, -- chi jade
    MAGE        = { 0.42, 0.71, 0.99 }, -- arcane blue
    EVOKER      = { 0.25, 0.86, 0.93 }, -- essence cyan
    DEATHKNIGHT = { 0.83, 0.22, 0.27 }, -- rune red
}

-- Build the class-power display: a clean segmented bar (filled via SetBarValue,
-- which accepts secret values, so it keeps working in arena/M+/raids) plus, for
-- Death Knights, six discrete rune pips with individual recharge cooldowns.
-- Also builds the totem bar above it.
local STATUS_TEX = (JugoUI.Skin and JugoUI.Skin:Tex("classpower", "fill"))
    or "Interface\\Buttons\\WHITE8X8"

function UnitFrames:CreateClassResources(frame)
    local _, class = UnitClass("player")
    local color = CLASS_POWER_COLOR[class] or { GetThemeColor() }

    local container = CreateFrame("Frame", nil, frame)
    container:SetPoint("BOTTOM", frame, "TOP", 0, 4)
    container:SetSize(frame:GetWidth(), 16)
    frame.classPower = { container = container, color = color, pips = {}, runes = {} }

    -- DISCRETE pips, one per resource point (Holy Power / Soul Shards / Combo
    -- Points / Chi / Essence). Secret-safe trick: every pip is its own
    -- StatusBar with min/max = (i-1, i) -- SetValue accepts the (secret)
    -- current power and the bar clamps itself to full/empty. No comparisons.
    for i = 1, 7 do
        local pip = CreateFrame("Frame", nil, container, "BackdropTemplate")
        pip:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        pip:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
        pip:SetBackdropBorderColor(0, 0, 0, 0.95)

        local bar = CreateFrame("StatusBar", nil, pip)
        bar:SetPoint("TOPLEFT", 1, -1)
        bar:SetPoint("BOTTOMRIGHT", -1, 1)
        bar:SetStatusBarTexture(STATUS_TEX)
        bar:SetStatusBarColor(color[1], color[2], color[3])
        bar:SetMinMaxValues(i - 1, i)
        bar:SetValue(0)
        pip.bar = bar

        local glass = bar:CreateTexture(nil, "OVERLAY", nil, 2)
        glass:SetPoint("TOPLEFT", 0, 0)
        glass:SetPoint("TOPRIGHT", 0, 0)
        glass:SetHeight(6)
        glass:SetTexture("Interface\\Buttons\\WHITE8X8")
        JugoUI.Util.SetGradient(glass, "VERTICAL", 1, 1, 1, 0.30, 1, 1, 1, 0)

        pip:Hide()
        frame.classPower.pips[i] = pip
    end

    -- Death Knight rune pips (runes recharge individually -> need cooldowns)
    for i = 1, 6 do
        local rune = CreateFrame("Frame", nil, container, "BackdropTemplate")
        rune:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
        rune:SetBackdropColor(0.10, 0.10, 0.13, 1)
        local fill = rune:CreateTexture(nil, "ARTWORK")
        fill:SetAllPoints()
        fill:SetTexture(STATUS_TEX)
        fill:SetVertexColor(color[1], color[2], color[3])
        rune.fill = fill
        local cd = CreateFrame("Cooldown", nil, rune, "CooldownFrameTemplate")
        cd:SetAllPoints()
        cd:SetDrawEdge(false)
        cd:SetSwipeColor(0, 0, 0, 0.72)
        if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
        rune.cd = cd
        rune:Hide()
        frame.classPower.runes[i] = rune
    end

    self:CreateTotemBar(frame)
end

-- Totem bar: up to MAX_TOTEMS icons with a recharge/duration cooldown sweep.
-- Auto-hides per-slot when no totem is active, so it costs nothing for classes
-- that don't summon totems.
function UnitFrames:CreateTotemBar(frame)
    local maxTotems = MAX_TOTEMS or 4
    local size = 22
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetSize(maxTotems * (size + 4) - 4, size)
    if frame.classPower and frame.classPower.container then
        bar:SetPoint("BOTTOM", frame.classPower.container, "TOP", 0, 4)
    else
        bar:SetPoint("BOTTOM", frame, "TOP", 0, 20)
    end
    frame.totemBar = { container = bar, icons = {} }

    for i = 1, maxTotems do
        local t = CreateFrame("Frame", nil, bar, "BackdropTemplate")
        t:SetSize(size, size)
        t:SetPoint("LEFT", bar, "LEFT", (i - 1) * (size + 4), 0)
        t:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
        t:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
        Util.CreateShadow(t, 3)
        local icon = t:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", -1, 1)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        t.icon = icon
        local cd = CreateFrame("Cooldown", nil, t, "CooldownFrameTemplate")
        cd:SetAllPoints(icon)
        cd:SetDrawEdge(false)
        if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
        t.cd = cd
        t:Hide()
        frame.totemBar.icons[i] = t
    end
end

-- Update class resources. Non-DK resources use a segmented StatusBar filled via
-- SetBarValue (secret-safe in combat); DK runes use per-pip recharge cooldowns.
function UnitFrames:UpdateClassResources()
    local frame = self.frames.player
    local cp = frame and frame.classPower
    if not cp then return end

    local _, class = UnitClass("player")
    local spec = GetSpecialization()

    local function hideAll() cp.container:Hide() end

    -- ---- Death Knight: discrete runes with individual recharge cooldowns ----
    if class == "DEATHKNIGHT" then
        cp.container:Show()
        for i = 1, 7 do cp.pips[i]:Hide() end
        local n = 6
        local w = (cp.container:GetWidth() - (n + 1) * 2) / n
        local h = cp.container:GetHeight() - 2
        for i = 1, n do
            local rune = cp.runes[i]
            rune:ClearAllPoints()
            rune:SetSize(w, h)
            rune:SetPoint("LEFT", cp.container, "LEFT", 2 + (i - 1) * (w + 2), 0)
            rune:Show()
            local start, duration, runeReady = GetRuneCooldown(i)
            if runeReady then
                if rune.cd.Clear then rune.cd:Clear() end
            elseif start and duration and duration > 0 then
                rune.cd:SetCooldown(start, duration)
            end
        end
        return
    end

    -- Non-DK: hide rune pips
    for i = 1, 6 do cp.runes[i]:Hide() end

    -- Resolve the resource power type for this class/spec
    local powerType, defMax
    if class == "ROGUE" or class == "DRUID" then
        powerType, defMax = Enum.PowerType.ComboPoints, 5
    elseif class == "PALADIN" then
        powerType, defMax = Enum.PowerType.HolyPower, 5
    elseif class == "MONK" and spec == 3 then
        powerType, defMax = Enum.PowerType.Chi, 5
    elseif class == "WARLOCK" then
        powerType, defMax = Enum.PowerType.SoulShards, 5
    elseif class == "MAGE" and spec == 1 then
        powerType, defMax = Enum.PowerType.ArcaneCharges, 4
    elseif class == "EVOKER" then
        powerType, defMax = Enum.PowerType.Essence, 6
    end

    if not powerType then hideAll(); return end

    -- Max pip count must be readable to lay out dividers. Druids/etc. report 0
    -- when the resource isn't usable in the current form -> hide entirely.
    local maxN = Util.Plain(UnitPowerMax("player", powerType))
    if not maxN or maxN <= 0 then
        if class == "DRUID" then hideAll(); return end
        maxN = defMax
    end

    cp.container:Show()

    -- Lay out maxN clearly separated pips; each pip clamps the (possibly
    -- secret) current power into its own (i-1, i) window -> full or empty,
    -- fully combat-safe with zero comparisons.
    local cur = UnitPower("player", powerType)
    local W = cp.container:GetWidth()
    local H = cp.container:GetHeight()
    local gap = 4
    local pipW = (W - (maxN - 1) * gap) / maxN
    for i = 1, 7 do
        local pip = cp.pips[i]
        if i <= maxN then
            pip:ClearAllPoints()
            pip:SetSize(pipW, H)
            pip:SetPoint("LEFT", cp.container, "LEFT", (i - 1) * (pipW + gap), 0)
            pip.bar:SetMinMaxValues(i - 1, i)
            pip.bar:SetValue(cur)
            pip.bar:SetStatusBarColor(cp.color[1], cp.color[2], cp.color[3])
            pip:Show()
        else
            pip:Hide()
        end
    end
end

-- Update the totem bar from GetTotemInfo (player's own totems -> non-secret).
function UnitFrames:UpdateTotemBar()
    local frame = self.frames.player
    if not frame or not frame.totemBar then return end
    local maxTotems = MAX_TOTEMS or 4
    for i = 1, maxTotems do
        local t = frame.totemBar.icons[i]
        if t then
            local haveTotem, _, startTime, duration, icon = GetTotemInfo(i)
            -- In tainted/restricted execution GetTotemInfo returns SECRET values.
            -- Never boolean-test or compare them. Plain() gives a readable copy or
            -- nil; SetTexture/SetCooldown both accept secret values directly.
            local hv = Util.Plain(haveTotem)
            local ic = Util.Plain(icon)
            if hv == false or (hv == nil and ic == nil) then
                t:Hide()
            else
                t.icon:SetTexture(icon)
                t.cd:SetCooldown(startTime, duration)
                t:Show()
            end
        end
    end
end

-- Create alternate mana bar and stagger bar for specs that need them
function UnitFrames:CreateAlternateManaBar(frame)
    local tr, tg, tb = GetThemeColor()

    -- Container for alternate mana bar (below power bar)
    local altManaContainer = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    altManaContainer:SetSize(frame:GetWidth() - 4, 10)
    altManaContainer:SetPoint("TOP", frame, "BOTTOM", 0, -2)
    altManaContainer:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    altManaContainer:SetBackdropColor(0.02, 0.02, 0.04, 0.95)
    altManaContainer:SetBackdropBorderColor(0.1, 0.1, 0.15, 1)
    altManaContainer:Hide()
    frame.altManaContainer = altManaContainer

    -- Mana bar
    local altManaBar = CreateFrame("StatusBar", nil, altManaContainer)
    altManaBar:SetPoint("TOPLEFT", 1, -1)
    altManaBar:SetPoint("BOTTOMRIGHT", -1, 1)
    altManaBar:SetStatusBarTexture(JugoUI.Media.textures.hqPowerBar or JugoUI.Media.textures.statusbar or "Interface\\Buttons\\WHITE8X8")
    altManaBar:SetStatusBarColor(0.0, 0.5, 1.0) -- Blue for mana
    altManaBar:SetMinMaxValues(0, 1)
    altManaBar:SetValue(1)
    frame.altManaBar = altManaBar

    -- Mana text
    local altManaText = altManaBar:CreateFontString(nil, "OVERLAY")
    altManaText:SetFont("Fonts\\FRIZQT__.TTF", 8, "OUTLINE")
    altManaText:SetPoint("CENTER")
    altManaText:SetTextColor(1, 1, 1)
    frame.altManaText = altManaText

    -- Stagger bar for Brewmaster Monk (below mana bar)
    local staggerContainer = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    staggerContainer:SetSize(frame:GetWidth() - 4, 10)
    staggerContainer:SetPoint("TOP", altManaContainer, "BOTTOM", 0, -2)
    staggerContainer:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    staggerContainer:SetBackdropColor(0.02, 0.02, 0.04, 0.95)
    staggerContainer:SetBackdropBorderColor(0.1, 0.1, 0.15, 1)
    staggerContainer:Hide()
    frame.staggerContainer = staggerContainer

    -- Stagger bar
    local staggerBar = CreateFrame("StatusBar", nil, staggerContainer)
    staggerBar:SetPoint("TOPLEFT", 1, -1)
    staggerBar:SetPoint("BOTTOMRIGHT", -1, 1)
    staggerBar:SetStatusBarTexture(JugoUI.Media.textures.hqPowerBar or JugoUI.Media.textures.statusbar or "Interface\\Buttons\\WHITE8X8")
    staggerBar:SetStatusBarColor(0.52, 1.0, 0.52)  -- Light green (low stagger)
    staggerBar:SetMinMaxValues(0, 1)
    staggerBar:SetValue(0)
    frame.staggerBar = staggerBar

    -- Stagger text
    local staggerText = staggerBar:CreateFontString(nil, "OVERLAY")
    staggerText:SetFont("Fonts\\FRIZQT__.TTF", 8, "OUTLINE")
    staggerText:SetPoint("CENTER")
    staggerText:SetTextColor(1, 1, 1)
    frame.staggerText = staggerText
end

-- Update alternate mana bar (called after spec changes and power updates)
function UnitFrames:UpdateAlternateManaBar()
    local frame = self.frames.player
    if not frame or not frame.altManaContainer then return end

    local _, class = UnitClass("player")
    local spec = GetSpecialization()
    local powerType = UnitPowerType("player")

    -- Check if player needs alternate mana bar
    local needsAltMana = false
    local mana = UnitPower("player", Enum.PowerType.Mana)
    local maxMana = UnitPowerMax("player", Enum.PowerType.Mana)

    -- Classes that always need mana visible (when using non-mana primary)
    if maxMana > 0 and powerType ~= Enum.PowerType.Mana then
        -- Druid (all specs except Restoration)
        if class == "DRUID" then
            needsAltMana = true
        -- Shaman Enhancement
        elseif class == "SHAMAN" and spec == 2 then
            needsAltMana = true
        -- Paladin (Retribution and Protection use mana but have different primary)
        elseif class == "PALADIN" then
            needsAltMana = true
        end
    end

    -- Classes that ALWAYS show mana (it's their primary resource but we want permanent display)
    -- Priest, Mage, Warlock, Holy Paladin, Resto Shaman, etc.
    if powerType == Enum.PowerType.Mana and maxMana > 0 then
        -- These classes already show mana in power bar - no need for alternate
        needsAltMana = false
    end

    if needsAltMana and maxMana > 0 then
        Util.SetBarValue(frame.altManaBar, mana, maxMana)
        frame.altManaText:SetText(Util.PowerPercentText("player", Enum.PowerType.Mana))
        frame.altManaContainer:Show()
    else
        frame.altManaContainer:Hide()
    end

    -- Update Stagger for Brewmaster Monk
    self:UpdateStaggerBar()
end

-- Update Stagger bar for Brewmaster Monk
function UnitFrames:UpdateStaggerBar()
    local frame = self.frames.player
    if not frame or not frame.staggerContainer then return end

    local _, class = UnitClass("player")
    local spec = GetSpecialization()

    -- Only Brewmaster Monk (spec 1) uses Stagger
    if class ~= "MONK" or spec ~= 1 then
        frame.staggerContainer:Hide()
        return
    end

    -- Get stagger amount
    local stagger = UnitStagger("player") or 0
    local maxHealth = UnitHealthMax("player")

    if maxHealth > 0 and stagger > 0 then
        local pct = stagger / maxHealth
        frame.staggerBar:SetMinMaxValues(0, maxHealth)
        frame.staggerBar:SetValue(stagger)
        frame.staggerText:SetText(string.format("%.0f%%", pct * 100))

        -- Color based on stagger level
        if pct < 0.3 then
            -- Light stagger - green
            frame.staggerBar:SetStatusBarColor(0.52, 1.0, 0.52)
        elseif pct < 0.6 then
            -- Moderate stagger - yellow
            frame.staggerBar:SetStatusBarColor(1.0, 0.98, 0.72)
        else
            -- Heavy stagger - red
            frame.staggerBar:SetStatusBarColor(1.0, 0.42, 0.42)
        end

        frame.staggerContainer:Show()
    else
        frame.staggerContainer:Hide()
    end
end

-- Racial ability spell IDs by race (WoW 11.x complete list)
local RACIAL_SPELLS = {
    -- Alliance Core Races
    ["Human"] = 59752,             -- Will to Survive (CC break)
    ["Dwarf"] = 20594,             -- Stoneform
    ["NightElf"] = 58984,          -- Shadowmeld
    ["Gnome"] = 20589,             -- Escape Artist
    ["Draenei"] = 59545,           -- Gift of the Naaru
    ["Worgen"] = 68992,            -- Darkflight

    -- Alliance Allied Races
    ["VoidElf"] = 256948,          -- Spatial Rift
    ["LightforgedDraenei"] = 255647, -- Light's Judgment
    ["DarkIronDwarf"] = 265221,    -- Fireblood
    ["KulTiran"] = 287712,         -- Haymaker
    ["Mechagnome"] = 312924,       -- Hyper Organic Light Originator

    -- Horde Core Races
    ["Orc"] = 33697,               -- Blood Fury
    ["Undead"] = 7744,             -- Will of the Forsaken
    ["Scourge"] = 7744,            -- Will of the Forsaken (alternate name)
    ["Tauren"] = 20549,            -- War Stomp
    ["Troll"] = 26297,             -- Berserking
    ["BloodElf"] = 28730,          -- Arcane Torrent
    ["Goblin"] = 69070,            -- Rocket Jump

    -- Horde Allied Races
    ["Nightborne"] = 260364,       -- Arcane Pulse
    ["HighmountainTauren"] = 255654, -- Bull Rush
    ["MagharOrc"] = 274738,        -- Ancestral Call
    ["ZandalariTroll"] = 291944,   -- Regeneratin'
    ["Vulpera"] = 312411,          -- Bag of Tricks

    -- Neutral Races
    ["Pandaren"] = 107079,         -- Quaking Palm

    -- Evoker-only Race
    ["Dracthyr"] = 368970,         -- Tail Swipe

    -- The War Within
    ["Earthen"] = 446780,          -- Azerite Surge
}

-- PvP Trinket/Insignia spell IDs
local PVP_TRINKET_SPELLS = {
    336126,  -- Gladiator's Medallion
    208683,  -- Gladiator's Medallion (older)
    42292,   -- PvP Trinket (classic)
    336135,  -- Adaptation
    283167,  -- Relentless (passive, won't show)
    195710,  -- Honorable Medallion
    336139,  -- Sigil of Adaptation
}

-- Helper function for spell info (compatibility with new API)
local function GetSpellInfoCompat(spellID)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        if info then
            return info.name, nil, info.iconID
        end
    elseif GetSpellInfo then
        return GetSpellInfo(spellID)
    end
    return nil
end

-- Create cooldown tracker icon
function UnitFrames:CreateCooldownTrackerIcon(parent, index, trackerType)
    local tr, tg, tb = GetThemeColor()
    local baseIconSize = 24  -- Base size (can be scaled)

    -- Get scale from db (default 100%)
    local scale = 1.0
    if self.db and self.db.cooldownTrackerScale then
        scale = self.db.cooldownTrackerScale / 100
    end

    local frame = CreateFrame("Frame", "JugoUI_CooldownTracker" .. index, UIParent, "BackdropTemplate")
    frame:SetSize(baseIconSize, baseIconSize)
    frame:SetScale(scale)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(20)
    frame.baseSize = baseIconSize

    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(0.02, 0.02, 0.04, 0.95)
    frame:SetBackdropBorderColor(tr, tg, tb, 0.9)

    -- Icon texture
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.icon = icon

    -- Cooldown overlay (dark when on CD)
    local cooldownOverlay = frame:CreateTexture(nil, "OVERLAY")
    cooldownOverlay:SetAllPoints(icon)
    cooldownOverlay:SetColorTexture(0, 0, 0, 0.7)
    cooldownOverlay:Hide()
    frame.cooldownOverlay = cooldownOverlay

    -- Cooldown text
    local cdText = frame:CreateFontString(nil, "OVERLAY")
    cdText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    cdText:SetPoint("CENTER", 0, 0)
    cdText:SetTextColor(1, 1, 1)
    frame.cdText = cdText

    -- Tracker type label
    frame.trackerType = trackerType

    -- Make movable
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if not InCombatLockdown() then
            self:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        UnitFrames.db.cooldownPositions = UnitFrames.db.cooldownPositions or {}
        UnitFrames.db.cooldownPositions[trackerType] = {point, relPoint, x, y}
    end)

    -- Tooltip
    frame:SetScript("OnEnter", function(self)
        if self.spellID then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetSpellByID(self.spellID)
            GameTooltip:Show()
        elseif self.itemID then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return frame
end

-- Create all cooldown trackers (racial, PvP)
function UnitFrames:CreateCooldownTrackers(playerFrame)
    self.cooldownTrackers = {}

    local trackerTypes = {"racial", "pvp"}
    -- Smaller spacing for smaller icons (vertical layout)
    local defaultOffsets = {
        racial = {-25, 0},
        pvp = {-25, -22},
    }

    -- Check if trackers should be shown
    local showTrackers = self.db.showCooldownTrackers ~= false  -- Default true

    for i, trackerType in ipairs(trackerTypes) do
        local tracker = self:CreateCooldownTrackerIcon(playerFrame, i, trackerType)

        -- Position from saved or default
        local pos = self.db.cooldownPositions and self.db.cooldownPositions[trackerType]
        if pos then
            tracker:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        else
            tracker:SetPoint("RIGHT", playerFrame, "LEFT", defaultOffsets[trackerType][1], defaultOffsets[trackerType][2])
        end

        self.cooldownTrackers[trackerType] = tracker
    end

    -- Initialize tracker data
    self:UpdateCooldownTrackerSpells()
    -- Visibility = setting AND PvP context (hidden in PvE/M+/open world).
    self:UpdateCooldownTrackerVisibility()

    -- Start update timer
    self:StartCooldownTrackerTimer()
end

-- Get racial spell for current character
function UnitFrames:GetRacialSpell()
    local _, race = UnitRace("player")
    if race then
        -- Handle race name variations
        race = race:gsub(" ", "")  -- Remove spaces
        return RACIAL_SPELLS[race]
    end
    return nil
end

-- Get PvP trinket spell
function UnitFrames:GetPvPTrinketSpell()
    -- Check PvP talents first (modern WoW)
    if C_SpecializationInfo and C_SpecializationInfo.GetAllSelectedPvpTalentIDs then
        local pvpTalentIDs = C_SpecializationInfo.GetAllSelectedPvpTalentIDs()
        if pvpTalentIDs then
            for _, talentID in ipairs(pvpTalentIDs) do
                -- Gladiator's Medallion talent IDs
                if talentID == 3506 or talentID == 3507 or talentID == 3508 then
                    return 336126  -- Gladiator's Medallion spell
                end
                -- Adaptation talent
                if talentID == 3509 or talentID == 3510 or talentID == 3511 then
                    return 336135  -- Adaptation spell
                end
            end
        end
    end

    -- Check if player has the spell usable (backup method)
    for _, spellID in ipairs(PVP_TRINKET_SPELLS) do
        if IsSpellKnown(spellID) then
            return spellID
        end
        -- Check if spell is usable
        if C_Spell and C_Spell.IsSpellUsable then
            local isUsable = C_Spell.IsSpellUsable(spellID)
            if isUsable then
                return spellID
            end
        end
    end

    -- Check action bars for PvP trinket
    for actionSlot = 1, 120 do
        local actionType, id = GetActionInfo(actionSlot)
        if actionType == "spell" then
            for _, pvpSpellID in ipairs(PVP_TRINKET_SPELLS) do
                if id == pvpSpellID then
                    return pvpSpellID
                end
            end
        end
    end

    return nil
end

-- Update tracker spell/item assignments
function UnitFrames:UpdateCooldownTrackerSpells()
    if not self.cooldownTrackers then return end

    -- Racial
    local racialTracker = self.cooldownTrackers.racial
    if racialTracker then
        local racialSpell = self:GetRacialSpell()
        if racialSpell then
            racialTracker.spellID = racialSpell
            local name, _, icon = GetSpellInfoCompat(racialSpell)
            if icon then
                racialTracker.icon:SetTexture(icon)
            end
            racialTracker:Show()
        else
            racialTracker:Hide()
        end
    end

    -- PvP Trinket
    local pvpTracker = self.cooldownTrackers.pvp
    if pvpTracker then
        local pvpSpell = self:GetPvPTrinketSpell()
        if pvpSpell then
            pvpTracker.spellID = pvpSpell
            local name, _, icon = GetSpellInfoCompat(pvpSpell)
            if icon then
                pvpTracker.icon:SetTexture(icon)
            end
            pvpTracker:Show()
        else
            -- Show placeholder icon for PvP trinket
            pvpTracker.icon:SetTexture("Interface\\Icons\\INV_Jewelry_TrinketPVP_01")
            pvpTracker:Show()
        end
    end
end

-- Format cooldown time
local function FormatCooldown(seconds)
    if seconds >= 60 then
        return string.format("%dm", math.ceil(seconds / 60))
    elseif seconds >= 10 then
        return string.format("%d", math.ceil(seconds))
    elseif seconds > 0 then
        return string.format("%.1f", seconds)
    end
    return ""
end

-- Update cooldown display for a tracker
function UnitFrames:UpdateCooldownTracker(tracker)
    if not tracker or not tracker:IsShown() then return end

    local start, duration, isActive = 0, 0, false

    if tracker.spellID then
        -- Use GetSpellCooldown for spells
        local cooldownInfo = C_Spell.GetSpellCooldown(tracker.spellID)
        if cooldownInfo then
            start = cooldownInfo.startTime or 0
            duration = cooldownInfo.duration or 0
            isActive = cooldownInfo.isActive
        end
    end

    -- In arena / M+ the start & duration are secret; isActive (non-secret) still
    -- tells us if it's on cooldown, we just can't show the remaining-time text.
    local pStart, pDur = Util.Plain(start), Util.Plain(duration)
    if pStart and pDur then
        if pStart > 0 and pDur > 1.5 then
            local remaining = (pStart + pDur) - GetTime()
            if remaining > 0 then
                tracker.cdText:SetText(FormatCooldown(remaining))
                tracker.cooldownOverlay:Show()
                tracker:SetAlpha(0.6)
                return
            end
        end
    elseif not Util.IsSecret(isActive) and isActive then
        tracker.cdText:SetText("")
        tracker.cooldownOverlay:Show()
        tracker:SetAlpha(0.6)
        return
    end

    -- Off cooldown - ready
    tracker.cdText:SetText("")
    tracker.cooldownOverlay:Hide()
    tracker:SetAlpha(1)
end

-- PvP content? (arena / battleground). The player's own racial + PvP-trinket
-- trackers are PvP tools; in PvE / M+ / open world they're just clutter, so we
-- only show them in actual PvP instances.
function UnitFrames:IsPvPContent()
    local _, it = IsInInstance()
    return it == "arena" or it == "pvp"
end

-- Show/hide the player-frame cooldown trackers based on the setting AND context.
function UnitFrames:UpdateCooldownTrackerVisibility()
    if not self.cooldownTrackers then return end
    local show = (self.db.showCooldownTrackers ~= false) and self:IsPvPContent()
    for _, tracker in pairs(self.cooldownTrackers) do
        if show then tracker:Show() else tracker:Hide() end
    end
end

-- Start timer for cooldown updates
function UnitFrames:StartCooldownTrackerTimer()
    if self.cooldownTimer then return end

    local timer = CreateFrame("Frame")
    timer:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed >= 0.1 then
            self.elapsed = 0
            if UnitFrames.cooldownTrackers then
                for _, tracker in pairs(UnitFrames.cooldownTrackers) do
                    UnitFrames:UpdateCooldownTracker(tracker)
                end
            end
        end
    end)

    -- Register events for spell and PvP talent updates
    timer:RegisterEvent("PLAYER_ENTERING_WORLD")
    timer:RegisterEvent("PLAYER_PVP_TALENT_UPDATE")
    timer:RegisterEvent("PLAYER_TALENT_UPDATE")
    timer:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
    timer:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
    timer:SetScript("OnEvent", function(self, event)
        -- Update tracker spells on any talent/spec change
        UnitFrames:UpdateCooldownTrackerSpells()
        -- Re-evaluate PvP-context visibility on zone changes etc.
        UnitFrames:UpdateCooldownTrackerVisibility()
    end)

    self.cooldownTimer = timer
end

-- Create target frame
function UnitFrames:CreateTargetFrame()
    -- Get saved frame size
    local sizeDB = self.db.frameSize and self.db.frameSize.target or {}
    local frameWidth = sizeDB.width or 220
    local frameHeight = sizeDB.height or 55
    local barWidth = frameWidth - 46 - 4
    -- Don't create castbar if separate CastBar module is enabled
    local hasCastBar = not self.useSeparateCastBar
    local frame = self:CreateBaseFrame("target", barWidth, frameHeight, true, hasCastBar)

    local pos = self.db.positions and self.db.positions.target
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 200, 280)
    end

    -- Use RegisterUnitWatch for automatic show/hide (handles combat lockdown)
    if not InCombatLockdown() then
        RegisterUnitWatch(frame)
    else
        -- Delay registration until out of combat
        local waitFrame = CreateFrame("Frame")
        waitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        waitFrame:SetScript("OnEvent", function(self)
            if not InCombatLockdown() then
                RegisterUnitWatch(frame)
            end
            self:UnregisterAllEvents()
        end)
    end
end

-- Create target of target frame (simplified: only Name, HP%, Resource%)
function UnitFrames:CreateTargetTargetFrame()
    local frame = self:CreateBaseFrame("targettarget", 100, 28, false, false)

    local pos = self.db.positions and self.db.positions.targettarget
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        frame:SetPoint("TOPLEFT", self.frames.target, "BOTTOMRIGHT", -10, -5)
    end

    -- Hide level text for ToT
    if frame.levelText then
        frame.levelText:Hide()
    end

    -- Use RegisterUnitWatch for automatic show/hide (handles combat lockdown)
    if not InCombatLockdown() then
        RegisterUnitWatch(frame)
    else
        local waitFrame = CreateFrame("Frame")
        waitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        waitFrame:SetScript("OnEvent", function(self)
            if not InCombatLockdown() then
                RegisterUnitWatch(frame)
            end
            self:UnregisterAllEvents()
        end)
    end
end

-- Create focus-of-target frame (who is your focus attacking? -> spot the kill
-- target / who's peeling). Mirror of the target ToT, anchored under the focus.
function UnitFrames:CreateFocusTargetFrame()
    local frame = self:CreateBaseFrame("focustarget", 100, 28, false, false)

    local pos = self.db.positions and self.db.positions.focustarget
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    elseif self.frames.focus then
        frame:SetPoint("TOPLEFT", self.frames.focus, "BOTTOMRIGHT", -10, -5)
    else
        frame:SetPoint("LEFT", UIParent, "LEFT", 50, 70)
    end

    -- Hide level text for ToT
    if frame.levelText then
        frame.levelText:Hide()
    end

    -- Use RegisterUnitWatch for automatic show/hide (handles combat lockdown)
    if not InCombatLockdown() then
        RegisterUnitWatch(frame)
    else
        local waitFrame = CreateFrame("Frame")
        waitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        waitFrame:SetScript("OnEvent", function(self)
            if not InCombatLockdown() then
                RegisterUnitWatch(frame)
            end
            self:UnregisterAllEvents()
        end)
    end
end

-- Toggle a target-of-target frame on/off at runtime (combat-safe).
function UnitFrames:SetToTEnabled(unit, enabled)
    local frame = self.frames[unit]
    if not frame then return end
    if InCombatLockdown() then
        JugoUI.Util.Print("Target-of-Target wirkt nach dem Kampf (oder /reload).")
        return
    end
    if enabled then
        RegisterUnitWatch(frame)
        if UnitExists(unit) then frame:Show() else frame:Hide() end
    else
        UnregisterUnitWatch(frame)
        frame:Hide()
    end
end

-- Create focus frame
function UnitFrames:CreateFocusFrame()
    -- Get saved frame size
    local sizeDB = self.db.frameSize and self.db.frameSize.focus or {}
    local frameWidth = sizeDB.width or 180
    local frameHeight = sizeDB.height or 45
    local barWidth = frameWidth - 46 - 4
    -- Don't create castbar if separate CastBar module is enabled
    local hasCastBar = not self.useSeparateCastBar
    local frame = self:CreateBaseFrame("focus", barWidth, frameHeight, true, hasCastBar)

    local pos = self.db.positions and self.db.positions.focus
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        frame:SetPoint("LEFT", UIParent, "LEFT", 50, 100)
    end

    -- Use RegisterUnitWatch for automatic show/hide (handles combat lockdown)
    if not InCombatLockdown() then
        RegisterUnitWatch(frame)
    else
        local waitFrame = CreateFrame("Frame")
        waitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        waitFrame:SetScript("OnEvent", function(self)
            if not InCombatLockdown() then
                RegisterUnitWatch(frame)
            end
            self:UnregisterAllEvents()
        end)
    end
end

-- Create pet frame
function UnitFrames:CreatePetFrame()
    -- 26px was too small for the new layout (texts clipped -> "nur grüner
    -- Balken"); 34px gives name + HP text room.
    local frame = self:CreateBaseFrame("pet", 110, 34, false, false)
    -- Pets can already exist at login before UNIT_PET fires -> populate now.
    C_Timer.After(0.5, function()
        if UnitExists("pet") then UnitFrames:UpdateFrame("pet") end
    end)

    local pos = self.db.positions and self.db.positions.pet
    if pos then
        frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        frame:SetPoint("TOPLEFT", self.frames.player, "BOTTOMLEFT", 5, -5)
    end

    -- Use RegisterUnitWatch for automatic show/hide (handles combat lockdown)
    if not InCombatLockdown() then
        RegisterUnitWatch(frame)
    else
        local waitFrame = CreateFrame("Frame")
        waitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        waitFrame:SetScript("OnEvent", function(self)
            if not InCombatLockdown() then
                RegisterUnitWatch(frame)
            end
            self:UnregisterAllEvents()
        end)
    end
end

-- Create boss frames (boss1-boss5), stacked on the right like Blizzard's.
-- They auto show/hide via RegisterUnitWatch (CreateBaseFrame sets it up) and get
-- health/power/aura updates through the generic per-unit event path. On clients
-- without boss units (Classic Era) they simply never appear.
function UnitFrames:CreateBossFrames()
    local sizeDB = self.db.frameSize and self.db.frameSize.boss or {}
    local frameWidth = sizeDB.width or 170
    local frameHeight = sizeDB.height or 40
    local barWidth = frameWidth - 46 - 4
    local spacing = 16
    local basePos = self.db.positions and self.db.positions.boss1

    for i = 1, 5 do
        local unit = "boss" .. i
        if not self.frames[unit] then
            local frame = self:CreateBaseFrame(unit, barWidth, frameHeight, true, false)
            if i == 1 then
                if basePos then
                    frame:SetPoint(basePos[1], UIParent, basePos[2], basePos[3], basePos[4])
                else
                    frame:SetPoint("RIGHT", UIParent, "RIGHT", -40, 160)
                end
            else
                frame:SetPoint("TOP", self.frames["boss" .. (i - 1)], "BOTTOM", 0, -spacing)
            end
            if self.db.showBoss == false and not InCombatLockdown() then
                UnregisterUnitWatch(frame)
            end
            -- Start hidden. A freshly created frame is shown by default and
            -- RegisterUnitWatch only hides it on the next unit-state event, so an
            -- empty boss frame would otherwise linger visible until an encounter.
            -- The unit watch re-shows it the moment the boss unit exists.
            if not InCombatLockdown() then frame:Hide() end
        end
    end
end

-- Toggle boss frames on/off at runtime (combat-safe).
function UnitFrames:SetBossEnabled(enabled)
    if InCombatLockdown() then
        JugoUI.Util.Print("Boss-Frames wirken nach dem Kampf (oder /reload).")
        return
    end
    for i = 1, 5 do
        local frame = self.frames["boss" .. i]
        if frame then
            if enabled then
                RegisterUnitWatch(frame)
                if UnitExists("boss" .. i) then frame:Show() else frame:Hide() end
            else
                UnregisterUnitWatch(frame)
                frame:Hide()
            end
        end
    end
end

-- Create player castbar (bottom center of screen)
function UnitFrames:CreatePlayerCastBar()
    local tr, tg, tb, ta = GetThemeColor()

    -- Get settings from castbar config
    local castbarDB = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.castbar or {}
    local castWidth = castbarDB.playerWidth or 280
    local castHeight = castbarDB.playerHeight or 22
    local showIcon = castbarDB.playerIcon ~= false
    local showTimer = castbarDB.playerTimer ~= false

    -- Main container
    local castFrame = CreateFrame("Frame", "JugoUI_PlayerCastBar", UIParent, "BackdropTemplate")
    castFrame:SetSize(castWidth + 30, castHeight)  -- +30 for icon
    castFrame:SetFrameStrata("HIGH")
    castFrame:SetFrameLevel(100)

    -- Position at bottom center
    local pos = self.db.positions and self.db.positions.playerCastBar
    if pos then
        castFrame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        castFrame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 180)
    end

    -- Make movable
    castFrame:SetMovable(true)
    castFrame:EnableMouse(true)
    castFrame:RegisterForDrag("LeftButton")
    castFrame:SetScript("OnDragStart", function(self)
        if not InCombatLockdown() then self:StartMoving() end
    end)
    castFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        UnitFrames.db.positions = UnitFrames.db.positions or {}
        UnitFrames.db.positions.playerCastBar = {point, relPoint, x, y}
    end)

    -- Icon background
    local iconBg = CreateFrame("Frame", nil, castFrame, "BackdropTemplate")
    iconBg:SetSize(castHeight + 4, castHeight + 4)
    iconBg:SetPoint("LEFT", 0, 0)
    iconBg:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    iconBg:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
    iconBg:SetBackdropBorderColor(tr, tg, tb, ta)
    castFrame.iconBg = iconBg

    -- Icon
    local icon = iconBg:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    castFrame.icon = icon

    -- Bar background
    local barBg = CreateFrame("Frame", nil, castFrame, "BackdropTemplate")
    barBg:SetSize(castWidth, castHeight)
    barBg:SetPoint("LEFT", iconBg, "RIGHT", 2, 0)
    barBg:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    barBg:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
    barBg:SetBackdropBorderColor(tr, tg, tb, ta)
    castFrame.barBg = barBg

    -- Cast bar
    local castBar = CreateFrame("StatusBar", nil, barBg)
    castBar:SetPoint("TOPLEFT", 2, -2)
    castBar:SetPoint("BOTTOMRIGHT", -2, 2)
    castBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    castBar:SetStatusBarColor(1, 0.7, 0)
    castBar:SetMinMaxValues(0, 1)
    castBar:SetValue(0)
    castFrame.bar = castBar

    -- Gradient overlay
    local gradient = castBar:CreateTexture(nil, "OVERLAY")
    gradient:SetAllPoints()
    gradient:SetTexture("Interface\\Buttons\\WHITE8X8")
    JugoUI.Util.SetGradient(gradient, "VERTICAL", 1, 1, 1, 0.1, 0, 0, 0, 0.15)

    -- Spell name
    local spellName = castBar:CreateFontString(nil, "OVERLAY")
    spellName:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    spellName:SetPoint("LEFT", 4, 0)
    spellName:SetTextColor(1, 1, 1)
    castFrame.spellName = spellName

    -- Cast time
    local castTime = castBar:CreateFontString(nil, "OVERLAY")
    castTime:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    castTime:SetPoint("RIGHT", -4, 0)
    castTime:SetTextColor(1, 1, 1)
    castFrame.castTime = castTime

    -- Spark
    local spark = castBar:CreateTexture(nil, "OVERLAY")
    spark:SetSize(16, castHeight - 2)
    spark:SetBlendMode("ADD")
    spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    castFrame.spark = spark

    -- Shield for uninterruptible (not relevant for player but keep for consistency)
    local shield = barBg:CreateTexture(nil, "OVERLAY")
    shield:SetSize(16, 16)
    shield:SetPoint("LEFT", barBg, "RIGHT", 4, 0)
    shield:SetTexture("Interface\\CastingBar\\UI-CastingBar-Arena-Shield")
    shield:Hide()
    castFrame.shield = shield

    -- OnUpdate for casting progress
    castFrame:SetScript("OnUpdate", function(self, elapsed)
        if not self.isCasting and not self.isChanneling then return end

        local now = GetTime()

        if self.isCasting then
            local progress = (now - self.castStart) / self.castDuration
            if progress >= 1 then
                self.bar:SetValue(1)
                self:Hide()
                self.isCasting = false
            else
                self.bar:SetValue(progress)
                self.castTime:SetText(format("%.1f", self.castEnd - now))
                -- Move spark
                local width = self.bar:GetWidth()
                self.spark:SetPoint("CENTER", self.bar, "LEFT", width * progress, 0)
            end
        elseif self.isChanneling then
            local progress = (self.castEnd - now) / self.castDuration
            if progress <= 0 then
                self.bar:SetValue(0)
                self:Hide()
                self.isChanneling = false
            else
                self.bar:SetValue(progress)
                self.castTime:SetText(format("%.1f", self.castEnd - now))
                -- Move spark
                local width = self.bar:GetWidth()
                self.spark:SetPoint("CENTER", self.bar, "LEFT", width * progress, 0)
            end
        end
    end)

    -- Apply icon/timer visibility based on settings
    if not showIcon then
        iconBg:Hide()
        barBg:ClearAllPoints()
        barBg:SetPoint("LEFT", 0, 0)
    end

    castFrame.showTimer = showTimer

    castFrame:Hide()
    self.playerCastBar = castFrame
end

-- Start player cast
function UnitFrames:StartPlayerCast()
    local frame = self.playerCastBar
    if not frame then return end

    local name, text, texture, startTime, endTime, isTradeSkill, castID, notInterruptible, spellID
    local channeling = false

    name, text, texture, startTime, endTime, isTradeSkill, castID, notInterruptible, spellID = UnitCastingInfo("player")

    if not name then
        name, text, texture, startTime, endTime, isTradeSkill, notInterruptible, spellID = UnitChannelInfo("player")
        channeling = true
    end

    if not name then
        frame:Hide()
        return
    end

    frame.icon:SetTexture(texture)
    frame.spellName:SetText(name)
    frame.castStart = startTime / 1000
    frame.castEnd = endTime / 1000
    frame.castDuration = frame.castEnd - frame.castStart

    if channeling then
        frame.bar:SetStatusBarColor(0.3, 0.7, 1)  -- Blue for channeling
        frame.isChanneling = true
        frame.isCasting = false
        frame.bar:SetValue(1)
    else
        frame.bar:SetStatusBarColor(1, 0.7, 0)  -- Orange for casting
        frame.isCasting = true
        frame.isChanneling = false
        frame.bar:SetValue(0)
    end

    frame.spark:Show()

    -- Show/hide timer based on setting
    if frame.showTimer == false then
        frame.castTime:Hide()
    else
        frame.castTime:Show()
    end

    frame:Show()
end

-- Stop player cast
function UnitFrames:StopPlayerCast()
    local frame = self.playerCastBar
    if not frame then return end

    frame.isCasting = false
    frame.isChanneling = false
    frame:Hide()
end

-- Update player cast
function UnitFrames:UpdatePlayerCast()
    self:StartPlayerCast()
end

-- Re-layout a frame after a size change: portrait, bars, spark and all fonts
-- scale with the new height -- not just the outer frame (config size sliders).
function UnitFrames:ResizeFrame(unit, width, height)
    local frame = self.frames[unit]
    if not frame then return end

    -- SetSize on a secure unit button is PROTECTED in combat (ADDON_ACTION_BLOCKED
    -- when a size slider is dragged mid-fight). Queue the resize and apply it the
    -- moment combat ends.
    if InCombatLockdown() then
        self._pendingResize = self._pendingResize or {}
        self._pendingResize[unit] = { width, height }
        if not self._resizeWatcher then
            local w = CreateFrame("Frame")
            w:RegisterEvent("PLAYER_REGEN_ENABLED")
            w:SetScript("OnEvent", function()
                if InCombatLockdown() then return end
                local pending = self._pendingResize
                self._pendingResize = nil
                if pending then
                    for u, wh in pairs(pending) do self:ResizeFrame(u, wh[1], wh[2]) end
                end
            end)
            self._resizeWatcher = w
        end
        return
    end

    local hasPortrait = frame.portraitFrame ~= nil

    -- 'width' arrives as the FULL frame width (config slider / frameSize.X.width).
    -- CreatePlayerFrame builds the frame from a BAR width (full minus portrait +
    -- padding, i.e. -50) and CreateBaseFrame adds the portrait back (+52). Mirror
    -- that here so the live resize equals the size the frame is rebuilt at on
    -- reload -- otherwise it was ~50px wider live and "didn't save".
    if hasPortrait then width = width - 50 end

    local TOP_ACCENT = 3
    local POWER_H = math.max(5, math.floor(height * 0.14))
    local bodyH = height - 2 - TOP_ACCENT - POWER_H
    local pW = hasPortrait and bodyH or 0

    frame:SetSize(width + (hasPortrait and 52 or 0), height)

    if frame.portraitFrame then frame.portraitFrame:SetSize(pW, bodyH) end
    if frame.portraitVignette then
        frame.portraitVignette:SetHeight(math.max(8, math.floor(bodyH * 0.42)))
    end
    if frame.healthBg then
        frame.healthBg:ClearAllPoints()
        frame.healthBg:SetPoint("TOPLEFT", frame, "TOPLEFT", hasPortrait and (1 + pW + 2) or 1, -(1 + TOP_ACCENT))
        frame.healthBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1 + POWER_H)
    end
    if frame.powerBg then frame.powerBg:SetHeight(POWER_H) end
    if frame.healthSpark then frame.healthSpark:SetSize(12, bodyH + 6) end
    if frame.healthShine then frame.healthShine:SetHeight(math.max(4, math.floor(bodyH * 0.42))) end
    if frame.powerShine then frame.powerShine:SetHeight(math.max(2, math.floor(POWER_H * 0.5))) end

    local nameFS  = math.min(14, math.max(10, math.floor(height * 0.24)))
    local levelFS = math.min(11, math.max(9,  math.floor(height * 0.18 + 0.5)))
    local hpFS    = math.min(18, math.max(12, math.floor(height * 0.30)))
    local pwFS    = math.min(10, math.max(8,  math.floor(height * 0.17)))
    if frame.nameText then frame.nameText:SetFont(JugoUI.Util.NAME_FONT, nameFS, "OUTLINE") end
    if frame.levelText then
        frame.levelText:SetFont("Fonts\\FRIZQT__.TTF", levelFS, "OUTLINE")
        frame.levelText:ClearAllPoints()
        frame.levelText:SetPoint("TOPLEFT", 6, -(4 + nameFS + 3))
    end
    if frame.healthText then frame.healthText:SetFont("Fonts\\FRIZQT__.TTF", hpFS, "OUTLINE") end
    if frame.healthSubText then frame.healthSubText:SetFont("Fonts\\FRIZQT__.TTF", math.max(9, hpFS - 6), "OUTLINE") end
    if frame.powerText then frame.powerText:SetFont("Fonts\\FRIZQT__.TTF", pwFS, "OUTLINE") end
    if frame.factionIcon then
        local fi = math.max(16, math.floor(height * 0.36))
        frame.factionIcon:SetSize(fi, fi)
    end
end

-- Update all frames
function UnitFrames:UpdateAllFrames()
    for unit in pairs(self.frames) do
        self:UpdateFrame(unit)
        self:UpdateAuras(unit)
    end
    self:UpdateClassResources()
end

-- Update frame
function UnitFrames:UpdateFrame(unit)
    local frame = self.frames[unit]
    if not frame then return end

    -- RegisterUnitWatch drives Show/Hide securely in combat; out of combat we
    -- manage it directly too (belt-and-suspenders), so an empty target/focus
    -- frame never lingers when nothing is targeted.
    if UnitExists(unit) then
        -- Watched frames are shown by the unit-watch driver; only manage Show on
        -- the unwatched player frame.
        if not frame._unitWatch and not InCombatLockdown() then
            frame:Show()
        end
        frame:SetAlpha(1)
        self:UpdatePortrait(unit)
        self:UpdateHealth(unit)
        self:UpdatePower(unit)
        self:UpdateName(unit)
        self:UpdateLevel(unit)
        self:UpdateThreat(unit)
        self:UpdateAuras(unit)
        if unit == "target" or unit == "focus" then
            self:UpdateRoleIcon(unit)
            self:UpdateCastBar(unit)
            self:UpdateSpecIcon(unit)
        end
    else
        -- Unit gone: the unit-watch hides watched frames automatically. For the
        -- unwatched player frame (and as a fallback) hide/fade here too.
        if not frame._unitWatch then
            if not InCombatLockdown() then frame:Hide() else frame:SetAlpha(0) end
        end
        self:UpdateAuras(unit)
    end
end

-- Update portrait (2D static or class icon)
function UnitFrames:UpdatePortrait(unit)
    local frame = self.frames[unit]
    if not frame or not frame.portrait then return end

    local style = self.db.portraitStyle or "2d"

    -- The 3D model is shown only in 3D mode; hide it for every other style.
    if frame.portraitModel and style ~= "3d" then frame.portraitModel:Hide() end
    -- The colored ring is hidden only when there is no portrait at all.
    if frame.portraitRing then frame.portraitRing:SetShown(style ~= "none") end

    if style == "3d" then
        frame.portrait:Hide()
        if frame.classIcon then frame.classIcon:Hide() end
        if frame.portraitModel then
            frame.portraitModel:Show()
            frame.portraitModel:ClearModel()
            if UnitExists(unit) then
                pcall(frame.portraitModel.SetUnit, frame.portraitModel, unit)
                pcall(frame.portraitModel.SetPortraitZoom, frame.portraitModel, 1)
                if frame.portraitModel.SetCamDistanceScale then
                    pcall(frame.portraitModel.SetCamDistanceScale, frame.portraitModel, 1)
                end
            end
        end
    elseif style == "class" then
        frame.portrait:Hide()
        if frame.classIcon then
            if UnitIsPlayer(unit) then
                local _, class = UnitClass(unit)
                class = JugoUI.Util.Plain(class)  -- 12.1: secret token cannot index a table
                if class and CLASS_ICON_TCOORDS[class] then
                    local coords = CLASS_ICON_TCOORDS[class]
                    frame.classIcon:SetTexCoord(unpack(coords))
                    frame.classIcon:Show()
                else
                    frame.classIcon:Hide()
                end
            else
                frame.classIcon:Hide()
                frame.portrait:Show()
                SetPortraitTexture(frame.portrait, unit)
            end
        end
    elseif style == "none" then
        frame.portrait:Hide()
        if frame.classIcon then frame.classIcon:Hide() end
    else -- "2d"
        if frame.classIcon then frame.classIcon:Hide() end
        frame.portrait:Show()
        SetPortraitTexture(frame.portrait, unit)
    end

    if frame.portraitBg then
        local r, g, b = GetUnitColor(unit)
        frame.portraitBg:SetBackdropBorderColor(r * 0.6, g * 0.6, b * 0.6, 1)
    end

    -- Faction emblem on the right edge for PvP-flagged players.
    -- UnitIsPVP/UnitFactionGroup can return secret values in restricted
    -- content -- Plain() makes the checks safe (icon simply hides then).
    if frame.factionIcon then
        local isPvP = Util.Plain(UnitIsPVP(unit))
        local faction = Util.Plain(UnitFactionGroup(unit))
        if isPvP and UnitIsPlayer(unit) and (faction == "Horde" or faction == "Alliance") then
            -- Modern atlas first (the old TargetingFrame texture renders as an
            -- empty circle on 12.0); fall back to the legacy file if needed.
            local atlas = (faction == "Horde") and "UI-HUD-UnitFrame-Player-PVP-HordeIcon"
                or "UI-HUD-UnitFrame-Player-PVP-AllianceIcon"
            local ok = pcall(frame.factionIcon.SetAtlas, frame.factionIcon, atlas)
            if not ok then
                frame.factionIcon:SetTexture("Interface\\TargetingFrame\\UI-PVP-" ..
                    ((faction == "Horde") and "Horde" or "Alliance"))
                frame.factionIcon:SetTexCoord(0.02, 0.60, 0.02, 0.60)
            end
            frame.factionIcon:Show()
        else
            frame.factionIcon:Hide()
        end
    end
end

-- Enemy spec badge (arena): small spec icon in the frame's top-left corner so you
-- can read the target's/focus' spec at a glance. Uses the arena opponent specs
-- (prep-room data, no inspect). All reads are secret-guarded -> hides cleanly
-- outside arena / when unavailable. Target & focus only.
function UnitFrames:UpdateSpecIcon(unit)
    local frame = self.frames[unit]
    if not frame or not frame.specIcon then return end
    if (unit ~= "target" and unit ~= "focus")
        or (self.db and self.db.showSpecIcon == false)
        or not UnitExists(unit)
        or not Util.Plain(UnitIsPlayer(unit)) then
        frame.specIcon:Hide(); frame.specBorder:Hide(); return
    end
    -- UnitCanAttack is SECRET for arena units. Only bail when it is READABLY
    -- false (friendly); if secret, fall through -- the arena1-5 match below
    -- decides whether an icon shows anyway.
    if Util.Plain(UnitCanAttack("player", unit)) == false then
        frame.specIcon:Hide(); frame.specBorder:Hide(); return
    end

    local icon
    if GetArenaOpponentSpec and GetSpecializationInfoByID then
        for i = 1, 5 do
            if Util.Plain(UnitIsUnit(unit, "arena" .. i)) then
                local specID = Util.Plain(GetArenaOpponentSpec(i))
                if specID and specID > 0 then
                    icon = select(4, GetSpecializationInfoByID(specID))
                end
                break
            end
        end
    end

    if icon and not Util.IsSecret(icon) then
        frame.specIcon:SetTexture(icon)
        frame.specIcon:Show()
        frame.specBorder:Show()
    else
        frame.specIcon:Hide()
        frame.specBorder:Hide()
    end
end

-- PvP: healer icon on target/focus. Enemy healers are resolved via the arena
-- opponent specs (prep-room data, no inspect needed); friendly players via the
-- assigned group role. UnitIsUnit returns a secret in arena -> Plain() guard.
function UnitFrames:UpdateRoleIcon(unit)
    local frame = self.frames[unit]
    if not frame then return end
    if unit ~= "target" and unit ~= "focus" then return end

    if not frame.roleIcon then
        local icon = (frame.textOverlay or frame):CreateTexture(nil, "OVERLAY", nil, 5)
        icon:SetSize(15, 15)
        if frame.portraitFrame then
            icon:SetPoint("TOPRIGHT", frame.portraitFrame, "TOPRIGHT", 2, 2)
        else
            icon:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, -3)
        end
        icon:Hide()
        frame.roleIcon = icon
    end

    if self.db.healerIcon == false or not UnitExists(unit) or not UnitIsPlayer(unit) then
        frame.roleIcon:Hide()
        return
    end

    local isHealer = false
    if UnitCanAttack("player", unit) then
        local numSpecs = (GetNumArenaOpponentSpecs and GetNumArenaOpponentSpecs()) or 0
        for i = 1, numSpecs do
            if Util.Plain(UnitIsUnit(unit, "arena" .. i)) then
                local specID = Util.Plain(GetArenaOpponentSpec and GetArenaOpponentSpec(i))
                if specID and specID > 0 then
                    local role = select(5, GetSpecializationInfoByID(specID))
                    isHealer = (role == "HEALER")
                end
                break
            end
        end
    else
        isHealer = (UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) == "HEALER")
    end

    if isHealer then
        local ok = pcall(frame.roleIcon.SetAtlas, frame.roleIcon, "UI-LFG-RoleIcon-Healer")
        if not ok then
            frame.roleIcon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
            frame.roleIcon:SetTexCoord(0.25, 0.5, 0, 0.25)
        end
        frame.roleIcon:Show()
    else
        frame.roleIcon:Hide()
    end
end

-- Update health
-- Incoming heals (green) + absorb shield (light blue) overlaid on the health
-- bar. Secret-safe: enemy health is secret in arena/M+, so the overlays are
-- hidden there (heal prediction is a friendly-frame feature anyway).
function UnitFrames:UpdateHealPrediction(unit)
    local frame = self.frames[unit]
    if not frame or not frame.healthBar or not frame.healPredTex then return end
    if self.db and self.db.showHealPrediction == false then
        frame.healPredTex:Hide(); frame.absorbTex:Hide(); frame.absorbEdge:Hide()
        frame.healAbsorbTex:Hide(); return
    end

    local hp    = Util.Plain(UnitHealth(unit))
    local hpMax = Util.Plain(UnitHealthMax(unit))
    local barW  = frame.healthBar:GetWidth() or 0
    local barH  = frame.healthBar:GetHeight() or 0
    if not hp or not hpMax or hpMax <= 0 or barW <= 0 then
        frame.healPredTex:Hide(); frame.absorbTex:Hide(); frame.absorbEdge:Hide()
        frame.healAbsorbTex:Hide(); return
    end

    local incoming = (UnitGetIncomingHeals and Util.Plain(UnitGetIncomingHeals(unit))) or 0
    local absorb   = (UnitGetTotalAbsorbs and Util.Plain(UnitGetTotalAbsorbs(unit))) or 0
    local healAbs  = (UnitGetTotalHealAbsorbs and Util.Plain(UnitGetTotalHealAbsorbs(unit))) or 0
    local hpFrac   = math.min(1, hp / hpMax)
    local startX   = barW * hpFrac  -- right edge of current health

    -- Heal-absorb sits ON the filled health, from the current edge leftward.
    if healAbs and healAbs > 0 then
        local w = math.min(startX, barW * (healAbs / hpMax))
        if w > 0.5 then
            frame.healAbsorbTex:ClearAllPoints()
            frame.healAbsorbTex:SetPoint("RIGHT", frame.healthBar, "LEFT", startX, 0)
            frame.healAbsorbTex:SetSize(w, barH)
            frame.healAbsorbTex:Show()
        else frame.healAbsorbTex:Hide() end
    else frame.healAbsorbTex:Hide() end

    if incoming and incoming > 0 then
        local w = math.min(barW - startX, barW * (incoming / hpMax))
        if w > 0.5 then
            frame.healPredTex:ClearAllPoints()
            frame.healPredTex:SetPoint("LEFT", frame.healthBar, "LEFT", startX, 0)
            frame.healPredTex:SetSize(w, barH)
            frame.healPredTex:Show()
            startX = startX + w
        else frame.healPredTex:Hide() end
    else frame.healPredTex:Hide() end

    if absorb and absorb > 0 then
        local w = math.min(barW - startX, barW * (absorb / hpMax))
        if w > 0.5 then
            frame.absorbTex:ClearAllPoints()
            frame.absorbTex:SetPoint("LEFT", frame.healthBar, "LEFT", startX, 0)
            frame.absorbTex:SetSize(w, barH)
            frame.absorbTex:Show()
            frame.absorbEdge:ClearAllPoints()
            frame.absorbEdge:SetPoint("LEFT", frame.healthBar, "LEFT", math.min(barW - 2, startX + w - 1), 0)
            frame.absorbEdge:SetHeight(barH)
            frame.absorbEdge:Show()
        else frame.absorbTex:Hide(); frame.absorbEdge:Hide() end
    else frame.absorbTex:Hide(); frame.absorbEdge:Hide() end
end

function UnitFrames:UpdateHealth(unit)
    local frame = self.frames[unit]
    if not frame or not frame.healthBar then return end

    -- SetMinMaxValues/SetValue accept secret values, so no fraction is
    -- computed here (UnitHealth may be secret during encounters / M+).
    Util.SetBarValue(frame.healthBar, UnitHealth(unit), UnitHealthMax(unit))

    local r, g, b = GetUnitColor(unit)
    frame.healthBar:SetStatusBarColor(r, g, b)
    self:UpdateHealPrediction(unit)

    -- Signature accents follow the unit's color (class color on players):
    -- top accent line keeps its fade-out gradient, divider is solid.
    if frame.accentStripe then
        JugoUI.Util.SetGradient(frame.accentStripe, "HORIZONTAL", r, g, b, 1, r, g, b, 0.12)
    end
    if frame.portraitRing then frame.portraitRing:SetColorTexture(r, g, b, 0.9) end

    -- HP text: big abbreviated value ("379K") with a small percent line under
    -- it. When the raw value is secret (arena/M+/taint) we show only the percent
    -- big -- never the unreadable raw "379040 / 379040" concatenation again.
    if frame.healthText then
        if unit == "targettarget" or unit == "focustarget" then
            frame.healthText:SetText(Util.HealthPercentText(unit))
            frame.healthText:Show()
            if frame.healthSubText then frame.healthSubText:SetText("") end
            return
        end

        local showHP = self.db.showHP
        local showPercent = self.db.showPercent
        -- "cur / max" mode (Blizzard "Numeric") when showHPMax is on; else just
        -- the abbreviated current value. Falls back to percent when secret.
        local short
        if showHP then
            short = (self.db.showHPMax and Util.HealthCurMaxText(unit))
                    or Util.HealthShortText(unit)
        end
        local pct = showPercent and Util.HealthPercentText(unit) or nil

        if short then
            frame.healthText:SetText(short)
            frame.healthText:Show()
            if frame.healthSubText then frame.healthSubText:SetText(pct or "") end
        elseif pct then
            frame.healthText:SetText(pct)
            frame.healthText:Show()
            if frame.healthSubText then frame.healthSubText:SetText("") end
        else
            frame.healthText:Hide()
            if frame.healthSubText then frame.healthSubText:SetText("") end
        end
    end
end

-- Update power
function UnitFrames:UpdatePower(unit)
    local frame = self.frames[unit]
    if not frame or not frame.powerBar then return end

    Util.SetBarValue(frame.powerBar, UnitPower(unit), UnitPowerMax(unit))

    local _, powerToken = UnitPowerType(unit)
    local powerColor = PowerBarColor[powerToken]
    if powerColor then
        frame.powerBar:SetStatusBarColor(powerColor.r, powerColor.g, powerColor.b)
    end

    -- Power text: abbreviated current value ("250K"); percent as fallback when
    -- the raw value is secret. No more raw "250000 / 250000".
    if frame.powerText then
        local showPower = self.db.showPowerText ~= false  -- default on
        if showPower and Util.MaxIsPositive(UnitPowerMax(unit)) then
            local txt
            if unit == "targettarget" or unit == "focustarget" then
                txt = Util.PowerPercentText(unit)            -- small frames: % only
            elseif self.db.showPowerPercent then
                txt = Util.PowerPercentText(unit)
            elseif self.db.showPowerMax then
                txt = Util.PowerCurMaxText(unit) or Util.PowerPercentText(unit)
            else
                txt = Util.PowerShortText(unit) or Util.PowerPercentText(unit)
            end
            frame.powerText:SetText(txt)
            frame.powerText:Show()
        else
            frame.powerText:Hide()
        end
    end

    if unit == "player" then
        self:UpdateClassResources()
        self:UpdateAlternateManaBar()
    end
end

-- Update threat percentage (like Blizzard standard UI)
-- Threat status -> color (grey/yellow/orange/red)
local function ThreatColor(status, isTanking)
    if isTanking then return 1, 0.2, 0.2 end          -- you have aggro
    if status == 2 then return 1, 0.5, 0 end           -- high (about to pull)
    if status == 1 then return 1, 0.85, 0 end          -- medium
    return 0.75, 0.75, 0.78                            -- low
end

-- True (uncapped) threat percentage on `mob`, computed like dedicated threat
-- meters: YOUR raw threat value / the highest OTHER group member's threat value
-- * 100. This goes well past 100% (no 255 cap) and matches how Blizzard's threat
-- API exposes the underlying values. Falls back to the supplied scaled/raw value
-- when threat VALUES are unavailable (solo, or secret in some instanced content).
local function ComputeRelThreatPct(mob, fallbackPct)
    local myVal = select(5, UnitDetailedThreatSituation("player", mob))
    myVal = Util.Plain(myVal)
    if myVal and myVal > 0 then
        local top = 0
        local function consider(u)
            if UnitExists(u) and not UnitIsUnit(u, "player") then
                local v = Util.Plain(select(5, UnitDetailedThreatSituation(u, mob)))
                if v and v > top then top = v end
            end
        end
        if IsInRaid() then
            for i = 1, 40 do consider("raid" .. i) end
        elseif IsInGroup() then
            for i = 1, 4 do consider("party" .. i) end
        end
        if top > 0 then
            return myVal / top * 100   -- uncapped: >100 = you're ahead of the top other
        end
    end
    return fallbackPct
end

-- Lazy thin threat bar along the bottom of a frame (your threat on that unit).
local function EnsureThreatBar(frame)
    if frame.threatBar then return frame.threatBar end
    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetStatusBarTexture(JugoUI.Skin and JugoUI.Skin:Tex("unitframe", "healthFill") or "Interface\\Buttons\\WHITE8X8")
    bar:SetMinMaxValues(0, 100)
    bar:SetHeight(3)
    bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
    bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    bar:SetFrameLevel(frame:GetFrameLevel() + 6)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.45)
    bar:Hide()
    frame.threatBar = bar
    return bar
end

-- Lazy pulsing red glow around a frame (aggro warning).
local function EnsureAggroGlow(frame)
    if frame.aggroGlow then return frame.aggroGlow end
    local g = frame:CreateTexture(nil, "OVERLAY")
    g:SetPoint("TOPLEFT", -7, 7); g:SetPoint("BOTTOMRIGHT", 7, -7)
    g:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or "Interface\\Buttons\\WHITE8X8")
    g:SetBlendMode("ADD")
    g:SetVertexColor(1, 0.1, 0.1, 0)
    local ag = g:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(0.75); a:SetToAlpha(0.15)
    a:SetDuration(0.5); a:SetSmoothing("IN_OUT")
    g.pulse = ag
    frame.aggroGlow = g
    return g
end

function UnitFrames:UpdateThreat(unit)
    local frame = self.frames[unit]
    if not frame then return end
    local db = self.db

    -- ===== Player frame: aggro warning glow only =====
    -- The aggro-% TEXT lives on the TARGET frame now (like Blizzard's default UI,
    -- which shows the numeric threat on the target). The player frame keeps just
    -- the pulsing warning glow when you pull aggro.
    if unit == "player" then
        local hasTarget = UnitExists("target") and UnitCanAttack("player", "target") and UnitAffectingCombat("target")
        local isTanking = false
        if hasTarget then
            isTanking = UnitDetailedThreatSituation("player", "target")
            isTanking = Util.Plain(isTanking)  -- secret in arena/M+
        end

        if frame.threatText then frame.threatText:Hide() end  -- never on player anymore

        -- Aggro warning: you (non-tank, in a group) just pulled aggro.
        if db.aggroWarning ~= false then
            local glow = EnsureAggroGlow(frame)
            local role = UnitGroupRolesAssigned("player")
            local warn = hasTarget and isTanking and IsInGroup() and role ~= "TANK"
            if warn then
                if not glow._on then
                    glow._on = true
                    glow:SetVertexColor(1, 0.1, 0.1, 1)
                    glow.pulse:Play()
                end
            elseif glow._on then
                glow._on = false
                glow.pulse:Stop()
                glow:SetVertexColor(1, 0.1, 0.1, 0)
            end
        elseif frame.aggroGlow and frame.aggroGlow._on then
            frame.aggroGlow._on = false
            frame.aggroGlow.pulse:Stop()
            frame.aggroGlow:SetVertexColor(1, 0.1, 0.1, 0)
        end
        return
    end

    -- ===== Target / Focus: aggro-% text (Blizzard-style) + thin threat bar =====
    if unit == "target" or unit == "focus" then
        local show = UnitExists(unit) and UnitCanAttack("player", unit) and UnitAffectingCombat(unit)
        if not show then
            if frame.threatBar then frame.threatBar:Hide() end
            if frame.threatText then frame.threatText:Hide() end
            return
        end

        local isTanking, status, threatPct, rawThreatPct = UnitDetailedThreatSituation("player", unit)
        isTanking = Util.Plain(isTanking)
        threatPct = Util.Plain(threatPct)        -- scaled 0-100 (100 = pull threshold)
        rawThreatPct = Util.Plain(rawThreatPct)  -- raw % of the tank's threat, CAN exceed 100
        local r, g, b = ThreatColor(status, isTanking)

        -- Aggro-% text (your threat on this unit), like Blizzard's numeric threat.
        -- Compute the true uncapped percentage from threat VALUES (group-relative)
        -- so it can exceed 255% -- the raw API percentage is capped. Falls back to
        -- the raw/scaled value when values aren't available.
        local pctForText = ComputeRelThreatPct(unit, rawThreatPct or threatPct)
        if frame.threatText then
            if pctForText and pctForText > 0 then
                frame.threatText:SetTextColor(r, g, b)
                frame.threatText:SetText(math.floor(pctForText) .. (isTanking and "% AGGRO" or "%"))
                frame.threatText:Show()
            else
                frame.threatText:Hide()
            end
        end

        -- Thin threat bar (separate toggle).
        if db.threatBar == false then
            if frame.threatBar then frame.threatBar:Hide() end
        elseif threatPct then
            local bar = EnsureThreatBar(frame)
            bar:SetValue(math.min(100, threatPct))
            bar:SetStatusBarColor(r, g, b)
            bar:Show()
        elseif frame.threatBar then
            frame.threatBar:Hide()
        end
        return
    end

    if frame.threatText then frame.threatText:Hide() end
end

-- Update name
function UnitFrames:UpdateName(unit)
    local frame = self.frames[unit]
    if not frame or not frame.nameText then return end

    local name = UnitName(unit)
    if name then
        -- UnitName is secret for enemy players in arena; SetText accepts the
        -- secret string, but we can only measure/truncate a readable one.
        if not Util.IsSecret(name) and #name > 12 then
            name = name:sub(1, 11) .. ".."
        end
        frame.nameText:SetText(name)

        local r, g, b = GetUnitColor(unit)
        frame.nameText:SetTextColor(r, g, b)
    end
end

-- Update level
function UnitFrames:UpdateLevel(unit)
    local frame = self.frames[unit]
    if not frame or not frame.levelText then return end

    local level = UnitLevel(unit)
    local classification = UnitClassification(unit)

    local str = level > 0 and tostring(level) or "??"
    local isElite = false
    local isRare = false

    if classification == "elite" then
        str = str .. "+"
        isElite = true
    elseif classification == "rareelite" then
        str = str .. "++"
        isElite = true
        isRare = true
    elseif classification == "rare" then
        str = "R" .. str
        isRare = true
    elseif classification == "worldboss" then
        str = "Boss"
        isElite = true
    end

    frame.levelText:SetText(str)

    local color = GetCreatureDifficultyColor(level)
    frame.levelText:SetTextColor(color.r, color.g, color.b)

    -- Update Rare indicator (star above portrait)
    if frame.rareIndicator then
        if isRare and not isElite then
            frame.rareIndicator:Show()
        else
            frame.rareIndicator:Hide()
        end
    end

    -- Show skull icon for bosses/elites before name
    if frame.skullIcon then
        if classification == "worldboss" or classification == "boss" then
            frame.skullIcon:Show()
        elseif isElite then
            frame.skullIcon:Show()
        else
            frame.skullIcon:Hide()
        end
    end

    -- Color portrait border based on classification
    if frame.portraitBg then
        if classification == "worldboss" then
            frame.portraitBg:SetBackdropBorderColor(1, 0.1, 0.1, 1)
        elseif isRare and isElite then
            frame.portraitBg:SetBackdropBorderColor(0.8, 0.4, 1, 1)
        elseif isElite then
            frame.portraitBg:SetBackdropBorderColor(1, 0.85, 0, 1)
        elseif isRare then
            frame.portraitBg:SetBackdropBorderColor(0.7, 0.7, 1, 1)
        else
            local r, g, b = GetUnitColor(unit)
            frame.portraitBg:SetBackdropBorderColor(r * 0.6, g * 0.6, b * 0.6, 1)
        end
    end
end

-- Update aura durations (called by timer)
function UnitFrames:UpdateAuraDurations(unit)
    -- No-op: aura timers are now rendered by each icon's Cooldown frame
    -- (SetCooldownFromDurationObject), which animates itself every frame and is
    -- secret-safe in combat. No manual per-tick text update is needed.
end

-- Update auras with row wrapping (buffs AND debuffs for all units)
function UnitFrames:UpdateAuras(unit)
    local frame = self.frames[unit]
    if not frame then return end

    -- If unit doesn't exist, hide all aura icons and return
    if not UnitExists(unit) then
        if frame.buffIcons then
            for _, icon in ipairs(frame.buffIcons) do
                icon:Hide()
            end
        end
        if frame.debuffIcons then
            for _, icon in ipairs(frame.debuffIcons) do
                icon:Hide()
            end
        end
        return
    end

    local auraSettings = self:GetAuraSettings(unit)
    local tr, tg, tb = GetThemeColor()

    -- Helper to update a set of aura icons
    local function UpdateAuraIcons(icons, container, mover, auraFunc, showSetting, isBuff, maxIcons, iconSize, perRow, ownOnly)
        -- Hide mover if setting is off
        if mover then
            if showSetting then
                mover:Show()
            else
                mover:Hide()
            end
        end

        if not icons or not showSetting then
            if icons then
                for _, icon in ipairs(icons) do icon:Hide() end
            end
            return
        end

        for _, icon in ipairs(icons) do
            icon:Hide()
        end

        -- Collect (apply the "own only" filter), then sort soonest-expiring first
        -- (permanent / secret-duration auras go last). Stable by aura index.
        local list = {}
        for i = 1, 40 do
            local auraData = auraFunc(unit, i)
            if not auraData then break end
            local passes = true
            if ownOnly then
                -- sourceUnit is a SECRET string in 12.0.7 -- comparing it taints.
                -- The plain isFromPlayerOrPlayerPet flag answers "is this mine?"
                -- safely; fall back to a Plain sourceUnit check on older clients,
                -- and pass through when ownership is unreadable (don't hide our
                -- own auras just because the source is secret).
                local own = Util.Plain(auraData.isFromPlayerOrPlayerPet)
                if own == nil then
                    local src = Util.Plain(auraData.sourceUnit)
                    if src ~= nil then
                        own = (src == "player" or src == "pet" or src == "vehicle")
                    else
                        own = true
                    end
                end
                passes = own and true or false
            end
            -- Block-/Whitelist by spellID (secret spellIds in arena/M+ can't be
            -- matched -> they pass through). Mode "off" = no filtering.
            if passes then
                local mode = self.db.auraFilterMode
                if mode == "block" or mode == "allow" then
                    local sid = Util.Plain(auraData.spellId)
                    if sid then
                        if mode == "block" then
                            if self.db.auraBlock and self.db.auraBlock[sid] then passes = false end
                        else -- allow (whitelist): only listed spells show
                            if not (self.db.auraAllow and self.db.auraAllow[sid]) then passes = false end
                        end
                    end
                end
            end
            if passes then
                auraData._index = i
                list[#list + 1] = auraData
            end
        end
        table.sort(list, function(x, y)
            local ex = Util.Plain(x.expirationTime); if ex == 0 then ex = nil end
            local ey = Util.Plain(y.expirationTime); if ey == 0 then ey = nil end
            if ex and ey then return ex < ey end
            if ex then return true end
            if ey then return false end
            return (x._index or 0) < (y._index or 0)
        end)

        for auraIndex = 1, math.min(#list, maxIcons) do
            local icon = icons[auraIndex]
            local auraData = list[auraIndex]
            if icon then
                icon.texture:SetTexture(auraData.icon)
                -- Gold highlight on auras the game flags "important" (12.0.7).
                -- spellId may be secret -> hand it straight through; the alpha
                -- setter consumes the secret boolean without us reading it.
                if icon.impGlow then
                    Util.SetAlphaFromBoolean(icon.impGlow, Util.IsSpellImportant(auraData.spellId))
                end
                icon.unit = unit
                icon.auraIndex = auraData._index
                icon.isDebuff = not isBuff
                icon.expirationTime = Util.Plain(auraData.expirationTime)

                -- Position with row wrapping
                local row = math.floor((auraIndex - 1) / perRow)
                local col = (auraIndex - 1) % perRow
                icon:ClearAllPoints()
                icon:SetPoint("TOPLEFT", col * (iconSize + 2), -row * (iconSize + 2))
                icon:SetSize(iconSize, iconSize)
                Util.StyleCooldownText(icon.cd, iconSize)

                -- Update icon internal elements
                if icon.texture then
                    icon.texture:ClearAllPoints()
                    icon.texture:SetPoint("TOPLEFT", 1, -1)
                    icon.texture:SetPoint("BOTTOMRIGHT", -1, 1)
                end

                -- Border color
                if isBuff then
                    -- PvP: purge/spellsteal-able buffs light up bright blue so you
                    -- instantly see what to strip. isStealable can be secret in
                    -- arena -> Plain() guard; falls back to the normal border.
                    local stealable = (self.db.purgeHighlight ~= false) and Util.Plain(auraData.isStealable)
                    if stealable then
                        icon:SetBackdropBorderColor(0.35, 0.75, 1, 1)
                    else
                        icon:SetBackdropBorderColor(tr, tg, tb, 0.8)
                    end
                else
                    -- Debuff - color by type (dispelName may be secret in arena)
                    local dn = Util.Plain(auraData.dispelName)
                    if dn and DebuffTypeColor and DebuffTypeColor[dn] then
                        local color = DebuffTypeColor[dn]
                        icon:SetBackdropBorderColor(color.r, color.g, color.b, 1)
                    else
                        icon:SetBackdropBorderColor(0.8, 0.2, 0.2, 1)
                    end
                end

                -- Timer: drive the Cooldown swipe + countdown numbers from the
                -- aura's DurationObject. This is secret-safe and keeps working in
                -- combat, where duration/expirationTime are secret values that can
                -- neither be subtracted nor formatted. The manual bottom text is
                -- cleared because the cooldown renders the numbers itself.
                Util.SetAuraCooldown(icon.cd, unit, auraData.auraInstanceID)
                icon.duration:SetText("")

                -- Stacks
                local apps = Util.Plain(auraData.applications)
                if apps and apps > 1 then
                    icon.stacks:SetText(apps)
                else
                    icon.stacks:SetText("")
                end

                icon:Show()
            end
        end
    end

    -- "Only my own debuffs/DoTs" filter (target + focus). Hides foreign debuffs
    -- cast by other party/raid/world players so only YOUR DoTs show.
    local ownDebuffs = self.db.ownDebuffsOnly == true

    -- Target auras
    if unit == "target" then
        local showBuffs = self.db.showTargetBuffs ~= false
        local showDebuffs = self.db.showTargetDebuffs ~= false
        UpdateAuraIcons(frame.buffIcons, frame.buffContainer, frame.buffMover, C_UnitAuras.GetBuffDataByIndex, showBuffs, true, auraSettings.maxBuffs, auraSettings.buffSize, auraSettings.perRow)
        UpdateAuraIcons(frame.debuffIcons, frame.debuffContainer, frame.debuffMover, C_UnitAuras.GetDebuffDataByIndex, showDebuffs, false, auraSettings.maxDebuffs, auraSettings.debuffSize, auraSettings.perRow, ownDebuffs)
    end

    -- Focus auras
    if unit == "focus" then
        local showBuffs = self.db.showFocusBuffs ~= false
        local showDebuffs = self.db.showFocusDebuffs ~= false
        UpdateAuraIcons(frame.buffIcons, frame.buffContainer, frame.buffMover, C_UnitAuras.GetBuffDataByIndex, showBuffs, true, auraSettings.maxBuffs, auraSettings.buffSize, auraSettings.perRow)
        UpdateAuraIcons(frame.debuffIcons, frame.debuffContainer, frame.debuffMover, C_UnitAuras.GetDebuffDataByIndex, showDebuffs, false, auraSettings.maxDebuffs, auraSettings.debuffSize, auraSettings.perRow, ownDebuffs)
    end

    -- Player auras
    if unit == "player" then
        local showBuffs = self.db.showPlayerBuffs == true
        local showDebuffs = self.db.showPlayerDebuffs ~= false
        UpdateAuraIcons(frame.buffIcons, frame.buffContainer, frame.buffMover, C_UnitAuras.GetBuffDataByIndex, showBuffs, true, auraSettings.maxBuffs, auraSettings.buffSize, auraSettings.perRow)
        UpdateAuraIcons(frame.debuffIcons, frame.debuffContainer, frame.debuffMover, C_UnitAuras.GetDebuffDataByIndex, showDebuffs, false, auraSettings.maxDebuffs, auraSettings.debuffSize, auraSettings.perRow)
    end
end

-- Unlock unit frame auras for moving
function UnitFrames:UnlockAuras()
    self.aurasUnlocked = true
    local tr, tg, tb = GetThemeColor()

    if self.auraMovers then
        for key, mover in pairs(self.auraMovers) do
            mover:EnableMouse(true)
            mover.overlay:Show()
            mover.label:Show()
            if mover.resizeHandle then
                mover.resizeHandle:Show()
            end

            -- Color border based on buff/debuff
            if key:find("Debuff") then
                mover:SetBackdropBorderColor(0.9, 0.3, 0.3, 1)
            else
                mover:SetBackdropBorderColor(tr, tg, tb, 1)
            end
        end
    end

    print("|cff00ff00JugoUI|r: Unit Frame Auras unlocked - drag to move, resize from bottom-right")
end

-- Lock unit frame auras
function UnitFrames:LockAuras()
    self.aurasUnlocked = false

    if self.auraMovers then
        for _, mover in pairs(self.auraMovers) do
            mover:EnableMouse(false)
            mover.overlay:Hide()
            mover.label:Hide()
            if mover.resizeHandle then
                mover.resizeHandle:Hide()
            end
            mover:SetBackdropBorderColor(0, 0, 0, 0)
        end
    end

    -- Update clipping after locking
    self:UpdateAuraClipping()

    print("|cff00ff00JugoUI|r: Unit Frame Auras locked")
end

-- Update aura clipping (hide auras outside mover bounds)
function UnitFrames:UpdateAuraClipping()
    if not self.db.clipAurasToBounds then return end

    for unit, frame in pairs(self.frames) do
        -- Check buff icons
        if frame.buffMover and frame.buffIcons then
            local mover = frame.buffMover
            local moverLeft, moverBottom, moverWidth, moverHeight = mover:GetRect()
            if moverLeft then
                local moverRight = moverLeft + moverWidth
                local moverTop = moverBottom + moverHeight

                for _, icon in pairs(frame.buffIcons) do
                    if icon:IsShown() then
                        local iconLeft, iconBottom, iconWidth, iconHeight = icon:GetRect()
                        if iconLeft then
                            local iconRight = iconLeft + iconWidth
                            local iconTop = iconBottom + iconHeight

                            local outsideBounds = (iconRight < moverLeft) or (iconLeft > moverRight) or
                                                  (iconTop < moverBottom) or (iconBottom > moverTop)
                            icon:SetAlpha(outsideBounds and 0 or 1)
                        end
                    end
                end
            end
        end

        -- Check debuff icons
        if frame.debuffMover and frame.debuffIcons then
            local mover = frame.debuffMover
            local moverLeft, moverBottom, moverWidth, moverHeight = mover:GetRect()
            if moverLeft then
                local moverRight = moverLeft + moverWidth
                local moverTop = moverBottom + moverHeight

                for _, icon in pairs(frame.debuffIcons) do
                    if icon:IsShown() then
                        local iconLeft, iconBottom, iconWidth, iconHeight = icon:GetRect()
                        if iconLeft then
                            local iconRight = iconLeft + iconWidth
                            local iconTop = iconBottom + iconHeight

                            local outsideBounds = (iconRight < moverLeft) or (iconLeft > moverRight) or
                                                  (iconTop < moverBottom) or (iconBottom > moverTop)
                            icon:SetAlpha(outsideBounds and 0 or 1)
                        end
                    end
                end
            end
        end
    end
end

-- Reset aura positions
function UnitFrames:ResetAuraPositions()
    self.db.auraPositions = {}

    -- Reposition all aura movers to defaults
    for unit, frame in pairs(self.frames) do
        if frame.buffMover then
            frame.buffMover:ClearAllPoints()
            if unit == "player" then
                frame.buffMover:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 46, 20)
            else
                frame.buffMover:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 46, -26)
            end
        end

        if frame.debuffMover then
            frame.debuffMover:ClearAllPoints()
            if unit == "player" then
                frame.debuffMover:SetPoint("BOTTOMLEFT", frame.buffMover, "TOPLEFT", 0, 4)
            else
                frame.debuffMover:SetPoint("TOPLEFT", frame.buffMover, "BOTTOMLEFT", 0, -4)
            end
        end
    end

    print("|cff00ff00JugoUI|r: Unit Frame Aura positions reset")
end

-- Flat style (Phase 2): a plain status-bar fill + hidden gloss overlays so the
-- bars match the action-bar look. Gated by the global flat-style toggle.
local FLAT_BAR_TEX = "Interface\\AddOns\\JugoUI\\Textures\\Flat"
function UnitFrames:ApplyBarStyle(frame)
    local flat = JugoUI.Util.IsFlat()
    if frame.healthBar then
        frame.healthBar:SetStatusBarTexture(flat and FLAT_BAR_TEX or JugoUI.Skin:Tex("unitframe", "healthFill"))
    end
    if frame.powerBar then
        frame.powerBar:SetStatusBarTexture(flat and FLAT_BAR_TEX or JugoUI.Skin:Tex("unitframe", "powerFill"))
    end
    -- Hide the glossy gradient overlays in flat mode (keep the thin top line/spark)
    if frame.healthGrad then frame.healthGrad:SetShown(not flat) end
    if frame.healthShine then frame.healthShine:SetShown(not flat) end
    if frame.powerShine then frame.powerShine:SetShown(not flat) end
end

-- Apply settings in realtime
function UnitFrames:ApplySettings()
    if not self.db then return end

    local tr, tg, tb, ta = GetThemeColor()

    -- Update all frames
    for unit, frame in pairs(self.frames) do
        -- Update border color
        frame:SetBackdropBorderColor(tr, tg, tb, ta)

        -- Bar style (flat / glossy) -- texture change resets fill colour, so the
        -- UpdateHealth/UpdatePower below re-apply it.
        self:ApplyBarStyle(frame)

        -- Update portrait
        if frame.portrait then
            self:UpdatePortrait(unit)
        end

        -- Update health + power display (re-applies the bar colour)
        self:UpdateHealth(unit)
        self:UpdatePower(unit)
    end

    -- Update aura display
    for unit in pairs(self.frames) do
        self:UpdateAuras(unit)
    end

    -- Update cooldown trackers (theme color and scale)
    if self.cooldownTrackers then
        local scale = (self.db.cooldownTrackerScale or 100) / 100
        local showTrackers = self.db.showCooldownTrackers ~= false  -- Default true
        for trackerType, tracker in pairs(self.cooldownTrackers) do
            if tracker then
                tracker:SetBackdropBorderColor(tr, tg, tb, 0.9)
                tracker:SetScale(scale)
                tracker:SetShown(showTrackers)
            end
        end
    end
end

-- Unlock frames for moving
function UnitFrames:UnlockFrames()
    local tr, tg, tb = GetThemeColor()
    self.unlocked = true

    for unit, frame in pairs(self.frames) do
        -- Show visual indicator
        if not frame.unlockOverlay then
            local overlay = frame:CreateFontString(nil, "OVERLAY")
            overlay:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
            overlay:SetPoint("CENTER")
            overlay:SetText(unit:upper())
            overlay:SetTextColor(1, 1, 0)
            frame.unlockOverlay = overlay
        end
        frame.unlockOverlay:Show()
        frame:SetBackdropBorderColor(1, 1, 0, 1)
    end
end

-- Lock frames
function UnitFrames:LockFrames()
    local tr, tg, tb = GetThemeColor()
    self.unlocked = false

    for unit, frame in pairs(self.frames) do
        if frame.unlockOverlay then
            frame.unlockOverlay:Hide()
        end
        frame:SetBackdropBorderColor(tr, tg, tb, 0.8)
    end
end

-- Unlock castbars for moving/resizing
function UnitFrames:UnlockCastbars()
    self.castbarsUnlocked = true

    for unit, frame in pairs(self.frames) do
        if frame.castBg then
            frame.castBg:Show()
            frame.castBg:SetBackdropBorderColor(1, 1, 0, 1)
            if frame.castBg.resizeHandle then
                frame.castBg.resizeHandle:Show()
            end

            -- Add label
            if not frame.castBg.unlockLabel then
                local label = frame.castBg:CreateFontString(nil, "OVERLAY")
                label:SetFont("Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
                label:SetPoint("CENTER")
                label:SetText(unit:upper() .. " Cast")
                label:SetTextColor(1, 1, 0)
                frame.castBg.unlockLabel = label
            end
            frame.castBg.unlockLabel:Show()
        end
    end

    print("|cff00ff00JugoUI|r: Castbars unlocked! Drag to move, resize from corner.")
end

-- Lock castbars
function UnitFrames:LockCastbars()
    local tr, tg, tb = GetThemeColor()
    self.castbarsUnlocked = false

    for unit, frame in pairs(self.frames) do
        if frame.castBg then
            frame.castBg:Hide()
            frame.castBg:SetBackdropBorderColor(tr, tg, tb, 0.8)
            if frame.castBg.resizeHandle then
                frame.castBg.resizeHandle:Hide()
            end
            if frame.castBg.unlockLabel then
                frame.castBg.unlockLabel:Hide()
            end
        end
    end

    print("|cff00ff00JugoUI|r: Castbars locked!")
end

-- Register with Core
local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("UnitFrames", UnitFrames)
    end
end

-- Initialize on PLAYER_LOGIN
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(0.5, function()
        RegisterModule()
        UnitFrames:Initialize()
    end)
end)
