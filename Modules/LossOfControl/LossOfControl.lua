-- JugoUI Loss of Control
-- A big center-screen alert when YOU are crowd-controlled (stun / fear / silence /
-- disorient / root / etc.): icon + spell name + countdown. This is the player's
-- OWN loss-of-control data (C_LossOfControl) -- it is NOT the blocked enemy
-- offensive tracking (Blizzard 12.0.7), so it is allowed everywhere the API
-- exists. Mirrors Blizzard's built-in Loss-of-Control alert, restyled.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local LoC = {}
JugoUI.LossOfControl = LoC

local defaults = {
    enabled = true,
    scale = 1.0,
}

function LoC:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.lossofcontrol then
        local v = JugoUI.db.profile.lossofcontrol[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

function LoC:SetSetting(key, value)
    if JugoUI.db and JugoUI.db.profile then
        JugoUI.db.profile.lossofcontrol = JugoUI.db.profile.lossofcontrol or {}
        JugoUI.db.profile.lossofcontrol[key] = value
    end
end

-- ---- UI ---------------------------------------------------------------------
function LoC:CreateFrame()
    if self.frame then return self.frame end

    local f = CreateFrame("Frame", "JugoUI_LossOfControl", UIParent)
    f:SetSize(80, 110)
    local pos = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.lossofcontrol
                and JugoUI.db.profile.lossofcontrol.position
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.point, pos.x or 0, pos.y or 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
    end
    f:SetScale(self:GetSetting("scale") or 1)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(false)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(s) if LoC.unlocked then s:StartMoving() end end)
    f:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local point, _, _, x, y = s:GetPoint()
        LoC:SetSetting("position", { point = point, x = x, y = y })
    end)

    local icon = CreateFrame("Frame", nil, f, "BackdropTemplate")
    icon:SetSize(64, 64)
    icon:SetPoint("TOP", f, "TOP", 0, 0)
    icon:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
                       edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    icon:SetBackdropColor(0, 0, 0, 0.9)
    icon:SetBackdropBorderColor(0.9, 0.15, 0.15, 1)
    local tex = icon:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 2, -2); tex:SetPoint("BOTTOMRIGHT", -2, 2)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.icon = tex

    local cd = f:CreateFontString(nil, "OVERLAY")
    cd:SetFont("Fonts\\FRIZQT__.TTF", 30, "OUTLINE")
    cd:SetPoint("CENTER", icon, "CENTER", 0, 0)
    cd:SetTextColor(1, 0.85, 0.2)
    cd:SetShadowOffset(2, -2); cd:SetShadowColor(0, 0, 0, 1)
    f.cdText = cd

    local name = f:CreateFontString(nil, "OVERLAY")
    name:SetFont("Fonts\\FRIZQT__.TTF", 15, "OUTLINE")
    name:SetPoint("TOP", icon, "BOTTOM", 0, -6)
    name:SetWidth(160)
    name:SetTextColor(1, 0.3, 0.3)
    name:SetShadowOffset(1, -1); name:SetShadowColor(0, 0, 0, 1)
    f.nameText = name

    f:Hide()
    self.frame = f
    return f
end

-- Read the highest-priority active loss-of-control entry (index 1).
local function GetActive()
    if not C_LossOfControl then return nil end
    local count = C_LossOfControl.GetActiveLossOfControlDataCount
        and C_LossOfControl.GetActiveLossOfControlDataCount() or 0
    if count == 0 then return nil end
    return C_LossOfControl.GetActiveLossOfControlData(1)
end

function LoC:Update()
    if self:GetSetting("enabled") == false then
        if self.frame then self.frame:Hide() end
        return
    end
    local data = GetActive()
    if not data then
        if self.frame then self.frame:Hide() end
        self._expiry = nil
        return
    end

    local f = self:CreateFrame()
    f.icon:SetTexture(data.iconTexture or 134400)
    f.nameText:SetText(data.displayText or "")

    local start = Util.Plain(data.startTime)
    local dur = Util.Plain(data.duration)
    if start and dur and dur > 0 then
        self._expiry = start + dur
    else
        local remain = Util.Plain(data.timeRemaining)
        self._expiry = remain and (GetTime() + remain) or nil
    end

    f:Show()
    self:StartTicker()
end

function LoC:StartTicker()
    if self._ticker then return end
    self._ticker = C_Timer.NewTicker(0.1, function()
        local f = LoC.frame
        if not f or not f:IsShown() then return end
        if not LoC._expiry then f.cdText:SetText(""); return end
        local remain = LoC._expiry - GetTime()
        if remain > 0 then
            f.cdText:SetText(remain >= 10 and string.format("%d", remain)
                                         or string.format("%.1f", remain))
        else
            f.cdText:SetText("")
        end
    end)
end

-- ---- Lock / unlock (config) -------------------------------------------------
function LoC:Unlock()
    self.unlocked = true
    local f = self:CreateFrame()
    f:EnableMouse(true)
    f.icon:SetTexture(132315)  -- a stun icon as placeholder
    f.nameText:SetText("Kontrollverlust")
    f.cdText:SetText("5")
    f:Show()
    print((JugoUI.T or function(s) return s end)("|cff00ff00JugoUI:|r Loss-of-Control-Anzeige entsperrt - ziehen zum Verschieben."))
end

function LoC:Lock()
    self.unlocked = false
    if self.frame then self.frame:EnableMouse(false) end
    self:Update()
    print(JugoUI.T("|cff00ff00JugoUI:|r Loss-of-Control-Anzeige gesperrt."))
end

function LoC:ApplySettings()
    if self.frame then self.frame:SetScale(self:GetSetting("scale") or 1) end
    self:Update()
end

function LoC:Initialize()
    if self.initialized then return end
    if not C_LossOfControl then return end  -- API missing on this client
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true

    -- Suppress Blizzard's built-in alert (we replace it). Not a secure frame.
    if self:GetSetting("enabled") ~= false and _G.LossOfControlFrame then
        pcall(_G.LossOfControlFrame.UnregisterAllEvents, _G.LossOfControlFrame)
        pcall(_G.LossOfControlFrame.Hide, _G.LossOfControlFrame)
    end

    local f = CreateFrame("Frame")
    JugoUI.RegEvent(f, "LOSS_OF_CONTROL_ADDED")
    JugoUI.RegEvent(f, "LOSS_OF_CONTROL_UPDATE")
    JugoUI.RegEvent(f, "PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function() LoC:Update() end)
    self.eventFrame = f
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function() LoC:Initialize() end)
end)
