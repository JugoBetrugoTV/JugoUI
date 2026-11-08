-- JugoUI Big Debuffs
-- Overlays the most important crowd-control debuff LARGE over the target/focus
-- frame. Secret-safe: uses the "HARMFUL|CROWD_CONTROL" filter
-- (no secret spellId needed) + the DurationObject cooldown.

local ADDON_NAME, JugoUI = ...
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras
local Util = JugoUI.Util

local BigDebuffs = {}
JugoUI.BigDebuffs = BigDebuffs

local UNITS = { "player", "target", "focus" }
local defaults = { enabled = true, size = 50, showPlayer = true, pulse = true }

function BigDebuffs:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.bigdebuffs then
        local v = JugoUI.db.profile.bigdebuffs[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

local function GetUF(unit)
    return JugoUI.UnitFrames and JugoUI.UnitFrames.frames and JugoUI.UnitFrames.frames[unit]
end

function BigDebuffs:EnsureOverlay(unit)
    local uf = GetUF(unit)
    if not uf then return nil end
    if uf.bigDebuff then return uf.bigDebuff end

    local size = self:GetSetting("size")
    local o = CreateFrame("Frame", nil, uf, "BackdropTemplate")
    o:SetSize(size, size)
    o:SetFrameStrata("HIGH")
    -- Overlap the portrait; fall back to the left edge.
    if uf.portraitFrame then
        o:SetPoint("CENTER", uf.portraitFrame, "CENTER", 0, 0)
    else
        o:SetPoint("RIGHT", uf, "LEFT", -4, 0)
    end
    o:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    o:SetBackdropColor(0, 0, 0, 0.9)
    o:SetBackdropBorderColor(0.95, 0.15, 0.15, 1)
    Util.CreateShadow(o, 4)

    -- Pulsing red alarm glow so CC instantly catches the eye
    local glow = o:CreateTexture(nil, "BACKGROUND", nil, -3)
    glow:SetPoint("TOPLEFT", -14, 14)
    glow:SetPoint("BOTTOMRIGHT", 14, -14)
    glow:SetTexture(JugoUI.Media and JugoUI.Media.textures and (JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow) or "Interface\\Buttons\\WHITE8X8")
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
        if BigDebuffs:GetSetting("pulse") ~= false then s.pulse:Play() else s.pulse:Stop(); s.glow:SetAlpha(0.6) end
    end)
    o:SetScript("OnHide", function(s) s.pulse:Stop() end)

    local icon = o:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    o.icon = icon

    local cd = CreateFrame("Cooldown", nil, o, "CooldownFrameTemplate")
    cd:SetAllPoints(icon)
    cd:SetDrawEdge(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(cd, size)
    o.cd = cd

    o:Hide()
    uf.bigDebuff = o
    return o
end

-- Most important harmful aura: crowd control first (secret-safe filter).
function BigDebuffs:GetPriority(unit)
    if not (C_UnitAuras and C_UnitAuras.GetUnitAuras) then return nil end
    local auras = C_UnitAuras.GetUnitAuras(unit, "HARMFUL|CROWD_CONTROL")
    if auras and auras[1] then
        return { icon = auras[1].icon, auraInstanceID = auras[1].auraInstanceID }
    end
    return nil
end

-- Is the Loss-of-Control center alert handling the player's own CC? If so we let
-- it own that and skip the player overlay -- otherwise the same stun shows twice
-- (big center alert + big player-frame icon). Dedup, no migration needed.
local function LoCHandlesPlayer()
    local loc = JugoUI.LossOfControl
    if not loc then return false end
    local db = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.lossofcontrol
    if db and db.enabled == false then return false end
    return true
end

function BigDebuffs:Update(unit)
    local o = self:EnsureOverlay(unit)
    if not o then return end
    if (unit == "player" and (self:GetSetting("showPlayer") == false or LoCHandlesPlayer()))
        or self:GetSetting("enabled") == false or not UnitExists(unit) then
        if o.cd.Clear then o.cd:Clear() end
        o:Hide()
        return
    end
    local d = self:GetPriority(unit)
    if d then
        o.icon:SetTexture(d.icon)
        Util.SetAuraCooldown(o.cd, unit, d.auraInstanceID)
        o:Show()
    else
        if o.cd.Clear then o.cd:Clear() end
        o:Hide()
    end
end

function BigDebuffs:UpdateAll()
    for _, unit in ipairs(UNITS) do self:Update(unit) end
end

function BigDebuffs:ApplySettings()
    local size = self:GetSetting("size")
    for _, unit in ipairs(UNITS) do
        local uf = GetUF(unit)
        if uf and uf.bigDebuff then uf.bigDebuff:SetSize(size, size) end
    end
    self:UpdateAll()
end

function BigDebuffs:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile and GetUF("target")) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    for _, unit in ipairs(UNITS) do self:EnsureOverlay(unit) end

    local f = CreateFrame("Frame")
    f:RegisterEvent("UNIT_AURA")
    f:RegisterEvent("PLAYER_TARGET_CHANGED")
    f:RegisterEvent("PLAYER_FOCUS_CHANGED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(_, event, arg1)
        if event == "UNIT_AURA" then
            if arg1 == "player" or arg1 == "target" or arg1 == "focus" then BigDebuffs:Update(arg1) end
        elseif event == "PLAYER_TARGET_CHANGED" then
            BigDebuffs:Update("target")
        elseif event == "PLAYER_FOCUS_CHANGED" then
            BigDebuffs:Update("focus")
        else
            BigDebuffs:UpdateAll()
        end
    end)
    self.eventFrame = f
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1.5, function() BigDebuffs:Initialize() end)
end)
