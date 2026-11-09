-- JugoUI Buffs
-- Decides what happens to Blizzard's own buff / debuff frames (BuffFrame,
-- DebuffFrame) and, as a fallback, restyles them:
--
--   hidden   JugoUI's own buff display (PlayerBuffs) is on, or the player asked for
--            no buffs at the top right at all -> the frames are parked under a
--            hidden parent (reversible, no events / scripts touched)
--   styled   PlayerBuffs is off -> the frames sit in two movable, resizable
--            movers and get the JugoUI look
--   default  nothing of the above -> Blizzard's frames are left alone
--
-- Buffs:Evaluate() is the single place that switches between them; PlayerBuffs
-- calls it whenever its own state changes. The unit frame aura helpers
-- (UnlockAll / LockAll / ResetAll) live here as well.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local Buffs = JugoUI.Core:CreateModule("Buffs", true)
JugoUI.Buffs = Buffs

Buffs.defaults = {
    enabled = true,
    buffScale = 100, buffSize = 32,
    debuffScale = 100, debuffSize = 32,
    buffMoverWidth = 320, buffMoverHeight = 100,
    debuffMoverWidth = 320, debuffMoverHeight = 60,
    styleBlizzard = true,
    clipToBounds = false,
}

Buffs.frames = {}         -- "buffMover" / "debuffMover"
Buffs.unlocked = false
Buffs.mode = nil          -- "hidden" | "styled" | "default"

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"

-- Per kind: the Blizzard frame, mover look, default spot and size limits.
local KINDS = {
    buff = {
        frame = function() return _G.BuffFrame end,
        mover = "JugoUI_BuffMover", posKey = "buffs", label = "BUFFS\n(Resize: Bottom-Right)",
        overlay = { 0, 0.5, 0.25, 0.3 }, default = { "TOPRIGHT", "TOPRIGHT", -205, -13 },
        width = "buffMoverWidth", height = "buffMoverHeight", w = 320, h = 100,
        bounds = { 100, 50, 600, 300 }, scale = "buffScale", size = "buffSize",
    },
    debuff = {
        frame = function() return _G.DebuffFrame end,
        mover = "JugoUI_DebuffMover", posKey = "debuffs", label = "DEBUFFS\n(Resize: Bottom-Right)",
        overlay = { 0.5, 0.2, 0.2, 0.3 }, default = { "TOPRIGHT", "TOPRIGHT", -205, -115 },
        width = "debuffMoverWidth", height = "debuffMoverHeight", w = 320, h = 60,
        bounds = { 100, 40, 600, 200 }, scale = "debuffScale", size = "debuffSize",
    },
}
local KIND_ORDER = { "buff", "debuff" }

-- original placement of a Blizzard frame while we own it (frame -> state)
local placed = setmetatable({}, { __mode = "k" })
-- aura button -> what it looked like before we styled it
local styled = setmetatable({}, { __mode = "k" })
local updateHooked = setmetatable({}, { __mode = "k" })
local clipped = setmetatable({}, { __mode = "k" })

local function Theme() return Util.GetThemeColor() end

local function PointsOf(region)
    local points = {}
    for i = 1, region:GetNumPoints() do points[i] = { region:GetPoint(i) } end
    return points
end

local function SetPoints(region, points)
    region:ClearAllPoints()
    for _, p in ipairs(points) do region:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
end

-- ---- which mode? ------------------------------------------------------------------------
function Buffs:WantedMode()
    local profile = JugoUI.db and JugoUI.db.profile
    local pb = profile and profile.playerBuffs
    -- PlayerBuffs renders its own frames and wants Blizzard's gone (this reads the
    -- setting, not PlayerBuffs.active: Buffs starts first)
    if not pb or pb.enabled ~= false then return "hidden" end
    -- PlayerBuffs is off, but the player wants no buffs at the top right at all
    if pb.hideBlizzardWhenOff then return "hidden" end
    if self.active then return "styled" end
    return "default"
end

local function Parked()
    return { _G.BuffFrame, _G.DebuffFrame, _G.ConsolidatedBuffs }
end

function Buffs:ParkFrames()
    for _, frame in pairs(Parked()) do Util.HideBlizzardFrame(frame) end
end

function Buffs:UnparkFrames()
    for _, frame in pairs(Parked()) do Util.RestoreBlizzardFrame(frame) end
end

-- Switch to the wanted mode. Callable at any time, also while the module is off.
function Buffs:Evaluate()
    if not (JugoUI.db and JugoUI.db.profile) then return end
    if InCombatLockdown() then
        self.pending = true      -- the Blizzard frames cannot be moved in combat
        return
    end
    self.pending = false

    local old, mode = self.mode, self:WantedMode()
    if old ~= mode then
        if old == "styled" then self:LeaveStyled() end
        if old == "hidden" then self:UnparkFrames() end
        self.mode = mode
        if mode == "styled" then self:EnterStyled() end
    end
    -- re-assert: a loading screen or Edit Mode may have re-parented the frames
    if mode == "hidden" then self:ParkFrames() end
end

-- Evaluate + re-read the styled settings.
function Buffs:Refresh()
    self:Evaluate()
    if self.mode == "styled" and not InCombatLockdown() then
        self:ApplyStyledSettings()
    end
end

-- ---- movers --------------------------------------------------------------------------------
local function CreateResizeHandle(mover, onDone)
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
        onDone(mover:GetWidth(), mover:GetHeight())
    end)
    handle:SetScript("OnEnter", function() tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight") end)
    handle:SetScript("OnLeave", function() tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up") end)
    return handle
end

function Buffs:PlaceMover(kind)
    local def, mover = KINDS[kind], self.frames[kind .. "Mover"]
    if not mover then return end
    local positions = self:GetSetting("positions")
    local pos = positions and positions[def.posKey]
    local p = pos or def.default
    mover:ClearAllPoints()
    mover:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

function Buffs:SavePosition(kind, mover)
    local def = KINDS[kind]
    local point, _, relPoint, x, y = mover:GetPoint()
    x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
    local positions = self:GetSetting("positions")
    if type(positions) ~= "table" then positions = {} end
    positions[def.posKey] = { point, relPoint, x, y }
    self:SetSetting("positions", positions)
end

function Buffs:BuildMover(kind)
    local key = kind .. "Mover"
    if self.frames[key] then return self.frames[key] end
    local def = KINDS[kind]

    local mover = CreateFrame("Frame", def.mover, UIParent, "BackdropTemplate")
    mover:SetSize(self:GetSetting(def.width) or def.w, self:GetSetting(def.height) or def.h)
    -- MEDIUM, not BACKGROUND: a BACKGROUND-strata buff frame renders behind other
    -- UI and intermittently disappears behind it.
    mover:SetFrameStrata("MEDIUM")
    mover:SetClampedToScreen(true)
    mover:SetResizable(true)
    if mover.SetResizeBounds then
        mover:SetResizeBounds(def.bounds[1], def.bounds[2], def.bounds[3], def.bounds[4])
    end
    mover:SetMovable(true)
    mover:EnableMouse(false)            -- only while unlocked
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", function(frame)
        if Buffs.unlocked and not InCombatLockdown() then frame:StartMoving() end
    end)
    mover:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        Buffs:SavePosition(kind, frame)
    end)
    mover:SetBackdrop({ edgeFile = WHITE, edgeSize = 2 })
    mover:SetBackdropBorderColor(0, 0, 0, 0)

    mover.resizeHandle = CreateResizeHandle(mover, function(w, h)
        Buffs:SetSetting(def.width, w)
        Buffs:SetSetting(def.height, h)
        Buffs:UpdateClipping()
    end)

    local overlay = mover:CreateTexture(nil, "OVERLAY")
    overlay:SetAllPoints()
    overlay:SetColorTexture(def.overlay[1], def.overlay[2], def.overlay[3], def.overlay[4])
    overlay:Hide()
    mover.overlay = overlay

    local label = mover:CreateFontString(nil, "OVERLAY")
    label:SetFont(FONT, 13, "OUTLINE")
    label:SetPoint("CENTER")
    label:SetText(JugoUI.T(def.label))
    label:SetTextColor(1, 1, 1)
    label:Hide()
    mover.label = label

    self.frames[key] = mover
    self[key] = mover          -- the role presets look frames up by this name
    self:PlaceMover(kind)
    return mover
end

-- Edit Mode re-anchors the Blizzard frames to their managed slot, which would
-- decouple them from the mover. Pin them back whenever that happens.
function Buffs:InstallPinHooks()
    for _, kind in ipairs(KIND_ORDER) do
        local frame = KINDS[kind].frame()
        if frame and not self["pinHooked" .. kind] then
            self["pinHooked" .. kind] = true
            hooksecurefunc(frame, "SetPoint", function(f)
                if Buffs.mode ~= "styled" or Buffs.pinning or InCombatLockdown() then return end
                local mover = Buffs.frames[kind .. "Mover"]
                if not mover then return end
                Buffs.pinning = true
                f:ClearAllPoints()
                f:SetPoint("TOPRIGHT", mover, "TOPRIGHT", 0, 0)
                Buffs.pinning = false
            end)
        end
    end
    local bf = _G.BuffFrame
    if bf and not self.auraButtonsHooked and type(bf.UpdateAuraButtons) == "function" then
        -- modern clients only; Classic styles through the periodic refresh
        self.auraButtonsHooked = true
        hooksecurefunc(bf, "UpdateAuraButtons", function()
            if Buffs.mode == "styled" then Buffs:StyleAllBuffs() end
        end)
    end
end

function Buffs:RepinFrames()
    if InCombatLockdown() then return end
    for _, kind in ipairs(KIND_ORDER) do
        local frame, mover = KINDS[kind].frame(), self.frames[kind .. "Mover"]
        if frame and mover and placed[frame] then
            pcall(frame.ClearAllPoints, frame)
            pcall(frame.SetPoint, frame, "TOPRIGHT", mover, "TOPRIGHT", 0, 0)
        end
    end
end

function Buffs:EnterStyled()
    for _, kind in ipairs(KIND_ORDER) do
        local frame, mover = KINDS[kind].frame(), self:BuildMover(kind)
        mover:Show()
        if frame and not placed[frame] then
            placed[frame] = { parent = frame:GetParent(), points = PointsOf(frame), scale = frame:GetScale() }
            frame:SetParent(mover)
            frame:ClearAllPoints()
            frame:SetPoint("TOPRIGHT", mover, "TOPRIGHT", 0, 0)
        end
    end
    self:InstallPinHooks()
    self:ApplyStyledSettings()
end

function Buffs:LeaveStyled()
    -- first: the SetPoint pin hook must not fight the restore below
    self.mode = nil
    if self.unlocked then self:Lock(true) end
    self:StopClipTicker()
    self:UnstyleAll()
    for _, kind in ipairs(KIND_ORDER) do
        local frame, mover = KINDS[kind].frame(), self.frames[kind .. "Mover"]
        local s = frame and placed[frame]
        if s then
            placed[frame] = nil
            frame:SetParent(s.parent or UIParent)
            SetPoints(frame, s.points)
            frame:SetScale(s.scale or 1)
        end
        if mover then mover:Hide() end
    end
end

-- ---- styling ------------------------------------------------------------------------------------
local function ChildByName(button, suffix)
    local name = button.GetName and button:GetName()
    return name and _G[name .. suffix] or nil
end

-- 11.x: Duration / Count may be a container frame around the real FontString.
local function FontStringOf(obj)
    if not obj then return nil end
    if obj.SetFont then return obj end
    if obj.Text and obj.Text.SetFont then return obj.Text end
    if obj.GetRegions then
        for _, region in ipairs({ obj:GetRegions() }) do
            if region.IsObjectType and region:IsObjectType("FontString") then return region end
        end
    end
    return nil
end

local function IconOf(button)
    local element = button.Icon or button.icon or ChildByName(button, "Icon")
    if not element then return nil end
    if element.SetTexCoord then return element end
    if element.Icon and element.Icon.SetTexCoord then return element.Icon end
    if element.GetRegions then
        for _, region in ipairs({ element:GetRegions() }) do
            if region.IsObjectType and region:IsObjectType("Texture") then return region end
        end
    end
    return nil
end

local function PartsOf(button)
    return {
        icon = IconOf(button),
        border = button.Border or button.border or ChildByName(button, "Border"),
        symbol = button.Symbol or ChildByName(button, "Symbol"),
        duration = FontStringOf(button.Duration or button.duration or ChildByName(button, "Duration")),
        count = FontStringOf(button.Count or button.count or ChildByName(button, "Count")),
    }
end

local function RememberText(fs)
    if not fs then return nil end
    return { font = { fs:GetFont() }, points = PointsOf(fs), color = { fs:GetTextColor() } }
end

local function RestoreText(fs, s)
    if not (fs and s) then return end
    if s.font[1] then fs:SetFont(s.font[1], s.font[2], s.font[3]) end
    SetPoints(fs, s.points)
    fs:SetTextColor(s.color[1] or 1, s.color[2] or 1, s.color[3] or 1)
end

function Buffs:StyleAuraButton(button, isDebuff)
    if not button then return end
    local parts = PartsOf(button)

    if not styled[button] then
        styled[button] = {
            parts = parts,
            icon = parts.icon and { points = PointsOf(parts.icon), coords = { parts.icon:GetTexCoord() } } or nil,
            borderAlpha = parts.border and parts.border:GetAlpha() or nil,
            symbolAlpha = parts.symbol and parts.symbol:GetAlpha() or nil,
            duration = RememberText(parts.duration),
            count = RememberText(parts.count),
        }
    end

    local tr, tg, tb = Theme()
    if not button.jugoUIBorder then
        local frame = CreateFrame("Frame", nil, button, "BackdropTemplate")
        frame:SetPoint("TOPLEFT", -1, 1)
        frame:SetPoint("BOTTOMRIGHT", 1, -1)
        frame:SetBackdrop({ edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
        frame:SetFrameLevel(button:GetFrameLevel() + 1)
        button.jugoUIBorder = frame
    end
    button.jugoUIBorder:Show()
    if isDebuff then
        button.jugoUIBorder:SetBackdropBorderColor(0.9, 0.2, 0.2, 1)
    else
        button.jugoUIBorder:SetBackdropBorderColor(0.26, 0.27, 0.31, 1)
    end

    if not button.jugoUIBg then
        local bg = button:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetAllPoints()
        bg:SetColorTexture(0.05, 0.05, 0.08, 0.9)
        button.jugoUIBg = bg
    end
    button.jugoUIBg:Show()

    if parts.icon then
        parts.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        parts.icon:ClearAllPoints()
        parts.icon:SetPoint("TOPLEFT", 2, -2)
        parts.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    end
    if parts.border then parts.border:SetAlpha(0) end
    if parts.symbol then parts.symbol:SetAlpha(0) end
    if parts.duration then
        parts.duration:ClearAllPoints()
        parts.duration:SetPoint("BOTTOM", button, "BOTTOM", 0, 1)
        parts.duration:SetFont(FONT, 11, "OUTLINE")
        parts.duration:SetTextColor(1, 1, 1)
    end
    if parts.count then
        parts.count:ClearAllPoints()
        parts.count:SetPoint("TOPRIGHT", button, "TOPRIGHT", -1, -1)
        parts.count:SetFont(FONT, 13, "OUTLINE")
        parts.count:SetTextColor(1, 1, 1)
    end

    -- debuff border follows the debuff type
    if isDebuff and not updateHooked[button] and type(button.Update) == "function" then
        updateHooked[button] = true
        hooksecurefunc(button, "Update", function(self)
            if Buffs.mode ~= "styled" or not styled[self] or not self.jugoUIBorder then return end
            local color = self.debuffType and _G.DebuffTypeColor and _G.DebuffTypeColor[self.debuffType]
            if color then
                self.jugoUIBorder:SetBackdropBorderColor(color.r, color.g, color.b, 1)
            else
                self.jugoUIBorder:SetBackdropBorderColor(0.9, 0.2, 0.2, 1)
            end
        end)
    end
end

function Buffs:UnstyleAuraButton(button)
    local s = styled[button]
    if not s then return end
    styled[button] = nil
    local parts = s.parts
    if parts.icon and s.icon then
        parts.icon:SetTexCoord(unpack(s.icon.coords, 1, 8))
        SetPoints(parts.icon, s.icon.points)
    end
    if parts.border and s.borderAlpha then parts.border:SetAlpha(s.borderAlpha) end
    if parts.symbol and s.symbolAlpha then parts.symbol:SetAlpha(s.symbolAlpha) end
    RestoreText(parts.duration, s.duration)
    RestoreText(parts.count, s.count)
    if button.jugoUIBorder then button.jugoUIBorder:Hide() end
    if button.jugoUIBg then button.jugoUIBg:Hide() end
end

-- Every aura button Blizzard currently has (modern + the old global names).
local function EachAuraButton(fn)
    for _, kind in ipairs(KIND_ORDER) do
        local frame = KINDS[kind].frame()
        if frame and frame.auraFrames then
            for _, button in pairs(frame.auraFrames) do fn(button, kind == "debuff") end
        end
    end
    for i = 1, 40 do
        local buff, debuff = _G["BuffButton" .. i], _G["DebuffButton" .. i]
        if buff then fn(buff, false) end
        if debuff then fn(debuff, true) end
    end
end

function Buffs:StyleAllBuffs()
    if self.mode ~= "styled" or self:GetSetting("styleBlizzard") == false then return end
    EachAuraButton(function(button, isDebuff) self:StyleAuraButton(button, isDebuff) end)
end

function Buffs:UnstyleAll()
    local list = {}
    for button in pairs(styled) do list[#list + 1] = button end
    for _, button in ipairs(list) do self:UnstyleAuraButton(button) end
end

-- ---- settings ------------------------------------------------------------------------------------
function Buffs:ApplyStyledSettings()
    if self.mode ~= "styled" then return end
    for _, kind in ipairs(KIND_ORDER) do
        local def = KINDS[kind]
        local frame, mover = def.frame(), self.frames[kind .. "Mover"]
        if mover then
            mover:SetSize(self:GetSetting(def.width) or def.w, self:GetSetting(def.height) or def.h)
        end
        if frame then
            frame:SetScale((self:GetSetting(def.scale) or 100) / 100)
            local size = self:GetSetting(def.size) or 32
            if frame.auraFrames then
                for _, button in pairs(frame.auraFrames) do button:SetSize(size, size) end
            end
        end
    end
    if self:GetSetting("styleBlizzard") == false then
        self:UnstyleAll()
    else
        self:StyleAllBuffs()
    end
    self:UpdateClipping()
    if self:GetSetting("clipToBounds") then self:StartClipTicker() else self:StopClipTicker() end
end

-- Hide auras that stick out of their mover (opt-in).
function Buffs:UpdateClipping()
    local on = self.mode == "styled" and self:GetSetting("clipToBounds")
    for _, kind in ipairs(KIND_ORDER) do
        local frame, mover = KINDS[kind].frame(), self.frames[kind .. "Mover"]
        if frame and mover and frame.auraFrames then
            local ml, mr, mt, mb = mover:GetLeft(), mover:GetRight(), mover:GetTop(), mover:GetBottom()
            for _, button in pairs(frame.auraFrames) do
                if not on then
                    if clipped[button] then clipped[button] = nil; button:SetAlpha(1) end
                elseif button:IsShown() and ml and mr and mt and mb then
                    local l, r, t, b = button:GetLeft(), button:GetRight(), button:GetTop(), button:GetBottom()
                    if l and r and t and b then
                        local outside = l < ml - 5 or r > mr + 5 or t > mt + 5 or b < mb - 5
                        clipped[button] = true
                        button:SetAlpha(outside and 0 or 1)
                    end
                end
            end
        end
    end
end

function Buffs:StartClipTicker()
    if self.clipTicker then return end
    self.clipTicker = C_Timer.NewTicker(0.5, function() Buffs:UpdateClipping() end)
end

function Buffs:StopClipTicker()
    if self.clipTicker then
        self.clipTicker:Cancel()
        self.clipTicker = nil
    end
end

-- ---- unlock / lock / reset ---------------------------------------------------------------------------------
function Buffs:Unlock()
    self.unlocked = true
    local tr, tg, tb = Theme()
    for _, kind in ipairs(KIND_ORDER) do
        local mover = self.frames[kind .. "Mover"]
        if mover and mover:IsShown() then
            mover:EnableMouse(true)
            mover.overlay:Show()
            mover.label:Show()
            if kind == "buff" then
                mover:SetBackdropBorderColor(tr, tg, tb, 1)
            else
                mover:SetBackdropBorderColor(0.9, 0.3, 0.3, 1)
            end
            mover.resizeHandle:Show()
        end
    end
    Util.Print("Buff-Frames entsperrt - ziehen zum Verschieben, Größe unten rechts.")
end

function Buffs:Lock(silent)
    self.unlocked = false
    for _, kind in ipairs(KIND_ORDER) do
        local mover = self.frames[kind .. "Mover"]
        if mover then
            mover:EnableMouse(false)
            mover.overlay:Hide()
            mover.label:Hide()
            mover:SetBackdropBorderColor(0, 0, 0, 0)
            mover.resizeHandle:Hide()
        end
    end
    if not silent then Util.Print("Buff-Frames gesperrt.") end
end

function Buffs:ResetPositions()
    self:SetSetting("positions", {})
    for _, kind in ipairs(KIND_ORDER) do self:PlaceMover(kind) end
    Util.Print("Buff-Positionen zurückgesetzt.")
end

-- Unit frame auras (UnitFrames owns them)
function Buffs:UnlockUnitFrameAuras()
    if JugoUI.UnitFrames and JugoUI.UnitFrames.UnlockAuras then
        JugoUI.UnitFrames:UnlockAuras()
    else
        Util.Print("UnitFrames-Modul nicht verfügbar.")
    end
end

function Buffs:LockUnitFrameAuras()
    if JugoUI.UnitFrames and JugoUI.UnitFrames.LockAuras then
        JugoUI.UnitFrames:LockAuras()
    else
        Util.Print("UnitFrames-Modul nicht verfügbar.")
    end
end

function Buffs:ResetUnitFrameAuraPositions()
    if JugoUI.UnitFrames and JugoUI.UnitFrames.ResetAuraPositions then
        JugoUI.UnitFrames:ResetAuraPositions()
    else
        Util.Print("UnitFrames-Modul nicht verfügbar.")
    end
end

function Buffs:ApplyUnitFrameAuras()
    if JugoUI.UnitFrames and JugoUI.UnitFrames.UpdateAllFrames then
        JugoUI.UnitFrames:UpdateAllFrames()
    end
end

-- All buff / aura displays: the JugoUI buff display, the styled Blizzard frames
-- and the unit frame auras.
function Buffs:UnlockAll()
    local pb = JugoUI.PlayerBuffs
    if pb and pb.active then pb:Unlock() end
    self:Unlock()
    self:UnlockUnitFrameAuras()
end

function Buffs:LockAll()
    local pb = JugoUI.PlayerBuffs
    if pb and pb.active then pb:Lock() end
    self:Lock()
    self:LockUnitFrameAuras()
end

function Buffs:ResetAll()
    local pb = JugoUI.PlayerBuffs
    if pb and pb.active then pb:ResetPosition() end
    self:ResetPositions()
    self:ResetUnitFrameAuraPositions()
end

-- ---- lifecycle ----------------------------------------------------------------------------------------------------
function Buffs:OnEnable()
    self.active = true
    self:Refresh()
end

function Buffs:OnDisable()
    self.active = false
    self:Evaluate()
end

function Buffs:OnUpdate()
    self:Refresh()
end

-- Called by the config widgets.
function Buffs:ApplySettings()
    self:Sync()
    self:Refresh()
end

-- Evaluate has to run while the module is OFF as well (PlayerBuffs hides the
-- Blizzard frames through it), so these two events live on a plain frame.
function Buffs:OnRegen()
    if self.pending then self:Refresh() elseif self.mode == "styled" then self:RepinFrames() end
end

function Buffs:OnWorld()
    C_Timer.After(0.5, function()
        Buffs:Refresh()
        if Buffs.mode == "styled" then Buffs:RepinFrames() end
    end)
end

local control = CreateFrame("Frame")
control:RegisterEvent("PLAYER_REGEN_ENABLED")
control:RegisterEvent("PLAYER_ENTERING_WORLD")
control:SetScript("OnEvent", function(_, event)
    if not (JugoUI.db and JugoUI.db.profile) then return end
    if event == "PLAYER_REGEN_ENABLED" then Buffs:OnRegen() else Buffs:OnWorld() end
end)
Buffs.control = control

-- ---- slash command --------------------------------------------------------------------------------------------------
SLASH_JUGOBUFFS1 = "/jugobuffs"
SlashCmdList["JUGOBUFFS"] = function(msg)
    if msg == "unlock" then
        Buffs:Unlock()
    elseif msg == "lock" then
        Buffs:Lock()
    elseif msg == "reset" then
        Buffs:ResetPositions()
    elseif msg == "unlockuf" or msg == "unlockauras" then
        Buffs:UnlockUnitFrameAuras()
    elseif msg == "lockuf" or msg == "lockauras" then
        Buffs:LockUnitFrameAuras()
    elseif msg == "resetuf" or msg == "resetauras" then
        Buffs:ResetUnitFrameAuraPositions()
    elseif msg == "unlockall" then
        Buffs:UnlockAll()
    elseif msg == "lockall" then
        Buffs:LockAll()
    elseif msg == "resetall" then
        Buffs:ResetAll()
    else
        print("|cff00ff00JugoUI Buffs:|r")
        print("  |cff888888Blizzard Buff/Debuff Frames:|r")
        print("  /jugobuffs unlock - Unlock for moving")
        print("  /jugobuffs lock - Lock in place")
        print("  /jugobuffs reset - Reset positions")
        print("  |cff888888Unit Frame Auras:|r")
        print("  /jugobuffs unlockauras - Unlock unit frame auras")
        print("  /jugobuffs lockauras - Lock unit frame auras")
        print("  /jugobuffs resetauras - Reset unit frame aura positions")
        print("  |cff888888All:|r")
        print("  /jugobuffs unlockall - Unlock all")
        print("  /jugobuffs lockall - Lock all")
        print("  /jugobuffs resetall - Reset all positions")
    end
end
