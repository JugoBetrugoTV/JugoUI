-- JugoUI Constants
-- Central location for all addon constants and shared values

local ADDON_NAME, JugoUI = ...

-- Version info (jede Version traegt einen Namen; Details in CHANGELOG.md)
JugoUI.VERSION = "1.6.1"
JugoUI.VERSION_NAME = "Forever Fix"
JugoUI.ADDON_NAME = ADDON_NAME
JugoUI.WOW_VERSION = select(4, GetBuildInfo())
JugoUI.IS_RETAIL = JugoUI.WOW_VERSION >= 110000
JugoUI.IS_TWW = JugoUI.WOW_VERSION >= 110000 and JugoUI.WOW_VERSION < 120000
JugoUI.IS_MIDNIGHT = JugoUI.WOW_VERSION >= 120000

-- ===========================================================================
-- Client flavor detection (cross-compat: Retail / Classic Era / TBC / MoP ...)
-- WOW_PROJECT_ID is defined on every client; the *_PROJECT_* constants too.
-- ===========================================================================
local PID = rawget(_G, "WOW_PROJECT_ID")
JugoUI.PROJECT_ID = PID
JugoUI.IS_MAINLINE = (PID == nil) or (PID == rawget(_G, "WOW_PROJECT_MAINLINE"))
JugoUI.IS_CLASSIC_ERA = (PID ~= nil) and (PID == rawget(_G, "WOW_PROJECT_CLASSIC"))
JugoUI.IS_TBC = (PID ~= nil) and (PID == rawget(_G, "WOW_PROJECT_BURNING_CRUSADE_CLASSIC"))
JugoUI.IS_WRATH = (PID ~= nil) and (PID == rawget(_G, "WOW_PROJECT_WRATH_CLASSIC"))
JugoUI.IS_CATA = (PID ~= nil) and (PID == rawget(_G, "WOW_PROJECT_CATACLYSM_CLASSIC"))
JugoUI.IS_MISTS = (PID ~= nil) and (PID == rawget(_G, "WOW_PROJECT_MISTS_CLASSIC"))
-- World of Warcraft: Forever (Classic+, patch 1.60+, TOC suffix "_Forever" (alias "_Camelot")):
-- Vanilla content on the modern client. Its WOW_PROJECT_ID constant is not
-- documented yet and it may or may not reuse WOW_PROJECT_CLASSIC, so identify
-- it by version instead -- any 1.x client at 1.60 or newer is Forever
-- (Classic Era stopped at 1.15.x = 11509). That keeps the Vanilla code paths
-- working whichever project id the client reports.
JugoUI.IS_FOREVER = (not JugoUI.IS_MAINLINE)
    and JugoUI.WOW_VERSION >= 16000 and JugoUI.WOW_VERSION < 20000
-- Vanilla-line clients (Classic Era + Forever): no specs, no arena, no Edit Mode.
JugoUI.IS_VANILLA_LINE = JugoUI.IS_CLASSIC_ERA or JugoUI.IS_FOREVER
-- Anything that isn't modern retail (used to gate retail-only features/APIs).
JugoUI.IS_CLASSIC = not JugoUI.IS_MAINLINE
-- Arena exists from TBC (2.0) onward; the Vanilla line has none.
JugoUI.HAS_ARENA = JugoUI.IS_MAINLINE or JugoUI.IS_TBC or JugoUI.IS_WRATH
    or JugoUI.IS_CATA or JugoUI.IS_MISTS
-- Challenge Modes / dungeon-score PvE exists on MoP and retail.
JugoUI.HAS_PVE_MODULE = JugoUI.IS_MAINLINE or JugoUI.IS_MISTS
-- Blizzard hat mit Retail-Patch 12.0.7 das Anzeigen/Tracken GEGNERISCHER
-- Offensiv-Zauber & deren Cooldowns gesperrt (Nameplates, Porträts, Raidframes,
-- Warnungen, Präkognition/Annullierende Hülle, Ton/Sprache). Gilt nur auf Retail
-- ab 12.0.7 -- Classic/MoP/TBC koennen das weiterhin. Features, die das nutzen,
-- werden bei diesem Flag sauber deaktiviert statt leer/kaputt anzuzeigen.
JugoUI.PVP_OFFENSIVE_BLOCKED = JugoUI.IS_MAINLINE and (JugoUI.WOW_VERSION >= 120007)
-- Short flavor tag for logging.
JugoUI.FLAVOR = JugoUI.IS_MAINLINE and "Mainline"
    or JugoUI.IS_FOREVER and "Forever"
    or JugoUI.IS_CLASSIC_ERA and "ClassicEra"
    or JugoUI.IS_TBC and "TBC"
    or JugoUI.IS_WRATH and "Wrath"
    or JugoUI.IS_CATA and "Cata"
    or JugoUI.IS_MISTS and "Mists"
    or "Unknown"

-- Colors
JugoUI.Colors = {
    -- UI Colors
    primary = {0.0, 1.0, 0.0, 1.0}, -- Green
    secondary = {0.2, 0.6, 0.8, 1.0}, -- Blue
    accent = {1.0, 0.8, 0.0, 1.0}, -- Gold
    background = {0.05, 0.05, 0.05, 0.9},
    border = {0.3, 0.3, 0.3, 1.0},

    -- Class colors (modern API compatible)
    class = {},

    -- Power colors
    power = {
        MANA = {0.0, 0.0, 1.0},
        RAGE = {1.0, 0.0, 0.0},
        FOCUS = {1.0, 0.5, 0.25},
        ENERGY = {1.0, 1.0, 0.0},
        RUNIC_POWER = {0.0, 0.82, 1.0},
        FURY = {0.788, 0.259, 0.992},
        PAIN = {1.0, 0.612, 0.0},
        LUNAR_POWER = {0.3, 0.52, 0.9},
        INSANITY = {0.4, 0.0, 0.8},
        MAELSTROM = {0.0, 0.5, 1.0},
    },

    -- Reaction colors
    reaction = {
        [1] = {0.8, 0.3, 0.22}, -- Hated
        [2] = {0.8, 0.3, 0.22}, -- Hostile
        [3] = {0.75, 0.27, 0.0}, -- Unfriendly
        [4] = {0.9, 0.7, 0.0}, -- Neutral
        [5] = {0.0, 0.6, 0.1}, -- Friendly
        [6] = {0.0, 0.6, 0.1}, -- Honored
        [7] = {0.0, 0.6, 0.1}, -- Revered
        [8] = {0.0, 0.6, 0.1}, -- Exalted
    },

    -- Quality colors
    quality = {
        [0] = {0.62, 0.62, 0.62}, -- Poor
        [1] = {1.0, 1.0, 1.0}, -- Common
        [2] = {0.12, 1.0, 0.0}, -- Uncommon
        [3] = {0.0, 0.44, 0.87}, -- Rare
        [4] = {0.64, 0.21, 0.93}, -- Epic
        [5] = {1.0, 0.5, 0.0}, -- Legendary
        [6] = {0.9, 0.8, 0.5}, -- Artifact
        [7] = {0.0, 0.8, 1.0}, -- Heirloom
        [8] = {0.0, 0.8, 1.0}, -- WoW Token
    },

    -- Threat colors
    threat = {
        [0] = {0.69, 0.69, 0.69}, -- Not tanking, no threat
        [1] = {1.0, 1.0, 0.47}, -- Not tanking, higher threat
        [2] = {1.0, 0.6, 0.0}, -- Not tanking, higher threat
        [3] = {1.0, 0.0, 0.0}, -- Tanking
    },

    -- Difficulty colors
    difficulty = {
        trivial = {0.5, 0.5, 0.5},
        standard = {0.25, 0.75, 0.25},
        difficult = {1.0, 0.82, 0.0},
        verydifficult = {1.0, 0.5, 0.0},
        impossible = {1.0, 0.1, 0.1},
    },
}

-- Initialize class colors from Blizzard API
do
    local colors = RAID_CLASS_COLORS
    if colors then
        for class, color in pairs(colors) do
            JugoUI.Colors.class[class] = {color.r, color.g, color.b}
        end
    end
end

-- Media paths
JugoUI.Media = {
    path = "Interface\\AddOns\\JugoUI\\",
    texturePath = "Interface\\AddOns\\JugoUI\\Textures\\",

    -- Custom TGA textures
    textures = {
        blank = "Interface\\Buttons\\WHITE8X8",
        flat = "Interface\\AddOns\\JugoUI\\Textures\\Flat",
        statusbar = "Interface\\AddOns\\JugoUI\\Textures\\StatusBar",
        statusbarFlat = "Interface\\AddOns\\JugoUI\\Textures\\Flat",
        glow = "Interface\\AddOns\\JugoUI\\Textures\\Glow",
        shadow = "Interface\\AddOns\\JugoUI\\Textures\\Shadow",
        logo = "Interface\\AddOns\\JugoUI\\Textures\\Logo",
        minimapIcon = "Interface\\AddOns\\JugoUI\\Textures\\MinimapIcon",
        border = "Interface\\AddOns\\JugoUI\\Textures\\Border",
        borderThick = "Interface\\AddOns\\JugoUI\\Textures\\Border",
        highlight = "Interface\\AddOns\\JugoUI\\Textures\\Highlight",
        gradientV = "Interface\\AddOns\\JugoUI\\Textures\\GradientV",
        gradientH = "Interface\\AddOns\\JugoUI\\Textures\\GradientH",

        -- UnitFrames textures
        ufHealthBar = "Interface\\AddOns\\JugoUI\\Textures\\UF_HealthBar",
        ufPowerBar = "Interface\\AddOns\\JugoUI\\Textures\\UF_PowerBar",
        ufFrameGlow = "Interface\\AddOns\\JugoUI\\Textures\\UF_FrameGlow",
        ufInnerShadow = "Interface\\AddOns\\JugoUI\\Textures\\UF_InnerShadow",
        ufSpark = "Interface\\AddOns\\JugoUI\\Textures\\UF_Spark",

        -- Chat textures
        chatBackground = "Interface\\AddOns\\JugoUI\\Textures\\Chat_Background",
        chatBorder = "Interface\\AddOns\\JugoUI\\Textures\\Chat_Border",
        chatGlow = "Interface\\AddOns\\JugoUI\\Textures\\Chat_Glow",

        -- ActionBars textures
        abButtonNormal = "Interface\\AddOns\\JugoUI\\Textures\\AB_ButtonNormal",
        abButtonGlow = "Interface\\AddOns\\JugoUI\\Textures\\AB_ButtonGlow",
        abButtonBorder = "Interface\\AddOns\\JugoUI\\Textures\\AB_ButtonBorder",

        -- InfoBar textures
        ibBackground = "Interface\\AddOns\\JugoUI\\Textures\\IB_Background",
        ibSeparator = "Interface\\AddOns\\JugoUI\\Textures\\IB_Separator",
        ibGlow = "Interface\\AddOns\\JugoUI\\Textures\\IB_Glow",

        -- Minimap textures
        mmBorder = "Interface\\AddOns\\JugoUI\\Textures\\MM_Border",
        mmGlow = "Interface\\AddOns\\JugoUI\\Textures\\MM_Glow",
        mmCorner = "Interface\\AddOns\\JugoUI\\Textures\\MM_Corner",

        -- High-Quality textures (256x256+)
        hqStatusBar = "Interface\\AddOns\\JugoUI\\Textures\\HQ_StatusBar",
        hqHealthBar = "Interface\\AddOns\\JugoUI\\Textures\\HQ_HealthBar",
        hqPowerBar = "Interface\\AddOns\\JugoUI\\Textures\\HQ_PowerBar",
        hqGlow = "Interface\\AddOns\\JugoUI\\Textures\\HQ_Glow",
        hqShadow = "Interface\\AddOns\\JugoUI\\Textures\\HQ_Shadow",
        hqInnerShadow = "Interface\\AddOns\\JugoUI\\Textures\\HQ_InnerShadow",
        hqFrameBorder = "Interface\\AddOns\\JugoUI\\Textures\\HQ_FrameBorder",
        hqEdgeGlow = "Interface\\AddOns\\JugoUI\\Textures\\HQ_EdgeGlow",
        hqCorner = "Interface\\AddOns\\JugoUI\\Textures\\HQ_Corner",
        hqGradientV = "Interface\\AddOns\\JugoUI\\Textures\\HQ_GradientV",
        hqGradientH = "Interface\\AddOns\\JugoUI\\Textures\\HQ_GradientH",
        hqSpark = "Interface\\AddOns\\JugoUI\\Textures\\HQ_Spark",
        hqButtonNormal = "Interface\\AddOns\\JugoUI\\Textures\\HQ_ButtonNormal",
        hqButtonHover = "Interface\\AddOns\\JugoUI\\Textures\\HQ_ButtonHover",
        hqPanelBG = "Interface\\AddOns\\JugoUI\\Textures\\HQ_PanelBG",
        hqMinimapRing = "Interface\\AddOns\\JugoUI\\Textures\\HQ_MinimapRing",
        hqLogo = "Interface\\AddOns\\JugoUI\\Textures\\HQ_Logo",

        -- Custom backdrop textures (512x512, 256x256, 128x128)
        backdropPanel = "Interface\\AddOns\\JugoUI\\Textures\\Backdrop_Panel",
        backdropTooltip = "Interface\\AddOns\\JugoUI\\Textures\\Backdrop_Tooltip",
        backdropButton = "Interface\\AddOns\\JugoUI\\Textures\\Backdrop_Button",

        -- AFK Panel textures (512x512)
        afkBackground = "Interface\\AddOns\\JugoUI\\Textures\\AFK\\Background",
        afkVignette = "Interface\\AddOns\\JugoUI\\Textures\\AFK\\Vignette",
        afkFrameBorder = "Interface\\AddOns\\JugoUI\\Textures\\AFK\\FrameBorder",
        afkCorner = "Interface\\AddOns\\JugoUI\\Textures\\AFK\\Corner",

        -- Unit Frames textures (256x64, 256x256)
        ufHealthBarHQ = "Interface\\AddOns\\JugoUI\\Textures\\UnitFrames\\HealthBar",
        ufPowerBarHQ = "Interface\\AddOns\\JugoUI\\Textures\\UnitFrames\\PowerBar",
        ufBorderHQ = "Interface\\AddOns\\JugoUI\\Textures\\UnitFrames\\Border",
        ufPortraitRing = "Interface\\AddOns\\JugoUI\\Textures\\UnitFrames\\PortraitRing",

        -- Action Bars textures (128x128)
        abButtonNormalHQ = "Interface\\AddOns\\JugoUI\\Textures\\ActionBars\\ButtonNormal",
        abButtonHoverHQ = "Interface\\AddOns\\JugoUI\\Textures\\ActionBars\\ButtonHover",
        abButtonPushed = "Interface\\AddOns\\JugoUI\\Textures\\ActionBars\\ButtonPushed",
        abCooldownOverlay = "Interface\\AddOns\\JugoUI\\Textures\\ActionBars\\CooldownOverlay",

        -- Minimap textures (512x512)
        mmBorderHQ = "Interface\\AddOns\\JugoUI\\Textures\\Minimap\\Border",
        mmRing = "Interface\\AddOns\\JugoUI\\Textures\\Minimap\\Ring",
        mmCompass = "Interface\\AddOns\\JugoUI\\Textures\\Minimap\\Compass",

        -- Buffs textures (128x128)
        buffBorder = "Interface\\AddOns\\JugoUI\\Textures\\Buffs\\BuffBorder",
        debuffBorder = "Interface\\AddOns\\JugoUI\\Textures\\Buffs\\DebuffBorder",
        buffTimerRing = "Interface\\AddOns\\JugoUI\\Textures\\Buffs\\TimerRing",

        -- Cast Bar textures (512x64, 512x512, 64x64)
        cbBackground = "Interface\\AddOns\\JugoUI\\Textures\\CastBar\\Background",
        cbFill = "Interface\\AddOns\\JugoUI\\Textures\\CastBar\\Fill",
        cbSpark = "Interface\\AddOns\\JugoUI\\Textures\\CastBar\\Spark",
        cbBorder = "Interface\\AddOns\\JugoUI\\Textures\\CastBar\\Border",

        -- Nameplates textures (256x32, 256x64)
        npHealthBar = "Interface\\AddOns\\JugoUI\\Textures\\Nameplates\\HealthBar",
        npBorder = "Interface\\AddOns\\JugoUI\\Textures\\Nameplates\\Border",
        npThreatGlow = "Interface\\AddOns\\JugoUI\\Textures\\Nameplates\\ThreatGlow",

        -- Config/Settings panel textures (512x512, 512x64, 32x32, 256x32)
        configBackground = "Interface\\AddOns\\JugoUI\\Textures\\Config\\Background",
        configHeader = "Interface\\AddOns\\JugoUI\\Textures\\Config\\Header",
        configDivider = "Interface\\AddOns\\JugoUI\\Textures\\Config\\Divider",
        configCheckboxBG = "Interface\\AddOns\\JugoUI\\Textures\\Config\\CheckboxBG",
        configCheckboxCheck = "Interface\\AddOns\\JugoUI\\Textures\\Config\\CheckboxCheck",
        configSliderTrack = "Interface\\AddOns\\JugoUI\\Textures\\Config\\SliderTrack",
        configSliderThumb = "Interface\\AddOns\\JugoUI\\Textures\\Config\\SliderThumb",

        -- XP Bar textures (1024x32)
        xpBar = "Interface\\AddOns\\JugoUI\\Textures\\XPBar\\Bar",
        xpBarRested = "Interface\\AddOns\\JugoUI\\Textures\\XPBar\\Rested",

        -- Tooltip textures (256x256)
        tooltipBackground = "Interface\\AddOns\\JugoUI\\Textures\\Tooltip\\Background",
        tooltipBorder = "Interface\\AddOns\\JugoUI\\Textures\\Tooltip\\Border",

        -- Class Resources textures (128x128)
        comboPointActive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\ComboPoint_Active",
        comboPointInactive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\ComboPoint_Inactive",
        holyPowerActive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\HolyPower_Active",
        holyPowerInactive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\HolyPower_Inactive",
        soulShardActive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\SoulShard_Active",
        soulShardInactive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\SoulShard_Inactive",
        chiActive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\Chi_Active",
        chiInactive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\Chi_Inactive",
        arcaneChargeActive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\ArcaneCharge_Active",
        arcaneChargeInactive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\ArcaneCharge_Inactive",
        essenceActive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\Essence_Active",
        essenceInactive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\Essence_Inactive",
        runeActive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\Rune_Active",
        runeInactive = "Interface\\AddOns\\JugoUI\\Textures\\ClassResources\\Rune_Inactive",
    },

    -- Fonts
    fonts = {
        -- Arial Narrow reads cleanly at small sizes; the CJK clients keep Blizzard's own font.
        normal = (function()
            local loc = GetLocale and GetLocale() or "enUS"
            if loc == "koKR" or loc == "zhCN" or loc == "zhTW" then
                return rawget(_G, "STANDARD_TEXT_FONT") or "Fonts/FRIZQT__.TTF"
            end
            return "Fonts/ARIALN.TTF"
        end)(),
        bold = "Fonts\\ARIALN.TTF",
        number = "Fonts\\ARIALN.TTF",
        damage = "Fonts\\FRIZQT__.TTF",
    },

    -- Font list for selection (20 fonts)
    fontList = {
        {name = "Friz Quadrata (Default)", path = "Fonts\\FRIZQT__.TTF"},
        {name = "Arial Narrow", path = "Fonts\\ARIALN.TTF"},
        {name = "Morpheus", path = "Fonts\\MORPHEUS.TTF"},
        {name = "Skurri", path = "Fonts\\SKURRI.TTF"},
        {name = "2002", path = "Fonts\\2002.TTF"},
        {name = "Expressa", path = "Fonts\\EXPRESSA.TTF"},
        {name = "Friends", path = "Fonts\\FRIENDS.TTF"},
        {name = "Diablo", path = "Fonts\\DIABLO.TTF"},
        {name = "Aventura", path = "Fonts\\AVENTURA.TTF"},
        {name = "Nimrod MT", path = "Fonts\\NIM_____.TTF"},
        {name = "Friz Quadrata Bold", path = "Fonts\\FRIZQT___CYR.TTF"},
        {name = "Blizzard Global", path = "Fonts\\BLIZZARDGLOBAL.TTF"},
        {name = "Liberation Sans", path = "Fonts\\LiberationSans-Regular.ttf"},
        {name = "Roboto", path = "Fonts\\FRIZQT__.TTF"}, -- Fallback
        {name = "Montserrat", path = "Fonts\\FRIZQT__.TTF"}, -- Fallback
        {name = "Open Sans", path = "Fonts\\FRIZQT__.TTF"}, -- Fallback
        {name = "Oswald", path = "Fonts\\MORPHEUS.TTF"}, -- Fallback
        {name = "Poppins", path = "Fonts\\ARIALN.TTF"}, -- Fallback
        {name = "Lato", path = "Fonts\\FRIZQT__.TTF"}, -- Fallback
        {name = "Source Sans Pro", path = "Fonts\\ARIALN.TTF"}, -- Fallback
    },

    -- Sounds
    sounds = {
        warning = 567458, -- Built-in warning sound ID
        notification = 567478, -- Built-in notification sound ID
    },
}

-- Module order for initialization
JugoUI.ModuleLoadOrder = {
    "Media",
    "Skins",
    "UnitFrames",
    "CastBar",
    "ActionBars",
    "Buffs",
    "Minimap",
    "Chat",
    "Nameplates",
    "Tooltip",
    "Bags",
    "QoL",
}

-- Events that trigger full UI updates
JugoUI.UpdateEvents = {
    "PLAYER_ENTERING_WORLD",
    "DISPLAY_SIZE_CHANGED",
    "UI_SCALE_CHANGED",
}

-- Frame strata levels
JugoUI.Strata = {
    BACKGROUND = "BACKGROUND",
    LOW = "LOW",
    MEDIUM = "MEDIUM",
    HIGH = "HIGH",
    DIALOG = "DIALOG",
    FULLSCREEN = "FULLSCREEN",
    FULLSCREEN_DIALOG = "FULLSCREEN_DIALOG",
    TOOLTIP = "TOOLTIP",
}

-- Animation presets
JugoUI.Animations = {
    fadeIn = {
        duration = 0.2,
        alpha = {from = 0, to = 1},
    },
    fadeOut = {
        duration = 0.2,
        alpha = {from = 1, to = 0},
    },
    slideIn = {
        duration = 0.3,
        offset = {from = 50, to = 0},
    },
    pulse = {
        duration = 0.5,
        scale = {from = 1, to = 1.1},
    },
}

-- API compatibility layer
JugoUI.API = {}

-- Modern API wrappers for backwards compatibility
function JugoUI.API.GetAddOnMetadata(addon, field)
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        return C_AddOns.GetAddOnMetadata(addon, field)
    else
        return GetAddOnMetadata(addon, field)
    end
end

function JugoUI.API.IsAddOnLoaded(addon)
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        return C_AddOns.IsAddOnLoaded(addon)
    else
        return IsAddOnLoaded(addon)
    end
end

function JugoUI.API.GetNumAddOns()
    if C_AddOns and C_AddOns.GetNumAddOns then
        return C_AddOns.GetNumAddOns()
    else
        return GetNumAddOns()
    end
end
