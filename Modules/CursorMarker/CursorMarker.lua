-- JugoUI Cursor Marker -- a glowing ring that follows the mouse so you never
-- lose the cursor in a fight. Configurable size/color, optional pulse, and an
-- option to only show it in combat.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local CursorMarker = JugoUI.Core:CreateModule("CursorMarker", true)
JugoUI.CursorMarker = CursorMarker

CursorMarker.defaults = {
    enabled = true,
    size = 48,
    combatOnly = false,
    classColor = false,
    pulse = true,
    alpha = 0.8,
}

local RING = "Interface\\AddOns\\JugoUI\\Textures\\Cursor\\Ring"
local RING_THIN = "Interface\\AddOns\\JugoUI\\Textures\\Cursor\\RingThin"

function CursorMarker:Color()
    if self:GetSetting("classColor") then
        local _, class = UnitClass("player")
        local c = class and RAID_CLASS_COLORS[class]
        if c then return c.r, c.g, c.b end
    end
    return Util.GetThemeColor()
end

-- One expanding ring per mouse click.
local function BuildPing(f)
    local p = f:CreateTexture(nil, "OVERLAY")
    p:SetPoint("CENTER")
    p:SetTexture(RING)
    local group = p:CreateAnimationGroup()
    local scale = group:CreateAnimation("Scale")
    scale:SetScaleFrom(0.6, 0.6)
    scale:SetScaleTo(2.0, 2.0)
    scale:SetDuration(0.35)
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(0.9)
    fade:SetToAlpha(0)
    fade:SetDuration(0.35)
    group:SetScript("OnFinished", function() p:Hide() end)
    p.anim = group
    return p
end

function CursorMarker:Build()
    if self.frame then return self.frame end

    local f = CreateFrame("Frame", "JugoUI_CursorMarker", UIParent)
    f:SetFrameStrata("TOOLTIP")
    f:SetFrameLevel(9999)
    f:SetIgnoreParentScale(true)
    f:EnableMouse(false)
    f:Hide()

    -- Crisp high-res outer ring (our own anti-aliased texture, not a blurry glow).
    f.ring = f:CreateTexture(nil, "ARTWORK")
    f.ring:SetPoint("CENTER")
    f.ring:SetTexture(RING)

    -- Thin inner accent ring with a breathing pulse.
    f.inner = f:CreateTexture(nil, "ARTWORK", nil, 1)
    f.inner:SetPoint("CENTER")
    f.inner:SetTexture(RING_THIN)

    local pulse = f.inner:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    f.pulseFade = pulse:CreateAnimation("Alpha")
    f.pulseFade:SetDuration(0.9)
    f.pulseFade:SetSmoothing("IN_OUT")
    f.pulse = pulse

    -- Follow the cursor. The frame is hidden whenever the marker is off, so this
    -- script costs nothing then.
    f:SetScript("OnUpdate", function(self2)
        local scale = self2:GetEffectiveScale()
        local x, y = GetCursorPosition()
        self2:ClearAllPoints()
        self2:SetPoint("CENTER", nil, "BOTTOMLEFT", x / scale, y / scale)
    end)

    self.frame = f
    return f
end

function CursorMarker:Ping()
    local f = self.frame
    if not f or not f:IsShown() then return end
    f.ping = f.ping or BuildPing(f)
    local r, g, b = self:Color()
    f.ping:SetSize(f:GetWidth(), f:GetHeight())
    f.ping:SetVertexColor(r, g, b, 1)
    f.ping:Show()
    f.ping.anim:Stop()
    f.ping.anim:Play()
end

function CursorMarker:UpdateVisibility()
    local f = self.frame
    if not f then return end
    if self:GetSetting("enabled") == false
        or (self:GetSetting("combatOnly") and not InCombatLockdown()) then
        f:Hide()
    else
        f:Show()
    end
end

-- Re-read all appearance settings.
function CursorMarker:Refresh()
    local f = self.frame
    if not f then return end

    local r, g, b = self:Color()
    local a = self:GetSetting("alpha")
    local size = self:GetSetting("size")

    f:SetSize(size, size)
    f.ring:SetSize(size, size)
    f.ring:SetVertexColor(r, g, b, math.min(1, a + 0.15))
    f.inner:SetSize(size, size)
    f.inner:SetVertexColor(r, g, b, a)

    f.pulseFade:SetFromAlpha(a)
    f.pulseFade:SetToAlpha(a * 0.45)
    if self:GetSetting("pulse") then
        f.pulse:Play()
    else
        f.pulse:Stop()
        f.inner:SetAlpha(a)
    end
    self:UpdateVisibility()
end

function CursorMarker:OnEnable()
    self:Build()
    self:Refresh()
    self:RegisterEvent("PLAYER_REGEN_DISABLED", "UpdateVisibility")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "UpdateVisibility")
    self:RegisterEventSafe("GLOBAL_MOUSE_DOWN", "Ping")
end

function CursorMarker:OnDisable()
    if self.frame then
        self.frame.pulse:Stop()
        self.frame:Hide()
    end
end

function CursorMarker:OnUpdate()
    self:Refresh()
end

-- Called by the config checkboxes / slider.
function CursorMarker:ApplySettings()
    if self:Sync() then self:Refresh() end
end
