-- JugoUI Unit Frames: auras + the target / focus cast bars
--
-- Aura icons (buffs and debuffs of player / target / focus) sit in movable,
-- resizable movers; the icons are pooled and created when first needed.
-- Aura times are drawn by each icon's Cooldown (DurationObject), the only
-- secret-safe way to show them in combat.
--
-- The cast bars under target and focus exist only while the CastBar module is
-- off (it draws the real ones otherwise).

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras

local UF = JugoUI.UnitFrames

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local AURA_UNITS = { player = true, target = true, focus = true }
local MAX_AURAS = 40

local AURA_DEFAULTS = {
    player = { buffSize = 20, debuffSize = 22, perRow = 8, maxBuffs = 8, maxDebuffs = 8 },
    target = { buffSize = 24, debuffSize = 26, perRow = 8, maxBuffs = 16, maxDebuffs = 16 },
    focus = { buffSize = 20, debuffSize = 22, perRow = 6, maxBuffs = 8, maxDebuffs = 8 },
}

local function Theme() return Util.GetThemeColor() end
local function MediaTex(name)
    local t = JugoUI.Media and JugoUI.Media.textures
    return t and t[name]
end
local function Cap(s) return s:sub(1, 1):upper() .. s:sub(2) end

function UF:GetAuraSettings(unit)
    local d = AURA_DEFAULTS[unit] or AURA_DEFAULTS.target
    local C = Cap(unit)
    return {
        buffSize = self:GetSetting(unit .. "BuffSize") or d.buffSize,
        debuffSize = self:GetSetting(unit .. "DebuffSize") or d.debuffSize,
        perRow = math.max(1, self:GetSetting(unit .. "AurasPerRow") or d.perRow),
        maxBuffs = math.min(MAX_AURAS, self:GetSetting("max" .. C .. "Buffs") or d.maxBuffs),
        maxDebuffs = math.min(MAX_AURAS, self:GetSetting("max" .. C .. "Debuffs") or d.maxDebuffs),
    }
end

-- ---- movers ------------------------------------------------------------------------------------
local function SubTable(self, key)
    local t = self:GetSetting(key)
    if type(t) ~= "table" then
        t = {}
        self:SetSetting(key, t)
    end
    return t
end

function UF:PlaceMover(mover)
    local frame, isDebuff, unit = mover.owner, mover.isDebuff, mover.unit
    local pos = SubTable(self, "auraPositions")[mover.posKey]
    mover:ClearAllPoints()
    if pos then
        mover:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        return
    end
    local portrait = frame.hasPortrait and 46 or 0
    if unit == "player" then
        if isDebuff then
            mover:SetPoint("BOTTOMLEFT", frame.buffMover, "TOPLEFT", 0, 4)
        else
            mover:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", portrait, 20)
        end
    elseif isDebuff then
        mover:SetPoint("TOPLEFT", frame.buffMover, "BOTTOMLEFT", 0, -4)
    else
        mover:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", portrait, -26)
    end
end

function UF:BuildMover(frame, unit, isDebuff)
    local settings = self:GetAuraSettings(unit)
    local posKey = unit .. (isDebuff and "Debuffs" or "Buffs")
    local sizeKey = posKey .. "Size"
    local saved = SubTable(self, "auraSizes")[sizeKey]
    local w = saved and saved.width or settings.perRow * (settings.buffSize + 2)
    local h = saved and saved.height or (unit == "player" and 50 or 80)

    local mover = CreateFrame("Frame", "JugoUI_" .. unit .. "_" .. (isDebuff and "debuff" or "buff") .. "Container", UIParent, "BackdropTemplate")
    mover.owner, mover.unit, mover.isDebuff, mover.posKey, mover.sizeKey = frame, unit, isDebuff, posKey, sizeKey
    mover:SetSize(w, h)
    mover:SetFrameStrata("MEDIUM")
    mover:SetFrameLevel(15)
    mover:SetClampedToScreen(true)
    mover:SetResizable(true)
    if mover.SetResizeBounds then mover:SetResizeBounds(50, 30, 400, 200) end
    mover:SetMovable(true)
    mover:EnableMouse(false)            -- only while unlocked
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", function(m)
        if UF.aurasUnlocked and not InCombatLockdown() then m:StartMoving() end
    end)
    mover:SetScript("OnDragStop", function(m)
        m:StopMovingOrSizing()
        local point, _, relPoint, x, y = m:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        SubTable(UF, "auraPositions")[posKey] = { point, relPoint, x, y }
        UF:SetSetting("auraPositions", SubTable(UF, "auraPositions"))
    end)
    mover:SetBackdrop({ edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    mover:SetBackdropBorderColor(0, 0, 0, 0)

    local handle = CreateFrame("Frame", nil, mover)
    handle:SetSize(16, 16)
    handle:SetPoint("BOTTOMRIGHT", -2, 2)
    handle:EnableMouse(true)
    handle:SetFrameLevel(mover:GetFrameLevel() + 5)
    handle:Hide()
    local tex = handle:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    handle:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then mover:StartSizing("BOTTOMRIGHT") end
    end)
    handle:SetScript("OnMouseUp", function()
        mover:StopMovingOrSizing()
        SubTable(UF, "auraSizes")[sizeKey] = { width = mover:GetWidth(), height = mover:GetHeight() }
        UF:SetSetting("auraSizes", SubTable(UF, "auraSizes"))
        UF:UpdateAuras(unit)
    end)
    handle:SetScript("OnEnter", function() tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight") end)
    handle:SetScript("OnLeave", function() tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up") end)
    mover.resizeHandle = handle

    local overlay = mover:CreateTexture(nil, "BACKGROUND")
    overlay:SetAllPoints()
    if isDebuff then overlay:SetColorTexture(0.5, 0.15, 0.15, 0.4) else overlay:SetColorTexture(0.1, 0.4, 0.2, 0.4) end
    overlay:Hide()
    mover.overlay = overlay

    local label = mover:CreateFontString(nil, "OVERLAY")
    label:SetFont(FONT, 11, "OUTLINE")
    label:SetPoint("CENTER")
    label:SetText(unit:upper() .. " " .. (isDebuff and "DEBUFFS" or "BUFFS") .. "\n" .. JugoUI.T("(Resize: Bottom-Right)"))
    label:Hide()
    mover.label = label

    if isDebuff then frame.debuffMover = mover else frame.buffMover = mover end
    self.auraMovers = self.auraMovers or {}
    self.auraMovers[posKey] = mover
    self:PlaceMover(mover)
    return mover
end

-- The aura UI of a frame is built the first time it is needed.
function UF:EnsureAuraUI(frame)
    if frame.auraUI or not AURA_UNITS[frame.unit] then return frame.auraUI end
    frame.auraUI = true
    self:BuildMover(frame, frame.unit, false)
    self:BuildMover(frame, frame.unit, true)
    -- the debuff mover is anchored to the buff mover, which now exists
    self:PlaceMover(frame.debuffMover)
    frame.buffIcons, frame.debuffIcons = {}, {}
    return true
end

-- ---- icons ---------------------------------------------------------------------------------------
function UF:CreateAuraIcon(parent, size, isDebuff)
    local tr, tg, tb = Theme()
    local icon = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    icon:SetSize(size, size)
    icon:SetBackdrop({ bgFile = WHITE })
    icon:SetBackdropColor(0.03, 0.03, 0.05, 0.9)

    icon.shadow = icon:CreateTexture(nil, "BACKGROUND", nil, -2)
    icon.shadow:SetPoint("TOPLEFT", -3, 3)
    icon.shadow:SetPoint("BOTTOMRIGHT", 3, -3)
    icon.shadow:SetTexture(MediaTex("hqShadow") or MediaTex("glow"))
    icon.shadow:SetVertexColor(0, 0, 0, 0)

    icon.glowColor = icon:CreateTexture(nil, "BACKGROUND", nil, -1)
    icon.glowColor:SetPoint("TOPLEFT", -2, 2)
    icon.glowColor:SetPoint("BOTTOMRIGHT", 2, -2)
    icon.glowColor:SetTexture(MediaTex("hqGlow") or MediaTex("glow"))
    if isDebuff then icon.glowColor:SetVertexColor(0.8, 0.15, 0.15, 0.4) else icon.glowColor:SetVertexColor(tr, tg, tb, 0.25) end

    -- gold glow whose alpha comes from the SECRET "important spell" boolean
    icon.impGlow = icon:CreateTexture(nil, "OVERLAY", nil, 5)
    icon.impGlow:SetPoint("TOPLEFT", -4, 4)
    icon.impGlow:SetPoint("BOTTOMRIGHT", 4, -4)
    icon.impGlow:SetTexture(MediaTex("hqGlow") or MediaTex("glow"))
    icon.impGlow:SetBlendMode("ADD")
    icon.impGlow:SetVertexColor(1, 0.85, 0.1)
    icon.impGlow:SetAlpha(0)

    icon.texture = icon:CreateTexture(nil, "ARTWORK")
    icon.texture:SetPoint("TOPLEFT", 1, -1)
    icon.texture:SetPoint("BOTTOMRIGHT", -1, 1)
    icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local cd = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    cd:SetAllPoints(icon.texture)
    cd:SetDrawEdge(false)
    cd:SetDrawSwipe(true)
    cd:SetSwipeColor(0, 0, 0, 0.55)
    cd:SetReverse(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(cd, size)
    icon.cd = cd

    local gloss = icon:CreateTexture(nil, "OVERLAY", nil, 1)
    gloss:SetPoint("TOPLEFT", 1, -1)
    gloss:SetPoint("BOTTOMRIGHT", -1, 1)
    gloss:SetTexture(WHITE)
    Util.SetGradient(gloss, "VERTICAL", 1, 1, 1, 0.15, 0, 0, 0, 0)

    icon.stacks = icon:CreateFontString(nil, "OVERLAY")
    icon.stacks:SetFont(FONT, 12, "OUTLINE")
    icon.stacks:SetPoint("TOPRIGHT", 1, 1)
    icon.stacks:SetShadowOffset(1, -1)
    icon.stacks:SetShadowColor(0, 0, 0, 1)

    icon:EnableMouse(true)
    icon:SetScript("OnEnter", function(self)
        if not (self.auraIndex and self.unit) then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        -- pcall: in restricted content the aura may not be readable by addon code
        if GameTooltip.SetUnitAura then
            pcall(GameTooltip.SetUnitAura, GameTooltip, self.unit, self.auraIndex, self.isDebuff and "HARMFUL" or "HELPFUL")
        elseif self.isDebuff then
            pcall(GameTooltip.SetUnitDebuff, GameTooltip, self.unit, self.auraIndex)
        else
            pcall(GameTooltip.SetUnitBuff, GameTooltip, self.unit, self.auraIndex)
        end
        GameTooltip:Show()
    end)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return icon
end

local function Acquire(frame, isDebuff, i, size)
    local pool = isDebuff and frame.debuffIcons or frame.buffIcons
    local parent = isDebuff and frame.debuffMover or frame.buffMover
    local icon = pool[i]
    if not icon then
        icon = UF:CreateAuraIcon(parent, size, isDebuff)
        icon:Hide()
        pool[i] = icon
    end
    return icon
end

-- Own-aura test without ever comparing a secret source.
local function IsOwn(data)
    local own = Util.Plain(data.isFromPlayerOrPlayerPet)
    if own == nil then
        local src = Util.Plain(data.sourceUnit)
        if src ~= nil then return src == "player" or src == "pet" or src == "vehicle" end
        return true       -- unreadable: do not hide our own auras
    end
    return own and true or false
end

function UF:PassesAuraFilter(data)
    local mode = self:GetSetting("auraFilterMode")
    if mode ~= "block" and mode ~= "allow" then return true end
    local sid = Util.Plain(data.spellId)
    if not sid then return true end       -- a secret spell cannot be matched
    if mode == "block" then
        local list = self:GetSetting("auraBlock")
        return not (list and list[sid])
    end
    local list = self:GetSetting("auraAllow")
    return list and list[sid] and true or false
end

local function SortByExpiry(a, b)
    local ea = Util.Plain(a.expirationTime); if ea == 0 then ea = nil end
    local eb = Util.Plain(b.expirationTime); if eb == 0 then eb = nil end
    if ea and eb then return ea < eb end
    if ea then return true end
    if eb then return false end
    return (a._index or 0) < (b._index or 0)
end

-- One group (buffs or debuffs) of one frame.
function UF:FillAuras(frame, unit, isDebuff, show, maxIcons, size, perRow, ownOnly)
    local mover = isDebuff and frame.debuffMover or frame.buffMover
    local pool = isDebuff and frame.debuffIcons or frame.buffIcons
    mover:SetShown(show)
    for _, icon in ipairs(pool) do icon:Hide() end
    if not show then return end

    local get = isDebuff and C_UnitAuras.GetDebuffDataByIndex or C_UnitAuras.GetBuffDataByIndex
    local list = {}
    for i = 1, MAX_AURAS do
        local data = get(unit, i)
        if not data then break end
        if (not ownOnly or IsOwn(data)) and self:PassesAuraFilter(data) then
            data._index = i
            list[#list + 1] = data
        end
    end
    table.sort(list, SortByExpiry)

    local tr, tg, tb = Theme()
    local mw, mh = mover:GetWidth(), mover:GetHeight()
    local clip = self:GetSetting("clipAurasToBounds") ~= false
    for n = 1, math.min(#list, maxIcons) do
        local data, icon = list[n], Acquire(frame, isDebuff, n, size)
        icon.unit, icon.auraIndex, icon.isDebuff = unit, data._index, isDebuff
        icon.texture:SetTexture(data.icon)
        local important = Util.IsSpellImportant(data.spellId)
        if important == nil then icon.impGlow:SetAlpha(0) else Util.SetAlphaFromBoolean(icon.impGlow, important) end

        local row, col = math.floor((n - 1) / perRow), (n - 1) % perRow
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", mover, "TOPLEFT", col * (size + 2), -row * (size + 2))
        icon:SetSize(size, size)
        Util.StyleCooldownText(icon.cd, size)
        -- icons that would stick out of their mover are hidden by alpha
        icon:SetAlpha((clip and ((col + 1) * (size + 2) - 2 > mw + 1 or (row + 1) * (size + 2) - 2 > mh + 1)) and 0 or 1)

        if isDebuff then
            local dn = Util.Plain(data.dispelName)
            local c = dn and _G.DebuffTypeColor and _G.DebuffTypeColor[dn]
            if c then icon:SetBackdropBorderColor(c.r, c.g, c.b, 1) else icon:SetBackdropBorderColor(0.8, 0.2, 0.2, 1) end
        else
            -- purgeable buffs light up (isStealable can be secret -> Plain)
            if self:GetSetting("purgeHighlight") ~= false and Util.Plain(data.isStealable) then
                icon:SetBackdropBorderColor(0.35, 0.75, 1, 1)
            else
                icon:SetBackdropBorderColor(tr, tg, tb, 0.8)
            end
        end

        Util.SetAuraCooldown(icon.cd, unit, data.auraInstanceID)
        local apps = Util.Plain(data.applications)
        icon.stacks:SetText((apps and apps > 1) and apps or "")
        icon:Show()
    end
end

function UF:UpdateAuras(unit)
    local frame = self.frames[unit]
    if not (frame and self.live and AURA_UNITS[unit]) then return end
    self:EnsureAuraUI(frame)

    if not UnitExists(unit) then
        for _, icon in ipairs(frame.buffIcons) do icon:Hide() end
        for _, icon in ipairs(frame.debuffIcons) do icon:Hide() end
        return
    end

    local s = self:GetAuraSettings(unit)
    local C = Cap(unit)
    local showBuffs = self:GetSetting("show" .. C .. "Buffs")
    local showDebuffs = self:GetSetting("show" .. C .. "Debuffs")
    -- the player's own buffs are opt-in, everything else opt-out
    if unit == "player" then showBuffs = showBuffs == true else showBuffs = showBuffs ~= false end
    showDebuffs = showDebuffs ~= false
    local ownDebuffs = unit ~= "player" and self:GetSetting("ownDebuffsOnly") == true

    self:FillAuras(frame, unit, false, showBuffs, s.maxBuffs, s.buffSize, s.perRow, false)
    self:FillAuras(frame, unit, true, showDebuffs, s.maxDebuffs, s.debuffSize, s.perRow, ownDebuffs)
end

-- Sizes of the movers follow the settings until the player has resized them.
function UF:RefreshAuraLayout()
    for unit in pairs(AURA_UNITS) do
        local frame = self.frames[unit]
        if frame and frame.auraUI then
            local s = self:GetAuraSettings(unit)
            local sizes = SubTable(self, "auraSizes")
            for _, isDebuff in ipairs({ false, true }) do
                local mover = isDebuff and frame.debuffMover or frame.buffMover
                if not sizes[mover.sizeKey] then
                    mover:SetSize(s.perRow * (s.buffSize + 2), unit == "player" and 50 or 80)
                end
            end
        end
    end
    for unit in pairs(AURA_UNITS) do self:UpdateAuras(unit) end
end

function UF:HideAuraUI()
    for unit in pairs(AURA_UNITS) do
        local frame = self.frames[unit]
        if frame and frame.auraUI then
            frame.buffMover:Hide()
            frame.debuffMover:Hide()
            for _, icon in ipairs(frame.buffIcons) do icon:Hide() end
            for _, icon in ipairs(frame.debuffIcons) do icon:Hide() end
        end
    end
end

function UF:UnlockAuras()
    self.aurasUnlocked = true
    local tr, tg, tb = Theme()
    for unit in pairs(AURA_UNITS) do
        if self.frames[unit] then self:EnsureAuraUI(self.frames[unit]) end
    end
    for key, mover in pairs(self.auraMovers or {}) do
        mover:Show()
        mover:EnableMouse(true)
        mover.overlay:Show()
        mover.label:Show()
        mover.resizeHandle:Show()
        if key:find("Debuff") then mover:SetBackdropBorderColor(0.9, 0.3, 0.3, 1) else mover:SetBackdropBorderColor(tr, tg, tb, 1) end
    end
    Util.Print("Unit-Frame-Auras entsperrt - ziehen zum Verschieben, Größe unten rechts.")
end

function UF:LockAuras(silent)
    self.aurasUnlocked = false
    for _, mover in pairs(self.auraMovers or {}) do
        mover:EnableMouse(false)
        mover.overlay:Hide()
        mover.label:Hide()
        mover.resizeHandle:Hide()
        mover:SetBackdropBorderColor(0, 0, 0, 0)
    end
    if self.live then self:RefreshAuraLayout() end
    if silent ~= true then Util.Print("Unit-Frame-Auras gesperrt.") end
end

function UF:ResetAuraPositions()
    self:SetSetting("auraPositions", {})
    for _, mover in pairs(self.auraMovers or {}) do
        if not mover.isDebuff then self:PlaceMover(mover) end
    end
    for _, mover in pairs(self.auraMovers or {}) do
        if mover.isDebuff then self:PlaceMover(mover) end
    end
    Util.Print("Unit-Frame-Aura-Positionen zurückgesetzt.")
end

-- ---- target / focus cast bars (only while the CastBar module is off) ----------------------------------
local CAST_UNITS = { target = true, focus = true }
local CAST_EVENTS = {
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
}
local CAST_ACTION = {
    UNIT_SPELLCAST_START = "read", UNIT_SPELLCAST_DELAYED = "read", UNIT_SPELLCAST_CHANNEL_START = "read",
    UNIT_SPELLCAST_CHANNEL_UPDATE = "read", UNIT_SPELLCAST_INTERRUPTIBLE = "read", UNIT_SPELLCAST_NOT_INTERRUPTIBLE = "read",
    UNIT_SPELLCAST_STOP = "stop", UNIT_SPELLCAST_FAILED = "stop", UNIT_SPELLCAST_INTERRUPTED = "stop",
    UNIT_SPELLCAST_CHANNEL_STOP = "stop",
}

-- The CastBar module draws the bars while it runs; its own setting decides
-- before it has started.
function UF:CastBarModuleOn()
    local status = JugoUI.Core.moduleStatus.CastBar
    if status ~= nil then return status == true end
    local section = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.castbar
    return not (section and section.enabled == false)
end

function UF:RegisterCastEvents(frame)
    for _, event in ipairs(CAST_EVENTS) do
        pcall(frame.events.RegisterUnitEvent, frame.events, event, frame.unit)
    end
end

function UF:EnsureUnitCast(frame)
    if frame.castBg then return frame.castBg end
    local unit = frame.unit
    local tr, tg, tb = Theme()
    local castBg = CreateFrame("Frame", "JugoUI_" .. unit .. "_CastBar", UIParent, "BackdropTemplate")
    local w = SubTable(self, "castbarWidth")[unit] or frame.cfgW - 50
    local h = SubTable(self, "castbarHeight")[unit] or (unit == "focus" and 20 or 18)
    castBg:SetSize(w, h)
    castBg:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    castBg:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    castBg:SetBackdropBorderColor(tr, tg, tb, 0.8)
    castBg:SetFrameStrata("MEDIUM")
    castBg:SetMovable(true)
    castBg:EnableMouse(false)
    castBg:SetResizable(true)
    if castBg.SetResizeBounds then castBg:SetResizeBounds(100, 14, 400, 40) end
    castBg:RegisterForDrag("LeftButton")
    castBg:Hide()
    frame.castBg = castBg

    local saved = SubTable(self, "castbarPositions")[unit]
    if saved then
        castBg:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        castBg:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 46, -2)
    end
    castBg:SetScript("OnDragStart", function(c) if UF.castbarsUnlocked and not InCombatLockdown() then c:StartMoving() end end)
    castBg:SetScript("OnDragStop", function(c)
        c:StopMovingOrSizing()
        local point, _, relPoint, x, y = c:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        SubTable(UF, "castbarPositions")[unit] = { point, relPoint, x, y }
        UF:SetSetting("castbarPositions", SubTable(UF, "castbarPositions"))
    end)

    local handle = CreateFrame("Button", nil, castBg)
    handle:SetSize(12, 12)
    handle:SetPoint("BOTTOMRIGHT", 0, 0)
    handle:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    handle:Hide()
    handle:SetScript("OnMouseDown", function() if UF.castbarsUnlocked then castBg:StartSizing("BOTTOMRIGHT") end end)
    handle:SetScript("OnMouseUp", function()
        castBg:StopMovingOrSizing()
        SubTable(UF, "castbarWidth")[unit] = castBg:GetWidth()
        SubTable(UF, "castbarHeight")[unit] = castBg:GetHeight()
        UF:SetSetting("castbarWidth", SubTable(UF, "castbarWidth"))
        UF:SetSetting("castbarHeight", SubTable(UF, "castbarHeight"))
    end)
    castBg.resizeHandle = handle
    castBg:SetScript("OnSizeChanged", function(_, _, height) if frame.castIcon then frame.castIcon:SetSize(height, height) end end)

    frame.castBar = CreateFrame("StatusBar", nil, castBg)
    frame.castBar:SetPoint("TOPLEFT", 1, -1)
    frame.castBar:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.castBar:SetStatusBarTexture(WHITE)
    frame.castBar:SetStatusBarColor(1, 0.7, 0)
    frame.castBar:SetMinMaxValues(0, 1)
    frame.castBar:SetValue(0)

    frame.castName = frame.castBar:CreateFontString(nil, "OVERLAY")
    frame.castName:SetFont(FONT, 11, "")
    frame.castName:SetPoint("LEFT", 3, 0)
    frame.castTime = frame.castBar:CreateFontString(nil, "OVERLAY")
    frame.castTime:SetFont(FONT, 11, "")
    frame.castTime:SetPoint("RIGHT", -3, 0)

    frame.castIcon = castBg:CreateTexture(nil, "ARTWORK")
    frame.castIcon:SetSize(h, h)
    frame.castIcon:SetPoint("RIGHT", castBg, "LEFT", -2, 0)
    frame.castIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    frame.castShield = castBg:CreateTexture(nil, "OVERLAY")
    frame.castShield:SetSize(12, 12)
    frame.castShield:SetPoint("LEFT", castBg, "RIGHT", 2, 0)
    frame.castShield:SetTexture("Interface\\CastingBar\\UI-CastingBar-Arena-Shield")
    frame.castShield:Hide()
    return castBg
end

local function CastTick(castBg)
    local frame = castBg.frame
    local now = GetTime()
    if not frame.castStart then castBg:SetScript("OnUpdate", nil); return end
    local progress
    if frame.isChanneling then
        progress = (frame.castEnd - now) / frame.castDuration
        if progress <= 0 then frame.castBar:SetValue(0); castBg:Hide(); castBg:SetScript("OnUpdate", nil); return end
    else
        progress = (now - frame.castStart) / frame.castDuration
        if progress >= 1 then frame.castBar:SetValue(1); castBg:Hide(); castBg:SetScript("OnUpdate", nil); return end
    end
    frame.castBar:SetValue(progress)
    frame.castTime:SetText(("%.1f"):format(frame.castEnd - now))
end

function UF:HideUnitCast(frame)
    if not frame.castBg then return end
    frame.isCasting, frame.isChanneling = false, false
    frame.castBg:SetScript("OnUpdate", nil)
    if not self.castbarsUnlocked then frame.castBg:Hide() end
end

function UF:StartCast(unit)
    local frame = self.frames[unit]
    if not frame or self:CastBarModuleOn() then return end
    local castBg = self:EnsureUnitCast(frame)

    local name, _, texture, startTime, endTime, _, _, notInterruptible = UnitCastingInfo(unit)
    local channeling = false
    if not name then
        name, _, texture, startTime, endTime, _, notInterruptible = UnitChannelInfo(unit)
        channeling = true
    end
    if not name then return self:HideUnitCast(frame) end

    castBg.frame = frame
    frame.castIcon:SetTexture(texture)
    frame.castName:SetText(name)
    frame.isChanneling, frame.isCasting = channeling, not channeling
    if Util.IsSecret(startTime) or Util.IsSecret(endTime) then
        -- enemy cast times are secret (arena / M+): the secure timer drives the fill
        frame.castStart, frame.castEnd, frame.castDuration = nil, nil, nil
        local dur
        if channeling then dur = UnitChannelDuration and UnitChannelDuration(unit)
        else dur = UnitCastingDuration and UnitCastingDuration(unit) end
        if dur and frame.castBar.SetTimerDuration then frame.castBar:SetTimerDuration(dur, 1, channeling and 1 or 0) end
        frame.castTime:SetText("")
        castBg:SetScript("OnUpdate", nil)
    else
        frame.castStart, frame.castEnd = startTime / 1000, endTime / 1000
        frame.castDuration = frame.castEnd - frame.castStart
        frame.castBar:SetValue(channeling and 1 or 0)
        castBg:SetScript("OnUpdate", frame.castDuration > 0 and CastTick or nil)
    end
    frame.castBar:SetStatusBarColor(channeling and 0 or 1, channeling and 0.7 or 0.7, channeling and 1 or 0)

    -- notInterruptible is a secret boolean for enemies in arenas: let the game apply it
    local secret = Util.IsSecret(notInterruptible)
    frame.castShield:Show()
    frame.castShield:SetAlpha(1)
    if secret then
        Util.SetAlphaFromBoolean(frame.castShield, notInterruptible)
    elseif not notInterruptible then
        frame.castShield:Hide()
    end
    castBg:SetBackdropBorderColor((not secret and notInterruptible) and 0.5 or 0.1, (not secret and notInterruptible) and 0.5 or 0.1,
        (not secret and notInterruptible) and 0.5 or 0.12, 1)
    castBg:Show()
end

function UF:UpdateCastBar(unit)
    local frame = self.frames[unit]
    if not (frame and CAST_UNITS[unit]) then return end
    if self:CastBarModuleOn() then return self:HideUnitCast(frame) end
    if UnitCastingInfo(unit) or UnitChannelInfo(unit) then self:StartCast(unit) else self:HideUnitCast(frame) end
end

function UF:HandleCastEvent(unit, event)
    local action = CAST_ACTION[event]
    if not action or not CAST_UNITS[unit] or self:CastBarModuleOn() then return end
    if action == "read" then
        self:StartCast(unit)
    else
        -- a STOP of another spell must not hide a bar that is still casting
        self:UpdateCastBar(unit)
    end
end

-- The CastBar module was switched on / off: show or drop our own bars.
function UF:UpdateCastBarMode()
    for unit in pairs(CAST_UNITS) do
        local frame = self.frames[unit]
        if frame then
            if self:CastBarModuleOn() then self:HideUnitCast(frame) else self:UpdateCastBar(unit) end
        end
    end
end

function UF:UnlockCastbars()
    if self:CastBarModuleOn() then
        Util.Print("Die CastBar-Leisten gehören dem CastBar-Modul (Castbars entsperren).")
        return
    end
    self.castbarsUnlocked = true
    for unit in pairs(CAST_UNITS) do
        local frame = self.frames[unit]
        if frame then
            local c = self:EnsureUnitCast(frame)
            c:Show()
            c:EnableMouse(true)
            c:SetBackdropBorderColor(1, 1, 0, 1)
            c.resizeHandle:Show()
            if not c.unlockLabel then
                c.unlockLabel = c:CreateFontString(nil, "OVERLAY")
                c.unlockLabel:SetFont(FONT, 10, "")
                c.unlockLabel:SetPoint("CENTER")
                c.unlockLabel:SetText(unit:upper() .. " Cast")
                c.unlockLabel:SetTextColor(1, 1, 0)
            end
            c.unlockLabel:Show()
        end
    end
    Util.Print("Castbars entsperrt - ziehen zum Verschieben, Größe an der Ecke.")
end

function UF:LockCastbars(silent)
    self.castbarsUnlocked = false
    local tr, tg, tb = Theme()
    for unit in pairs(CAST_UNITS) do
        local c = self.frames[unit] and self.frames[unit].castBg
        if c then
            c:EnableMouse(false)
            c:Hide()
            c:SetBackdropBorderColor(tr, tg, tb, 0.8)
            c.resizeHandle:Hide()
            if c.unlockLabel then c.unlockLabel:Hide() end
        end
    end
    if silent ~= true then Util.Print("Castbars gesperrt.") end
end
