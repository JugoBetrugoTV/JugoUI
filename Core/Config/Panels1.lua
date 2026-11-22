-- JugoUI Config -- panels: general, unit frames, raid frames, cast bars, action bars, buffs, nameplates, combat text
-- Each panel is a builder function; see Kit.lua for the widgets it can use.

local ADDON_NAME, JugoUI = ...
local Config = JugoUI.Config

Config:RegisterPanel("general", function(P)
    P:Header("Sprache")
    P:Desc("Sprache der Oberfläche (Reload zum Übernehmen)")
    P:Dropdown("Sprache", "general", "language", JugoUI.Locale.Choices(), "auto", function()
        -- the language is applied while the UI is built: ask for a reload
        StaticPopupDialogs["JUGOUI_RELOAD_LANG"] = StaticPopupDialogs["JUGOUI_RELOAD_LANG"] or {
            text = "JugoUI: Sprache geändert. Jetzt neu laden? / Language changed. Reload now?",
            button1 = ACCEPT or "Reload", button2 = CANCEL or "Later",
            OnAccept = function() ReloadUI() end,
            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        }
        StaticPopup_Show("JUGOUI_RELOAD_LANG")
    end)

    P:Header("Stil")
    P:Desc("Slate (Standard), Graphite (dunkler), Glass (halbtransparent), Midnight (bläulich mit Akzent), Contrast (starker Ring). Ein neuer Stil gilt vollständig nach /reload.")
    P:Dropdown("Stil-Voreinstellung", "general", "stylePreset", JugoUI.StylePresets:Choices(), "slate", function(id)
        JugoUI.StylePresets:Choose(id)
        StaticPopupDialogs["JUGOUI_RELOAD_STYLE"] = StaticPopupDialogs["JUGOUI_RELOAD_STYLE"] or {
            text = "JugoUI: Stil geändert. Jetzt neu laden? / Style changed. Reload now?",
            button1 = ACCEPT or "Reload", button2 = CANCEL or "Later",
            OnAccept = function() ReloadUI() end,
            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        }
        StaticPopup_Show("JUGOUI_RELOAD_STYLE")
    end)

    P:Header("Module")
    P:Desc("Karte anklicken = Modul an/aus  ·  wirkt sofort; nur ältere Module brauchen /reload")
    local I = Config.ICONS
    P:Cards({
        { I.unitframes, "Unit Frames",     "Player / Target / Focus / Pet",   "unitframes", "enabled" },
        { I.actionbars, "Action Bars",     "Eigene Bars mit Paging",          "custombars", "enabled" },
        { I.chat,       "Chat",            "Eigenes Chatfenster",             "chat",       "enabled" },
        { I.nameplates, "Nameplates",      "Stacking, Quest- & CC-Marker",    "nameplates", "enabled" },
        { I.castbar,    "Cast Bars",       "Castbars für alle Units",         "castbar",    "enabled" },
        { I.buffs,      "Buffs & Debuffs", "Aura-Anzeige",                    "playerBuffs", "enabled" },
        { I.minimap,    "Minimap",         "Quadratisch + Uhr",               "minimap",    "enabled" },
        { I.tooltip,    "Tooltip",         "Erweiterte Tooltips",             "tooltip",    "enabled" },
        { I.bags,       "Bags",            "Taschen-Skin + iLvl",             "bags",       "enabled" },
        { I.fct,        "Combat Text",     "Schwebender Kampftext",           "combatfeedback", "enabled" },
        { I.xpbar,      "XP/Rep Bar",      "Erfahrungs- & Ruf-Leiste",        "xpbar",      "enabled" },
        { I.afk,        "AFK Screen",      "Kino-AFK mit 3D-Modell",          "afkmode",    "enabled" },
        { I.pvp,        "PvP Features",    "Tracker, Alerts, Smart Tab",      "pvp",        "enabled" },
        { I.pve,        "PvE Features",    "Dungeon- & Raid-Helfer",          "pve",        "enabled" },
        { I.qol,        "Quality of Life", "Auto-Reparatur, Müll, Schnell-Loot", "qol",     "enabled" },
        { I.raidframes, "Raid Frames",     "JugoUI-Frames statt Blizzard",    "raidframes", "enabled" },
    })

    P:Header("Layout & Einrichtung")
    P:Desc("Elemente frei verschieben oder die Ersteinrichtung neu starten.")
    P:Button("Alle Elemente entsperren", function()
        Config:UnlockAll()
        if Config.frame then Config.frame:Hide() end
    end)
    P:Button("Alle Elemente sperren", function() Config:LockAll() end)
    P:Button("Setup-Assistent öffnen", function()
        if Config.frame then Config.frame:Hide() end
        if JugoUI.Setup then JugoUI.Setup:Start() end
    end)

    P:Header("Rollen-Profile")
    P:Desc("Speichere dein komplettes Layout je Rolle und lade es per Klick zurück.")
    P:Custom(86, function(row, width)
        local D = JugoUI.Design
        local cardW = math.floor((width - 16) / 3)
        for i, role in ipairs({ "tank", "healer", "dps" }) do
            local preset = Config.ROLE_PRESETS[role]
            local r, g, b = unpack(preset.color)

            local card = CreateFrame("Frame", nil, row, "BackdropTemplate")
            card:SetSize(cardW, 74)
            card:SetPoint("TOPLEFT", (i - 1) * (cardW + 8), -4)
            card:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = JugoUI.Px(1) })
            card:SetBackdropColor(0.05, 0.055, 0.065, 0.95)
            card:SetBackdropBorderColor(r, g, b, 0.55)

            local accent = card:CreateTexture(nil, "ARTWORK")
            accent:SetPoint("TOPLEFT", 1, -1)
            accent:SetPoint("TOPRIGHT", -1, -1)
            accent:SetHeight(2)
            accent:SetColorTexture(r, g, b, 0.9)

            local icon = card:CreateTexture(nil, "ARTWORK")
            icon:SetSize(22, 22)
            icon:SetPoint("TOPLEFT", 8, -8)
            icon:SetTexture(preset.icon)
            icon:SetVertexColor(r, g, b)

            local name = card:CreateFontString(nil, "OVERLAY")
            name:SetFont(D.font.normal, 12, "OUTLINE")
            name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
            name:SetText(preset.name)

            local status = card:CreateFontString(nil, "OVERLAY")
            status:SetFont(D.font.normal, 8, "")
            status:SetPoint("TOPRIGHT", -8, -10)
            local function Refresh()
                status:SetText(Config:HasPreset(role) and "|cff4ade80Gespeichert|r" or "|cff6b7280Leer|r")
            end
            Refresh()

            local function MiniButton(label, point, x, filled, onClick)
                local btn = CreateFrame("Button", nil, card, "BackdropTemplate")
                btn:SetSize((cardW - 22) / 2, 22)
                btn:SetPoint(point, x, 7)
                btn:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = JugoUI.Px(1) })
                btn:SetBackdropBorderColor(0, 0, 0, 0.8)
                local text = btn:CreateFontString(nil, "OVERLAY")
                text:SetFont(D.font.normal, 10, "OUTLINE")
                text:SetPoint("CENTER")
                text:SetText(Config.T(label))
                text:SetTextColor(1, 1, 1)
                local function Paint(hover)
                    if filled then
                        local m = hover and 1.2 or 0.9
                        btn:SetBackdropColor(r * m, g * m, b * m, 1)
                    else
                        btn:SetBackdropColor(hover and 0.2 or 0.13, hover and 0.21 or 0.14, hover and 0.24 or 0.16, 1)
                    end
                end
                Paint(false)
                btn:SetScript("OnEnter", function() Paint(true) end)
                btn:SetScript("OnLeave", function() Paint(false) end)
                btn:SetScript("OnClick", onClick)
            end
            MiniButton("Laden", "BOTTOMLEFT", 7, true, function() Config:LoadPreset(role) end)
            MiniButton("Speichern", "BOTTOMRIGHT", -7, false, function()
                if Config:SavePreset(role) then Refresh() end
            end)
        end
    end, "Rollen-Profile")
end)

Config:RegisterPanel("unitframes", function(P)
    -- Realtime update function
    local function UpdateUnitFrames(value, section, key)
        if JugoUI.UnitFrames and JugoUI.UnitFrames.ApplySettings then
            JugoUI.UnitFrames:ApplySettings()
        end
    end

    P:Header("Portrait")
    P:Segmented("Portrait-Stil", "unitframes", "portraitStyle", {
        { value = "2d",    label = "2D" },
        { value = "3d",    label = "3D" },
        { value = "class", label = "Klasse" },
        { value = "none",  label = "Aus" },
    }, "class", UpdateUnitFrames)

    P:Header("Frame Design (Reload zum Übernehmen)")
    P:Toggle("Flat-Stil (Actionbar-Look)", "general", "flatStyle", true, "Flacher Actionbar-Look (schwarzer 1px-Rand, flache Bars ohne Gloss) für Buffs, Tracker, Unit-Frames & Castbars statt Theme-Gloss.", function()
        if JugoUI.Trinkets and JugoUI.Trinkets.ApplySettings then JugoUI.Trinkets:ApplySettings() end
        if JugoUI.PlayerBuffs and JugoUI.PlayerBuffs.ApplySettings then JugoUI.PlayerBuffs:ApplySettings() end
        if JugoUI.UnitFrames and JugoUI.UnitFrames.ApplySettings then JugoUI.UnitFrames:ApplySettings() end
        if JugoUI.CastBar and JugoUI.CastBar.ApplySettings then JugoUI.CastBar:ApplySettings() end
        print(JugoUI.T("|cff00ff00JugoUI:|r Flat-Stil umgeschaltet."))
    end)
    P:Toggle("Weiche Balken", "general", "smoothBars", true, "Lebens- und Ressourcenbalken der Unit-Frames gleiten zum neuen Wert (ab Retail 11.0; wirkt auch bei geheimen Werten).", function()
        if JugoUI.UnitFrames and JugoUI.UnitFrames.UpdateAllFrames then JugoUI.UnitFrames:UpdateAllFrames() end
    end)
    P:Toggle("Rundes Portrait", "unitframes", "circularPortrait", false, "Portrait kreisförmig statt eckig (Reload nötig)", function()
        print(JugoUI.T("|cff00ff00JugoUI:|r /reload um das Portrait umzustellen."))
    end)
    P:Toggle("Klassenfarben-Akzente", "unitframes", "accentStripe", true, "Akzentlinie oben + Trenner neben dem Portrait", function()
        if JugoUI.UnitFrames and JugoUI.UnitFrames.frames then
            local show = Config.Get("unitframes", "accentStripe", true)
            for _, f in pairs(JugoUI.UnitFrames.frames) do
                if f.accentStripe then f.accentStripe:SetShown(show) end
                if f.portraitRing then f.portraitRing:SetShown(show) end
            end
        end
    end)

    P:Header("Große Debuffs (Target / Focus)")
    local function UpdateBigDebuffs()
        if JugoUI.BigDebuffs and JugoUI.BigDebuffs.ApplySettings then JugoUI.BigDebuffs:ApplySettings() end
    end
    P:Toggle("Große Debuffs aktivieren", "bigdebuffs", "enabled", true, "Wichtigsten CC groß über Player/Target/Focus zeigen", UpdateBigDebuffs)
    P:Toggle("CC auf eigenem Frame", "bigdebuffs", "showPlayer", true, "Auch zeigen, wenn DU im CC bist", UpdateBigDebuffs)
    P:Toggle("Pulsierender Alarm-Glow", "bigdebuffs", "pulse", true, "Roter Puls-Effekt um das CC-Icon", UpdateBigDebuffs)
    P:Slider("Große-Debuff-Größe", "bigdebuffs", "size", 28, 72, 2, 50, UpdateBigDebuffs)

    P:Header("PvP")
    P:Toggle("Purge-Highlight", "unitframes", "purgeHighlight", true, "Klaubare/purgebare Buffs am Target hellblau umranden", UpdateUnitFrames)
    P:Toggle("Healer-Icon (Target/Focus)", "unitframes", "healerIcon", true, "Kreuz-Symbol wenn Target/Focus ein Heiler ist", function()
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:UpdateRoleIcon("target")
            JugoUI.UnitFrames:UpdateRoleIcon("focus")
        end
    end)

    P:Header("Bedrohung (Threat)")
    local function UpdateThreatCfg()
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:UpdateThreat("player")
            JugoUI.UnitFrames:UpdateThreat("target")
            JugoUI.UnitFrames:UpdateThreat("focus")
        end
    end
    P:Toggle("Threat-Balken (Target/Focus)", "unitframes", "threatBar", true, "Dünne Bedrohungs-Leiste am unteren Frame-Rand (deine Bedrohung auf der Einheit, farbcodiert)", UpdateThreatCfg)
    P:Toggle("Aggro-Warnung", "unitframes", "aggroWarning", true, "Pulsierender roter Glow am Player-Frame, wenn du als Nicht-Tank in der Gruppe Aggro ziehst", UpdateThreatCfg)

    P:Header("Target-of-Target")
    P:Desc("Kleines Frame, das zeigt, wen Target/Focus angreift (HP%-Anzeige, klickbar).")
    P:Toggle("ToT vom Target", "unitframes", "showTargetToT", true, "Wen greift dein Ziel an? (unter dem Target-Frame)", function()
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:SetToTEnabled("targettarget", Config.Get("unitframes", "showTargetToT", true))
        end
    end)
    P:Toggle("ToT vom Focus", "unitframes", "showFocusToT", false, "Wen greift dein Fokus an? (unter dem Focus-Frame)", function()
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:SetToTEnabled("focustarget", Config.Get("unitframes", "showFocusToT", false))
        end
    end)

    P:Header("Boss-Frames")
    P:Desc("Eigene Frames für Encounter-Bosse (boss1-5), rechts gestapelt. Blizzards Boss-Frames werden ausgeblendet.")
    P:Toggle("Boss-Frames anzeigen", "unitframes", "showBoss", true, "JugoUI-Boss-Frames in Raids/Dungeons (wirkt außerhalb des Kampfes)", function()
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:SetBossEnabled(Config.Get("unitframes", "showBoss", true))
        end
    end)

    P:Header("Statustext (Health/Power)")
    P:Toggle("HP-Zahlen anzeigen", "unitframes", "showHP", true, "Abgekürzte Lebenswerte (z.B. 379K) auf den Frames anzeigen", UpdateUnitFrames)
    P:Toggle("HP aktuell/max", "unitframes", "showHPMax", false, "Statt nur dem aktuellen Wert 'aktuell / max' anzeigen (Blizzard-Stil). Fällt bei Secret-Werten auf Prozent zurück", UpdateUnitFrames)
    P:Toggle("HP-Prozent anzeigen", "unitframes", "showPercent", true, "Prozentwert des Lebens anzeigen (kleine Zeile unter den HP-Zahlen)", UpdateUnitFrames)
    P:Toggle("Heilung-Vorschau", "unitframes", "showHealPrediction", true, "Eingehende Heilung (grün) + Absorb-Schilde (blau) auf der Lebensleiste anzeigen", UpdateUnitFrames)
    P:Toggle("Gegner-Spec-Icon", "unitframes", "showSpecIcon", true, "Spec-Icon des Ziels/Fokus in der Arena (oben links am Frame)", UpdateUnitFrames)
    P:Toggle("Mouseover-Highlight", "unitframes", "mouseoverHighlight", true, "Dezenter Highlight, wenn die Maus über dem Frame ist (Reload nötig)", UpdateUnitFrames)
    P:Toggle("Power-Text anzeigen", "unitframes", "showPowerText", true, "Mana/Energie/Wut-Wert auf den Frames anzeigen", UpdateUnitFrames)
    P:Toggle("Power aktuell/max", "unitframes", "showPowerMax", false, "Power als 'aktuell / max' statt nur aktuell anzeigen", UpdateUnitFrames)
    P:Toggle("Power-Prozent", "unitframes", "showPowerPercent", false, "Power als Prozentwert anzeigen (überschreibt aktuell/max)", UpdateUnitFrames)

    P:Header("Frame-Größe – Player")

    -- Realtime size update function
    local function UpdateFrameSize(unit, dimension, value)
        if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.unitframes then
            local uf = JugoUI.db.profile.unitframes
            uf.frameSize = uf.frameSize or {}
            uf.frameSize[unit] = uf.frameSize[unit] or {}
            uf.frameSize[unit][dimension] = value

            -- Full re-layout: portrait, bars and fonts scale with the size
            if JugoUI.UnitFrames and JugoUI.UnitFrames.ResizeFrame then
                local w = uf.frameSize[unit].width or 220
                local h = uf.frameSize[unit].height or 55
                JugoUI.UnitFrames:ResizeFrame(unit, w, h)
            end
        end
    end

    local playerW = Config.Get("unitframes", "frameSize", {}).player and Config.Get("unitframes", "frameSize", {}).player.width or 220
    local playerH = Config.Get("unitframes", "frameSize", {}).player and Config.Get("unitframes", "frameSize", {}).player.height or 55

    P:Slider("Player-Breite", "unitframes", "playerFrameWidth", 150, 350, 5, playerW, function(val)
        UpdateFrameSize("player", "width", val)
    end)
    P:Slider("Player-Höhe", "unitframes", "playerFrameHeight", 35, 80, 1, playerH, function(val)
        UpdateFrameSize("player", "height", val)
    end)

    P:Header("Frame-Größe – Target")

    local targetW = Config.Get("unitframes", "frameSize", {}).target and Config.Get("unitframes", "frameSize", {}).target.width or 220
    local targetH = Config.Get("unitframes", "frameSize", {}).target and Config.Get("unitframes", "frameSize", {}).target.height or 55

    P:Slider("Target-Breite", "unitframes", "targetFrameWidth", 150, 350, 5, targetW, function(val)
        UpdateFrameSize("target", "width", val)
    end)
    P:Slider("Target-Höhe", "unitframes", "targetFrameHeight", 35, 80, 1, targetH, function(val)
        UpdateFrameSize("target", "height", val)
    end)

    P:Header("Frame-Größe – Focus")

    local focusW = Config.Get("unitframes", "frameSize", {}).focus and Config.Get("unitframes", "frameSize", {}).focus.width or 180
    local focusH = Config.Get("unitframes", "frameSize", {}).focus and Config.Get("unitframes", "frameSize", {}).focus.height or 45

    P:Slider("Focus-Breite", "unitframes", "focusFrameWidth", 120, 300, 5, focusW, function(val)
        UpdateFrameSize("focus", "width", val)
    end)
    P:Slider("Focus-Höhe", "unitframes", "focusFrameHeight", 30, 70, 1, focusH, function(val)
        UpdateFrameSize("focus", "height", val)
    end)

    P:Header("Frames verschieben & zurücksetzen")
    P:Desc("Entsperren zum Verschieben, danach wieder sperren.")

    P:Button("Frames entsperren", function()
        print(JugoUI.T("|cff00ff00JugoUI:|r Frames entsperrt! Ziehen zum Verschieben, dann sperren."))
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:UnlockFrames()
            JugoUI.UnitFrames.unlocked = true
        end
    end)

    P:Button("Frames sperren", function()
        print(JugoUI.T("|cff00ff00JugoUI:|r Frames gesperrt!"))
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:LockFrames()
            JugoUI.UnitFrames.unlocked = false
        end
    end)

    P:Button("Positionen zurücksetzen", function()
        Config.Set("unitframes", "positions", nil)
        Config.Set("castbar", "positions", nil)
        print(JugoUI.T("|cff00ff00JugoUI:|r Alle Frame-Positionen zurückgesetzt! UI neu laden zum Übernehmen."))
    end)

    P:Button("Größen zurücksetzen", function()
        Config.Set("unitframes", "frameSize", nil)
        print(JugoUI.T("|cff00ff00JugoUI:|r Frame-Größen zurückgesetzt! UI neu laden zum Übernehmen."))
    end)
end)

Config:RegisterPanel("raidframes", function(P)
    local function ApplyRaidFrames()
        if JugoUI.RaidFrames and JugoUI.RaidFrames.ApplySettings then
            JugoUI.RaidFrames:ApplySettings()
        end
    end

    P:Header("Allgemein")
    P:Desc("Standard: Blizzard-Raidframes (volle Buff/Debuff/Dispel-Anzeige, einstellbar über ESC > Interface). Häkchen für JugoUI-eigene Frames.")

    P:Toggle("Eigene Raid Frames", "raidframes", "enabled", false, "JugoUI-eigene Party/Raid-Frames statt Blizzard", ApplyRaidFrames)
    P:Toggle("Blizzard-Frames verstecken", "raidframes", "hideBlizzard", false, "Nur mit eigenen Frames sinnvoll", ApplyRaidFrames)

    P:Header("Sichtbarkeit")
    P:Toggle("In Gruppe zeigen", "raidframes", "showParty", true, "Frames in Party-Gruppen", ApplyRaidFrames)
    P:Toggle("Im Raid zeigen", "raidframes", "showRaid", true, "Frames in Raid-Gruppen", ApplyRaidFrames)
    P:Toggle("Solo zeigen", "raidframes", "showSolo", false, "Player-Frame auch alleine zeigen", ApplyRaidFrames)

    P:Header("Layout")
    P:Slider("Frame-Breite", "raidframes", "frameWidth", 40, 150, 2, 72, ApplyRaidFrames)
    P:Slider("Frame-Höhe", "raidframes", "frameHeight", 20, 80, 2, 46, ApplyRaidFrames)
    P:Slider("Abstand", "raidframes", "spacing", 0, 10, 1, 2, ApplyRaidFrames)
    P:Slider("Gruppen-Abstand", "raidframes", "groupSpacing", 0, 30, 2, 8, ApplyRaidFrames)
    P:Segmented("Wachstumsrichtung", "raidframes", "growthDirection", {
        { value = "DOWN", label = "Unten" }, { value = "UP", label = "Oben" },
        { value = "LEFT", label = "Links" }, { value = "RIGHT", label = "Rechts" },
    }, "DOWN", ApplyRaidFrames)
    P:Segmented("Gruppen-Richtung", "raidframes", "groupDirection", {
        { value = "RIGHT", label = "Rechts" }, { value = "LEFT", label = "Links" },
        { value = "DOWN", label = "Unten" }, { value = "UP", label = "Oben" },
    }, "RIGHT", ApplyRaidFrames)
    P:Segmented("Sortierung", "raidframes", "sortBy", {
        { value = "GROUP", label = "Gruppe" }, { value = "NAME", label = "Name" },
        { value = "ROLE", label = "Rolle" },
    }, "GROUP", function()
        if JugoUI.RaidFrames and JugoUI.RaidFrames.UpdateVisibility then
            JugoUI.RaidFrames:UpdateVisibility()
        end
    end)

    P:Header("Aussehen")
    P:Slider("Namens-Größe", "raidframes", "nameSize", 8, 16, 1, 11, ApplyRaidFrames)
    P:Slider("HP-Text-Größe", "raidframes", "healthSize", 8, 14, 1, 10, ApplyRaidFrames)
    P:Toggle("Klassenfarben-HP", "raidframes", "classColorHealth", true, "Lebensbalken in Klassenfarbe", ApplyRaidFrames)
    P:Toggle("Power-Bar zeigen", "raidframes", "showPowerBar", true, "Mana/Energie-Balken", ApplyRaidFrames)
    P:Slider("Power-Bar-Höhe", "raidframes", "powerBarHeight", 2, 10, 1, 4, ApplyRaidFrames)
    P:Toggle("Namen zeigen", "raidframes", "showName", true, "Einheitennamen anzeigen", ApplyRaidFrames)
    P:Segmented("HP-Text", "raidframes", "healthTextMode", {
        { value = "PERCENT", label = "Prozent" }, { value = "DEFICIT", label = "Defizit" }, { value = "NONE", label = "Aus" },
    }, "PERCENT", ApplyRaidFrames)
    P:Toggle("Heilungs-Vorschau", "raidframes", "showIncomingHeals", true, "Eingehende Heilung auf dem Lebensbalken", ApplyRaidFrames)
    P:Toggle("Ziel hervorheben", "raidframes", "showTargetHighlight", true, "Rahmen um das Frame deines Ziels", ApplyRaidFrames)
    P:Toggle("Pets zeigen", "raidframes", "showPets", false, "Eigene Frames für Begleiter der Gruppe", ApplyRaidFrames)
    P:Toggle("Power-Bar nur bei Heilern", "raidframes", "healerPowerBarOnly", false, "Mana-Balken nur für Heiler", ApplyRaidFrames)

    P:Header("Symbole")
    P:Toggle("Rollen-Icon", "raidframes", "showRoleIcon", true, "Tank/Heiler/DPS-Symbol", ApplyRaidFrames)
    P:Toggle("Anführer-Icon", "raidframes", "showLeaderIcon", true, "Party-/Raid-Leiter-Symbol", ApplyRaidFrames)
    P:Toggle("Raid-Marker", "raidframes", "showRaidTarget", true, "Totenkopf, Kreuz usw.", ApplyRaidFrames)
    P:Toggle("Bereitschaftsprüfung", "raidframes", "showReadyCheck", true, "Ready-Check-Symbole", ApplyRaidFrames)
    P:Toggle("Bedrohung", "raidframes", "showThreat", true, "Einheiten mit Aggro hervorheben", ApplyRaidFrames)

    P:Header("Auren")
    P:Toggle("Debuffs zeigen", "raidframes", "showDebuffs", true, "Debuffs auf den Frames", ApplyRaidFrames)
    P:Toggle("Nur bannbare Debuffs", "raidframes", "showDispellableOnly", true, "AUS = alle Debuffs zeigen. AN = nur die, die deine Klasse entfernen kann", ApplyRaidFrames)
    P:Slider("Max. Debuffs", "raidframes", "maxDebuffs", 1, 8, 1, 3, ApplyRaidFrames)
    P:Slider("Debuff-Größe", "raidframes", "debuffSize", 12, 28, 2, 18, ApplyRaidFrames)

    P:Toggle("Buffs zeigen", "raidframes", "showBuffs", false, "Buffs auf den Frames anzeigen", ApplyRaidFrames)
    P:Toggle("Alle Buffs zeigen", "raidframes", "showAllBuffs", false, "AUS = gefiltert (siehe unten). AN = jeder Buff", ApplyRaidFrames)
    P:Toggle("Nur wichtige Buffs", "raidframes", "showImportantBuffsOnly", true, "Nur Defensiv-/Externals-Liste. AUS = alle Buffs von dir selbst", ApplyRaidFrames)
    P:Slider("Max. Buffs", "raidframes", "maxBuffs", 1, 8, 1, 4, ApplyRaidFrames)
    P:Slider("Buff-Größe", "raidframes", "buffSize", 12, 28, 2, 18, ApplyRaidFrames)

    P:Toggle("Dispellbares hervorheben", "raidframes", "showDispellable", true, "Frame einfärben, wenn ein für dich bannbarer Debuff aktiv ist", ApplyRaidFrames)
    P:Toggle("CC-Overlay (PvP)", "raidframes", "showCC", true, "Großes CC-Icon mittig, wenn ein Mitspieler im CC ist", ApplyRaidFrames)
    P:Slider("CC-Icon-Größe", "raidframes", "ccSize", 18, 40, 2, 26, ApplyRaidFrames)

    P:Header("Gruppen-Cooldowns")
    P:Desc("Wichtige Defensiv-/Immunitäts-/Utility-CDs der Mitspieler auf deren Raidframe. Nur in kleinen Gruppen (max. 10), nicht in großen Raids.")
    local function ApplyPartyCD()
        if JugoUI.PartyCooldowns then JugoUI.PartyCooldowns:ApplySettings() end
    end
    P:Toggle("Gruppen-CDs zeigen", "raidframes", "showPartyCooldowns", true, "CD-Icons der Mitspieler auf deren Raidframe", ApplyPartyCD)
    P:Slider("Gruppen-CD-Größe", "raidframes", "partyCDSize", 12, 28, 2, 18, ApplyPartyCD)
    P:Slider("Max. Gruppengröße", "raidframes", "partyCDMax", 5, 10, 1, 10, ApplyPartyCD)

    P:Header("Reichweite & Faden")
    P:Toggle("Reichweiten-Check", "raidframes", "rangeCheck", true, "Einheiten außer Reichweite ausblenden", ApplyRaidFrames)
    P:Slider("Deckkraft außer Reichweite", "raidframes", "rangeAlpha", 0.1, 1, 0.05, 0.4, ApplyRaidFrames)

    P:Header("Position")
    P:Button("Frames verschieben", function()
        if JugoUI.RaidFrames then
            JugoUI.RaidFrames:ToggleAnchor()
        end
    end)
end)

Config:RegisterPanel("castbar", function(P)
    -- Real-time update function for CastBar module
    local function UpdateCastBar()
        if JugoUI.CastBar and JugoUI.CastBar.ApplySettings then
            JugoUI.CastBar:ApplySettings()
        end
    end

    P:Header("Player-Castbar")
    P:Slider("Breite", "castbar", "playerWidth", 150, 450, 10, 320, UpdateCastBar)
    P:Slider("Höhe", "castbar", "playerHeight", 14, 50, 1, 32, UpdateCastBar)
    P:Toggle("Icon zeigen", "castbar", "playerIcon", true, "Spell-Icon anzeigen", UpdateCastBar)
    P:Toggle("Timer zeigen", "castbar", "playerTimer", true, "Restliche Cast-Zeit anzeigen", UpdateCastBar)

    P:Header("Target-Castbar")
    P:Slider("Breite", "castbar", "targetWidth", 100, 400, 10, 200, UpdateCastBar)
    P:Slider("Höhe", "castbar", "targetHeight", 12, 40, 1, 22, UpdateCastBar)
    P:Toggle("Icon zeigen", "castbar", "targetIcon", true, "Spell-Icon anzeigen", UpdateCastBar)
    P:Toggle("Timer zeigen", "castbar", "targetTimer", true, "Restliche Cast-Zeit anzeigen", UpdateCastBar)

    P:Header("Focus-Castbar")
    P:Slider("Breite", "castbar", "focusWidth", 100, 400, 10, 200, UpdateCastBar)
    P:Slider("Höhe", "castbar", "focusHeight", 12, 40, 1, 20, UpdateCastBar)
    P:Toggle("Icon zeigen", "castbar", "focusIcon", true, "Spell-Icon anzeigen", UpdateCastBar)
    P:Toggle("Timer zeigen", "castbar", "focusTimer", true, "Restliche Cast-Zeit anzeigen", UpdateCastBar)

    P:Header("Allgemein")
    P:Toggle("Spark-Effekt", "castbar", "showSpark", true, "Animierter Funke an der Bar-Kante", UpdateCastBar)
    P:Toggle("Interrupt-Alarm-Glow", "castbar", "castGlow", true, "Unterbrechbare Gegner-Casts pulsieren orange (Target/Focus)", UpdateCastBar)
    P:Toggle("Latenz-Zone (Player)", "castbar", "latencyZone", true, "Roter Streifen am Bar-Ende = dein Ping-Fenster zum Vorcasten", UpdateCastBar)
    P:Toggle("Interrupt-Feedback", "castbar", "interruptFlash", true, "Bar blinkt rot mit 'Unterbrochen', wenn ein Cast gekickt wird", UpdateCastBar)
    P:Toggle("Kanal-Ticks", "castbar", "castTicks", true, "Tick-Markierungen auf Kanal-Zaubern (Mind Flay, Penance … - durch Haste/Talente ungenau)", UpdateCastBar)

    P:Header("Position")
    P:Desc("Entsperren zum Verschieben der Castbars, danach wieder sperren.")

    P:Button("Castbars entsperren", function()
        if JugoUI.CastBar and JugoUI.CastBar.Unlock then
            JugoUI.CastBar:Unlock()
        end
    end)

    P:Button("Castbars sperren", function()
        if JugoUI.CastBar and JugoUI.CastBar.Lock then
            JugoUI.CastBar:Lock()
        end
    end)

    P:Button("Positionen zurücksetzen", function()
        if JugoUI.CastBar and JugoUI.CastBar.ResetPositions then
            JugoUI.CastBar:ResetPositions()
        end
    end)
end)

Config:RegisterPanel("actionbars", function(P)
    -- Realtime update callback
    local function ApplyActionBars()
        if JugoUI.ActionBars and JugoUI.ActionBars.ApplySettings then
            JugoUI.ActionBars:ApplySettings()
        end
    end

    local function ApplyCustomBars()
        if JugoUI.CustomBars and JugoUI.CustomBars.ApplySettings then
            JugoUI.CustomBars:ApplySettings()
        end
    end

    P:Header("Eigene Actionbars")

    P:Desc("Komplett eigene Bars (ersetzen Blizzard, mit Paging/Formen/Keybinds). Positionen speichert JugoUI selbst.")

    P:Toggle("Eigene Actionbars aktivieren", "custombars", "enabled", true, "JugoUI-Bars statt Blizzard-Bars", ApplyCustomBars)
    P:Toggle("Bar 1 (Hauptleiste)", "custombars", "bar1", true, nil, ApplyCustomBars)
    P:Toggle("Bar 2 (unten links)", "custombars", "bar2", true, nil, ApplyCustomBars)
    P:Toggle("Bar 3 (unten rechts)", "custombars", "bar3", true, nil, ApplyCustomBars)
    P:Toggle("Bar 4 (= Aktionsleiste 4, rechts)", "custombars", "bar4", true, nil, ApplyCustomBars)
    P:Toggle("Bar 5 (= Aktionsleiste 5, rechts)", "custombars", "bar5", true, nil, ApplyCustomBars)
    P:Toggle("Questlog weicht Bars aus", "custombars", "moveTracker", true, "Schiebt 'Alle Ziele' links neben Bar 4/5", ApplyCustomBars)
    P:Toggle("Leere Slots + Keybinds zeigen", "custombars", "showEmpty", true, "Leere Buttons mit Tastenbelegung wie bei Blizzard", ApplyCustomBars)
    P:Toggle("Proc-Glow", "custombars", "procGlow", true, "Leuchten auf Buttons, wenn ein Zauber proct/aktivierbar wird", ApplyCustomBars)
    P:Toggle("Reichweiten-Anzeige", "custombars", "rangeIndicator", true, "Buttons rot einfärben, wenn das Ziel außer Reichweite ist", ApplyCustomBars)
    P:Slider("Button-Größe", "custombars", "size", 24, 56, 2, 38, ApplyCustomBars)
    P:Slider("Abstand", "custombars", "spacing", 0, 12, 1, 4, ApplyCustomBars)
    P:Button("Bars entsperren", function()
        if JugoUI.CustomBars then JugoUI.CustomBars:Unlock() end
    end)
    P:Button("Bars sperren", function()
        if JugoUI.CustomBars then JugoUI.CustomBars:Lock() end
    end)
    P:Button("Schnell-Tastenbelegung", function()
        if InCombatLockdown() then
            print("|cffff5555JugoUI:|r Quick Keybinds geht nicht im Kampf.")
            return
        end
        if QuickKeybindFrame then
            if JugoUI.Config and JugoUI.Config.frame and JugoUI.Config.frame.Hide then
                JugoUI.Config.frame:Hide()
            end
            QuickKeybindFrame:Show()
            print("|cff00ff00JugoUI:|r Quick-Keybind-Modus: Maus über einen Button + Taste drücken. ESC zum Beenden.")
        else
            print("|cffff5555JugoUI:|r Quick-Keybind-Frame nicht verfügbar.")
        end
    end)

    P:Header("Haltungs- & Begleiter-Leiste")

    P:Desc("Haltungs-/Begleiter-Leiste auf JugoUI-Haltern: über 'Bars entsperren' frei verschiebbar (Positionen werden gespeichert).")

    P:Slider("Größe Haltungs-Leiste", "actionbars", "stanceSize", 20, 50, 2, 30, ApplyActionBars)
    P:Slider("Größe Begleiter-Leiste", "actionbars", "petSize", 20, 50, 2, 30, ApplyActionBars)
end)

Config:RegisterPanel("buffs", function(P)
    -- Real-time update function for Blizzard buffs
    local function UpdateBuffs()
        if JugoUI.Buffs and JugoUI.Buffs.ApplySettings then
            JugoUI.Buffs:ApplySettings()
        end
    end

    -- Real-time update function for unit frame auras
    local function UpdateUnitFrameAuras()
        if JugoUI.UnitFrames and JugoUI.UnitFrames.ApplySettings then
            JugoUI.UnitFrames:ApplySettings()
        end
        if JugoUI.UnitFrames and JugoUI.UnitFrames.UpdateAllFrames then
            JugoUI.UnitFrames:UpdateAllFrames()
        end
    end

    -- =========================
    -- JUGOUI BUFF DISPLAY (PlayerBuffs) -- this is what is actually on screen
    -- =========================
    local function ApplyPlayerBuffs()
        if JugoUI.PlayerBuffs and JugoUI.PlayerBuffs.ApplySettings then
            JugoUI.PlayerBuffs:ApplySettings()
        end
    end

    P:Header("JugoUI Buff-Anzeige (oben rechts)")
    P:Desc("Die eigenen Buff-/Debuff-Frames von JugoUI. Zum Verschieben unten 'Buff-/Debuff-Frames entsperren' klicken und ziehen.")
    P:Toggle("Buff-Anzeige aktiv", "playerBuffs", "enabled", true, "Aus = JugoUI zeigt keine eigenen Buffs mehr")
    P:Toggle("Bei 'Aus' auch Blizzard-Buffs ausblenden", "playerBuffs", "hideBlizzardWhenOff", false, "Wenn die Buff-Anzeige aus ist, trotzdem gar keine Buffs oben rechts zeigen - fuer Spieler, die ihre Buffs am Unit-Frame haben")

    P:Slider("Buff-Icongröße", "playerBuffs", "buffSize", 16, 64, 1, 32, ApplyPlayerBuffs)
    P:Slider("Buffs pro Reihe", "playerBuffs", "buffsPerRow", 4, 20, 1, 12, ApplyPlayerBuffs)
    P:Toggle("Buff-Dauer anzeigen", "playerBuffs", "showBuffDurations", true, "Countdown auf den Buff-Icons", ApplyPlayerBuffs)
    P:Segmented("Buff-Wachstumsrichtung", "playerBuffs", "buffGrowth", {
        { value = "LEFT", label = "Links" }, { value = "RIGHT", label = "Rechts" },
    }, "LEFT", ApplyPlayerBuffs)

    P:Slider("Debuff-Icongröße", "playerBuffs", "debuffSize", 16, 64, 1, 36, ApplyPlayerBuffs)
    P:Slider("Debuffs pro Reihe", "playerBuffs", "debuffsPerRow", 4, 20, 1, 8, ApplyPlayerBuffs)
    P:Toggle("Debuff-Dauer anzeigen", "playerBuffs", "showDebuffDurations", true, "Countdown auf den Debuff-Icons", ApplyPlayerBuffs)
    P:Segmented("Debuff-Wachstumsrichtung", "playerBuffs", "debuffGrowth", {
        { value = "LEFT", label = "Links" }, { value = "RIGHT", label = "Rechts" },
    }, "LEFT", ApplyPlayerBuffs)

    P:Button("Buff-Position zurücksetzen", function()
        local m = JugoUI.PlayerBuffs
        if m and m.ResetPosition then m:ResetPosition() end
    end)

    -- =========================
    -- BLIZZARD BUFF/DEBUFF FRAMES
    -- =========================
    P:Header("Blizzard Buff-Frame (oben rechts)")
    P:Desc("Gilt nur, wenn die JugoUI-Buff-Anzeige oben AUS ist - dann stylt JugoUI Blizzards eigenen Buff-Frame.")
    P:Slider("Buff-Skalierung (%)", "buffs", "buffScale", 50, 150, 5, 100, UpdateBuffs)
    P:Slider("Buff-Icongröße", "buffs", "buffSize", 20, 50, 1, 32, UpdateBuffs)
    P:Toggle("Blizzard-Buffs stylen", "buffs", "styleBlizzard", true, "JugoUI-Look auf Buffs anwenden", UpdateBuffs)

    P:Header("Blizzard Debuff-Frame")
    P:Slider("Debuff-Skalierung (%)", "buffs", "debuffScale", 50, 150, 5, 100, UpdateBuffs)
    P:Slider("Debuff-Icongröße", "buffs", "debuffSize", 20, 50, 1, 32, UpdateBuffs)

    -- Private Auras (12.0 hidden encounter auras)
    P:Header("Private Auras (Encounter)")
    P:Desc("Blizzards verdeckte Encounter-Auren (M+/Raid) an eigene Slots ankern. Über 'Unlock All' verschiebbar.")
    local function ApplyPA()
        if JugoUI.PrivateAuras and JugoUI.PrivateAuras.ApplySettings then JugoUI.PrivateAuras:ApplySettings() end
    end
    P:Toggle("Private Auras zeigen", "privateauras", "enabled", true, "Verdeckte Encounter-Auren des Spielers anzeigen (offizielle 12.0-API)", ApplyPA)
    P:Slider("Private-Aura-Größe", "privateauras", "size", 20, 48, 2, 32, ApplyPA)

    P:Button("Buff-/Debuff-Frames entsperren", function()
        local m = JugoUI.PlayerBuffs or JugoUI.Buffs
        if m and m.Unlock then m:Unlock() end
    end)
    P:Button("Buff-/Debuff-Frames sperren", function()
        local m = JugoUI.PlayerBuffs or JugoUI.Buffs
        if m and m.Lock then m:Lock() end
    end)

    P:Header("Bereichsgröße (Mover)")
    P:Slider("Buff-Bereich Breite", "buffs", "buffMoverWidth", 100, 600, 10, 320, UpdateBuffs)
    P:Slider("Buff-Bereich Höhe", "buffs", "buffMoverHeight", 50, 300, 10, 100, UpdateBuffs)
    P:Slider("Debuff-Bereich Breite", "buffs", "debuffMoverWidth", 100, 600, 10, 320, UpdateBuffs)
    P:Slider("Debuff-Bereich Höhe", "buffs", "debuffMoverHeight", 50, 200, 10, 60, UpdateBuffs)
    P:Toggle("Auras auf Bereich begrenzen", "buffs", "clipToBounds", false, "Auras ausblenden, die über den Bereich hinausragen", UpdateBuffs)

    -- =========================
    -- UNIT FRAME AURAS
    -- =========================
    P:Header("Unit-Frame-Auras (Player/Target/Focus)")

    P:Desc("Auras direkt auf den Unit-Frames. Jede Gruppe kann separat verschoben werden.")

    -- Player Frame Auras
    P:Header("Player-Frame Auras")
    P:Toggle("Player-Buffs zeigen", "unitframes", "showPlayerBuffs", true, "Buffs über dem Player-Frame zeigen", UpdateUnitFrameAuras)
    P:Toggle("Player-Debuffs zeigen", "unitframes", "showPlayerDebuffs", true, "Debuffs über dem Player-Frame zeigen", UpdateUnitFrameAuras)
    P:Slider("Player Buff-Größe", "unitframes", "playerBuffSize", 14, 32, 1, 20, UpdateUnitFrameAuras)
    P:Slider("Player Debuff-Größe", "unitframes", "playerDebuffSize", 14, 32, 1, 22, UpdateUnitFrameAuras)
    P:Slider("Player Auras pro Reihe", "unitframes", "playerAurasPerRow", 4, 12, 1, 7, UpdateUnitFrameAuras)

    -- Target Frame Auras
    P:Header("Target-Frame Auras")
    P:Toggle("Target-Buffs zeigen", "unitframes", "showTargetBuffs", true, "Buffs/HoTs auf dem Ziel zeigen", UpdateUnitFrameAuras)
    P:Toggle("Target-Debuffs zeigen", "unitframes", "showTargetDebuffs", true, "Debuffs/DoTs auf dem Ziel zeigen", UpdateUnitFrameAuras)
    P:Slider("Target Buff-Größe", "unitframes", "targetBuffSize", 16, 36, 1, 20, UpdateUnitFrameAuras)
    P:Slider("Target Debuff-Größe", "unitframes", "targetDebuffSize", 16, 36, 1, 26, UpdateUnitFrameAuras)
    P:Slider("Target Auras pro Reihe", "unitframes", "targetAurasPerRow", 4, 12, 1, 8, UpdateUnitFrameAuras)
    P:Slider("Max. Target-Buffs", "unitframes", "maxTargetBuffs", 4, 32, 1, 16, UpdateUnitFrameAuras)
    P:Slider("Max. Target-Debuffs", "unitframes", "maxTargetDebuffs", 4, 32, 1, 16, UpdateUnitFrameAuras)

    -- Focus Frame Auras
    P:Header("Focus-Frame Auras")
    P:Toggle("Focus-Buffs zeigen", "unitframes", "showFocusBuffs", true, "Buffs/HoTs auf dem Fokus zeigen", UpdateUnitFrameAuras)
    P:Toggle("Focus-Debuffs zeigen", "unitframes", "showFocusDebuffs", true, "Debuffs/DoTs auf dem Fokus zeigen", UpdateUnitFrameAuras)
    P:Slider("Focus Buff-Größe", "unitframes", "focusBuffSize", 14, 32, 1, 20, UpdateUnitFrameAuras)
    P:Slider("Focus Debuff-Größe", "unitframes", "focusDebuffSize", 14, 32, 1, 21, UpdateUnitFrameAuras)
    P:Slider("Focus Auras pro Reihe", "unitframes", "focusAurasPerRow", 4, 10, 1, 8, UpdateUnitFrameAuras)
    P:Slider("Max. Focus-Buffs", "unitframes", "maxFocusBuffs", 4, 16, 1, 8, UpdateUnitFrameAuras)
    P:Slider("Max. Focus-Debuffs", "unitframes", "maxFocusDebuffs", 4, 16, 1, 8, UpdateUnitFrameAuras)

    -- Debuff source filter (Target + Focus)
    P:Header("Debuff-Filter (Target/Focus)")
    P:Toggle("Nur eigene Debuffs/DoTs", "unitframes", "ownDebuffsOnly", false, "Zeigt am Ziel/Fokus nur Debuffs und DoTs, die DU (bzw. dein Pet) gecastet hast - blendet die von anderen Spielern in Gruppe/Raid/Welt aus", UpdateUnitFrameAuras)

    -- Aura filter lists (by spellID)
    P:Header("Aura-Filter (SpellID-Liste)")
    P:Desc("'Blocklist' versteckt gelistete Auren, 'Whitelist' zeigt NUR gelistete. SpellID unten eingeben und hinzufügen. In Arena/M+ sind manche SpellIDs secret und nicht filterbar.")
    P:Dropdown("Filter-Modus", "unitframes", "auraFilterMode", { "off", "block", "allow" }, "off", UpdateUnitFrameAuras)

    -- spellID input; the buttons add it to the block / allow list
    local filterBox
    P:Custom(30, function(row)
        filterBox = CreateFrame("EditBox", nil, row, "BackdropTemplate")
        filterBox:SetSize(100, 22)
        filterBox:SetPoint("TOPLEFT", 12, -4)
        filterBox:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = JugoUI.Px(1) })
        filterBox:SetBackdropColor(0.05, 0.05, 0.07, 0.9)
        filterBox:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
        filterBox:SetFontObject(ChatFontNormal)
        filterBox:SetTextInsets(6, 6, 0, 0)
        filterBox:SetAutoFocus(false)
        filterBox:SetNumeric(true)
        filterBox:SetMaxLetters(9)
        filterBox:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
        local hint = row:CreateFontString(nil, "OVERLAY")
        hint:SetFont("Fonts/FRIZQT__.TTF", 10, "")
        hint:SetPoint("LEFT", filterBox, "RIGHT", 8, 0)
        hint:SetText("SpellID")
        hint:SetTextColor(0.6, 0.6, 0.65)
    end)

    local function AddTo(listKey)
        local id = tonumber(filterBox:GetText())
        if not id or id <= 0 then return end
        local uf = JugoUI.db.profile.unitframes
        uf[listKey] = uf[listKey] or {}
        uf[listKey][id] = true
        filterBox:SetText("")
        filterBox:ClearFocus()
        UpdateUnitFrameAuras()
    end
    P:Button("Zur Blocklist", function() AddTo("auraBlock") end)
    P:Button("Zur Whitelist", function() AddTo("auraAllow") end)
    P:Button("Filter-Listen leeren", function()
        local uf = JugoUI.db.profile.unitframes
        uf.auraBlock, uf.auraAllow = {}, {}
        UpdateUnitFrameAuras()
    end)
    -- Unit Frame Aura Position Controls
    P:Header("Aura-Positionen")

    P:Desc("Entsperren zum Verschieben der Aura-Container der Unit-Frames.")

    P:Button("Unit-Frame-Auras entsperren", function()
        if JugoUI.UnitFrames and JugoUI.UnitFrames.UnlockAuras then
            JugoUI.UnitFrames:UnlockAuras()
        end
    end)

    P:Button("Unit-Frame-Auras sperren", function()
        if JugoUI.UnitFrames and JugoUI.UnitFrames.LockAuras then
            JugoUI.UnitFrames:LockAuras()
        end
    end)

    P:Button("Aura-Positionen zurücksetzen", function()
        if JugoUI.UnitFrames and JugoUI.UnitFrames.ResetAuraPositions then
            JugoUI.UnitFrames:ResetAuraPositions()
        end
    end)

    -- =========================
    -- UNLOCK/LOCK ALL
    -- =========================
    P:Header("Schnell-Aktionen")

    P:Button("Alle Buffs/Auras entsperren", function()
        if JugoUI.Buffs and JugoUI.Buffs.UnlockAll then
            JugoUI.Buffs:UnlockAll()
        end
    end)

    P:Button("Alle Buffs/Auras sperren", function()
        if JugoUI.Buffs and JugoUI.Buffs.LockAll then
            JugoUI.Buffs:LockAll()
        end
    end)

    P:Button("Alle Positionen zurücksetzen", function()
        if JugoUI.Buffs and JugoUI.Buffs.ResetAll then
            JugoUI.Buffs:ResetAll()
        end
    end)
end)

Config:RegisterPanel("nameplates", function(P)
    -- Callback for real-time updates
    local function ApplyNameplates()
        if JugoUI.Nameplates and JugoUI.Nameplates.ApplySettings then
            JugoUI.Nameplates:ApplySettings()
        end
    end

    P:Header("Größe & Skalierung")
    P:Slider("Breite", "nameplates", "width", 80, 180, 5, 80, ApplyNameplates)
    P:Slider("Höhe", "nameplates", "height", 4, 16, 1, 4, ApplyNameplates)
    P:Slider("Ziel-Skalierung", "nameplates", "targetScale", 1, 1.5, 0.05, 1.15, ApplyNameplates)
    P:Slider("Schriftgröße", "nameplates", "fontSize", 6, 14, 1, 7, ApplyNameplates)

    P:Header("Anzeige-Optionen")
    P:Toggle("Name zeigen", "nameplates", "showName", true, nil, ApplyNameplates)
    P:Toggle("Leben % zeigen", "nameplates", "showHealth", true, nil, ApplyNameplates)
    P:Toggle("Castbar zeigen", "nameplates", "showCastBar", true, nil, ApplyNameplates)
    P:Toggle("Interrupt-Puls auf Castbar", "nameplates", "castAlert", true, "Kickbare Casts pulsieren orange, gesperrte zeigen ein Schild", ApplyNameplates)
    P:Toggle("Target-Hervorhebung", "nameplates", "targetEmphasis", true, "Akzent-Glow auf der Plate deines Ziels", ApplyNameplates)
    P:Toggle("Ziel-Pfeile", "nameplates", "targetArrows", true, "Pfeile > < zeigen auf die Plate deines Ziels", ApplyNameplates)
    P:Toggle("Nicht-Ziele abdunkeln", "nameplates", "dimNonTargets", true, "Andere Plates auf 70% Alpha, solange du ein Ziel hast", ApplyNameplates)
    P:Toggle("Execute-Range-Glow", "nameplates", "executeGlow", true, "Roter Glow auf der Plate, wenn der Gegner in Execute-Reichweite ist", ApplyNameplates)
    P:Slider("Execute-Schwelle %", "nameplates", "executePct", 10, 35, 5, 20, ApplyNameplates)
    P:Toggle("Focus-Markierung", "nameplates", "focusHighlight", true, "Lila Rahmen auf der Plate deines Focus", ApplyNameplates)
    P:Toggle("Cast-Icon zeigen", "nameplates", "showCastIcon", true, "Spell-Icon auf der Castbar zeigen", ApplyNameplates)
    P:Toggle("CC-Icons zeigen", "nameplates", "showCC", true, "Crowd-Control-Debuffs zeigen", ApplyNameplates)
    P:Toggle("Bedrohung % zeigen", "nameplates", "showThreatPercent", true, "Bedrohungs-Prozentwert anzeigen", ApplyNameplates)
    P:Toggle("Klassenfarben nutzen", "nameplates", "classColors", true, "Spieler-Nameplates nach Klasse färben", ApplyNameplates)
    P:Toggle("Bedrohungsfarben nutzen", "nameplates", "threatColors", true, "Färbung nach Bedrohungsstufe", ApplyNameplates)

    P:Header("Verhalten")
    P:Toggle("Smart Stacking", "nameplates", "stacking", true, "Plates stapeln sauber mit Abstand statt sich zu überdecken", ApplyNameplates)
    P:Slider("Stack-Abstand horizontal", "nameplates", "stackOverlapH", 0.6, 1.6, 0.05, 1.0, ApplyNameplates)
    P:Slider("Stack-Abstand vertikal", "nameplates", "stackOverlapV", 1.0, 3.0, 0.1, 2.2, ApplyNameplates)
    P:Slider("Stack-Geschwindigkeit", "nameplates", "stackSpeed", 0.02, 0.2, 0.01, 0.08, ApplyNameplates)
    P:Toggle("Nur CC anzeigen (statt DoTs)", "nameplates", "ccOnly", false, "Auf den Plates nur Crowd Control zeigen, keine DoTs", ApplyNameplates)
    P:Toggle("Quest-Symbole (!/?)", "nameplates", "questIcons", true, "Quest-Mobs mit ! markieren, ? wenn Ziel erfüllt", ApplyNameplates)
    P:Toggle("Am Bildschirmrand klemmen", "nameplates", "clampTop", false, "AUS = Plates verdecken keine Quest-! / NPC-Symbole mehr oben", ApplyNameplates)
    P:Slider("Max. Distanz", "nameplates", "maxDistance", 20, 60, 5, 60, ApplyNameplates)

    P:Header("PvP")
    P:Toggle("Arena-Nummern", "nameplates", "arenaNumbers", true, "Zeigt 1/2/3 neben dem Namen der Arena-Gegner", ApplyNameplates)
    P:Toggle("Healer-Icon", "nameplates", "healerIcon", true, "Kreuz-Symbol auf gegnerischen Heiler-Nameplates (Arena)", ApplyNameplates)

    P:Header("DoT-Anzeige")
    P:Toggle("DoTs zeigen", "nameplates", "showDots", true, "Debuffs auf Zielen zeigen", ApplyNameplates)
    P:Toggle("Nur eigene DoTs", "nameplates", "ownDotsOnly", true, "Nur von dir gecastete Debuffs zeigen (aus = alle Debuffs)", ApplyNameplates)
    P:Slider("DoT-Icongröße", "nameplates", "dotSize", 12, 32, 2, 18, ApplyNameplates)
    P:Slider("Max. DoTs", "nameplates", "maxDots", 1, 8, 1, 6, ApplyNameplates)

    P:Header("Einheiten-Sichtbarkeit")
    P:Toggle("Gegner zeigen", "nameplates", "showEnemies", true, "Feindliche Einheiten zeigen", ApplyNameplates)
    P:Toggle("Verbündete zeigen", "nameplates", "showFriendly", true, "Freundliche Spieler/NPCs zeigen", ApplyNameplates)
    P:Toggle("Neutrale zeigen", "nameplates", "showNeutral", true, "Neutrale NPCs zeigen", ApplyNameplates)

    P:Header("Fraktions-Sichtbarkeit")
    P:Toggle("Allianz zeigen", "nameplates", "showAlliance", true, "Allianz-Spieler zeigen", ApplyNameplates)
    P:Toggle("Horde zeigen", "nameplates", "showHorde", true, "Horde-Spieler zeigen", ApplyNameplates)

    P:Header("Content-Sichtbarkeit")
    P:Toggle("In PvP zeigen", "nameplates", "showInPvP", true, "Schlachtfelder & Arenen", ApplyNameplates)
    P:Toggle("In PvE zeigen", "nameplates", "showInPvE", true, "Offene Welt", ApplyNameplates)
    P:Toggle("In Dungeons zeigen", "nameplates", "showInDungeon", true, "5-Spieler-Dungeons", ApplyNameplates)
    P:Toggle("In Schlachtzügen zeigen", "nameplates", "showInRaid", true, "Raid-Instanzen", ApplyNameplates)
end)

Config:RegisterPanel("fct", function(P)
    local function ApplyCF()
        if JugoUI.CombatFeedback and JugoUI.CombatFeedback.ApplySettings then
            JugoUI.CombatFeedback:ApplySettings()
        end
    end

    P:Header("Combat-Feedback (TukUI-Stil)")
    P:Desc("Schaden, den DU einsteckst, + Heilung auf dir schweben ueber deinem Player-Frame (Fountain-Animation, Schulfarben). Ausgeteilter Schaden ist auf 12.0.7 nicht moeglich (Combat-Log fuer Addons gesperrt).")
    P:Toggle("Combat-Feedback aktivieren", "combatfeedback", "enabled", true, "Eingehenden Schaden/Heilung ueber dem Player-Frame anzeigen (Reload nach Aenderung empfohlen)", ApplyCF)
    P:Toggle("Zahlen abkürzen", "combatfeedback", "abbreviate", true, "1.2k statt 1234", ApplyCF)
    P:Slider("Schriftgröße", "combatfeedback", "fontSize", 14, 40, 1, 20, ApplyCF)
    P:Slider("Skalierung", "combatfeedback", "scale", 0.5, 2.0, 0.1, 1.0, ApplyCF)

    P:Header("Position")
    P:Button("Entsperren", function() Config.Call("CombatFeedback", "Unlock") end)
    P:Button("Sperren", function() Config.Call("CombatFeedback", "Lock") end)
end)
