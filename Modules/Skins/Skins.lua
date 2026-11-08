-- JugoUI Skins
-- Owns the UI theme: the theme colour in the profile, the presets, the "apply the
-- theme everywhere" broadcast and the (optional) colouring of Blizzard frames.
-- The theme API works even while the module is switched off; only the Blizzard
-- frame skinning follows the module state.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local Skins = JugoUI.Core:CreateModule("Skins", true)
JugoUI.Skins = Skins

Skins.defaults = {
    skinBlizzard = true,
    customFrame = false,    -- read by the Config window itself
}

local DEFAULT_THEME = { r = 0, g = 0.6, b = 0.3, a = 0.8 }
local BORDER_ALPHA = 0.8
local WHITE = "Interface\\Buttons\\WHITE8X8"

-- ---- presets -------------------------------------------------------------------------------
Skins.presets = {
    -- standard colours
    { name = "Emerald", r = 0, g = 0.8, b = 0.4, category = "standard" },
    { name = "Ocean Blue", r = 0.2, g = 0.5, b = 0.9, category = "standard" },
    { name = "Royal Purple", r = 0.6, g = 0.2, b = 0.8, category = "standard" },
    { name = "Crimson", r = 0.85, g = 0.15, b = 0.2, category = "standard" },
    { name = "Sunset Orange", r = 0.95, g = 0.5, b = 0.1, category = "standard" },
    { name = "Golden", r = 0.9, g = 0.75, b = 0.2, category = "standard" },
    { name = "Cyan", r = 0.1, g = 0.8, b = 0.8, category = "standard" },
    { name = "Silver", r = 0.7, g = 0.7, b = 0.75, category = "standard" },
    { name = "Rose", r = 0.9, g = 0.4, b = 0.55, category = "standard" },
    { name = "Teal", r = 0.15, g = 0.6, b = 0.55, category = "standard" },

    -- class colours
    { name = "Death Knight", r = 0.77, g = 0.12, b = 0.23, category = "class" },
    { name = "Demon Hunter", r = 0.64, g = 0.19, b = 0.79, category = "class" },
    { name = "Druid", r = 1.0, g = 0.49, b = 0.04, category = "class" },
    { name = "Evoker", r = 0.2, g = 0.58, b = 0.5, category = "class" },
    { name = "Hunter", r = 0.67, g = 0.83, b = 0.45, category = "class" },
    { name = "Mage", r = 0.25, g = 0.78, b = 0.92, category = "class" },
    { name = "Monk", r = 0.0, g = 1.0, b = 0.59, category = "class" },
    { name = "Paladin", r = 0.96, g = 0.55, b = 0.73, category = "class" },
    { name = "Priest", r = 1.0, g = 1.0, b = 1.0, category = "class" },
    { name = "Rogue", r = 1.0, g = 0.96, b = 0.41, category = "class" },
    { name = "Shaman", r = 0.0, g = 0.44, b = 0.87, category = "class" },
    { name = "Warlock", r = 0.53, g = 0.53, b = 0.93, category = "class" },
    { name = "Warrior", r = 0.78, g = 0.61, b = 0.43, category = "class" },

    -- factions
    { name = "Alliance", r = 0.2, g = 0.4, b = 0.8, category = "faction" },
    { name = "Horde", r = 0.8, g = 0.2, b = 0.2, category = "faction" },
    { name = "Neutral", r = 0.9, g = 0.7, b = 0.0, category = "faction" },

    -- expansions
    { name = "Shadowlands", r = 0.4, g = 0.5, b = 0.7, category = "expansion" },
    { name = "Dragonflight", r = 0.3, g = 0.7, b = 0.5, category = "expansion" },
    { name = "War Within", r = 0.6, g = 0.4, b = 0.2, category = "expansion" },
    { name = "Fel Green", r = 0.4, g = 0.9, b = 0.2, category = "expansion" },
    { name = "Void Purple", r = 0.5, g = 0.2, b = 0.6, category = "expansion" },
    { name = "Light Gold", r = 1.0, g = 0.85, b = 0.5, category = "expansion" },
}

-- ---- colour helpers ------------------------------------------------------------------------------
local function ToByte(v)
    v = math.floor((v or 0) * 255 + 0.5)
    if v < 0 then return 0 end
    if v > 255 then return 255 end
    return v
end

local function Hex(r, g, b)
    return ("%02x%02x%02x"):format(ToByte(r), ToByte(g), ToByte(b))
end

function Skins:RGBToHex(r, g, b)
    return Hex(r, g, b)
end

function Skins:ColorText(text, r, g, b)
    if r == nil then r, g, b = self:GetThemeColor() end
    return ("|cff%s%s|r"):format(Hex(r, g, b), text)
end

function Skins:ThemeText(text)
    return self:ColorText(text, self:GetThemeColor())
end

-- ---- theme colour ----------------------------------------------------------------------------------
function Skins:GetThemeColor()
    local t = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.theme
    if t then
        return t.r or DEFAULT_THEME.r, t.g or DEFAULT_THEME.g, t.b or DEFAULT_THEME.b, t.a or DEFAULT_THEME.a
    end
    return DEFAULT_THEME.r, DEFAULT_THEME.g, DEFAULT_THEME.b, DEFAULT_THEME.a
end

function Skins:SetThemeColor(r, g, b, a)
    local profile = JugoUI.db and JugoUI.db.profile
    if not profile then return end
    if type(profile.theme) ~= "table" then profile.theme = {} end
    local t = profile.theme
    t.r, t.g, t.b, t.a = r, g, b, a or DEFAULT_THEME.a
    self:ApplyTheme()
end

function Skins:GetPresetsByCategory(category)
    local result = {}
    for _, preset in ipairs(self.presets) do
        if preset.category == category then result[#result + 1] = preset end
    end
    return result
end

function Skins:ApplyPreset(presetName)
    for _, preset in ipairs(self.presets) do
        if preset.name == presetName then
            self:SetThemeColor(preset.r, preset.g, preset.b, DEFAULT_THEME.a)
            return true
        end
    end
    return false
end

function Skins:ApplyClassColor()
    local _, class = UnitClass("player")
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then self:SetThemeColor(c.r, c.g, c.b, DEFAULT_THEME.a) end
end

function Skins:ApplyFactionColor()
    local faction = UnitFactionGroup("player")
    if faction == "Alliance" then
        self:SetThemeColor(0.2, 0.4, 0.8, DEFAULT_THEME.a)
    elseif faction == "Horde" then
        self:SetThemeColor(0.8, 0.2, 0.2, DEFAULT_THEME.a)
    else
        self:SetThemeColor(0.9, 0.7, 0.0, DEFAULT_THEME.a)
    end
end

-- ---- theme broadcast ---------------------------------------------------------------------------------
-- Modules that draw with the theme colour and the method that repaints them.
local CONSUMERS = {
    { "UnitFrames", "ApplySettings" },
    { "Minimap", "ApplySettings" },
    { "Bags", "ApplySettings" },
    { "Nameplates", "ApplySettings" },
    { "Chat", "ApplyThemeBorder" },
    { "Tooltip", "ApplySettings" },
    { "PlayerBuffs", "ApplySettings" },
    { "Buffs", "ApplySettings" },
    { "CastBar", "ApplySettings" },
    { "ActionBars", "ApplyThemeBorder" },
    { "XPBar", "ApplySettings" },
}

-- One failing module must not stop the others from repainting.
local function SafeCall(label, fn)
    local ok = xpcall(fn, function(err)
        local handler = geterrorhandler()
        if handler then return handler(("Skins: %s failed: %s"):format(label, tostring(err))) end
        return err
    end)
    return ok
end

-- The settings window: border, category buttons, header ornaments.
function Skins:ApplyToConfig(r, g, b)
    local config = JugoUI.Config
    local frame = config and config.frame
    if not frame then return end

    if frame.SetBackdropBorderColor then frame:SetBackdropBorderColor(r, g, b, 1) end

    if config.categoryButtons then
        for id, btn in pairs(config.categoryButtons) do
            if btn.highlight then btn.highlight:SetColorTexture(r, g, b, 1) end
            if id == config.currentCategory then
                if btn.bg then btn.bg:SetColorTexture(r * 0.15, g * 0.15, b * 0.15, 0.8) end
                if btn.highlight then btn.highlight:SetAlpha(1) end
                if btn.text then btn.text:SetTextColor(r, g, b) end
            end
        end
    end

    local he = config.headerElements
    if not he then return end
    -- a lighter tint of the theme colour (channel * 200 + 55, as 0..255 bytes)
    local lite = Hex((r * 200 + 55) / 255, (g * 200 + 55) / 255, (b * 200 + 55) / 255)

    if he.glowLine then he.glowLine:SetColorTexture(r, g, b, 1) end
    if he.glowOuter then he.glowOuter:SetColorTexture(r, g, b, 0.15) end
    if he.glowInner then he.glowInner:SetColorTexture(r, g, b, 0.3) end
    if he.iconBg then
        he.iconBg:SetBackdropColor(r * 0.5, g * 0.5, b * 0.5, 0.9)
        he.iconBg:SetBackdropBorderColor(r, g, b, 1)
    end
    if he.iconGlow then he.iconGlow:SetColorTexture(r, g, b, 0.2) end
    if he.iconText then he.iconText:SetText(("|cff%sJ|r"):format(Hex(r, g, b))) end
    if he.title then he.title:SetText(("|cff%sJugo|r|cffffffffUI|r"):format(Hex(r, g, b))) end
    if he.versionBadge then
        he.versionBadge:SetBackdropColor(r * 0.35, g * 0.35, b * 0.35, 0.9)
        he.versionBadge:SetBackdropBorderColor(r, g, b, 0.8)
    end
    if he.versionText then he.versionText:SetText(("|cff%sv%s|r"):format(lite, JugoUI.VERSION or "1.0")) end
    if he.statusDot then he.statusDot:SetColorTexture(r * 0.5 + 0.2, g * 0.5 + 0.5, b * 0.5 + 0.1, 1) end
    if he.statusText then he.statusText:SetText(("|cff%sActive|r"):format(lite)) end
    if he.gradient1 then
        Util.SetGradient(he.gradient1, "HORIZONTAL", r * 0.4, g * 0.4, b * 0.4, 0.4, 0, 0, 0, 0)
    end
    if he.gradient2 then
        Util.SetGradient(he.gradient2, "VERTICAL", r * 0.3, g * 0.3, b * 0.3, 0.2, r * 0.6, g * 0.6, b * 0.6, 0.1)
    end
    if he.iconRing then he.iconRing:SetVertexColor(r, g, b, 0.4) end
    if he.cornerAccent then
        Util.SetGradient(he.cornerAccent, "HORIZONTAL", 0, 0, 0, 0, r * 0.3, g * 0.3, b * 0.3, 0.3)
    end
end

-- Repaint everything that uses the theme colour.
function Skins:ApplyTheme()
    local r, g, b = self:GetThemeColor()

    SafeCall("config", function() self:ApplyToConfig(r, g, b) end)

    for _, entry in ipairs(CONSUMERS) do
        local module, method = JugoUI[entry[1]], entry[2]
        if module and module[method] then
            SafeCall(entry[1], function() module[method](module) end)
        end
    end

    if self.active and self:GetSetting("skinBlizzard") ~= false then
        self:SkinBlizzardFrames()
    end
end

-- ---- Blizzard frames ----------------------------------------------------------------------------------------
-- NOTE: GameMenuFrame is intentionally NOT skinned -- the modern GameMenu is a
-- secure, callback-driven frame; touching it taints its callbacks
-- (ADDON_ACTION_FORBIDDEN: callback() on logout / continue).
local BLIZZARD_FRAMES = {
    "InterfaceOptionsFrame", "VideoOptionsFrame", "AudioOptionsFrame",
    "GossipFrame", "MerchantFrame", "QuestFrame", "MailFrame", "LootFrame",
}

-- frame -> true; kept outside the Blizzard frames so no field of theirs is written
local skinned = setmetatable({}, { __mode = "k" })

-- Colour the NineSlice border of a frame. Safe to call again after a theme change.
function Skins:SkinFrame(frame)
    local nine = frame and frame.NineSlice
    if not (nine and nine.SetBorderColor) then return false end
    local r, g, b = self:GetThemeColor()
    if pcall(nine.SetBorderColor, nine, r, g, b, BORDER_ALPHA) then
        skinned[frame] = true
        return true
    end
    return false
end

function Skins:UnskinFrame(frame)
    if not (frame and skinned[frame]) then return end
    skinned[frame] = nil
    local nine = frame.NineSlice
    if nine and nine.SetBorderColor then pcall(nine.SetBorderColor, nine, 1, 1, 1, 1) end
end

function Skins:SkinBlizzardFrames()
    local count = 0
    for _, name in ipairs(BLIZZARD_FRAMES) do
        if self:SkinFrame(_G[name]) then count = count + 1 end
    end
    return count
end

function Skins:UnskinBlizzardFrames()
    for _, name in ipairs(BLIZZARD_FRAMES) do self:UnskinFrame(_G[name]) end
end

-- ---- widget helpers (public, used by other modules and the Config) -----------------------------------------------
function Skins:CreateStyledButton(parent, text, width, height)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 120, height or 28)
    btn:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })

    local label = btn:CreateFontString(nil, "OVERLAY")
    label:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    label:SetPoint("CENTER")
    label:SetText(text or "")
    label:SetTextColor(1, 1, 1)
    btn.text = label

    local function paint(hover)
        local r, g, b = Skins:GetThemeColor()
        local k = hover and 0.3 or 0.15
        btn:SetBackdropColor(r * k, g * k, b * k, hover and 0.95 or 0.9)
        btn:SetBackdropBorderColor(r, g, b, hover and 1 or BORDER_ALPHA)
    end
    paint(false)
    btn:SetScript("OnEnter", function() paint(true) end)
    btn:SetScript("OnLeave", function() paint(false) end)
    return btn
end

function Skins:CreateThemedFrame(parent, name, template)
    local frame = CreateFrame("Frame", name, parent, template or "BackdropTemplate")
    local r, g, b = self:GetThemeColor()
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
    frame:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    frame:SetBackdropBorderColor(r, g, b, BORDER_ALPHA)
    return frame
end

function Skins:ApplyThemedBorder(frame)
    if not (frame and frame.SetBackdropBorderColor) then return end
    local r, g, b = self:GetThemeColor()
    frame:SetBackdropBorderColor(r, g, b, BORDER_ALPHA)
end

function Skins:CreateGlow(frame, size)
    if not frame then return end
    size = size or 4
    local r, g, b = self:GetThemeColor()
    local glow = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    glow:SetPoint("TOPLEFT", -size, size)
    glow:SetPoint("BOTTOMRIGHT", size, -size)
    glow:SetFrameLevel(math.max(1, frame:GetFrameLevel() - 1))
    glow:SetBackdrop({ edgeFile = WHITE, edgeSize = size })
    glow:SetBackdropBorderColor(r, g, b, 0.3)
    return glow
end

-- ---- lifecycle ------------------------------------------------------------------------------------------------------
function Skins:OnEnable()
    self.active = true
    if self:GetSetting("skinBlizzard") ~= false then self:SkinBlizzardFrames() end
    -- some frames only exist after the first loading screen
    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "OnWorld")
end

function Skins:OnDisable()
    self.active = false
    self:UnskinBlizzardFrames()
end

function Skins:OnWorld()
    if self.active and self:GetSetting("skinBlizzard") ~= false then self:SkinBlizzardFrames() end
end

function Skins:OnUpdate()
    self:ApplySettings()
end

-- Called by the config widgets: skin or unskin according to the setting.
function Skins:ApplySettings()
    if not self:Sync() then return end
    if self:GetSetting("skinBlizzard") ~= false then
        self:SkinBlizzardFrames()
    else
        self:UnskinBlizzardFrames()
    end
end
