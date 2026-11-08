-- JugoUI Skins Module
-- Handles theme, styling, and Blizzard frame skinning

local ADDON_NAME, JugoUI = ...

JugoUI.Skins = {}
local Skins = JugoUI.Skins

-- Default settings
local defaults = {
    theme = {
        r = 0,
        g = 0.6,
        b = 0.3,
        a = 0.8,
    },
    -- Basic options
    darkMode = true,
    glowEffects = true,
    smoothAnimations = true,
    skinBlizzard = true,
    fontScale = 100,
    -- Advanced options
    borderStyle = "thin",       -- thin, thick, glow, none
    textureStyle = "flat",      -- flat, gradient, glossy, matte
    healthBarStyle = "smooth",  -- smooth, segmented, classic, rounded
    shadowIntensity = 50,
    animationSpeed = 100,
    roundedCorners = false,
    buttonHoverGlow = true,
    panelShadows = true,
}

-- Theme presets organized by category
Skins.presets = {
    -- Standard Colors
    {name = "Emerald", r = 0, g = 0.8, b = 0.4, category = "standard"},
    {name = "Ocean Blue", r = 0.2, g = 0.5, b = 0.9, category = "standard"},
    {name = "Royal Purple", r = 0.6, g = 0.2, b = 0.8, category = "standard"},
    {name = "Crimson", r = 0.85, g = 0.15, b = 0.2, category = "standard"},
    {name = "Sunset Orange", r = 0.95, g = 0.5, b = 0.1, category = "standard"},
    {name = "Golden", r = 0.9, g = 0.75, b = 0.2, category = "standard"},
    {name = "Cyan", r = 0.1, g = 0.8, b = 0.8, category = "standard"},
    {name = "Silver", r = 0.7, g = 0.7, b = 0.75, category = "standard"},
    {name = "Rose", r = 0.9, g = 0.4, b = 0.55, category = "standard"},
    {name = "Teal", r = 0.15, g = 0.6, b = 0.55, category = "standard"},

    -- Class Colors
    {name = "Death Knight", r = 0.77, g = 0.12, b = 0.23, category = "class"},
    {name = "Demon Hunter", r = 0.64, g = 0.19, b = 0.79, category = "class"},
    {name = "Druid", r = 1.0, g = 0.49, b = 0.04, category = "class"},
    {name = "Evoker", r = 0.2, g = 0.58, b = 0.5, category = "class"},
    {name = "Hunter", r = 0.67, g = 0.83, b = 0.45, category = "class"},
    {name = "Mage", r = 0.25, g = 0.78, b = 0.92, category = "class"},
    {name = "Monk", r = 0.0, g = 1.0, b = 0.59, category = "class"},
    {name = "Paladin", r = 0.96, g = 0.55, b = 0.73, category = "class"},
    {name = "Priest", r = 1.0, g = 1.0, b = 1.0, category = "class"},
    {name = "Rogue", r = 1.0, g = 0.96, b = 0.41, category = "class"},
    {name = "Shaman", r = 0.0, g = 0.44, b = 0.87, category = "class"},
    {name = "Warlock", r = 0.53, g = 0.53, b = 0.93, category = "class"},
    {name = "Warrior", r = 0.78, g = 0.61, b = 0.43, category = "class"},

    -- Faction Colors
    {name = "Alliance", r = 0.2, g = 0.4, b = 0.8, category = "faction"},
    {name = "Horde", r = 0.8, g = 0.2, b = 0.2, category = "faction"},
    {name = "Neutral", r = 0.9, g = 0.7, b = 0.0, category = "faction"},

    -- Expansion Themes
    {name = "Shadowlands", r = 0.4, g = 0.5, b = 0.7, category = "expansion"},
    {name = "Dragonflight", r = 0.3, g = 0.7, b = 0.5, category = "expansion"},
    {name = "War Within", r = 0.6, g = 0.4, b = 0.2, category = "expansion"},
    {name = "Fel Green", r = 0.4, g = 0.9, b = 0.2, category = "expansion"},
    {name = "Void Purple", r = 0.5, g = 0.2, b = 0.6, category = "expansion"},
    {name = "Light Gold", r = 1.0, g = 0.85, b = 0.5, category = "expansion"},
}

-- Background styles
Skins.backgroundStyles = {
    {name = "Dark", bgColor = {0.03, 0.03, 0.05, 0.95}},
    {name = "Darker", bgColor = {0.01, 0.01, 0.02, 0.98}},
    {name = "Charcoal", bgColor = {0.08, 0.08, 0.1, 0.92}},
    {name = "Midnight", bgColor = {0.02, 0.02, 0.06, 0.95}},
    {name = "Transparent", bgColor = {0.0, 0.0, 0.0, 0.7}},
}

-- Get current theme color
function Skins:GetThemeColor()
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.theme then
        local t = JugoUI.db.profile.theme
        return t.r or 0, t.g or 0.6, t.b or 0.3, t.a or 0.8
    end
    return 0, 0.6, 0.3, 0.8
end

-- Set theme color
function Skins:SetThemeColor(r, g, b, a)
    if not JugoUI.db or not JugoUI.db.profile then return end

    JugoUI.db.profile.theme = JugoUI.db.profile.theme or {}
    JugoUI.db.profile.theme.r = r
    JugoUI.db.profile.theme.g = g
    JugoUI.db.profile.theme.b = b
    JugoUI.db.profile.theme.a = a or 0.8

    self:ApplyTheme()
end

-- Get presets by category
function Skins:GetPresetsByCategory(category)
    local result = {}
    for _, preset in ipairs(self.presets) do
        if preset.category == category then
            table.insert(result, preset)
        end
    end
    return result
end

-- Apply preset by name
function Skins:ApplyPreset(presetName)
    for _, preset in ipairs(self.presets) do
        if preset.name == presetName then
            self:SetThemeColor(preset.r, preset.g, preset.b, 0.8)
            return true
        end
    end
    return false
end

-- Apply class color theme
function Skins:ApplyClassColor()
    local _, class = UnitClass("player")
    if class and RAID_CLASS_COLORS[class] then
        local c = RAID_CLASS_COLORS[class]
        self:SetThemeColor(c.r, c.g, c.b, 0.8)
    end
end

-- Apply faction color theme
function Skins:ApplyFactionColor()
    local faction = UnitFactionGroup("player")
    if faction == "Alliance" then
        self:SetThemeColor(0.2, 0.4, 0.8, 0.8)
    elseif faction == "Horde" then
        self:SetThemeColor(0.8, 0.2, 0.2, 0.8)
    else
        self:SetThemeColor(0.9, 0.7, 0.0, 0.8)
    end
end

-- Apply theme to all modules
function Skins:ApplyTheme(silent)
    local r, g, b, a = self:GetThemeColor()

    -- Apply to Config frame (settings window)
    if JugoUI.Config and JugoUI.Config.frame then
        local frame = JugoUI.Config.frame

        if frame.SetBackdropBorderColor then
            frame:SetBackdropBorderColor(r, g, b, 1)
        end

        -- Update category buttons
        if JugoUI.Config.categoryButtons then
            for id, btn in pairs(JugoUI.Config.categoryButtons) do
                if btn.highlight then
                    btn.highlight:SetColorTexture(r, g, b, 1)
                end
                if id == JugoUI.Config.currentCategory then
                    btn.bg:SetColorTexture(r * 0.15, g * 0.15, b * 0.15, 0.8)
                    btn.highlight:SetAlpha(1)
                    if btn.text then
                        btn.text:SetTextColor(r, g, b)
                    end
                end
            end
        end

        -- Update header elements
        if JugoUI.Config.headerElements then
            local he = JugoUI.Config.headerElements

            if he.glowLine then he.glowLine:SetColorTexture(r, g, b, 1) end
            if he.glowOuter then he.glowOuter:SetColorTexture(r, g, b, 0.15) end
            if he.glowInner then he.glowInner:SetColorTexture(r, g, b, 0.3) end

            if he.iconBg then
                he.iconBg:SetBackdropColor(r * 0.5, g * 0.5, b * 0.5, 0.9)
                he.iconBg:SetBackdropBorderColor(r, g, b, 1)
            end
            if he.iconGlow then he.iconGlow:SetColorTexture(r, g, b, 0.2) end
            if he.iconText then
                he.iconText:SetText(string.format("|cff%02x%02x%02xJ|r", r * 255, g * 255, b * 255))
            end
            if he.title then
                he.title:SetText(string.format("|cff%02x%02x%02xJugo|r|cffffffffUI|r", r * 255, g * 255, b * 255))
            end
            if he.versionBadge then
                he.versionBadge:SetBackdropColor(r * 0.35, g * 0.35, b * 0.35, 0.9)
                he.versionBadge:SetBackdropBorderColor(r, g, b, 0.8)
            end
            if he.versionText then
                he.versionText:SetText(string.format("|cff%02x%02x%02xv%s|r", r * 200 + 55, g * 200 + 55, b * 200 + 55, JugoUI.VERSION or "1.0"))
            end
            if he.statusDot then
                he.statusDot:SetColorTexture(r * 0.5 + 0.2, g * 0.5 + 0.5, b * 0.5 + 0.1, 1)
            end
            if he.statusText then
                he.statusText:SetText(string.format("|cff%02x%02x%02xActive|r", r * 200 + 55, g * 200 + 55, b * 200 + 55))
            end
            if he.gradient1 and JugoUI.Util and JugoUI.Util.SetGradient then
                JugoUI.Util.SetGradient(he.gradient1, "HORIZONTAL", r * 0.4, g * 0.4, b * 0.4, 0.4, 0, 0, 0, 0)
            end
            if he.gradient2 and JugoUI.Util and JugoUI.Util.SetGradient then
                JugoUI.Util.SetGradient(he.gradient2, "VERTICAL", r * 0.3, g * 0.3, b * 0.3, 0.2, r * 0.6, g * 0.6, b * 0.6, 0.1)
            end
            if he.iconRing then he.iconRing:SetVertexColor(r, g, b, 0.4) end
            if he.cornerAccent and JugoUI.Util and JugoUI.Util.SetGradient then
                JugoUI.Util.SetGradient(he.cornerAccent, "HORIZONTAL", 0, 0, 0, 0, r * 0.3, g * 0.3, b * 0.3, 0.3)
            end

            -- Update search box if exists
            if he.searchBox and he.searchBox.SetBackdropBorderColor then
                -- Only update if focused
            end
        end
    end

    -- Apply to all modules
    if JugoUI.UnitFrames and JugoUI.UnitFrames.ApplySettings then
        JugoUI.UnitFrames:ApplySettings()
    end
    if JugoUI.Minimap and JugoUI.Minimap.ApplySettings then
        JugoUI.Minimap:ApplySettings()
    end
    if JugoUI.Bags and JugoUI.Bags.ApplySettings then
        JugoUI.Bags:ApplySettings()
    end
    if JugoUI.Nameplates and JugoUI.Nameplates.ApplySettings then
        JugoUI.Nameplates:ApplySettings()
    end
    if JugoUI.Chat and JugoUI.Chat.ApplyThemeBorder then
        JugoUI.Chat:ApplyThemeBorder()
    end
    if JugoUI.Tooltip and JugoUI.Tooltip.ApplySettings then
        JugoUI.Tooltip:ApplySettings()
    end
    if JugoUI.PartyRaid and JugoUI.PartyRaid.ApplySettings then
        JugoUI.PartyRaid:ApplySettings()
    end
    if JugoUI.PlayerBuffs and JugoUI.PlayerBuffs.ApplySettings then
        JugoUI.PlayerBuffs:ApplySettings()
    end
    if JugoUI.FloatingCombatText and JugoUI.FloatingCombatText.ApplySettings then
        JugoUI.FloatingCombatText:ApplySettings()
    end
    if JugoUI.QoL and JugoUI.QoL.infoFrame then
        JugoUI.QoL.infoFrame:SetBackdropBorderColor(r, g, b, 0.8)
    end
    if JugoUI.CastBar and JugoUI.CastBar.ApplySettings then
        JugoUI.CastBar:ApplySettings()
    end
    if JugoUI.ActionBars and JugoUI.ActionBars.ApplyThemeBorder then
        JugoUI.ActionBars:ApplyThemeBorder()
    end
    if JugoUI.XPBar and JugoUI.XPBar.ApplySettings then
        JugoUI.XPBar:ApplySettings()
    end

    -- Skin Blizzard frames if enabled
    if self:GetSetting("skinBlizzard") then
        self:SkinBlizzardFrames()
    end
end

-- Get skin setting
function Skins:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.skins then
        return JugoUI.db.profile.skins[key]
    end
    return defaults[key]
end

-- Set skin setting
function Skins:SetSetting(key, value)
    if JugoUI.db and JugoUI.db.profile then
        JugoUI.db.profile.skins = JugoUI.db.profile.skins or {}
        JugoUI.db.profile.skins[key] = value
    end
end

-- Skin Blizzard frames with theme colors
function Skins:SkinBlizzardFrames()
    local r, g, b = self:GetThemeColor()

    -- Skin common Blizzard frames.
    -- NOTE: GameMenuFrame is intentionally NOT skinned -- the modern GameMenu is
    -- a secure, callback-driven frame; touching it taints its callbacks
    -- (ADDON_ACTION_FORBIDDEN: callback() on logout/continue).
    local framesToSkin = {
        "InterfaceOptionsFrame",
        "VideoOptionsFrame",
        "AudioOptionsFrame",
        "GossipFrame",
        "MerchantFrame",
        "QuestFrame",
        "MailFrame",
        "LootFrame",
    }

    for _, frameName in ipairs(framesToSkin) do
        local frame = _G[frameName]
        if frame then
            self:SkinFrame(frame)
        end
    end
end

-- Skin a single frame
function Skins:SkinFrame(frame)
    if not frame or frame.JugoUISkinned then return end

    local r, g, b = self:GetThemeColor()

    -- Try to add a themed border
    pcall(function()
        if frame.NineSlice then
            frame.NineSlice:SetBorderColor(r, g, b, 0.8)
        end
    end)

    frame.JugoUISkinned = true
end

-- Create a styled button
function Skins:CreateStyledButton(parent, text, width, height)
    local r, g, b = self:GetThemeColor()

    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 120, height or 28)
    btn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    btn:SetBackdropColor(r * 0.15, g * 0.15, b * 0.15, 0.9)
    btn:SetBackdropBorderColor(r, g, b, 0.8)

    local btnText = btn:CreateFontString(nil, "OVERLAY")
    btnText:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    btnText:SetPoint("CENTER")
    btnText:SetText(text or "")
    btnText:SetTextColor(1, 1, 1)
    btn.text = btnText

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(r * 0.3, g * 0.3, b * 0.3, 0.95)
        self:SetBackdropBorderColor(r, g, b, 1)
    end)

    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(r * 0.15, g * 0.15, b * 0.15, 0.9)
        self:SetBackdropBorderColor(r, g, b, 0.8)
    end)

    return btn
end

-- Create a themed frame
function Skins:CreateThemedFrame(parent, name, template)
    local frame = CreateFrame("Frame", name, parent, template or "BackdropTemplate")
    local r, g, b = self:GetThemeColor()

    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    frame:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    frame:SetBackdropBorderColor(r, g, b, 0.8)

    return frame
end

-- Apply themed border to existing frame
function Skins:ApplyThemedBorder(frame)
    if not frame or not frame.SetBackdropBorderColor then return end

    local r, g, b = self:GetThemeColor()
    frame:SetBackdropBorderColor(r, g, b, 0.8)
end

-- Create glow effect around frame
function Skins:CreateGlow(frame, size)
    if not frame then return end

    local r, g, b = self:GetThemeColor()
    size = size or 4

    local glow = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    glow:SetPoint("TOPLEFT", -size, size)
    glow:SetPoint("BOTTOMRIGHT", size, -size)
    glow:SetFrameLevel(math.max(1, frame:GetFrameLevel() - 1))
    glow:SetBackdrop({
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = size,
    })
    glow:SetBackdropBorderColor(r, g, b, 0.3)

    return glow
end

-- Hex color from RGB
function Skins:RGBToHex(r, g, b)
    return string.format("%02x%02x%02x", r * 255, g * 255, b * 255)
end

-- Get colored text
function Skins:ColorText(text, r, g, b)
    r = r or self:GetThemeColor()
    return string.format("|cff%s%s|r", self:RGBToHex(r, g, b), text)
end

-- Get theme colored text
function Skins:ThemeText(text)
    local r, g, b = self:GetThemeColor()
    return self:ColorText(text, r, g, b)
end

-- Initialize module
function Skins:Initialize()
    if JugoUI.db and JugoUI.db.profile then
        if not JugoUI.db.profile.skins then
            JugoUI.db.profile.skins = {}
        end
        -- Ensure all defaults exist
        local db = JugoUI.db.profile.skins
        for key, value in pairs(defaults) do
            if db[key] == nil then
                db[key] = value
            end
        end
    end

    -- Delay Blizzard frame skinning
    C_Timer.After(2, function()
        if self:GetSetting("skinBlizzard") then
            self:SkinBlizzardFrames()
        end
    end)
end

-- Register module
local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("Skins", Skins)
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(0.3, function()
        RegisterModule()
        Skins:Initialize()
    end)
end)
