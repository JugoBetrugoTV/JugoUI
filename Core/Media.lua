-- JugoUI Media
-- LibSharedMedia registration and media management

local ADDON_NAME, JugoUI = ...

local LSM = LibStub("LibSharedMedia-3.0")

local Media = JugoUI.Core:CreateModule("Media")
JugoUI.MediaManager = Media

-- Register module immediately
JugoUI.Core:RegisterModule("Media", Media)

-- Media types
local BACKGROUND = LSM.MediaType.BACKGROUND
local BORDER = LSM.MediaType.BORDER
local FONT = LSM.MediaType.FONT
local STATUSBAR = LSM.MediaType.STATUSBAR
local SOUND = LSM.MediaType.SOUND

-- Initialize media module
function Media:OnInitialize()
    -- Register our custom media
    self:RegisterMedia()
end

function Media:OnEnable()
    self.enabled = true
end

function Media:OnDisable()
    self.enabled = false
end

-- Register custom media with LibSharedMedia
function Media:RegisterMedia()
    local path = JugoUI.Media.path

    -- Register statusbar textures
    LSM:Register(STATUSBAR, "JugoUI Default", path .. "Textures\\statusbar")
    LSM:Register(STATUSBAR, "JugoUI Flat", path .. "Textures\\statusbar_flat")
    LSM:Register(STATUSBAR, "JugoUI Gradient", path .. "Textures\\statusbar_gradient")
    LSM:Register(STATUSBAR, "JugoUI Striped", path .. "Textures\\statusbar_striped")
    LSM:Register(STATUSBAR, "JugoUI Gloss", path .. "Textures\\statusbar_gloss")
    LSM:Register(STATUSBAR, "JugoUI Minimalist", path .. "Textures\\statusbar_minimalist")

    -- Register backgrounds
    LSM:Register(BACKGROUND, "JugoUI Solid", path .. "Textures\\solid")
    LSM:Register(BACKGROUND, "JugoUI Dark", path .. "Textures\\background_dark")
    LSM:Register(BACKGROUND, "JugoUI Panel", path .. "Textures\\background_panel")

    -- Register borders
    LSM:Register(BORDER, "JugoUI Border", path .. "Textures\\border")
    LSM:Register(BORDER, "JugoUI Border Thick", path .. "Textures\\border_thick")
    LSM:Register(BORDER, "JugoUI Glow", path .. "Textures\\glow")

    -- Register fonts
    LSM:Register(FONT, "JugoUI Default", path .. "Fonts\\default.ttf")
    LSM:Register(FONT, "JugoUI Bold", path .. "Fonts\\bold.ttf")
    LSM:Register(FONT, "JugoUI Light", path .. "Fonts\\light.ttf")

    -- Also register some built-in fonts under our namespace
    LSM:Register(FONT, "JugoUI Friz", "Fonts\\FRIZQT__.TTF")
    LSM:Register(FONT, "JugoUI Arial", "Fonts\\ARIALN.TTF")
    LSM:Register(FONT, "JugoUI Morpheus", "Fonts\\MORPHEUS.TTF")

    -- Register sounds
    LSM:Register(SOUND, "JugoUI Warning", path .. "Sounds\\warning.ogg")
    LSM:Register(SOUND, "JugoUI Notification", path .. "Sounds\\notification.ogg")

    JugoUI.Util.Debug("Custom media registered with LibSharedMedia")
end

-- Get a texture from LibSharedMedia
function Media:GetTexture(name)
    return LSM:Fetch(STATUSBAR, name) or JugoUI.Media.textures.statusbar
end

-- Get a font from LibSharedMedia
function Media:GetFont(name)
    return LSM:Fetch(FONT, name) or JugoUI.Media.fonts.normal
end

-- Get a background from LibSharedMedia
function Media:GetBackground(name)
    return LSM:Fetch(BACKGROUND, name) or JugoUI.Media.textures.blank
end

-- Get a border from LibSharedMedia
function Media:GetBorder(name)
    return LSM:Fetch(BORDER, name) or JugoUI.Media.textures.blank
end

-- Get a sound from LibSharedMedia
function Media:GetSound(name)
    return LSM:Fetch(SOUND, name)
end

-- Get list of available media of a type
function Media:GetList(mediaType)
    return LSM:List(mediaType)
end

-- Get statusbar texture list
function Media:GetStatusbarList()
    return self:GetList(STATUSBAR)
end

-- Get font list
function Media:GetFontList()
    return self:GetList(FONT)
end

-- Get background list
function Media:GetBackgroundList()
    return self:GetList(BACKGROUND)
end

-- Get border list
function Media:GetBorderList()
    return self:GetList(BORDER)
end

-- Apply font to a font string
function Media:ApplyFont(fontString, font, size, style)
    font = self:GetFont(font)
    size = size or 12
    style = style or ""

    fontString:SetFont(font, size, style)
    fontString:SetShadowOffset(1, -1)
    fontString:SetShadowColor(0, 0, 0, 0.8)
end

-- Apply texture to a texture object
function Media:ApplyTexture(texture, name)
    texture:SetTexture(self:GetTexture(name))
end

-- Apply statusbar texture
function Media:ApplyStatusBar(statusbar, name)
    local texture = self:GetTexture(name)
    statusbar:SetStatusBarTexture(texture)

    if statusbar.bg then
        statusbar.bg:SetTexture(texture)
    end
end

-- Get hex color from class
function Media:GetClassColorHex(class)
    local r, g, b = JugoUI.Util.GetClassColor(class)
    return JugoUI.Util.RGBToHex(r, g, b)
end

-- Create gradient texture (version-safe for Retail and Classic)
function Media:CreateGradient(frame, orientation, r1, g1, b1, a1, r2, g2, b2, a2)
    local gradient = frame:CreateTexture(nil, "BACKGROUND")
    gradient:SetAllPoints(frame)
    gradient:SetTexture(JugoUI.Media.textures.blank)

    -- Use pcall to safely call the appropriate API
    local success = pcall(function()
        if CreateColor and gradient.SetGradient then
            -- Modern Retail API (10.0+)
            if orientation == "HORIZONTAL" then
                gradient:SetGradient("HORIZONTAL", CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2))
            else
                gradient:SetGradient("VERTICAL", CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2))
            end
        end
    end)

    -- Fallback: try old API if modern fails
    if not success and gradient.SetGradientAlpha then
        pcall(function()
            gradient:SetGradientAlpha(orientation or "VERTICAL", r1, g1, b1, a1, r2, g2, b2, a2)
        end)
    end

    return gradient
end

-- Play a sound
function Media:PlaySound(name)
    local sound = self:GetSound(name)
    if sound then
        PlaySoundFile(sound, "Master")
    end
end
