-- JugoUI default settings (AceDB defaults of the profile).
--
-- This table holds only what is NOT already the module's own default:
--   * a module made with Core:CreateModule(name, true) states its defaults in
--     `module.defaults` (read by GetSetting when the profile has no value) -- they are
--     not repeated here;
--   * what remains is the data that has no such home: tuned positions, sizes and
--     options of the unit frames / aura containers, the theme, the general section.
-- A key nobody reads does not belong here.
-- Keep the section names equal to the module's profile section (afkmode, not afkMode).

local ADDON_NAME, JugoUI = ...

JugoUI.Defaults = {
    profile = {
        actionbars = {
            bars = {
                bar1 = {
                    buttonsPerRow = 12,
                    enabled = true,
                },
                bar2 = {
                    buttonsPerRow = 12,
                    enabled = true,
                },
                bar3 = {
                    buttonsPerRow = 12,
                    enabled = true,
                },
                bar4 = {
                    buttonsPerRow = 6,
                    enabled = true,
                },
                bar5 = {
                    buttonsPerRow = 6,
                    enabled = true,
                },
                petbar = {
                    enabled = true,
                },
                stancebar = {
                    enabled = true,
                },
            },
        },
        buffs = {
            focusBuffSize = 18,
            focusDebuffSize = 20,
            maxFocusBuffs = 6,
            maxFocusDebuffs = 8,
            maxTargetBuffs = 8,
            maxTargetDebuffs = 16,
            playerBuffSize = 24,
            playerBuffs = true,
            playerDebuffSize = 26,
            positions = {},
            size = 32,
            spacing = 2,
            targetBuffSize = 20,
            targetDebuffSize = 26,
        },
        castbar = {
            positions = {
                focus = { "CENTER", "CENTER", 368.02648925781, 161.58969116211 },
                target = { "CENTER", "CENTER", -457.84756469727, 38.897048950195 },
            },
            showIcon = true,
            showTime = true,
        },
        chat = {
            fadeAlpha = 0.6,
            font = "Blizzard Global",
        },
        general = {
            font = "Friz Quadrata (Default)",
            hideErrorFrame = false,
            hideTalkingHead = true,
            scale = 1,
        },
        media = {
            enabled = true,
        },
        minimap = {
            square = false,
        },
        minimapButton = {
            icon = 136243,
            minimapPos = 0.80643825264243,
            show = true,
        },
        playerBuffs = {
            buffPosition = { "TOPRIGHT", "TOPRIGHT", -263.79501342773, -45.15385055542 },
            debuffPosition = { "TOPRIGHT", "TOPRIGHT", -189.10205078125, -117.43595123291 },
        },
        pve = {
            aggroWarning = true,
        },
        qol = {
            hideErrors = true,
        },
        visibility = {                     -- Core/Visibility.lua (the per-element rules are added by the user)
            hiddenAlpha = 0,
            fade = 0.2,
            mouseover = true,
        },
        theme = {
            a = 0.8,
            b = 0.4,
            g = 0.8,
            r = 0,
        },
        unitframes = {
            auraAllow = {},
            auraBlock = {},
            auraPositions = {
                focusBuffs = { "CENTER", "CENTER", 335.79293823242, 246.09004211426 },
                focusDebuffs = { "CENTER", "CENTER", 336.61184692383, 102.19257354736 },
                playerBuffs = { "TOP", "TOP", -498.59176635742, -211.20510864258 },
                playerDebuffs = { "CENTER", "CENTER", -498.59167480469, 246.92333984375 },
                targetBuffs = { "CENTER", "CENTER", -489.15441894531, 125.3850479126 },
                targetDebuffs = { "CENTER", "CENTER", -489.15451049805, -20.15364074707 },
            },
            auraSizes = {},
            castbarHeight = {
                focus = 23,
                target = 23,
            },
            castbarPositions = {
                target = { "CENTER", "CENTER", -442.28161621094, 213.1667175293 },
            },
            castbarWidth = {
                focus = 210,
                target = 210,
            },
            focus = {
                enabled = true,
                height = 24,
                width = 180,
            },
            focusAurasPerRow = 8,
            focusBuffSize = 20,
            focusDebuffSize = 21,
            frameSize = {
                focus = {
                    height = 55,
                    width = 240,
                },
                player = {
                    height = 55,
                    width = 240,
                },
                target = {
                    width = 240,
                },
            },
            maxFocusBuffs = 8,
            maxFocusDebuffs = 8,
            maxPlayerBuffs = 8,
            maxPlayerDebuffs = 8,
            maxTargetBuffs = 16,
            maxTargetDebuffs = 16,
            party = {
                enabled = true,
                height = 35,
                width = 180,
            },
            pet = {
                enabled = true,
                height = 20,
                width = 120,
            },
            player = {
                classColors = true,
                enabled = true,
                height = 30,
                powerHeight = 8,
                smoothBars = true,
                width = 220,
            },
            playerAurasPerRow = 7,
            playerBuffSize = 20,
            playerDebuffSize = 22,
            positions = {
                focus = { "CENTER", "CENTER", 366.56268310547, 206.66703796387 },
                player = { "TOP", "TOP", -458.46240234375, -261.51272583008 },
                target = { "CENTER", "CENTER", -458.05154418945, 85.141090393066 },
                targettarget = { "CENTER", "CENTER", -291.02969360352, 46.846183776855 },
            },
            raid = {
                enabled = true,
                height = 35,
                width = 80,
            },
            target = {
                classColors = true,
                enabled = true,
                height = 30,
                powerHeight = 8,
                smoothBars = true,
                width = 220,
            },
            targetAurasPerRow = 8,
            targetBuffSize = 20,
            targetDebuffSize = 26,
        },
        xpbar = {
            orientation = "HORIZONTAL",
            position = {
                point = "BOTTOM",
                relativePoint = "BOTTOM",
                x = 13.12677192688,
                y = 2.8207175731659,
            },
        },
    },
}
