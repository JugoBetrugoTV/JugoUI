-- JugoUI Action Bars
-- Restyle Blizzard's action bars with size, spacing and fade support

local ADDON_NAME, JugoUI = ...

local ActionBars = JugoUI.Core:CreateModule("ActionBars")
JugoUI.ActionBars = ActionBars

-- Register module immediately
JugoUI.Core:RegisterModule("ActionBars", ActionBars)

-- Storage
ActionBars.bars = {}
ActionBars.styledButtons = {}
ActionBars.allButtons = {}
ActionBars.stanceButtons = {}
ActionBars.petButtons = {}
ActionBars.inCombat = false

-- Default button size
local DEFAULT_BUTTON_SIZE = 36
local DEFAULT_SPACING = 2

-- Get theme color (uses centralized utility)
local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

-- Initialize the module
function ActionBars:OnInitialize()
    self.db = JugoUI.db.profile.actionbars
end

-- Enable the module
function ActionBars:OnEnable()
    self.enabled = true

    -- Style the Blizzard bars
    self:StyleBlizzardBars()

    -- Apply size and spacing
    self:ApplyButtonSettings()

    -- Setup fade system
    self:SetupFadeSystem()

    -- Register events
    self:RegisterEvents()
end

-- Disable the module
function ActionBars:OnDisable()
    self.enabled = false
end

-- Apply settings (called when settings change)
function ActionBars:ApplySettings()
    if not self.enabled then return end
    if InCombatLockdown() then
        -- Schedule for after combat
        C_Timer.After(0.5, function()
            if not InCombatLockdown() then
                self:ApplySettings()
            end
        end)
        return
    end

    -- Refresh db reference
    self.db = JugoUI.db.profile.actionbars

    self:ApplyButtonSettings()
    self:UpdateFadeState()
    self:UpdateButtonVisuals()
    self:HideBlizzardArt()
end

-- Register events
function ActionBars:RegisterEvents()
    local eventFrame = CreateFrame("Frame")
    self.eventFrame = eventFrame

    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    eventFrame:RegisterEvent("ACTIONBAR_SHOWGRID")
    eventFrame:RegisterEvent("ACTIONBAR_HIDEGRID")
    eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")

    eventFrame:SetScript("OnEvent", function(_, event, ...)
        if event == "PLAYER_ENTERING_WORLD" then
            if not InCombatLockdown() then
                self:StyleBlizzardBars()
                self:ApplyButtonSettings()
            end
            self:UpdateFadeState()
        elseif event == "PLAYER_REGEN_ENABLED" then
            self.inCombat = false
            self:StyleBlizzardBars()
            self:UpdateFadeState()
        elseif event == "PLAYER_REGEN_DISABLED" then
            self.inCombat = true
            self:UpdateFadeState()
        elseif event == "ACTIONBAR_SHOWGRID" or event == "ACTIONBAR_HIDEGRID" then
            self:UpdateFadeState()
        elseif event == "PLAYER_TARGET_CHANGED" then
            self:UpdateFadeState()
        end
    end)
end

-- Style all Blizzard bars
function ActionBars:StyleBlizzardBars()
    if InCombatLockdown() then return end

    -- Clear previous button lists
    wipe(self.allButtons)
    wipe(self.stanceButtons)
    wipe(self.petButtons)

    -- Style main action buttons (ActionButton1-12)
    for i = 1, 12 do
        local btn = _G["ActionButton" .. i]
        if btn then
            self:StyleButton(btn)
            table.insert(self.allButtons, btn)
        end
    end

    -- Style MultiBar buttons
    local multiBars = {
        "MultiBarBottomLeftButton",
        "MultiBarBottomRightButton",
        "MultiBarRightButton",
        "MultiBarLeftButton",
        "MultiBar5Button",
        "MultiBar6Button",
        "MultiBar7Button",
    }

    for _, barPrefix in ipairs(multiBars) do
        for i = 1, 12 do
            local btn = _G[barPrefix .. i]
            if btn then
                self:StyleButton(btn)
                table.insert(self.allButtons, btn)
            end
        end
    end

    -- Style pet buttons (separate list for different sizing)
    for i = 1, 10 do
        local btn = _G["PetActionButton" .. i]
        if btn then
            self:StyleButton(btn, true)  -- isPetOrStance = true
            table.insert(self.petButtons, btn)
        end
    end

    -- Style stance buttons (separate list for different sizing)
    for i = 1, 10 do
        local btn = _G["StanceButton" .. i]
        if btn then
            self:StyleButton(btn, true)  -- isPetOrStance = true
            table.insert(self.stanceButtons, btn)
        end
    end

    -- Hide some Blizzard bar decorations
    self:HideBlizzardArt()
end

-- Apply button size and spacing settings
function ActionBars:ApplyButtonSettings()
    if InCombatLockdown() then return end

    local buttonSize = self.db and self.db.buttonSize or DEFAULT_BUTTON_SIZE
    local stanceSize = self.db and self.db.stanceSize or 30
    local petSize = self.db and self.db.petSize or 30
    local spacing = self.db and self.db.buttonSpacing or DEFAULT_SPACING

    -- Apply size to main action buttons (NOT stance/pet)
    for _, button in ipairs(self.allButtons) do
        if button and button:GetObjectType() == "CheckButton" then
            button:SetSize(buttonSize, buttonSize)

            -- Update icon inset
            local icon = button.icon or _G[button:GetName() .. "Icon"]
            if icon then
                icon:ClearAllPoints()
                icon:SetPoint("TOPLEFT", 2, -2)
                icon:SetPoint("BOTTOMRIGHT", -2, 2)
            end
        end
    end

    -- Apply separate size to stance buttons
    for _, button in ipairs(self.stanceButtons) do
        if button and button:GetObjectType() == "CheckButton" then
            button:SetSize(stanceSize, stanceSize)

            local icon = button.icon or _G[button:GetName() .. "Icon"]
            if icon then
                icon:ClearAllPoints()
                icon:SetPoint("TOPLEFT", 2, -2)
                icon:SetPoint("BOTTOMRIGHT", -2, 2)
            end
        end
    end

    -- Apply separate size to pet buttons
    for _, button in ipairs(self.petButtons) do
        if button and button:GetObjectType() == "CheckButton" then
            button:SetSize(petSize, petSize)

            local icon = button.icon or _G[button:GetName() .. "Icon"]
            if icon then
                icon:ClearAllPoints()
                icon:SetPoint("TOPLEFT", 2, -2)
                icon:SetPoint("BOTTOMRIGHT", -2, 2)
            end
        end
    end
end

-- Setup fade system
function ActionBars:SetupFadeSystem()
    self.fadeFrame = CreateFrame("Frame")
    self.currentAlpha = 1.0
    self.targetAlpha = 1.0

    self.fadeThrottle = 0

    self.fadeFrame:SetScript("OnUpdate", function(self, elapsed)
        -- Poll the mouseover/target/combat state instead of hooking each
        -- secure action button's OnEnter (an insecure script hook on a
        -- Blizzard action button taints its OnEnter and blocks the native
        -- SetAttribute in UpdatePressAndHoldAction — the ADDON_ACTION_BLOCKED
        -- error on hover). Polling keeps fade working without any taint.
        ActionBars.fadeThrottle = ActionBars.fadeThrottle + elapsed
        if ActionBars.fadeThrottle >= 0.1 then
            ActionBars.fadeThrottle = 0
            ActionBars:UpdateFadeState()
        end

        if ActionBars.currentAlpha ~= ActionBars.targetAlpha then
            local step = elapsed * 3  -- Fade speed
            if ActionBars.currentAlpha < ActionBars.targetAlpha then
                ActionBars.currentAlpha = math.min(ActionBars.currentAlpha + step, ActionBars.targetAlpha)
            else
                ActionBars.currentAlpha = math.max(ActionBars.currentAlpha - step, ActionBars.targetAlpha)
            end
            ActionBars:SetBarsAlpha(ActionBars.currentAlpha)
        end
    end)
end

-- Update fade state based on conditions
function ActionBars:UpdateFadeState()
    if not self.db or not self.db.fadeOutOfCombat then
        self.targetAlpha = 1.0
        return
    end

    -- Don't fade if in combat
    if self.inCombat then
        self.targetAlpha = 1.0
        return
    end

    -- Don't fade if mouse is over action bar area
    if self:IsMouseOverBars() then
        self.targetAlpha = 1.0
        return
    end

    -- Don't fade if we have a target
    if UnitExists("target") then
        self.targetAlpha = 1.0
        return
    end

    -- Fade out to configured alpha (convert from 0-100 to 0-1)
    local fadeAlpha = self.db.fadeAlpha or 30
    self.targetAlpha = fadeAlpha / 100
end

-- Check if mouse is over any action bar
function ActionBars:IsMouseOverBars()
    for _, button in ipairs(self.allButtons) do
        if button and button:IsMouseOver() then
            return true
        end
    end

    for _, button in ipairs(self.stanceButtons) do
        if button and button:IsMouseOver() then
            return true
        end
    end

    for _, button in ipairs(self.petButtons) do
        if button and button:IsMouseOver() then
            return true
        end
    end

    -- Also check if hovering over the main bar area
    if MainMenuBar and MainMenuBar:IsMouseOver() then
        return true
    end

    return false
end

-- Set alpha for all action bar buttons
function ActionBars:SetBarsAlpha(alpha)
    for _, button in ipairs(self.allButtons) do
        if button then
            button:SetAlpha(alpha)
        end
    end

    for _, button in ipairs(self.stanceButtons) do
        if button then
            button:SetAlpha(alpha)
        end
    end

    for _, button in ipairs(self.petButtons) do
        if button then
            button:SetAlpha(alpha)
        end
    end
end

-- Style a single button
function ActionBars:StyleButton(button, isPetOrStance)
    if not button then return end
    if self.styledButtons[button] then return end

    -- Get button elements
    local name = button:GetName()
    local icon = _G[name .. "Icon"] or button.icon
    local cooldown = _G[name .. "Cooldown"] or button.cooldown
    local hotkey = _G[name .. "HotKey"] or button.HotKey
    local count = _G[name .. "Count"] or button.Count
    local border = _G[name .. "Border"] or button.Border
    local normalTexture = _G[name .. "NormalTexture"] or button.NormalTexture or button:GetNormalTexture()
    local flash = _G[name .. "Flash"] or button.Flash
    local highlight = button:GetHighlightTexture()
    local pushedTexture = button:GetPushedTexture()
    local checkedTexture = button.GetCheckedTexture and button:GetCheckedTexture()

    local tr, tg, tb = GetThemeColor()

    -- Create soft outer shadow (no hard border)
    if not button.jugoUIShadow then
        local shadow = button:CreateTexture(nil, "BACKGROUND", nil, -2)
        shadow:SetPoint("TOPLEFT", -4, 4)
        shadow:SetPoint("BOTTOMRIGHT", 4, -4)
        shadow:SetTexture(JugoUI.Media.textures.hqShadow or JugoUI.Media.textures.glow)
        shadow:SetVertexColor(0, 0, 0, 0.5)
        button.jugoUIShadow = shadow
    end

    -- Theme glow (subtle, no border)
    if not button.jugoUIGlow then
        local glow = button:CreateTexture(nil, "BACKGROUND", nil, -1)
        glow:SetPoint("TOPLEFT", -2, 2)
        glow:SetPoint("BOTTOMRIGHT", 2, -2)
        glow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow)
        glow:SetVertexColor(tr, tg, tb, 0.15)
        button.jugoUIGlow = glow
    end

    -- Create background
    if not button.jugoUIBg then
        local bg = button:CreateTexture(nil, "BACKGROUND", nil, 0)
        bg:SetAllPoints()
        -- Use custom high-quality action bar button texture
        bg:SetTexture(JugoUI.Media.textures.abButtonNormalHQ or JugoUI.Media.textures.hqButtonNormal or "Interface\\Buttons\\WHITE8X8")
        bg:SetVertexColor(0.06, 0.06, 0.09, 0.95)
        button.jugoUIBg = bg
    end

    -- Remove any existing shine effect (disabled - user doesn't want the bright line)
    if button.jugoUIShine then
        button.jugoUIShine:Hide()
    end

    -- Style the icon
    if icon then
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", -1, 1)
    end

    -- Hide Blizzard border textures and hover effects
    if normalTexture then
        normalTexture:SetAlpha(0)
    end
    if border then
        border:SetAlpha(0)
    end

    -- Flash animation - only hide if configured to do so
    local hideFlash = self.db and self.db.hideFlash
    if flash and hideFlash then
        flash:SetAlpha(0)
    end

    -- Hide Blizzard hover highlight effect completely
    if highlight then
        highlight:SetAlpha(0)
    end

    -- Style pushed texture (when button is pressed)
    if pushedTexture then
        pushedTexture:SetTexture(nil)
    end

    -- Style checked texture (for stance buttons, etc)
    if checkedTexture then
        checkedTexture:SetColorTexture(0, 0.8, 0.4, 0.3)
        checkedTexture:ClearAllPoints()
        checkedTexture:SetPoint("TOPLEFT", 2, -2)
        checkedTexture:SetPoint("BOTTOMRIGHT", -2, 2)
    end

    -- Style hotkey
    if hotkey then
        hotkey:ClearAllPoints()
        hotkey:SetPoint("TOPRIGHT", -2, -2)
        hotkey:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
        hotkey:SetTextColor(0.9, 0.9, 0.9)
        hotkey:SetJustifyH("RIGHT")

        -- Show hotkeys by default (unless explicitly disabled)
        local showHotkeys = true
        if self.db and self.db.showHotkeys == false then
            showHotkeys = false
        end
        if showHotkeys then
            hotkey:Show()
        else
            hotkey:Hide()
        end
    end

    -- Style count
    if count then
        count:ClearAllPoints()
        count:SetPoint("BOTTOMRIGHT", -2, 2)
        count:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
        count:SetTextColor(1, 1, 1)
    end

    -- Style cooldown
    if cooldown then
        cooldown:SetDrawEdge(false)
        cooldown:SetDrawBling(false)
        cooldown:SetSwipeColor(0, 0, 0, 0.8)
    end

    -- Hide macro name if configured
    local macroName = _G[name .. "Name"] or button.Name
    if macroName then
        if self.db and self.db.showMacroNames then
            macroName:Show()
            macroName:SetFont("Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
        else
            macroName:Hide()
        end
    end

    -- NOTE: We deliberately do NOT HookScript OnEnter/OnLeave on these secure
    -- Blizzard action buttons. An insecure script hook taints the button's
    -- OnEnter, which blocks the native SetAttribute call in
    -- UpdatePressAndHoldAction (ADDON_ACTION_BLOCKED on hover, e.g. TBC 2.5.6).
    -- The hover-fade recheck is handled by the polling OnUpdate in
    -- SetupFadeSystem, and jugoUIBorder was never created, so nothing is lost.

    self.styledButtons[button] = true
end

-- Update button visuals (hotkeys, macro names, etc.) without re-styling
function ActionBars:UpdateButtonVisuals()
    if InCombatLockdown() then return end

    local showHotkeys = self.db and self.db.showHotkeys ~= false
    local showMacroNames = self.db and self.db.showMacroNames

    -- Update all styled buttons
    for button, _ in pairs(self.styledButtons) do
        if button then
            -- Update hotkey visibility
            local hotkey = button.HotKey or _G[button:GetName() .. "HotKey"]
            if hotkey then
                if showHotkeys then
                    hotkey:Show()
                else
                    hotkey:Hide()
                end
            end

            -- Update macro name visibility
            local name = button.Name or _G[button:GetName() .. "Name"]
            if name then
                if showMacroNames then
                    name:Show()
                else
                    name:Hide()
                end
            end
        end
    end
end

-- Hide Blizzard bar art/decorations (but keep micro menu and bags!)
function ActionBars:HideBlizzardArt()
    if InCombatLockdown() then return end

    local showGryphons = self.db and self.db.showGryphons

    -- Only hide decorative elements, NOT functional buttons
    local hideFrames = {
        "MainMenuBarArtFrameBackground",
        "StatusTrackingBarManager",
        "MainMenuBarPerformanceBar",
        "ActionBarUpButton",
        "ActionBarDownButton",
    }

    for _, frameName in ipairs(hideFrames) do
        local frame = _G[frameName]
        if frame then
            frame:SetAlpha(0)
            frame:EnableMouse(false)
        end
    end

    -- Hide only the bar artwork, keep functional buttons
    if MainMenuBar then
        local artFrame = MainMenuBar.ArtFrame or MainMenuBarArtFrame
        if artFrame then
            if showGryphons then
                -- Show gryphons: restore artFrame visibility for EndCaps
                artFrame:SetAlpha(1)
                -- Hide only the background texture, not the gryphons
                if artFrame.Background then
                    artFrame.Background:SetAlpha(0)
                end
                -- Some versions have PageNumber background we want hidden
                if artFrame.BackgroundLarge then
                    artFrame.BackgroundLarge:SetAlpha(0)
                end
                if artFrame.BackgroundSmall then
                    artFrame.BackgroundSmall:SetAlpha(0)
                end
            else
                -- Hide everything including gryphons
                artFrame:SetAlpha(0)
            end
        end

        if MainMenuBar.ActionBarPageNumber then
            MainMenuBar.ActionBarPageNumber:Hide()
        end

        -- Handle gryphons/end caps (MainMenuBar.EndCaps is the container)
        if MainMenuBar.EndCaps then
            if showGryphons then
                MainMenuBar.EndCaps:Show()
                MainMenuBar.EndCaps:SetAlpha(1)
                -- Also show individual caps if they exist as children
                if MainMenuBar.EndCaps.LeftEndCap then
                    MainMenuBar.EndCaps.LeftEndCap:Show()
                    MainMenuBar.EndCaps.LeftEndCap:SetAlpha(1)
                end
                if MainMenuBar.EndCaps.RightEndCap then
                    MainMenuBar.EndCaps.RightEndCap:Show()
                    MainMenuBar.EndCaps.RightEndCap:SetAlpha(1)
                end
            else
                MainMenuBar.EndCaps:Hide()
                MainMenuBar.EndCaps:SetAlpha(0)
            end
        end
    end

    -- Also handle the standalone gryphon frames if they exist (older UI versions)
    if MainMenuBarLeftEndCap then
        if showGryphons then
            MainMenuBarLeftEndCap:Show()
            MainMenuBarLeftEndCap:SetAlpha(1)
            MainMenuBarLeftEndCap:EnableMouse(false)
        else
            MainMenuBarLeftEndCap:Hide()
            MainMenuBarLeftEndCap:SetAlpha(0)
        end
    end

    if MainMenuBarRightEndCap then
        if showGryphons then
            MainMenuBarRightEndCap:Show()
            MainMenuBarRightEndCap:SetAlpha(1)
            MainMenuBarRightEndCap:EnableMouse(false)
        else
            MainMenuBarRightEndCap:Hide()
            MainMenuBarRightEndCap:SetAlpha(0)
        end
    end

    -- NOTE: We do NOT hide micro menu or bags anymore!
    -- The user wants these visible
end

-- Combat handlers
function ActionBars:OnCombatStart()
    self.inCombat = true
    self:UpdateFadeState()
end

function ActionBars:OnCombatEnd()
    self.inCombat = false
    self:StyleBlizzardBars()
    self:ApplyButtonSettings()
    self:UpdateFadeState()
end

-- Apply theme border colors to all action bar buttons
function ActionBars:ApplyThemeBorder()
    if InCombatLockdown() then return end

    local tr, tg, tb = GetThemeColor()

    -- Update all styled buttons with visible theme color
    for button, _ in pairs(self.styledButtons) do
        if button and button.jugoUIBorder then
            button.jugoUIBorder:SetBackdropBorderColor(tr, tg, tb, 0.8)
        end
    end

    -- Also update the main bar border frame if it exists
    if self.borderFrame then
        self.borderFrame:SetBackdropBorderColor(tr, tg, tb, 1)
    end
end
