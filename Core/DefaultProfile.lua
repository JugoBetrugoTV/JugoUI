-- JugoUI recommended starting profile.
-- Applied ONCE into a character's brand-new profile (see Database.lua); existing
-- profiles are never touched. The interface language is not part of it: it follows the
-- game client unless the player picks one. It lists only values that differ from the defaults
-- (JugoUI.Defaults and each module's own `defaults`). Data only.

local ADDON_NAME, JugoUI = ...

JugoUI.DefaultProfile = {
    _accentGreenV1 = true,
    actionbars = {
        fadeAlpha = 60,
        fadeOutOfCombat = true,
        petSize = 36,
        showEmpty = true,
        showGryphons = false,
        stanceSize = 38,
    },
    arenaframes = {
        height = 70,
        position = { "RIGHT", "RIGHT", -636.66973876953, -110.00010681152 },
        spacing = 50,
        trinketSize = 56,
    },
    bags = {
        autoSort = true,
        oneBag = true,
        position = { "BOTTOMRIGHT", "BOTTOMRIGHT", -104.15242767334, 113.12810516357 },
        size = 36,
        spacing = 4,
    },
    bigdebuffs = {},
    buffreminder = {
        position = { "TOPRIGHT", "TOPRIGHT", -699.00177001953, -287.99987792969 },
    },
    castbar = {
        positions = {
            focus = { "CENTER", "CENTER", 333.85897827148, 159.08979797363 },
            target = { "CENTER", "CENTER", -460.34762573242, -4.4363341331482 },
        },
    },
    chat = {
        bgAlpha = 0,
        font = "Skurri",
        messageSpacing = 5,
    },
    combatfeedback = {
        position = {
            point = "CENTER",
            x = 3.6802122592926,
            y = -256.46929931641,
        },
    },
    cursormarker = {
        classColor = true,
        size = 28,
    },
    custombars = {
        _defaultsV2 = true,
        positions = {
            petbar = {
                point = "BOTTOM",
                x = 0.8332713842392,
                y = 244.99989318848,
            },
            stancebar = {
                point = "BOTTOM",
                x = -315.83325195312,
                y = 232.49990844727,
            },
        },
    },
    databar = {
        position = { "TOP", "TOP", -7.0837788581848, 0 },
    },
    enemycd = {
        position = {
            point = "TOP",
            x = 15.000180244446,
            y = -189.16659545898,
        },
        size = 44,
    },
    general = {
    },
    immunities = {
        size = 74,
    },
    lossofcontrol = {
        position = {
            point = "TOP",
            x = 3.3329000473022,
            y = -209.16665649414,
        },
    },
    nameplates = {
        ccOnly = true,
        dotSize = 24,
        fontSize = 11,
        height = 16,
        scale = 1,
        showThreat = false,
        stackOverlapH = 1.5,
        stackOverlapV = 3,
        stackSpeed = 0.2,
        targetScale = 1.25,
        width = 150,
    },
    objectives = {
        position = { "TOPRIGHT", "TOPRIGHT", -122.50042724609, -260 },
    },
    playerBuffs = {
        buffPosition = { "TOPRIGHT", "TOPRIGHT", -245.4665222168, -25.987100601196 },
        debuffPosition = { "TOPRIGHT", "TOPRIGHT", -355.77453613281, -132.4359588623 },
    },
    pve = {
        positions = {
            mplus = { "RIGHT", "RIGHT", -378.33221435547, 137.00010681152 },
        },
    },
    pvp = {
        lowHealthTrackFriends = true,
        lowHealthTrackSelf = true,
    },
    raidframes = {
        _auraFilterV3 = true,
        _blizzModeV1 = true,
        enabled = true,
        frameHeight = 80,
        frameWidth = 150,
        partyCDMax = 10,
        partyCDSize = 18,
        rangeAlpha = 1,
        showPartyCooldowns = true,
        showSolo = true,
        texture = "Interface\\Buttons\\WHITE8X8",
    },
    theme = {
        b = 0.9,
        g = 0.5,
        r = 0.2,
    },
    tooltip = {
        classBorder = true,
    },
    trinkets = {
        position = {
            point = "TOP",
            x = -33.333541870117,
            y = -289.50024414062,
        },
    },
    unitframes = {
        accentStripe = false,
        auraPositions = {
            focusBuffs = { "CENTER", "CENTER", 304.54116821289, 280.2568359375 },
            focusDebuffs = { "CENTER", "CENTER", 306.61151123047, 97.192535400391 },
            playerBuffs = { "TOP", "TOP", -498.59176635742, -211.20510864258 },
            playerDebuffs = { "CENTER", "CENTER", -498.59167480469, 246.92333984375 },
            targetBuffs = { "CENTER", "CENTER", -489.15441894531, 125.3850479126 },
            targetDebuffs = { "CENTER", "CENTER", -488.3212890625, -65.986999511719 },
        },
        auraSizes = {
            focusBuffsSize = {
                height = 64.999984741211,
                width = 175.16645812988,
            },
        },
        focus = {
            enabled = true,
            height = 22,
            powerHeight = 4,
            width = 160,
        },
        focusDebuffSize = 26,
        frameSize = {
            focus = {
                height = 60,
                width = 240,
            },
            player = {
                height = 60,
                width = 240,
            },
            target = {
                height = 60,
                width = 240,
            },
        },
        maxPlayerDebuffs = 6,
        maxTargetDebuffs = 19,
        pet = {
            enabled = true,
            height = 18,
            width = 120,
        },
        playerBuffSize = 22,
        playerDebuffSize = 26,
        portraitStyle = "2d",
        positions = {
            focus = { "CENTER", "CENTER", 338.22988891602, 210.00048828125 },
            player = { "TOP", "TOP", -462.15347290039, -266.46957397461 },
            target = { "CENTER", "CENTER", -454.71850585938, 49.307723999023 },
            targettarget = { "CENTER", "CENTER", -284.36325073242, 46.846202850342 },
        },
        target = {
            classColors = true,
            enabled = true,
            height = 35,
            powerHeight = 6,
            smoothBars = true,
            width = 250,
        },
        targettarget = {
            height = 18,
            width = 110,
        },
    },
    xpbar = {
        position = {
            point = "BOTTOM",
            relativePoint = "BOTTOM",
            x = 14.769681930542,
            y = 2.0000836849213,
        },
    },
}
