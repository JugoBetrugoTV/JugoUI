-- JugoUI Config -- panels: pvp, pve, profiles, debug
-- Each panel is a builder function; see Kit.lua for the widgets it can use.

local ADDON_NAME, JugoUI = ...
local Config = JugoUI.Config

Config:RegisterPanel("pvp", function(P)
    -- Callback for PvP settings
    local function ApplyPvP()
        if JugoUI.PvP and JugoUI.PvP.ApplySettings then
            JugoUI.PvP:ApplySettings()
        end
    end

    P:Header("Intelligentes Tab-Targeting")
    P:Toggle("Nur Spieler (PvP)", "pvp", "smartTabEnabled", true, "In Arenen/BGs zielt Tab nur auf Spieler (ohne Pets, Totems, NPCs)", ApplyPvP)

    P:Header("Niedrig-Leben-Warnung")
    P:Toggle("Warnung aktivieren", "pvp", "lowHealthAlert", true, "Visuelle + optionale Chat-Warnung bei niedrigem HP", ApplyPvP)
    P:Slider("Lebens-Schwelle %", "pvp", "lowHealthThreshold", 10, 50, 5, 20, ApplyPvP)
    P:Toggle("Gegner verfolgen", "pvp", "lowHealthTrackEnemies", true, "Warnen, wenn gegnerische Spieler niedrig sind", ApplyPvP)
    P:Toggle("Verbündete verfolgen", "pvp", "lowHealthTrackFriends", false, "Warnen, wenn verbündete Spieler niedrig sind", ApplyPvP)
    P:Toggle("Selbst verfolgen", "pvp", "lowHealthTrackSelf", false, "Warnen, wenn du niedrig bist", ApplyPvP)
    P:Dropdown("Chat-Kanal", "pvp", "lowHealthChannel", {"none", "say", "yell", "party", "raid"}, "say", ApplyPvP)

    -- Interrupt / kill announcements need the combat log, which retail 12.x closes to addons.
    if not JugoUI.IS_MAINLINE then
        P:Header("Unterbrechungs-Ansage")
        P:Toggle("Interrupt-Warnung aktivieren", "pvp", "interruptAnnounce", true, "Visuelle Warnung beim Unterbrechen anzeigen", ApplyPvP)
        P:Dropdown("Chat-Kanal", "pvp", "interruptChannel", {"none", "say", "yell", "party", "raid"}, "none", ApplyPvP)

        P:Header("Kill-Ansage")
        P:Toggle("Kill-Emote aktivieren", "pvp", "killAnnounce", true, "Zufälliges /me-Emote beim tödlichen Schlag senden", ApplyPvP)
    end

    -- CC Tracker Section
    -- Arena Enemy Frames Section
    local function ApplyArenaFrames()
        if JugoUI.ArenaFrames and JugoUI.ArenaFrames.ApplySettings then
            JugoUI.ArenaFrames:ApplySettings()
        end
    end

    P:Header("Arena-Gegner-Frames")

    P:Desc("Eigene arena1-3 Frames: Spec-Icon, klassengefärbte HP, Trinket-CD und natives DR direkt am Frame. Linksklick = Target, Rechtsklick = Focus. Test: /jugoarena test")

    P:Toggle("Arena-Frames aktivieren", "arenaframes", "enabled", true, "Eigene Arena-Gegner-Frames", ApplyArenaFrames)
    P:Toggle("Blizzard-Arena-Frames ausblenden", "arenaframes", "hideBlizzard", true, "Blizzards CompactArenaFrame verstecken", ApplyArenaFrames)
    P:Toggle("Trinket zeigen", "arenaframes", "showTrinket", true, "Trinket-Cooldown rechts am Frame", ApplyArenaFrames)
    P:Toggle("Racial zeigen", "arenaframes", "showRacial", true, "Racial-Cooldown neben dem Trinket (inkl. Shared-CD)", ApplyArenaFrames)
    P:Toggle("Dispel-CD zeigen", "arenaframes", "showDispel", true, "Dispel-Cooldown des Gegners (8s nach Dispel)", ApplyArenaFrames)
    P:Toggle("Absorbs zeigen", "arenaframes", "showAbsorbs", true, "Schild-Overlay auf der HP-Bar (Absorbs)", ApplyArenaFrames)
    P:Toggle("DR-Tracker zeigen", "arenaframes", "showDR", true, "Blizzards Live-DR-Tray, an unsere Frames verschoben", ApplyArenaFrames)
    P:Toggle("Target-of-Target", "arenaframes", "showToT", true, "Wen greift der Gegner an? Rot pulsierend = DICH, Kreuz = euer Healer", ApplyArenaFrames)
    P:Toggle("Castbar zeigen", "arenaframes", "showCastbar", true, "Mini-Castbar unter jedem Frame (grau = nicht kickbar)", ApplyArenaFrames)
    P:Toggle("Spec-Name zeigen", "arenaframes", "showName", true, "Spec-Name als Frame-Beschriftung", ApplyArenaFrames)
    P:Slider("Frame-Breite", "arenaframes", "width", 140, 280, 5, 200, ApplyArenaFrames)
    P:Slider("Frame-Höhe", "arenaframes", "height", 30, 70, 2, 46, ApplyArenaFrames)
    P:Slider("Abstand (Castbar + DR)", "arenaframes", "spacing", 20, 70, 2, 46, ApplyArenaFrames)
    P:Slider("Trinket-Größe", "arenaframes", "trinketSize", 24, 56, 2, 38, ApplyArenaFrames)

    P:Button("Arena-Frames entsperren (Test)", function()
        if JugoUI.ArenaFrames then JugoUI.ArenaFrames:Unlock() end
    end)
    P:Button("Arena-Frames sperren", function()
        if JugoUI.ArenaFrames then JugoUI.ArenaFrames:Lock() end
    end)
    P:Button("Position zurücksetzen", function()
        if JugoUI.ArenaFrames then JugoUI.ArenaFrames:ResetPosition() end
    end)

    -- Arena Alerts Section
    P:Header("Arena-Warnungen")

    P:Desc("Banner-Warnungen: eigener Healer in CC (rot), Gegner-Healer in CC (grün), Gegner in Stealth (gelb) + Queue-Countdown.")

    P:Toggle("Healer-CC-Alerts", "arenaalerts", "healerAlerts", true, "Warnung wenn dein/ihr Healer in CC ist", nil)
    local function ApplyAlerts()
        if JugoUI.ArenaAlerts and JugoUI.ArenaAlerts.ApplySettings then JugoUI.ArenaAlerts:ApplySettings() end
    end
    P:Toggle("Stealth-Alert", "arenaalerts", "stealthAlert", true, "Banner + Auge am Frame wenn Gegner stealtht", nil)
    P:Toggle("Auto-Marker (Arena)", "arenaalerts", "autoMark", true, "Markiert beim Arena-Betreten automatisch die freundlichen Spieler mit Raid-Symbolen", nil)
    P:Toggle("Alert-Sounds", "arenaalerts", "alertSounds", true, "Raid-Warning-Sound bei Alerts", nil)
    P:Toggle("SafeQueue-Countdown", "arenaalerts", "safeQueue", true, "Verbleibende Zeit auf dem Queue-Annehmen-Dialog", ApplyAlerts)
    P:Toggle("Feign-Death-Erkennung", "arenaalerts", "feignAlert", true, "FEIGN!-Tag + Banner wenn der Hunter sich nur totstellt", ApplyAlerts)
    P:Toggle("Precog-Anzeige", "arenaalerts", "precogAlert", true, "PRECOG!-Tag am Gegner, wenn er Precognition hat (auf Retail 12.0.7 secret-sicher erraten)", ApplyAlerts)
    P:Toggle("Ausrüstungs-Warnung", "arenaalerts", "gearReminder", true, "Warnt beim Queue-Pop bei stark beschädigter Ausrüstung", nil)
    P:Toggle("Kick-Lockout am Frame", "kicklockout", "enabled", true, "Zeigt die Schulsperre am unterbrochenen Target/Focus", function()
        if JugoUI.KickLockout and JugoUI.KickLockout.ApplySettings then JugoUI.KickLockout:ApplySettings() end
    end)
    P:Toggle("Queue-Pop-Sound", "arenaalerts", "queueSound", true, "Lauter Sound + Taskbar-Blinken wenn die Queue aufgeht", nil)
    P:Toggle("Loss-of-Control-Alert", "lossofcontrol", "enabled", true, "Großes CC-Icon + Timer mittig, wenn DU kontrolliert wirst (Stun/Fear/Silence). Über 'Unlock All' verschiebbar", function()
        if JugoUI.LossOfControl and JugoUI.LossOfControl.Update then JugoUI.LossOfControl:Update() end
    end)

    local function ApplyBuffReminder()
        if JugoUI.BuffReminder and JugoUI.BuffReminder.ApplySettings then JugoUI.BuffReminder:ApplySettings() end
    end
    P:Header("Buff-Reminder")
    P:Toggle("Buff-Reminder", "buffreminder", "enabled", true, "Pulsierende Icons für fehlende Buffs (Klassenbuff, Schild, Waffen-Imbue/Gift). Shift+Ziehen verschiebt", ApplyBuffReminder)
    P:Slider("Icon-Größe", "buffreminder", "iconSize", 30, 64, 2, 44, ApplyBuffReminder)

    P:Header("Gruppen-Trinkets")

    P:Desc("Trinket-/CC-Break-Status deiner Mitspieler unter dem Player-Frame (Rahmen = Klassenfarbe).")

    P:Toggle("Gruppen-Trinkets aktivieren", "partytrinkets", "enabled", true, "Mitspieler-Trinkets anzeigen", function()
        if JugoUI.PartyTrinkets and JugoUI.PartyTrinkets.ApplySettings then JugoUI.PartyTrinkets:ApplySettings() end
    end)
    P:Slider("Icon-Größe", "partytrinkets", "size", 18, 40, 2, 24, function()
        if JugoUI.PartyTrinkets and JugoUI.PartyTrinkets.ApplySettings then JugoUI.PartyTrinkets:ApplySettings() end
    end)

    -- DR (Diminishing Returns) Section
    P:Header("Abnehmende Wirkung (DR)")

    P:Desc("Aktiviert Blizzards natives PvP-DR auf den Arena-Gegnerframes (Stun/Incap/Silence/Disorient). Reload empfohlen nach Aktivierung.")

    P:Toggle("DR-Tracker aktivieren", "drtracker", "enabled", true, "Native PvP DR auf Arena-Gegnern", function()
        if JugoUI.DRTracker and JugoUI.DRTracker.ApplySettings then JugoUI.DRTracker:ApplySettings() end
    end)

    -- Trinket Tracker Section
    P:Header("Trinket-Tracker")

    P:Desc("PvP-Trinket/Medallion-Cooldown pro Arena-Gegner. Entsperren zum Positionieren.")

    local function UpdateTrinkets()
        if JugoUI.Trinkets and JugoUI.Trinkets.ApplySettings then JugoUI.Trinkets:ApplySettings() end
    end

    P:Toggle("Trinket-Tracker aktivieren", "trinkets", "enabled", true, "Trinket-CD am Target-/Focus-Frame (fixiert)", UpdateTrinkets)
    P:Slider("Icon-Größe", "trinkets", "size", 20, 60, 2, 30, UpdateTrinkets)

    -- Immunity / Defensive Tracker Section
    P:Header("Immunitäts-/Defensiv-Tracker")

    P:Desc("Warnt bei großen Defensives/Immunitäten auf Target/Focus (kein Burst verschwenden).")

    local function UpdateImmunities()
        if JugoUI.Immunities and JugoUI.Immunities.ApplySettings then JugoUI.Immunities:ApplySettings() end
    end

    P:Toggle("Immunitäts-Tracker aktivieren", "immunities", "enabled", true, "Defensives/Immunitäten am Target-/Focus-Frame (fixiert)", UpdateImmunities)
    P:Slider("Icon-Größe", "immunities", "size", 20, 60, 2, 34, UpdateImmunities)

    -- Enemy Cooldown Tracker Section
    P:Header("Gegner-Cooldown-Tracker")

    if JugoUI.PVP_OFFENSIVE_BLOCKED then
        P:Desc("|cffff5555Seit Blizzard-Patch 12.0.7 deaktiviert.|r Das Anzeigen/Verfolgen gegnerischer Offensiv-Cooldowns (Fenster, Nameplates) ist auf Retail von Blizzard gesperrt. Auf Classic/MoP/TBC weiterhin verfügbar.")
        return
    end

    P:Desc("Gegner-CDs (Interrupt/CC/Defensive/Burst). Fenster und Nameplates getrennt schaltbar. In Arena durch secret values eingeschränkt (siehe Doku).")

    local function RefreshEnemyCD()
        if JugoUI.EnemyCooldowns then
            JugoUI.EnemyCooldowns:RefreshWindow()
            JugoUI.EnemyCooldowns:UpdateNameplates()
        end
    end

    P:Toggle("Bildschirm-Fenster", "enemycd", "windowEnabled", true, "Separates, bewegbares CD-Fenster", RefreshEnemyCD)
    P:Toggle("Auf Nameplates", "enemycd", "nameplateEnabled", true, "CD-Icons über den Gegner-Nameplates", RefreshEnemyCD)
    P:Slider("Icon-Größe", "enemycd", "size", 20, 60, 2, 30, function()
        if JugoUI.EnemyCooldowns and JugoUI.EnemyCooldowns.ApplySettings then JugoUI.EnemyCooldowns:ApplySettings() end
    end)
    P:Button("CD-Fenster entsperren", function()
        if JugoUI.EnemyCooldowns then JugoUI.EnemyCooldowns:Unlock() end
    end)
    P:Button("CD-Fenster sperren", function()
        if JugoUI.EnemyCooldowns then JugoUI.EnemyCooldowns:Lock() end
    end)
end)

Config:RegisterPanel("pve", function(P)
    local function ApplyPvE()
        if JugoUI.PvE and JugoUI.PvE.ApplySettings then
            JugoUI.PvE:ApplySettings()
        end
    end

    P:Header("PvE-Module")
    P:Desc("Taktik-Helfer für Dungeons & Raids. Frames mit Shift+Ziehen verschieben.")
    P:Toggle("PvE-Features aktivieren", "pve", "enabled", true, "Master-Schalter für alle PvE-Helfer", ApplyPvE)

    P:Header("Mythic+ Dashboard")
    P:Desc("Keystone, Affixe, Dungeon-Timer (+2/+3-Schwelle), Gegnerkräfte-% und Tode/Zeitverlust – erscheint automatisch im M+.")
    P:Toggle("M+ Dashboard zeigen", "pve", "mplus", true, "Eigenständiges Mythic+-Infofenster", ApplyPvE)
    P:Button("Dashboard-Vorschau (8s)", function()
        if JugoUI.PvE then JugoUI.PvE:TestMPlus() end
    end)

    P:Header("Pull-Timer")
    P:Desc("Befehl: /pull 8  →  großer Countdown für dich + native Gruppen-Ansage. /pull 0 bricht ab.")
    P:Toggle("Pull-Countdown-Overlay", "pve", "pull", true, "Eigener animierter Countdown bei /pull oder Gruppen-Countdown", ApplyPvE)
    P:Button("Test: 5s Countdown", function()
        if JugoUI.PvE then JugoUI.PvE:ShowPullCountdown(5) end
    end)

    P:Header("Raid-Werkzeuge")
    P:Desc("Bereit-Prüfung, Rollen-Abfrage, In-Raid-umwandeln und Welt-Marker (/wm). Zeigt sich automatisch in der Gruppe.")
    P:Toggle("Raid-Werkzeuge zeigen", "pve", "raidTools", true, "Kompaktes Panel mit Gruppen-Tools", ApplyPvE)

    P:Header("Raid-Cooldowns")
    P:Desc("Kleines Widget in Raid/M+: verfügbare Kampf-Wiederbelebungen + Bloodlust-Status (aktiv / verbraucht / bereit).")
    P:Toggle("Raid-CD-Anzeige", "pve", "battleRez", true, "Battle-Rez-Ladungen + Bloodlust-Status", ApplyPvE)

    P:Header("Kampf-Timer")
    P:Desc("Zeigt die Kampfdauer; setzt sich beim Boss-Pull (Encounter) zurück.")
    P:Toggle("Kampf-Timer zeigen", "pve", "combatTimer", true, "Dauer des aktuellen Kampfes", ApplyPvE)

    P:Header("Große Truhe")
    P:Desc("Wöchentliche Belohnungs-Slots je Kategorie auf einen Blick.")
    P:Button("Vault-Vorschau öffnen (/jugovault)", function()
        if JugoUI.PvE then JugoUI.PvE:ToggleVault() end
    end)
end)

Config:RegisterPanel("profiles", function(P)
    P:Header("Aktuelles Profil")
    P:Custom(76, function(row)
        local D = JugoUI.Design
        local r, g, b = Config.GetTheme()
        local card = CreateFrame("Frame", nil, row, "BackdropTemplate")
        card:SetSize(380, 60)
        card:SetPoint("TOPLEFT", 12, -8)
        card:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = JugoUI.Px(1) })
        card:SetBackdropColor(0.05, 0.15, 0.1, 0.8)
        card:SetBackdropBorderColor(r, g, b, 0.6)

        local icon = card:CreateTexture(nil, "ARTWORK")
        icon:SetSize(32, 32)
        icon:SetPoint("LEFT", 15, 0)
        icon:SetTexture(136243)
        icon:SetVertexColor(r, g, b, 1)

        local caption = card:CreateFontString(nil, "OVERLAY")
        caption:SetFont(D.font.normal, 11, "")
        caption:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -5)
        caption:SetText("|cffb3b3bc" .. Config.T("Aktuelles Profil") .. "|r")

        local who = (UnitName("player") or "Unknown") .. " - " .. (GetRealmName() or "")
        local name = card:CreateFontString(nil, "OVERLAY")
        name:SetFont(D.font.normal, 16, "OUTLINE")
        name:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 0, -4)
        name:SetText(string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, who))
    end)

    P:Header("Profil pro Spezialisierung")
    local specs = JugoUI.SpecProfiles and JugoUI.SpecProfiles:Specs() or {}
    if #specs == 0 then
        P:Desc("Dieser Client hat keine Spezialisierungen: ein automatischer Profilwechsel ist nicht möglich.")
    else
        P:Desc("Beim Wechsel der Spezialisierung wird das gewählte Profil geladen. Das Profil muss schon existieren (Profile kopierst du über den Export/Import unten oder mit /jugo). Die Zuordnung gilt nur für diesen Charakter.")
        local choices = JugoUI.SpecProfiles:Choices()
        for _, spec in ipairs(specs) do
            P:Dropdown(spec.name, "@spec", tostring(spec.id), choices, "", function()
                if JugoUI.SpecProfiles then JugoUI.SpecProfiles:Apply() end
            end)
        end
    end

    P:Header("Export & Import")
    P:Desc("Die Einstellungen dieses Profils als Text kopieren oder einen Text von einem anderen Charakter einfügen.")
    P:Button("Einstellungen exportieren", function() Config:ShowExportFrame() end)
    P:Button("Einstellungen importieren", function() Config:ShowImportFrame() end)

    P:Header("Zurücksetzen")
    P:Button("Alle Einstellungen zurücksetzen", function() StaticPopup_Show("JUGOUI_RESET_CONFIRM") end)
end)

Config:RegisterPanel("debug", function(P)
    local status, edit

    local function Refresh()
        if not edit then return end
        local count = (JugoUI.ErrorLog and JugoUI.ErrorLog.count) or 0
        edit:SetText((JugoUI.ErrorLog and JugoUI.ErrorLog:GetText()) or "ErrorLog nicht geladen.")
        local ok, line = pcall(function()
            -- client first: on a new game flavour this shows at a glance whether JugoUI
            -- detected it and which interface it expects
            local version, build = GetBuildInfo()
            return ("Client: %s %s (Build %s, Interface %s)   |   Fehler gesamt: %d   |   CombatText: enable=%s dmg=%s heal=%s float=%s"):format(
                tostring(JugoUI.FLAVOR), tostring(version), tostring(build), tostring(JugoUI.WOW_VERSION), count,
                tostring(GetCVar("enableFloatingCombatText")), tostring(GetCVar("floatingCombatTextCombatDamage")),
                tostring(GetCVar("floatingCombatTextCombatHealing")), tostring(GetCVar("floatingCombatTextFloatMode")))
        end)
        status:SetText("|cffb3b3bc" .. (ok and line or ("Fehler gesamt: " .. count)) .. "|r")
    end

    P:Header("Fehler-Log (diese Session)")
    P:Button("Aktualisieren", Refresh)
    P:Button("Log leeren", function()
        if JugoUI.ErrorLog then JugoUI.ErrorLog:Clear() end
        Refresh()
    end)

    -- diagnostics line
    P:Custom(30, function(row, width)
        status = row:CreateFontString(nil, "OVERLAY")
        status:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
        status:SetPoint("TOPLEFT", 10, -4)
        status:SetWidth(width - 20)
        status:SetJustifyH("LEFT")
    end)

    -- selectable error text (copy with Ctrl+C)
    P:Custom(360, function(row, width)
        local scroll = CreateFrame("ScrollFrame", "JugoUI_DebugScroll", row, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 10, -4)
        scroll:SetPoint("BOTTOMRIGHT", -32, 6)
        edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(width - 60)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
        scroll:SetScrollChild(edit)
    end)

    P.frame:SetScript("OnShow", Refresh)
    Refresh()
end)
