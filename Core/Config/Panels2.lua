-- JugoUI Config -- panels: chat, minimap, tooltip, bags, xp bar, skins, quality of life
-- Each panel is a builder function; see Kit.lua for the widgets it can use.

local ADDON_NAME, JugoUI = ...
local Config = JugoUI.Config

Config:RegisterPanel("chat", function(P)
    -- Real-time update function
    local function UpdateChatRealtime()
        if JugoUI.Chat and JugoUI.Chat.ApplySettings then
            JugoUI.Chat:ApplySettings()
        end
    end

    -- Build font list from JugoUI.Media.fontList
    local fontNames = {}
    if JugoUI.Media and JugoUI.Media.fontList then
        for _, fontInfo in ipairs(JugoUI.Media.fontList) do
            table.insert(fontNames, fontInfo.name)
        end
    else
        fontNames = {"Friz Quadrata (Default)", "Arial Narrow", "Morpheus", "Skurri", "2002"}
    end

    P:Header("Darstellung")
    P:Slider("Schriftgröße", "chat", "fontSize", 10, 22, 1, 12, UpdateChatRealtime)
    P:Slider("Hintergrund-Deckkraft", "chat", "bgAlpha", 0, 1, 0.05, 0.85, UpdateChatRealtime)
    P:Slider("Zeilenabstand", "chat", "messageSpacing", 0, 12, 1, 4, UpdateChatRealtime)
    P:Toggle("JugoUI-Wasserzeichen", "chat", "watermark", false, "Dezentes Logo unten rechts im Chat", UpdateChatRealtime)

    P:Header("Text & Farben")
    P:Toggle("Klassenfarben in Namen", "chat", "classColors", true, "Spielernamen in Klassenfarbe anzeigen", UpdateChatRealtime)
    P:Toggle("Zeitstempel zeigen", "chat", "timestamps", true, "HH:MM | vor jeder Nachricht", UpdateChatRealtime)
    P:Toggle("URL-Erkennung", "chat", "urlLinks", true, "URLs anklickbar machen (Klick zum Kopieren)", UpdateChatRealtime)
end)

Config:RegisterPanel("minimap", function(P)
    local function UpdateMinimapRealtime() Config.Call("Minimap", "ApplySettings") end

    P:Header("Skalierung")
    P:Slider("Skalierung", "minimap", "scale", 0.5, 1.5, 0.05, 1.05, UpdateMinimapRealtime)

    P:Header("Rahmen")
    P:Toggle("Rahmen ausblenden", "minimap", "hideBorder", false, nil, UpdateMinimapRealtime)

    P:Header("Info-Anzeige")
    P:Toggle("Uhr zeigen", "minimap", "showClock", true, "Spielzeit anzeigen", UpdateMinimapRealtime)
    P:Toggle("Zonentext zeigen", "minimap", "showZone", true, "Zonenname über der Minimap", UpdateMinimapRealtime)
    P:Toggle("Koordinaten zeigen", "minimap", "showCoords", true, "Spielerkoordinaten", UpdateMinimapRealtime)
    P:Toggle("Echtzeit zeigen", "minimap", "showRealTime", true, "Echte Uhrzeit statt Spielzeit anzeigen", UpdateMinimapRealtime)

    P:Header("Blizzard-Elemente")
    P:Toggle("Tracking-Button ausblenden", "minimap", "hideTracking", false, "Minimap-Tracking-Button ausblenden", UpdateMinimapRealtime)
    P:Toggle("Post-Icon ausblenden", "minimap", "hideMail", false, "Neue-Post-Anzeige ausblenden", UpdateMinimapRealtime)
    P:Toggle("Kalender ausblenden", "minimap", "hideCalendar", false, "Kalender-Button ausblenden", UpdateMinimapRealtime)
    P:Toggle("Erweiterungs-Button ausblenden", "minimap", "hideGarrison", false, "Erweiterungs-Button ausblenden", UpdateMinimapRealtime)

    P:Header("JugoUI Minimap-Button")
    P:Toggle("Minimap-Button zeigen", "minimapButton", "show", true, nil, function(checked)
        if JugoUI.MinimapButton then
            if checked then
                JugoUI.MinimapButton:Show()
            else
                JugoUI.MinimapButton:Hide()
            end
        end
    end)

    -- icon of the minimap button: preview + picker (id = texture, name = label)
    local ICONS = {
        { id = 136243, name = "Gear" },     { id = 136116, name = "Portrait" }, { id = 134063, name = "Emerald" },
        { id = 132510, name = "Belt" },     { id = 134937, name = "Document" }, { id = 237278, name = "WoW Logo" },
        { id = 132089, name = "Sword" },    { id = 134400, name = "Shield" },   { id = 136441, name = "Compass" },
        { id = 133076, name = "Star" },
    }
    P:Custom(44, function(row)
        local current = Config.Get("minimapButton", "icon", 136243)

        local label = row:CreateFontString(nil, "OVERLAY")
        label:SetFont("Fonts/FRIZQT__.TTF", 11, "")
        label:SetPoint("LEFT", 12, 0)
        label:SetText(Config.T("Button-Icon:"))
        label:SetTextColor(0.9, 0.9, 0.9)

        local preview = CreateFrame("Frame", nil, row, "BackdropTemplate")
        preview:SetSize(32, 32)
        preview:SetPoint("LEFT", label, "RIGHT", 10, 0)
        preview:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = JugoUI.Px(1) })
        preview:SetBackdropColor(0.1, 0.1, 0.1, 1)
        preview:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
        local previewTex = preview:CreateTexture(nil, "ARTWORK")
        previewTex:SetPoint("TOPLEFT", 2, -2)
        previewTex:SetPoint("BOTTOMRIGHT", -2, 2)
        previewTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        previewTex:SetTexture(current)

        local picker = CreateFrame("Button", nil, row, "BackdropTemplate")
        picker:SetSize(120, 24)
        picker:SetPoint("LEFT", preview, "RIGHT", 10, 0)
        picker:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = JugoUI.Px(1) })
        picker:SetBackdropColor(0.12, 0.12, 0.15, 1)
        picker:SetBackdropBorderColor(0.25, 0.25, 0.3, 1)
        local pickerText = picker:CreateFontString(nil, "OVERLAY")
        pickerText:SetFont("Fonts/FRIZQT__.TTF", 10, "")
        pickerText:SetPoint("LEFT", 8, 0)
        pickerText:SetTextColor(0.9, 0.9, 0.9)
        for _, option in ipairs(ICONS) do
            if option.id == current then pickerText:SetText(option.name) end
        end
        if not pickerText:GetText() then pickerText:SetText("Gear") end
        local arrow = picker:CreateFontString(nil, "OVERLAY")
        arrow:SetFont("Fonts/FRIZQT__.TTF", 10, "")
        arrow:SetPoint("RIGHT", -8, 0)
        arrow:SetText("▼")
        arrow:SetTextColor(0.6, 0.6, 0.6)

        local menu
        picker:SetScript("OnClick", function()
            if menu then
                menu:SetShown(not menu:IsShown())
                return
            end
            menu = CreateFrame("Frame", nil, picker, "BackdropTemplate")
            menu:SetSize(120, #ICONS * 24 + 4)
            menu:SetPoint("TOP", picker, "BOTTOM", 0, -2)
            menu:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = JugoUI.Px(1) })
            menu:SetBackdropColor(0.08, 0.08, 0.1, 0.95)
            menu:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
            menu:SetFrameStrata("TOOLTIP")
            for i, option in ipairs(ICONS) do
                local item = CreateFrame("Button", nil, menu)
                item:SetSize(116, 22)
                item:SetPoint("TOPLEFT", 2, -2 - (i - 1) * 24)
                local hover = item:CreateTexture(nil, "BACKGROUND")
                hover:SetAllPoints()
                hover:SetColorTexture(0.15, 0.25, 0.2, 0)
                local icon = item:CreateTexture(nil, "ARTWORK")
                icon:SetSize(18, 18)
                icon:SetPoint("LEFT", 4, 0)
                icon:SetTexture(option.id)
                icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                local text = item:CreateFontString(nil, "OVERLAY")
                text:SetFont("Fonts/FRIZQT__.TTF", 10, "")
                text:SetPoint("LEFT", icon, "RIGHT", 6, 0)
                text:SetText(option.name)
                text:SetTextColor(0.85, 0.85, 0.85)
                item:SetScript("OnEnter", function() hover:SetColorTexture(0.15, 0.25, 0.2, 0.8) end)
                item:SetScript("OnLeave", function() hover:SetColorTexture(0.15, 0.25, 0.2, 0) end)
                item:SetScript("OnClick", function()
                    Config.Set("minimapButton", "icon", option.id)
                    previewTex:SetTexture(option.id)
                    pickerText:SetText(option.name)
                    menu:Hide()
                    local button = JugoUI.MinimapButton and JugoUI.MinimapButton.button
                    if button and button.icon then button.icon:SetTexture(option.id) end
                end)
            end
        end)
    end, "Button-Icon")

    P:Desc("|cffb3b3bcShift halten + Minimap ziehen zum Verschieben.\nRechtsklick auf die Minimap öffnet das Tracking-Menü.\nMittelklick öffnet den Kalender.|r")
end)

Config:RegisterPanel("tooltip", function(P)
    -- Real-time update function
    local function ApplyTooltip()
        if JugoUI.Tooltip and JugoUI.Tooltip.ApplySettings then
            JugoUI.Tooltip:ApplySettings()
        end
        -- Also update scale directly
        local scale = Config.Get("tooltip", "scale", 100)
        GameTooltip:SetScale(scale / 100)
    end

    P:Header("Darstellung")
    P:Slider("Skalierung", "tooltip", "scale", 70, 150, 5, 100, ApplyTooltip)
    P:Toggle("Dunkler Hintergrund", "tooltip", "darkBg", true, "Dunkles Theme für Tooltips", ApplyTooltip)
    P:Toggle("Klassenfarbener Rahmen", "tooltip", "classBorder", false, "Rahmenfarbe nach Klasse/Reaktion", ApplyTooltip)
    P:Toggle("Gegenstandsqualität-Rahmen", "tooltip", "itemBorder", true, "Rahmenfarbe nach Item-Seltenheit", ApplyTooltip)

    P:Header("Position")
    P:Toggle("Am Cursor verankern", "tooltip", "anchorCursor", false, "Tooltip folgt dem Mauszeiger", ApplyTooltip)

    P:Header("Spieler-Infos")
    P:Toggle("Gegenstandsstufe zeigen", "tooltip", "showIlvl", true, "Item-Level des Spielers anzeigen", ApplyTooltip)
    P:Toggle("Spezialisierung zeigen", "tooltip", "showSpec", true, "Spezialisierung anzeigen", ApplyTooltip)
    P:Toggle("Gilde zeigen", "tooltip", "showGuild", true, "Gildenname und Rang anzeigen", ApplyTooltip)
    P:Toggle("Ziel zeigen", "tooltip", "showTarget", true, "Aktuelles Ziel der Einheit anzeigen", ApplyTooltip)
    P:Toggle("Realm zeigen", "tooltip", "showRealm", true, "Realm-Name bei anderen Servern anzeigen", ApplyTooltip)
    P:Toggle("PvP-Status zeigen", "tooltip", "showPvP", true, "PvP-Flag-Status anzeigen", ApplyTooltip)

    P:Header("NPC-Infos")
    P:Toggle("Lebenswert zeigen", "tooltip", "showHealthValue", true, "Genaue HP-Zahlen anzeigen", ApplyTooltip)

    P:Header("Verhalten")
    P:Toggle("Im Kampf ausblenden", "tooltip", "hideInCombat", false, "Tooltips während des Kampfes ausblenden", ApplyTooltip)
end)

Config:RegisterPanel("bags", function(P)
    -- Realtime callback for bags scale
    local function BagsScaleCallback(val)
        if JugoUI.Bags and JugoUI.Bags.SetScale then
            JugoUI.Bags:SetScale(val)
        end
    end

    -- Realtime callback for bags alpha
    local function BagsAlphaCallback(val)
        if JugoUI.Bags and JugoUI.Bags.SetAlpha then
            JugoUI.Bags:SetAlpha(val)
        end
    end

    -- Realtime callback for bags settings
    local function BagsSettingsCallback()
        if JugoUI.Bags and JugoUI.Bags.UpdateAllButtons then
            JugoUI.Bags:UpdateAllButtons()
        end
    end

    P:Header("Taschen-Skin")

    P:Desc("JugoUI gestaltet Blizzards Standard-Taschen im eigenen Stil. Alle Taschen-Funktionen (Suche, Sortieren usw.) bleiben erhalten.")

    P:Header("Layout")

    -- OneBag toggle callback
    local function OneBagCallback(value)
        if JugoUI.Bags and JugoUI.Bags.SetOneBag then
            JugoUI.Bags:SetOneBag(value)
        end
    end

    P:Toggle("Eine Tasche (kombiniert)", "bags", "oneBag", false, "Alle Taschen in einem Fenster zusammenfassen (wie Blizzards 'Taschen kombinieren')", OneBagCallback)

    P:Header("Darstellung")
    P:Slider("Skalierung", "bags", "scale", 50, 150, 5, 100, BagsScaleCallback)
    P:Slider("Transparenz", "bags", "alpha", 50, 100, 5, 100, BagsAlphaCallback)
    P:Toggle("Nach Qualität färben", "bags", "qualityBorder", true, "Slot-Rahmen nach Item-Qualität färben", BagsSettingsCallback)

    P:Header("Item-Info-Overlays")
    P:Toggle("Gegenstandsstufe zeigen", "bags", "showItemLevel", true, "Item-Level auf Ausrüstungsteilen zeigen", BagsSettingsCallback)
    P:Toggle("Müll-Icon zeigen", "bags", "showJunk", true, "Münz-Icon auf Müll-Items zeigen", BagsSettingsCallback)
    P:Toggle("Beim Öffnen sortieren", "bags", "autoSort", false, "Sortiert die Taschen automatisch beim Öffnen (Blizzards Sortierung)", BagsSettingsCallback)
    P:Desc("Suche & Sortier-Button sind in der kombinierten Ansicht ('Eine Tasche') von Blizzard bereits enthalten.")
end)

Config:RegisterPanel("xpbar", function(P)
    local function ApplyXPBar()
        if JugoUI.XPBar and JugoUI.XPBar.Refresh then
            JugoUI.XPBar:Refresh()
        end
    end

    local function ResetPosition()
        if JugoUI.XPBar and JugoUI.XPBar.ResetPosition then
            JugoUI.XPBar:ResetPosition()
        end
    end

    P:Header("EP-/Ruf-Leiste")
    P:Toggle("EP-/Ruf-Leiste aktivieren", "xpbar", "enabled", true, "Erfahrungs- und Ruf-Leisten anzeigen", ApplyXPBar)

    P:Header("Anzeige")
    P:Toggle("EP-Leiste zeigen", "xpbar", "showXP", true, "Erfahrungs-Fortschritt anzeigen", ApplyXPBar)
    P:Toggle("Ruf-Leiste zeigen", "xpbar", "showRep", true, "Ruf-Fortschritt anzeigen", ApplyXPBar)
    P:Toggle("Text zeigen", "xpbar", "showText", true, "Fortschrittstext auf den Leisten", ApplyXPBar)
    P:Toggle("Ausgeruht-EP zeigen", "xpbar", "showRested", true, "Ausgeruht-EP-Overlay anzeigen", ApplyXPBar)
    P:Toggle("Auf Max-Stufe ausblenden", "xpbar", "autoHideMaxLevel", false, "EP-Leiste auf Maximalstufe ausblenden", ApplyXPBar)

    P:Header("Darstellung")
    P:Slider("Breite", "xpbar", "width", 200, 1200, 50, 600, ApplyXPBar)
    P:Slider("Höhe", "xpbar", "height", 4, 20, 1, 8, ApplyXPBar)
    P:Slider("Skalierung", "xpbar", "scale", 0.5, 2, 0.1, 1.0, ApplyXPBar)
    P:Slider("Deckkraft", "xpbar", "alpha", 0.3, 1, 0.1, 1.0, ApplyXPBar)

    P:Button("Position zurücksetzen", ResetPosition)
    P:Desc("|cffb3b3bcShift+Ziehen verschiebt die Leiste.\nShift+Scrollen skaliert, Strg+Scrollen ändert die Breite.\nMaus drüber für Detail-Infos zu EP/Ruf.|r")
end)

Config:RegisterPanel("skins", function(P)
    local function ApplyTheme()
        Config.Call("Skins", "ApplyTheme")
    end

    -- a grid of colour swatches; clicking one sets the theme colour
    local function ThemeGrid(themes)
        local rows = math.ceil(#themes / 3)
        P:Custom(rows * 28 + 4, function(row)
            for i, theme in ipairs(themes) do
                local col, line = (i - 1) % 3, math.floor((i - 1) / 3)
                local btn = CreateFrame("Button", nil, row, "BackdropTemplate")
                btn:SetSize(145, 24)
                btn:SetPoint("TOPLEFT", 12 + col * 155, -2 - line * 28)
                btn:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = 2 })
                btn:SetBackdropColor(theme.r * 0.3, theme.g * 0.3, theme.b * 0.3, 0.9)
                btn:SetBackdropBorderColor(theme.r, theme.g, theme.b, 1)

                local swatch = btn:CreateTexture(nil, "ARTWORK")
                swatch:SetSize(14, 14)
                swatch:SetPoint("LEFT", 4, 0)
                swatch:SetColorTexture(theme.r, theme.g, theme.b, 1)

                local text = btn:CreateFontString(nil, "OVERLAY")
                text:SetFont("Fonts/FRIZQT__.TTF", 9, "")
                text:SetPoint("LEFT", swatch, "RIGHT", 5, 0)
                text:SetText(theme.name)
                text:SetTextColor(1, 1, 1)

                btn:SetScript("OnClick", function()
                    local saved = JugoUI.db.profile.theme or {}
                    JugoUI.db.profile.theme = saved
                    saved.r, saved.g, saved.b, saved.a = theme.r, theme.g, theme.b, 0.8
                    ApplyTheme()
                end)
                btn:SetScript("OnEnter", function(self) self:SetBackdropColor(theme.r * 0.5, theme.g * 0.5, theme.b * 0.5, 1) end)
                btn:SetScript("OnLeave", function(self) self:SetBackdropColor(theme.r * 0.3, theme.g * 0.3, theme.b * 0.3, 0.9) end)
            end
        end)
    end

    P:Header("Schnell anwenden")
    P:Desc("Theme schnell anhand deines Charakters anwenden.")
    P:Button("Klassenfarbe nutzen", function() Config.Call("Skins", "ApplyClassColor") end)
    P:Button("Fraktionsfarbe nutzen", function() Config.Call("Skins", "ApplyFactionColor") end)

    P:Header("Standard-Farben")
    ThemeGrid({
        { name = "Emerald", r = 0, g = 0.8, b = 0.4 }, { name = "Ocean Blue", r = 0.2, g = 0.5, b = 0.9 },
        { name = "Royal Purple", r = 0.6, g = 0.2, b = 0.8 }, { name = "Crimson", r = 0.85, g = 0.15, b = 0.2 },
        { name = "Sunset Orange", r = 0.95, g = 0.5, b = 0.1 }, { name = "Golden", r = 0.9, g = 0.75, b = 0.2 },
        { name = "Cyan", r = 0.1, g = 0.8, b = 0.8 }, { name = "Silver", r = 0.7, g = 0.7, b = 0.75 },
        { name = "Rose", r = 0.9, g = 0.4, b = 0.55 }, { name = "Teal", r = 0.15, g = 0.6, b = 0.55 },
    })

    P:Header("Klassenfarben")
    ThemeGrid({
        { name = "Death Knight", r = 0.77, g = 0.12, b = 0.23 }, { name = "Demon Hunter", r = 0.64, g = 0.19, b = 0.79 },
        { name = "Druid", r = 1.0, g = 0.49, b = 0.04 }, { name = "Evoker", r = 0.2, g = 0.58, b = 0.5 },
        { name = "Hunter", r = 0.67, g = 0.83, b = 0.45 }, { name = "Mage", r = 0.25, g = 0.78, b = 0.92 },
        { name = "Monk", r = 0.0, g = 1.0, b = 0.59 }, { name = "Paladin", r = 0.96, g = 0.55, b = 0.73 },
        { name = "Priest", r = 1.0, g = 1.0, b = 1.0 }, { name = "Rogue", r = 1.0, g = 0.96, b = 0.41 },
        { name = "Shaman", r = 0.0, g = 0.44, b = 0.87 }, { name = "Warlock", r = 0.53, g = 0.53, b = 0.93 },
        { name = "Warrior", r = 0.78, g = 0.61, b = 0.43 },
    })

    P:Header("Fraktionsfarben")
    ThemeGrid({
        { name = "Alliance", r = 0.2, g = 0.4, b = 0.8 }, { name = "Horde", r = 0.8, g = 0.2, b = 0.2 },
        { name = "Neutral", r = 0.9, g = 0.7, b = 0.0 },
    })

    P:Header("Erweiterungs-Themes")
    ThemeGrid({
        { name = "Shadowlands", r = 0.4, g = 0.5, b = 0.7 }, { name = "Dragonflight", r = 0.3, g = 0.7, b = 0.5 },
        { name = "War Within", r = 0.6, g = 0.4, b = 0.2 }, { name = "Fel Green", r = 0.4, g = 0.9, b = 0.2 },
        { name = "Void Purple", r = 0.5, g = 0.2, b = 0.6 }, { name = "Light Gold", r = 1.0, g = 0.85, b = 0.5 },
    })

    P:Header("Skin-Optionen")
    P:Toggle("Blizzard-Frames skinnen", "skins", "skinBlizzard", true, "Theme-Farbe auf die Rahmen von Händler, Quest, Post usw. anwenden", function()
        Config.Call("Skins", "ApplySettings")
    end)
    P:Toggle("Eigener Settings-Rahmen", "skins", "customFrame", false, "Eigene Textur für Hintergrund + Rahmen des Einstellungsfensters (Textures/Config/Window_BG + Window_Border) – /reload nötig", function()
        print(JugoUI.T("|cff00ff00JugoUI:|r /reload, damit der Settings-Rahmen umschaltet."))
    end)

    P:Header("Theme anwenden")
    P:Button("Theme jetzt anwenden", ApplyTheme)
end)

Config:RegisterPanel("qol", function(P)
    local function ApplyCooldowns()
        if JugoUI.Cooldowns and JugoUI.Cooldowns.ApplySettings then
            JugoUI.Cooldowns:ApplySettings()
        end
    end
    local function ApplyDataBar()
        if JugoUI.DataBar and JugoUI.DataBar.ApplySettings then JugoUI.DataBar:ApplySettings() end
    end
    local function ApplyObjectives()
        if JugoUI.Objectives and JugoUI.Objectives.ApplySettings then JugoUI.Objectives:ApplySettings() end
    end
    local function ApplyCursor()
        if JugoUI.CursorMarker and JugoUI.CursorMarker.ApplySettings then JugoUI.CursorMarker:ApplySettings() end
    end

    P:Header("Maus-Markierung")
    P:Toggle("Cursor-Markierung", "cursormarker", "enabled", true, "Leuchtender Ring um den Mauszeiger", ApplyCursor)
    P:Toggle("Nur im Kampf", "cursormarker", "combatOnly", false, "Ring nur während des Kampfes zeigen", ApplyCursor)
    P:Toggle("Klassenfarbe", "cursormarker", "classColor", false, "Ring in Klassenfarbe statt Akzentfarbe", ApplyCursor)
    P:Toggle("Pulsieren", "cursormarker", "pulse", true, "Ring pulsiert sanft", ApplyCursor)
    P:Slider("Größe", "cursormarker", "size", 24, 96, 4, 48, ApplyCursor)

    P:Header("Daten-Leiste")
    P:Toggle("Daten-Leiste", "databar", "enabled", true, "Bewegliche Leiste mit Gold, Haltbarkeit, FPS, Latenz, Taschen … (Shift+Ziehen)", ApplyDataBar)
    P:Toggle("Gold", "databar", "showGold", true, nil, ApplyDataBar)
    P:Toggle("Haltbarkeit", "databar", "showDurability", true, nil, ApplyDataBar)
    P:Toggle("FPS", "databar", "showFPS", true, nil, ApplyDataBar)
    P:Toggle("Latenz", "databar", "showLatency", true, nil, ApplyDataBar)
    P:Toggle("Taschen", "databar", "showBags", true, nil, ApplyDataBar)
    P:Toggle("Freunde", "databar", "showFriends", true, nil, ApplyDataBar)
    P:Toggle("Gilde", "databar", "showGuild", true, nil, ApplyDataBar)
    P:Toggle("Koordinaten", "databar", "showCoords", true, nil, ApplyDataBar)
    P:Toggle("Uhrzeit", "databar", "showTime", true, nil, ApplyDataBar)
    P:Slider("Schriftgröße", "databar", "fontSize", 9, 16, 1, 12, ApplyDataBar)
    P:Slider("Höhe", "databar", "height", 18, 36, 2, 24, ApplyDataBar)

    P:Header("Quest-Tracker")
    P:Toggle("Quest-Tracker skinnen", "objectives", "enabled", true, "Blizzards Tracker im JugoUI-Stil (Reload nach Aus)", ApplyObjectives)
    P:Toggle("Akzent-Überschriften", "objectives", "accentHeaders", true, "Kategorie-Überschriften in Akzentfarbe", ApplyObjectives)
    P:Toggle("Im Kampf ausblenden", "objectives", "combatFade", false, "Tracker im Kampf auf 15% Deckkraft", ApplyObjectives)
    P:Slider("Abstand zum unteren Bildschirmrand", "objectives", "bottomMargin", 0, 600, 10, 200, ApplyObjectives)
    P:Desc("So weit über dem unteren Bildschirmrand endet die Quest-Liste (lange Listen laufen sonst aus dem Bild). 0 = Blizzards Höhe.")
    P:Button("Tracker entsperren", function() if JugoUI.Objectives then JugoUI.Objectives:Unlock() end end)
    P:Button("Tracker fixieren", function() if JugoUI.Objectives then JugoUI.Objectives:Lock() end end)

    local function ApplyFade()
        if JugoUI.CombatFade and JugoUI.CombatFade.ApplySettings then JugoUI.CombatFade:ApplySettings() end
    end
    P:Header("Combat Fade")
    P:Toggle("Combat Fade", "combatfade", "enabled", false, "Bars/Taschen/Mikromenü außerhalb des Kampfes ausblenden (Mouseover/Kampf zeigt sie)", ApplyFade)
    P:Slider("Ausgeblendete Deckkraft", "combatfade", "fadedAlpha", 0, 0.6, 0.05, 0.0, ApplyFade)
    P:Toggle("Action Bars faden", "combatfade", "fadeBars", true, nil, ApplyFade)
    P:Toggle("Taschen faden", "combatfade", "fadeBags", true, nil, ApplyFade)
    P:Toggle("Mikromenü faden", "combatfade", "fadeMicroMenu", true, nil, ApplyFade)
    P:Toggle("Treffer-Blitz ausblenden", "combatfade", "hideHitIndicator", false, "Den roten Hit-Indicator am Player-Frame verstecken (Reload)", ApplyFade)
    P:Toggle("Fehlertext filtern", "combatfade", "hideErrors", false, "Rote Spam-Fehler (außer Reichweite, nicht bereit …) ausblenden", ApplyFade)

    P:Header("Cooldown-Text")
    P:Toggle("Cooldown-Zahlen", "cooldowns", "enabled", true, "Blizzards Countdown-Zahlen auf allen Cooldowns (Bars, Items, Auren)", ApplyCooldowns)

    local function ApplyCooldownSkin()
        if JugoUI.CooldownSkin and JugoUI.CooldownSkin.ApplySettings then JugoUI.CooldownSkin:ApplySettings() end
    end
    P:Header("Cooldown-Manager (Blizzard)")
    P:Desc("Optionaler Skin für Blizzards Cooldown-Manager im Look der Aktionsleisten. Nur Optik: Größe, Position und Inhalt bleiben im Bearbeitungsmodus. Beim Ausschalten kommt Blizzards Aussehen zurück.")
    P:Toggle("Cooldown-Manager skinnen", "cooldownskin", "enabled", false, "Ring, Icon-Zuschnitt und eigene Schrift für die Symbole des Cooldown-Managers", ApplyCooldownSkin)
    P:Toggle("Wichtige Cooldowns", "cooldownskin", "essential", true, nil, ApplyCooldownSkin)
    P:Toggle("Hilfs-Cooldowns", "cooldownskin", "utility", true, nil, ApplyCooldownSkin)
    P:Toggle("Verfolgte Buffs (Symbole)", "cooldownskin", "buffs", true, nil, ApplyCooldownSkin)
    P:Toggle("Verfolgte Buffs (Leisten)", "cooldownskin", "bars", true, nil, ApplyCooldownSkin)
    P:Toggle("Zellen-Ring", "cooldownskin", "ring", true, "Matter Körper und 1-Pixel-Ring um jedes Symbol", ApplyCooldownSkin)
    P:Toggle("Icon zuschneiden", "cooldownskin", "zoom", true, "Den Rand des Symbols abschneiden wie bei den Aktionsleisten", ApplyCooldownSkin)
    P:Toggle("Blizzard-Rundung entfernen", "cooldownskin", "flat", true, "Runde Maske und Rahmen-Overlay ausblenden, flache Balkentextur", ApplyCooldownSkin)
    P:Slider("Textgröße (%)", "cooldownskin", "textScale", 70, 150, 5, 100, ApplyCooldownSkin)

    P:Header("Automatisierung")
    P:Toggle("Auto-Reparatur", "qol", "autoRepair", true)
    P:Toggle("Gilden-Reparatur nutzen", "qol", "useGuildRepair", true)
    P:Toggle("Müll automatisch verkaufen", "qol", "autoSellJunk", true)
    P:Toggle("Schnelles Plündern", "qol", "fastLoot", true)
    P:Toggle("Einfaches Löschen", "qol", "easyDelete", true, "DELETE beim Löschen automatisch ausfüllen")

    P:Header("Quests")
    P:Toggle("Auto-Quest", "qol", "autoQuest", false, "Quests automatisch annehmen/abgeben")

    P:Header("Auto-Bestätigung")
    P:Toggle("Wiederbelebung auto-annehmen", "qol", "autoAcceptResurrect", true)
    P:Toggle("Beschwörung auto-annehmen", "qol", "autoAcceptSummon", true)
    P:Toggle("Einladungen auto-annehmen", "qol", "autoAcceptInvites", false, "Nur von Freunden/Gilde")

    P:Header("PvP & Sozial")
    P:Toggle("Duelle auto-ablehnen", "qol", "autoDeclineDuels", false)
    P:Toggle("Auto-Freigabe im BG", "qol", "autoReleaseBG", false)
    P:Toggle("Flüster-Einladung", "qol", "whisperInvite", false, "'inv' flüstern für Einladung")

    P:Header("Anzeige & Kamera")
    local function ApplyQoL()
        if JugoUI.QoL and JugoUI.QoL.ApplySettings then JugoUI.QoL:ApplySettings() end
    end
    P:Toggle("Gegenstandsstufe zeigen", "qol", "showItemLevel", true, "Item-Level auf Ausrüstungsplätzen zeigen", ApplyQoL)
    P:Toggle("Maximale Kameradistanz", "qol", "maxCameraDistance", true, nil, ApplyQoL)
    P:Toggle("Schnellere Kamera", "qol", "fasterCamera", true, nil, ApplyQoL)
    P:Toggle("Filmsequenzen überspringen", "qol", "skipCinematics", true)
    P:Toggle("Blizzard-Frames verschiebbar", "qol", "moveFrames", false, "Spieler-, Ziel- und Fokusrahmen per Ziehen verschieben (nicht im Kampf)", ApplyQoL)
end)
