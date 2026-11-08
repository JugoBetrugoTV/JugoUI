-- JugoUI Cursor Marker — a glowing ring that follows the mouse so you never
-- lose the cursor in a fight. Configurable size/color, optional pulse, and an
-- option to only show it in combat.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local CursorMarker = {}
JugoUI.CursorMarker = CursorMarker

local defaults = {
    enabled = true,
    size = 48,
    combatOnly = false,
    classColor = false,
    pulse = true,
    alpha = 0.8,
}

function CursorMarker:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.cursormarker then
        local v = JugoUI.db.profile.cursormarker[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

function CursorMarker:Color()
    if self:GetSetting("classColor") then
        local _, class = UnitClass("player")
        local c = class and RAID_CLASS_COLORS[class]
        if c then return c.r, c.g, c.b end
    end
    return Util.GetThemeColor()
end

function CursorMarker:CreateFrame()
    if self.frame then return self.frame end
    local f = CreateFrame("Frame", "JugoUI_CursorMarker", UIParent)
    f:SetFrameStrata("TOOLTIP")
    f:SetFrameLevel(9999)
    f:SetSize(self:GetSetting("size"), self:GetSetting("size"))
    f:SetIgnoreParentScale(true)
    f:EnableMouse(false)

    local RING = "Interface\\AddOns\\JugoUI\\Textures\\Cursor\\Ring"
    local RING_THIN = "Interface\\AddOns\\JugoUI\\Textures\\Cursor\\RingThin"

    -- Crisp high-res outer ring (our own anti-aliased texture, NOT a blurry glow)
    local ring = f:CreateTexture(nil, "ARTWORK")
    ring:SetPoint("CENTER")
    ring:SetTexture(RING)
    f.ring = ring

    -- Thin inner accent ring
    local inner = f:CreateTexture(nil, "ARTWORK", nil, 1)
    inner:SetPoint("CENTER")
    inner:SetTexture(RING_THIN)
    f.inner = inner

    -- Subtle breathing pulse of the inner ring (no center glow)
    local ag = inner:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(self:GetSetting("alpha"))
    a:SetToAlpha(self:GetSetting("alpha") * 0.45)
    a:SetDuration(0.9)
    a:SetSmoothing("IN_OUT")
    f.pulse = ag

    -- Click feedback: a crisp expanding ring ping on mouse down
    local function Ping()
        if not f:IsShown() then return end
        local p = f.pingTex
        if not p then
            p = f:CreateTexture(nil, "OVERLAY")
            p:SetPoint("CENTER")
            p:SetTexture(RING)
            local pg = p:CreateAnimationGroup()
            local sc = pg:CreateAnimation("Scale")
            sc:SetScaleFrom(0.6, 0.6); sc:SetScaleTo(2.0, 2.0); sc:SetDuration(0.35)
            local al = pg:CreateAnimation("Alpha")
            al:SetFromAlpha(0.9); al:SetToAlpha(0); al:SetDuration(0.35)
            pg:SetScript("OnFinished", function() p:Hide() end)
            p.anim = pg
            f.pingTex = p
        end
        local r, g, b = self:Color()
        p:SetSize(f:GetWidth(), f:GetHeight())
        p:SetVertexColor(r, g, b, 1)
        p:Show()
        p.anim:Stop(); p.anim:Play()
    end
    f.Ping = Ping

    f:SetScript("OnUpdate", function(self)
        local scale = self:GetEffectiveScale()
        local x, y = GetCursorPosition()
        self:ClearAllPoints()
        self:SetPoint("CENTER", nil, "BOTTOMLEFT", x / scale, y / scale)
    end)

    self.frame = f
    self:Apply()
    return f
end

function CursorMarker:Apply()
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

    if self:GetSetting("pulse") then f.pulse:Play() else f.pulse:Stop(); f.inner:SetAlpha(a) end
    self:UpdateVisibility()
end

function CursorMarker:UpdateVisibility()
    local f = self.frame
    if not f then return end
    if self:GetSetting("enabled") == false then f:Hide(); return end
    if self:GetSetting("combatOnly") and not InCombatLockdown() then f:Hide(); return end
    f:Show()
end

function CursorMarker:ApplySettings()
    if self:GetSetting("enabled") == false then
        if self.frame then self.frame:Hide() end
        return
    end
    self:CreateFrame()
    self:Apply()
end

function CursorMarker:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    if self:GetSetting("enabled") == false then return end
    self:CreateFrame()

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("GLOBAL_MOUSE_DOWN")
    ev:SetScript("OnEvent", function(_, event)
        if event == "GLOBAL_MOUSE_DOWN" then
            if CursorMarker.frame and CursorMarker.frame.Ping then CursorMarker.frame:Ping() end
        else
            CursorMarker:UpdateVisibility()
        end
    end)
    self.eventFrame = ev
end

local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("CursorMarker", CursorMarker)
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(0.5, function()
        RegisterModule()
        CursorMarker:Initialize()
    end)
end)
