-- JugoUI Unit Frames: player resources
-- Class power pips (combo points, holy power, shards, chi, arcane charges,
-- essence), death knight runes, the totem bar, the alternate mana bar and the
-- brewmaster stagger bar. All of it hangs off the player frame.
--
-- Every pip is its own StatusBar with min / max = (i - 1, i): SetValue takes the
-- (possibly secret) current power and the bar clamps itself to full or empty, so
-- nothing is ever compared in combat.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local UF = JugoUI.UnitFrames

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local MAX_PIPS, MAX_RUNES = 7, 6

local CLASS_POWER_COLOR = {
    ROGUE = { 0.95, 0.86, 0.32 }, DRUID = { 0.96, 0.55, 0.20 }, PALADIN = { 0.96, 0.91, 0.56 },
    WARLOCK = { 0.64, 0.46, 0.96 }, MONK = { 0.30, 0.96, 0.78 }, MAGE = { 0.42, 0.71, 0.99 },
    EVOKER = { 0.25, 0.86, 0.93 }, DEATHKNIGHT = { 0.83, 0.22, 0.27 },
}

local function Spec() return GetSpecialization and GetSpecialization() or nil end

local function PowerType(name) return Enum and Enum.PowerType and Enum.PowerType[name] end

-- The resource of this class / spec: powerType, default pip count.
local function ResourceFor(class, spec)
    local P = PowerType
    if class == "ROGUE" or class == "DRUID" then return P("ComboPoints"), 5 end
    if class == "PALADIN" then return P("HolyPower"), 5 end
    if class == "MONK" and spec == 3 then return P("Chi"), 5 end
    if class == "WARLOCK" then return P("SoulShards"), 5 end
    if class == "MAGE" and spec == 1 then return P("ArcaneCharges"), 4 end
    if class == "EVOKER" then return P("Essence"), 6 end
    return nil
end

local function Bar(parent)
    local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    c:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    c:SetBackdropColor(0.02, 0.02, 0.04, 0.95)
    c:SetBackdropBorderColor(0.1, 0.1, 0.15, 1)
    c:Hide()
    local sb = CreateFrame("StatusBar", nil, c)
    sb:SetPoint("TOPLEFT", 1, -1)
    sb:SetPoint("BOTTOMRIGHT", -1, 1)
    sb:SetStatusBarTexture(WHITE)
    sb:SetMinMaxValues(0, 1)
    local text = sb:CreateFontString(nil, "OVERLAY")
    text:SetFont(FONT, 9, "")
    text:SetPoint("CENTER")
    return c, sb, text
end

-- ---- construction ----------------------------------------------------------------------------------
function UF:BuildClassResources(frame)
    local _, class = UnitClass("player")
    local color = CLASS_POWER_COLOR[class] or { Util.GetThemeColor() }
    local fill = JugoUI.Skin and JugoUI.Skin:Tex("classpower", "fill") or WHITE

    local container = CreateFrame("Frame", nil, frame)
    container:SetPoint("BOTTOM", frame, "TOP", 0, 4)
    container:SetSize(frame:GetWidth(), 16)
    container:Hide()
    frame.classPower = { container = container, color = color, pips = {}, runes = {} }

    for i = 1, MAX_PIPS do
        local pip = CreateFrame("Frame", nil, container, "BackdropTemplate")
        pip:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
        pip:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
        pip:SetBackdropBorderColor(0, 0, 0, 0.95)
        local bar = CreateFrame("StatusBar", nil, pip)
        bar:SetPoint("TOPLEFT", 1, -1)
        bar:SetPoint("BOTTOMRIGHT", -1, 1)
        bar:SetStatusBarTexture(fill)
        bar:SetStatusBarColor(color[1], color[2], color[3])
        bar:SetMinMaxValues(i - 1, i)
        bar:SetValue(0)
        pip.bar = bar
        local glass = bar:CreateTexture(nil, "OVERLAY", nil, 2)
        glass:SetPoint("TOPLEFT", 0, 0)
        glass:SetPoint("TOPRIGHT", 0, 0)
        glass:SetHeight(6)
        glass:SetTexture(WHITE)
        Util.SetGradient(glass, "VERTICAL", 1, 1, 1, 0.30, 1, 1, 1, 0)
        pip:Hide()
        frame.classPower.pips[i] = pip
    end

    -- runes recharge one by one: a pip each, with its own cooldown
    for i = 1, MAX_RUNES do
        local rune = CreateFrame("Frame", nil, container, "BackdropTemplate")
        rune:SetBackdrop({ bgFile = WHITE })
        rune:SetBackdropColor(0.10, 0.10, 0.13, 1)
        rune.fill = rune:CreateTexture(nil, "ARTWORK")
        rune.fill:SetAllPoints()
        rune.fill:SetTexture(fill)
        rune.fill:SetVertexColor(color[1], color[2], color[3])
        rune.cd = CreateFrame("Cooldown", nil, rune, "CooldownFrameTemplate")
        rune.cd:SetAllPoints()
        rune.cd:SetDrawEdge(false)
        rune.cd:SetSwipeColor(0, 0, 0, 0.72)
        if rune.cd.SetHideCountdownNumbers then rune.cd:SetHideCountdownNumbers(true) end
        rune:Hide()
        frame.classPower.runes[i] = rune
    end

    self:BuildTotemBar(frame)
end

function UF:BuildTotemBar(frame)
    local count, size = _G.MAX_TOTEMS or 4, 22
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetSize(count * (size + 4) - 4, size)
    bar:SetPoint("BOTTOM", frame.classPower.container, "TOP", 0, 4)
    frame.totemBar = { container = bar, icons = {} }
    for i = 1, count do
        local t = CreateFrame("Frame", nil, bar, "BackdropTemplate")
        t:SetSize(size, size)
        t:SetPoint("LEFT", bar, "LEFT", (i - 1) * (size + 4), 0)
        t:SetBackdrop({ bgFile = WHITE })
        t:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
        if Util.CreateShadow then Util.CreateShadow(t, 3) end
        t.icon = t:CreateTexture(nil, "ARTWORK")
        t.icon:SetPoint("TOPLEFT", 1, -1)
        t.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        t.cd = CreateFrame("Cooldown", nil, t, "CooldownFrameTemplate")
        t.cd:SetAllPoints(t.icon)
        t.cd:SetDrawEdge(false)
        t:Hide()
        frame.totemBar.icons[i] = t
    end
end

function UF:BuildAlternateMana(frame)
    local w = frame:GetWidth() - 4
    local c, sb, text = Bar(frame)
    c:SetSize(w, 10)
    c:SetPoint("TOP", frame, "BOTTOM", 0, -2)
    sb:SetStatusBarColor(0.0, 0.5, 1.0)
    sb:SetValue(1)
    frame.altManaContainer, frame.altManaBar, frame.altManaText = c, sb, text

    local sc, ssb, stext = Bar(frame)
    sc:SetSize(w, 10)
    sc:SetPoint("TOP", c, "BOTTOM", 0, -2)
    ssb:SetStatusBarColor(0.52, 1.0, 0.52)
    ssb:SetValue(0)
    frame.staggerContainer, frame.staggerBar, frame.staggerText = sc, ssb, stext
end

-- ---- updates -----------------------------------------------------------------------------------------
function UF:UpdateClassResources()
    local frame = self.frames.player
    local cp = frame and frame.classPower
    if not (cp and self.live) then return end

    local _, class = UnitClass("player")
    local spec = Spec()

    if class == "DEATHKNIGHT" then
        cp.container:Show()
        for i = 1, MAX_PIPS do cp.pips[i]:Hide() end
        local n = MAX_RUNES
        local w = (cp.container:GetWidth() - (n + 1) * 2) / n
        local h = cp.container:GetHeight() - 2
        for i = 1, n do
            local rune = cp.runes[i]
            rune:ClearAllPoints()
            rune:SetSize(w, h)
            rune:SetPoint("LEFT", cp.container, "LEFT", 2 + (i - 1) * (w + 2), 0)
            rune:Show()
            local start, duration, ready = GetRuneCooldown(i)
            if ready then
                if rune.cd.Clear then rune.cd:Clear() end
            elseif start and duration and duration > 0 then
                rune.cd:SetCooldown(start, duration)
            end
        end
        return
    end

    for i = 1, MAX_RUNES do cp.runes[i]:Hide() end
    local powerType, defMax = ResourceFor(class, spec)
    if not powerType then
        cp.container:Hide()
        return
    end

    -- the pip count has to be readable to lay out the dividers; a druid reports 0
    -- while the resource is not usable in the current form
    local maxN = Util.Plain(UnitPowerMax("player", powerType))
    if not maxN or maxN <= 0 then
        if class == "DRUID" then
            cp.container:Hide()
            return
        end
        maxN = defMax
    end
    maxN = math.min(maxN, MAX_PIPS)

    cp.container:Show()
    local cur = UnitPower("player", powerType)
    local W, H, gap = cp.container:GetWidth(), cp.container:GetHeight(), 4
    local pipW = (W - (maxN - 1) * gap) / maxN
    for i = 1, MAX_PIPS do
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

-- The player's own totems; in restricted execution GetTotemInfo is secret, so
-- nothing is boolean-tested: Plain() gives a readable copy or nil.
function UF:UpdateTotemBar()
    local frame = self.frames.player
    if not (frame and frame.totemBar and self.live) then return end
    for i, t in ipairs(frame.totemBar.icons) do
        local have, _, start, duration, icon = GetTotemInfo(i)
        local hv, ic = Util.Plain(have), Util.Plain(icon)
        if hv == false or (hv == nil and ic == nil) then
            t:Hide()
        else
            t.icon:SetTexture(icon)
            t.cd:SetCooldown(start, duration)
            t:Show()
        end
    end
end

-- Mana as a second bar for classes whose primary resource is something else.
function UF:UpdateAlternateManaBar()
    local frame = self.frames.player
    if not (frame and frame.altManaContainer and self.live) then return end
    local _, class = UnitClass("player")
    local spec = Spec()
    local mana = PowerType("Mana")
    local needs = false
    if mana and Util.MaxIsPositive(UnitPowerMax("player", mana)) and UnitPowerType("player") ~= mana then
        needs = class == "DRUID" or class == "PALADIN" or (class == "SHAMAN" and spec == 2)
    end
    if needs then
        Util.SetBarValue(frame.altManaBar, UnitPower("player", mana), UnitPowerMax("player", mana))
        frame.altManaText:SetText(Util.PowerPercentText("player", mana))
        frame.altManaContainer:Show()
    else
        frame.altManaContainer:Hide()
    end
    self:UpdateStaggerBar()
end

-- Brewmaster stagger as a share of max health.
function UF:UpdateStaggerBar()
    local frame = self.frames.player
    if not (frame and frame.staggerContainer and self.live) then return end
    local _, class = UnitClass("player")
    if class ~= "MONK" or Spec() ~= 1 or not UnitStagger then
        frame.staggerContainer:Hide()
        return
    end
    local stagger, maxHealth = Util.Plain(UnitStagger("player")), Util.Plain(UnitHealthMax("player"))
    if not (stagger and maxHealth) or maxHealth <= 0 or stagger <= 0 then
        frame.staggerContainer:Hide()
        return
    end
    local pct = stagger / maxHealth
    frame.staggerBar:SetMinMaxValues(0, maxHealth)
    frame.staggerBar:SetValue(stagger)
    frame.staggerText:SetText(("%.0f%%"):format(pct * 100))
    if pct < 0.3 then frame.staggerBar:SetStatusBarColor(0.52, 1.0, 0.52)
    elseif pct < 0.6 then frame.staggerBar:SetStatusBarColor(1.0, 0.98, 0.72)
    else frame.staggerBar:SetStatusBarColor(1.0, 0.42, 0.42) end
    frame.staggerContainer:Show()
end
