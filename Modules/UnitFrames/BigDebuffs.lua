-- JugoUI Big Debuffs
-- Shows the most important crowd-control debuff LARGE over the portrait of the
-- player / target / focus frame. Secret-safe: it uses the "HARMFUL|CROWD_CONTROL"
-- aura filter (no readable spell ID needed) and the DurationObject cooldown.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras

local BD = JugoUI.Core:CreateModule("BigDebuffs", true)
JugoUI.BigDebuffs = BD

BD.defaults = { enabled = true, size = 50, showPlayer = true, pulse = true }

local UNITS = { "player", "target", "focus" }
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function UnitFrame(unit)
    local uf = JugoUI.UnitFrames
    return uf and uf.frames and uf.frames[unit]
end

-- The Loss-of-Control centre alert owns the player's CC while it runs: showing it
-- here as well would draw the same stun twice.
local function LoCHandlesPlayer()
    return JugoUI.Core.moduleStatus.LossOfControl == true
end

function BD:EnsureOverlay(unit)
    local uf = UnitFrame(unit)
    if not uf then return nil end
    if uf.bigDebuff then return uf.bigDebuff end

    local size = self:GetSetting("size")
    local o = CreateFrame("Frame", nil, uf, "BackdropTemplate")
    o:SetSize(size, size)
    o:SetFrameStrata("HIGH")
    if uf.portraitFrame then
        o:SetPoint("CENTER", uf.portraitFrame, "CENTER", 0, 0)
    else
        o:SetPoint("RIGHT", uf, "LEFT", -4, 0)
    end
    o:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
    o:SetBackdropColor(0, 0, 0, 0.9)
    o:SetBackdropBorderColor(0.95, 0.15, 0.15, 1)
    if Util.CreateShadow then Util.CreateShadow(o, 4) end

    -- pulsing alarm glow so a CC catches the eye at once
    local glow = o:CreateTexture(nil, "BACKGROUND", nil, -3)
    glow:SetPoint("TOPLEFT", -14, 14)
    glow:SetPoint("BOTTOMRIGHT", 14, -14)
    local textures = JugoUI.Media and JugoUI.Media.textures
    glow:SetTexture(textures and (textures.hqGlow or textures.glow) or WHITE)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.15, 0.15, 0.8)
    o.glow = glow

    local ag = glow:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0.95)
    a:SetToAlpha(0.25)
    a:SetDuration(0.55)
    a:SetSmoothing("IN_OUT")
    o.pulse = ag

    o:SetScript("OnShow", function(s)
        if BD:GetSetting("pulse") ~= false then
            s.pulse:Play()
        else
            s.pulse:Stop()
            s.glow:SetAlpha(0.6)
        end
    end)
    o:SetScript("OnHide", function(s) s.pulse:Stop() end)

    o.icon = o:CreateTexture(nil, "ARTWORK")
    o.icon:SetPoint("TOPLEFT", 2, -2)
    o.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    o.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    o.cd = CreateFrame("Cooldown", nil, o, "CooldownFrameTemplate")
    o.cd:SetAllPoints(o.icon)
    o.cd:SetDrawEdge(false)
    if o.cd.SetHideCountdownNumbers then o.cd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(o.cd, size)

    o:Hide()
    uf.bigDebuff = o
    return o
end

-- The most important harmful aura: crowd control first.
function BD:GetPriority(unit)
    if not (C_UnitAuras and C_UnitAuras.GetUnitAuras) then return nil end
    local auras = C_UnitAuras.GetUnitAuras(unit, "HARMFUL|CROWD_CONTROL")
    if auras and auras[1] then
        return { icon = auras[1].icon, auraInstanceID = auras[1].auraInstanceID }
    end
    return nil
end

local function Clear(o)
    if o.cd.Clear then o.cd:Clear() end
    o:Hide()
end

function BD:Update(unit)
    local o = self:EnsureOverlay(unit)
    if not o then return end
    if not self.active or self:GetSetting("enabled") == false or not UnitExists(unit)
       or (unit == "player" and (self:GetSetting("showPlayer") == false or LoCHandlesPlayer())) then
        return Clear(o)
    end
    local d = self:GetPriority(unit)
    if d then
        o.icon:SetTexture(d.icon)
        Util.SetAuraCooldown(o.cd, unit, d.auraInstanceID)
        o:Show()
    else
        Clear(o)
    end
end

function BD:UpdateAll()
    for _, unit in ipairs(UNITS) do self:Update(unit) end
end

-- ---- lifecycle ---------------------------------------------------------------------------------
function BD:OnTarget() self:Update("target") end
function BD:OnFocus() self:Update("focus") end
function BD:OnWorld() self:UpdateAll() end

-- Another module switched on / off (Loss of Control, UnitFrames): look again.
function BD:OnModuleChanged() self:UpdateAll() end

function BD:OnEnable()
    self.active = true
    if not self.auraFrames then
        self.auraFrames = {}
        for _, unit in ipairs(UNITS) do
            local f = CreateFrame("Frame")
            f:SetScript("OnEvent", function() BD:Update(unit) end)
            self.auraFrames[unit] = f
        end
    end
    for unit, f in pairs(self.auraFrames) do
        pcall(f.RegisterUnitEvent, f, "UNIT_AURA", unit)
    end
    self:RegisterEventSafe("PLAYER_TARGET_CHANGED", "OnTarget")
    self:RegisterEventSafe("PLAYER_FOCUS_CHANGED", "OnFocus")
    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterMessage("JUGOUI_MODULE_ENABLED", "OnModuleChanged")
    self:RegisterMessage("JUGOUI_MODULE_DISABLED", "OnModuleChanged")
    self:UpdateAll()
end

function BD:OnDisable()
    self.active = false
    for _, f in pairs(self.auraFrames or {}) do f:UnregisterAllEvents() end
    for _, unit in ipairs(UNITS) do
        local uf = UnitFrame(unit)
        if uf and uf.bigDebuff then Clear(uf.bigDebuff) end
    end
end

function BD:OnUpdate()
    self:ApplySettings()
end

-- Called by the config widgets.
function BD:ApplySettings()
    if not self:Sync() then return end
    local size = self:GetSetting("size")
    for _, unit in ipairs(UNITS) do
        local uf = UnitFrame(unit)
        if uf and uf.bigDebuff then
            uf.bigDebuff:SetSize(size, size)
            Util.StyleCooldownText(uf.bigDebuff.cd, size)
        end
    end
    self:UpdateAll()
end
