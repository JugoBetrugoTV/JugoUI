-- JugoUI Buffs
-- Movable and stylable buff/debuff frames

local ADDON_NAME, JugoUI = ...

local Buffs = {}
JugoUI.Buffs = Buffs

Buffs.styledAuras = {}
Buffs.unlocked = false
Buffs.frames = {}

-- Get theme color (uses centralized utility)
local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

-- Initialize
function Buffs:Initialize()
    if self.initialized then return end
    self.initialized = true

    -- Wait for database
    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end

    local db = JugoUI.db.profile.buffs
    if type(db) ~= "table" then
        JugoUI.db.profile.buffs = {
            enabled = true,
            -- Buff frame settings
            buffScale = 100,
            buffSize = 32,
            buffSpacing = 2,
            buffsPerRow = 10,
            -- Debuff frame settings
            debuffScale = 100,
            debuffSize = 32,
            debuffSpacing = 2,
            debuffsPerRow = 10,
            -- Positions
            positions = {},
            -- Mover sizes
            buffMoverWidth = 320,
            buffMoverHeight = 100,
            debuffMoverWidth = 320,
            debuffMoverHeight = 60,
            -- Styling
            styleBlizzard = true,
            -- Clip auras to mover bounds
            clipToBounds = false,
        }
        db = JugoUI.db.profile.buffs
    end
    -- Ensure new settings exist in old profiles
    if db.buffMoverWidth == nil then db.buffMoverWidth = 320 end
    if db.buffMoverHeight == nil then db.buffMoverHeight = 100 end
    if db.debuffMoverWidth == nil then db.debuffMoverWidth = 320 end
    if db.debuffMoverHeight == nil then db.debuffMoverHeight = 60 end
    if db.clipToBounds == nil then db.clipToBounds = false end
    self.db = db

    if db.enabled == false then return end

    -- PlayerBuffs renders its OWN (cleanly movable) buff/debuff frames and hides
    -- Blizzard's BuffFrame. When it's active, this legacy module -- which parents
    -- the (now hidden) BuffFrame to a mover and fights Edit Mode -- must stand
    -- down, otherwise its dead mover shows up in "Unlock All" but moves nothing.
    -- Default: PlayerBuffs on -> this stays off. Only runs if PlayerBuffs is off.
    local pb = JugoUI.db.profile.playerBuffs
    if not pb or pb.enabled ~= false then return end
    -- PlayerBuffs is off AND the player wants no buff display at all -> Blizzard's
    -- frame stays hidden, so building movers/styling for it would only produce a
    -- dead mover in "Unlock All". Stand down as well.
    if pb.hideBlizzardWhenOff then return end

    -- Setup movable frames
    self:SetupBuffFrame()
    self:SetupDebuffFrame()

    -- Style auras
    self:SetupAuraStyling()

    -- Register events
    self:RegisterEvents()
end

-- Create resize handle for mover
local function CreateResizeHandle(mover, onResize)
    local handle = CreateFrame("Frame", nil, mover)
    handle:SetSize(16, 16)
    handle:SetPoint("BOTTOMRIGHT", -2, 2)
    handle:EnableMouse(true)
    handle:SetFrameLevel(mover:GetFrameLevel() + 5)
    handle:Hide()

    -- Visual indicator
    local tex = handle:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")

    handle:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            mover:StartSizing("BOTTOMRIGHT")
        end
    end)

    handle:SetScript("OnMouseUp", function(self, button)
        mover:StopMovingOrSizing()
        if onResize then
            onResize(mover:GetWidth(), mover:GetHeight())
        end
    end)

    handle:SetScript("OnEnter", function(self)
        tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    end)

    handle:SetScript("OnLeave", function(self)
        tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    end)

    return handle
end

-- Setup buff frame mover
function Buffs:SetupBuffFrame()
    if not BuffFrame then return end

    -- Create mover frame for buffs
    local mover = CreateFrame("Frame", "JugoUI_BuffMover", UIParent, "BackdropTemplate")
    mover:SetSize(self.db.buffMoverWidth or 320, self.db.buffMoverHeight or 100)
    -- MEDIUM, not BACKGROUND: a BACKGROUND-strata buff frame renders behind other
    -- UI and intermittently disappears behind it.
    mover:SetFrameStrata("MEDIUM")
    mover:SetClampedToScreen(true)
    mover:SetResizable(true)
    mover:SetResizeBounds(100, 50, 600, 300)

    -- Position from saved or default
    local pos = self.db.positions and self.db.positions.buffs
    if pos then
        mover:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        mover:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -205, -13)
    end

    -- Make movable
    mover:SetMovable(true)
    mover:EnableMouse(false) -- Only enable when unlocked
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", function(self)
        if Buffs.unlocked and not InCombatLockdown() then
            self:StartMoving()
        end
    end)
    mover:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        Buffs.db.positions = Buffs.db.positions or {}
        Buffs.db.positions.buffs = {point, relPoint, x, y}
    end)

    -- Resize handle
    local resizeHandle = CreateResizeHandle(mover, function(w, h)
        Buffs.db.buffMoverWidth = w
        Buffs.db.buffMoverHeight = h
        Buffs:UpdateClipping()
    end)
    mover.resizeHandle = resizeHandle

    -- Unlock overlay
    local overlay = mover:CreateTexture(nil, "OVERLAY")
    overlay:SetAllPoints()
    overlay:SetColorTexture(0, 0.5, 0.25, 0.3)
    overlay:Hide()
    mover.overlay = overlay

    local label = mover:CreateFontString(nil, "OVERLAY")
    label:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
    label:SetPoint("CENTER")
    label:SetText("BUFFS\n(Resize: Bottom-Right)")
    label:SetTextColor(1, 1, 1)
    label:Hide()
    mover.label = label

    -- Border when unlocked
    mover:SetBackdrop({
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    mover:SetBackdropBorderColor(0, 0, 0, 0)

    self.frames.buffMover = mover

    -- Parent BuffFrame to our mover
    BuffFrame:SetParent(mover)
    BuffFrame:ClearAllPoints()
    BuffFrame:SetPoint("TOPRIGHT", mover, "TOPRIGHT", 0, 0)

    -- Edit Mode re-anchors BuffFrame to its managed slot, which decouples it from
    -- the mover (the mover moves, the buffs stay). Re-pin to the mover whenever
    -- its anchor changes so the two stay together.
    if not BuffFrame._jugoPin then
        BuffFrame._jugoPin = true
        hooksecurefunc(BuffFrame, "SetPoint", function(bf)
            if bf._jugoPinning or InCombatLockdown() then return end
            local mv = Buffs.frames and Buffs.frames.buffMover
            if not mv then return end
            bf._jugoPinning = true
            bf:ClearAllPoints()
            bf:SetPoint("TOPRIGHT", mv, "TOPRIGHT", 0, 0)
            bf._jugoPinning = false
        end)
    end

    -- Apply scale
    self:ApplyBuffSettings()
end

-- Setup debuff frame mover
function Buffs:SetupDebuffFrame()
    if not DebuffFrame then return end

    -- Create mover frame for debuffs
    local mover = CreateFrame("Frame", "JugoUI_DebuffMover", UIParent, "BackdropTemplate")
    mover:SetSize(self.db.debuffMoverWidth or 320, self.db.debuffMoverHeight or 60)
    mover:SetFrameStrata("MEDIUM")
    mover:SetClampedToScreen(true)
    mover:SetResizable(true)
    mover:SetResizeBounds(100, 40, 600, 200)

    -- Position from saved or default
    local pos = self.db.positions and self.db.positions.debuffs
    if pos then
        mover:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        mover:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -205, -115)
    end

    -- Make movable
    mover:SetMovable(true)
    mover:EnableMouse(false)
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", function(self)
        if Buffs.unlocked and not InCombatLockdown() then
            self:StartMoving()
        end
    end)
    mover:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        Buffs.db.positions = Buffs.db.positions or {}
        Buffs.db.positions.debuffs = {point, relPoint, x, y}
    end)

    -- Resize handle
    local resizeHandle = CreateResizeHandle(mover, function(w, h)
        Buffs.db.debuffMoverWidth = w
        Buffs.db.debuffMoverHeight = h
        Buffs:UpdateClipping()
    end)
    mover.resizeHandle = resizeHandle

    -- Unlock overlay
    local overlay = mover:CreateTexture(nil, "OVERLAY")
    overlay:SetAllPoints()
    overlay:SetColorTexture(0.5, 0.2, 0.2, 0.3)
    overlay:Hide()
    mover.overlay = overlay

    local label = mover:CreateFontString(nil, "OVERLAY")
    label:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
    label:SetPoint("CENTER")
    label:SetText("DEBUFFS\n(Resize: Bottom-Right)")
    label:SetTextColor(1, 1, 1)
    label:Hide()
    mover.label = label

    -- Border when unlocked
    mover:SetBackdrop({
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    mover:SetBackdropBorderColor(0, 0, 0, 0)

    self.frames.debuffMover = mover

    -- Parent DebuffFrame to our mover
    DebuffFrame:SetParent(mover)
    DebuffFrame:ClearAllPoints()
    DebuffFrame:SetPoint("TOPRIGHT", mover, "TOPRIGHT", 0, 0)

    -- Keep it pinned to the mover against Edit Mode re-anchoring (see SetupBuffFrame).
    if not DebuffFrame._jugoPin then
        DebuffFrame._jugoPin = true
        hooksecurefunc(DebuffFrame, "SetPoint", function(df)
            if df._jugoPinning or InCombatLockdown() then return end
            local mv = Buffs.frames and Buffs.frames.debuffMover
            if not mv then return end
            df._jugoPinning = true
            df:ClearAllPoints()
            df:SetPoint("TOPRIGHT", mv, "TOPRIGHT", 0, 0)
            df._jugoPinning = false
        end)
    end

    -- Apply scale
    self:ApplyDebuffSettings()
end

-- Setup aura styling hooks
function Buffs:SetupAuraStyling()
    if not self.db.styleBlizzard then return end

    -- Hook into buff button layout (retail/modern only -- Classic Era's BuffFrame
    -- has no UpdateAuraButtons; there the styling runs via UNIT_AURA + the timer).
    if BuffFrame and type(BuffFrame.UpdateAuraButtons) == "function" then
        hooksecurefunc(BuffFrame, "UpdateAuraButtons", function()
            Buffs:StyleAllBuffs()
        end)
    end

    -- Initial styling
    C_Timer.After(0.2, function()
        self:StyleAllBuffs()
    end)
end

-- Register events
-- Re-anchor the Blizzard buff/debuff frames to our movers. The SetPoint hook
-- skips during combat (protected), so Edit Mode can leave them at its managed
-- slot after a fight -> re-pin explicitly once we're out of combat.
function Buffs:RepinFrames()
    if InCombatLockdown() then return end
    if BuffFrame and self.frames and self.frames.buffMover then
        pcall(BuffFrame.ClearAllPoints, BuffFrame)
        pcall(BuffFrame.SetPoint, BuffFrame, "TOPRIGHT", self.frames.buffMover, "TOPRIGHT", 0, 0)
    end
    if DebuffFrame and self.frames and self.frames.debuffMover then
        pcall(DebuffFrame.ClearAllPoints, DebuffFrame)
        pcall(DebuffFrame.SetPoint, DebuffFrame, "TOPRIGHT", self.frames.debuffMover, "TOPRIGHT", 0, 0)
    end
end

function Buffs:RegisterEvents()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:RegisterEvent("UNIT_AURA")
    f:SetScript("OnEvent", function(self, event, ...)
        if event == "PLAYER_REGEN_ENABLED" then
            Buffs:RepinFrames()
        elseif event == "PLAYER_ENTERING_WORLD" then
            C_Timer.After(0.5, function()
                Buffs:StyleAllBuffs()
                Buffs:ApplySettings()
                Buffs:RepinFrames()
            end)
        elseif event == "UNIT_AURA" then
            local unit = ...
            if unit == "player" then
                -- Re-check clipping when auras change
                C_Timer.After(0.1, function()
                    Buffs:UpdateClipping()
                end)
            end
        end
    end)
    self.eventFrame = f

    -- Periodic clipping update
    if self.db.clipToBounds then
        C_Timer.NewTicker(0.5, function()
            Buffs:UpdateClipping()
        end)
    end
end

-- Apply buff frame settings
function Buffs:ApplyBuffSettings()
    if not BuffFrame then return end

    local scale = (self.db.buffScale or 100) / 100
    local iconSize = self.db.buffSize or 32

    BuffFrame:SetScale(scale)

    -- Apply icon size to buff buttons
    if BuffFrame.auraFrames then
        for _, auraFrame in pairs(BuffFrame.auraFrames) do
            auraFrame:SetSize(iconSize, iconSize)
        end
    end

    -- Update clipping
    self:UpdateClipping()
end

-- Apply debuff frame settings
function Buffs:ApplyDebuffSettings()
    if not DebuffFrame then return end

    local scale = (self.db.debuffScale or 100) / 100
    local iconSize = self.db.debuffSize or 32

    DebuffFrame:SetScale(scale)

    -- Apply icon size to debuff buttons
    if DebuffFrame.auraFrames then
        for _, auraFrame in pairs(DebuffFrame.auraFrames) do
            auraFrame:SetSize(iconSize, iconSize)
        end
    end

    -- Update clipping
    self:UpdateClipping()
end

-- Apply all settings (real-time update)
function Buffs:ApplySettings()
    self:ApplyBuffSettings()
    self:ApplyDebuffSettings()
    self:StyleAllBuffs()
end

-- Style all buff buttons
function Buffs:StyleAllBuffs()
    if not self.db.styleBlizzard then return end

    -- Style buff buttons
    if BuffFrame and BuffFrame.auraFrames then
        for _, auraFrame in pairs(BuffFrame.auraFrames) do
            self:StyleAuraButton(auraFrame, false)
        end
    end

    -- Style debuff buttons
    if DebuffFrame and DebuffFrame.auraFrames then
        for _, auraFrame in pairs(DebuffFrame.auraFrames) do
            self:StyleAuraButton(auraFrame, true)
        end
    end

    -- Fallback for older naming conventions
    for i = 1, 40 do
        local buffButton = _G["BuffButton" .. i]
        if buffButton then
            self:StyleAuraButton(buffButton, false)
        end

        local debuffButton = _G["DebuffButton" .. i]
        if debuffButton then
            self:StyleAuraButton(debuffButton, true)
        end
    end
end

-- Style a single aura button
function Buffs:StyleAuraButton(button, isDebuff)
    if not button then return end
    if self.styledAuras[button] then return end

    local tr, tg, tb = GetThemeColor()

    -- Get elements (WoW 11.x structure: Icon may be a frame containing the actual texture)
    local iconElement = button.Icon or button.icon or _G[button:GetName() and button:GetName() .. "Icon"]
    local icon = nil
    if iconElement then
        -- Check if it's the texture directly or a frame containing the texture
        if iconElement.SetTexCoord then
            icon = iconElement
        elseif iconElement.Icon then
            icon = iconElement.Icon
        elseif iconElement.GetTexture then
            -- Try to find the texture child
            for _, child in ipairs({iconElement:GetRegions()}) do
                if child:IsObjectType("Texture") then
                    icon = child
                    break
                end
            end
        end
    end
    local border = button.Border or button.border or _G[button:GetName() and button:GetName() .. "Border"]
    local duration = button.Duration or button.duration or _G[button:GetName() and button:GetName() .. "Duration"]
    local count = button.Count or button.count or _G[button:GetName() and button:GetName() .. "Count"]
    local symbol = button.Symbol or _G[button:GetName() and button:GetName() .. "Symbol"]

    -- Create our border
    if not button.jugoUIBorder then
        local borderFrame = CreateFrame("Frame", nil, button, "BackdropTemplate")
        borderFrame:SetPoint("TOPLEFT", -1, 1)
        borderFrame:SetPoint("BOTTOMRIGHT", 1, -1)
        borderFrame:SetBackdrop({
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })

        -- Color based on buff/debuff
        if isDebuff then
            borderFrame:SetBackdropBorderColor(0.9, 0.2, 0.2, 1)
        else
            borderFrame:SetBackdropBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)
        end

        borderFrame:SetFrameLevel(button:GetFrameLevel() + 1)
        button.jugoUIBorder = borderFrame
    end

    -- Create background
    if not button.jugoUIBg then
        local bg = button:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetAllPoints()
        bg:SetColorTexture(0.05, 0.05, 0.08, 0.9)
        button.jugoUIBg = bg
    end

    -- Style icon
    if icon then
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", 2, -2)
        icon:SetPoint("BOTTOMRIGHT", -2, 2)
    end

    -- Hide Blizzard border
    if border then
        border:SetAlpha(0)
    end

    -- Hide debuff type symbol
    if symbol then
        symbol:SetAlpha(0)
    end

    -- Style duration text (WoW 11.x: Duration may be a Frame container, not FontString)
    if duration then
        local durationText = duration
        -- Check if it's a Frame container
        if not duration.SetFont then
            -- Try to find FontString inside
            if duration.Text then
                durationText = duration.Text
            elseif duration.GetRegions then
                for _, child in ipairs({duration:GetRegions()}) do
                    if child:IsObjectType("FontString") then
                        durationText = child
                        break
                    end
                end
            end
        end
        if durationText and durationText.SetFont then
            durationText:ClearAllPoints()
            durationText:SetPoint("BOTTOM", button, "BOTTOM", 0, 1)
            durationText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
            durationText:SetTextColor(1, 1, 1)
        end
    end

    -- Style count (WoW 11.x: Count may be a Frame container, not FontString)
    if count then
        local countText = count
        -- Check if it's a Frame container
        if not count.SetFont then
            -- Try to find FontString inside
            if count.Text then
                countText = count.Text
            elseif count.GetRegions then
                for _, child in ipairs({count:GetRegions()}) do
                    if child:IsObjectType("FontString") then
                        countText = child
                        break
                    end
                end
            end
        end
        if countText and countText.SetFont then
            countText:ClearAllPoints()
            countText:SetPoint("TOPRIGHT", button, "TOPRIGHT", -1, -1)
            countText:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
            countText:SetTextColor(1, 1, 1)
        end
    end

    -- Hook for updating debuff border color based on type (only if Update exists)
    if isDebuff and not button.jugoUIHooked and button.Update and type(button.Update) == "function" then
        hooksecurefunc(button, "Update", function(self)
            if self.jugoUIBorder then
                local debuffType = self.debuffType
                if debuffType then
                    local color = DebuffTypeColor[debuffType]
                    if color then
                        self.jugoUIBorder:SetBackdropBorderColor(color.r, color.g, color.b, 1)
                    end
                else
                    self.jugoUIBorder:SetBackdropBorderColor(0.9, 0.2, 0.2, 1)
                end
            end
        end)
        button.jugoUIHooked = true
    end

    self.styledAuras[button] = true
end

-- Update clipping for auras within mover bounds
function Buffs:UpdateClipping()
    if not self.db.clipToBounds then return end

    -- For buff mover
    if self.frames.buffMover and BuffFrame then
        local mover = self.frames.buffMover
        -- Hide auras that extend beyond mover bounds
        if BuffFrame.auraFrames then
            local moverWidth = mover:GetWidth()
            local moverHeight = mover:GetHeight()
            local scale = (self.db.buffScale or 100) / 100

            for _, auraFrame in pairs(BuffFrame.auraFrames) do
                if auraFrame:IsShown() then
                    local left = auraFrame:GetLeft()
                    local right = auraFrame:GetRight()
                    local top = auraFrame:GetTop()
                    local bottom = auraFrame:GetBottom()
                    local moverLeft = mover:GetLeft()
                    local moverRight = mover:GetRight()
                    local moverTop = mover:GetTop()
                    local moverBottom = mover:GetBottom()

                    if left and right and top and bottom and moverLeft and moverRight and moverTop and moverBottom then
                        -- Check if aura is outside bounds
                        local outsideBounds = (left < moverLeft - 5) or (right > moverRight + 5) or
                                              (top > moverTop + 5) or (bottom < moverBottom - 5)
                        auraFrame:SetAlpha(outsideBounds and 0 or 1)
                    end
                end
            end
        end
    end

    -- For debuff mover
    if self.frames.debuffMover and DebuffFrame then
        local mover = self.frames.debuffMover
        if DebuffFrame.auraFrames then
            for _, auraFrame in pairs(DebuffFrame.auraFrames) do
                if auraFrame:IsShown() then
                    local left = auraFrame:GetLeft()
                    local right = auraFrame:GetRight()
                    local top = auraFrame:GetTop()
                    local bottom = auraFrame:GetBottom()
                    local moverLeft = mover:GetLeft()
                    local moverRight = mover:GetRight()
                    local moverTop = mover:GetTop()
                    local moverBottom = mover:GetBottom()

                    if left and right and top and bottom and moverLeft and moverRight and moverTop and moverBottom then
                        local outsideBounds = (left < moverLeft - 5) or (right > moverRight + 5) or
                                              (top > moverTop + 5) or (bottom < moverBottom - 5)
                        auraFrame:SetAlpha(outsideBounds and 0 or 1)
                    end
                end
            end
        end
    end
end

-- Unlock for moving
function Buffs:Unlock()
    self.unlocked = true
    local tr, tg, tb = GetThemeColor()

    if self.frames.buffMover then
        self.frames.buffMover:EnableMouse(true)
        self.frames.buffMover.overlay:Show()
        self.frames.buffMover.label:Show()
        self.frames.buffMover:SetBackdropBorderColor(tr, tg, tb, 1)
        if self.frames.buffMover.resizeHandle then
            self.frames.buffMover.resizeHandle:Show()
        end
    end

    if self.frames.debuffMover then
        self.frames.debuffMover:EnableMouse(true)
        self.frames.debuffMover.overlay:Show()
        self.frames.debuffMover.label:Show()
        self.frames.debuffMover:SetBackdropBorderColor(0.9, 0.3, 0.3, 1)
        if self.frames.debuffMover.resizeHandle then
            self.frames.debuffMover.resizeHandle:Show()
        end
    end

    print("|cff00ff00JugoUI|r: Buff frames unlocked - drag to move, resize from bottom-right corner")
end

-- Lock
function Buffs:Lock()
    self.unlocked = false

    if self.frames.buffMover then
        self.frames.buffMover:EnableMouse(false)
        self.frames.buffMover.overlay:Hide()
        self.frames.buffMover.label:Hide()
        self.frames.buffMover:SetBackdropBorderColor(0, 0, 0, 0)
        if self.frames.buffMover.resizeHandle then
            self.frames.buffMover.resizeHandle:Hide()
        end
    end

    if self.frames.debuffMover then
        self.frames.debuffMover:EnableMouse(false)
        self.frames.debuffMover.overlay:Hide()
        self.frames.debuffMover.label:Hide()
        self.frames.debuffMover:SetBackdropBorderColor(0, 0, 0, 0)
        if self.frames.debuffMover.resizeHandle then
            self.frames.debuffMover.resizeHandle:Hide()
        end
    end

    print("|cff00ff00JugoUI|r: Buff frames locked")
end

-- Reset positions
function Buffs:ResetPositions()
    self.db.positions = {}

    if self.frames.buffMover then
        self.frames.buffMover:ClearAllPoints()
        self.frames.buffMover:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -205, -13)
    end

    if self.frames.debuffMover then
        self.frames.debuffMover:ClearAllPoints()
        self.frames.debuffMover:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -205, -115)
    end

    print("|cff00ff00JugoUI|r: Buff positions reset")
end

-- Register module
local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("Buffs", Buffs)
    end
end

-- Initialize on PLAYER_LOGIN
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(0.5, function()
        RegisterModule()
        Buffs:Initialize()
    end)
end)

-- Unit Frame Aura control (delegates to UnitFrames module)
function Buffs:UnlockUnitFrameAuras()
    if JugoUI.UnitFrames and JugoUI.UnitFrames.UnlockAuras then
        JugoUI.UnitFrames:UnlockAuras()
    else
        print("|cff00ff00JugoUI|r: UnitFrames module not available")
    end
end

function Buffs:LockUnitFrameAuras()
    if JugoUI.UnitFrames and JugoUI.UnitFrames.LockAuras then
        JugoUI.UnitFrames:LockAuras()
    else
        print("|cff00ff00JugoUI|r: UnitFrames module not available")
    end
end

function Buffs:ResetUnitFrameAuraPositions()
    if JugoUI.UnitFrames and JugoUI.UnitFrames.ResetAuraPositions then
        JugoUI.UnitFrames:ResetAuraPositions()
    else
        print("|cff00ff00JugoUI|r: UnitFrames module not available")
    end
end

-- Apply unit frame aura settings (real-time update)
function Buffs:ApplyUnitFrameAuras()
    if JugoUI.UnitFrames and JugoUI.UnitFrames.UpdateAllFrames then
        JugoUI.UnitFrames:UpdateAllFrames()
    end
end

-- Unlock all buffs/debuffs (both Blizzard and unit frame auras)
function Buffs:UnlockAll()
    self:Unlock()
    self:UnlockUnitFrameAuras()
end

-- Lock all buffs/debuffs
function Buffs:LockAll()
    self:Lock()
    self:LockUnitFrameAuras()
end

-- Reset all positions
function Buffs:ResetAll()
    self:ResetPositions()
    self:ResetUnitFrameAuraPositions()
end

-- Slash commands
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
