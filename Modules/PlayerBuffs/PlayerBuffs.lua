-- JugoUI Player Buffs Module
-- Custom buff/debuff display (top right of screen)

local ADDON_NAME, JugoUI = ...
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras

local PlayerBuffs = {}
JugoUI.PlayerBuffs = PlayerBuffs

PlayerBuffs.buffIcons = {}
PlayerBuffs.debuffIcons = {}
PlayerBuffs.enabled = false

local FONT = "Fonts\\FRIZQT__.TTF"

-- Get theme color (uses centralized utility)
local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

-- Format time
local function FormatTime(seconds)
    if seconds > 3600 then
        return format("%dh", math.ceil(seconds / 3600))
    elseif seconds > 60 then
        return format("%dm", math.ceil(seconds / 60))
    elseif seconds > 5 then
        return format("%d", math.ceil(seconds))
    elseif seconds > 0 then
        return format("%.1f", seconds)
    end
    return ""
end

-- Initialize
function PlayerBuffs:Initialize()
    if self.initialized then return end
    self.initialized = true

    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end

    -- Setup defaults
    if not JugoUI.db.profile.playerBuffs then
        JugoUI.db.profile.playerBuffs = {}
    end

    local db = JugoUI.db.profile.playerBuffs

    -- Set defaults
    if db.enabled == nil then db.enabled = true end
    if db.buffSize == nil then db.buffSize = 32 end
    if db.debuffSize == nil then db.debuffSize = 36 end
    if db.buffsPerRow == nil then db.buffsPerRow = 12 end
    if db.debuffsPerRow == nil then db.debuffsPerRow = 8 end
    if db.showBuffDurations == nil then db.showBuffDurations = true end
    if db.showDebuffDurations == nil then db.showDebuffDurations = true end
    if db.buffGrowth == nil then db.buffGrowth = "LEFT" end
    if db.debuffGrowth == nil then db.debuffGrowth = "LEFT" end
    if db.separateBuffsDebuffs == nil then db.separateBuffsDebuffs = true end
    -- Only relevant while the module is OFF: keep Blizzard's buff frame hidden
    -- too, for players who show their buffs elsewhere (unit frame / nameplate)
    -- and want nothing in the top right at all.
    if db.hideBlizzardWhenOff == nil then db.hideBlizzardWhenOff = false end

    self.db = db

    if db.enabled == false then
        -- Module off -> Blizzard's own buffs come back (safe default), unless
        -- the player explicitly asked for no buff display whatsoever.
        if db.hideBlizzardWhenOff then self:HideBlizzardBuffs() end
        return
    end

    self.enabled = true
    self:HideBlizzardBuffs()
    self:CreateBuffContainer()
    self:CreateDebuffContainer()

    -- Retail 12.1: auras are unreadable for addon code in combat, so the
    -- self-drawn icons went blank as soon as a fight started. Blizzard's
    -- AuraContainer renders them securely; our own icons stay as the fallback
    -- for clients without it (Classic), where nothing is restricted.
    if self:SetupAuraContainers() then return end

    self:CreateIconPools()
    self:RegisterEvents()

    -- Initialize runs ~1s after login, so the PLAYER_ENTERING_WORLD that would
    -- have triggered the first refresh is already gone -> buffs stayed blank until
    -- the next aura change. Populate now (+ a short retry once auras are queryable).
    self:UpdateBuffs()
    self:UpdateDebuffs()
    C_Timer.After(0.5, function()
        if PlayerBuffs.enabled then PlayerBuffs:UpdateBuffs(); PlayerBuffs:UpdateDebuffs() end
    end)
end

-- Hide Blizzard buff frame
function PlayerBuffs:HideBlizzardBuffs()
    if BuffFrame then
        BuffFrame:UnregisterAllEvents()
        BuffFrame:Hide()
        BuffFrame:SetScript("OnShow", function(self) self:Hide() end)
    end

    if DebuffFrame then
        DebuffFrame:UnregisterAllEvents()
        DebuffFrame:Hide()
        DebuffFrame:SetScript("OnShow", function(self) self:Hide() end)
    end

    -- Hide consolidated buffs
    if ConsolidatedBuffs then
        ConsolidatedBuffs:Hide()
    end
end

-- Create buff container (top right)
function PlayerBuffs:CreateBuffContainer()
    local tr, tg, tb = GetThemeColor()

    local container = CreateFrame("Frame", "JugoUI_BuffContainer", UIParent)
    container:SetSize(self.db.buffsPerRow * (self.db.buffSize + 4), self.db.buffSize * 3)

    -- Restore position or use default
    local pos = self.db.buffPosition
    if pos then
        container:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        container:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -180, -5)
    end

    -- Movable only while unlocked (otherwise it would eat buff clicks/tooltips)
    container:SetMovable(true)
    container:EnableMouse(false)
    container:RegisterForDrag("LeftButton")
    container:SetScript("OnDragStart", function(self)
        if PlayerBuffs.unlocked and not InCombatLockdown() then self:StartMoving() end
    end)
    container:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        PlayerBuffs.db.buffPosition = {point, relPoint, x, y}
    end)

    self.buffContainer = container
end

-- Create debuff container (below buffs)
function PlayerBuffs:CreateDebuffContainer()
    local tr, tg, tb = GetThemeColor()

    local container = CreateFrame("Frame", "JugoUI_DebuffContainer", UIParent)
    container:SetSize(self.db.debuffsPerRow * (self.db.debuffSize + 4), self.db.debuffSize * 2)

    -- Restore position or use default
    local pos = self.db.debuffPosition
    if pos then
        container:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        container:SetPoint("TOPRIGHT", self.buffContainer, "BOTTOMRIGHT", 0, -10)
    end

    -- Movable only while unlocked (otherwise it would eat buff clicks/tooltips)
    container:SetMovable(true)
    container:EnableMouse(false)
    container:RegisterForDrag("LeftButton")
    container:SetScript("OnDragStart", function(self)
        if PlayerBuffs.unlocked and not InCombatLockdown() then self:StartMoving() end
    end)
    container:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        PlayerBuffs.db.debuffPosition = {point, relPoint, x, y}
    end)

    self.debuffContainer = container
end

-- Self-drawn icon pools (fallback renderer, only used without AuraContainer).
function PlayerBuffs:CreateIconPools()
    for i = 1, 40 do self:CreateBuffIcon(self.buffContainer, i, "buff") end
    for i = 1, 20 do self:CreateBuffIcon(self.debuffContainer, i, "debuff") end
end

-- Container settings derived from the profile (shared by setup + live update).
function PlayerBuffs:GetContainerSettings(kind)
    local db = self.db
    if kind == "buff" then
        return {
            size = db.buffSize or 32, perRow = db.buffsPerRow or 12,
            growth = db.buffGrowth, showDuration = db.showBuffDurations ~= false,
        }
    end
    return {
        size = db.debuffSize or 36, perRow = db.debuffsPerRow or 8,
        growth = db.debuffGrowth, showDuration = db.showDebuffDurations ~= false,
    }
end

-- Build Blizzard AuraContainers inside the movable holders. Returns true when
-- both exist; otherwise nothing is left half-built and the caller falls back.
function PlayerBuffs:SetupAuraContainers()
    local AC = JugoUI.AuraContainer
    if not (AC and AC.IsAvailable()) then return false end

    local b = self:GetContainerSettings("buff")
    local buffAC = AC.Create(self.buffContainer, {
        unit = "player", key = "buffs", filter = "HELPFUL",
        size = b.size, perRow = b.perRow, growth = b.growth, max = 40, spacing = 4,
        showDuration = b.showDuration, cancelOnRightClick = true,
    })
    if not buffAC then return false end

    local d = self:GetContainerSettings("debuff")
    local debuffAC = AC.Create(self.debuffContainer, {
        unit = "player", key = "debuffs", filter = "HARMFUL",
        size = d.size, perRow = d.perRow, growth = d.growth, max = 20, spacing = 4,
        showDuration = d.showDuration, dispelBorder = true,
    })
    if not debuffAC then
        buffAC:SetEnabled(false)
        buffAC:Hide()
        return false
    end

    self.buffAC, self.debuffAC = buffAC, debuffAC
    self.useContainer = true
    return true
end

-- Back to the default top-right spot (a frame dragged off-screen is otherwise
-- unreachable, since the containers only accept mouse input while unlocked).
function PlayerBuffs:ResetPosition()
    if self.db then
        self.db.buffPosition = nil
        self.db.debuffPosition = nil
    end
    if self.buffContainer then
        self.buffContainer:ClearAllPoints()
        self.buffContainer:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -180, -5)
    end
    if self.debuffContainer and self.buffContainer then
        self.debuffContainer:ClearAllPoints()
        self.debuffContainer:SetPoint("TOPRIGHT", self.buffContainer, "BOTTOMRIGHT", 0, -10)
    end
    self:UpdateBuffs()
    self:UpdateDebuffs()
    print((JugoUI.T or function(s) return s end)("|cff00ff00JugoUI:|r Buff-Position zurückgesetzt."))
end

-- The aura icons are mouse-enabled Buttons parented to the container and they
-- cover it completely, so while unlocked they swallow every click and the
-- container's OnDragStart never fires (= "the buffs are locked, I can't drag
-- them"). Turn their mouse off while moving, back on when locked.
function PlayerBuffs:SetIconsMouseEnabled(on)
    for _, list in ipairs({ self.buffIcons, self.debuffIcons }) do
        if list then
            for _, icon in pairs(list) do
                if icon then icon:EnableMouse(on) end
            end
        end
    end
end

-- Unlock / lock the buff + debuff containers (own frames -> they lock perfectly).
function PlayerBuffs:Unlock()
    self.unlocked = true
    self:SetIconsMouseEnabled(false)
    for _, c in ipairs({ self.buffContainer, self.debuffContainer }) do
        if c then
            c:EnableMouse(true)
            if not c.unlockOverlay then
                -- Child frames (the icons) always draw above the parent's own
                -- textures, so the highlight lives on its own high-level frame
                -- -- otherwise it would be hidden behind the auras.
                local ov = CreateFrame("Frame", nil, c)
                ov:SetAllPoints()
                ov:SetFrameLevel(c:GetFrameLevel() + 50)
                -- The overlay itself takes the drag and forwards it to the
                -- holder: Blizzard's AuraContainer buttons sit above the holder
                -- and would swallow the click otherwise. Hidden when locked, so
                -- it never blocks tooltips or right-click cancelling.
                ov:EnableMouse(true)
                ov:RegisterForDrag("LeftButton")
                ov:SetScript("OnDragStart", function()
                    local h = c:GetScript("OnDragStart"); if h then h(c) end
                end)
                ov:SetScript("OnDragStop", function()
                    local h = c:GetScript("OnDragStop"); if h then h(c) end
                end)
                local t = ov:CreateTexture(nil, "OVERLAY")
                t:SetAllPoints()
                t:SetColorTexture(0.2, 0.6, 1, 0.25)
                local l = ov:CreateFontString(nil, "OVERLAY")
                l:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
                l:SetPoint("CENTER")
                l:SetText(c == self.buffContainer and "BUFFS" or "DEBUFFS")
                c.unlockOverlay = ov
                c.unlockLabel = l
            end
            c.unlockOverlay:Show()
            c.unlockLabel:Show()
        end
    end
    print((JugoUI.T or function(s) return s end)("|cff00ff00JugoUI:|r Buff-/Debuff-Frames entsperrt - ziehen zum Verschieben."))
end

function PlayerBuffs:Lock()
    self.unlocked = false
    self:SetIconsMouseEnabled(true)
    for _, c in ipairs({ self.buffContainer, self.debuffContainer }) do
        if c then
            c:EnableMouse(false)
            if c.unlockOverlay then c.unlockOverlay:Hide() end
            if c.unlockLabel then c.unlockLabel:Hide() end
        end
    end
    print((JugoUI.T or function(s) return s end)("|cff00ff00JugoUI:|r Buff-/Debuff-Frames gesperrt."))
end

-- Create a single buff/debuff icon
function PlayerBuffs:CreateBuffIcon(parent, index, iconType)
    local tr, tg, tb = GetThemeColor()
    local size = iconType == "buff" and self.db.buffSize or self.db.debuffSize

    local icon = CreateFrame("Button", nil, parent, "BackdropTemplate")
    icon:SetSize(size, size)
    icon:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    icon:SetBackdropColor(0, 0, 0, 0.9)

    if iconType == "buff" then
        icon:SetBackdropBorderColor(JugoUI.Util.IconBorderColor())
    else
        icon:SetBackdropBorderColor(0.8, 0.2, 0.2, 1)  -- debuffs stay red (semantic)
    end

    -- Icon texture
    local texture = icon:CreateTexture(nil, "ARTWORK")
    texture:SetPoint("TOPLEFT", 2, -2)
    texture:SetPoint("BOTTOMRIGHT", -2, 2)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon.texture = texture

    -- Duration text
    local duration = icon:CreateFontString(nil, "OVERLAY")
    duration:SetFont(FONT, size > 30 and 10 or 8, "OUTLINE")
    duration:SetPoint("BOTTOM", 0, 1)
    duration:SetTextColor(1, 1, 1)
    icon.duration = duration

    -- Stack count
    local stacks = icon:CreateFontString(nil, "OVERLAY")
    stacks:SetFont(FONT, size > 30 and 11 or 9, "OUTLINE")
    stacks:SetPoint("TOPRIGHT", -1, -1)
    stacks:SetTextColor(1, 1, 1)
    icon.stacks = stacks

    -- Cooldown overlay
    local cooldown = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    cooldown:SetAllPoints(texture)
    cooldown:SetDrawEdge(false)
    -- Native countdown numbers: these come from the duration OBJECT and therefore
    -- work even when the aura's expirationTime is SECRET (12.0.7 in instances/raids,
    -- which is why most buff timers were blank). The old custom text relied on a
    -- plain expirationTime and stayed empty. Respect the show-durations setting.
    local showDur
    if iconType == "buff" then showDur = self.db.showBuffDurations ~= false
    else showDur = self.db.showDebuffDurations ~= false end
    cooldown:SetHideCountdownNumbers(not showDur)
    cooldown:SetReverse(true)
    if JugoUI.Util.StyleCooldownText then JugoUI.Util.StyleCooldownText(cooldown, size) end
    icon.cooldown = cooldown

    -- Stack count must sit ABOVE the cooldown swipe; the duration text is now the
    -- native countdown, so the custom duration FontString stays hidden.
    local textHolder = CreateFrame("Frame", nil, icon)
    textHolder:SetAllPoints()
    textHolder:SetFrameLevel(cooldown:GetFrameLevel() + 5)
    stacks:SetParent(textHolder)
    duration:Hide()

    -- Tooltip
    icon:EnableMouse(true)
    icon:SetScript("OnEnter", function(self)
        if self.auraIndex then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
            if iconType == "buff" then
                GameTooltip:SetUnitBuff("player", self.auraIndex)
            else
                GameTooltip:SetUnitDebuff("player", self.auraIndex)
            end
            GameTooltip:Show()
        end
    end)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Right click to cancel (buffs only)
    if iconType == "buff" then
        icon:RegisterForClicks("RightButtonUp")
        icon:SetScript("OnClick", function(self, button)
            if button == "RightButton" and self.auraIndex and not InCombatLockdown() then
                CancelUnitBuff("player", self.auraIndex)
            end
        end)
    end

    icon:Hide()

    if iconType == "buff" then
        self.buffIcons[index] = icon
    else
        self.debuffIcons[index] = icon
    end
end

-- Register events
function PlayerBuffs:RegisterEvents()
    local f = CreateFrame("Frame")
    f:RegisterEvent("UNIT_AURA")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")

    f:SetScript("OnEvent", function(_, event, unit)
        if unit == "player" or event == "PLAYER_ENTERING_WORLD" then
            self:UpdateBuffs()
            self:UpdateDebuffs()
        end
    end)

    self.eventFrame = f

    -- (No duration ticker anymore: the native cooldown countdown numbers update
    -- themselves -- the old 0.1s OnUpdate only called a no-op since v1.0.102.)
end

-- Update buffs display
function PlayerBuffs:UpdateBuffs()
    if self.useContainer then return end  -- AuraContainer updates itself
    -- Hide all first
    for _, icon in pairs(self.buffIcons) do
        icon:Hide()
    end

    local buffIndex = 0
    local perRow = self.db.buffsPerRow
    local size = self.db.buffSize
    local spacing = 4
    local growLeft = self.db.buffGrowth == "LEFT"

    for i = 1, 40 do
        local auraData = C_UnitAuras.GetBuffDataByIndex("player", i)
        if not auraData then break end

        buffIndex = buffIndex + 1
        local icon = self.buffIcons[buffIndex]
        if icon then
            icon.texture:SetTexture(auraData.icon)
            icon.auraIndex = i
            icon.expirationTime = JugoUI.Util.Plain(auraData.expirationTime)
            icon.duration_val = JugoUI.Util.Plain(auraData.duration)

            -- Position
            local row = math.floor((buffIndex - 1) / perRow)
            local col = (buffIndex - 1) % perRow

            icon:ClearAllPoints()
            if growLeft then
                icon:SetPoint("TOPRIGHT", self.buffContainer, "TOPRIGHT", -(col * (size + spacing)), -(row * (size + spacing)))
            else
                icon:SetPoint("TOPLEFT", self.buffContainer, "TOPLEFT", col * (size + spacing), -(row * (size + spacing)))
            end

            -- Stacks
            local apps = JugoUI.Util.Plain(auraData.applications)
            icon.stacks:SetText((apps and apps > 1) and apps or "")

            -- Cooldown via the secret-safe duration object: shows the native
            -- countdown even when expirationTime is secret (instances/raids).
            -- Classic has no GetAuraDuration -> fall back to plain SetCooldown
            -- (values are never secret there), otherwise timers vanish entirely.
            if not JugoUI.Util.SetAuraCooldown(icon.cooldown, "player", auraData.auraInstanceID) then
                local dur = JugoUI.Util.Plain(auraData.duration)
                local exp = JugoUI.Util.Plain(auraData.expirationTime)
                if dur and dur > 0 and exp then
                    icon.cooldown:SetCooldown(exp - dur, dur)
                    icon.cooldown:Show()
                end
            end

            icon:Show()
        end
    end
end

-- Update debuffs display
function PlayerBuffs:UpdateDebuffs()
    if self.useContainer then return end  -- AuraContainer updates itself
    local tr, tg, tb = GetThemeColor()

    -- Hide all first
    for _, icon in pairs(self.debuffIcons) do
        icon:Hide()
    end

    local debuffIndex = 0
    local perRow = self.db.debuffsPerRow
    local size = self.db.debuffSize
    local spacing = 4
    local growLeft = self.db.debuffGrowth == "LEFT"

    for i = 1, 40 do
        local auraData = C_UnitAuras.GetDebuffDataByIndex("player", i)
        if not auraData then break end

        debuffIndex = debuffIndex + 1
        local icon = self.debuffIcons[debuffIndex]
        if icon then
            icon.texture:SetTexture(auraData.icon)
            icon.auraIndex = i
            icon.expirationTime = JugoUI.Util.Plain(auraData.expirationTime)
            icon.duration_val = JugoUI.Util.Plain(auraData.duration)

            -- Position
            local row = math.floor((debuffIndex - 1) / perRow)
            local col = (debuffIndex - 1) % perRow

            icon:ClearAllPoints()
            if growLeft then
                icon:SetPoint("TOPRIGHT", self.debuffContainer, "TOPRIGHT", -(col * (size + spacing)), -(row * (size + spacing)))
            else
                icon:SetPoint("TOPLEFT", self.debuffContainer, "TOPLEFT", col * (size + spacing), -(row * (size + spacing)))
            end

            -- Color by debuff type
            local dn = JugoUI.Util.Plain(auraData.dispelName)
            if dn and DebuffTypeColor and DebuffTypeColor[dn] then
                local color = DebuffTypeColor[dn]
                icon:SetBackdropBorderColor(color.r, color.g, color.b, 1)
            else
                icon:SetBackdropBorderColor(0.8, 0.2, 0.2, 1)
            end

            -- Stacks
            local apps = JugoUI.Util.Plain(auraData.applications)
            icon.stacks:SetText((apps and apps > 1) and apps or "")

            -- Cooldown via the secret-safe duration object: shows the native
            -- countdown even when expirationTime is secret (instances/raids).
            -- Classic has no GetAuraDuration -> fall back to plain SetCooldown
            -- (values are never secret there), otherwise timers vanish entirely.
            if not JugoUI.Util.SetAuraCooldown(icon.cooldown, "player", auraData.auraInstanceID) then
                local dur = JugoUI.Util.Plain(auraData.duration)
                local exp = JugoUI.Util.Plain(auraData.expirationTime)
                if dur and dur > 0 and exp then
                    icon.cooldown:SetCooldown(exp - dur, dur)
                    icon.cooldown:Show()
                end
            end

            icon:Show()
        end
    end
end

-- Update durations
function PlayerBuffs:UpdateDurations()
    -- No-op: durations are now shown by the native cooldown countdown numbers
    -- (set via Util.SetAuraCooldown), which self-update and are secret-safe.
    do return end
    if not self.db.showBuffDurations then return end

    local function UpdateIcons(icons, showDuration)
        for _, icon in pairs(icons) do
            if icon:IsShown() and icon.expirationTime then
                local remaining = icon.expirationTime - GetTime()
                if remaining > 0 then
                    icon.duration:SetText(FormatTime(remaining))

                    -- Color by time remaining
                    if remaining <= 5 then
                        icon.duration:SetTextColor(1, 0.2, 0.2)
                    elseif remaining <= 30 then
                        icon.duration:SetTextColor(1, 0.8, 0)
                    else
                        icon.duration:SetTextColor(1, 1, 1)
                    end
                else
                    icon.duration:SetText("")
                end
            elseif icon:IsShown() then
                icon.duration:SetText("")  -- No duration (permanent buff)
            end
        end
    end

    UpdateIcons(self.buffIcons, self.db.showBuffDurations)
    if self.db.showDebuffDurations then
        UpdateIcons(self.debuffIcons, true)
    end
end

-- Apply settings
function PlayerBuffs:ApplySettings()
    if not self.db then return end
    if not self.enabled then return end

    local db = self.db

    -- Holders follow the icon metrics (drag area == what is drawn).
    if self.buffContainer then
        self.buffContainer:SetSize((db.buffsPerRow or 12) * ((db.buffSize or 32) + 4), (db.buffSize or 32) * 3)
    end
    if self.debuffContainer then
        self.debuffContainer:SetSize((db.debuffsPerRow or 8) * ((db.debuffSize or 36) + 4), (db.debuffSize or 36) * 2)
    end

    if self.useContainer then
        local AC = JugoUI.AuraContainer
        AC.Update(self.buffAC, self:GetContainerSettings("buff"))
        AC.Update(self.debuffAC, self:GetContainerSettings("debuff"))
        return
    end

    -- Icon size / duration text are baked in at creation time, so the sliders
    -- did nothing until the next reload -- re-apply them to the existing pools.
    local function applyPool(list, size, showDur)
        if not list then return end
        for _, icon in pairs(list) do
            if icon then
                icon:SetSize(size, size)
                if icon.stacks then icon.stacks:SetFont(FONT, size > 30 and 11 or 9, "OUTLINE") end
                if icon.cooldown then
                    icon.cooldown:SetHideCountdownNumbers(not showDur)
                    if JugoUI.Util.StyleCooldownText then
                        JugoUI.Util.StyleCooldownText(icon.cooldown, size)
                    end
                end
            end
        end
    end

    applyPool(self.buffIcons, db.buffSize or 32, db.showBuffDurations ~= false)
    applyPool(self.debuffIcons, db.debuffSize or 36, db.showDebuffDurations ~= false)

    -- Update buff icons border color (flat = black, else themed)
    for _, icon in pairs(self.buffIcons) do
        icon:SetBackdropBorderColor(JugoUI.Util.IconBorderColor())
    end

    -- Keep the movable containers in sync with the new icon metrics, otherwise
    -- the drag area no longer matches what is drawn.
    if self.buffContainer then
        self.buffContainer:SetSize((db.buffsPerRow or 12) * ((db.buffSize or 32) + 4), (db.buffSize or 32) * 3)
    end
    if self.debuffContainer then
        self.debuffContainer:SetSize((db.debuffsPerRow or 8) * ((db.debuffSize or 36) + 4), (db.debuffSize or 36) * 2)
    end

    -- Refresh display
    self:UpdateBuffs()
    self:UpdateDebuffs()
end

-- Register module
local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("PlayerBuffs", PlayerBuffs)
    end
end

-- Initialize on PLAYER_LOGIN
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1.5, function()
        RegisterModule()
        PlayerBuffs:Initialize()
    end)
end)
