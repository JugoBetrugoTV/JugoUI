-- JugoUI Player Buffs
-- The player's own buff / debuff display (top right). Retail 12.1 draws the
-- auras through Blizzard's AuraContainer (the only thing that can still show
-- them in combat); clients without it (Classic) get self-drawn icons.
--
-- Blizzard's own BuffFrame / DebuffFrame are handled by the Buffs module
-- (Buffs:Evaluate), which parks them while this module is on.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras

local PB = JugoUI.Core:CreateModule("PlayerBuffs", true)
PB.dbKey = "playerBuffs"                 -- the profile section is camel-cased
JugoUI.PlayerBuffs = PB

PB.defaults = {
    enabled = true,
    hideBlizzardWhenOff = false,
    buffSize = 32, debuffSize = 36,
    buffsPerRow = 12, debuffsPerRow = 8,
    showBuffDurations = true, showDebuffDurations = true,
    buffGrowth = "LEFT", debuffGrowth = "LEFT",
}

PB.buffIcons, PB.debuffIcons = {}, {}   -- fallback renderer pools
PB.unlocked = false

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local SPACING = 4
local MAX = { buff = 40, debuff = 20 }

-- kind -> names, settings and default spot
local KINDS = {
    buff = {
        name = "JugoUI_BuffContainer", posKey = "buffPosition", label = "BUFFS",
        size = "buffSize", perRow = "buffsPerRow", growth = "buffGrowth", durations = "showBuffDurations",
        sizeDefault = 32, perRowDefault = 12, rows = 3,
        group = { key = "buffs", filter = "HELPFUL" },
    },
    debuff = {
        name = "JugoUI_DebuffContainer", posKey = "debuffPosition", label = "DEBUFFS",
        size = "debuffSize", perRow = "debuffsPerRow", growth = "debuffGrowth", durations = "showDebuffDurations",
        sizeDefault = 36, perRowDefault = 8, rows = 2,
        group = { key = "debuffs", filter = "HARMFUL" },
    },
}
local KIND_ORDER = { "buff", "debuff" }

local function Buffs() return JugoUI.Buffs end

-- ---- settings ---------------------------------------------------------------------------------
function PB:Metrics(kind)
    local def = KINDS[kind]
    return {
        size = self:GetSetting(def.size) or def.sizeDefault,
        perRow = self:GetSetting(def.perRow) or def.perRowDefault,
        growth = self:GetSetting(def.growth),
        showDuration = self:GetSetting(def.durations) ~= false,
    }
end

-- Kept under its old name: shared by the container setup and the live update.
function PB:GetContainerSettings(kind)
    return self:Metrics(kind)
end

function PB:ContainerSize(kind)
    local m, def = self:Metrics(kind), KINDS[kind]
    return m.perRow * (m.size + SPACING), m.size * def.rows
end

-- ---- holders ----------------------------------------------------------------------------------------
function PB:ContainerOf(kind)
    return kind == "buff" and self.buffContainer or self.debuffContainer
end

function PB:PlaceContainer(kind)
    local container, def = self:ContainerOf(kind), KINDS[kind]
    if not container then return end
    local pos = self:GetSetting(def.posKey)
    container:ClearAllPoints()
    if type(pos) == "table" and pos[1] then
        container:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    elseif kind == "buff" then
        container:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -180, -5)
    else
        container:SetPoint("TOPRIGHT", self.buffContainer, "BOTTOMRIGHT", 0, -10)
    end
end

function PB:BuildContainer(kind)
    if self:ContainerOf(kind) then return self:ContainerOf(kind) end
    local def = KINDS[kind]
    local container = CreateFrame("Frame", def.name, UIParent)
    container:SetSize(self:ContainerSize(kind))

    -- movable only while unlocked (otherwise it would eat buff clicks / tooltips)
    container:SetMovable(true)
    container:EnableMouse(false)
    container:RegisterForDrag("LeftButton")
    container:SetScript("OnDragStart", function(frame)
        if PB.unlocked and not InCombatLockdown() then frame:StartMoving() end
    end)
    container:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, relPoint, x, y = frame:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        PB:SetSetting(def.posKey, { point, relPoint, x, y })
    end)

    if kind == "buff" then self.buffContainer = container else self.debuffContainer = container end
    self:PlaceContainer(kind)
    return container
end

-- ---- Blizzard AuraContainer renderer ---------------------------------------------------------------
-- Build both containers; when only one succeeds nothing is left half-built.
function PB:SetupAuraContainers()
    local AC = JugoUI.AuraContainer
    if not (AC and AC.IsAvailable()) then return false end

    local function create(kind, extra)
        local def, m = KINDS[kind], self:Metrics(kind)
        local cfg = {
            unit = "player", key = def.group.key, filter = def.group.filter,
            size = m.size, perRow = m.perRow, growth = m.growth, max = MAX[kind], spacing = SPACING,
            showDuration = m.showDuration,
        }
        for k, v in pairs(extra) do cfg[k] = v end
        return AC.Create(self:ContainerOf(kind), cfg)
    end

    local buffAC = create("buff", { cancelOnRightClick = true })
    if not buffAC then return false end
    local debuffAC = create("debuff", { dispelBorder = true })
    if not debuffAC then
        buffAC:SetEnabled(false)
        buffAC:Hide()
        return false
    end
    self.buffAC, self.debuffAC = buffAC, debuffAC
    return true
end

function PB:SetContainersActive(on)
    for _, ac in ipairs({ self.buffAC, self.debuffAC }) do
        ac:SetEnabled(on)
        ac:SetShown(on)
    end
end

-- ---- self-drawn fallback renderer (no AuraContainer: Classic) ---------------------------------------------
function PB:CreateIcon(kind)
    local def, m = KINDS[kind], self:Metrics(kind)
    local parent, pool = self:ContainerOf(kind), kind == "buff" and self.buffIcons or self.debuffIcons
    local size = m.size

    local icon = CreateFrame("Button", nil, parent, "BackdropTemplate")
    icon:SetSize(size, size)
    icon:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = JugoUI.Px(1) })
    icon:SetBackdropColor(0, 0, 0, 0.9)
    if kind == "buff" then
        icon:SetBackdropBorderColor(Util.IconBorderColor())
    else
        icon:SetBackdropBorderColor(0.8, 0.2, 0.2, 1)    -- debuffs stay red (semantic)
    end

    icon.texture = icon:CreateTexture(nil, "ARTWORK")
    icon.texture:SetPoint("TOPLEFT", 2, -2)
    icon.texture:SetPoint("BOTTOMRIGHT", -2, 2)
    icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- native countdown numbers come from the duration OBJECT, so they work even
    -- when the aura's expirationTime is secret
    local cooldown = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    cooldown:SetAllPoints(icon.texture)
    cooldown:SetDrawEdge(false)
    cooldown:SetReverse(true)
    cooldown:SetHideCountdownNumbers(not m.showDuration)
    if Util.StyleCooldownText then Util.StyleCooldownText(cooldown, size) end
    icon.cooldown = cooldown

    -- the stack count has to sit above the cooldown swipe
    local holder = CreateFrame("Frame", nil, icon)
    holder:SetAllPoints()
    holder:SetFrameLevel(cooldown:GetFrameLevel() + 5)
    icon.stacks = holder:CreateFontString(nil, "OVERLAY")
    icon.stacks:SetFont(FONT, size > 30 and 11 or 9, "OUTLINE")
    icon.stacks:SetPoint("TOPRIGHT", -1, -1)
    icon.stacks:SetTextColor(1, 1, 1)

    icon:EnableMouse(not self.unlocked)
    icon:SetScript("OnEnter", function(self2)
        if not self2.auraIndex then return end
        GameTooltip:SetOwner(self2, "ANCHOR_BOTTOMLEFT")
        local debuff = kind == "debuff"
        -- SetUnitAura exists everywhere that matters; SetUnitBuff/SetUnitDebuff are the old pair.
        -- pcall: in restricted content the aura may not be readable by addon code.
        if GameTooltip.SetUnitAura then
            pcall(GameTooltip.SetUnitAura, GameTooltip, "player", self2.auraIndex, debuff and "HARMFUL" or "HELPFUL")
        elseif debuff and GameTooltip.SetUnitDebuff then
            pcall(GameTooltip.SetUnitDebuff, GameTooltip, "player", self2.auraIndex)
        elseif not debuff and GameTooltip.SetUnitBuff then
            pcall(GameTooltip.SetUnitBuff, GameTooltip, "player", self2.auraIndex)
        end
        GameTooltip:Show()
    end)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)

    if kind == "buff" then
        icon:RegisterForClicks("RightButtonUp")
        icon:SetScript("OnClick", function(self2, button)
            if button == "RightButton" and self2.auraIndex and not InCombatLockdown() and CancelUnitBuff then
                CancelUnitBuff("player", self2.auraIndex)
            end
        end)
    end

    icon:Hide()
    pool[#pool + 1] = icon
    return icon
end

function PB:AcquireIcon(kind, index)
    local pool = kind == "buff" and self.buffIcons or self.debuffIcons
    return pool[index] or self:CreateIcon(kind)
end

function PB:UpdateIcons(kind)
    if self.renderer ~= "icons" then return end
    local def, m = KINDS[kind], self:Metrics(kind)
    local pool, parent = kind == "buff" and self.buffIcons or self.debuffIcons, self:ContainerOf(kind)
    for _, icon in ipairs(pool) do icon:Hide() end

    local get = kind == "buff" and C_UnitAuras.GetBuffDataByIndex or C_UnitAuras.GetDebuffDataByIndex
    if not get then return end
    local growLeft = m.growth == "LEFT"
    local shown = 0
    for i = 1, 40 do
        local data = get("player", i)
        if not data then break end
        shown = shown + 1
        if shown > MAX[kind] then break end
        local icon = self:AcquireIcon(kind, shown)
        icon.texture:SetTexture(data.icon)
        icon.auraIndex = i

        local row = math.floor((shown - 1) / m.perRow)
        local col = (shown - 1) % m.perRow
        icon:ClearAllPoints()
        if growLeft then
            icon:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(col * (m.size + SPACING)), -(row * (m.size + SPACING)))
        else
            icon:SetPoint("TOPLEFT", parent, "TOPLEFT", col * (m.size + SPACING), -(row * (m.size + SPACING)))
        end

        if kind == "debuff" then
            local dn = Util.Plain(data.dispelName)
            local color = dn and _G.DebuffTypeColor and _G.DebuffTypeColor[dn]
            if color then
                icon:SetBackdropBorderColor(color.r, color.g, color.b, 1)
            else
                icon:SetBackdropBorderColor(0.8, 0.2, 0.2, 1)
            end
        end

        local apps = Util.Plain(data.applications)
        icon.stacks:SetText((apps and apps > 1) and apps or "")

        -- Classic has no GetAuraDuration: plain SetCooldown there (never secret)
        if not Util.SetAuraCooldown(icon.cooldown, "player", data.auraInstanceID) then
            local dur, exp = Util.Plain(data.duration), Util.Plain(data.expirationTime)
            if dur and dur > 0 and exp then
                icon.cooldown:SetCooldown(exp - dur, dur)
                icon.cooldown:Show()
            end
        end
        icon:Show()
    end
end

function PB:UpdateBuffs() self:UpdateIcons("buff") end
function PB:UpdateDebuffs() self:UpdateIcons("debuff") end

function PB:Refresh()
    self:UpdateBuffs()
    self:UpdateDebuffs()
end

-- UNIT_AURA bursts are folded into one update on the next frame.
function PB:QueueUpdate()
    if self.updateQueued then return end
    self.updateQueued = true
    C_Timer.After(0, function()
        self.updateQueued = false
        if self.active and self.renderer == "icons" then self:Refresh() end
    end)
end

function PB:StartIcons()
    if not self.auraFrame then
        local f = CreateFrame("Frame")
        f:SetScript("OnEvent", function() PB:QueueUpdate() end)
        self.auraFrame = f
    end
    pcall(self.auraFrame.RegisterUnitEvent, self.auraFrame, "UNIT_AURA", "player")
    self.auraFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    -- populate now, and once more when the auras have become queryable
    self:Refresh()
    C_Timer.After(0.5, function()
        if self.active and self.renderer == "icons" then self:Refresh() end
    end)
end

function PB:StopIcons()
    if self.auraFrame then self.auraFrame:UnregisterAllEvents() end
    for _, pool in ipairs({ self.buffIcons, self.debuffIcons }) do
        for _, icon in ipairs(pool) do icon:Hide() end
    end
end

-- ---- layout ------------------------------------------------------------------------------------------
-- Re-read sizes / per-row / growth / duration text.
function PB:ApplyLayout()
    for _, kind in ipairs(KIND_ORDER) do
        local container = self:ContainerOf(kind)
        if container then container:SetSize(self:ContainerSize(kind)) end
    end

    if self.renderer == "container" then
        local AC = JugoUI.AuraContainer
        AC.Update(self.buffAC, self:Metrics("buff"))
        AC.Update(self.debuffAC, self:Metrics("debuff"))
        return
    end

    -- sizes and duration text are baked in at creation: re-apply to the pools
    for _, kind in ipairs(KIND_ORDER) do
        local m = self:Metrics(kind)
        for _, icon in ipairs(kind == "buff" and self.buffIcons or self.debuffIcons) do
            icon:SetSize(m.size, m.size)
            icon.stacks:SetFont(FONT, m.size > 30 and 11 or 9, "OUTLINE")
            icon.cooldown:SetHideCountdownNumbers(not m.showDuration)
            if Util.StyleCooldownText then Util.StyleCooldownText(icon.cooldown, m.size) end
            if kind == "buff" then icon:SetBackdropBorderColor(Util.IconBorderColor()) end
        end
    end
    self:Refresh()
end

-- ---- unlock / lock / reset ------------------------------------------------------------------------------------
-- The aura icons are mouse-enabled and cover the holder completely, so while
-- unlocked they would swallow every click: turn their mouse off while moving.
function PB:SetIconsMouseEnabled(on)
    for _, pool in ipairs({ self.buffIcons, self.debuffIcons }) do
        for _, icon in ipairs(pool) do icon:EnableMouse(on) end
    end
end

function PB:BuildOverlay(kind)
    local c = self:ContainerOf(kind)
    if c.unlockOverlay then return end
    -- Child frames (the icons) always draw above the parent's own textures, so
    -- the highlight lives on its own high-level frame. The overlay takes the drag
    -- itself and forwards it to the holder: Blizzard's AuraContainer buttons sit
    -- above the holder and would swallow the click otherwise. Hidden when locked.
    local ov = CreateFrame("Frame", nil, c)
    ov:SetAllPoints()
    ov:SetFrameLevel(c:GetFrameLevel() + 50)
    ov:EnableMouse(true)
    ov:RegisterForDrag("LeftButton")
    ov:SetScript("OnDragStart", function()
        local h = c:GetScript("OnDragStart")
        if h then h(c) end
    end)
    ov:SetScript("OnDragStop", function()
        local h = c:GetScript("OnDragStop")
        if h then h(c) end
    end)
    local t = ov:CreateTexture(nil, "OVERLAY")
    t:SetAllPoints()
    t:SetColorTexture(0.2, 0.6, 1, 0.25)
    local l = ov:CreateFontString(nil, "OVERLAY")
    l:SetFont(FONT, 12, "OUTLINE")
    l:SetPoint("CENTER")
    l:SetText(KINDS[kind].label)
    c.unlockOverlay = ov
end

function PB:Unlock()
    if not self.active then return end
    self.unlocked = true
    self:SetIconsMouseEnabled(false)
    for _, kind in ipairs(KIND_ORDER) do
        self:BuildOverlay(kind)
        local c = self:ContainerOf(kind)
        c:EnableMouse(true)
        c.unlockOverlay:Show()
    end
    Util.Print("Buff-/Debuff-Frames entsperrt - ziehen zum Verschieben.")
end

function PB:Lock(silent)
    self.unlocked = false
    self:SetIconsMouseEnabled(true)
    for _, kind in ipairs(KIND_ORDER) do
        local c = self:ContainerOf(kind)
        if c then
            c:EnableMouse(false)
            if c.unlockOverlay then c.unlockOverlay:Hide() end
        end
    end
    if silent ~= true then Util.Print("Buff-/Debuff-Frames gesperrt.") end
end

-- Back to the default top-right spot (a frame dragged off-screen is otherwise
-- unreachable: the holders only take the mouse while unlocked). The default is
-- stored explicitly, so it is also what you get after the next login.
function PB:ResetPosition()
    local _, buffHeight = self:ContainerSize("buff")
    self:SetSetting("buffPosition", { "TOPRIGHT", "TOPRIGHT", -180, -5 })
    self:SetSetting("debuffPosition", { "TOPRIGHT", "TOPRIGHT", -180, -5 - buffHeight - 10 })
    self:PlaceContainer("buff")
    self:PlaceContainer("debuff")
    if self.renderer == "icons" then self:Refresh() end
    Util.Print("Buff-Position zurückgesetzt.")
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------------
function PB:OnInitialize()
    -- Off from the start but "no buffs at the top right at all": hide Blizzard's.
    local B = Buffs()
    if B then B:Evaluate() end
end

function PB:OnEnable()
    self.active = true
    self:BuildContainer("buff"):Show()
    self:BuildContainer("debuff"):Show()

    if not self.renderer then
        self.renderer = self:SetupAuraContainers() and "container" or "icons"
    end
    if self.renderer == "container" then
        self:SetContainersActive(true)
        self:ApplyLayout()
    else
        self:ApplyLayout()
        self:StartIcons()
    end

    local B = Buffs()
    if B then B:Evaluate() end
end

function PB:OnDisable()
    self.active = false
    if self.unlocked then self:Lock(true) end
    if self.renderer == "container" then
        self:SetContainersActive(false)
    else
        self:StopIcons()
    end
    for _, kind in ipairs(KIND_ORDER) do
        local c = self:ContainerOf(kind)
        if c then c:Hide() end
    end
    local B = Buffs()
    if B then B:Evaluate() end
end

-- Profile change / login: re-read positions and metrics.
function PB:OnUpdate()
    for _, kind in ipairs(KIND_ORDER) do self:PlaceContainer(kind) end
    self:ApplyLayout()
    local B = Buffs()
    if B then B:Evaluate() end
end

-- Called by the config widgets.
function PB:ApplySettings()
    local wasActive = self.active
    self:Sync()
    -- a fresh enable has just applied everything; a running module re-reads
    if wasActive and self.active then self:ApplyLayout() end
    -- "hide Blizzard's buffs when off" may have changed
    local B = Buffs()
    if B then B:Evaluate() end
end
