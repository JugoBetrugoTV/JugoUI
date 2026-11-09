-- JugoUI Loss of Control
-- A big center-screen alert when YOU are crowd-controlled (stun / fear / silence /
-- disorient / root / etc.): icon + spell name + countdown. This is the player's
-- OWN loss-of-control data (C_LossOfControl) -- it is NOT the blocked enemy
-- offensive tracking (Blizzard 12.0.7), so it is allowed everywhere the API
-- exists. Mirrors Blizzard's built-in Loss-of-Control alert, restyled.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local LoC = JugoUI.Core:CreateModule("LossOfControl", true)
JugoUI.LossOfControl = LoC

LoC.defaults = {
    enabled = true,
    scale = 1.0,
}

local TICK = 0.1

-- ---- UI ---------------------------------------------------------------------
function LoC:Build()
    if self.frame then return self.frame end

    local f = CreateFrame("Frame", "JugoUI_LossOfControl", UIParent)
    f:SetSize(80, 110)
    local pos = self:GetSetting("position")
    if type(pos) == "table" and pos.point then
        f:SetPoint(pos.point, UIParent, pos.point, pos.x or 0, pos.y or 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
    end
    f:SetScale(self:GetSetting("scale") or 1)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(false)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(frame)
        if LoC.unlocked then frame:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, _, x, y = frame:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        LoC:SetSetting("position", { point = point, x = x, y = y })
    end)

    local icon = CreateFrame("Frame", nil, f, "BackdropTemplate")
    icon:SetSize(64, 64)
    icon:SetPoint("TOP", f, "TOP", 0, 0)
    icon:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
                       edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    icon:SetBackdropColor(0, 0, 0, 0.9)
    icon:SetBackdropBorderColor(0.9, 0.15, 0.15, 1)

    f.icon = icon:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", 2, -2)
    f.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    f.cdText = f:CreateFontString(nil, "OVERLAY")
    f.cdText:SetFont((JugoUI.Design and JugoUI.Design.font.normal or "Fonts/ARIALN.TTF"), 30, "OUTLINE")
    f.cdText:SetPoint("CENTER", icon, "CENTER", 0, 0)
    f.cdText:SetTextColor(1, 0.85, 0.2)
    f.cdText:SetShadowOffset(2, -2)
    f.cdText:SetShadowColor(0, 0, 0, 1)

    f.nameText = f:CreateFontString(nil, "OVERLAY")
    f.nameText:SetFont((JugoUI.Design and JugoUI.Design.font.normal or "Fonts/ARIALN.TTF"), 15, "OUTLINE")
    f.nameText:SetPoint("TOP", icon, "BOTTOM", 0, -6)
    f.nameText:SetWidth(160)
    f.nameText:SetTextColor(1, 0.3, 0.3)
    f.nameText:SetShadowOffset(1, -1)
    f.nameText:SetShadowColor(0, 0, 0, 1)

    -- Countdown. Runs only while the frame is shown (a hidden frame gets no
    -- OnUpdate), so there is no permanent ticker.
    local acc = 0
    f:SetScript("OnUpdate", function(frame, elapsed)
        acc = acc + elapsed
        if acc < TICK then return end
        acc = 0
        local expiry = LoC.expiry
        if not expiry then frame.cdText:SetText(""); return end
        local remain = expiry - GetTime()
        if remain <= 0 then
            frame.cdText:SetText("")
        elseif remain >= 10 then
            frame.cdText:SetText(("%d"):format(remain))
        else
            frame.cdText:SetText(("%.1f"):format(remain))
        end
    end)

    f:Hide()
    self.frame = f
    return f
end

-- Highest-priority active loss-of-control entry (index 1), or nil.
local function GetActive()
    if not C_LossOfControl then return nil end
    local getCount = C_LossOfControl.GetActiveLossOfControlDataCount
    if not getCount or getCount() == 0 then return nil end
    return C_LossOfControl.GetActiveLossOfControlData(1)
end

-- Event handler / refresh. Does NOT sync the module state (see Update()).
function LoC:Refresh()
    if self.unlocked then return end            -- showing the placeholder
    local data = GetActive()
    if not data then
        self.expiry = nil
        if self.frame then self.frame:Hide() end
        return
    end

    local f = self:Build()
    f.icon:SetTexture(data.iconTexture or 134400)
    f.nameText:SetText(data.displayText or "")

    -- startTime/duration/timeRemaining can be secret values in restricted content.
    local start = Util.Plain(data.startTime)
    local duration = Util.Plain(data.duration)
    if start and duration and duration > 0 then
        self.expiry = start + duration
    else
        local remain = Util.Plain(data.timeRemaining)
        self.expiry = remain and (GetTime() + remain) or nil
    end
    f:Show()
end

-- ---- lock / unlock (config) ---------------------------------------------------
function LoC:Unlock()
    self.unlocked = true
    local f = self:Build()
    f:EnableMouse(true)
    f.icon:SetTexture(132315)       -- a stun icon as placeholder
    f.nameText:SetText(JugoUI.T("Kontrollverlust"))
    f.cdText:SetText("5")
    self.expiry = nil
    f:Show()
    Util.Print("Loss-of-Control-Anzeige entsperrt - ziehen zum Verschieben.")
end

function LoC:Lock()
    self.unlocked = false
    if self.frame then self.frame:EnableMouse(false) end
    self:Refresh()
    Util.Print("Loss-of-Control-Anzeige gesperrt.")
end

-- ---- lifecycle ----------------------------------------------------------------
function LoC:OnEnable()
    if not C_LossOfControl then return end      -- API missing on this client

    -- Replace Blizzard's built-in alert (not a secure frame). Blizzard's events
    -- can't be restored cleanly, so switching this module off needs a /reload to
    -- bring the original alert back.
    local blizzard = _G.LossOfControlFrame
    if blizzard then
        pcall(blizzard.UnregisterAllEvents, blizzard)
        pcall(blizzard.Hide, blizzard)
    end

    self:RegisterEventSafe("LOSS_OF_CONTROL_ADDED", "Refresh")
    self:RegisterEventSafe("LOSS_OF_CONTROL_UPDATE", "Refresh")
    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "Refresh")
    if self.frame and self.frame:GetScale() ~= (self:GetSetting("scale") or 1) then
        self.frame:SetScale(self:GetSetting("scale") or 1)
    end
    self:Refresh()
end

function LoC:OnDisable()
    self.unlocked = false
    self.expiry = nil
    if self.frame then
        self.frame:EnableMouse(false)
        self.frame:Hide()
    end
end

function LoC:OnUpdate()
    if self.frame then self.frame:SetScale(self:GetSetting("scale") or 1) end
    self:Refresh()
end

-- Public entry points used by the config (checkbox / scale).
function LoC:Update()
    if self:Sync() then self:Refresh() end
end

function LoC:ApplySettings()
    if self.frame then self.frame:SetScale(self:GetSetting("scale") or 1) end
    self:Update()
end
