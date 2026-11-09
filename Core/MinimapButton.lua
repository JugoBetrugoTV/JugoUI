-- JugoUI Minimap Button
-- Proper round minimap button that orbits the minimap

local ADDON_NAME, JugoUI = ...

local MinimapButton = {}
JugoUI.MinimapButton = MinimapButton

-- Constants
local BUTTON_SIZE = 31
local ICON_SIZE = 20
local MINIMAP_RADIUS = 80

function MinimapButton:Initialize()
    if self.initialized then return end
    self.initialized = true

    -- Wait for database
    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end

    -- Create minimap button settings
    if not JugoUI.db.profile.minimapButton then
        JugoUI.db.profile.minimapButton = {
            hide = false,
            minimapPos = 220, -- Angle in degrees (220 = bottom-left area)
        }
    end
    self.db = JugoUI.db.profile.minimapButton

    -- Create the button
    self:CreateButton()
end

-- Calculate position around minimap
function MinimapButton:UpdatePosition()
    if not self.button then return end

    local angle = math.rad(self.db.minimapPos or 220)
    local x = math.cos(angle) * MINIMAP_RADIUS
    local y = math.sin(angle) * MINIMAP_RADIUS

    self.button:ClearAllPoints()
    self.button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function MinimapButton:CreateButton()
    -- Create button frame attached to Minimap
    local button = CreateFrame("Button", "JugoUI_MinimapButton", Minimap)
    button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:SetMovable(true)
    button:EnableMouse(true)
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture([[Interface\Minimap\UI-Minimap-ZoomButton-Highlight]])

    -- Round mask/overlay for the button background
    local overlay = button:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture([[Interface\Minimap\MiniMap-TrackingBorder]])
    overlay:SetPoint("TOPLEFT", 0, 0)
    button.overlay = overlay

    -- Background circle
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(ICON_SIZE + 4, ICON_SIZE + 4)
    bg:SetPoint("CENTER", -1, 1)
    bg:SetColorTexture(0.1, 0.1, 0.15, 1)
    button.bg = bg

    -- Main icon - uses player-configured icon from settings
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ICON_SIZE, ICON_SIZE)
    icon:SetPoint("CENTER", -1, 1)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    button.icon = icon

    -- Load icon from settings
    local function UpdateIcon()
        local iconID = MinimapButton.db and MinimapButton.db.icon
        if iconID and iconID > 0 then
            icon:SetTexture(iconID)
        else
            -- Try custom texture from addon folder, no fallback default
            local customTex = [[Interface\AddOns\JugoUI\Textures\MinimapIcon]]
            icon:SetTexture(customTex)
        end
    end

    C_Timer.After(0.1, UpdateIcon)
    MinimapButton.UpdateIcon = UpdateIcon

    -- Click handlers
    button:SetScript("OnClick", function(self, btn)
        if btn == "LeftButton" then
            if JugoUI.Config and JugoUI.Config.Toggle then
                JugoUI.Config:Toggle()
            end
        elseif btn == "RightButton" then
            -- Could add quick options menu here
            if JugoUI.Config and JugoUI.Config.Toggle then
                JugoUI.Config:Toggle()
            end
        end
    end)

    -- Tooltip
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine("|cff00ff00JugoUI|r")
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(JugoUI.T("|cffeda55fLeft-Click:|r Open Settings"), 1, 1, 1)
        GameTooltip:AddLine(JugoUI.T("|cffeda55fDrag:|r Move Button"), 1, 1, 1)
        GameTooltip:Show()
    end)

    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Dragging around minimap
    button:SetScript("OnDragStart", function(self)
        self.isDragging = true
        self:LockHighlight()
        self:SetScript("OnUpdate", function(self)
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            px, py = px / scale, py / scale

            -- Calculate angle from minimap center to cursor
            local angle = math.atan2(py - my, px - mx)
            local angleDeg = math.deg(angle)

            -- Store the angle
            MinimapButton.db.minimapPos = angleDeg

            -- Position the button
            local x = math.cos(angle) * MINIMAP_RADIUS
            local y = math.sin(angle) * MINIMAP_RADIUS

            self:ClearAllPoints()
            self:SetPoint("CENTER", Minimap, "CENTER", x, y)
        end)
    end)

    button:SetScript("OnDragStop", function(self)
        self.isDragging = false
        self:SetScript("OnUpdate", nil)
        self:UnlockHighlight()
    end)

    -- Store reference
    self.button = button

    -- Position the button
    self:UpdatePosition()

    -- Show/hide based on settings. The options panel writes "show", this module
    -- historically stored "hide" -- honour both so the choice survives a reload
    -- (previously the button always came back visible).
    local visible = true
    if self.db.show ~= nil then
        visible = self.db.show and true or false
    elseif self.db.hide then
        visible = false
    end
    if visible then button:Show() else button:Hide() end
end

function MinimapButton:Show()
    if self.button then
        self.button:Show()
        self.db.hide = false
        self.db.show = true
    end
end

function MinimapButton:Hide()
    if self.button then
        self.button:Hide()
        self.db.hide = true
        self.db.show = false
    end
end

function MinimapButton:Toggle()
    if self.button and self.button:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

-- Initialize on PLAYER_LOGIN
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        MinimapButton:Initialize()
    end)
end)

-- ---------------------------------------------------------------------------
-- Addon Compartment (the addon menu next to the minimap, Retail): the TOC names these globals.
-- Left click opens the settings, right click toggles "Unlock All".
-- ---------------------------------------------------------------------------
function _G.JugoUI_OnAddonCompartmentClick(_, buttonName)
    local Config = JugoUI.Config
    if not Config then return end
    if buttonName == "RightButton" and Config.UnlockAll and Config.LockAll then
        if JugoUI.allUnlocked then Config:LockAll() else Config:UnlockAll() end
        JugoUI.allUnlocked = not JugoUI.allUnlocked
    elseif Config.Toggle then
        Config:Toggle()
    end
end

function _G.JugoUI_OnAddonCompartmentEnter(_, menuButtonFrame)
    if not (GameTooltip and menuButtonFrame) then return end
    GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_LEFT")
    GameTooltip:AddLine("|cff00ff00JugoUI|r  v" .. tostring(JugoUI.VERSION or "?"))
    GameTooltip:AddLine(JugoUI.T and JugoUI.T("Linksklick: Einstellungen") or "Left click: settings", 1, 1, 1)
    GameTooltip:AddLine(JugoUI.T and JugoUI.T("Rechtsklick: Alle entsperren / sperren") or "Right click: unlock / lock all", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

function _G.JugoUI_OnAddonCompartmentLeave()
    if GameTooltip then GameTooltip:Hide() end
end
