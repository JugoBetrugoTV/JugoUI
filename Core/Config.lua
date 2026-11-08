-- JugoUI Configuration
-- Feature-rich config panel with animations and many options

local ADDON_NAME, JugoUI = ...

JugoUI.Config = {}
local Config = JugoUI.Config

Config.frame = nil
Config.currentCategory = "general"

-- Forward-declared so the always-visible header buttons (created early) can call
-- the Unlock/Lock-All helpers that are defined later in this file.
local UnlockAllElements, LockAllElements

-- Design system (Modern Minimal Dark)
local D = JugoUI.Design
local DC = D.colors
local FONT = D.font.normal

-- Get theme color (uses centralized utility)
local function GetThemeColor()
    local r, g, b = JugoUI.Util.GetThemeColor()
    return r, g, b, 0.8
end

-- Color scheme (mapped onto the shared design tokens)
local COLORS = {
    primary = {D.Accent()},
    secondary = {0.2, 0.6, 0.8, 1},
    accent = {1, 0.8, 0, 1},
    bg = DC.bg,
    panel = DC.panel,
    border = DC.border,
    hover = DC.hover,
    text = DC.text,
    dim = DC.textMute,
}

-- Module icons (built-in WoW icons, rendered desaturated + accent-tinted)
-- Category icons: real WoW (Blizzard) icons chosen to match each section's name.
-- These are full-colour textures, so the runtime category tint is forced to white
-- (see USE_NATIVE_ICONS handling where the nav icon is coloured).
local USE_NATIVE_ICONS = true
local CUSTOM_ICONS = {
    general    = "Interface\\Icons\\INV_Misc_Gear_01",            -- Zahnrad (Einstellungen)
    unitframes = "Interface\\Icons\\INV_Misc_GroupLooking",       -- Gruppe/Spieler
    raidframes = "Interface\\Icons\\Spell_Holy_PrayerOfHealing",  -- Gruppen-Heilung (Raid)
    actionbars = "Interface\\Icons\\Ability_Warrior_Charge",      -- Fähigkeit (Aktion)
    chat       = "Interface\\Icons\\INV_Letter_15",               -- Brief/Nachricht
    minimap    = "Interface\\Icons\\INV_Misc_Map_01",             -- Karte
    tooltip    = "Interface\\Icons\\INV_Misc_Note_01",            -- Notiz/Info
    bags       = "Interface\\Icons\\INV_Misc_Bag_08",             -- Tasche
    nameplates = "Interface\\Icons\\Ability_Hunter_SniperShot",   -- Ziel-Markierung
    buffs      = "Interface\\Icons\\Spell_Holy_WordFortitude",    -- Buff (Seelenstärke)
    skins      = "Interface\\Icons\\INV_Misc_Cape_18",            -- Optik/Skin
    qol        = "Interface\\Icons\\Trade_Engineering",           -- Komfort/Technik
    profiles   = "Interface\\Icons\\INV_Misc_Book_09",            -- Profile (Buch)
    colors     = "Interface\\Icons\\INV_Misc_Gem_Variety_01",     -- Farben (Edelsteine)
    castbar    = "Interface\\Icons\\Spell_Arcane_Blast",          -- Zauber wirken
    fct        = "Interface\\Icons\\Ability_Warrior_Rampage",     -- Schaden (Kampftext)
    xpbar      = "Interface\\Icons\\INV_Misc_Coin_01",            -- Fortschritt/Ruf
    afk        = "Interface\\Icons\\Spell_Nature_Sleep",          -- Abwesend (schlafen)
    debug      = "Interface\\Icons\\INV_Misc_Spyglass_02",        -- Debug (Fernrohr)
    pvp        = "Interface\\Icons\\Achievement_PVP_A_01",        -- PvP
    pve        = "Interface\\Icons\\Achievement_Boss_Ragnaros",   -- PvE (Boss)
    credits    = "Interface\\Icons\\INV_Misc_Note_02",            -- Credits/Info
}

-- Per-category icon color (iOS settings palette); glyphs are white and get
-- vertex-tinted with these wherever they appear (sidebar, breadcrumb, cards).
local CATEGORY_TINT = {
    general    = { 0.62, 0.65, 0.72 }, unitframes = { 0.30, 0.62, 1.00 },
    raidframes = { 0.30, 0.82, 0.50 }, castbar    = { 1.00, 0.65, 0.25 },
    actionbars = { 0.98, 0.38, 0.38 }, buffs      = { 0.72, 0.52, 1.00 },
    nameplates = { 0.25, 0.82, 0.82 }, fct        = { 1.00, 0.52, 0.25 },
    chat       = { 0.35, 0.85, 0.50 }, minimap    = { 0.30, 0.78, 1.00 },
    tooltip    = { 0.58, 0.68, 0.85 }, bags       = { 0.90, 0.72, 0.35 },
    xpbar      = { 0.78, 0.48, 1.00 }, skins      = { 1.00, 0.50, 0.78 },
    qol        = { 1.00, 0.85, 0.35 }, pvp        = { 1.00, 0.32, 0.42 },
    pve        = { 0.45, 0.55, 1.00 }, profiles   = { 0.62, 0.65, 0.72 },
    afk        = { 0.55, 0.60, 0.90 }, debug      = { 0.55, 0.58, 0.64 },
    credits    = { 0.95, 0.78, 0.30 },
}

-- Categories, ordered and GROUPED for the icon-dock rail
local CATEGORIES = {
    {id = "general",    group = "START",     name = "Allgemein",       short = "Allgemein", icon = CUSTOM_ICONS.general,    desc = "Allgemeine Addon-Einstellungen und Theme"},
    {id = "unitframes", group = "KAMPF-UI",  name = "Unit Frames",     short = "Frames",  icon = CUSTOM_ICONS.unitframes, desc = "Player-, Target- und Gruppen-Frames"},
    {id = "raidframes", group = "KAMPF-UI",  name = "Raid Frames",     short = "Raid",    icon = CUSTOM_ICONS.raidframes, desc = "Gruppen- und Schlachtzug-Frames"},
    {id = "castbar",    group = "KAMPF-UI",  name = "Cast Bars",       short = "Castbar", icon = CUSTOM_ICONS.castbar,    desc = "Castbar-Anpassung"},
    {id = "actionbars", group = "KAMPF-UI",  name = "Action Bars",     short = "Bars",    icon = CUSTOM_ICONS.actionbars, desc = "Action-Bar-Layout und Tastenbelegung"},
    {id = "buffs",      group = "KAMPF-UI",  name = "Buffs & Debuffs", short = "Buffs",   icon = CUSTOM_ICONS.buffs,      desc = "Buff- und Debuff-Anzeige"},
    {id = "nameplates", group = "KAMPF-UI",  name = "Nameplates",      short = "Plates",  icon = CUSTOM_ICONS.nameplates, desc = "Feindliche und freundliche Nameplates"},
    {id = "fct",        group = "KAMPF-UI",  name = "Combat Text",     short = "Text",    icon = CUSTOM_ICONS.fct,        desc = "Schwebender Kampftext"},
    {id = "chat",       group = "INTERFACE", name = "Chat",            short = "Chat",    icon = CUSTOM_ICONS.chat,       desc = "Chatfenster- und Nachrichten-Einstellungen"},
    {id = "minimap",    group = "INTERFACE", name = "Minimap",         short = "Map",     icon = CUSTOM_ICONS.minimap,    desc = "Minimap-Anpassung"},
    {id = "tooltip",    group = "INTERFACE", name = "Tooltip",         short = "Tooltip", icon = CUSTOM_ICONS.tooltip,    desc = "Tooltip-Aussehen und Infos"},
    {id = "bags",       group = "INTERFACE", name = "Bags",            short = "Bags",    icon = CUSTOM_ICONS.bags,       desc = "Inventar- und Taschen-Einstellungen"},
    {id = "xpbar",      group = "INTERFACE", name = "XP/Rep Bar",      short = "XP",      icon = CUSTOM_ICONS.xpbar,      desc = "Erfahrungs- und Ruf-Leisten"},
    {id = "skins",      group = "INTERFACE", name = "Skins",           short = "Skins",   icon = CUSTOM_ICONS.skins,      desc = "UI-Frame-Skinning-Optionen"},
    {id = "qol",        group = "INTERFACE", name = "Quality of Life", short = "QoL",     icon = CUSTOM_ICONS.qol,        desc = "Komfort-Funktionen"},
    {id = "pvp",        group = "KAMPF",     name = "PvP",             short = "PvP",     icon = CUSTOM_ICONS.pvp,        desc = "PvP-bezogene Funktionen", show = function() return JugoUI.HAS_ARENA end},
    {id = "pve",        group = "KAMPF",     name = "PvE",             short = "PvE",     icon = CUSTOM_ICONS.pve,        desc = "PvE- und Dungeon-Funktionen", show = function() return JugoUI.HAS_PVE_MODULE end},
    {id = "profiles",   group = "SYSTEM",    name = "Profile",         short = "Profile", icon = CUSTOM_ICONS.profiles,   desc = "Addon-Profile verwalten"},
    {id = "debug",      group = "SYSTEM",    name = "Debug",           short = "Debug",   icon = CUSTOM_ICONS.debug,      desc = "Fehler-Log & Diagnose"},
    {id = "credits",    group = "SYSTEM",    name = "Credits",         short = "Credits", icon = CUSTOM_ICONS.credits,    desc = "Credits und Über"},
}

-- Helper: Get DB value safely
local function GetDB(section, key, default)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile[section] then
        if JugoUI.db.profile[section][key] ~= nil then
            return JugoUI.db.profile[section][key]
        end
    end
    return default
end

-- Helper: Set DB value safely
local function SetDB(section, key, value)
    if JugoUI.db and JugoUI.db.profile then
        JugoUI.db.profile[section] = JugoUI.db.profile[section] or {}
        JugoUI.db.profile[section][key] = value
    end
end

-- Create the main config frame
function Config:CreateFrame()
    if self.frame then return self.frame end

    -- Get saved theme color
    local tr, tg, tb = GetThemeColor()

    local frame = CreateFrame("Frame", "JugoUI_ConfigFrame", UIParent, "BackdropTemplate")
    frame:SetSize(920, 720)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetFrameLevel(100)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)

    -- Glossy window body + soft drop shadow for depth
    D.Shadow(frame, 18, 0.6)
    D.Gloss(frame, "window", false)

    -- Optional custom (painted) settings background + frame, swappable via the
    -- skin slots Config/Window_BG + Config/Window_Border. Opt-in (Skins panel)
    -- so the default look is unchanged until painted ChatGPT art is dropped in.
    if GetDB("skins", "customFrame", false) and JugoUI.Skin then
        local sBG = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
        sBG:SetPoint("TOPLEFT", 1, -1)
        sBG:SetPoint("BOTTOMRIGHT", -1, 1)
        sBG:SetTexture(JugoUI.Skin:Tex("settings", "background"))
        frame.skinBG = sBG

        local sBorder = frame:CreateTexture(nil, "OVERLAY", nil, 7)
        sBorder:SetPoint("TOPLEFT", -8, 8)
        sBorder:SetPoint("BOTTOMRIGHT", 8, -8)
        sBorder:SetTexture(JugoUI.Skin:Tex("settings", "border"))
        frame.skinBorder = sBorder
    end

    -- Glossy header bar
    local header = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    header:SetHeight(64)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, 0)
    D.Gloss(header, "panel", true)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)

    -- Accent line + soft green glow rising from the header's bottom edge
    local headerGlow = header:CreateTexture(nil, "ARTWORK", nil, 1)
    headerGlow:SetHeight(16)
    headerGlow:SetPoint("BOTTOMLEFT", 0, 0)
    headerGlow:SetPoint("BOTTOMRIGHT", 0, 0)
    headerGlow:SetTexture(D.WHITE)
    headerGlow:SetBlendMode("ADD")
    JugoUI.Util.SetGradient(headerGlow, "VERTICAL", tr, tg, tb, 0, tr, tg, tb, 0.14)

    local headerAccent = header:CreateTexture(nil, "OVERLAY", nil, 3)
    headerAccent:SetHeight(2)
    headerAccent:SetPoint("BOTTOMLEFT", 0, 0)
    headerAccent:SetPoint("BOTTOMRIGHT", 0, 0)
    headerAccent:SetTexture(D.WHITE)
    JugoUI.Util.SetGradient(headerAccent, "HORIZONTAL", tr, tg, tb, 0.9, tr, tg, tb, 0.1)

    -- Logo mark: flat square with the accent letter
    local iconBg = CreateFrame("Frame", nil, header, "BackdropTemplate")
    iconBg:SetSize(34, 34)
    iconBg:SetPoint("LEFT", 18, 1)
    iconBg:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    iconBg:SetBackdropColor(tr * 0.20, tg * 0.20, tb * 0.20, 1)
    iconBg:SetBackdropBorderColor(tr, tg, tb, 0.5)

    local iconText = iconBg:CreateFontString(nil, "OVERLAY")
    iconText:SetFont("Fonts\\FRIZQT__.TTF", 17, "")
    iconText:SetPoint("CENTER", 0, 0)
    iconText:SetText(string.format("|cff%02x%02x%02xJ|r", tr * 255, tg * 255, tb * 255))

    -- Title
    local title = header:CreateFontString(nil, "OVERLAY")
    title:SetFont("Fonts\\FRIZQT__.TTF", 18, "")
    title:SetPoint("LEFT", iconBg, "RIGHT", 12, 6)
    title:SetText(string.format("|cff%02x%02x%02xJugo|r|cffffffffUI|r", tr * 255, tg * 255, tb * 255))

    -- Subtitle
    local subtitle = header:CreateFontString(nil, "OVERLAY")
    subtitle:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -2)
    subtitle:SetText("|cff6a6a72Settings|r")

    -- Version (subtle, next to title)
    local versionText = header:CreateFontString(nil, "OVERLAY")
    versionText:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    versionText:SetPoint("LEFT", title, "RIGHT", 10, 0)
    versionText:SetText(string.format("|cff9a9aa6v%s|r", JugoUI.VERSION or "1.0"))

    -- Store header elements for theme updates
    self.headerElements = {
        headerAccent = headerAccent,
        iconBg = iconBg,
        iconText = iconText,
        title = title,
        versionText = versionText,
    }

    -- Search box in header
    local searchBox = CreateFrame("EditBox", "JugoUI_SearchBox", header, "BackdropTemplate")
    searchBox:SetSize(150, 26)
    searchBox:SetPoint("RIGHT", -360, 0)
    searchBox:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    searchBox:SetBackdropColor(DC.input[1], DC.input[2], DC.input[3], 1)
    searchBox:SetBackdropBorderColor(1, 1, 1, 0.12)
    searchBox:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    searchBox:SetTextColor(1, 1, 1)
    searchBox:SetTextInsets(28, 8, 0, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetMaxLetters(50)
    searchBox:EnableMouse(true)

    -- Search icon
    local searchIcon = searchBox:CreateTexture(nil, "OVERLAY")
    searchIcon:SetSize(14, 14)
    searchIcon:SetPoint("LEFT", 8, 0)
    searchIcon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    searchIcon:SetVertexColor(0.6, 0.6, 0.6)

    -- Placeholder text
    local placeholder = searchBox:CreateFontString(nil, "OVERLAY")
    placeholder:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    placeholder:SetPoint("LEFT", 28, 0)
    placeholder:SetText("Search settings...")
    placeholder:SetTextColor(0.4, 0.4, 0.4)
    searchBox.placeholder = placeholder

    -- Clear button
    local clearBtn = CreateFrame("Button", nil, searchBox)
    clearBtn:SetSize(16, 16)
    clearBtn:SetPoint("RIGHT", -6, 0)
    clearBtn:Hide()

    local clearText = clearBtn:CreateFontString(nil, "OVERLAY")
    clearText:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    clearText:SetPoint("CENTER", 0, 1)
    clearText:SetText("×")
    clearText:SetTextColor(0.5, 0.5, 0.5)

    clearBtn:SetScript("OnClick", function()
        searchBox:SetText("")
        searchBox:ClearFocus()
    end)
    clearBtn:SetScript("OnEnter", function() clearText:SetTextColor(1, 1, 1) end)
    clearBtn:SetScript("OnLeave", function() clearText:SetTextColor(0.5, 0.5, 0.5) end)
    searchBox.clearBtn = clearBtn

    -- Search box focus effects
    searchBox:SetScript("OnEditFocusGained", function(self)
        self:SetBackdropBorderColor(tr, tg, tb, 1)
        searchIcon:SetVertexColor(tr, tg, tb)
        placeholder:Hide()
    end)

    searchBox:SetScript("OnEditFocusLost", function(self)
        self:SetBackdropBorderColor(1, 1, 1, 0.12)
        searchIcon:SetVertexColor(0.6, 0.6, 0.6)
        if self:GetText() == "" then
            placeholder:Show()
        end
    end)


    searchBox:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)

    searchBox:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)

    -- Search functionality
    searchBox:SetScript("OnTextChanged", function(self, userInput)
        local text = self:GetText():lower()

        if text == "" then
            placeholder:Show()
            clearBtn:Hide()
            -- Reset category highlighting
            if Config.categoryButtons then
                for _, btn in pairs(Config.categoryButtons) do
                    btn:SetAlpha(1)
                    btn.searchMatch = nil
                    if btn.bg then btn.bg:SetAlpha(0) end
                end
            end
            -- Hide search results panel if exists
            if Config.searchResultsPanel then
                Config.searchResultsPanel:Hide()
            end
        else
            placeholder:Hide()
            clearBtn:Show()
            Config:PerformSearch(text)
        end
    end)

    self.searchBox = searchBox
    self.headerElements.searchBox = searchBox

    -- Create confirmation popup for reset
    if not StaticPopupDialogs["JUGOUI_RESET_CONFIRM"] then
        StaticPopupDialogs["JUGOUI_RESET_CONFIRM"] = {
            text = JugoUI.T and JugoUI.T("Wirklich alle JugoUI-Einstellungen auf Standard zurücksetzen?") or "Wirklich alle JugoUI-Einstellungen auf Standard zurücksetzen?",
            button1 = "Ja",
            button2 = "Nein",
            OnAccept = function()
                JugoUI.Database:ResetProfile()
                ReloadUI()
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
        }
    end

    -- Header action buttons (right side, before close)
    local function CreateHeaderButton(text, tooltip, onClick, xOffset, color)
        if JugoUI.T then text = JugoUI.T(text); tooltip = JugoUI.T(tooltip) end
        local btn = CreateFrame("Button", nil, header, "BackdropTemplate")
        btn:SetSize(68, 24)
        btn:SetPoint("RIGHT", xOffset, 0)
        btn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        btn:SetBackdropColor(DC.card[1], DC.card[2], DC.card[3], 1)
        btn:SetBackdropBorderColor(1, 1, 1, 0.10)

        local btnText = btn:CreateFontString(nil, "OVERLAY")
        btnText:SetFont(FONT, D.font.small, "")
        btnText:SetPoint("CENTER")
        btnText:SetText(text)
        btnText:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)

        btn:SetScript("OnClick", onClick)
        btn:SetScript("OnEnter", function(self)
            self:SetBackdropColor(color.r * 0.22, color.g * 0.22, color.b * 0.22, 1)
            self:SetBackdropBorderColor(color.r, color.g, color.b, 0.85)
            btnText:SetTextColor(color.r, color.g, color.b, 1)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(tooltip, 1, 1, 1)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(self)
            self:SetBackdropColor(DC.card[1], DC.card[2], DC.card[3], 1)
            self:SetBackdropBorderColor(1, 1, 1, 0.10)
            btnText:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)
            GameTooltip:Hide()
        end)
        return btn
    end

    -- Header action row (right -> left): Unlock All, Lock All, Reload, Reset.
    -- ("Speichern" entfernt -- war identisch mit "Neu laden", beide nur ReloadUI.)
    CreateHeaderButton("Unlock All", "Alle Elemente entsperren (Fenster schließt, dann ziehen)", function()
        if UnlockAllElements then UnlockAllElements() end
        if Config.frame then Config.frame:Hide() end
    end, -55, {r = 0.3, g = 0.85, b = 0.45})

    CreateHeaderButton("Lock All", "Alle Elemente wieder sperren", function()
        if LockAllElements then LockAllElements() end
    end, -130, {r = 0.7, g = 0.7, b = 0.75})

    -- Reload button (orange/yellow)
    local reloadBtn = CreateHeaderButton("Neu laden", "Einstellungen übernehmen und UI neu laden", function()
        print("|cff00ff00JugoUI:|r Einstellungen werden übernommen, UI lädt neu …")
        ReloadUI()
    end, -205, {r = 0.9, g = 0.7, b = 0.2})

    -- Reset button (red)
    local resetBtn = CreateHeaderButton("Zurücksetzen", "Alle Einstellungen auf Standard zurücksetzen", function()
        StaticPopup_Show("JUGOUI_RESET_CONFIRM")
    end, -280, {r = 0.8, g = 0.3, b = 0.3})

    -- Close button with modern style
    local closeBtn = CreateFrame("Button", nil, header, "BackdropTemplate")
    closeBtn:SetSize(32, 32)
    closeBtn:SetPoint("RIGHT", -15, 0)
    closeBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    closeBtn:SetBackdropColor(DC.card[1], DC.card[2], DC.card[3], 1)
    closeBtn:SetBackdropBorderColor(1, 1, 1, 0.10)
    closeBtn:SetScript("OnClick", function() frame:Hide() end)

    local closeText = closeBtn:CreateFontString(nil, "OVERLAY")
    closeText:SetFont("Fonts\\FRIZQT__.TTF", 16, "")
    closeText:SetPoint("CENTER", 0, 0)
    closeText:SetText("×")
    closeText:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)

    closeBtn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(DC.danger[1] * 0.25, DC.danger[2] * 0.25, DC.danger[3] * 0.25, 1)
        self:SetBackdropBorderColor(DC.danger[1], DC.danger[2], DC.danger[3], 0.85)
        closeText:SetTextColor(DC.danger[1], DC.danger[2], DC.danger[3], 1)
    end)
    closeBtn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(DC.card[1], DC.card[2], DC.card[3], 1)
        self:SetBackdropBorderColor(1, 1, 1, 0.10)
        closeText:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)
    end)

    -- ===== Icon-Dock-Rail (activity-bar layout, icon-only, grouped) =====
    local sidebarContainer = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    sidebarContainer:SetWidth(168)
    sidebarContainer:SetPoint("TOPLEFT", 0, -60)
    sidebarContainer:SetPoint("BOTTOMLEFT", 0, 25)
    sidebarContainer:SetBackdrop({ bgFile = D.WHITE })
    sidebarContainer:SetBackdropColor(0.030, 0.032, 0.040, 1)
    local sbGrad = sidebarContainer:CreateTexture(nil, "BACKGROUND", nil, 1)
    sbGrad:SetAllPoints()
    sbGrad:SetTexture(D.WHITE)
    JugoUI.Util.SetGradient(sbGrad, "VERTICAL", 0.075, 0.080, 0.090, 1, 0.030, 0.032, 0.040, 1)
    local sbEdge = sidebarContainer:CreateTexture(nil, "ARTWORK")
    sbEdge:SetWidth(1)
    sbEdge:SetPoint("TOPRIGHT", 0, 0)
    sbEdge:SetPoint("BOTTOMRIGHT", 0, 0)
    sbEdge:SetColorTexture(1, 1, 1, 0.06)

    -- Scrollable rail (scrollbar hidden; mouse wheel scrolls)
    local sidebarScroll = CreateFrame("ScrollFrame", nil, sidebarContainer, "UIPanelScrollFrameTemplate")
    sidebarScroll:SetPoint("TOPLEFT", 0, -5)
    sidebarScroll:SetPoint("BOTTOMRIGHT", 0, 5)

    -- Hide the clunky default scroll chrome (arrows ragged into the layout);
    -- the mouse wheel still scrolls. Used for both scroll frames.
    local function SlimScrollbar(sf)
        local sb = sf.ScrollBar or (sf.GetName and sf:GetName() and _G[sf:GetName() .. "ScrollBar"])
        if not sb then return end
        for _, key in ipairs({ "ScrollUpButton", "ScrollDownButton", "Back", "Forward", "Track" }) do
            local child = sb[key]
            if child then child:SetAlpha(0); if child.EnableMouse then child:EnableMouse(false) end end
        end
        sb:SetWidth(8)
        sb:SetAlpha(0.35)
        -- Replace the chunky default thumb (the stray grey square) with a
        -- slim translucent pill, like a phone scroll indicator
        local thumb = sb.GetThumbTexture and sb:GetThumbTexture()
        if thumb then
            thumb:SetTexture(D.WHITE)
            thumb:SetVertexColor(1, 1, 1, 0.22)
            thumb:SetSize(3, 44)
        end
    end
    Config.SlimScrollbar = SlimScrollbar
    SlimScrollbar(sidebarScroll)

    local sidebar = CreateFrame("Frame", nil, sidebarScroll)
    sidebar:SetWidth(168)
    sidebar:SetHeight(#CATEGORIES * 28 + 140)
    sidebarScroll:SetScrollChild(sidebar)

    self:CreateCategoryButtons(sidebar)
    frame.sidebarContainer = sidebarContainer

    -- ===== Content area: breadcrumb header + panel scroll + footer =====
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", sidebarContainer, "TOPRIGHT", 0, 5)
    content:SetPoint("BOTTOMRIGHT", -1, 25)

    -- Breadcrumb: big category icon + name + description
    local crumb = CreateFrame("Frame", nil, content)
    crumb:SetHeight(52)
    crumb:SetPoint("TOPLEFT", 0, 0)
    crumb:SetPoint("TOPRIGHT", 0, 0)

    local crumbBand = crumb:CreateTexture(nil, "BACKGROUND")
    crumbBand:SetAllPoints()
    crumbBand:SetTexture(D.WHITE)
    JugoUI.Util.SetGradient(crumbBand, "HORIZONTAL", tr, tg, tb, 0.10, tr, tg, tb, 0)

    local crumbIcon = crumb:CreateTexture(nil, "ARTWORK")
    crumbIcon:SetSize(28, 28)
    crumbIcon:SetPoint("LEFT", 16, 0)

    local crumbTitle = crumb:CreateFontString(nil, "OVERLAY")
    crumbTitle:SetFont("Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
    crumbTitle:SetPoint("TOPLEFT", 58, -10)
    crumbTitle:SetTextColor(1, 1, 1)

    local crumbDesc = crumb:CreateFontString(nil, "OVERLAY")
    crumbDesc:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    crumbDesc:SetPoint("TOPLEFT", 58, -30)
    crumbDesc:SetTextColor(0.70, 0.72, 0.78)

    local crumbLine = crumb:CreateTexture(nil, "ARTWORK")
    crumbLine:SetPoint("BOTTOMLEFT", 0, 0)
    crumbLine:SetPoint("BOTTOMRIGHT", 0, 0)
    crumbLine:SetHeight(1)
    crumbLine:SetColorTexture(1, 1, 1, 0.07)

    frame.crumb = { icon = crumbIcon, title = crumbTitle, desc = crumbDesc }

    local scrollFrame = CreateFrame("ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 12, -58)
    scrollFrame:SetPoint("BOTTOMRIGHT", -22, 6)
    Config.SlimScrollbar(scrollFrame)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(820, 2600)
    scrollFrame:SetScrollChild(scrollChild)
    frame.scrollChild = scrollChild
    frame.scrollFrame = scrollFrame

    self:CreateContentPanels(scrollChild)

    -- Footer status bar
    local footer = CreateFrame("Frame", nil, frame)
    footer:SetHeight(24)
    footer:SetPoint("BOTTOMLEFT", 1, 1)
    footer:SetPoint("BOTTOMRIGHT", -1, 1)
    local footBg = footer:CreateTexture(nil, "BACKGROUND")
    footBg:SetAllPoints()
    footBg:SetTexture(D.WHITE)
    JugoUI.Util.SetGradient(footBg, "VERTICAL", 0.05, 0.052, 0.062, 1, 0.025, 0.027, 0.034, 1)
    local footLine = footer:CreateTexture(nil, "ARTWORK")
    footLine:SetPoint("TOPLEFT", 0, 0)
    footLine:SetPoint("TOPRIGHT", 0, 0)
    footLine:SetHeight(1)
    footLine:SetColorTexture(1, 1, 1, 0.06)

    local footLeft = footer:CreateFontString(nil, "OVERLAY")
    footLeft:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
    footLeft:SetPoint("LEFT", 12, 0)
    footLeft:SetText(string.format("|cff9a9aa6JugoUI v%s '%s'|r", JugoUI.VERSION or "1.0", JugoUI.VERSION_NAME or ""))

    local footRight = footer:CreateFontString(nil, "OVERLAY")
    footRight:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
    footRight:SetPoint("RIGHT", -12, 0)
    footRight:SetText("|cff9a9aa6Unlock All = alles verschiebbar  ·  Änderungen meist sofort, Module nach Reload|r")

    frame:Hide()
    self.frame = frame

    -- Fill the breadcrumb for the initial category (SelectCategory early-returns
    -- for the already-current one, so it never runs on first open)
    local first = self.categoryById and self.categoryById[self.currentCategory or "general"]
    if first then
        frame.crumb.icon:SetTexture(first.icon)
        if USE_NATIVE_ICONS then frame.crumb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        local ct = USE_NATIVE_ICONS and { 1, 1, 1 } or CATEGORY_TINT[first.id]
        if ct then frame.crumb.icon:SetVertexColor(ct[1], ct[2], ct[3]) end
        frame.crumb.title:SetText(JugoUI.T(first.name))
        frame.crumb.desc:SetText(JugoUI.T(first.desc or ""))
    end

    tinsert(UISpecialFrames, "JugoUI_ConfigFrame")

    return frame
end

-- Icon-dock rail buttons: icon-only (Discord/VS-Code activity bar), grouped
-- with thin separators; name + description live in the tooltip and the
-- breadcrumb header. Field names (bg/glow/highlight/icon) stay compatible
-- with AnimateButtonSelect and the search highlighting.
function Config:CreateCategoryButtons(sidebar)
    local buttons = {}
    local y = -8
    local tr, tg, tb = GetThemeColor()
    local lastGroup

    self.categoryById = {}
    for _, c in ipairs(CATEGORIES) do self.categoryById[c.id] = c end

    -- Flavor-aware sidebar: hide categories whose modules aren't loaded on this
    -- client (e.g. PvP on Classic Era = no arena; PvE only on MoP/retail).
    local visibleCats = {}
    for _, c in ipairs(CATEGORIES) do
        local ok = not (c.retail and JugoUI.IS_CLASSIC)
        if ok and c.show and not c.show() then ok = false end
        if ok then visibleCats[#visibleCats + 1] = c end
    end

    for _, cat in ipairs(visibleCats) do
        -- Group caption (small uppercase label, iOS style)
        if cat.group ~= lastGroup then
            local cap = sidebar:CreateFontString(nil, "OVERLAY")
            cap:SetFont(FONT, 8, "")
            cap:SetPoint("TOPLEFT", 14, y - (lastGroup and 8 or 2))
            cap:SetText(JugoUI.T(cat.group))
            cap:SetTextColor(0.56, 0.58, 0.64, 1)
            cap:SetSpacing(1)
            y = y - (lastGroup and 22 or 16)
        end
        lastGroup = cat.group

        local btn = CreateFrame("Button", nil, sidebar)
        btn:SetSize(156, 26)
        btn:SetPoint("TOPLEFT", 6, y)

        -- Soft accent glow behind the active item
        local glow = btn:CreateTexture(nil, "BACKGROUND", nil, -2)
        glow:SetPoint("TOPLEFT", -6, 6)
        glow:SetPoint("BOTTOMRIGHT", 6, -6)
        glow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or D.WHITE)
        glow:SetBlendMode("ADD")
        glow:SetVertexColor(tr, tg, tb, 0)
        btn.glow = glow

        -- Hover background
        local bg = btn:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, 0.06)
        bg:SetAlpha(0)
        btn.bg = bg

        -- Active chip background (accent-tinted)
        local activeGrad = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
        activeGrad:SetAllPoints()
        activeGrad:SetTexture(D.WHITE)
        JugoUI.Util.SetGradient(activeGrad, "HORIZONTAL", tr, tg, tb, 0.22, tr, tg, tb, 0.04)
        activeGrad:SetAlpha(0)
        btn.activeGrad = activeGrad

        -- Left accent notch (active indicator)
        local highlight = btn:CreateTexture(nil, "ARTWORK")
        highlight:SetSize(3, 22)
        highlight:SetPoint("LEFT", -7, 0)
        highlight:SetColorTexture(tr, tg, tb, 1)
        highlight:SetAlpha(0)
        btn.highlight = highlight

        -- Real WoW icons: show full colour (no category tint) and crop the border.
        local tint = USE_NATIVE_ICONS and { 1, 1, 1 } or (CATEGORY_TINT[cat.id] or { 0.5, 0.5, 0.55 })
        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(22, 22)
        icon:SetPoint("LEFT", 7, 0)
        icon:SetTexture(cat.icon)
        if USE_NATIVE_ICONS then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        icon:SetVertexColor(tint[1], tint[2], tint[3])
        icon:SetAlpha(USE_NATIVE_ICONS and 1 or 0.9)
        btn.icon = icon
        btn.tint = tint

        -- Name next to the icon
        local text = btn:CreateFontString(nil, "OVERLAY")
        text:SetFont(FONT, 11, "")
        text:SetPoint("LEFT", icon, "RIGHT", 9, 0)
        text:SetText(JugoUI.T(cat.name))
        text:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)
        btn.text = text

        btn.categoryId = cat.id
        btn.categoryDesc = JugoUI.T(cat.desc)
        btn.categoryName = JugoUI.T(cat.name)

        btn:SetScript("OnEnter", function(self)
            if Config.currentCategory ~= self.categoryId then
                self.bg:SetAlpha(1)
                self.text:SetTextColor(0.95, 0.96, 1, 1)
                self.icon:SetAlpha(1)
            end
        end)

        btn:SetScript("OnLeave", function(self)
            if Config.currentCategory ~= self.categoryId then
                self.bg:SetAlpha(0)
                self.text:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)
                self.icon:SetAlpha(0.85)
            end
        end)

        btn:SetScript("OnClick", function(self)
            Config:SelectCategory(self.categoryId)
        end)

        buttons[cat.id] = btn
        y = y - 28
    end

    self.categoryButtons = buttons
end

-- Select category with animation
function Config:SelectCategory(categoryId)
    if self.currentCategory == categoryId then return end

    local previousCategory = self.currentCategory
    self.currentCategory = categoryId

    -- Update the breadcrumb header (icon + name + description)
    local cat = self.categoryById and self.categoryById[categoryId]
    if cat and self.frame and self.frame.crumb then
        self.frame.crumb.icon:SetTexture(cat.icon)
        if USE_NATIVE_ICONS then self.frame.crumb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        local ct = USE_NATIVE_ICONS and { 1, 1, 1 } or CATEGORY_TINT[cat.id]
        if ct then self.frame.crumb.icon:SetVertexColor(ct[1], ct[2], ct[3]) end
        self.frame.crumb.title:SetText(JugoUI.T(cat.name))
        self.frame.crumb.desc:SetText(JugoUI.T(cat.desc or ""))
    end

    -- Update button states with smooth transition
    for id, btn in pairs(self.categoryButtons) do
        if id == categoryId then
            -- Animate highlight in
            self:AnimateButtonSelect(btn, true)
        else
            -- Animate highlight out
            self:AnimateButtonSelect(btn, false)
        end
    end

    -- Animate panel transition
    local oldPanel = previousCategory and self.contentPanels[previousCategory]
    local newPanel = self.contentPanels[categoryId]

    -- New category starts at the top, with the scroll range fitted to its content
    if self.frame and self.frame.scrollFrame then
        self.frame.scrollFrame:SetVerticalScroll(0)
    end

    if oldPanel and oldPanel:IsShown() then
        -- Fade out old panel
        self:AnimatePanelTransition(oldPanel, false, function()
            oldPanel:Hide()
            if newPanel then
                newPanel:Show()
                self:AnimatePanelTransition(newPanel, true)
                self:FitScrollToPanel(newPanel)
            end
        end)
    else
        -- Just show new panel with fade in
        for id, panel in pairs(self.contentPanels) do
            if id ~= categoryId then
                panel:Hide()
            end
        end
        if newPanel then
            newPanel:Show()
            self:AnimatePanelTransition(newPanel, true)
            self:FitScrollToPanel(newPanel)
        end
    end
end

-- Size the scroll child to the shown panel's real content so short panels
-- don't scroll into a void and long panels aren't cut off at a fixed 2600px.
function Config:FitScrollToPanel(panel)
    local sc = self.frame and self.frame.scrollChild
    if not sc or not panel then return end
    -- Close the last section (heights come from the tracked vBottom, no
    -- measurement needed) and stack sections honoring collapsed states.
    Config.CloseSection(panel)
    self:RelayoutSections(panel)

    C_Timer.After(0, function()
        if not panel:IsShown() then return end
        local top = panel:GetTop()
        if not top then return end
        local bottom = top
        local function scan(region)
            if region.GetBottom then
                local b = region:GetBottom()
                if b and b < bottom then bottom = b end
            end
        end
        for _, r in ipairs({ panel:GetRegions() }) do scan(r) end
        for _, c in ipairs({ panel:GetChildren() }) do scan(c) end
        local h = (top - bottom) + 60
        sc:SetHeight(math.max(420, h))
    end)
end

-- Animate button selection
function Config:AnimateButtonSelect(btn, selected)
    local tr, tg, tb = GetThemeColor()
    if selected then
        if btn.activeGrad then btn.activeGrad:SetAlpha(1) end
        btn.bg:SetAlpha(0)
        btn.highlight:SetColorTexture(tr, tg, tb, 1)
        btn.highlight:SetAlpha(1)
        if btn.glow then btn.glow:SetVertexColor(tr, tg, tb, 0.28) end
        if btn.text then btn.text:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1) end
        if btn.chip and btn.chipTint then
            local c = btn.chipTint
            btn.chip:SetVertexColor(c[1], c[2], c[3], 1)
        end
        if btn.icon then
            local t = btn.tint or { 1, 1, 1 }
            btn.icon:SetVertexColor(t[1], t[2], t[3], 1)
        end
    else
        if btn.activeGrad then btn.activeGrad:SetAlpha(0) end
        btn.bg:SetAlpha(0)
        btn.highlight:SetAlpha(0)
        if btn.glow then btn.glow:SetVertexColor(tr, tg, tb, 0) end
        if btn.text then btn.text:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1) end
        if btn.chip and btn.chipTint then
            local c = btn.chipTint
            btn.chip:SetVertexColor(c[1] * 0.55, c[2] * 0.55, c[3] * 0.55, 1)
        end
        if btn.icon then
            local t = btn.tint or { 1, 1, 1 }
            btn.icon:SetVertexColor(t[1], t[2], t[3], 0.85)
        end
    end
end

-- Animate panel transition
function Config:AnimatePanelTransition(panel, fadeIn, callback)
    if not panel.transitionAnim then
        panel.transitionAnim = panel:CreateAnimationGroup()
        local fade = panel.transitionAnim:CreateAnimation("Alpha")
        fade:SetDuration(0.15)
        fade:SetSmoothing("OUT")
        panel.transitionAnim.fade = fade
    end

    local anim = panel.transitionAnim
    local fade = anim.fade

    anim:Stop()

    if fadeIn then
        panel:SetAlpha(0)
        fade:SetFromAlpha(0)
        fade:SetToAlpha(1)
    else
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0)
    end

    anim:SetScript("OnFinished", function()
        if fadeIn then
            panel:SetAlpha(1)
        end
        if callback then callback() end
    end)

    anim:Play()
end

-- Create content panels
function Config:CreateContentPanels(parent)
    self.contentPanels = {}

    self.contentPanels.general = self:CreateGeneralPanel(parent)
    self.contentPanels.unitframes = self:CreateUnitFramesPanel(parent)
    self.contentPanels.raidframes = self:CreateRaidFramesPanel(parent)
    self.contentPanels.debug = self:CreateDebugPanel(parent)
    self.contentPanels.castbar = self:CreateCastBarPanel(parent)
    self.contentPanels.actionbars = self:CreateActionBarsPanel(parent)
    self.contentPanels.buffs = self:CreateBuffsPanel(parent)
    self.contentPanels.bags = self:CreateBagsPanel(parent)
    self.contentPanels.chat = self:CreateChatPanel(parent)
    self.contentPanels.minimap = self:CreateMinimapPanel(parent)
    self.contentPanels.tooltip = self:CreateTooltipPanel(parent)
    self.contentPanels.nameplates = self:CreateNameplatesPanel(parent)
    self.contentPanels.fct = self:CreateFCTPanel(parent)
    self.contentPanels.xpbar = self:CreateXPBarPanel(parent)
    self.contentPanels.skins = self:CreateSkinsPanel(parent)
    self.contentPanels.qol = self:CreateQoLPanel(parent)
    self.contentPanels.pvp = self:CreatePvPPanel(parent)
    self.contentPanels.pve = self:CreatePvEPanel(parent)
    self.contentPanels.profiles = self:CreateProfilesPanel(parent)
    self.contentPanels.credits = self:CreateCreditsPanel(parent)

    -- Initialize first category (without animation on first load)
    self.currentCategory = nil  -- Reset so SelectCategory works
    for id, panel in pairs(self.contentPanels) do
        panel:Hide()
    end

    -- Show general panel and select it
    self.currentCategory = "general"
    if self.contentPanels.general then
        self.contentPanels.general:Show()
    end


    -- Update button state for general
    if self.categoryButtons and self.categoryButtons.general then
        self:AnimateButtonSelect(self.categoryButtons.general, true)
    end
end

-- Helper: Create section header
-- ============================================================
-- iOS-style widget kit (circle-masked knobs, pill switches, rows)
-- ============================================================
local ROW_W = 640
local CIRCLE = "Interface\\Masks\\CircleMaskScalable"

local function CircleTex(parent, layer, size, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetSize(size, size)
    t:SetTexture(D.WHITE)
    t:SetVertexColor(r, g, b, a or 1)
    pcall(t.SetMask, t, CIRCLE)
    return t
end

-- Real iOS switch: pill track (round caps) + sliding white round knob.
local function IOSToggle(parent, state, onChange)
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(42, 22)

    local capL = CircleTex(t, "BACKGROUND", 22, 1, 1, 1, 1)
    capL:SetPoint("LEFT", 0, 0)
    local capR = CircleTex(t, "BACKGROUND", 22, 1, 1, 1, 1)
    capR:SetPoint("RIGHT", 0, 0)
    local mid = t:CreateTexture(nil, "BACKGROUND")
    mid:SetPoint("TOPLEFT", 11, 0)
    mid:SetPoint("BOTTOMRIGHT", -11, 0)
    mid:SetTexture(D.WHITE)

    local knobShadow = CircleTex(t, "ARTWORK", 20, 0, 0, 0, 0.35)
    local knob = CircleTex(t, "OVERLAY", 17, 1, 1, 1, 1)

    local function paint()
        local tr, tg, tb = GetThemeColor()
        if t.state then
            capL:SetVertexColor(tr, tg, tb, 1)
            capR:SetVertexColor(tr, tg, tb, 1)
            mid:SetVertexColor(tr, tg, tb, 1)
            knob:ClearAllPoints();       knob:SetPoint("RIGHT", -3, 0)
            knobShadow:ClearAllPoints(); knobShadow:SetPoint("RIGHT", -2, -1)
        else
            capL:SetVertexColor(0.28, 0.29, 0.33, 1)
            capR:SetVertexColor(0.28, 0.29, 0.33, 1)
            mid:SetVertexColor(0.28, 0.29, 0.33, 1)
            knob:ClearAllPoints();       knob:SetPoint("LEFT", 3, 0)
            knobShadow:ClearAllPoints(); knobShadow:SetPoint("LEFT", 4, -1)
        end
    end
    t.state = state and true or false
    paint()

    t:SetScript("OnClick", function()
        t.state = not t.state
        paint()
        if onChange then onChange(t.state) end
    end)
    function t:Set(v) t.state = v and true or false; paint() end
    return t
end

-- iOS row backdrop: consecutive rows share the same card colour + hairline
-- dividers, so each section reads as one inset-grouped card.
local function IOSRow(parent, y, height)
    local row = CreateFrame("Frame", nil, Config.SectionParent(parent))
    row:SetSize(ROW_W, height)
    row:SetPoint("TOPLEFT", 6, y)
    Config.SectionGrew(parent, y - height)
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.085, 0.088, 0.10, 0.92)
    local divider = row:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("BOTTOMLEFT", 12, 0)
    divider:SetPoint("BOTTOMRIGHT", -2, 0)
    divider:SetHeight(1)
    divider:SetColorTexture(1, 1, 1, 0.05)
    row:SetScript("OnEnter", function() bg:SetColorTexture(0.11, 0.115, 0.13, 0.95) end)
    row:SetScript("OnLeave", function() bg:SetColorTexture(0.085, 0.088, 0.10, 0.92) end)
    return row
end

-- Credits-style section boxes, collapsible.
-- Each section is a bordered card with a centered accent title. On panels with
-- panel._accordion = true the sections collapse to their header bar (click to
-- expand).
--
-- Trick that makes this cheap: every section has a `content` frame anchored so
-- its origin coincides with the PANEL origin. All children keep their absolute
-- panel-space coordinates -- they just get a different parent -- and move/hide
-- together with the section when it collapses.

-- Parent to create section content on (panel itself when no section is open)
function Config.SectionParent(parent)
    local sec = parent._openSection
    return (sec and sec.content) or parent
end

-- Track the lowest y a creator wrote into the open section
function Config.SectionGrew(parent, newY)
    local sec = parent._openSection
    if sec and newY < sec.vBottom then sec.vBottom = newY end
end

local function CloseSection(parent)
    local sec = parent._openSection
    if not sec then return end
    parent._openSection = nil
    sec.fullH = math.max(40, sec.vTop - sec.vBottom + 10)
    sec:SetHeight(sec.fullH)
end
Config.CloseSection = CloseSection

-- Re-stack all sections of a panel honoring collapsed states
function Config:RelayoutSections(panel)
    if not panel._sections then return end
    local shift = 0
    for _, sec in ipairs(panel._sections) do
        sec:ClearAllPoints()
        sec:SetPoint("TOPLEFT", 2, sec.vTop + shift)
        local collapsed = sec.collapsed
        sec:SetHeight(collapsed and 30 or (sec.fullH or 60))
        sec.content:SetShown(not collapsed)
        if sec.arrow then sec.arrow:SetText(collapsed and "+" or "-") end
        if collapsed then shift = shift + ((sec.fullH or 60) - 30) end
    end
end

function Config:CreateHeader(parent, y, text)
    if JugoUI.T then text = JugoUI.T(text) end
    CloseSection(parent)

    local tr, tg, tb = GetThemeColor()
    local sec = CreateFrame("Frame", nil, parent)
    sec:SetPoint("TOPLEFT", 2, y)
    sec:SetSize(ROW_W + 26, 60)
    sec.vTop = y
    sec.vBottom = y - 36
    sec.title = text

    -- Box visuals as the section's own regions; content children render above
    local bg = sec:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetAllPoints()
    bg:SetColorTexture(0.045, 0.05, 0.065, 0.92)
    local function edge(p1, p2)
        local t = sec:CreateTexture(nil, "BACKGROUND", nil, -6)
        t:SetColorTexture(0.30, 0.32, 0.38, 0.9)
        t:SetPoint(p1); t:SetPoint(p2)
        return t
    end
    edge("TOPLEFT", "TOPRIGHT"):SetHeight(1)
    edge("BOTTOMLEFT", "BOTTOMRIGHT"):SetHeight(1)
    edge("TOPLEFT", "BOTTOMLEFT"):SetWidth(1)
    edge("TOPRIGHT", "BOTTOMRIGHT"):SetWidth(1)

    local header = sec:CreateFontString(nil, "OVERLAY")
    header:SetFont(FONT, 12, "")
    header:SetPoint("TOP", 0, -9)
    header:SetText(text)
    header:SetTextColor(
        math.min(1, tr * 0.6 + 0.4),
        math.min(1, tg * 0.6 + 0.4),
        math.min(1, tb * 0.6 + 0.4), 1)

    local rule = sec:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("TOPLEFT", 1, -29)
    rule:SetPoint("TOPRIGHT", -1, -29)
    rule:SetHeight(1)
    rule:SetColorTexture(1, 1, 1, 0.06)

    -- Content frame whose origin == panel origin (absolute coords keep working)
    local content = CreateFrame("Frame", nil, sec)
    content:SetSize(1, 1)
    content:SetPoint("TOPLEFT", sec, "TOPLEFT", -2, -y)
    sec.content = content

    -- Collapsible header bar (accordion panels only). Sections start EXPANDED
    -- so you get the full overview at a glance -- the arrow lets you collapse a
    -- section you don't care about, rather than having to open each one.
    if parent._accordion then
        sec.collapsed = false

        local arrow = sec:CreateFontString(nil, "OVERLAY")
        arrow:SetFont(FONT, 14, "")
        arrow:SetPoint("RIGHT", -12, 0)
        arrow:SetPoint("TOP", 0, -8)
        arrow:SetTextColor(tr, tg, tb, 0.6)
        arrow:SetText("-")
        sec.arrow = arrow

        local btn = CreateFrame("Button", nil, sec)
        btn:SetPoint("TOPLEFT", 0, 0)
        btn:SetPoint("TOPRIGHT", 0, 0)
        btn:SetHeight(30)
        btn:SetScript("OnClick", function()
            sec.collapsed = not sec.collapsed
            Config:RelayoutSections(parent)
            Config:FitScrollToPanel(parent)
        end)
        btn:SetScript("OnEnter", function() bg:SetColorTexture(0.07, 0.078, 0.10, 0.95) end)
        btn:SetScript("OnLeave", function() bg:SetColorTexture(0.045, 0.05, 0.065, 0.92) end)
    end

    parent._sections = parent._sections or {}
    table.insert(parent._sections, sec)
    parent._openSection = sec

    return y - 36
end

-- Loose description text, section-aware (replaces hand-rolled FontStrings)
-- Loose description text. Self-measuring: returns the NEW y already advanced
-- past the (possibly multi-line / word-wrapped) text, so callers never have to
-- guess a fixed offset -- long German strings that wrap no longer overlap the
-- next widget. Use as: y = self:CreateDesc(panel, y, "...")
function Config:CreateDesc(parent, y, text)
    if JugoUI.T then text = JugoUI.T(text) end
    local fs = Config.SectionParent(parent):CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, 9, "")
    fs:SetPoint("TOPLEFT", 12, y)
    fs:SetWidth(ROW_W - 24)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    fs:SetTextColor(0.74, 0.76, 0.82, 1)
    fs:SetText(text)
    local h = fs:GetStringHeight() or 12
    if h < 12 then h = 12 end
    fs._consumed = math.ceil(h) + 8
    return y - fs._consumed
end

-- Helper: iOS settings row -- label (+ small grey description underneath) on
-- the LEFT, pill switch on the RIGHT, hairline divider at the bottom.
function Config:CreateCheckbox(parent, y, label, section, key, default, desc, realtimeCallback)
    if JugoUI.T then label = JugoUI.T(label); desc = JugoUI.T(desc) end
    local height = desc and 44 or 36
    local row = IOSRow(parent, y, height)

    local text = row:CreateFontString(nil, "OVERLAY")
    text:SetFont(FONT, 12, "")
    text:SetPoint("TOPLEFT", 12, desc and -8 or -11)
    text:SetText(label)
    text:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1)

    if desc then
        local descText = row:CreateFontString(nil, "OVERLAY")
        descText:SetFont(FONT, 9, "")
        descText:SetPoint("TOPLEFT", 12, -24)
        descText:SetWidth(ROW_W - 80)
        descText:SetJustifyH("LEFT")
        descText:SetMaxLines(1)
        descText:SetTextColor(0.66, 0.68, 0.74, 1)
        descText:SetText(desc)
    end

    local toggle = IOSToggle(row, GetDB(section, key, default), function(state)
        SetDB(section, key, state)
        if realtimeCallback then realtimeCallback(state, section, key) end
    end)
    toggle:SetPoint("RIGHT", -12, 0)

    return y - height
end

-- Helper: iOS slider row -- label top-left, live value top-right (accent),
-- full-width track with round white knob underneath.
function Config:CreateSlider(parent, y, label, section, key, minVal, maxVal, step, default, realtimeCallback)
    if JugoUI.T then label = JugoUI.T(label) end
    local tr, tg, tb = GetThemeColor()
    local height = 50
    local row = IOSRow(parent, y, height)

    local labelText = row:CreateFontString(nil, "OVERLAY")
    labelText:SetFont(FONT, 12, "")
    labelText:SetPoint("TOPLEFT", 12, -8)
    labelText:SetText(label)
    labelText:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1)

    local value = GetDB(section, key, default)

    -- Integer steps show whole numbers; fractional steps keep two decimals
    local function FormatVal(v)
        if step >= 1 then return string.format("%.0f", v) end
        local s = string.format("%.2f", v)
        s = s:gsub("0+$", ""):gsub("%.$", "")
        return s
    end

    local valueText = row:CreateFontString(nil, "OVERLAY")
    valueText:SetFont(FONT, 12, "")
    valueText:SetPoint("TOPRIGHT", -12, -8)
    valueText:SetText(FormatVal(value))
    valueText:SetTextColor(tr, tg, tb, 1)

    -- Full-width track (4px, rounded feel via low height) + accent fill
    local container = CreateFrame("Frame", nil, row)
    container:SetHeight(14)
    container:SetPoint("BOTTOMLEFT", 12, 6)
    container:SetPoint("BOTTOMRIGHT", -12, 6)

    local track = container:CreateTexture(nil, "BACKGROUND")
    track:SetHeight(4)
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)
    track:SetColorTexture(0.22, 0.23, 0.27, 1)

    local trackFill = container:CreateTexture(nil, "ARTWORK")
    trackFill:SetHeight(4)
    trackFill:SetPoint("LEFT", 0, 0)
    trackFill:SetColorTexture(tr, tg, tb, 1)

    local slider = CreateFrame("Slider", nil, container)
    slider:SetAllPoints()
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)

    -- Round white knob (iOS)
    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(14, 14)
    thumb:SetTexture(D.WHITE)
    pcall(thumb.SetMask, thumb, CIRCLE)
    slider:SetThumbTexture(thumb)

    slider:SetValue(value)

    local function UpdateTrackFill()
        local pct = (slider:GetValue() - minVal) / math.max(1e-6, (maxVal - minVal))
        trackFill:SetWidth(math.max(1, container:GetWidth() * pct))
    end
    container:SetScript("OnSizeChanged", UpdateTrackFill)
    UpdateTrackFill()

    slider:SetScript("OnValueChanged", function(self, val)
        val = math.floor(val / step + 0.5) * step
        -- Strip float noise (0.30000000000000004 -> 0.3) before saving
        if step < 1 then val = tonumber(string.format("%.2f", val)) end
        valueText:SetText(FormatVal(val))
        SetDB(section, key, val)
        UpdateTrackFill()
        if realtimeCallback then realtimeCallback(val, section, key) end
    end)

    return y - height
end

-- iOS-style SEGMENTED control: a label with a row of mutually-exclusive segment
-- buttons (one-click choice, far clearer than a dropdown for <=5 options).
-- options = { { value="2d", label="2D" }, ... }
function Config:CreateSegmented(parent, y, label, section, key, options, default, callback)
    if JugoUI.T then
        label = JugoUI.T(label)
        for _, o in ipairs(options) do o.label = JugoUI.T(o.label) end
    end
    local tr, tg, tb = GetThemeColor()
    local height = 44
    local row = IOSRow(parent, y, height)

    local labelText = row:CreateFontString(nil, "OVERLAY")
    labelText:SetFont(FONT, 12, "")
    labelText:SetPoint("TOPLEFT", 12, -8)
    labelText:SetText(label)
    labelText:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1)

    -- full-width segmented bar along the bottom of the row
    local bar = CreateFrame("Frame", nil, row)
    bar:SetHeight(20)
    bar:SetPoint("BOTTOMLEFT", 12, 6)
    bar:SetPoint("BOTTOMRIGHT", -12, 6)
    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(0.16, 0.17, 0.20, 1)

    local n = #options
    local segs = {}
    local current = GetDB(section, key, default)

    local function repaint()
        current = GetDB(section, key, default)
        for _, s in ipairs(segs) do
            local active = s.value == current
            s.fill:SetColorTexture(tr, tg, tb, active and 0.9 or 0)
            s.txt:SetTextColor(active and 0.05 or 0.8, active and 0.05 or 0.82, active and 0.07 or 0.88, 1)
        end
    end

    for i, opt in ipairs(options) do
        local seg = CreateFrame("Button", nil, bar)
        seg:SetPoint("TOPLEFT", bar, "TOPLEFT", (i - 1) / n * (ROW_W - 24), 0)
        seg:SetSize((ROW_W - 24) / n, 20)
        local fill = seg:CreateTexture(nil, "ARTWORK")
        fill:SetAllPoints()
        fill:SetColorTexture(tr, tg, tb, 0)
        seg.fill = fill
        if i > 1 then
            local divider = seg:CreateTexture(nil, "OVERLAY")
            divider:SetPoint("LEFT", 0, 0); divider:SetSize(1, 20)
            divider:SetColorTexture(0, 0, 0, 0.4)
        end
        local txt = seg:CreateFontString(nil, "OVERLAY")
        txt:SetFont(FONT, 10, "OUTLINE")
        txt:SetPoint("CENTER")
        txt:SetText(opt.label)
        seg.txt = txt
        seg.value = opt.value
        seg:SetScript("OnClick", function()
            SetDB(section, key, opt.value)
            repaint()
            if callback then callback(opt.value, section, key) end
        end)
        segs[#segs + 1] = seg
    end
    repaint()

    return y - height
end

-- Realtime update callback for minimap
local function UpdateMinimapRealtime(val, section, key)
    if JugoUI.Minimap and JugoUI.Minimap.ApplySettings then
        JugoUI.Minimap:ApplySettings()
    end
end

-- Realtime update callback for bags
local function UpdateBagsRealtime(val, section, key)
    if JugoUI.Bags and JugoUI.Bags.ApplySettings then
        JugoUI.Bags:ApplySettings()
    end
end

-- Colored action button: filled, bold white text, color picked
-- from the label (green = unlock/test/apply, orange = lock, red = reset/clear,
-- accent for the rest). Compact width.
local BUTTON_COLORS = {
    green  = { 0.13, 0.62, 0.30 },
    orange = { 0.85, 0.50, 0.12 },
    red    = { 0.78, 0.22, 0.22 },
}
local function ButtonColorFor(label)
    local l = label:lower()
    if l:find("reset") or l:find("leeren") or l:find("löschen") then return BUTTON_COLORS.red end
    if l:find("unlock") or l:find("entsperren") or l:find("test") or l:find("apply")
        or l:find("aktualisieren") or l:find("keybind") then return BUTTON_COLORS.green end
    if l:find("lock") or l:find("sperren") then return BUTTON_COLORS.orange end
    local tr, tg, tb = GetThemeColor()
    return { tr * 0.75, tg * 0.75, tb * 0.75 }
end

function Config:CreateButton(parent, y, label, onClick)
    if JugoUI.T then label = JugoUI.T(label) end
    local btn = CreateFrame("Button", nil, Config.SectionParent(parent), "BackdropTemplate")
    btn:SetPoint("TOPLEFT", 12, y)
    btn:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = 1 })
    Config.SectionGrew(parent, y - 34)

    local txt = btn:CreateFontString(nil, "OVERLAY")
    txt:SetFont(FONT, 11, "OUTLINE")
    txt:SetPoint("CENTER", 0, 0)
    txt:SetText(label)
    txt:SetTextColor(1, 1, 1)

    btn:SetSize(math.max(150, txt:GetStringWidth() + 40), 28)

    local c = ButtonColorFor(label)
    local function paint(hover)
        local m = hover and 1.25 or 1
        btn:SetBackdropColor(math.min(1, c[1] * m), math.min(1, c[2] * m), math.min(1, c[3] * m), 1)
        btn:SetBackdropBorderColor(0, 0, 0, 0.9)
    end
    paint(false)

    btn:SetScript("OnEnter", function() paint(true) end)
    btn:SetScript("OnLeave", function() paint(false) end)
    btn:SetScript("OnMouseDown", function() txt:SetPoint("CENTER", 0, -1) end)
    btn:SetScript("OnMouseUp", function() txt:SetPoint("CENTER", 0, 0) end)
    btn:SetScript("OnClick", function()
        if onClick then onClick() end
    end)
    return y - 34
end

-- Modern MODULE CARD: icon + name + description + AN/AUS badge; the whole card
-- toggles on click, with accent glow border while enabled. Used as a 2-column
-- grid -- a fresh control type instead of yet another toggle list.
function Config:CreateModuleCard(parent, x, y, iconTex, label, desc, section, key)
    local card = CreateFrame("Button", nil, Config.SectionParent(parent), "BackdropTemplate")
    card:SetSize(math.floor((ROW_W - 14) / 2), 50)
    card:SetPoint("TOPLEFT", x, y)
    Config.SectionGrew(parent, y - 56)
    card:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = 1 })

    local icon = card:CreateTexture(nil, "ARTWORK")
    icon:SetSize(26, 26)
    icon:SetPoint("LEFT", 12, 0)
    icon:SetTexture(iconTex)

    local name = card:CreateFontString(nil, "OVERLAY")
    name:SetFont(FONT, 12, "OUTLINE")
    name:SetPoint("TOPLEFT", 50, -9)
    name:SetText(label)

    local sub = card:CreateFontString(nil, "OVERLAY")
    sub:SetFont(FONT, 9, "")
    sub:SetPoint("TOPLEFT", 50, -25)
    sub:SetWidth(math.floor((ROW_W - 14) / 2) - 95)
    sub:SetJustifyH("LEFT")
    sub:SetMaxLines(2)
    sub:SetText(desc or "")
    sub:SetTextColor(0.66, 0.68, 0.74)

    local state = card:CreateFontString(nil, "OVERLAY")
    state:SetFont(FONT, 10, "OUTLINE")
    state:SetPoint("RIGHT", -9, 0)

    local function paint()
        local tr, tg, tb = GetThemeColor()
        local on = GetDB(section, key, true)
        if on then
            card:SetBackdropColor(tr * 0.13, tg * 0.13, tb * 0.13, 1)
            card:SetBackdropBorderColor(tr, tg, tb, 0.85)
            state:SetText("AN")
            state:SetTextColor(tr, tg, tb)
            name:SetTextColor(1, 1, 1)
            icon:SetVertexColor(tr, tg, tb, 1)
        else
            card:SetBackdropColor(0.07, 0.072, 0.085, 1)
            card:SetBackdropBorderColor(0, 0, 0, 0.9)
            state:SetText("AUS")
            state:SetTextColor(0.62, 0.63, 0.68)
            name:SetTextColor(0.78, 0.80, 0.85)
            icon:SetVertexColor(0.42, 0.44, 0.50, 0.9)
        end
    end
    paint()

    card:SetScript("OnClick", function()
        SetDB(section, key, not GetDB(section, key, true))
        paint()
    end)
    card:SetScript("OnEnter", function()
        local tr, tg, tb = GetThemeColor()
        card:SetBackdropBorderColor(tr, tg, tb, 1)
    end)
    card:SetScript("OnLeave", paint)
    return card
end

-- Lays cards out two per row; returns the new y below the grid.
function Config:CreateModuleCardGrid(panel, y, list)
    local cardW = math.floor((ROW_W - 14) / 2)
    for idx, m in ipairs(list) do
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)
        self:CreateModuleCard(panel, 12 + col * (cardW + 10), y - row * 56, m[1], m[2], m[3], m[4], m[5])
    end
    return y - math.ceil(#list / 2) * 56 - 8
end

-- General Panel
-- Role Preset Metadata (colors and icons only - settings are saved by user)
local ROLE_PRESETS = {
    tank = {
        name = "Tank",
        color = {0.2, 0.6, 1.0},  -- Blue
        icon = 132341,  -- Shield icon
        description = "Tank-UI-Layout hier speichern",
    },
    healer = {
        name = "Healer",
        color = {0.2, 0.8, 0.2},  -- Green
        icon = 135915,  -- Healing icon
        description = "Heiler-UI-Layout hier speichern",
    },
    dps = {
        name = "DPS",
        color = {0.9, 0.3, 0.3},  -- Red
        icon = 132349,  -- Sword icon
        description = "DPS-UI-Layout hier speichern",
    },
}

-- Deep copy helper for tables (optimized with type caching)
local function DeepCopy(orig)
    local origType = type(orig)
    if origType ~= "table" then
        return orig
    end
    local copy = {}
    for k, v in pairs(orig) do
        copy[k] = DeepCopy(v)
    end
    return copy
end

-- Helper: Capture position from a frame
local function CapturePosition(frame)
    if not frame or not frame.GetPoint then return nil end
    local point, _, relativePoint, x, y = frame:GetPoint()
    if not point then return nil end
    return {
        point = point,
        relativePoint = relativePoint or point,
        x = x or 0,
        y = y or 0,
    }
end

-- Helper: Apply position to a frame
local function ApplyPosition(frame, pos)
    if not frame or not pos or not frame.ClearAllPoints then return end
    frame:ClearAllPoints()
    frame:SetPoint(pos.point, UIParent, pos.relativePoint, pos.x, pos.y)
end

-- Capture current frame positions
local function CaptureFramePositions()
    local positions = {}

    -- Capture from frame collections
    local frameCollections = {
        {source = JugoUI.UnitFrames, key = "frames", prefix = "unitframe_"},
        {source = JugoUI.CastBar, key = "bars", prefix = "castbar_"},
        {source = JugoUI.FCT, key = "movers", prefix = "fct_"},
        {source = JugoUI.CustomBars, key = "bars", prefix = "custombar_"},
    }

    for _, collection in ipairs(frameCollections) do
        if collection.source and collection.source[collection.key] then
            for name, frame in pairs(collection.source[collection.key]) do
                local pos = CapturePosition(frame)
                if pos then
                    positions[collection.prefix .. name] = pos
                end
            end
        end
    end

    -- Capture individual frames
    local singleFrames = {
        {source = JugoUI.Buffs, key = "buffMover", name = "buffs"},
        {source = JugoUI.Buffs, key = "debuffMover", name = "debuffs"},
        {source = _G, key = "Minimap", name = "minimap"},
    }

    for _, item in ipairs(singleFrames) do
        local frame = item.source and item.source[item.key]
        local pos = CapturePosition(frame)
        if pos then
            positions[item.name] = pos
        end
    end

    return positions
end

-- Module settings to save/load
local MODULE_SETTINGS = {"unitframes", "buffs", "playerBuffs", "nameplates", "combatfeedback", "castbar", "chat", "minimap", "actionbars", "custombars", "raidframes", "bigdebuffs"}

-- Save current UI state to a role preset
local function SaveRolePreset(role)
    if not JugoUI.db or not JugoUI.db.profile then return false end

    local preset = ROLE_PRESETS[role]
    if not preset then return false end

    JugoUI.db.profile.rolePresets = JugoUI.db.profile.rolePresets or {}

    local savedPreset = {
        savedAt = time(),
        framePositions = CaptureFramePositions(),
    }

    -- Save all module settings
    for _, module in ipairs(MODULE_SETTINGS) do
        savedPreset[module] = DeepCopy(JugoUI.db.profile[module] or {})
    end

    JugoUI.db.profile.rolePresets[role] = savedPreset
    JugoUI.Util.Print("|cff00ff00" .. preset.name .. "|r preset saved!")
    return true
end

-- Apply saved frame positions
local function ApplyFramePositions(positions)
    if not positions then return end

    -- Apply to frame collections
    local frameCollections = {
        {source = JugoUI.UnitFrames, key = "frames", prefix = "unitframe_"},
        {source = JugoUI.CastBar, key = "bars", prefix = "castbar_"},
        {source = JugoUI.FCT, key = "movers", prefix = "fct_"},
        {source = JugoUI.CustomBars, key = "bars", prefix = "custombar_"},
    }

    for _, collection in ipairs(frameCollections) do
        if collection.source and collection.source[collection.key] then
            for name, frame in pairs(collection.source[collection.key]) do
                ApplyPosition(frame, positions[collection.prefix .. name])
            end
        end
    end

    -- Apply to individual frames
    local singleFrames = {
        {source = JugoUI.Buffs, key = "buffMover", name = "buffs"},
        {source = JugoUI.Buffs, key = "debuffMover", name = "debuffs"},
        {source = _G, key = "Minimap", name = "minimap"},
    }

    for _, item in ipairs(singleFrames) do
        local frame = item.source and item.source[item.key]
        if frame then
            ApplyPosition(frame, positions[item.name])
        end
    end
end

-- Load and apply a role preset
local function LoadRolePreset(role)
    if not JugoUI.db or not JugoUI.db.profile then return false end

    local preset = ROLE_PRESETS[role]
    if not preset then return false end

    local savedPreset = JugoUI.db.profile.rolePresets and JugoUI.db.profile.rolePresets[role]
    if not savedPreset then
        JugoUI.Util.Print("|cffff6600" .. preset.name .. "|r-Preset ist leer. Speichere zuerst dein Layout!")
        return false
    end

    -- Apply all module settings
    for _, module in ipairs(MODULE_SETTINGS) do
        if savedPreset[module] then
            JugoUI.db.profile[module] = DeepCopy(savedPreset[module])
        end
    end

    -- Apply frame positions
    ApplyFramePositions(savedPreset.framePositions)
    JugoUI.db.profile.currentPreset = role

    -- Trigger module updates
    local moduleUpdaters = {
        {module = JugoUI.UnitFrames, method = "ApplySettings"},
        {module = JugoUI.Buffs, method = "UpdateSettings"},
        {module = JugoUI.Nameplates, method = "ApplySettings"},
        {module = JugoUI.CombatFeedback, method = "ApplySettings"},
        {module = JugoUI.CastBar, method = "ApplySettings"},
    }

    for _, updater in ipairs(moduleUpdaters) do
        if updater.module and updater.module[updater.method] then
            updater.module[updater.method](updater.module)
        end
    end

    JugoUI.Util.Print("|cff00ff00" .. preset.name .. "|r-Preset geladen!")
    return true
end

-- Check if a preset has been saved
local function HasSavedPreset(role)
    return JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.rolePresets and JugoUI.db.profile.rolePresets[role] ~= nil
end

-- Module lock/unlock definitions (reduces repetition)
local LOCKABLE_MODULES = {
    {module = "CastBar", method = "Unlock", lockMethod = "Lock", name = "Castbars"},
    {module = "PlayerBuffs", method = "Unlock", lockMethod = "Lock", name = "Buffs/Debuffs"},
    {module = "UnitFrames", method = "UnlockAuras", lockMethod = "LockAuras", name = "Frame-Auras"},
    {module = "UnitFrames", method = "UnlockCastbars", lockMethod = "LockCastbars", name = "Frame-Castbars"},
    -- The method is called UnlockFrames/LockFrames -- the old "Unlock" entry
    -- silently did nothing, so Unlock All never unlocked the unit frames.
    {module = "UnitFrames", method = "UnlockFrames", lockMethod = "LockFrames", name = "Unit-Frames"},
    {module = "CombatFeedback", method = "Unlock", lockMethod = "Lock", name = "Combat-Feedback"},
    {module = "Trinkets", method = "Unlock", lockMethod = "Lock", name = "Trinket-Tracker"},
    {module = "Immunities", method = "Unlock", lockMethod = "Lock", name = "Immunitäts-Tracker"},
    {module = "ArenaFrames", method = "Unlock", lockMethod = "Lock", name = "Arena-Frames"},
    {module = "EnemyCooldowns", method = "Unlock", lockMethod = "Lock", name = "Gegner-CD-Fenster"},
    {module = "LossOfControl", method = "Unlock", lockMethod = "Lock", name = "Loss-of-Control"},
    {module = "PrivateAuras", method = "Unlock", lockMethod = "Lock", name = "Private Auras"},
    {module = "CustomBars", method = "Unlock", lockMethod = "Lock", name = "Action Bars"},
    {module = "RaidFrames", method = "Unlock", lockMethod = "Lock", name = "Raid-Frames"},
    {module = "Objectives", method = "Unlock", lockMethod = "Lock", name = "Quest-Tracker"},
}

-- Unlock all UI elements
function UnlockAllElements()
    local unlocked = {}

    for _, def in ipairs(LOCKABLE_MODULES) do
        local mod = JugoUI[def.module]
        if mod and mod[def.method] then
            mod[def.method](mod)
            unlocked[#unlocked + 1] = def.name
        end
    end

    if #unlocked > 0 then
        JugoUI.Util.Print("Entsperrt: " .. table.concat(unlocked, ", "))
        JugoUI.Util.Print("Elemente ziehen zum Verschieben! (Cooldown-Tracker: Shift+Ziehen, Chat: am Header ziehen)")
    else
        JugoUI.Util.Print("Keine Elemente zum Entsperren.")
    end
end

-- Lock all UI elements
function LockAllElements()
    local locked = {}

    for _, def in ipairs(LOCKABLE_MODULES) do
        local mod = JugoUI[def.module]
        if mod and mod[def.lockMethod] then
            mod[def.lockMethod](mod)
            -- Only add unique names to avoid duplicates from UnitFrames
            if def.module ~= "UnitFrames" or def.lockMethod == "Lock" then
                locked[#locked + 1] = def.name
            end
        end
    end

    if #locked > 0 then
        JugoUI.Util.Print("Gesperrt: " .. table.concat(locked, ", "))
        JugoUI.Util.Print("Positionen gespeichert!")
    end
end

function Config:CreateGeneralPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    local y = -5

    -- ============================ SPRACHE / LANGUAGE ============================
    y = self:CreateHeader(panel, y, "Sprache")
    y = self:CreateDesc(panel, y, "Sprache der Oberfläche (Reload zum Übernehmen)")
    y = self:CreateDropdown(panel, y, "Sprache", "general", "language",
        { "auto", "de", "en" }, "auto", function()
            -- Language is applied at build time; prompt a reload.
            if StaticPopupDialogs and StaticPopup_Show then
                StaticPopupDialogs["JUGOUI_RELOAD_LANG"] = StaticPopupDialogs["JUGOUI_RELOAD_LANG"] or {
                    text = "JugoUI: Sprache geändert. Jetzt neu laden? / Language changed. Reload now?",
                    button1 = ACCEPT or "Reload", button2 = CANCEL or "Later",
                    OnAccept = function() ReloadUI() end,
                    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
                }
                StaticPopup_Show("JUGOUI_RELOAD_LANG")
            end
        end)

    -- ============================ MODULE ============================
    y = self:CreateHeader(panel, y, "Module")
    y = self:CreateDesc(panel, y, "Karte anklicken = Modul an/aus  ·  wirksam nach Reload")
    y = self:CreateModuleCardGrid(panel, y, {
        { CUSTOM_ICONS.unitframes, "Unit Frames",     "Player / Target / Focus / Pet",   "unitframes", "enabled" },
        { CUSTOM_ICONS.actionbars, "Action Bars",     "Eigene Bars mit Paging",          "custombars", "enabled" },
        { CUSTOM_ICONS.chat,       "Chat",            "Eigenes Chatfenster",             "chat",       "enabled" },
        { CUSTOM_ICONS.nameplates, "Nameplates",      "Stacking, Quest- & CC-Marker",    "nameplates", "enabled" },
        { CUSTOM_ICONS.castbar,    "Cast Bars",       "Castbars für alle Units",         "castbar",    "enabled" },
        { CUSTOM_ICONS.buffs,      "Buffs & Debuffs", "Aura-Anzeige",                    "playerBuffs", "enabled" },
        { CUSTOM_ICONS.minimap,    "Minimap",         "Quadratisch + Uhr",               "minimap",    "enabled" },
        { CUSTOM_ICONS.tooltip,    "Tooltip",         "Erweiterte Tooltips",             "tooltip",    "enabled" },
        { CUSTOM_ICONS.bags,       "Bags",            "Taschen-Skin + iLvl",             "bags",       "enabled" },
        { CUSTOM_ICONS.fct,        "Combat Text",     "Schwebender Kampftext",           "fct",        "enabled" },
        { CUSTOM_ICONS.xpbar,      "XP/Rep Bar",      "Erfahrungs- & Ruf-Leiste",        "xpbar",      "enabled" },
        { CUSTOM_ICONS.afk,        "AFK Screen",      "Kino-AFK mit 3D-Modell",          "afkmode",    "enabled" },
        { CUSTOM_ICONS.pvp,        "PvP Features",    "Tracker, Alerts, Smart Tab",      "pvp",        "enabled" },
        { CUSTOM_ICONS.pve,        "PvE Features",    "Dungeon- & Raid-Helfer",          "pve",        "enabled" },
        { CUSTOM_ICONS.qol,        "Quality of Life", "Auto-Reparatur, Müll, Schnell-Loot", "qol",     "enabled" },
        { CUSTOM_ICONS.raidframes, "Raid Frames",     "JugoUI-Frames statt Blizzard",    "raidframes", "enabled" },
    })

    -- ====================== LAYOUT & EINRICHTUNG ======================
    y = y - 12
    y = self:CreateHeader(panel, y, "Layout & Einrichtung")
    y = self:CreateDesc(panel, y, "Elemente frei verschieben oder die Ersteinrichtung neu starten.")
    y = self:CreateButton(panel, y, "Alle Elemente entsperren", function()
        UnlockAllElements()
        if Config.frame then Config.frame:Hide() end
    end)
    y = self:CreateButton(panel, y, "Alle Elemente sperren", function() LockAllElements() end)
    y = self:CreateButton(panel, y, "Setup-Assistent öffnen", function()
        if Config.frame then Config.frame:Hide() end
        if JugoUI.Setup then JugoUI.Setup:Start() end
    end)

    -- ========================= ROLLEN-PROFILE =========================
    y = y - 12
    y = self:CreateHeader(panel, y, "Rollen-Profile")
    y = self:CreateDesc(panel, y, "Speichere dein komplettes Layout je Rolle und lade es per Klick zurück.")

    local cardW = math.floor((ROW_W - 16) / 3)
    local roles = { "tank", "healer", "dps" }
    for i, role in ipairs(roles) do
        local preset = ROLE_PRESETS[role]
        local r, g, b = unpack(preset.color)

        local card = CreateFrame("Frame", nil, Config.SectionParent(panel), "BackdropTemplate")
        card:SetSize(cardW, 74)
        card:SetPoint("TOPLEFT", 12 + (i - 1) * (cardW + 8), y)
        card:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = 1 })
        card:SetBackdropColor(0.05, 0.055, 0.065, 0.95)
        card:SetBackdropBorderColor(r, g, b, 0.55)

        local accent = card:CreateTexture(nil, "ARTWORK")
        accent:SetPoint("TOPLEFT", 1, -1); accent:SetPoint("TOPRIGHT", -1, -1); accent:SetHeight(2)
        accent:SetColorTexture(r, g, b, 0.9)

        local icon = card:CreateTexture(nil, "ARTWORK")
        icon:SetSize(22, 22); icon:SetPoint("TOPLEFT", 8, -8)
        icon:SetTexture(preset.icon); icon:SetVertexColor(r, g, b)

        local nameText = card:CreateFontString(nil, "OVERLAY")
        nameText:SetFont(FONT, 12, "OUTLINE")
        nameText:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        nameText:SetText(preset.name)

        local statusText = card:CreateFontString(nil, "OVERLAY")
        statusText:SetFont(FONT, 8, "")
        statusText:SetPoint("TOPRIGHT", -8, -10)
        local function UpdateStatus()
            if HasSavedPreset(role) then statusText:SetText("|cff4ade80Gespeichert|r")
            else statusText:SetText("|cff6b7280Leer|r") end
        end
        UpdateStatus()

        -- Mini buttons (Load = accent, Save = grey)
        local function MiniBtn(label, anchorPoint, ofsX, fill, onClick)
            local btn = CreateFrame("Button", nil, card, "BackdropTemplate")
            btn:SetSize((cardW - 22) / 2, 22)
            btn:SetPoint(anchorPoint, ofsX, 7)
            btn:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = 1 })
            btn:SetBackdropBorderColor(0, 0, 0, 0.8)
            local t = btn:CreateFontString(nil, "OVERLAY")
            t:SetFont(FONT, 10, "OUTLINE"); t:SetPoint("CENTER"); t:SetText(label); t:SetTextColor(1, 1, 1)
            local function paint(hover)
                if fill then btn:SetBackdropColor(r * (hover and 1.2 or 0.9), g * (hover and 1.2 or 0.9), b * (hover and 1.2 or 0.9), 1)
                else btn:SetBackdropColor(hover and 0.2 or 0.13, hover and 0.21 or 0.14, hover and 0.24 or 0.16, 1) end
            end
            paint(false)
            btn:SetScript("OnEnter", function() paint(true) end)
            btn:SetScript("OnLeave", function() paint(false) end)
            btn:SetScript("OnClick", onClick)
            return btn
        end
        MiniBtn("Laden", "BOTTOMLEFT", 7, true, function() LoadRolePreset(role) end)
        MiniBtn("Speichern", "BOTTOMRIGHT", -7, false, function() if SaveRolePreset(role) then UpdateStatus() end end)
    end
    y = y - 80
    Config.SectionGrew(panel, y)

    return panel
end

-- UnitFrames Panel
function Config:CreateUnitFramesPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    -- Realtime update function
    local function UpdateUnitFrames(value, section, key)
        if JugoUI.UnitFrames and JugoUI.UnitFrames.ApplySettings then
            JugoUI.UnitFrames:ApplySettings()
        end
    end

    local y = -5
    y = self:CreateHeader(panel, y, "Portrait")
    y = self:CreateSegmented(panel, y, "Portrait-Stil", "unitframes", "portraitStyle", {
        { value = "2d",    label = "2D" },
        { value = "3d",    label = "3D" },
        { value = "class", label = "Klasse" },
        { value = "none",  label = "Aus" },
    }, "2d", UpdateUnitFrames)

    y = y - 10
    y = self:CreateHeader(panel, y, "Frame Design (Reload zum Übernehmen)")
    y = self:CreateCheckbox(panel, y, "Flat-Stil (Actionbar-Look)", "general", "flatStyle", true, "Flacher Actionbar-Look (schwarzer 1px-Rand, flache Bars ohne Gloss) für Buffs, Tracker, Unit-Frames & Castbars statt Theme-Gloss.", function()
        if JugoUI.Trinkets and JugoUI.Trinkets.ApplySettings then JugoUI.Trinkets:ApplySettings() end
        if JugoUI.PlayerBuffs and JugoUI.PlayerBuffs.ApplySettings then JugoUI.PlayerBuffs:ApplySettings() end
        if JugoUI.UnitFrames and JugoUI.UnitFrames.ApplySettings then JugoUI.UnitFrames:ApplySettings() end
        if JugoUI.CastBar and JugoUI.CastBar.ApplySettings then JugoUI.CastBar:ApplySettings() end
        print(JugoUI.T("|cff00ff00JugoUI:|r Flat-Stil umgeschaltet."))
    end)
    y = self:CreateCheckbox(panel, y, "Rundes Portrait", "unitframes", "circularPortrait", false, "Portrait kreisförmig statt eckig (Reload nötig)", function()
        print(JugoUI.T("|cff00ff00JugoUI:|r /reload um das Portrait umzustellen."))
    end)
    y = self:CreateCheckbox(panel, y, "Klassenfarben-Akzente", "unitframes", "accentStripe", true, "Akzentlinie oben + Trenner neben dem Portrait", function()
        if JugoUI.UnitFrames and JugoUI.UnitFrames.frames then
            local show = GetDB("unitframes", "accentStripe", true)
            for _, f in pairs(JugoUI.UnitFrames.frames) do
                if f.accentStripe then f.accentStripe:SetShown(show) end
                if f.portraitRing then f.portraitRing:SetShown(show) end
            end
        end
    end)

    y = y - 10
    y = self:CreateHeader(panel, y, "Große Debuffs (Target / Focus)")
    local function UpdateBigDebuffs()
        if JugoUI.BigDebuffs and JugoUI.BigDebuffs.ApplySettings then JugoUI.BigDebuffs:ApplySettings() end
    end
    y = self:CreateCheckbox(panel, y, "Große Debuffs aktivieren", "bigdebuffs", "enabled", true, "Wichtigsten CC groß über Player/Target/Focus zeigen", UpdateBigDebuffs)
    y = self:CreateCheckbox(panel, y, "CC auf eigenem Frame", "bigdebuffs", "showPlayer", true, "Auch zeigen, wenn DU im CC bist", UpdateBigDebuffs)
    y = self:CreateCheckbox(panel, y, "Pulsierender Alarm-Glow", "bigdebuffs", "pulse", true, "Roter Puls-Effekt um das CC-Icon", UpdateBigDebuffs)
    y = self:CreateSlider(panel, y, "Große-Debuff-Größe", "bigdebuffs", "size", 28, 72, 2, 50, UpdateBigDebuffs)

    y = y - 10
    y = self:CreateHeader(panel, y, "PvP")
    y = self:CreateCheckbox(panel, y, "Purge-Highlight", "unitframes", "purgeHighlight", true, "Klaubare/purgebare Buffs am Target hellblau umranden", UpdateUnitFrames)
    y = self:CreateCheckbox(panel, y, "Healer-Icon (Target/Focus)", "unitframes", "healerIcon", true, "Kreuz-Symbol wenn Target/Focus ein Heiler ist", function()
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:UpdateRoleIcon("target")
            JugoUI.UnitFrames:UpdateRoleIcon("focus")
        end
    end)

    y = y - 10
    y = self:CreateHeader(panel, y, "Bedrohung (Threat)")
    local function UpdateThreatCfg()
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:UpdateThreat("player")
            JugoUI.UnitFrames:UpdateThreat("target")
            JugoUI.UnitFrames:UpdateThreat("focus")
        end
    end
    y = self:CreateCheckbox(panel, y, "Threat-Balken (Target/Focus)", "unitframes", "threatBar", true, "Dünne Bedrohungs-Leiste am unteren Frame-Rand (deine Bedrohung auf der Einheit, farbcodiert)", UpdateThreatCfg)
    y = self:CreateCheckbox(panel, y, "Aggro-Warnung", "unitframes", "aggroWarning", true, "Pulsierender roter Glow am Player-Frame, wenn du als Nicht-Tank in der Gruppe Aggro ziehst", UpdateThreatCfg)

    y = y - 10
    y = self:CreateHeader(panel, y, "Target-of-Target")
    y = self:CreateDesc(panel, y, "Kleines Frame, das zeigt, wen Target/Focus angreift (HP%-Anzeige, klickbar).")
    y = self:CreateCheckbox(panel, y, "ToT vom Target", "unitframes", "showTargetToT", true, "Wen greift dein Ziel an? (unter dem Target-Frame)", function()
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:SetToTEnabled("targettarget", GetDB("unitframes", "showTargetToT", true))
        end
    end)
    y = self:CreateCheckbox(panel, y, "ToT vom Focus", "unitframes", "showFocusToT", false, "Wen greift dein Fokus an? (unter dem Focus-Frame)", function()
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:SetToTEnabled("focustarget", GetDB("unitframes", "showFocusToT", false))
        end
    end)

    y = y - 10
    y = self:CreateHeader(panel, y, "Boss-Frames")
    y = self:CreateDesc(panel, y, "Eigene Frames für Encounter-Bosse (boss1-5), rechts gestapelt. Blizzards Boss-Frames werden ausgeblendet.")
    y = self:CreateCheckbox(panel, y, "Boss-Frames anzeigen", "unitframes", "showBoss", true, "JugoUI-Boss-Frames in Raids/Dungeons (wirkt außerhalb des Kampfes)", function()
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:SetBossEnabled(GetDB("unitframes", "showBoss", true))
        end
    end)

    y = y - 10
    y = self:CreateHeader(panel, y, "Statustext (Health/Power)")
    y = self:CreateCheckbox(panel, y, "HP-Zahlen anzeigen", "unitframes", "showHP", true, "Abgekürzte Lebenswerte (z.B. 379K) auf den Frames anzeigen", UpdateUnitFrames)
    y = self:CreateCheckbox(panel, y, "HP aktuell/max", "unitframes", "showHPMax", false, "Statt nur dem aktuellen Wert 'aktuell / max' anzeigen (Blizzard-Stil). Fällt bei Secret-Werten auf Prozent zurück", UpdateUnitFrames)
    y = self:CreateCheckbox(panel, y, "HP-Prozent anzeigen", "unitframes", "showPercent", true, "Prozentwert des Lebens anzeigen (kleine Zeile unter den HP-Zahlen)", UpdateUnitFrames)
    y = self:CreateCheckbox(panel, y, "Heilung-Vorschau", "unitframes", "showHealPrediction", true, "Eingehende Heilung (grün) + Absorb-Schilde (blau) auf der Lebensleiste anzeigen", UpdateUnitFrames)
    y = self:CreateCheckbox(panel, y, "Gegner-Spec-Icon", "unitframes", "showSpecIcon", true, "Spec-Icon des Ziels/Fokus in der Arena (oben links am Frame)", UpdateUnitFrames)
    y = self:CreateCheckbox(panel, y, "Mouseover-Highlight", "unitframes", "mouseoverHighlight", true, "Dezenter Highlight, wenn die Maus über dem Frame ist (Reload nötig)", UpdateUnitFrames)
    y = self:CreateCheckbox(panel, y, "Power-Text anzeigen", "unitframes", "showPowerText", true, "Mana/Energie/Wut-Wert auf den Frames anzeigen", UpdateUnitFrames)
    y = self:CreateCheckbox(panel, y, "Power aktuell/max", "unitframes", "showPowerMax", false, "Power als 'aktuell / max' statt nur aktuell anzeigen", UpdateUnitFrames)
    y = self:CreateCheckbox(panel, y, "Power-Prozent", "unitframes", "showPowerPercent", false, "Power als Prozentwert anzeigen (überschreibt aktuell/max)", UpdateUnitFrames)

    y = y - 15
    y = self:CreateHeader(panel, y, "Frame-Größe – Player")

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

    local playerW = GetDB("unitframes", "frameSize", {}).player and GetDB("unitframes", "frameSize", {}).player.width or 220
    local playerH = GetDB("unitframes", "frameSize", {}).player and GetDB("unitframes", "frameSize", {}).player.height or 55

    y = self:CreateSlider(panel, y, "Player-Breite", "unitframes", "playerFrameWidth", 150, 350, 5, playerW, function(val)
        UpdateFrameSize("player", "width", val)
    end)
    y = self:CreateSlider(panel, y, "Player-Höhe", "unitframes", "playerFrameHeight", 35, 80, 1, playerH, function(val)
        UpdateFrameSize("player", "height", val)
    end)

    y = y - 10
    y = self:CreateHeader(panel, y, "Frame-Größe – Target")

    local targetW = GetDB("unitframes", "frameSize", {}).target and GetDB("unitframes", "frameSize", {}).target.width or 220
    local targetH = GetDB("unitframes", "frameSize", {}).target and GetDB("unitframes", "frameSize", {}).target.height or 55

    y = self:CreateSlider(panel, y, "Target-Breite", "unitframes", "targetFrameWidth", 150, 350, 5, targetW, function(val)
        UpdateFrameSize("target", "width", val)
    end)
    y = self:CreateSlider(panel, y, "Target-Höhe", "unitframes", "targetFrameHeight", 35, 80, 1, targetH, function(val)
        UpdateFrameSize("target", "height", val)
    end)

    y = y - 10
    y = self:CreateHeader(panel, y, "Frame-Größe – Focus")

    local focusW = GetDB("unitframes", "frameSize", {}).focus and GetDB("unitframes", "frameSize", {}).focus.width or 180
    local focusH = GetDB("unitframes", "frameSize", {}).focus and GetDB("unitframes", "frameSize", {}).focus.height or 45

    y = self:CreateSlider(panel, y, "Focus-Breite", "unitframes", "focusFrameWidth", 120, 300, 5, focusW, function(val)
        UpdateFrameSize("focus", "width", val)
    end)
    y = self:CreateSlider(panel, y, "Focus-Höhe", "unitframes", "focusFrameHeight", 30, 70, 1, focusH, function(val)
        UpdateFrameSize("focus", "height", val)
    end)

    y = y - 15
    y = self:CreateHeader(panel, y, "Frames verschieben & zurücksetzen")
    y = self:CreateDesc(panel, y, "Entsperren zum Verschieben, danach wieder sperren.")

    y = self:CreateButton(panel, y, "Frames entsperren", function()
        print(JugoUI.T("|cff00ff00JugoUI:|r Frames entsperrt! Ziehen zum Verschieben, dann sperren."))
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:UnlockFrames()
            JugoUI.UnitFrames.unlocked = true
        end
    end)

    y = self:CreateButton(panel, y, "Frames sperren", function()
        print(JugoUI.T("|cff00ff00JugoUI:|r Frames gesperrt!"))
        if JugoUI.UnitFrames then
            JugoUI.UnitFrames:LockFrames()
            JugoUI.UnitFrames.unlocked = false
        end
    end)

    y = y - 10
    y = self:CreateButton(panel, y, "Positionen zurücksetzen", function()
        SetDB("unitframes", "positions", nil)
        SetDB("castbar", "positions", nil)
        print(JugoUI.T("|cff00ff00JugoUI:|r Alle Frame-Positionen zurückgesetzt! UI neu laden zum Übernehmen."))
    end)

    y = self:CreateButton(panel, y, "Größen zurücksetzen", function()
        SetDB("unitframes", "frameSize", nil)
        print(JugoUI.T("|cff00ff00JugoUI:|r Frame-Größen zurückgesetzt! UI neu laden zum Übernehmen."))
    end)

    return panel
end

-- Debug Panel (session error log + diagnostics)
function Config:CreateDebugPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    local y = -5
    y = self:CreateHeader(panel, y, "Fehler-Log (diese Session)")

    y = self:CreateButton(panel, y, "Aktualisieren", function()
        Config:RefreshDebugLog()
    end)
    y = self:CreateButton(panel, y, "Log leeren", function()
        if JugoUI.ErrorLog then JugoUI.ErrorLog:Clear() end
        Config:RefreshDebugLog()
    end)

    -- Diagnostics line (combat-text CVar state etc.)
    local status = Config.SectionParent(panel):CreateFontString(nil, "OVERLAY")
    status:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
    status:SetPoint("TOPLEFT", 10, y - 4)
    status:SetWidth(620)
    status:SetJustifyH("LEFT")
    panel.debugStatus = status
    y = y - 30

    -- Scrollable, selectable error text (copy with Ctrl+C)
    local scroll = CreateFrame("ScrollFrame", "JugoUI_DebugScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, y - 4)
    scroll:SetPoint("BOTTOMRIGHT", -32, 12)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(420)
    edit:SetAutoFocus(false)
    edit:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
    edit:SetScript("OnTextChanged", function() end)
    scroll:SetScrollChild(edit)
    panel.debugEdit = edit

    panel:SetScript("OnShow", function() Config:RefreshDebugLog() end)
    self.debugPanel = panel
    return panel
end

function Config:RefreshDebugLog()
    local p = self.debugPanel
    if not p then return end
    local count = (JugoUI.ErrorLog and JugoUI.ErrorLog.count) or 0
    p.debugEdit:SetText((JugoUI.ErrorLog and JugoUI.ErrorLog:GetText()) or "ErrorLog nicht geladen.")
    local ok, s = pcall(function()
        -- Client line first: on a new game flavour (e.g. Forever) this shows at a
        -- glance whether JugoUI detected it and which interface it expects.
        local ver, build = GetBuildInfo()
        return ("Client: %s %s (Build %s, Interface %s)   |   Fehler gesamt: %d   |   CombatText: enable=%s dmg=%s heal=%s float=%s"):format(
            tostring(JugoUI.FLAVOR), tostring(ver), tostring(build),
            tostring(JugoUI.WOW_VERSION),
            count,
            tostring(GetCVar("enableFloatingCombatText")),
            tostring(GetCVar("floatingCombatTextCombatDamage")),
            tostring(GetCVar("floatingCombatTextCombatHealing")),
            tostring(GetCVar("floatingCombatTextFloatMode")))
    end)
    p.debugStatus:SetText("|cffb3b3bc" .. (ok and s or ("Fehler gesamt: " .. count)) .. "|r")
end

-- Raid Frames Panel
function Config:CreateRaidFramesPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    local function ApplyRaidFrames()
        if JugoUI.RaidFrames and JugoUI.RaidFrames.ApplySettings then
            JugoUI.RaidFrames:ApplySettings()
        end
    end

    local y = -5

    y = self:CreateHeader(panel, y, "Allgemein")
    y = self:CreateDesc(panel, y, "Standard: Blizzard-Raidframes (volle Buff/Debuff/Dispel-Anzeige, einstellbar über ESC > Interface). Häkchen für JugoUI-eigene Frames (Reload).")

    y = self:CreateCheckbox(panel, y, "Eigene Raid Frames", "raidframes", "enabled", false, "JugoUI-eigene Party/Raid-Frames statt Blizzard (Reload nötig)", nil)
    y = self:CreateCheckbox(panel, y, "Blizzard-Frames verstecken", "raidframes", "hideBlizzard", false, "Nur mit eigenen Frames sinnvoll", ApplyRaidFrames)

    y = y - 15
    y = self:CreateHeader(panel, y, "Sichtbarkeit")
    y = self:CreateCheckbox(panel, y, "In Gruppe zeigen", "raidframes", "showParty", true, "Frames in Party-Gruppen", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Im Raid zeigen", "raidframes", "showRaid", true, "Frames in Raid-Gruppen", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Solo zeigen", "raidframes", "showSolo", false, "Player-Frame auch alleine zeigen", ApplyRaidFrames)

    y = y - 15
    y = self:CreateHeader(panel, y, "Layout")
    y = self:CreateSlider(panel, y, "Frame-Breite", "raidframes", "frameWidth", 40, 150, 2, 72, ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "Frame-Höhe", "raidframes", "frameHeight", 20, 80, 2, 46, ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "Abstand", "raidframes", "spacing", 0, 10, 1, 2, ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "Gruppen-Abstand", "raidframes", "groupSpacing", 0, 30, 2, 8, ApplyRaidFrames)
    y = self:CreateSegmented(panel, y, "Wachstumsrichtung", "raidframes", "growthDirection", {
        { value = "DOWN", label = "Unten" }, { value = "UP", label = "Oben" },
        { value = "LEFT", label = "Links" }, { value = "RIGHT", label = "Rechts" },
    }, "DOWN", ApplyRaidFrames)
    y = self:CreateSegmented(panel, y, "Gruppen-Richtung", "raidframes", "groupDirection", {
        { value = "RIGHT", label = "Rechts" }, { value = "LEFT", label = "Links" },
        { value = "DOWN", label = "Unten" }, { value = "UP", label = "Oben" },
    }, "RIGHT", ApplyRaidFrames)
    y = self:CreateSegmented(panel, y, "Sortierung", "raidframes", "sortBy", {
        { value = "GROUP", label = "Gruppe" }, { value = "NAME", label = "Name" },
        { value = "ROLE", label = "Rolle" },
    }, "GROUP", function()
        if JugoUI.RaidFrames and JugoUI.RaidFrames.UpdateVisibility then
            JugoUI.RaidFrames:UpdateVisibility()
        end
    end)

    y = y - 15
    y = self:CreateHeader(panel, y, "Aussehen")
    y = self:CreateSlider(panel, y, "Namens-Größe", "raidframes", "nameSize", 8, 16, 1, 11, ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "HP-Text-Größe", "raidframes", "healthSize", 8, 14, 1, 10, ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Klassenfarben-HP", "raidframes", "classColorHealth", true, "Lebensbalken in Klassenfarbe", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Power-Bar zeigen", "raidframes", "showPowerBar", true, "Mana/Energie-Balken", ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "Power-Bar-Höhe", "raidframes", "powerBarHeight", 2, 10, 1, 4, ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Namen zeigen", "raidframes", "showName", true, "Einheitennamen anzeigen", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "HP-Prozent zeigen", "raidframes", "showHealthPercent", true, "Leben als Prozent", ApplyRaidFrames)

    y = y - 15
    y = self:CreateHeader(panel, y, "Symbole")
    y = self:CreateCheckbox(panel, y, "Rollen-Icon", "raidframes", "showRoleIcon", true, "Tank/Heiler/DPS-Symbol", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Anführer-Icon", "raidframes", "showLeaderIcon", true, "Party-/Raid-Leiter-Symbol", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Raid-Marker", "raidframes", "showRaidTarget", true, "Totenkopf, Kreuz usw.", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Bereitschaftsprüfung", "raidframes", "showReadyCheck", true, "Ready-Check-Symbole", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Bedrohung", "raidframes", "showThreat", true, "Einheiten mit Aggro hervorheben", ApplyRaidFrames)

    y = y - 15
    y = self:CreateHeader(panel, y, "Auren")
    y = self:CreateCheckbox(panel, y, "Debuffs zeigen", "raidframes", "showDebuffs", true, "Debuffs auf den Frames", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Nur bannbare Debuffs", "raidframes", "showDispellableOnly", true, "AUS = alle Debuffs zeigen. AN = nur die, die deine Klasse entfernen kann", ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "Max. Debuffs", "raidframes", "maxDebuffs", 1, 8, 1, 3, ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "Debuff-Größe", "raidframes", "debuffSize", 12, 28, 2, 18, ApplyRaidFrames)

    y = y - 10
    y = self:CreateCheckbox(panel, y, "Buffs zeigen", "raidframes", "showBuffs", false, "Buffs auf den Frames anzeigen", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Alle Buffs zeigen", "raidframes", "showAllBuffs", false, "AUS = gefiltert (siehe unten). AN = jeder Buff", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "Nur wichtige Buffs", "raidframes", "showImportantBuffsOnly", true, "Nur Defensiv-/Externals-Liste. AUS = alle Buffs von dir selbst", ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "Max. Buffs", "raidframes", "maxBuffs", 1, 8, 1, 4, ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "Buff-Größe", "raidframes", "buffSize", 12, 28, 2, 18, ApplyRaidFrames)

    y = y - 10
    y = self:CreateCheckbox(panel, y, "Dispellbares hervorheben", "raidframes", "showDispellable", true, "Frame einfärben, wenn ein für dich bannbarer Debuff aktiv ist", ApplyRaidFrames)
    y = self:CreateCheckbox(panel, y, "CC-Overlay (PvP)", "raidframes", "showCC", true, "Großes CC-Icon mittig, wenn ein Mitspieler im CC ist", ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "CC-Icon-Größe", "raidframes", "ccSize", 18, 40, 2, 26, ApplyRaidFrames)

    y = y - 10
    y = self:CreateHeader(panel, y, "Gruppen-Cooldowns")
    y = self:CreateDesc(panel, y, "Wichtige Defensiv-/Immunitäts-/Utility-CDs der Mitspieler auf deren Raidframe. Nur in kleinen Gruppen (max. 10), nicht in großen Raids.")
    local function ApplyPartyCD()
        if JugoUI.PartyCooldowns then JugoUI.PartyCooldowns:ApplySettings() end
    end
    y = self:CreateCheckbox(panel, y, "Gruppen-CDs zeigen", "raidframes", "showPartyCooldowns", true, "CD-Icons der Mitspieler auf deren Raidframe", ApplyPartyCD)
    y = self:CreateSlider(panel, y, "Gruppen-CD-Größe", "raidframes", "partyCDSize", 12, 28, 2, 18, ApplyPartyCD)
    y = self:CreateSlider(panel, y, "Max. Gruppengröße", "raidframes", "partyCDMax", 5, 10, 1, 10, ApplyPartyCD)

    y = y - 15
    y = self:CreateHeader(panel, y, "Reichweite & Faden")
    y = self:CreateCheckbox(panel, y, "Reichweiten-Check", "raidframes", "rangeCheck", true, "Einheiten außer Reichweite ausblenden", ApplyRaidFrames)
    y = self:CreateSlider(panel, y, "Deckkraft außer Reichweite", "raidframes", "rangeAlpha", 0.1, 1, 0.05, 0.4, ApplyRaidFrames)

    y = y - 15
    y = self:CreateHeader(panel, y, "Position")
    y = self:CreateButton(panel, y, "Frames verschieben", function()
        if JugoUI.RaidFrames then
            JugoUI.RaidFrames:ToggleAnchor()
        end
    end)

    return panel
end

-- CastBar Panel
function Config:CreateCastBarPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    -- Real-time update function for CastBar module
    local function UpdateCastBar()
        if JugoUI.CastBar and JugoUI.CastBar.ApplySettings then
            JugoUI.CastBar:ApplySettings()
        end
    end

    local y = -5
    y = self:CreateHeader(panel, y, "Player-Castbar")
    y = self:CreateSlider(panel, y, "Breite", "castbar", "playerWidth", 150, 450, 10, 280, UpdateCastBar)
    y = self:CreateSlider(panel, y, "Höhe", "castbar", "playerHeight", 14, 50, 1, 26, UpdateCastBar)
    y = self:CreateCheckbox(panel, y, "Icon zeigen", "castbar", "playerIcon", true, "Spell-Icon anzeigen", UpdateCastBar)
    y = self:CreateCheckbox(panel, y, "Timer zeigen", "castbar", "playerTimer", true, "Restliche Cast-Zeit anzeigen", UpdateCastBar)

    y = y - 15
    y = self:CreateHeader(panel, y, "Target-Castbar")
    y = self:CreateSlider(panel, y, "Breite", "castbar", "targetWidth", 100, 400, 10, 250, UpdateCastBar)
    y = self:CreateSlider(panel, y, "Höhe", "castbar", "targetHeight", 12, 40, 1, 22, UpdateCastBar)
    y = self:CreateCheckbox(panel, y, "Icon zeigen", "castbar", "targetIcon", true, "Spell-Icon anzeigen", UpdateCastBar)
    y = self:CreateCheckbox(panel, y, "Timer zeigen", "castbar", "targetTimer", true, "Restliche Cast-Zeit anzeigen", UpdateCastBar)

    y = y - 15
    y = self:CreateHeader(panel, y, "Focus-Castbar")
    y = self:CreateSlider(panel, y, "Breite", "castbar", "focusWidth", 100, 400, 10, 200, UpdateCastBar)
    y = self:CreateSlider(panel, y, "Höhe", "castbar", "focusHeight", 12, 40, 1, 20, UpdateCastBar)
    y = self:CreateCheckbox(panel, y, "Icon zeigen", "castbar", "focusIcon", true, "Spell-Icon anzeigen", UpdateCastBar)
    y = self:CreateCheckbox(panel, y, "Timer zeigen", "castbar", "focusTimer", true, "Restliche Cast-Zeit anzeigen", UpdateCastBar)

    y = y - 15
    y = self:CreateHeader(panel, y, "Allgemein")
    y = self:CreateCheckbox(panel, y, "Spark-Effekt", "castbar", "showSpark", true, "Animierter Funke an der Bar-Kante", UpdateCastBar)
    y = self:CreateCheckbox(panel, y, "Interrupt-Alarm-Glow", "castbar", "castGlow", true, "Unterbrechbare Gegner-Casts pulsieren orange (Target/Focus)", UpdateCastBar)
    y = self:CreateCheckbox(panel, y, "Latenz-Zone (Player)", "castbar", "latencyZone", true, "Roter Streifen am Bar-Ende = dein Ping-Fenster zum Vorcasten", UpdateCastBar)
    y = self:CreateCheckbox(panel, y, "Interrupt-Feedback", "castbar", "interruptFlash", true, "Bar blinkt rot mit 'Unterbrochen', wenn ein Cast gekickt wird", UpdateCastBar)
    y = self:CreateCheckbox(panel, y, "Kanal-Ticks", "castbar", "castTicks", true, "Tick-Markierungen auf Kanal-Zaubern (Mind Flay, Penance … - durch Haste/Talente ungenau)", UpdateCastBar)

    y = y - 15
    y = self:CreateHeader(panel, y, "Position")
    y = self:CreateDesc(panel, y, "Entsperren zum Verschieben der Castbars, danach wieder sperren.")

    y = self:CreateButton(panel, y, "Castbars entsperren", function()
        if JugoUI.CastBar and JugoUI.CastBar.Unlock then
            JugoUI.CastBar:Unlock()
        end
    end)

    y = self:CreateButton(panel, y, "Castbars sperren", function()
        if JugoUI.CastBar and JugoUI.CastBar.Lock then
            JugoUI.CastBar:Lock()
        end
    end)

    y = self:CreateButton(panel, y, "Positionen zurücksetzen", function()
        if JugoUI.CastBar and JugoUI.CastBar.ResetPositions then
            JugoUI.CastBar:ResetPositions()
        end
    end)

    return panel
end

-- ActionBars Panel
function Config:CreateActionBarsPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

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

    local y = -5
    y = self:CreateHeader(panel, y, "Eigene Actionbars")

    y = self:CreateDesc(panel, y, "Komplett eigene Bars (ersetzen Blizzard, mit Paging/Formen/Keybinds). An/Aus braucht Reload.")

    y = self:CreateCheckbox(panel, y, "Eigene Actionbars aktivieren", "custombars", "enabled", true, "JugoUI-Bars statt Blizzard-Bars (Reload)", nil)
    y = self:CreateCheckbox(panel, y, "Bar 1 (Hauptleiste)", "custombars", "bar1", true, nil, ApplyCustomBars)
    y = self:CreateCheckbox(panel, y, "Bar 2 (unten links)", "custombars", "bar2", true, nil, ApplyCustomBars)
    y = self:CreateCheckbox(panel, y, "Bar 3 (unten rechts)", "custombars", "bar3", true, nil, ApplyCustomBars)
    y = self:CreateCheckbox(panel, y, "Bar 4 (= Aktionsleiste 4, rechts)", "custombars", "bar4", true, nil, ApplyCustomBars)
    y = self:CreateCheckbox(panel, y, "Bar 5 (= Aktionsleiste 5, rechts)", "custombars", "bar5", true, nil, ApplyCustomBars)
    y = self:CreateCheckbox(panel, y, "Questlog weicht Bars aus", "custombars", "moveTracker", true, "Schiebt 'Alle Ziele' links neben Bar 4/5", ApplyCustomBars)
    y = self:CreateCheckbox(panel, y, "Leere Slots + Keybinds zeigen", "custombars", "showEmpty", true, "Leere Buttons mit Tastenbelegung wie bei Blizzard", ApplyCustomBars)
    y = self:CreateCheckbox(panel, y, "Proc-Glow", "custombars", "procGlow", true, "Leuchten auf Buttons, wenn ein Zauber proct/aktivierbar wird", ApplyCustomBars)
    y = self:CreateCheckbox(panel, y, "Reichweiten-Anzeige", "custombars", "rangeIndicator", true, "Buttons rot einfärben, wenn das Ziel außer Reichweite ist", ApplyCustomBars)
    y = self:CreateSlider(panel, y, "Button-Größe", "custombars", "size", 24, 56, 2, 38, ApplyCustomBars)
    y = self:CreateSlider(panel, y, "Abstand", "custombars", "spacing", 0, 12, 1, 4, ApplyCustomBars)
    y = self:CreateButton(panel, y, "Bars entsperren", function()
        if JugoUI.CustomBars then JugoUI.CustomBars:Unlock() end
    end)
    y = self:CreateButton(panel, y, "Bars sperren", function()
        if JugoUI.CustomBars then JugoUI.CustomBars:Lock() end
    end)
    y = self:CreateButton(panel, y, "Schnell-Tastenbelegung", function()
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

    y = y - 15
    y = self:CreateHeader(panel, y, "Haltungs- & Begleiter-Leiste")

    y = self:CreateDesc(panel, y, "Haltungs-/Begleiter-Leiste auf JugoUI-Haltern: über 'Bars entsperren' frei verschiebbar (Positionen werden gespeichert).")

    y = self:CreateSlider(panel, y, "Größe Haltungs-Leiste", "actionbars", "stanceSize", 20, 50, 2, 30, ApplyActionBars)
    y = self:CreateSlider(panel, y, "Größe Begleiter-Leiste", "actionbars", "petSize", 20, 50, 2, 30, ApplyActionBars)

    return panel
end

-- Buffs Panel
function Config:CreateBuffsPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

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

    local y = -5

    -- =========================
    -- JUGOUI BUFF DISPLAY (PlayerBuffs) -- this is what is actually on screen
    -- =========================
    local function ApplyPlayerBuffs()
        if JugoUI.PlayerBuffs and JugoUI.PlayerBuffs.ApplySettings then
            JugoUI.PlayerBuffs:ApplySettings()
        end
    end

    y = self:CreateHeader(panel, y, "JugoUI Buff-Anzeige (oben rechts)")
    y = self:CreateDesc(panel, y, "Die eigenen Buff-/Debuff-Frames von JugoUI. Zum Verschieben unten 'Buff-/Debuff-Frames entsperren' klicken und ziehen.")
    y = self:CreateCheckbox(panel, y, "Buff-Anzeige aktiv", "playerBuffs", "enabled", true, "Aus = JugoUI zeigt keine eigenen Buffs mehr (wirksam nach Reload)")
    y = self:CreateCheckbox(panel, y, "Bei 'Aus' auch Blizzard-Buffs ausblenden", "playerBuffs", "hideBlizzardWhenOff", false, "Wenn die Buff-Anzeige aus ist, trotzdem gar keine Buffs oben rechts zeigen - fuer Spieler, die ihre Buffs am Unit-Frame haben (wirksam nach Reload)")

    y = self:CreateSlider(panel, y, "Buff-Icongröße", "playerBuffs", "buffSize", 16, 64, 1, 32, ApplyPlayerBuffs)
    y = self:CreateSlider(panel, y, "Buffs pro Reihe", "playerBuffs", "buffsPerRow", 4, 20, 1, 12, ApplyPlayerBuffs)
    y = self:CreateCheckbox(panel, y, "Buff-Dauer anzeigen", "playerBuffs", "showBuffDurations", true, "Countdown auf den Buff-Icons", ApplyPlayerBuffs)
    y = self:CreateSegmented(panel, y, "Buff-Wachstumsrichtung", "playerBuffs", "buffGrowth", {
        { value = "LEFT", label = "Links" }, { value = "RIGHT", label = "Rechts" },
    }, "LEFT", ApplyPlayerBuffs)

    y = self:CreateSlider(panel, y, "Debuff-Icongröße", "playerBuffs", "debuffSize", 16, 64, 1, 36, ApplyPlayerBuffs)
    y = self:CreateSlider(panel, y, "Debuffs pro Reihe", "playerBuffs", "debuffsPerRow", 4, 20, 1, 8, ApplyPlayerBuffs)
    y = self:CreateCheckbox(panel, y, "Debuff-Dauer anzeigen", "playerBuffs", "showDebuffDurations", true, "Countdown auf den Debuff-Icons", ApplyPlayerBuffs)
    y = self:CreateSegmented(panel, y, "Debuff-Wachstumsrichtung", "playerBuffs", "debuffGrowth", {
        { value = "LEFT", label = "Links" }, { value = "RIGHT", label = "Rechts" },
    }, "LEFT", ApplyPlayerBuffs)

    y = self:CreateButton(panel, y, "Buff-Position zurücksetzen", function()
        local m = JugoUI.PlayerBuffs
        if m and m.ResetPosition then m:ResetPosition() end
    end)

    -- =========================
    -- BLIZZARD BUFF/DEBUFF FRAMES
    -- =========================
    y = y - 20
    y = self:CreateHeader(panel, y, "Blizzard Buff-Frame (oben rechts)")
    y = self:CreateDesc(panel, y, "Gilt nur, wenn die JugoUI-Buff-Anzeige oben AUS ist - dann stylt JugoUI Blizzards eigenen Buff-Frame.")
    y = self:CreateSlider(panel, y, "Buff-Skalierung (%)", "buffs", "buffScale", 50, 150, 5, 100, UpdateBuffs)
    y = self:CreateSlider(panel, y, "Buff-Icongröße", "buffs", "buffSize", 20, 50, 1, 32, UpdateBuffs)
    y = self:CreateSlider(panel, y, "Buff-Abstand", "buffs", "buffSpacing", 0, 10, 1, 2, UpdateBuffs)
    y = self:CreateSlider(panel, y, "Buffs pro Reihe", "buffs", "buffsPerRow", 5, 20, 1, 10, UpdateBuffs)
    y = self:CreateCheckbox(panel, y, "Blizzard-Buffs stylen", "buffs", "styleBlizzard", true, "JugoUI-Look auf Buffs anwenden", UpdateBuffs)

    y = y - 10
    y = self:CreateHeader(panel, y, "Blizzard Debuff-Frame")
    y = self:CreateSlider(panel, y, "Debuff-Skalierung (%)", "buffs", "debuffScale", 50, 150, 5, 100, UpdateBuffs)
    y = self:CreateSlider(panel, y, "Debuff-Icongröße", "buffs", "debuffSize", 20, 50, 1, 32, UpdateBuffs)
    y = self:CreateSlider(panel, y, "Debuff-Abstand", "buffs", "debuffSpacing", 0, 10, 1, 2, UpdateBuffs)
    y = self:CreateSlider(panel, y, "Debuffs pro Reihe", "buffs", "debuffsPerRow", 5, 20, 1, 10, UpdateBuffs)

    -- Private Auras (12.0 hidden encounter auras)
    y = y - 10
    y = self:CreateHeader(panel, y, "Private Auras (Encounter)")
    y = self:CreateDesc(panel, y, "Blizzards verdeckte Encounter-Auren (M+/Raid) an eigene Slots ankern. Über 'Unlock All' verschiebbar.")
    local function ApplyPA()
        if JugoUI.PrivateAuras and JugoUI.PrivateAuras.ApplySettings then JugoUI.PrivateAuras:ApplySettings() end
    end
    y = self:CreateCheckbox(panel, y, "Private Auras zeigen", "privateauras", "enabled", true, "Verdeckte Encounter-Auren des Spielers anzeigen (offizielle 12.0-API)", ApplyPA)
    y = self:CreateSlider(panel, y, "Private-Aura-Größe", "privateauras", "size", 20, 48, 2, 32, ApplyPA)

    y = y - 10
    y = self:CreateButton(panel, y, "Buff-/Debuff-Frames entsperren", function()
        local m = JugoUI.PlayerBuffs or JugoUI.Buffs
        if m and m.Unlock then m:Unlock() end
    end)
    y = self:CreateButton(panel, y, "Buff-/Debuff-Frames sperren", function()
        local m = JugoUI.PlayerBuffs or JugoUI.Buffs
        if m and m.Lock then m:Lock() end
    end)

    y = y - 10
    y = self:CreateHeader(panel, y, "Bereichsgröße (Mover)")
    y = self:CreateSlider(panel, y, "Buff-Bereich Breite", "buffs", "buffMoverWidth", 100, 600, 10, 320, UpdateBuffs)
    y = self:CreateSlider(panel, y, "Buff-Bereich Höhe", "buffs", "buffMoverHeight", 50, 300, 10, 100, UpdateBuffs)
    y = self:CreateSlider(panel, y, "Debuff-Bereich Breite", "buffs", "debuffMoverWidth", 100, 600, 10, 320, UpdateBuffs)
    y = self:CreateSlider(panel, y, "Debuff-Bereich Höhe", "buffs", "debuffMoverHeight", 50, 200, 10, 60, UpdateBuffs)
    y = self:CreateCheckbox(panel, y, "Auras auf Bereich begrenzen", "buffs", "clipToBounds", false, "Auras ausblenden, die über den Bereich hinausragen", UpdateBuffs)

    -- =========================
    -- UNIT FRAME AURAS
    -- =========================
    y = y - 20
    y = self:CreateHeader(panel, y, "Unit-Frame-Auras (Player/Target/Focus)")

    y = self:CreateDesc(panel, y, "Auras direkt auf den Unit-Frames. Jede Gruppe kann separat verschoben werden.")

    -- Player Frame Auras
    y = y - 5
    y = self:CreateHeader(panel, y, "Player-Frame Auras")
    y = self:CreateCheckbox(panel, y, "Player-Buffs zeigen", "unitframes", "showPlayerBuffs", false, "Buffs über dem Player-Frame zeigen", UpdateUnitFrameAuras)
    y = self:CreateCheckbox(panel, y, "Player-Debuffs zeigen", "unitframes", "showPlayerDebuffs", true, "Debuffs über dem Player-Frame zeigen", UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Player Buff-Größe", "unitframes", "playerBuffSize", 14, 32, 1, 20, UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Player Debuff-Größe", "unitframes", "playerDebuffSize", 14, 32, 1, 22, UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Player Auras pro Reihe", "unitframes", "playerAurasPerRow", 4, 12, 1, 8, UpdateUnitFrameAuras)

    -- Target Frame Auras
    y = y - 10
    y = self:CreateHeader(panel, y, "Target-Frame Auras")
    y = self:CreateCheckbox(panel, y, "Target-Buffs zeigen", "unitframes", "showTargetBuffs", true, "Buffs/HoTs auf dem Ziel zeigen", UpdateUnitFrameAuras)
    y = self:CreateCheckbox(panel, y, "Target-Debuffs zeigen", "unitframes", "showTargetDebuffs", true, "Debuffs/DoTs auf dem Ziel zeigen", UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Target Buff-Größe", "unitframes", "targetBuffSize", 16, 36, 1, 24, UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Target Debuff-Größe", "unitframes", "targetDebuffSize", 16, 36, 1, 26, UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Target Auras pro Reihe", "unitframes", "targetAurasPerRow", 4, 12, 1, 8, UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Max. Target-Buffs", "unitframes", "maxTargetBuffs", 4, 32, 1, 16, UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Max. Target-Debuffs", "unitframes", "maxTargetDebuffs", 4, 32, 1, 16, UpdateUnitFrameAuras)

    -- Focus Frame Auras
    y = y - 10
    y = self:CreateHeader(panel, y, "Focus-Frame Auras")
    y = self:CreateCheckbox(panel, y, "Focus-Buffs zeigen", "unitframes", "showFocusBuffs", true, "Buffs/HoTs auf dem Fokus zeigen", UpdateUnitFrameAuras)
    y = self:CreateCheckbox(panel, y, "Focus-Debuffs zeigen", "unitframes", "showFocusDebuffs", true, "Debuffs/DoTs auf dem Fokus zeigen", UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Focus Buff-Größe", "unitframes", "focusBuffSize", 14, 32, 1, 20, UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Focus Debuff-Größe", "unitframes", "focusDebuffSize", 14, 32, 1, 22, UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Focus Auras pro Reihe", "unitframes", "focusAurasPerRow", 4, 10, 1, 6, UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Max. Focus-Buffs", "unitframes", "maxFocusBuffs", 4, 16, 1, 8, UpdateUnitFrameAuras)
    y = self:CreateSlider(panel, y, "Max. Focus-Debuffs", "unitframes", "maxFocusDebuffs", 4, 16, 1, 8, UpdateUnitFrameAuras)

    -- Debuff source filter (Target + Focus)
    y = y - 10
    y = self:CreateHeader(panel, y, "Debuff-Filter (Target/Focus)")
    y = self:CreateCheckbox(panel, y, "Nur eigene Debuffs/DoTs", "unitframes", "ownDebuffsOnly", false, "Zeigt am Ziel/Fokus nur Debuffs und DoTs, die DU (bzw. dein Pet) gecastet hast - blendet die von anderen Spielern in Gruppe/Raid/Welt aus", UpdateUnitFrameAuras)

    -- Aura filter lists (by spellID)
    y = y - 8
    y = self:CreateHeader(panel, y, "Aura-Filter (SpellID-Liste)")
    y = self:CreateDesc(panel, y, "'Blocklist' versteckt gelistete Auren, 'Whitelist' zeigt NUR gelistete. SpellID unten eingeben und hinzufügen. In Arena/M+ sind manche SpellIDs secret und nicht filterbar.")
    y = self:CreateDropdown(panel, y, "Filter-Modus", "unitframes", "auraFilterMode", { "off", "block", "allow" }, "off", UpdateUnitFrameAuras)

    -- inline spellID input
    do
        local sp = Config.SectionParent(panel)
        local box = CreateFrame("EditBox", nil, sp, "BackdropTemplate")
        box:SetSize(100, 22)
        box:SetPoint("TOPLEFT", 12, y - 2)
        box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        box:SetBackdropColor(0.05, 0.05, 0.07, 0.9)
        box:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
        box:SetFontObject(ChatFontNormal)
        box:SetTextInsets(6, 6, 0, 0)
        box:SetAutoFocus(false)
        box:SetNumeric(true)
        box:SetMaxLetters(9)
        box:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
        local hint = sp:CreateFontString(nil, "OVERLAY")
        hint:SetFont(FONT, 10, "")
        hint:SetPoint("LEFT", box, "RIGHT", 8, 0)
        hint:SetText("SpellID")
        hint:SetTextColor(0.6, 0.6, 0.65)
        panel.auraFilterBox = box

        local function AddTo(listKey)
            local sid = tonumber(box:GetText())
            if not sid or sid <= 0 then return end
            local uf = JugoUI.db.profile.unitframes
            uf[listKey] = uf[listKey] or {}
            uf[listKey][sid] = true
            box:SetText(""); box:ClearFocus()
            UpdateUnitFrameAuras()
        end

        y = y - 28
        y = self:CreateButton(panel, y, "Zur Blocklist", function() AddTo("auraBlock") end)
        y = self:CreateButton(panel, y, "Zur Whitelist", function() AddTo("auraAllow") end)
        y = self:CreateButton(panel, y, "Filter-Listen leeren", function()
            local uf = JugoUI.db.profile.unitframes
            uf.auraBlock = {}; uf.auraAllow = {}
            UpdateUnitFrameAuras()
        end)
    end

    -- Unit Frame Aura Position Controls
    y = y - 15
    y = self:CreateHeader(panel, y, "Aura-Positionen")

    y = self:CreateDesc(panel, y, "Entsperren zum Verschieben der Aura-Container der Unit-Frames.")

    y = self:CreateButton(panel, y, "Unit-Frame-Auras entsperren", function()
        if JugoUI.UnitFrames and JugoUI.UnitFrames.UnlockAuras then
            JugoUI.UnitFrames:UnlockAuras()
        end
    end)

    y = self:CreateButton(panel, y, "Unit-Frame-Auras sperren", function()
        if JugoUI.UnitFrames and JugoUI.UnitFrames.LockAuras then
            JugoUI.UnitFrames:LockAuras()
        end
    end)

    y = self:CreateButton(panel, y, "Aura-Positionen zurücksetzen", function()
        if JugoUI.UnitFrames and JugoUI.UnitFrames.ResetAuraPositions then
            JugoUI.UnitFrames:ResetAuraPositions()
        end
    end)

    -- =========================
    -- UNLOCK/LOCK ALL
    -- =========================
    y = y - 15
    y = self:CreateHeader(panel, y, "Schnell-Aktionen")

    y = self:CreateButton(panel, y, "Alle Buffs/Auras entsperren", function()
        if JugoUI.Buffs and JugoUI.Buffs.UnlockAll then
            JugoUI.Buffs:UnlockAll()
        end
    end)

    y = self:CreateButton(panel, y, "Alle Buffs/Auras sperren", function()
        if JugoUI.Buffs and JugoUI.Buffs.LockAll then
            JugoUI.Buffs:LockAll()
        end
    end)

    y = self:CreateButton(panel, y, "Alle Positionen zurücksetzen", function()
        if JugoUI.Buffs and JugoUI.Buffs.ResetAll then
            JugoUI.Buffs:ResetAll()
        end
    end)

    return panel
end

-- Helper: Create dropdown
-- iOS-style picker row: label left, current value right in accent + chevron;
-- clicking the row opens a floating menu under the value.
function Config:CreateDropdown(parent, y, label, section, key, options, default, callback)
    if JugoUI.T then label = JugoUI.T(label) end
    local tr, tg, tb = GetThemeColor()
    local height = 36
    local row = IOSRow(parent, y, height)
    row:EnableMouse(true)

    local labelText = row:CreateFontString(nil, "OVERLAY")
    labelText:SetFont(FONT, 12, "")
    labelText:SetPoint("LEFT", 12, 0)
    labelText:SetText(label)
    labelText:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1)

    local arrow = row:CreateFontString(nil, "OVERLAY")
    arrow:SetFont(FONT, D.font.tiny, "")
    arrow:SetPoint("RIGHT", -12, 0)
    arrow:SetText("\226\150\190") -- down chevron
    arrow:SetTextColor(0.48, 0.50, 0.56, 1)

    local current = GetDB(section, key, default)
    local selectedText = row:CreateFontString(nil, "OVERLAY")
    selectedText:SetFont(FONT, 12, "")
    selectedText:SetPoint("RIGHT", arrow, "LEFT", -7, 0)
    selectedText:SetText(tostring(current))
    selectedText:SetTextColor(tr, tg, tb, 1)

    -- Menu
    local menu = CreateFrame("Frame", nil, row, "BackdropTemplate")
    menu:SetPoint("TOPRIGHT", row, "BOTTOMRIGHT", -8, -2)
    menu:SetWidth(190)
    menu:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = 1 })
    menu:SetBackdropColor(DC.card[1], DC.card[2], DC.card[3], 0.99)
    menu:SetBackdropBorderColor(1, 1, 1, 0.12)
    menu:SetFrameStrata("TOOLTIP")
    menu:Hide()

    local menuHeight = 0
    for i, option in ipairs(options) do
        local item = CreateFrame("Button", nil, menu)
        item:SetSize(186, 24)
        item:SetPoint("TOPLEFT", 2, -(i-1) * 24 - 2)

        local hl = item:CreateTexture(nil, "BACKGROUND")
        hl:SetAllPoints()
        hl:SetColorTexture(tr, tg, tb, 0.18)
        hl:Hide()

        local itemText = item:CreateFontString(nil, "OVERLAY")
        itemText:SetFont(FONT, D.font.small, "")
        itemText:SetPoint("LEFT", 10, 0)
        itemText:SetText(option)
        itemText:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)

        item:SetScript("OnEnter", function()
            hl:Show(); itemText:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1)
        end)
        item:SetScript("OnLeave", function()
            hl:Hide(); itemText:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)
        end)
        item:SetScript("OnClick", function()
            SetDB(section, key, option)
            selectedText:SetText(option)
            menu:Hide()
            if callback then callback(option, section, key) end
        end)

        menuHeight = menuHeight + 24
    end
    menu:SetHeight(menuHeight + 4)

    row:SetScript("OnMouseDown", function() menu:SetShown(not menu:IsShown()) end)
    -- Close the open menu when the mouse leaves row + menu entirely
    menu:SetScript("OnUpdate", function(self)
        if not self:IsMouseOver(8, -8, -8, 8) and not row:IsMouseOver() then
            self:Hide()
        end
    end)

    return y - height
end

-- Chat Panel
function Config:CreateChatPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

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

    local y = -5
    y = self:CreateHeader(panel, y, "Darstellung")
    y = self:CreateSlider(panel, y, "Schriftgröße", "chat", "fontSize", 10, 22, 1, 13, UpdateChatRealtime)
    y = self:CreateSlider(panel, y, "Hintergrund-Deckkraft", "chat", "bgAlpha", 0, 1, 0.05, 0.9, UpdateChatRealtime)
    y = self:CreateSlider(panel, y, "Zeilenabstand", "chat", "messageSpacing", 0, 12, 1, 5, UpdateChatRealtime)
    y = self:CreateCheckbox(panel, y, "JugoUI-Wasserzeichen", "chat", "watermark", true, "Dezentes Logo unten rechts im Chat", UpdateChatRealtime)

    y = y - 15
    y = self:CreateHeader(panel, y, "Text & Farben")
    y = self:CreateCheckbox(panel, y, "Klassenfarben in Namen", "chat", "classColors", true, "Spielernamen in Klassenfarbe anzeigen", UpdateChatRealtime)
    y = self:CreateCheckbox(panel, y, "Zeitstempel zeigen", "chat", "timestamps", true, "HH:MM | vor jeder Nachricht", UpdateChatRealtime)
    y = self:CreateCheckbox(panel, y, "URL-Erkennung", "chat", "urlLinks", true, "URLs anklickbar machen (Klick zum Kopieren)", UpdateChatRealtime)

    return panel
end

-- Minimap Panel
function Config:CreateMinimapPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    local y = -5
    y = self:CreateHeader(panel, y, "Skalierung")
    y = self:CreateSlider(panel, y, "Skalierung", "minimap", "scale", 0.5, 1.5, 0.05, 1.0, UpdateMinimapRealtime)

    y = y - 15
    y = self:CreateHeader(panel, y, "Rahmen")
    y = self:CreateCheckbox(panel, y, "Rahmen ausblenden", "minimap", "hideBorder", false, nil, UpdateMinimapRealtime)

    y = y - 15
    y = self:CreateHeader(panel, y, "Info-Anzeige")
    y = self:CreateCheckbox(panel, y, "Uhr zeigen", "minimap", "showClock", true, "Spielzeit anzeigen", UpdateMinimapRealtime)
    y = self:CreateCheckbox(panel, y, "Zonentext zeigen", "minimap", "showZone", true, "Zonenname über der Minimap", UpdateMinimapRealtime)
    y = self:CreateCheckbox(panel, y, "Koordinaten zeigen", "minimap", "showCoords", true, "Spielerkoordinaten", UpdateMinimapRealtime)
    y = self:CreateCheckbox(panel, y, "Echtzeit zeigen", "minimap", "showRealTime", false, "Echte Uhrzeit statt Spielzeit anzeigen", UpdateMinimapRealtime)

    y = y - 15
    y = self:CreateHeader(panel, y, "Blizzard-Elemente")
    y = self:CreateCheckbox(panel, y, "Tracking-Button ausblenden", "minimap", "hideTracking", true, "Minimap-Tracking-Button ausblenden", UpdateMinimapRealtime)
    y = self:CreateCheckbox(panel, y, "Post-Icon ausblenden", "minimap", "hideMail", false, "Neue-Post-Anzeige ausblenden", UpdateMinimapRealtime)
    y = self:CreateCheckbox(panel, y, "Kalender ausblenden", "minimap", "hideCalendar", true, "Kalender-Button ausblenden", UpdateMinimapRealtime)
    y = self:CreateCheckbox(panel, y, "Erweiterungs-Button ausblenden", "minimap", "hideGarrison", true, "Erweiterungs-Button ausblenden", UpdateMinimapRealtime)

    y = y - 15
    y = self:CreateHeader(panel, y, "JugoUI Minimap-Button")
    y = self:CreateCheckbox(panel, y, "Minimap-Button zeigen", "minimapButton", "show", true, nil, function(checked)
        if JugoUI.MinimapButton then
            if checked then
                JugoUI.MinimapButton:Show()
            else
                JugoUI.MinimapButton:Hide()
            end
        end
    end)

    -- Icon dropdown for minimap button
    local iconLabel = Config.SectionParent(panel):CreateFontString(nil, "OVERLAY")
    iconLabel:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    iconLabel:SetPoint("TOPLEFT", 10, y)
    iconLabel:SetText("Button-Icon:")
    iconLabel:SetTextColor(0.9, 0.9, 0.9)

    -- Icon preview and selector
    local iconPreview = CreateFrame("Frame", nil, Config.SectionParent(panel), "BackdropTemplate")
    iconPreview:SetSize(32, 32)
    iconPreview:SetPoint("LEFT", iconLabel, "RIGHT", 10, 0)
    iconPreview:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    iconPreview:SetBackdropColor(0.1, 0.1, 0.1, 1)
    iconPreview:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

    local iconTex = iconPreview:CreateTexture(nil, "ARTWORK")
    iconTex:SetPoint("TOPLEFT", 2, -2)
    iconTex:SetPoint("BOTTOMRIGHT", -2, 2)
    iconTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- Icon options (id = texture ID, name = display name)
    local iconOptions = {
        {id = 136243, name = "Gear"},           -- Settings gear
        {id = 136116, name = "Portrait"},       -- Character portrait
        {id = 134063, name = "Emerald"},        -- Green gem
        {id = 132510, name = "Belt"},           -- Belt/buckle
        {id = 134937, name = "Document"},       -- Scroll/document
        {id = 237278, name = "WoW Logo"},       -- WoW emblem
        {id = 132089, name = "Sword"},          -- Sword
        {id = 134400, name = "Shield"},         -- Shield
        {id = 136441, name = "Compass"},        -- Compass/map
        {id = 133076, name = "Star"},           -- Star icon
    }

    local currentIcon = GetDB("minimapButton", "icon", 136243)
    iconTex:SetTexture(currentIcon)

    local iconDropdown = CreateFrame("Button", nil, Config.SectionParent(panel), "BackdropTemplate")
    iconDropdown:SetSize(120, 24)
    iconDropdown:SetPoint("LEFT", iconPreview, "RIGHT", 10, 0)
    iconDropdown:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    iconDropdown:SetBackdropColor(0.12, 0.12, 0.15, 1)
    iconDropdown:SetBackdropBorderColor(0.25, 0.25, 0.3, 1)

    local selectedName = "Gear"
    for _, opt in ipairs(iconOptions) do
        if opt.id == currentIcon then selectedName = opt.name break end
    end

    local dropdownText = iconDropdown:CreateFontString(nil, "OVERLAY")
    dropdownText:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    dropdownText:SetPoint("LEFT", 8, 0)
    dropdownText:SetText(selectedName)
    dropdownText:SetTextColor(0.9, 0.9, 0.9)

    local dropdownArrow = iconDropdown:CreateFontString(nil, "OVERLAY")
    dropdownArrow:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    dropdownArrow:SetPoint("RIGHT", -8, 0)
    dropdownArrow:SetText("▼")
    dropdownArrow:SetTextColor(0.6, 0.6, 0.6)

    iconDropdown:SetScript("OnClick", function()
        -- Create dropdown menu
        if iconDropdown.menu then
            iconDropdown.menu:SetShown(not iconDropdown.menu:IsShown())
            return
        end

        local menu = CreateFrame("Frame", nil, iconDropdown, "BackdropTemplate")
        menu:SetSize(120, #iconOptions * 24 + 4)
        menu:SetPoint("TOP", iconDropdown, "BOTTOM", 0, -2)
        menu:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        menu:SetBackdropColor(0.08, 0.08, 0.1, 0.95)
        menu:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
        menu:SetFrameLevel(iconDropdown:GetFrameLevel() + 10)
        iconDropdown.menu = menu

        for i, opt in ipairs(iconOptions) do
            local btn = CreateFrame("Button", nil, menu)
            btn:SetSize(116, 22)
            btn:SetPoint("TOPLEFT", 2, -2 - (i-1) * 24)

            local bg = btn:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(0.1, 0.1, 0.12, 0)

            local ico = btn:CreateTexture(nil, "ARTWORK")
            ico:SetSize(18, 18)
            ico:SetPoint("LEFT", 4, 0)
            ico:SetTexture(opt.id)
            ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

            local txt = btn:CreateFontString(nil, "OVERLAY")
            txt:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
            txt:SetPoint("LEFT", ico, "RIGHT", 6, 0)
            txt:SetText(opt.name)
            txt:SetTextColor(0.85, 0.85, 0.85)

            btn:SetScript("OnEnter", function() bg:SetColorTexture(0.15, 0.25, 0.2, 0.8) end)
            btn:SetScript("OnLeave", function() bg:SetColorTexture(0.1, 0.1, 0.12, 0) end)
            btn:SetScript("OnClick", function()
                SetDB("minimapButton", "icon", opt.id)
                iconTex:SetTexture(opt.id)
                dropdownText:SetText(opt.name)
                menu:Hide()
                -- Update the actual minimap button
                if JugoUI.MinimapButton and JugoUI.MinimapButton.button then
                    local btnIcon = JugoUI.MinimapButton.button.icon
                    if btnIcon then btnIcon:SetTexture(opt.id) end
                end
            end)
        end
    end)

    y = y - 45

    -- Info text
    local info = Config.SectionParent(panel):CreateFontString(nil, "OVERLAY")
    info:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
    info:SetPoint("TOPLEFT", 10, y - 10)
    info:SetWidth(620)
    info:SetJustifyH("LEFT")
    info:SetText("|cffb3b3bcShift halten + Minimap ziehen zum Verschieben.\nRechtsklick auf die Minimap öffnet das Tracking-Menü.\nMittelklick öffnet den Kalender.|r")

    return panel
end

-- Tooltip Panel
function Config:CreateTooltipPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    -- Real-time update function
    local function ApplyTooltip()
        if JugoUI.Tooltip and JugoUI.Tooltip.ApplySettings then
            JugoUI.Tooltip:ApplySettings()
        end
        -- Also update scale directly
        local scale = GetDB("tooltip", "scale", 100)
        GameTooltip:SetScale(scale / 100)
    end

    local y = -5
    y = self:CreateHeader(panel, y, "Darstellung")
    y = self:CreateSlider(panel, y, "Skalierung", "tooltip", "scale", 70, 150, 5, 100, ApplyTooltip)
    y = self:CreateCheckbox(panel, y, "Dunkler Hintergrund", "tooltip", "darkBg", true, "Dunkles Theme für Tooltips", ApplyTooltip)
    y = self:CreateCheckbox(panel, y, "Klassenfarbener Rahmen", "tooltip", "classBorder", true, "Rahmenfarbe nach Klasse/Reaktion", ApplyTooltip)
    y = self:CreateCheckbox(panel, y, "Gegenstandsqualität-Rahmen", "tooltip", "itemBorder", true, "Rahmenfarbe nach Item-Seltenheit", ApplyTooltip)

    y = y - 15
    y = self:CreateHeader(panel, y, "Position")
    y = self:CreateCheckbox(panel, y, "Am Cursor verankern", "tooltip", "anchorCursor", false, "Tooltip folgt dem Mauszeiger", ApplyTooltip)

    y = y - 15
    y = self:CreateHeader(panel, y, "Spieler-Infos")
    y = self:CreateCheckbox(panel, y, "Gegenstandsstufe zeigen", "tooltip", "showIlvl", true, "Item-Level des Spielers anzeigen", ApplyTooltip)
    y = self:CreateCheckbox(panel, y, "Spezialisierung zeigen", "tooltip", "showSpec", true, "Spezialisierung anzeigen", ApplyTooltip)
    y = self:CreateCheckbox(panel, y, "Gilde zeigen", "tooltip", "showGuild", true, "Gildenname und Rang anzeigen", ApplyTooltip)
    y = self:CreateCheckbox(panel, y, "Ziel zeigen", "tooltip", "showTarget", true, "Aktuelles Ziel der Einheit anzeigen", ApplyTooltip)
    y = self:CreateCheckbox(panel, y, "Realm zeigen", "tooltip", "showRealm", true, "Realm-Name bei anderen Servern anzeigen", ApplyTooltip)
    y = self:CreateCheckbox(panel, y, "PvP-Status zeigen", "tooltip", "showPvP", true, "PvP-Flag-Status anzeigen", ApplyTooltip)

    y = y - 15
    y = self:CreateHeader(panel, y, "NPC-Infos")
    y = self:CreateCheckbox(panel, y, "Lebenswert zeigen", "tooltip", "showHealthValue", true, "Genaue HP-Zahlen anzeigen", ApplyTooltip)

    y = y - 15
    y = self:CreateHeader(panel, y, "Verhalten")
    y = self:CreateCheckbox(panel, y, "Im Kampf ausblenden", "tooltip", "hideInCombat", false, "Tooltips während des Kampfes ausblenden", ApplyTooltip)
    y = self:CreateCheckbox(panel, y, "Ausblenden (Fade)", "tooltip", "fadeOut", true, "Sanftes Ausblenden", ApplyTooltip)

    return panel
end

-- Nameplates Panel
function Config:CreateNameplatesPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    -- Callback for real-time updates
    local function ApplyNameplates()
        if JugoUI.Nameplates and JugoUI.Nameplates.ApplySettings then
            JugoUI.Nameplates:ApplySettings()
        end
    end

    local y = -5
    y = self:CreateHeader(panel, y, "Größe & Skalierung")
    y = self:CreateSlider(panel, y, "Breite", "nameplates", "width", 80, 180, 5, 120, ApplyNameplates)
    y = self:CreateSlider(panel, y, "Höhe", "nameplates", "height", 4, 16, 1, 8, ApplyNameplates)
    y = self:CreateSlider(panel, y, "Ziel-Skalierung", "nameplates", "targetScale", 1, 1.5, 0.05, 1.15, ApplyNameplates)
    y = self:CreateSlider(panel, y, "Schriftgröße", "nameplates", "fontSize", 6, 14, 1, 8, ApplyNameplates)

    y = y - 15
    y = self:CreateHeader(panel, y, "Anzeige-Optionen")
    y = self:CreateCheckbox(panel, y, "Name zeigen", "nameplates", "showName", true, nil, ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Leben % zeigen", "nameplates", "showHealth", true, nil, ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Castbar zeigen", "nameplates", "showCastBar", true, nil, ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Interrupt-Puls auf Castbar", "nameplates", "castAlert", true, "Kickbare Casts pulsieren orange, gesperrte zeigen ein Schild", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Target-Hervorhebung", "nameplates", "targetEmphasis", true, "Akzent-Glow auf der Plate deines Ziels", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Ziel-Pfeile", "nameplates", "targetArrows", true, "Pfeile > < zeigen auf die Plate deines Ziels", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Nicht-Ziele abdunkeln", "nameplates", "dimNonTargets", true, "Andere Plates auf 70% Alpha, solange du ein Ziel hast", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Execute-Range-Glow", "nameplates", "executeGlow", true, "Roter Glow auf der Plate, wenn der Gegner in Execute-Reichweite ist", ApplyNameplates)
    y = self:CreateSlider(panel, y, "Execute-Schwelle %", "nameplates", "executePct", 10, 35, 5, 20, ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Focus-Markierung", "nameplates", "focusHighlight", true, "Lila Rahmen auf der Plate deines Focus", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Cast-Icon zeigen", "nameplates", "showCastIcon", true, "Spell-Icon auf der Castbar zeigen", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "CC-Icons zeigen", "nameplates", "showCC", true, "Crowd-Control-Debuffs zeigen", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Ziel-Markierung zeigen", "nameplates", "showTargetIndicator", true, "Aktuelles Ziel hervorheben", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Bedrohung % zeigen", "nameplates", "showThreatPercent", true, "Bedrohungs-Prozentwert anzeigen", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Klassenfarben nutzen", "nameplates", "classColors", true, "Spieler-Nameplates nach Klasse färben", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Bedrohungsfarben nutzen", "nameplates", "threatColors", true, "Färbung nach Bedrohungsstufe", ApplyNameplates)

    y = y - 15
    y = self:CreateHeader(panel, y, "Verhalten")
    y = self:CreateCheckbox(panel, y, "Smart Stacking", "nameplates", "stacking", true, "Plates stapeln sauber mit Abstand statt sich zu überdecken", ApplyNameplates)
    y = self:CreateSlider(panel, y, "Stack-Abstand horizontal", "nameplates", "stackOverlapH", 0.6, 1.6, 0.05, 1.0, ApplyNameplates)
    y = self:CreateSlider(panel, y, "Stack-Abstand vertikal", "nameplates", "stackOverlapV", 1.0, 3.0, 0.1, 2.2, ApplyNameplates)
    y = self:CreateSlider(panel, y, "Stack-Geschwindigkeit", "nameplates", "stackSpeed", 0.02, 0.2, 0.01, 0.08, ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Nur CC anzeigen (statt DoTs)", "nameplates", "ccOnly", false, "Auf den Plates nur Crowd Control zeigen, keine DoTs", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Quest-Symbole (!/?)", "nameplates", "questIcons", true, "Quest-Mobs mit ! markieren, ? wenn Ziel erfüllt", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Am Bildschirmrand klemmen", "nameplates", "clampTop", false, "AUS = Plates verdecken keine Quest-! / NPC-Symbole mehr oben", ApplyNameplates)
    y = self:CreateSlider(panel, y, "Max. Distanz", "nameplates", "maxDistance", 20, 60, 5, 60, ApplyNameplates)

    y = y - 15
    y = self:CreateHeader(panel, y, "PvP")
    y = self:CreateCheckbox(panel, y, "Arena-Nummern", "nameplates", "arenaNumbers", true, "Zeigt 1/2/3 neben dem Namen der Arena-Gegner", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Healer-Icon", "nameplates", "healerIcon", true, "Kreuz-Symbol auf gegnerischen Heiler-Nameplates (Arena)", ApplyNameplates)

    y = y - 15
    y = self:CreateHeader(panel, y, "DoT-Anzeige")
    y = self:CreateCheckbox(panel, y, "DoTs zeigen", "nameplates", "showDots", true, "Debuffs auf Zielen zeigen", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Nur eigene DoTs", "nameplates", "ownDotsOnly", true, "Nur von dir gecastete Debuffs zeigen (aus = alle Debuffs)", ApplyNameplates)
    y = self:CreateSlider(panel, y, "DoT-Icongröße", "nameplates", "dotSize", 12, 32, 2, 20, ApplyNameplates)
    y = self:CreateSlider(panel, y, "Max. DoTs", "nameplates", "maxDots", 1, 8, 1, 5, ApplyNameplates)

    y = y - 15
    y = self:CreateHeader(panel, y, "Einheiten-Sichtbarkeit")
    y = self:CreateCheckbox(panel, y, "Gegner zeigen", "nameplates", "showEnemies", true, "Feindliche Einheiten zeigen", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Verbündete zeigen", "nameplates", "showFriendly", true, "Freundliche Spieler/NPCs zeigen", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Neutrale zeigen", "nameplates", "showNeutral", true, "Neutrale NPCs zeigen", ApplyNameplates)

    y = y - 15
    y = self:CreateHeader(panel, y, "Fraktions-Sichtbarkeit")
    y = self:CreateCheckbox(panel, y, "Allianz zeigen", "nameplates", "showAlliance", true, "Allianz-Spieler zeigen", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "Horde zeigen", "nameplates", "showHorde", true, "Horde-Spieler zeigen", ApplyNameplates)

    y = y - 15
    y = self:CreateHeader(panel, y, "Content-Sichtbarkeit")
    y = self:CreateCheckbox(panel, y, "In PvP zeigen", "nameplates", "showInPvP", true, "Schlachtfelder & Arenen", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "In PvE zeigen", "nameplates", "showInPvE", true, "Offene Welt", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "In Dungeons zeigen", "nameplates", "showInDungeon", true, "5-Spieler-Dungeons", ApplyNameplates)
    y = self:CreateCheckbox(panel, y, "In Schlachtzügen zeigen", "nameplates", "showInRaid", true, "Raid-Instanzen", ApplyNameplates)

    return panel
end

-- Combat Feedback Panel (TukUI-Stil, ueber dem Player-Frame)
function Config:CreateFCTPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    local function ApplyCF()
        if JugoUI.CombatFeedback and JugoUI.CombatFeedback.ApplySettings then
            JugoUI.CombatFeedback:ApplySettings()
        end
    end

    local y = -5
    y = self:CreateHeader(panel, y, "Combat-Feedback (TukUI-Stil)")
    y = self:CreateDesc(panel, y, "Schaden, den DU einsteckst, + Heilung auf dir schweben ueber deinem Player-Frame (Fountain-Animation, Schulfarben). Ausgeteilter Schaden ist auf 12.0.7 nicht moeglich (Combat-Log fuer Addons gesperrt).")
    y = self:CreateCheckbox(panel, y, "Combat-Feedback aktivieren", "combatfeedback", "enabled", true, "Eingehenden Schaden/Heilung ueber dem Player-Frame anzeigen (Reload nach Aenderung empfohlen)", ApplyCF)
    y = self:CreateCheckbox(panel, y, "Zahlen abkürzen", "combatfeedback", "abbreviate", true, "1.2k statt 1234", ApplyCF)
    y = self:CreateSlider(panel, y, "Schriftgröße", "combatfeedback", "fontSize", 14, 40, 1, 20, ApplyCF)
    y = self:CreateSlider(panel, y, "Skalierung", "combatfeedback", "scale", 0.5, 2.0, 0.1, 1.0, ApplyCF)

    y = y - 15
    y = self:CreateHeader(panel, y, "Position")
    local tr, tg, tb = GetThemeColor()
    local unlockBtn = CreateFrame("Button", nil, Config.SectionParent(panel), "BackdropTemplate")
    unlockBtn:SetSize(120, 28)
    unlockBtn:SetPoint("TOPLEFT", 10, y)
    unlockBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    unlockBtn:SetBackdropColor(0.15, 0.15, 0.2, 1)
    unlockBtn:SetBackdropBorderColor(tr, tg, tb, 0.8)
    local unlockText = unlockBtn:CreateFontString(nil, "OVERLAY")
    unlockText:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    unlockText:SetPoint("CENTER")
    unlockText:SetText("|cffffffffEntsperren|r")

    local lockBtn = CreateFrame("Button", nil, Config.SectionParent(panel), "BackdropTemplate")
    lockBtn:SetSize(120, 28)
    lockBtn:SetPoint("LEFT", unlockBtn, "RIGHT", 10, 0)
    lockBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    lockBtn:SetBackdropColor(0.15, 0.15, 0.2, 1)
    lockBtn:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.8)
    local lockText = lockBtn:CreateFontString(nil, "OVERLAY")
    lockText:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    lockText:SetPoint("CENTER")
    lockText:SetText("|cffb3b3bcSperren|r")

    unlockBtn:SetScript("OnEnter", function() unlockBtn:SetBackdropBorderColor(tr, tg, tb, 1) end)
    unlockBtn:SetScript("OnLeave", function() unlockBtn:SetBackdropBorderColor(tr, tg, tb, 0.8) end)
    unlockBtn:SetScript("OnClick", function()
        if JugoUI.CombatFeedback and JugoUI.CombatFeedback.Unlock then
            JugoUI.CombatFeedback:Unlock()
            unlockText:SetText("|cff00ff00Entsperrt|r")
            lockText:SetText("|cffffffffSperren|r")
        end
    end)
    lockBtn:SetScript("OnEnter", function() lockBtn:SetBackdropBorderColor(1, 0.3, 0.3, 1) end)
    lockBtn:SetScript("OnLeave", function() lockBtn:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.8) end)
    lockBtn:SetScript("OnClick", function()
        if JugoUI.CombatFeedback and JugoUI.CombatFeedback.Lock then
            JugoUI.CombatFeedback:Lock()
            unlockText:SetText("|cffffffffEntsperren|r")
            lockText:SetText("|cff00ff00Gesperrt|r")
        end
    end)

    return panel
end


-- XP/Rep Bar Panel
function Config:CreateXPBarPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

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

    local y = -5
    y = self:CreateHeader(panel, y, "EP-/Ruf-Leiste")
    y = self:CreateCheckbox(panel, y, "EP-/Ruf-Leiste aktivieren", "xpbar", "enabled", true, "Erfahrungs- und Ruf-Leisten anzeigen", ApplyXPBar)

    y = y - 15
    y = self:CreateHeader(panel, y, "Anzeige")
    y = self:CreateCheckbox(panel, y, "EP-Leiste zeigen", "xpbar", "showXP", true, "Erfahrungs-Fortschritt anzeigen", ApplyXPBar)
    y = self:CreateCheckbox(panel, y, "Ruf-Leiste zeigen", "xpbar", "showRep", true, "Ruf-Fortschritt anzeigen", ApplyXPBar)
    y = self:CreateCheckbox(panel, y, "Text zeigen", "xpbar", "showText", true, "Fortschrittstext auf den Leisten", ApplyXPBar)
    y = self:CreateCheckbox(panel, y, "Ausgeruht-EP zeigen", "xpbar", "showRested", true, "Ausgeruht-EP-Overlay anzeigen", ApplyXPBar)
    y = self:CreateCheckbox(panel, y, "Auf Max-Stufe ausblenden", "xpbar", "autoHideMaxLevel", false, "EP-Leiste auf Maximalstufe ausblenden", ApplyXPBar)

    y = y - 15
    y = self:CreateHeader(panel, y, "Darstellung")
    y = self:CreateSlider(panel, y, "Breite", "xpbar", "width", 200, 1200, 50, 600, ApplyXPBar)
    y = self:CreateSlider(panel, y, "Höhe", "xpbar", "height", 4, 20, 1, 8, ApplyXPBar)
    y = self:CreateSlider(panel, y, "Skalierung", "xpbar", "scale", 0.5, 2, 0.1, 1.0, ApplyXPBar)
    y = self:CreateSlider(panel, y, "Deckkraft", "xpbar", "alpha", 0.3, 1, 0.1, 1.0, ApplyXPBar)

    -- Reset Position Button (styled like the rest of the addon)
    y = y - 30
    local tr, tg, tb = GetThemeColor()

    local resetBtn = CreateFrame("Button", nil, Config.SectionParent(panel), "BackdropTemplate")
    resetBtn:SetSize(140, 32)
    resetBtn:SetPoint("TOPLEFT", 10, y)
    resetBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    resetBtn:SetBackdropColor(0.12, 0.12, 0.15, 1)
    resetBtn:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)

    local resetIcon = resetBtn:CreateTexture(nil, "ARTWORK")
    resetIcon:SetSize(16, 16)
    resetIcon:SetPoint("LEFT", 10, 0)
    resetIcon:SetTexture(132480)  -- Reset icon
    resetIcon:SetVertexColor(0.7, 0.7, 0.7)

    local resetText = resetBtn:CreateFontString(nil, "OVERLAY")
    resetText:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    resetText:SetPoint("LEFT", resetIcon, "RIGHT", 6, 0)
    resetText:SetText("Position zurücksetzen")
    resetText:SetTextColor(0.85, 0.85, 0.85)

    resetBtn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(tr * 0.2, tg * 0.2, tb * 0.2, 1)
        self:SetBackdropBorderColor(tr, tg, tb, 0.8)
        resetIcon:SetVertexColor(tr, tg, tb)
    end)
    resetBtn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(0.12, 0.12, 0.15, 1)
        self:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
        resetIcon:SetVertexColor(0.7, 0.7, 0.7)
    end)
    resetBtn:SetScript("OnClick", ResetPosition)

    -- Info text
    local infoTip = Config.SectionParent(panel):CreateFontString(nil, "OVERLAY")
    infoTip:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
    infoTip:SetPoint("TOPLEFT", 10, y - 45)
    infoTip:SetWidth(620)
    infoTip:SetJustifyH("LEFT")
    infoTip:SetText("|cffb3b3bcShift+Ziehen verschiebt die Leiste.\nShift+Scrollen skaliert, Strg+Scrollen ändert die Breite.\nMaus drüber für Detail-Infos zu EP/Ruf.|r")

    return panel
end

-- QoL Panel
function Config:CreateQoLPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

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

    local y = -5

    y = self:CreateHeader(panel, y, "Maus-Markierung")
    y = self:CreateCheckbox(panel, y, "Cursor-Markierung", "cursormarker", "enabled", true, "Leuchtender Ring um den Mauszeiger", ApplyCursor)
    y = self:CreateCheckbox(panel, y, "Nur im Kampf", "cursormarker", "combatOnly", false, "Ring nur während des Kampfes zeigen", ApplyCursor)
    y = self:CreateCheckbox(panel, y, "Klassenfarbe", "cursormarker", "classColor", false, "Ring in Klassenfarbe statt Akzentfarbe", ApplyCursor)
    y = self:CreateCheckbox(panel, y, "Pulsieren", "cursormarker", "pulse", true, "Ring pulsiert sanft", ApplyCursor)
    y = self:CreateSlider(panel, y, "Größe", "cursormarker", "size", 24, 96, 4, 48, ApplyCursor)

    y = self:CreateHeader(panel, y, "Daten-Leiste")
    y = self:CreateCheckbox(panel, y, "Daten-Leiste", "databar", "enabled", true, "Bewegliche Leiste mit Gold, Haltbarkeit, FPS, Latenz, Taschen … (Shift+Ziehen)", ApplyDataBar)
    y = self:CreateCheckbox(panel, y, "Gold", "databar", "showGold", true, nil, ApplyDataBar)
    y = self:CreateCheckbox(panel, y, "Haltbarkeit", "databar", "showDurability", true, nil, ApplyDataBar)
    y = self:CreateCheckbox(panel, y, "FPS", "databar", "showFPS", true, nil, ApplyDataBar)
    y = self:CreateCheckbox(panel, y, "Latenz", "databar", "showLatency", true, nil, ApplyDataBar)
    y = self:CreateCheckbox(panel, y, "Taschen", "databar", "showBags", true, nil, ApplyDataBar)
    y = self:CreateCheckbox(panel, y, "Freunde", "databar", "showFriends", true, nil, ApplyDataBar)
    y = self:CreateCheckbox(panel, y, "Gilde", "databar", "showGuild", true, nil, ApplyDataBar)
    y = self:CreateCheckbox(panel, y, "Koordinaten", "databar", "showCoords", true, nil, ApplyDataBar)
    y = self:CreateCheckbox(panel, y, "Uhrzeit", "databar", "showTime", true, nil, ApplyDataBar)
    y = self:CreateSlider(panel, y, "Schriftgröße", "databar", "fontSize", 9, 16, 1, 12, ApplyDataBar)
    y = self:CreateSlider(panel, y, "Höhe", "databar", "height", 18, 36, 2, 24, ApplyDataBar)

    y = y - 15
    y = self:CreateHeader(panel, y, "Quest-Tracker")
    y = self:CreateCheckbox(panel, y, "Quest-Tracker skinnen", "objectives", "enabled", true, "Blizzards Tracker im JugoUI-Stil (Reload nach Aus)", ApplyObjectives)
    y = self:CreateCheckbox(panel, y, "Akzent-Überschriften", "objectives", "accentHeaders", true, "Kategorie-Überschriften in Akzentfarbe", ApplyObjectives)
    y = self:CreateCheckbox(panel, y, "Im Kampf ausblenden", "objectives", "combatFade", false, "Tracker im Kampf auf 15% Deckkraft", ApplyObjectives)
    y = self:CreateButton(panel, y, "Tracker entsperren", function() if JugoUI.Objectives then JugoUI.Objectives:Unlock() end end)
    y = self:CreateButton(panel, y, "Tracker fixieren", function() if JugoUI.Objectives then JugoUI.Objectives:Lock() end end)

    local function ApplyFade()
        if JugoUI.CombatFade and JugoUI.CombatFade.ApplySettings then JugoUI.CombatFade:ApplySettings() end
    end
    y = y - 15
    y = self:CreateHeader(panel, y, "Combat Fade")
    y = self:CreateCheckbox(panel, y, "Combat Fade", "combatfade", "enabled", false, "Bars/Taschen/Mikromenü außerhalb des Kampfes ausblenden (Mouseover/Kampf zeigt sie)", ApplyFade)
    y = self:CreateSlider(panel, y, "Ausgeblendete Deckkraft", "combatfade", "fadedAlpha", 0, 0.6, 0.05, 0.0, ApplyFade)
    y = self:CreateCheckbox(panel, y, "Action Bars faden", "combatfade", "fadeBars", true, nil, ApplyFade)
    y = self:CreateCheckbox(panel, y, "Taschen faden", "combatfade", "fadeBags", true, nil, ApplyFade)
    y = self:CreateCheckbox(panel, y, "Mikromenü faden", "combatfade", "fadeMicroMenu", true, nil, ApplyFade)
    y = self:CreateCheckbox(panel, y, "Treffer-Blitz ausblenden", "combatfade", "hideHitIndicator", false, "Den roten Hit-Indicator am Player-Frame verstecken (Reload)", ApplyFade)
    y = self:CreateCheckbox(panel, y, "Fehlertext filtern", "combatfade", "hideErrors", false, "Rote Spam-Fehler (außer Reichweite, nicht bereit …) ausblenden", ApplyFade)

    y = y - 15
    y = self:CreateHeader(panel, y, "Cooldown-Text")
    y = self:CreateCheckbox(panel, y, "Cooldown-Zahlen", "cooldowns", "enabled", true, "Blizzards Countdown-Zahlen auf allen Cooldowns (Bars, Items, Auren)", ApplyCooldowns)

    y = y - 15
    y = self:CreateHeader(panel, y, "Automatisierung")
    y = self:CreateCheckbox(panel, y, "Auto-Reparatur", "qol", "autoRepair", true)
    y = self:CreateCheckbox(panel, y, "Gilden-Reparatur nutzen", "qol", "useGuildRepair", true)
    y = self:CreateCheckbox(panel, y, "Müll automatisch verkaufen", "qol", "autoSellJunk", true)
    y = self:CreateCheckbox(panel, y, "Schnelles Plündern", "qol", "fastLoot", true)
    y = self:CreateCheckbox(panel, y, "Einfaches Löschen", "qol", "easyDelete", true, "DELETE beim Löschen automatisch ausfüllen")

    y = y - 15
    y = self:CreateHeader(panel, y, "Quests")
    y = self:CreateCheckbox(panel, y, "Auto-Quest", "qol", "autoQuest", false, "Quests automatisch annehmen/abgeben")

    y = y - 15
    y = self:CreateHeader(panel, y, "Auto-Bestätigung")
    y = self:CreateCheckbox(panel, y, "Wiederbelebung auto-annehmen", "qol", "autoAcceptResurrect", true)
    y = self:CreateCheckbox(panel, y, "Beschwörung auto-annehmen", "qol", "autoAcceptSummon", true)
    y = self:CreateCheckbox(panel, y, "Einladungen auto-annehmen", "qol", "autoAcceptInvites", false, "Nur von Freunden/Gilde")

    y = y - 15
    y = self:CreateHeader(panel, y, "PvP & Sozial")
    y = self:CreateCheckbox(panel, y, "Duelle auto-ablehnen", "qol", "autoDeclineDuels", false)
    y = self:CreateCheckbox(panel, y, "Auto-Freigabe im BG", "qol", "autoReleaseBG", false)
    y = self:CreateCheckbox(panel, y, "Flüster-Einladung", "qol", "whisperInvite", false, "'inv' flüstern für Einladung")

    y = y - 15
    y = self:CreateHeader(panel, y, "Anzeige & Kamera")
    local function ApplyQoL()
        if JugoUI.QoL and JugoUI.QoL.ApplySettings then JugoUI.QoL:ApplySettings() end
    end
    y = self:CreateCheckbox(panel, y, "Gegenstandsstufe zeigen", "qol", "showItemLevel", true, "Item-Level auf Ausrüstungsplätzen zeigen", ApplyQoL)
    y = self:CreateCheckbox(panel, y, "Maximale Kameradistanz", "qol", "maxCameraDistance", true, nil, ApplyQoL)
    y = self:CreateCheckbox(panel, y, "Schnellere Kamera", "qol", "fasterCamera", true, nil, ApplyQoL)
    y = self:CreateCheckbox(panel, y, "Filmsequenzen überspringen", "qol", "skipCinematics", false)
    y = self:CreateCheckbox(panel, y, "Blizzard-Frames verschiebbar", "qol", "moveFrames", false, "Spieler-, Ziel- und Fokusrahmen per Ziehen verschieben (nicht im Kampf)", ApplyQoL)

    return panel
end

-- PvP Panel
function Config:CreatePvPPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    -- Callback for PvP settings
    local function ApplyPvP()
        if JugoUI.PvP and JugoUI.PvP.ApplySettings then
            JugoUI.PvP:ApplySettings()
        end
    end

    local y = -5
    y = self:CreateHeader(panel, y, "Intelligentes Tab-Targeting")
    y = self:CreateCheckbox(panel, y, "Nur Spieler (PvP)", "pvp", "smartTabEnabled", true, "In Arenen/BGs zielt Tab nur auf Spieler (ohne Pets, Totems, NPCs)", ApplyPvP)

    y = y - 10
    y = self:CreateHeader(panel, y, "Niedrig-Leben-Warnung")
    y = self:CreateCheckbox(panel, y, "Warnung aktivieren", "pvp", "lowHealthAlert", true, "Visuelle + optionale Chat-Warnung bei niedrigem HP", ApplyPvP)
    y = self:CreateSlider(panel, y, "Lebens-Schwelle %", "pvp", "lowHealthThreshold", 10, 50, 5, 30, ApplyPvP)
    y = self:CreateCheckbox(panel, y, "Gegner verfolgen", "pvp", "lowHealthTrackEnemies", true, "Warnen, wenn gegnerische Spieler niedrig sind", ApplyPvP)
    y = self:CreateCheckbox(panel, y, "Verbündete verfolgen", "pvp", "lowHealthTrackFriends", false, "Warnen, wenn verbündete Spieler niedrig sind", ApplyPvP)
    y = self:CreateCheckbox(panel, y, "Selbst verfolgen", "pvp", "lowHealthTrackSelf", false, "Warnen, wenn du niedrig bist", ApplyPvP)
    y = self:CreateDropdown(panel, y, "Chat-Kanal", "pvp", "lowHealthChannel", {"none", "say", "yell", "party", "raid"}, "none", ApplyPvP)

    y = y - 10
    y = self:CreateHeader(panel, y, "Unterbrechungs-Ansage")
    y = self:CreateCheckbox(panel, y, "Interrupt-Warnung aktivieren", "pvp", "interruptAnnounce", true, "Visuelle Warnung beim Unterbrechen anzeigen", ApplyPvP)
    y = self:CreateDropdown(panel, y, "Chat-Kanal", "pvp", "interruptChannel", {"none", "say", "yell", "party", "raid"}, "none", ApplyPvP)

    y = y - 10
    y = self:CreateHeader(panel, y, "Kill-Ansage")
    y = self:CreateCheckbox(panel, y, "Kill-Emote aktivieren", "pvp", "killAnnounce", true, "Zufälliges /me-Emote beim tödlichen Schlag senden", ApplyPvP)

    y = y - 10
    y = self:CreateHeader(panel, y, "Eigene Cooldown-Tracker")
    y = self:CreateCheckbox(panel, y, "Trinket/Racial zeigen", "unitframes", "showCooldownTrackers", true, "Eigene PvP-Trinket- und Racial-Cooldowns anzeigen", function(enabled)
        if JugoUI.UnitFrames and JugoUI.UnitFrames.cooldownTrackers then
            for _, tracker in pairs(JugoUI.UnitFrames.cooldownTrackers) do
                if tracker then
                    tracker:SetShown(enabled)
                end
            end
        end
    end)

    -- CC Tracker Section
    -- Arena Enemy Frames Section
    local function ApplyArenaFrames()
        if JugoUI.ArenaFrames and JugoUI.ArenaFrames.ApplySettings then
            JugoUI.ArenaFrames:ApplySettings()
        end
    end

    y = y - 15
    y = self:CreateHeader(panel, y, "Arena-Gegner-Frames")

    y = self:CreateDesc(panel, y, "Eigene arena1-3 Frames: Spec-Icon, klassengefärbte HP, Trinket-CD und natives DR direkt am Frame. Linksklick = Target, Rechtsklick = Focus. Test: /jugoarena test")

    y = self:CreateCheckbox(panel, y, "Arena-Frames aktivieren", "arenaframes", "enabled", true, "Eigene Arena-Gegner-Frames (Reload nötig)", nil)
    y = self:CreateCheckbox(panel, y, "Blizzard-Arena-Frames ausblenden", "arenaframes", "hideBlizzard", true, "Blizzards CompactArenaFrame verstecken", ApplyArenaFrames)
    y = self:CreateCheckbox(panel, y, "Trinket zeigen", "arenaframes", "showTrinket", true, "Trinket-Cooldown rechts am Frame", ApplyArenaFrames)
    y = self:CreateCheckbox(panel, y, "Racial zeigen", "arenaframes", "showRacial", true, "Racial-Cooldown neben dem Trinket (inkl. Shared-CD)", ApplyArenaFrames)
    y = self:CreateCheckbox(panel, y, "Dispel-CD zeigen", "arenaframes", "showDispel", true, "Dispel-Cooldown des Gegners (8s nach Dispel)", ApplyArenaFrames)
    y = self:CreateCheckbox(panel, y, "Absorbs zeigen", "arenaframes", "showAbsorbs", true, "Schild-Overlay auf der HP-Bar (Absorbs)", ApplyArenaFrames)
    y = self:CreateCheckbox(panel, y, "DR-Tracker zeigen", "arenaframes", "showDR", true, "Blizzards Live-DR-Tray, an unsere Frames verschoben", ApplyArenaFrames)
    y = self:CreateCheckbox(panel, y, "Target-of-Target", "arenaframes", "showToT", true, "Wen greift der Gegner an? Rot pulsierend = DICH, Kreuz = euer Healer", ApplyArenaFrames)
    y = self:CreateCheckbox(panel, y, "Castbar zeigen", "arenaframes", "showCastbar", true, "Mini-Castbar unter jedem Frame (grau = nicht kickbar)", ApplyArenaFrames)
    y = self:CreateCheckbox(panel, y, "Spec-Name zeigen", "arenaframes", "showName", true, "Spec-Name als Frame-Beschriftung", ApplyArenaFrames)
    y = self:CreateSlider(panel, y, "Frame-Breite", "arenaframes", "width", 140, 280, 5, 200, ApplyArenaFrames)
    y = self:CreateSlider(panel, y, "Frame-Höhe", "arenaframes", "height", 30, 70, 2, 46, ApplyArenaFrames)
    y = self:CreateSlider(panel, y, "Abstand (Castbar + DR)", "arenaframes", "spacing", 20, 70, 2, 46, ApplyArenaFrames)
    y = self:CreateSlider(panel, y, "Trinket-Größe", "arenaframes", "trinketSize", 24, 56, 2, 38, ApplyArenaFrames)

    y = self:CreateButton(panel, y, "Arena-Frames entsperren (Test)", function()
        if JugoUI.ArenaFrames then JugoUI.ArenaFrames:Unlock() end
    end)
    y = self:CreateButton(panel, y, "Arena-Frames sperren", function()
        if JugoUI.ArenaFrames then JugoUI.ArenaFrames:Lock() end
    end)
    y = self:CreateButton(panel, y, "Position zurücksetzen", function()
        if JugoUI.ArenaFrames then JugoUI.ArenaFrames:ResetPosition() end
    end)

    -- Arena Alerts Section
    y = y - 15
    y = self:CreateHeader(panel, y, "Arena-Warnungen")

    y = self:CreateDesc(panel, y, "Banner-Warnungen: eigener Healer in CC (rot), Gegner-Healer in CC (grün), Gegner in Stealth (gelb) + Queue-Countdown.")

    y = self:CreateCheckbox(panel, y, "Healer-CC-Alerts", "arenaalerts", "healerAlerts", true, "Warnung wenn dein/ihr Healer in CC ist", nil)
    y = self:CreateCheckbox(panel, y, "Stealth-Alert", "arenaalerts", "stealthAlert", true, "Banner + Auge am Frame wenn Gegner stealtht", nil)
    y = self:CreateCheckbox(panel, y, "Auto-Marker (Arena)", "arenaalerts", "autoMark", true, "Markiert beim Arena-Betreten automatisch die freundlichen Spieler mit Raid-Symbolen", nil)
    y = self:CreateCheckbox(panel, y, "Alert-Sounds", "arenaalerts", "alertSounds", true, "Raid-Warning-Sound bei Alerts", nil)
    y = self:CreateCheckbox(panel, y, "SafeQueue-Countdown", "arenaalerts", "safeQueue", true, "Verbleibende Zeit auf dem Queue-Annehmen-Dialog", nil)
    y = self:CreateCheckbox(panel, y, "Feign-Death-Erkennung", "arenaalerts", "feignAlert", true, "FEIGN!-Tag + Banner wenn der Hunter sich nur totstellt", nil)
    y = self:CreateCheckbox(panel, y, "Precog-Anzeige", "arenaalerts", "precogAlert", true, "PRECOG!-Tag am Gegner, wenn er Precognition hat (auf Retail 12.0.7 secret-sicher erraten)", nil)
    y = self:CreateCheckbox(panel, y, "Ausrüstungs-Warnung", "arenaalerts", "gearReminder", true, "Warnt beim Queue-Pop bei stark beschädigter Ausrüstung", nil)
    y = self:CreateCheckbox(panel, y, "Kick-Lockout am Frame", "kicklockout", "enabled", true, "Zeigt die Schulsperre am unterbrochenen Target/Focus", nil)
    y = self:CreateCheckbox(panel, y, "Queue-Pop-Sound", "arenaalerts", "queueSound", true, "Lauter Sound + Taskbar-Blinken wenn die Queue aufgeht", nil)
    y = self:CreateCheckbox(panel, y, "Loss-of-Control-Alert", "lossofcontrol", "enabled", true, "Großes CC-Icon + Timer mittig, wenn DU kontrolliert wirst (Stun/Fear/Silence). Über 'Unlock All' verschiebbar", function()
        if JugoUI.LossOfControl and JugoUI.LossOfControl.Update then JugoUI.LossOfControl:Update() end
    end)

    y = y - 15
    local function ApplyBuffReminder()
        if JugoUI.BuffReminder and JugoUI.BuffReminder.ApplySettings then JugoUI.BuffReminder:ApplySettings() end
    end
    y = self:CreateHeader(panel, y, "Buff-Reminder")
    y = self:CreateCheckbox(panel, y, "Buff-Reminder", "buffreminder", "enabled", true, "Pulsierende Icons für fehlende Buffs (Klassenbuff, Schild, Waffen-Imbue/Gift). Shift+Ziehen verschiebt", ApplyBuffReminder)
    y = self:CreateSlider(panel, y, "Icon-Größe", "buffreminder", "iconSize", 30, 64, 2, 44, ApplyBuffReminder)

    y = y - 15
    y = self:CreateHeader(panel, y, "Gruppen-Trinkets")

    y = self:CreateDesc(panel, y, "Trinket-/CC-Break-Status deiner Mitspieler unter dem Player-Frame (Rahmen = Klassenfarbe).")

    y = self:CreateCheckbox(panel, y, "Gruppen-Trinkets aktivieren", "partytrinkets", "enabled", true, "Mitspieler-Trinkets anzeigen", function()
        if JugoUI.PartyTrinkets then JugoUI.PartyTrinkets:UpdateRoster() end
    end)
    y = self:CreateSlider(panel, y, "Icon-Größe", "partytrinkets", "size", 18, 40, 2, 24, function()
        if JugoUI.PartyTrinkets and JugoUI.PartyTrinkets.ApplySettings then JugoUI.PartyTrinkets:ApplySettings() end
    end)

    -- DR (Diminishing Returns) Section
    y = y - 15
    y = self:CreateHeader(panel, y, "Abnehmende Wirkung (DR)")

    y = self:CreateDesc(panel, y, "Aktiviert Blizzards natives PvP-DR auf den Arena-Gegnerframes (Stun/Incap/Silence/Disorient). Reload empfohlen nach Aktivierung.")

    y = self:CreateCheckbox(panel, y, "DR-Tracker aktivieren", "drtracker", "enabled", true, "Native PvP DR auf Arena-Gegnern", function()
        if not JugoUI.DRTracker then return end
        if JugoUI.db.profile.drtracker and JugoUI.db.profile.drtracker.enabled then
            JugoUI.DRTracker:Enable()
        else
            JugoUI.DRTracker:Disable()
        end
    end)

    -- Trinket Tracker Section
    y = y - 15
    y = self:CreateHeader(panel, y, "Trinket-Tracker")

    y = self:CreateDesc(panel, y, "PvP-Trinket/Medallion-Cooldown pro Arena-Gegner. Entsperren zum Positionieren.")

    local function UpdateTrinkets()
        if JugoUI.Trinkets and JugoUI.Trinkets.ApplySettings then JugoUI.Trinkets:ApplySettings() end
    end

    y = self:CreateCheckbox(panel, y, "Trinket-Tracker aktivieren", "trinkets", "enabled", true, "Trinket-CD am Target-/Focus-Frame (fixiert)", function()
        if JugoUI.Trinkets then JugoUI.Trinkets:UpdateAll() end
    end)
    y = self:CreateSlider(panel, y, "Icon-Größe", "trinkets", "size", 20, 60, 2, 30, UpdateTrinkets)

    -- Immunity / Defensive Tracker Section
    y = y - 15
    y = self:CreateHeader(panel, y, "Immunitäts-/Defensiv-Tracker")

    y = self:CreateDesc(panel, y, "Warnt bei großen Defensives/Immunitäten auf Target/Focus (kein Burst verschwenden).")

    local function UpdateImmunities()
        if JugoUI.Immunities and JugoUI.Immunities.ApplySettings then JugoUI.Immunities:ApplySettings() end
    end

    y = self:CreateCheckbox(panel, y, "Immunitäts-Tracker aktivieren", "immunities", "enabled", true, "Defensives/Immunitäten am Target-/Focus-Frame (fixiert)", function()
        if JugoUI.Immunities then JugoUI.Immunities:UpdateAll() end
    end)
    y = self:CreateSlider(panel, y, "Icon-Größe", "immunities", "size", 20, 60, 2, 30, UpdateImmunities)

    -- Enemy Cooldown Tracker Section
    y = y - 15
    y = self:CreateHeader(panel, y, "Gegner-Cooldown-Tracker")

    if JugoUI.PVP_OFFENSIVE_BLOCKED then
        y = self:CreateDesc(panel, y, "|cffff5555Seit Blizzard-Patch 12.0.7 deaktiviert.|r Das Anzeigen/Verfolgen gegnerischer Offensiv-Cooldowns (Fenster, Nameplates) ist auf Retail von Blizzard gesperrt. Auf Classic/MoP/TBC weiterhin verfügbar.")
        return panel
    end

    y = self:CreateDesc(panel, y, "Gegner-CDs (Interrupt/CC/Defensive/Burst). Fenster und Nameplates getrennt schaltbar. In Arena durch secret values eingeschränkt (siehe Doku).")

    local function RefreshEnemyCD()
        if JugoUI.EnemyCooldowns then
            JugoUI.EnemyCooldowns:RefreshWindow()
            JugoUI.EnemyCooldowns:UpdateNameplates()
        end
    end

    y = self:CreateCheckbox(panel, y, "Bildschirm-Fenster", "enemycd", "windowEnabled", true, "Separates, bewegbares CD-Fenster", RefreshEnemyCD)
    y = self:CreateCheckbox(panel, y, "Auf Nameplates", "enemycd", "nameplateEnabled", true, "CD-Icons über den Gegner-Nameplates", RefreshEnemyCD)
    y = self:CreateSlider(panel, y, "Icon-Größe", "enemycd", "size", 20, 60, 2, 30, function()
        if JugoUI.EnemyCooldowns and JugoUI.EnemyCooldowns.ApplySettings then JugoUI.EnemyCooldowns:ApplySettings() end
    end)
    y = self:CreateButton(panel, y, "CD-Fenster entsperren", function()
        if JugoUI.EnemyCooldowns then JugoUI.EnemyCooldowns:Unlock() end
    end)
    y = self:CreateButton(panel, y, "CD-Fenster sperren", function()
        if JugoUI.EnemyCooldowns then JugoUI.EnemyCooldowns:Lock() end
    end)

    return panel
end

-- PvE Panel (Under Construction)
function Config:CreatePvEPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    local function ApplyPvE()
        if JugoUI.PvE and JugoUI.PvE.ApplySettings then
            JugoUI.PvE:ApplySettings()
        end
    end

    local y = -5
    y = self:CreateHeader(panel, y, "PvE-Module")
    y = self:CreateDesc(panel, y, "Taktik-Helfer für Dungeons & Raids. Frames mit Shift+Ziehen verschieben.")
    y = self:CreateCheckbox(panel, y, "PvE-Features aktivieren", "pve", "enabled", true, "Master-Schalter für alle PvE-Helfer", ApplyPvE)

    y = y - 12
    y = self:CreateHeader(panel, y, "Mythic+ Dashboard")
    y = self:CreateDesc(panel, y, "Keystone, Affixe, Dungeon-Timer (+2/+3-Schwelle), Gegnerkräfte-% und Tode/Zeitverlust – erscheint automatisch im M+.")
    y = self:CreateCheckbox(panel, y, "M+ Dashboard zeigen", "pve", "mplus", true, "Eigenständiges Mythic+-Infofenster", ApplyPvE)
    y = self:CreateButton(panel, y, "Dashboard-Vorschau (8s)", function()
        if JugoUI.PvE then JugoUI.PvE:TestMPlus() end
    end)

    y = y - 12
    y = self:CreateHeader(panel, y, "Pull-Timer")
    y = self:CreateDesc(panel, y, "Befehl: /pull 8  →  großer Countdown für dich + native Gruppen-Ansage. /pull 0 bricht ab.")
    y = self:CreateCheckbox(panel, y, "Pull-Countdown-Overlay", "pve", "pull", true, "Eigener animierter Countdown bei /pull oder Gruppen-Countdown", ApplyPvE)
    y = self:CreateButton(panel, y, "Test: 5s Countdown", function()
        if JugoUI.PvE then JugoUI.PvE:ShowPullCountdown(5) end
    end)

    y = y - 12
    y = self:CreateHeader(panel, y, "Raid-Werkzeuge")
    y = self:CreateDesc(panel, y, "Bereit-Prüfung, Rollen-Abfrage, In-Raid-umwandeln und Welt-Marker (/wm). Zeigt sich automatisch in der Gruppe.")
    y = self:CreateCheckbox(panel, y, "Raid-Werkzeuge zeigen", "pve", "raidTools", true, "Kompaktes Panel mit Gruppen-Tools", ApplyPvE)

    y = y - 12
    y = self:CreateHeader(panel, y, "Raid-Cooldowns")
    y = self:CreateDesc(panel, y, "Kleines Widget in Raid/M+: verfügbare Kampf-Wiederbelebungen + Bloodlust-Status (aktiv / verbraucht / bereit).")
    y = self:CreateCheckbox(panel, y, "Raid-CD-Anzeige", "pve", "battleRez", true, "Battle-Rez-Ladungen + Bloodlust-Status", ApplyPvE)

    y = y - 12
    y = self:CreateHeader(panel, y, "Kampf-Timer")
    y = self:CreateDesc(panel, y, "Zeigt die Kampfdauer; setzt sich beim Boss-Pull (Encounter) zurück.")
    y = self:CreateCheckbox(panel, y, "Kampf-Timer zeigen", "pve", "combatTimer", true, "Dauer des aktuellen Kampfes", ApplyPvE)

    y = y - 12
    y = self:CreateHeader(panel, y, "Große Truhe")
    y = self:CreateDesc(panel, y, "Wöchentliche Belohnungs-Slots je Kategorie auf einen Blick.")
    y = self:CreateButton(panel, y, "Vault-Vorschau öffnen (/jugovault)", function()
        if JugoUI.PvE then JugoUI.PvE:ToggleVault() end
    end)

    return panel
end

-- Profiles Panel (Simplified)
function Config:CreateProfilesPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    -- Get theme color
    local tr, tg, tb = 0, 0.6, 0.3
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.theme then
        local t = JugoUI.db.profile.theme
        tr, tg, tb = t.r or 0, t.g or 0.6, t.b or 0.3
    end

    -- Current profile display
    local currentProfileBg = CreateFrame("Frame", nil, Config.SectionParent(panel), "BackdropTemplate")
    currentProfileBg:SetSize(380, 60)
    currentProfileBg:SetPoint("TOP", 0, -20)
    currentProfileBg:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    currentProfileBg:SetBackdropColor(0.05, 0.15, 0.1, 0.8)
    currentProfileBg:SetBackdropBorderColor(tr, tg, tb, 0.6)

    local profileIcon = currentProfileBg:CreateTexture(nil, "ARTWORK")
    profileIcon:SetSize(32, 32)
    profileIcon:SetPoint("LEFT", 15, 0)
    profileIcon:SetTexture(136243)  -- Gear icon
    profileIcon:SetVertexColor(tr, tg, tb, 1)

    local profileLabel = currentProfileBg:CreateFontString(nil, "OVERLAY")
    profileLabel:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    profileLabel:SetPoint("TOPLEFT", profileIcon, "TOPRIGHT", 12, -5)
    profileLabel:SetText("|cffb3b3bcAktuelles Profil|r")

    -- Show character name with realm
    local playerName = UnitName("player") or "Unknown"
    local realmName = GetRealmName() or ""
    local displayName = playerName .. " - " .. realmName
    local profileName = currentProfileBg:CreateFontString(nil, "OVERLAY")
    profileName:SetFont("Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
    profileName:SetPoint("TOPLEFT", profileLabel, "BOTTOMLEFT", 0, -4)
    profileName:SetText(string.format("|cff%02x%02x%02x%s|r", tr*255, tg*255, tb*255, displayName))

    local y = -100

    -- Export/Import Section
    y = self:CreateHeader(panel, y, "Export & Import")

    -- Styled buttons container
    local buttonContainer = CreateFrame("Frame", nil, Config.SectionParent(panel))
    buttonContainer:SetSize(380, 40)
    buttonContainer:SetPoint("TOPLEFT", 10, y)
    y = y - 50

    -- Export button (styled)
    local exportBtn = CreateFrame("Button", nil, buttonContainer, "BackdropTemplate")
    exportBtn:SetSize(180, 36)
    exportBtn:SetPoint("LEFT", 0, 0)
    exportBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    exportBtn:SetBackdropColor(0.12, 0.12, 0.15, 1)
    exportBtn:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)

    local exportIcon = exportBtn:CreateTexture(nil, "ARTWORK")
    exportIcon:SetSize(20, 20)
    exportIcon:SetPoint("LEFT", 12, 0)
    exportIcon:SetTexture(132760)  -- Arrow up icon
    exportIcon:SetVertexColor(0.7, 0.9, 0.7)

    local exportText = exportBtn:CreateFontString(nil, "OVERLAY")
    exportText:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    exportText:SetPoint("LEFT", exportIcon, "RIGHT", 8, 0)
    exportText:SetText("|cffffffffEinstellungen exportieren|r")

    exportBtn:SetScript("OnEnter", function()
        exportBtn:SetBackdropColor(0.18, 0.22, 0.2, 1)
        exportBtn:SetBackdropBorderColor(tr, tg, tb, 0.8)
    end)
    exportBtn:SetScript("OnLeave", function()
        exportBtn:SetBackdropColor(0.12, 0.12, 0.15, 1)
        exportBtn:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
    end)
    exportBtn:SetScript("OnClick", function()
        Config:ShowExportFrame()
    end)

    -- Import button (styled)
    local importBtn = CreateFrame("Button", nil, buttonContainer, "BackdropTemplate")
    importBtn:SetSize(180, 36)
    importBtn:SetPoint("LEFT", exportBtn, "RIGHT", 10, 0)
    importBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    importBtn:SetBackdropColor(0.12, 0.12, 0.15, 1)
    importBtn:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)

    local importIcon = importBtn:CreateTexture(nil, "ARTWORK")
    importIcon:SetSize(20, 20)
    importIcon:SetPoint("LEFT", 12, 0)
    importIcon:SetTexture(132761)  -- Arrow down icon
    importIcon:SetVertexColor(0.7, 0.8, 1)

    local importText = importBtn:CreateFontString(nil, "OVERLAY")
    importText:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    importText:SetPoint("LEFT", importIcon, "RIGHT", 8, 0)
    importText:SetText("|cffffffffEinstellungen importieren|r")

    importBtn:SetScript("OnEnter", function()
        importBtn:SetBackdropColor(0.18, 0.2, 0.24, 1)
        importBtn:SetBackdropBorderColor(tr, tg, tb, 0.8)
    end)
    importBtn:SetScript("OnLeave", function()
        importBtn:SetBackdropColor(0.12, 0.12, 0.15, 1)
        importBtn:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
    end)
    importBtn:SetScript("OnClick", function()
        Config:ShowImportFrame()
    end)

    -- Reset Section
    y = self:CreateHeader(panel, y, "Zurücksetzen")

    -- Reset button (styled, red tint)
    local resetBtn = CreateFrame("Button", nil, Config.SectionParent(panel), "BackdropTemplate")
    resetBtn:SetSize(200, 36)
    resetBtn:SetPoint("TOPLEFT", 10, y)
    resetBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    resetBtn:SetBackdropColor(0.18, 0.1, 0.1, 1)
    resetBtn:SetBackdropBorderColor(0.5, 0.2, 0.2, 1)

    local resetIcon = resetBtn:CreateTexture(nil, "ARTWORK")
    resetIcon:SetSize(20, 20)
    resetIcon:SetPoint("LEFT", 12, 0)
    resetIcon:SetTexture(132480)  -- Reset/refresh icon
    resetIcon:SetVertexColor(1, 0.5, 0.5)

    local resetText = resetBtn:CreateFontString(nil, "OVERLAY")
    resetText:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    resetText:SetPoint("LEFT", resetIcon, "RIGHT", 8, 0)
    resetText:SetText("|cffffffffAlle Einstellungen zurücksetzen|r")

    resetBtn:SetScript("OnEnter", function()
        resetBtn:SetBackdropColor(0.25, 0.12, 0.12, 1)
        resetBtn:SetBackdropBorderColor(0.8, 0.3, 0.3, 1)
    end)
    resetBtn:SetScript("OnLeave", function()
        resetBtn:SetBackdropColor(0.18, 0.1, 0.1, 1)
        resetBtn:SetBackdropBorderColor(0.5, 0.2, 0.2, 1)
    end)
    resetBtn:SetScript("OnClick", function()
        -- Translate at show time (at file-load the DB/language isn't known yet)
        if JugoUI.T then
            StaticPopupDialogs["JUGOUI_CONFIRM_RESET"].text = JugoUI.T("Wirklich ALLE JugoUI-Einstellungen zurücksetzen?")
        end
        StaticPopup_Show("JUGOUI_CONFIRM_RESET")
    end)

    return panel
end

-- Create confirmation popup for reset
StaticPopupDialogs["JUGOUI_CONFIRM_RESET"] = {
    text = JugoUI.T and JugoUI.T("Wirklich ALLE JugoUI-Einstellungen zurücksetzen?") or "Wirklich ALLE JugoUI-Einstellungen zurücksetzen?",
    button1 = YES or "Ja",
    button2 = NO or "Nein",
    OnAccept = function()
        if JugoUI.db then
            JugoUI.db:ResetProfile()
            print(JugoUI.T("|cff00ff00JugoUI:|r Alle Einstellungen zurückgesetzt!"))
            ReloadUI()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- Show export frame
function Config:ShowExportFrame()
    if not self.exportFrame then
        local frame = CreateFrame("Frame", "JugoUI_Export", UIParent, "BackdropTemplate")
        frame:SetSize(500, 350)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
        })
        frame:SetBackdropColor(0.03, 0.03, 0.06, 0.98)
        frame:SetBackdropBorderColor(0, 0.6, 0.3, 1)
        frame:EnableMouse(true)
        frame:SetMovable(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
        frame:Hide()

        -- Title
        local title = frame:CreateFontString(nil, "OVERLAY")
        title:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
        title:SetPoint("TOP", 0, -12)
        title:SetText("|cff00cc66Einstellungen exportieren|r")

        -- Info
        local info = frame:CreateFontString(nil, "OVERLAY")
        info:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
        info:SetPoint("TOP", title, "BOTTOM", 0, -4)
        info:SetText("|cffb3b3bcStrg+A zum Markieren, Strg+C zum Kopieren|r")

        -- Close button
        local close = CreateFrame("Button", nil, frame)
        close:SetSize(24, 24)
        close:SetPoint("TOPRIGHT", -8, -8)
        close:SetNormalFontObject(GameFontNormal)
        close:SetText("X")
        close:GetFontString():SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
        close:GetFontString():SetTextColor(0.8, 0.3, 0.3)
        close:SetScript("OnClick", function() frame:Hide() end)
        close:SetScript("OnEnter", function(self) self:GetFontString():SetTextColor(1, 0.4, 0.4) end)
        close:SetScript("OnLeave", function(self) self:GetFontString():SetTextColor(0.8, 0.3, 0.3) end)

        -- Scroll frame
        local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
        scrollFrame:SetPoint("TOPLEFT", 15, -50)
        scrollFrame:SetPoint("BOTTOMRIGHT", -35, 15)

        -- Edit box
        local editBox = CreateFrame("EditBox", nil, scrollFrame)
        editBox:SetMultiLine(true)
        editBox:SetMaxLetters(999999)
        editBox:SetAutoFocus(false)
        editBox:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
        editBox:SetWidth(430)
        editBox:SetTextColor(0.9, 0.9, 0.9)
        editBox:SetScript("OnEscapePressed", function() frame:Hide() end)
        scrollFrame:SetScrollChild(editBox)

        frame.editBox = editBox
        self.exportFrame = frame
        tinsert(UISpecialFrames, "JugoUI_Export")
    end

    -- Serialize settings
    local settings = JugoUI.db.profile
    local serialized = self:SerializeSettings(settings)
    self.exportFrame.editBox:SetText(serialized)
    self.exportFrame.editBox:SetFocus()
    self.exportFrame.editBox:HighlightText()
    self.exportFrame:Show()
end

-- Show import frame
function Config:ShowImportFrame()
    if not self.importFrame then
        local frame = CreateFrame("Frame", "JugoUI_Import", UIParent, "BackdropTemplate")
        frame:SetSize(500, 350)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
        })
        frame:SetBackdropColor(0.03, 0.03, 0.06, 0.98)
        frame:SetBackdropBorderColor(0.6, 0.4, 0, 1)
        frame:EnableMouse(true)
        frame:SetMovable(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
        frame:Hide()

        -- Title
        local title = frame:CreateFontString(nil, "OVERLAY")
        title:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
        title:SetPoint("TOP", 0, -12)
        title:SetText("|cffffcc00Einstellungen importieren|r")

        -- Info
        local info = frame:CreateFontString(nil, "OVERLAY")
        info:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
        info:SetPoint("TOP", title, "BOTTOM", 0, -4)
        info:SetText("|cffb3b3bcExportierte Einstellungen einfügen, dann auf Importieren klicken|r")

        -- Close button
        local close = CreateFrame("Button", nil, frame)
        close:SetSize(24, 24)
        close:SetPoint("TOPRIGHT", -8, -8)
        close:SetNormalFontObject(GameFontNormal)
        close:SetText("X")
        close:GetFontString():SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
        close:GetFontString():SetTextColor(0.8, 0.3, 0.3)
        close:SetScript("OnClick", function() frame:Hide() end)
        close:SetScript("OnEnter", function(self) self:GetFontString():SetTextColor(1, 0.4, 0.4) end)
        close:SetScript("OnLeave", function(self) self:GetFontString():SetTextColor(0.8, 0.3, 0.3) end)

        -- Scroll frame
        local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
        scrollFrame:SetPoint("TOPLEFT", 15, -50)
        scrollFrame:SetPoint("BOTTOMRIGHT", -35, 50)

        -- Edit box
        local editBox = CreateFrame("EditBox", nil, scrollFrame)
        editBox:SetMultiLine(true)
        editBox:SetMaxLetters(999999)
        editBox:SetAutoFocus(false)
        editBox:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
        editBox:SetWidth(430)
        editBox:SetTextColor(0.9, 0.9, 0.9)
        editBox:SetScript("OnEscapePressed", function() frame:Hide() end)
        scrollFrame:SetScrollChild(editBox)

        -- Import button
        local importBtn = CreateFrame("Button", nil, frame, "BackdropTemplate")
        importBtn:SetSize(100, 28)
        importBtn:SetPoint("BOTTOM", 0, 15)
        importBtn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        importBtn:SetBackdropColor(0.1, 0.3, 0.15, 1)
        importBtn:SetBackdropBorderColor(0, 0.6, 0.3, 1)

        local btnText = importBtn:CreateFontString(nil, "OVERLAY")
        btnText:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
        btnText:SetPoint("CENTER")
        btnText:SetText("Importieren")
        btnText:SetTextColor(0, 0.9, 0.4)

        importBtn:SetScript("OnEnter", function(self)
            self:SetBackdropColor(0.15, 0.4, 0.2, 1)
        end)
        importBtn:SetScript("OnLeave", function(self)
            self:SetBackdropColor(0.1, 0.3, 0.15, 1)
        end)
        importBtn:SetScript("OnClick", function()
            local text = editBox:GetText()
            if text and text ~= "" then
                Config:ImportSettings(text)
            else
                print("|cffff0000JugoUI:|r Keine Einstellungen zum Importieren!")
            end
        end)

        frame.editBox = editBox
        self.importFrame = frame
        tinsert(UISpecialFrames, "JugoUI_Import")
    end

    self.importFrame.editBox:SetText("")
    self.importFrame.editBox:SetFocus()
    self.importFrame:Show()
end

-- Serialize settings to string
function Config:SerializeSettings(tbl)
    local function serialize(val)
        if type(val) == "table" then
            local parts = {}
            for k, v in pairs(val) do
                local key = type(k) == "string" and ('["'..k..'"]') or ("["..tostring(k).."]")
                table.insert(parts, key.."="..serialize(v))
            end
            return "{"..table.concat(parts, ",").."}"
        elseif type(val) == "string" then
            return '"'..val:gsub('"', '\\"'):gsub("\n", "\\n")..'"'
        elseif type(val) == "boolean" then
            return val and "true" or "false"
        else
            return tostring(val)
        end
    end
    return "JugoUI:"..serialize(tbl)
end

-- Import settings from string
function Config:ImportSettings(str)
    if not str:find("^JugoUI:") then
        print("|cffff0000JugoUI:|r Ungültiger Import-Text!")
        return
    end

    local data = str:gsub("^JugoUI:", "")

    -- Safe execution
    local func, err = loadstring("return "..data)
    if not func then
        print("|cffff0000JugoUI:|r Einstellungen konnten nicht gelesen werden: "..tostring(err))
        return
    end

    local success, result = pcall(func)
    if not success or type(result) ~= "table" then
        print("|cffff0000JugoUI:|r Ungültige Einstellungs-Daten!")
        return
    end

    -- Apply settings
    for k, v in pairs(result) do
        if JugoUI.db.profile[k] ~= nil then
            if type(v) == "table" and type(JugoUI.db.profile[k]) == "table" then
                for k2, v2 in pairs(v) do
                    JugoUI.db.profile[k][k2] = v2
                end
            else
                JugoUI.db.profile[k] = v
            end
        end
    end

    -- Hide import frame
    if self.importFrame then
        self.importFrame:Hide()
    end

    print("|cff00ff00JugoUI:|r Einstellungen erfolgreich importiert! Lade neu …")
    C_Timer.After(0.3, ReloadUI)
end

-- Bags Panel
function Config:CreateBagsPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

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

    local y = -5
    y = self:CreateHeader(panel, y, "Taschen-Skin")

    y = self:CreateDesc(panel, y, "JugoUI gestaltet Blizzards Standard-Taschen im eigenen Stil. Alle Taschen-Funktionen (Suche, Sortieren usw.) bleiben erhalten.")

    y = y - 10
    y = self:CreateHeader(panel, y, "Layout")

    -- OneBag toggle callback
    local function OneBagCallback(value)
        if JugoUI.Bags and JugoUI.Bags.SetOneBag then
            JugoUI.Bags:SetOneBag(value)
        end
    end

    y = self:CreateCheckbox(panel, y, "Eine Tasche (kombiniert)", "bags", "oneBag", false, "Alle Taschen in einem Fenster zusammenfassen (wie Blizzards 'Taschen kombinieren')", OneBagCallback)

    y = y - 10
    y = self:CreateHeader(panel, y, "Darstellung")
    y = self:CreateSlider(panel, y, "Skalierung", "bags", "scale", 50, 150, 5, 100, BagsScaleCallback)
    y = self:CreateSlider(panel, y, "Transparenz", "bags", "alpha", 50, 100, 5, 100, BagsAlphaCallback)
    y = self:CreateCheckbox(panel, y, "Nach Qualität färben", "bags", "qualityBorder", true, "Slot-Rahmen nach Item-Qualität färben", BagsSettingsCallback)

    y = y - 15
    y = self:CreateHeader(panel, y, "Item-Info-Overlays")
    y = self:CreateCheckbox(panel, y, "Gegenstandsstufe zeigen", "bags", "showItemLevel", true, "Item-Level auf Ausrüstungsteilen zeigen", BagsSettingsCallback)
    y = self:CreateCheckbox(panel, y, "Müll-Icon zeigen", "bags", "showJunk", true, "Münz-Icon auf Müll-Items zeigen", BagsSettingsCallback)
    y = self:CreateCheckbox(panel, y, "Beim Öffnen sortieren", "bags", "autoSort", false, "Sortiert die Taschen automatisch beim Öffnen (Blizzards Sortierung)", BagsSettingsCallback)
    y = self:CreateDesc(panel, y, "Suche & Sortier-Button sind in der kombinierten Ansicht ('Eine Tasche') von Blizzard bereits enthalten.")

    return panel
end

-- Skins Panel
function Config:CreateSkinsPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel._accordion = true
    panel:SetAllPoints()
    panel:Hide()

    -- Use parent directly (already inside scroll frame)
    local scrollChild = panel

    local y = -5

    local function ApplyTheme()
        if JugoUI.Skins and JugoUI.Skins.ApplyTheme then
            JugoUI.Skins:ApplyTheme()
        end
    end

    local function CreateThemeButton(parent, theme, xOffset, yOffset)
        local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
        btn:SetSize(145, 24)
        btn:SetPoint("TOPLEFT", xOffset, yOffset)
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
        })
        btn:SetBackdropColor(theme.r * 0.3, theme.g * 0.3, theme.b * 0.3, 0.9)
        btn:SetBackdropBorderColor(theme.r, theme.g, theme.b, 1)

        local preview = btn:CreateTexture(nil, "ARTWORK")
        preview:SetSize(14, 14)
        preview:SetPoint("LEFT", 4, 0)
        preview:SetColorTexture(theme.r, theme.g, theme.b, 1)

        local text = btn:CreateFontString(nil, "OVERLAY")
        text:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
        text:SetPoint("LEFT", preview, "RIGHT", 5, 0)
        text:SetText(theme.name)
        text:SetTextColor(1, 1, 1)

        btn:SetScript("OnClick", function()
            if not JugoUI.db.profile.theme then
                JugoUI.db.profile.theme = {}
            end
            JugoUI.db.profile.theme.r = theme.r
            JugoUI.db.profile.theme.g = theme.g
            JugoUI.db.profile.theme.b = theme.b
            JugoUI.db.profile.theme.a = 0.8
            ApplyTheme()
        end)

        btn:SetScript("OnEnter", function(self)
            self:SetBackdropColor(theme.r * 0.5, theme.g * 0.5, theme.b * 0.5, 1)
        end)
        btn:SetScript("OnLeave", function(self)
            self:SetBackdropColor(theme.r * 0.3, theme.g * 0.3, theme.b * 0.3, 0.9)
        end)

        return btn
    end

    -- Quick Apply section
    y = self:CreateHeader(scrollChild, y, "Schnell anwenden")

    y = self:CreateDesc(scrollChild, y, "Theme schnell anhand deines Charakters anwenden.")

    -- Quick apply buttons
    local tr, tg, tb = GetThemeColor()

    local classBtn = CreateFrame("Button", nil, Config.SectionParent(scrollChild), "BackdropTemplate")
    classBtn:SetSize(145, 26)
    classBtn:SetPoint("TOPLEFT", 10, y)
    classBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    classBtn:SetBackdropColor(tr * 0.2, tg * 0.2, tb * 0.2, 0.9)
    classBtn:SetBackdropBorderColor(tr, tg, tb, 0.8)

    local classText = classBtn:CreateFontString(nil, "OVERLAY")
    classText:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    classText:SetPoint("CENTER")
    classText:SetText("Klassenfarbe nutzen")
    classText:SetTextColor(1, 1, 1)

    classBtn:SetScript("OnClick", function()
        if JugoUI.Skins and JugoUI.Skins.ApplyClassColor then
            JugoUI.Skins:ApplyClassColor()
        end
    end)
    classBtn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(tr * 0.4, tg * 0.4, tb * 0.4, 1)
    end)
    classBtn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(tr * 0.2, tg * 0.2, tb * 0.2, 0.9)
    end)

    local factionBtn = CreateFrame("Button", nil, Config.SectionParent(scrollChild), "BackdropTemplate")
    factionBtn:SetSize(145, 26)
    factionBtn:SetPoint("LEFT", classBtn, "RIGHT", 10, 0)
    factionBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    factionBtn:SetBackdropColor(tr * 0.2, tg * 0.2, tb * 0.2, 0.9)
    factionBtn:SetBackdropBorderColor(tr, tg, tb, 0.8)

    local factionText = factionBtn:CreateFontString(nil, "OVERLAY")
    factionText:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    factionText:SetPoint("CENTER")
    factionText:SetText("Fraktionsfarbe nutzen")
    factionText:SetTextColor(1, 1, 1)

    factionBtn:SetScript("OnClick", function()
        if JugoUI.Skins and JugoUI.Skins.ApplyFactionColor then
            JugoUI.Skins:ApplyFactionColor()
        end
    end)
    factionBtn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(tr * 0.4, tg * 0.4, tb * 0.4, 1)
    end)
    factionBtn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(tr * 0.2, tg * 0.2, tb * 0.2, 0.9)
    end)

    y = y - 40

    -- Standard Colors
    y = self:CreateHeader(scrollChild, y, "Standard-Farben")
    local standardThemes = {
        {name = "Emerald", r = 0, g = 0.8, b = 0.4},
        {name = "Ocean Blue", r = 0.2, g = 0.5, b = 0.9},
        {name = "Royal Purple", r = 0.6, g = 0.2, b = 0.8},
        {name = "Crimson", r = 0.85, g = 0.15, b = 0.2},
        {name = "Sunset Orange", r = 0.95, g = 0.5, b = 0.1},
        {name = "Golden", r = 0.9, g = 0.75, b = 0.2},
        {name = "Cyan", r = 0.1, g = 0.8, b = 0.8},
        {name = "Silver", r = 0.7, g = 0.7, b = 0.75},
        {name = "Rose", r = 0.9, g = 0.4, b = 0.55},
        {name = "Teal", r = 0.15, g = 0.6, b = 0.55},
    }

    local col = 0
    for i, theme in ipairs(standardThemes) do
        local xOffset = 10 + (col * 155)
        CreateThemeButton(scrollChild, theme, xOffset, y)
        col = col + 1
        if col >= 3 then
            col = 0
            y = y - 28
        end
    end
    if col ~= 0 then y = y - 28 end

    y = y - 15

    -- Class Colors
    y = self:CreateHeader(scrollChild, y, "Klassenfarben")
    local classThemes = {
        {name = "Death Knight", r = 0.77, g = 0.12, b = 0.23},
        {name = "Demon Hunter", r = 0.64, g = 0.19, b = 0.79},
        {name = "Druid", r = 1.0, g = 0.49, b = 0.04},
        {name = "Evoker", r = 0.2, g = 0.58, b = 0.5},
        {name = "Hunter", r = 0.67, g = 0.83, b = 0.45},
        {name = "Mage", r = 0.25, g = 0.78, b = 0.92},
        {name = "Monk", r = 0.0, g = 1.0, b = 0.59},
        {name = "Paladin", r = 0.96, g = 0.55, b = 0.73},
        {name = "Priest", r = 1.0, g = 1.0, b = 1.0},
        {name = "Rogue", r = 1.0, g = 0.96, b = 0.41},
        {name = "Shaman", r = 0.0, g = 0.44, b = 0.87},
        {name = "Warlock", r = 0.53, g = 0.53, b = 0.93},
        {name = "Warrior", r = 0.78, g = 0.61, b = 0.43},
    }

    col = 0
    for i, theme in ipairs(classThemes) do
        local xOffset = 10 + (col * 155)
        CreateThemeButton(scrollChild, theme, xOffset, y)
        col = col + 1
        if col >= 3 then
            col = 0
            y = y - 28
        end
    end
    if col ~= 0 then y = y - 28 end

    y = y - 15

    -- Faction Colors
    y = self:CreateHeader(scrollChild, y, "Fraktionsfarben")
    local factionThemes = {
        {name = "Alliance", r = 0.2, g = 0.4, b = 0.8},
        {name = "Horde", r = 0.8, g = 0.2, b = 0.2},
        {name = "Neutral", r = 0.9, g = 0.7, b = 0.0},
    }

    col = 0
    for i, theme in ipairs(factionThemes) do
        local xOffset = 10 + (col * 155)
        CreateThemeButton(scrollChild, theme, xOffset, y)
        col = col + 1
    end
    y = y - 28

    y = y - 15

    -- Expansion Themes
    y = self:CreateHeader(scrollChild, y, "Erweiterungs-Themes")
    local expansionThemes = {
        {name = "Shadowlands", r = 0.4, g = 0.5, b = 0.7},
        {name = "Dragonflight", r = 0.3, g = 0.7, b = 0.5},
        {name = "War Within", r = 0.6, g = 0.4, b = 0.2},
        {name = "Fel Green", r = 0.4, g = 0.9, b = 0.2},
        {name = "Void Purple", r = 0.5, g = 0.2, b = 0.6},
        {name = "Light Gold", r = 1.0, g = 0.85, b = 0.5},
    }

    col = 0
    for i, theme in ipairs(expansionThemes) do
        local xOffset = 10 + (col * 155)
        CreateThemeButton(scrollChild, theme, xOffset, y)
        col = col + 1
        if col >= 3 then
            col = 0
            y = y - 28
        end
    end
    if col ~= 0 then y = y - 28 end

    y = y - 20

    -- Settings section
    y = self:CreateHeader(scrollChild, y, "Skin-Optionen")

    y = self:CreateCheckbox(scrollChild, y, "Dunkler Modus", "skins", "darkMode", true, "Dunklere UI-Hintergründe nutzen", function()
        ApplyTheme()
    end)

    y = self:CreateCheckbox(scrollChild, y, "Glow-Effekte", "skins", "glowEffects", true, "Leuchteffekte auf UI-Elementen aktivieren", function()
        ApplyTheme()
    end)

    y = self:CreateCheckbox(scrollChild, y, "Sanfte Animationen", "skins", "smoothAnimations", true, "Sanfte UI-Animationen aktivieren", function()
        ApplyTheme()
    end)

    y = self:CreateCheckbox(scrollChild, y, "Blizzard-Frames skinnen", "skins", "skinBlizzard", true, "Theme auf Blizzard-Frames anwenden", function()
        if JugoUI.Skins then
            if JugoUI.db.profile.skins and JugoUI.db.profile.skins.skinBlizzard then
                JugoUI.Skins:SkinBlizzardFrames()
            end
        end
    end)

    y = self:CreateCheckbox(scrollChild, y, "Eigener Settings-Rahmen", "skins", "customFrame", false, "Eigene Textur für Hintergrund + Rahmen des Einstellungsfensters (Textures/Config/Window_BG + Window_Border) – /reload nötig", function()
        print(JugoUI.T("|cff00ff00JugoUI:|r /reload, damit der Settings-Rahmen umschaltet."))
    end)

    y = y - 10
    y = self:CreateSlider(scrollChild, y, "Schrift-Skalierung (%)", "skins", "fontScale", 50, 150, 5, 100, function()
        ApplyTheme()
    end)

    y = y - 20
    y = self:CreateHeader(scrollChild, y, "Erweiterte Optionen")

    y = self:CreateDropdown(scrollChild, y, "Rahmen-Stil", "skins", "borderStyle", {"thin", "thick", "glow", "none"}, "thin", function()
        ApplyTheme()
    end)

    y = self:CreateDropdown(scrollChild, y, "Textur-Stil", "skins", "textureStyle", {"flat", "gradient", "glossy", "matte"}, "flat", function()
        ApplyTheme()
    end)

    y = self:CreateDropdown(scrollChild, y, "Lebensbalken-Stil", "skins", "healthBarStyle", {"smooth", "segmented", "classic", "rounded"}, "smooth", function()
        ApplyTheme()
    end)

    y = self:CreateSlider(scrollChild, y, "Schatten-Intensität (%)", "skins", "shadowIntensity", 0, 100, 10, 50, function()
        ApplyTheme()
    end)

    y = self:CreateSlider(scrollChild, y, "Animations-Tempo (%)", "skins", "animationSpeed", 50, 200, 10, 100, function()
        ApplyTheme()
    end)

    y = self:CreateCheckbox(scrollChild, y, "Abgerundete Ecken", "skins", "roundedCorners", false, "Abgerundete Ecken an Frames nutzen", function()
        ApplyTheme()
    end)

    y = self:CreateCheckbox(scrollChild, y, "Button-Hover-Glow", "skins", "buttonHoverGlow", true, "Leuchten beim Überfahren von Buttons", function()
        ApplyTheme()
    end)

    y = self:CreateCheckbox(scrollChild, y, "Panel-Schatten", "skins", "panelShadows", true, "Schatten an Panels hinzufügen", function()
        ApplyTheme()
    end)

    y = y - 20
    y = self:CreateHeader(scrollChild, y, "Theme anwenden")

    y = self:CreateButton(scrollChild, y, "Theme jetzt anwenden", function()
        ApplyTheme()
    end)

    return panel
end

-- Credits Panel
function Config:CreateCreditsPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints()
    panel:Hide()

    local tr, tg, tb = GetThemeColor()

    -- Logo container with animated glow (positioned higher)
    local logoContainer = CreateFrame("Frame", nil, Config.SectionParent(panel), "BackdropTemplate")
    logoContainer:SetSize(320, 70)
    logoContainer:SetPoint("TOP", 0, -10)
    logoContainer:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    logoContainer:SetBackdropColor(0.02, 0.02, 0.04, 0.9)
    logoContainer:SetBackdropBorderColor(tr, tg, tb, 0.8)

    -- Animated border glow
    local borderGlow = CreateFrame("Frame", nil, logoContainer, "BackdropTemplate")
    borderGlow:SetPoint("TOPLEFT", -3, 3)
    borderGlow:SetPoint("BOTTOMRIGHT", 3, -3)
    borderGlow:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
    borderGlow:SetBackdropBorderColor(tr, tg, tb, 0.3)
    borderGlow:SetFrameLevel(logoContainer:GetFrameLevel() - 1)

    -- Pulse animation for glow
    local pulseAnim = borderGlow:CreateAnimationGroup()
    local pulse1 = pulseAnim:CreateAnimation("Alpha")
    pulse1:SetFromAlpha(0.2)
    pulse1:SetToAlpha(0.6)
    pulse1:SetDuration(2)
    pulse1:SetSmoothing("IN_OUT")
    pulse1:SetOrder(1)
    local pulse2 = pulseAnim:CreateAnimation("Alpha")
    pulse2:SetFromAlpha(0.6)
    pulse2:SetToAlpha(0.2)
    pulse2:SetDuration(2)
    pulse2:SetSmoothing("IN_OUT")
    pulse2:SetOrder(2)
    pulseAnim:SetLooping("REPEAT")
    pulseAnim:Play()

    -- Title with version
    local title = logoContainer:CreateFontString(nil, "OVERLAY")
    title:SetFont("Fonts\\MORPHEUS.TTF", 32, "OUTLINE")
    title:SetPoint("CENTER", 0, 8)
    title:SetText(string.format("|cff%02x%02x%02xJugo|r|cffffffffUI|r |cffb3b3bcv%s|r", tr*255, tg*255, tb*255, JugoUI.VERSION or "1.0.0"))

    -- Subtitle
    local subtitle = logoContainer:CreateFontString(nil, "OVERLAY")
    subtitle:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    subtitle:SetPoint("BOTTOM", logoContainer, "BOTTOM", 0, 8)
    subtitle:SetText("|cffb3b3bcModern • Minimal • Powerful|r")

    local yPos = -90

    -- Description
    local desc = Config.SectionParent(panel):CreateFontString(nil, "OVERLAY")
    desc:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    desc:SetPoint("TOP", 0, yPos)
    desc:SetWidth(480)
    desc:SetJustifyH("CENTER")
    desc:SetText("|cffbbbbbbA comprehensive UI overhaul designed for World of Warcraft.\nClean, minimal, and highly customizable.|r")

    yPos = yPos - 35

    -- Access info box
    local accessBox = CreateFrame("Frame", nil, Config.SectionParent(panel), "BackdropTemplate")
    accessBox:SetSize(400, 32)
    accessBox:SetPoint("TOP", 0, yPos)
    accessBox:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    accessBox:SetBackdropColor(tr * 0.15, tg * 0.15, tb * 0.15, 0.8)
    accessBox:SetBackdropBorderColor(tr, tg, tb, 0.5)

    local accessText = accessBox:CreateFontString(nil, "OVERLAY")
    accessText:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    accessText:SetPoint("CENTER")
    accessText:SetText("|cffffffffAccess:|r |cffb3b3bcPress |cffffcc00ESC|r |cffb3b3bc> |cff00cc66JugoUI|r |cffb3b3bcor click |cff00cc66Minimap|r")

    yPos = yPos - 50

    -- Key Features box
    local featuresBox = CreateFrame("Frame", nil, Config.SectionParent(panel), "BackdropTemplate")
    featuresBox:SetSize(500, 95)
    featuresBox:SetPoint("TOP", 0, yPos)
    featuresBox:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    featuresBox:SetBackdropColor(0.03, 0.03, 0.05, 0.8)
    featuresBox:SetBackdropBorderColor(0.15, 0.15, 0.2, 1)

    local featuresTitle = featuresBox:CreateFontString(nil, "OVERLAY")
    featuresTitle:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    featuresTitle:SetPoint("TOP", 0, -8)
    featuresTitle:SetText(string.format("|cff%02x%02x%02xKey Features|r", tr*255, tg*255, tb*255))

    local features = {
        {"|cff88ff88✓|r Custom Unit Frames with threat display", "|cff88ff88✓|r Stylish Nameplates with DoT tracking"},
        {"|cff88ff88✓|r PvP Trinket & Interrupt Tracker", "|cff88ff88✓|r Bag skinning with item level display"},
        {"|cff88ff88✓|r Modern Chat with URL links & copy", "|cff88ff88✓|r Quality of Life improvements"},
    }

    local fY = -25
    for _, row in ipairs(features) do
        local ft1 = featuresBox:CreateFontString(nil, "OVERLAY")
        ft1:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
        ft1:SetPoint("TOPLEFT", 20, fY)
        ft1:SetText(row[1])
        ft1:SetTextColor(0.85, 0.85, 0.85)

        local ft2 = featuresBox:CreateFontString(nil, "OVERLAY")
        ft2:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
        ft2:SetPoint("TOPLEFT", 265, fY)
        ft2:SetText(row[2])
        ft2:SetTextColor(0.85, 0.85, 0.85)

        fY = fY - 16
    end

    yPos = yPos - 110

    -- Changelog section with scroll frame
    local changelogBox = CreateFrame("Frame", nil, Config.SectionParent(panel), "BackdropTemplate")
    changelogBox:SetSize(500, 180)
    changelogBox:SetPoint("TOP", 0, yPos)
    changelogBox:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    changelogBox:SetBackdropColor(0.03, 0.03, 0.05, 0.8)
    changelogBox:SetBackdropBorderColor(0.15, 0.15, 0.2, 1)

    local changelogTitle = changelogBox:CreateFontString(nil, "OVERLAY")
    changelogTitle:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    changelogTitle:SetPoint("TOP", 0, -8)
    changelogTitle:SetText(string.format("|cff%02x%02x%02xChangelog|r", tr*255, tg*255, tb*255))

    -- Scroll frame for changelog
    local scrollFrame = CreateFrame("ScrollFrame", nil, changelogBox, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 10, -28)
    scrollFrame:SetPoint("BOTTOMRIGHT", -28, 8)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(450, 400)
    scrollFrame:SetScrollChild(scrollChild)

    -- Style the scroll bar
    local scrollBar = scrollFrame.ScrollBar
    if scrollBar then
        scrollBar:ClearAllPoints()
        scrollBar:SetPoint("TOPRIGHT", changelogBox, "TOPRIGHT", -8, -30)
        scrollBar:SetPoint("BOTTOMRIGHT", changelogBox, "BOTTOMRIGHT", -8, 10)
    end

    local changelog = {
        {"|cffffcc00v1.1.11|r - Forever", true},
        {"  |cff55ff55+|r Unterstuetzung fuer WoW Forever 1.60.1 (Classic+), eigene TOC + Client-Erkennung", false},
        {"  |cff55ff55+|r Debug-Panel zeigt erkannten Client, Build und Interface", false},
        {"", false},
        {"|cffffcc00v1.1.10|r - Aura-Container", true},
        {"  |cffff5555*|r Buffs/Debuffs oben rechts bleiben im Kampf sichtbar (Blizzard AuraContainer, 12.1)", false},
        {"", false},
        {"|cffffcc00v1.1.9|r - Button-Anmeldung", true},
        {"  |cffff5555*|r Actionbars: Buttons nicht mehr grau, GCD + Cooldowns wieder sichtbar (12.1)", false},
        {"  |cffff5555*|r Rechtsklick auf Target/Focus/Boss oeffnet wieder Blizzards Menue", false},
        {"", false},
        {"|cffffcc00v1.1.8|r - Geheime Klassen", true},
        {"  |cffff5555*|r 12.1: Klassenfarben-Fehler behoben (Unit Frames, Nameplates, Tooltip, Raid, Arena)", false},
        {"  |cffff5555*|r 12.1: Nameplate-Highlight-Fehler behoben", false},
        {"  |cffff5555*|r QoL: Haltbarkeits-Anzeige loeste Aura-Fehler in Blizzards Tracker aus", false},
        {"", false},
        {"|cffffcc00v1.1.7|r - Aura-Sperre", true},
        {"  |cffff5555*|r 12.1: Lua-Fehler \"Auras cannot be accessed when secret\" behoben (Nameplates, Unit Frames, BigDebuffs u.a.)", false},
        {"", false},
        {"|cffffcc00v1.1.6|r - Tote Regler", true},
        {"  |cffff5555*|r Minimap: Tracking/Kalender/Garnison/Post-Schalter wirken jetzt wirklich", false},
        {"  |cff55ff55+|r Minimap: Echtzeit-Uhr statt Spielzeit", false},
        {"  |cffff5555*|r Minimap-Button bleibt nach Reload versteckt", false},
        {"  |cff55ff55+|r Tooltip: Lebenswert + Realm-Anzeige neu", false},
        {"  |cffff5555*|r Tooltip: Hintergrund- und Qualitaetsrahmen-Schalter wirken jetzt", false},
        {"", false},
        {"|cffffcc00v1.1.5|r - Aufraeumen", true},
        {"  |cffffa500~|r Toter InfoBar-Code entfernt (Modul existiert nicht mehr, ersetzt durch DataBar)", false},
        {"  |cffffa500~|r Suchbegriffe (FPS/Gold/Latenz) zeigen jetzt auf das DataBar-Panel", false},
        {"", false},
        {"|cffffcc00v1.1.4|r - Patch 12.1", true},
        {"  |cffffa500~|r Retail auf Midnight 12.1.0 aktualisiert (Interface 120100)", false},
        {"  |cffffa500~|r Classic Era auf 1.15.9 (Interface 11509)", false},
        {"", false},
        {"|cffffcc00v1.1.3|r - Raid-Auren", true},
        {"  |cffff5555*|r Raid-Frames: Debuff-Filter 'nur bannbare' hatte keinen Schalter", false},
        {"  |cff55ff55+|r Buff-Regler ergänzt (alle/wichtige, Max., Größe)", false},
        {"  |cffff5555*|r Aura-Größe/Max wirken jetzt sofort statt erst nach Reload", false},
        {"", false},
        {"|cffffcc00v1.1.2|r - Empower", true},
        {"  |cff55ff55+|r Castbar: verstärkte Zauber (Evoker) mit Stufen-Markern + Farbe je Stufe", false},
        {"", false},
        {"|cffffcc00v1.1.1|r - Buff-Control", true},
        {"  |cffff5555*|r Buffs oben rechts lassen sich endlich verschieben (Icons blockierten den Drag)", false},
        {"  |cffff5555*|r Buff-Modul-Schalter wirkt jetzt (schrieb in den falschen Namespace)", false},
        {"  |cff55ff55+|r Neues Buff-Panel: Größe, pro Reihe, Dauer, Richtung, Position zurücksetzen", false},
        {"  |cff55ff55+|r Option: bei deaktivierter Anzeige auch Blizzard-Buffs ausblenden", false},
        {"", false},
        {"|cffffcc00v1.1.0|r - Bar-Taint-Fix", true},
        {"  |cffff5555*|r Actionbars: Taint-Bug behoben (ADDON_ACTION_BLOCKED beim Hovern, z.B. TBC)", false},
        {"", false},
        {"|cffffcc00v1.0.113|r - Patch 18.07", true},
        {"  |cff55ff55+|r Client-Update: TBC Anniversary 2.5.6 (Interface 20506)", false},
        {"  |cff55ff55+|r Raid-Frames: Sortierung nach Gruppe / Name / Rolle", false},
        {"  |cffffa500~|r Optimierung: toter 0.1s-Buff-Timer entfernt", false},
        {"", false},
        {"|cffffcc00v1.0.111|r - EN-Audit", true},
        {"  |cff55ff55+|r ~40 fehlende EN-Übersetzungen (Skins-Panel, Popups, Buttons)", false},
        {"  |cffff5555*|r Header-Buttons + Reset-Popups laufen jetzt durch die Übersetzung", false},
        {"", false},
        {"|cffffcc00v1.0.110|r - Bug-Sweep-3", true},
        {"  |cffff5555*|r Classic: Buff-Timer-Fallback (GetAuraDuration fehlt dort)", false},
        {"", false},
        {"|cffffcc00v1.0.109|r - Bug-Sweep-2", true},
        {"  |cffff5555*|r Execute-Glow + Spec-Icon: Secret-Boolean-Absicherung (Arena)", false},
        {"  |cffff5555*|r Buff-Timer respektieren wieder das 'Dauer anzeigen'-Setting", false},
        {"", false},
        {"|cffffcc00v1.0.108|r - Bug-Sweep", true},
        {"  |cffff5555*|r KRITISCH: Setup-Skip ließ das Addon tot zurück (Module nie geladen)", false},
        {"  |cffff5555*|r Combat-Text ganz weg wenn Player-Feedback aus - Blizzard-FCT kommt zurück", false},
        {"  |cffff5555*|r Raid-Anker nicht mehr in Unlock All, wenn Blizzard-Raidframes aktiv", false},
        {"", false},
        {"|cffffcc00v1.0.107|r - Setup-Weiß-Fix", true},
        {"  |cffff5555*|r Weißer Setup-Hintergrund behoben (Gradient-Args-Bug)", false},
        {"", false},
        {"|cffffcc00v1.0.106|r - Setup-Politur", true},
        {"  |cffff5555*|r Hässliche Scrollbalken raus, Content-Panel + kompakter", false},
        {"", false},
        {"|cffffcc00v1.0.105|r - Setup-Wizard-v4", true},
        {"  |cff55ff55+|r Setup edler + umfassend: Kategorie-Leiste, Slider, ~14 Seiten", false},
        {"  |cff55ff55+|r Deckt jetzt fast alle wichtigen Settings ab", false},
        {"", false},
        {"|cffffcc00v1.0.104|r - Setup-Wizard-v3", true},
        {"  |cff55ff55+|r Setup-Assistent komplett neu: modal (Vollbild), nicht übersehbar", false},
        {"  |cff55ff55+|r Sprache, Akzent, Flat-Stil, Module, Combat-Text, Raid, PvP, QoL", false},
        {"", false},
        {"|cffffcc00v1.0.103|r - Buff-Init-Fix", true},
        {"  |cffff5555*|r Buffs/Debuffs erscheinen jetzt sofort nach Reload (nicht erst bei neuer Aura)", false},
        {"", false},
        {"|cffffcc00v1.0.102|r - Buff-Timer-Fix", true},
        {"  |cffff5555*|r Buff/Debuff-Timer (oben rechts) jetzt secret-sicher sichtbar", false},
        {"", false},
        {"|cffffcc00v1.0.101|r - Raid-Frames+", true},
        {"  |cff55ff55+|r Heal-Absorb, Res-/Summon-/Phase-Icons (Blizzard-Standard)", false},
        {"  |cff55ff55+|r Click-Casting über Clique (Frames registriert)", false},
        {"", false},
        {"|cffffcc00v1.0.100|r - Header-Layout", true},
        {"  |cffff5555*|r Header-Buttons überlappten sich - jetzt saubere Reihe", false},
        {"  |cffffa500~|r 'Speichern' raus (war identisch mit 'Neu laden')", false},
        {"", false},
        {"|cffffcc00v1.0.99|r - Unlock-All", true},
        {"  |cff55ff55+|r Unlock All / Lock All jetzt oben im Header (immer sichtbar)", false},
        {"  |cffff5555*|r Raid-Frames lassen sich endlich per Unlock All bewegen", false},
        {"  |cff55ff55+|r Quest-Tracker zur Unlock-All-Liste ergänzt", false},
        {"", false},
        {"|cffffcc00v1.0.98|r - Default-Profil", true},
        {"  |cff55ff55+|r Empfohlene Standard-Config beim Erstinstall (Sprache: Englisch)", false},
        {"  |cffffa500~|r Bestehende Profile bleiben unangetastet; nur frische Profile", false},
        {"", false},
        {"|cffffcc00v1.0.97|r - Flat-Bars", true},
        {"  |cff55ff55+|r Flat-Stil Phase 2: Unit-Frame-Bars + Castbars flach (kein Gloss)", false},
        {"", false},
        {"|cffffcc00v1.0.96|r - Flat-Stil", true},
        {"  |cff55ff55+|r Flat-Stil-Schalter: Icon-Ränder im Actionbar-Look (Phase 1)", false},
        {"", false},
        {"|cffffcc00v1.0.95|r - WoW-Icons", true},
        {"  |cff55ff55+|r Alle Menü-Icons durch passende Blizzard-Icons ersetzt", false},
        {"", false},
        {"|cffffcc00v1.0.94|r - Frame-Größe-Fix", true},
        {"  |cffff5555*|r Unit-Frame-Größe: live-Größe war ~50px breiter als nach Reload", false},
        {"  |cff55ff55+|r Player/Target/Focus-Größe bleibt jetzt exakt erhalten", false},
        {"", false},
        {"|cffffcc00v1.0.93|r - Kampf-Reload-Fix", true},
        {"  |cffff5555*|r Reload im Kampf: Unit-Frames + Actionbars warten aufs Kampfende", false},
        {"  |cffff5555*|r Behebt TargetUnit()-Taint, dauer-sichtbare Frames, Bar-Reset", false},
        {"", false},
        {"|cffffcc00v1.0.92|r - Glow-Crash-Fix", true},
        {"  |cffff5555*|r LibCustomGlow-Crash behoben (brach das Actionbar-Setup ab)", false},
        {"  |cff55ff55+|r Bars stehen wieder wie gespeichert; Procs nutzen ButtonGlow", false},
        {"", false},
        {"|cffffcc00v1.0.91|r - Procs & Timer", true},
        {"  |cff55ff55+|r Actionbar-Procs glühen wieder (LibCustomGlow + handleOverlay)", false},
        {"  |cffff5555*|r Channel bricht nicht mehr ab beim erneuten Drücken (clickOnDown folgt CVar)", false},
        {"  |cffff5555*|r Buff/Debuff-Timer wieder sichtbar (lag unter dem Cooldown-Swipe)", false},
        {"", false},
        {"|cffffcc00v1.0.90|r - Resize-Combat-Fix", true},
        {"  |cffff5555*|r Frame-Größe im Kampf ändern blockierte (SetSize) - jetzt verschoben", false},
        {"", false},
        {"|cffffcc00v1.0.89|r - Combat-Feedback", true},
        {"  |cffff5555-|r Eigenbau-Combat-Text komplett gelöscht", false},
        {"  |cff55ff55+|r Neu: TukUI-Stil-Feedback über dem Player-Frame (eingehend)", false},
        {"", false},
        {"|cffffcc00v1.0.88|r - Aufgeräumt", true},
        {"  |cffffa500~|r Blizzard-Combat-Text aufgeräumt (kein Auto/DoT/Pet-Spam, kleiner)", false},
        {"  |cffff5555*|r CC-Doppelung weg: BigDebuffs überspringt Player, wenn LoC aktiv", false},
        {"  |cff8888ff i|r Neu: 'Mehr Details (Blizzard-FCT)'-Schalter", false},
        {"", false},
        {"|cffffcc00v1.0.87|r - Blizzard-Combat-Text", true},
        {"  |cff55ff55+|r Standard ist jetzt Blizzards natives FCT (wie ElvUI/Tukui)", false},
        {"  |cffffa500~|r Eigenbau-FCT bleibt als Schalter (Standard aus)", false},
        {"  |cffff5555*|r Arena-Auto-Marker-Taint (SetRaidTarget gesperrt) behoben", false},
        {"", false},
        {"|cffffcc00v1.0.86|r - Pfeil-Fix & Hover", true},
        {"  |cffff5555*|r Grüne Vierecke an Nameplates (Ziel-Pfeile) behoben", false},
        {"  |cff55ff55+|r Unit-Frames: dezentes Mouseover-Highlight (ElvUI-Stil)", false},
        {"", false},
        {"|cffffcc00v1.0.85|r - Aura-Source-Fix", true},
        {"  |cffff5555*|r Fehler bei 'nur eigene Auren' (Secret sourceUnit) behoben", false},
        {"", false},
        {"|cffffcc00v1.0.84|r - Spec-Icon", true},
        {"  |cff55ff55+|r Unit-Frames: Gegner-Spec-Icon (Arena) oben links", false},
        {"", false},
        {"|cffffcc00v1.0.83|r - Heil-Absorb", true},
        {"  |cff55ff55+|r Unit-Frames: Heil-Absorb (blockierte Heilung) als rotes Overlay", false},
        {"", false},
        {"|cffffcc00v1.0.82|r - Trinket-Idle-Fix", true},
        {"  |cffff5555*|r Trinket-Slot am Frame nur noch sichtbar, wenn auf Cooldown", false},
        {"", false},
        {"|cffffcc00v1.0.81|r - Tooltip-Secret-Fix", true},
        {"  |cffff5555*|r Tooltip-Fehler (Secret-Boolean bei Ziel-Zeile) behoben", false},
        {"", false},
        {"|cffffcc00v1.0.80|r - Heilung-Vorschau", true},
        {"  |cff55ff55+|r Unit-Frames: eingehende Heilung + Absorb-Schilde", false},
        {"  |cff8888ff i|r Unit-Frame-Redesign Phase 1/3 (additiv, geringes Risiko)", false},
        {"", false},
        {"|cffffcc00v1.0.79|r - Buff-Lock-Fix", true},
        {"  |cff55ff55+|r Buffs/Debuffs jetzt sauber per 'Unlock All' beweglich", false},
        {"  |cffffa500~|r Eigen-Render-Anzeige (PlayerBuffs) ist jetzt das einzige Buff-System", false},
        {"", false},
        {"|cffffcc00v1.0.78|r - Taschen-Sortierung", true},
        {"  |cff55ff55+|r Taschen: Auto-Sortieren beim Öffnen (opt-in)", false},
        {"  |cffffa500~|r Rest (Suche/Sortierung/iLvl/Müll/kombiniert) war schon da", false},
        {"", false},
        {"|cffffcc00v1.0.77|r - Ticks & Pfeile", true},
        {"  |cff55ff55+|r Castbar: Kanal-Ticks (opt-in, Mind Flay/Penance …)", false},
        {"  |cff55ff55+|r Nameplates: Ziel-Pfeile + Execute-Range-Glow", false},
        {"", false},
        {"|cffffcc00v1.0.76|r - Private Auras", true},
        {"  |cff55ff55+|r Private Auras: verdeckte Encounter-Auren (M+/Raid) sichtbar", false},
        {"  |cffffa500~|r Cooldown-Zahlen 'überall' waren schon da (CVar)", false},
        {"", false},
        {"|cffffcc00v1.0.75|r - Aura-Filter", true},
        {"  |cff55ff55+|r Aura-Filter-Listen: Block-/Whitelist nach SpellID (Unit Frames)", false},
        {"", false},
        {"|cffffcc00v1.0.74|r - Sortiert & in Reichweite", true},
        {"  |cff55ff55+|r Auren (Target/Focus/Player) sortiert: bald auslaufende zuerst", false},
        {"  |cff55ff55+|r Genaueres Range-Fading via LibRangeCheck-3.0", false},
        {"", false},
        {"|cffffcc00v1.0.73|r - Kurz-Keybinds", true},
        {"  |cffffa500~|r Keybind-Text gekürzt: Shift-F -> S-F, Maus -> M, Rad -> WU/WD", false},
        {"", false},
        {"|cffffcc00v1.0.72|r - Bar-Feinschliff", true},
        {"  |cff55ff55+|r Keybind-Text auf den Bars (via keyBoundTarget, wie ElvUI)", false},
        {"  |cff55ff55+|r Icons füllen den Button (Rand weg, gecroppt) + dunkler Look", false},
        {"", false},
        {"|cffffcc00v1.0.71|r - LAB-Bars", true},
        {"  |cff55ff55+|r Actionbars komplett auf LibActionButton-1.0 umgebaut (wie ElvUI)", false},
        {"  |cffff5555*|r Paging (Mount/Skyriding/Vehicle) jetzt nativ korrekt", false},
        {"  |cffffa500~|r Optik vorerst Blizzard-Button-Stil; Feinschliff folgt", false},
        {"", false},
        {"|cffffcc00v1.0.70|r - Kein Grün mehr", true},
        {"  |cffff5555*|r FIX: Reload im Kampf -> grüne/permanente (Boss-)Frames", false},
        {"  |cffffa500~|r Unit-Watch wird nach Kampfende nachgeholt", false},
        {"", false},
        {"|cffffcc00v1.0.69|r - Combat-Log-Bann", true},
        {"  |cffff5555*|r FIX: Gruppen-CDs lösten ADDON_ACTION_FORBIDDEN aus (Combat-Log)", false},
        {"  |cffff5555*|r Buffs oben rechts verschwanden zeitweise (Strata + Re-Pin)", false},
        {"  |cff55ff55+|r Mehr Englisch: Arena-Banner + ESC-AddOns-Panel übersetzt", false},
        {"", false},
        {"|cffffcc00v1.0.68|r - Precog-Rückkehr", true},
        {"  |cff55ff55+|r Precog-Anzeige wieder da (12.0.7 secret-sicher 'erraten')", false},
        {"  |cffffa500~|r Dauer-Step-Curve + IsSpellImportant, Alpha nie gelesen", false},
        {"", false},
        {"|cffffcc00v1.0.67|r - Wichtig-Glow", true},
        {"  |cff55ff55+|r 12.0.7: Gold-Glow auf 'wichtigen' Auren (IsSpellImportant)", false},
        {"  |cffff5555*|r Gruppen-CDs: Combat-Log-SpellID secret-sicher (kein Fehler in Arena)", false},
        {"", false},
        {"|cffffcc00v1.0.66|r - Gruppen-CDs", true},
        {"  |cff55ff55+|r Gruppen-Cooldown-Tracker auf Raidframes (MiniCC-Stil, max 10)", false},
        {"  |cffffa500~|r Wichtige Defensiv-/Immunitäts-/Utility-CDs der Mitspieler", false},
        {"", false},
        {"|cffffcc00v1.0.65|r - Festgepinnt", true},
        {"  |cffff5555*|r Buffs/Debuffs/Stance/Pet-Mover: Fenster folgt jetzt den Icons", false},
        {"  |cffff5555*|r Skyriding/Mount-Paging der ersten Bar erneut angegangen (mehr Events)", false},
        {"  |cff55ff55+|r Reichweiten-Anzeige der Actionbars an/abschaltbar", false},
        {"  |cff55ff55+|r Nameplates: 'Nur eigene DoTs' umschaltbar", false},
        {"  |cff55ff55+|r Arena: Auto-Marker + grünes Heiler-Kreuz (Freund & Feind)", false},
        {"  |cffffa500~|r Nameplates nach Reload-im-Kampf wiederhergestellt", false},
        {"", false},
        {"|cffffcc00v1.0.64|r - Kick-Klarheit", true},
        {"  |cff55ff55+|r Castbars: grün = kickbar, rot+Schild = nicht (Target/Focus/Nameplates)", false},
        {"  |cffffa500~|r Aggro-% jetzt unbegrenzt (gruppen-relativ, kein 255%-Cap)", false},
        {"  |cffff5555*|r Boss-Frames hingen leer sichtbar - jetzt nur bei echtem Boss", false},
        {"  |cffffa500~|r Raidframes: nur bannbare Debuffs, keine Buffs", false},
        {"", false},
        {"|cffffcc00v1.0.63|r - Aufgeräumt", true},
        {"  |cffff5555*|r PvP-Trinkets (eigene + Gruppe) nur noch in Arena/BG, nicht in PvE", false},
        {"  |cffff5555*|r Flug-/Skyriding-Leiste blieb nach Abmounten/Instanz hängen", false},
        {"  |cffffa500~|r Raidframes: nur dispellbare + Boss-Debuffs, wichtige Buffs (Blizzard-Stil)", false},
        {"  |cff55ff55+|r Modul-Chat-Meldungen übersetzt (EN)", false},
        {"", false},
        {"|cffffcc00v1.0.62|r - Vollenglisch", true},
        {"  |cff55ff55+|r Alle Tooltip-Beschreibungen im Settings-Fenster übersetzt", false},
        {"  |cff55ff55+|r Sektions-Texte + Kategorie-Beschreibungen übersetzt", false},
        {"", false},
        {"|cffffcc00v1.0.61|r - English ahoi", true},
        {"  |cff55ff55+|r Englische Übersetzung des Settings-Fensters (Auto je Client-Sprache)", false},
        {"  |cff55ff55+|r Sprach-Auswahl unter Allgemein (auto/de/en)", false},
        {"  |cffffa500~|r Tooltip-Beschreibungen folgen im nächsten Schritt", false},
        {"", false},
        {"|cffffcc00v1.0.60|r - Menü unten", true},
        {"  |cffffa500~|r ESC-JugoUI-Button sitzt jetzt unten am Menü (statt oben)", false},
        {"", false},
        {"|cffffcc00v1.0.59|r - Retail-Parität", true},
        {"  |cff55ff55+|r Boss-Frames (boss1-5) im JugoUI-Stil, rechts gestapelt", false},
        {"  |cff55ff55+|r Range-Anzeige auf Actionbars (außer Reichweite = rot)", false},
        {"  |cff55ff55+|r Loss-of-Control-Alert (großes CC-Icon mittig)", false},
        {"  |cff55ff55+|r Statustext-Optionen: HP/Power aktuell/max/Prozent", false},
        {"", false},
        {"|cffffcc00v1.0.58|r - Feinschliff", true},
        {"  |cffffa500~|r Aggro-% zeigt jetzt echte Werte über 100% (raw threat)", false},
        {"  |cff55ff55+|r Cooldown-Sekunden auf Actionbars (native Zahlen bei Secret-CDs)", false},
        {"  |cff55ff55+|r Option: nur eigene Debuffs/DoTs am Target/Focus zeigen", false},
        {"  |cff55ff55+|r JugoUI-Button wieder im ESC-Menü (taint-sicher)", false},
        {"", false},
        {"|cffffcc00v1.0.57|r - Threat am Ziel", true},
        {"  |cffffa500~|r Aggro-% jetzt am Target-Frame (wie Blizzard), nicht mehr am Player", false},
        {"  |cff55ff55+|r Player behält die Aggro-Warnung (Glow)", false},
        {"", false},
        {"|cffffcc00v1.0.56|r - Geisterleisten", true},
        {"  |cffff5555*|r Unsichtbare Blizzard-Bars klauten Drag&Drop (Spells verschieben)", false},
        {"  |cff55ff55+|r Original-Buttons jetzt maus-deaktiviert (alpha 0 reichte nicht)", false},
        {"", false},
        {"|cffffcc00v1.0.55|r - Blizzard-Sperre", true},
        {"  |cffff5555*|r Retail 12.0.7: Gegner-CD-Tracker (Fenster+Nameplates) deaktiviert", false},
        {"  |cffff5555*|r Retail 12.0.7: Precog-Alert deaktiviert (von Blizzard gesperrt)", false},
        {"  |cffffa500~|r Classic/MoP/TBC: alles unverändert verfügbar", false},
        {"", false},
        {"|cffffcc00v1.0.54|r - Mitternacht 12.0.7", true},
        {"  |cffffa500~|r Retail auf Patch 12.0.7 aktualisiert (Interface 120007)", false},
        {"", false},
        {"|cffffcc00v1.0.53|r - Stiller Start", true},
        {"  |cffff5555*|r ESC-Button entfernt (verursachte Taint beim Ausloggen)", false},
        {"  |cff55ff55+|r JugoUI jetzt unter ESC → Optionen → AddOns (öffnet Settings)", false},
        {"  |cffffa500~|r Keine Werbung/Spam mehr im Chat beim Login", false},
        {"", false},
        {"|cffffcc00v1.0.52|r - Standardtreu", true},
        {"  |cffffa500~|r Classic/MoP/TBC: Blizzard-Standard-Actionbars (Retail behält Custom)", false},
        {"", false},
        {"|cffffcc00v1.0.51|r - Verschiebbar", true},
        {"  |cffff5555*|r Action Bars per 'Unlock' wieder verschiebbar (Overlay über Buttons)", false},
        {"  |cffffa500~|r Tipp: Reihen auseinanderziehen, damit Drag den richtigen Slot trifft", false},
        {"", false},
        {"|cffffcc00v1.0.50|r - Slot-Treffer", true},
        {"  |cffff5555*|r Custom-Bar Drag/Klick mappte auf MoP/Classic falschen Slot ('action'-Attribut)", false},
        {"  |cffffa500~|r Bars mit eigenen Z-Ebenen (Drop trifft den richtigen Button)", false},
        {"", false},
        {"|cffffcc00v1.0.49|r - Eigenbau", true},
        {"  |cffffa500~|r Custom Action Bars wieder auf allen Versionen aktiv", false},
        {"  |cffff5555*|r Petbar/Stancebar auf MoP nicht mehr mitversteckt", false},
        {"", false},
        {"|cffffcc00v1.0.48|r - Standfest", true},
        {"  |cffffa500~|r Classic/MoP: Blizzard-Standardbars (Custom-Bars mappten falsch)", false},
        {"  |cffffa500~|r PvP-Events (Arena CD/CC) flavor-sicher registriert", false},
        {"", false},
        {"|cffffcc00v1.0.47|r - Dreigleisig", true},
        {"  |cff88ff88+|r Flavor-genaue Modul-Listen: Vanilla (kein Arena), TBC (PvP), MoP (PvP+PvE)", false},
        {"  |cff88ff88+|r HAS_ARENA-Flag; Settings zeigen PvP/PvE nur wo sinnvoll", false},
        {"", false},
        {"|cffffcc00v1.0.46|r - Zweigleisig", true},
        {"  |cff88ff88+|r Classic/MoP: eigene reduzierte Modul-Liste (kein PvE/M+)", false},
        {"  |cff88ff88+|r Settings blenden retail-only Kategorien auf Classic aus", false},
        {"  |cffff5555*|r SpellDiminishUI-Ladefehler ('Wrong game type') behoben", false},
        {"", false},
        {"|cffffcc00v1.0.45|r - Heimisch", true},
        {"  |cffffa500~|r Game-Menu-Button jetzt unter 'Return to Game' (alle Versionen)", false},
        {"  |cffffa500~|r Classic/MoP: Rechtsklick = volles Unit-Menü (Focus etc.)", false},
        {"  |cff88ff88+|r Custom Action Bars wieder auf Classic aktiv (ohne Bar-Taint)", false},
        {"", false},
        {"|cffffcc00v1.0.44|r - Pandaria-Brücke", true},
        {"  |cffff5555*|r MoP/Classic: unbekannte Events brechen Init nicht mehr ab (grüne Frames)", false},
        {"  |cffff5555*|r Custom Action Bars auf Classic aus (SetShownBase-Taint behoben)", false},
        {"", false},
        {"|cffffcc00v1.0.43|r - Brückenschlag", true},
        {"  |cff88ff88+|r Cross-Compat-Fundament: Flavor-Erkennung + TOCs (Classic/TBC/MoP)", false},
        {"  |cff88ff88+|r Compat-Shim polyfillt fehlende APIs (Auras/Spell) auf Classic", false},
        {"  |cffffa500~|r Voller Port ist iterativ – Fehler pro Client melden", false},
        {"", false},
        {"|cffffcc00v1.0.42|r - Aggro-Alarm", true},
        {"  |cff88ff88+|r Threat-Balken an Target/Focus (farbcodiert)", false},
        {"  |cff88ff88+|r Aggro-Warnung (Glow) am Player-Frame für Nicht-Tanks", false},
        {"  |cffffa500~|r Nameplate-Aggro-Färbung war bereits vorhanden (Bedrohungsfarben)", false},
        {"", false},
        {"|cffffcc00v1.0.41|r - Fokustreu", true},
        {"  |cffff5555*|r Rechtsklick = Fokus (sicher) statt taintendem Menü (FocusUnit-Fehler)", false},
        {"  |cffffa500~|r Unit-Menü jetzt per Shift+Rechtsklick", false},
        {"", false},
        {"|cffffcc00v1.0.40|r - Sparsam", true},
        {"  |cffffa500~|r Raidframes-CPU: Aura-Rescan nur noch bei echten Aura-Events", false},
        {"  |cffffa500~|r 0.5s-Range-Ticker macht nur noch Range (kein Voll-Refresh)", false},
        {"", false},
        {"|cffffcc00v1.0.39|r - Reduziert", true},
        {"  |cffffa500~|r Auto-PvP-Profil entfernt: UI ändert sich in Arena/BG nicht mehr von allein", false},
        {"", false},
        {"|cffffcc00v1.0.38|r - Aufgeräumt", true},
        {"  |cffff5555*|r EP-Leiste überlappte Action Bars -> Default an den oberen Rand", false},
        {"  |cffff5555*|r Maxlevel: sinnlose '0/100M'-EP-Anzeige wird ausgeblendet", false},
        {"", false},
        {"|cffffcc00v1.0.37|r - Geheimsicher", true},
        {"  |cffff5555*|r Fix: Combat-Text crashte massiv in Arena (Secret-GUID-Vergleich)", false},
        {"", false},
        {"|cffffcc00v1.0.36|r - Kampfbereit", true},
        {"  |cff88ff88+|r Auto-PvP-Profil: PvP-Optionen bei Arena/BG automatisch an", false},
        {"  |cffffa500~|r Setzt beim Verlassen exakt auf den vorherigen Stand zurück", false},
        {"", false},
        {"|cffffcc00v1.0.35|r - Arenaschliff", true},
        {"  |cffffa500~|r PvP-Performance: Nameplate-Castbar-Suppression entschlackt", false},
        {"  |cffffa500~|r Leichter 0.5s-Pass statt teurem Voll-Sweep pro Plate (BG-CPU)", false},
        {"", false},
        {"|cffffcc00v1.0.34|r - Rahmenwerk", true},
        {"  |cff88ff88+|r Eigener Settings-Hintergrund + Rahmen via Custom-Textur", false},
        {"  |cff88ff88+|r Slots Config/Window_BG + Window_Border, Schalter in Skins", false},
        {"", false},
        {"|cffffcc00v1.0.33|r - Schmiede", true},
        {"  |cff88ff88+|r Skin-System: Frames aus austauschbaren Kunst-Slots (Core/Skin.lua)", false},
        {"  |cffffa500~|r Castbar/Unit Frames/Class Resources nutzen das Skin-System", false},
        {"  |cff88ff88+|r Vorbereitung für gemalte Custom-Texturen (Wayfarer-Stil)", false},
        {"", false},
        {"|cffffcc00v1.0.32|r - Taktiker", true},
        {"  |cff88ff88+|r M+ Dashboard: Affix-Tooltips + Dungeon-Wertung", false},
        {"  |cff88ff88+|r Raid-CDs: Battle-Rez + Bloodlust-Status", false},
        {"  |cff88ff88+|r Kampf-/Encounter-Timer", false},
        {"  |cffffa500~|r PvE-Design auf Signature-Look (Schatten/Glanz/Akzent)", false},
        {"", false},
        {"|cffffcc00v1.0.31|r - Schlüsselstein", true},
        {"  |cff88ff88+|r PvE-Modul gefüllt: M+ Dashboard (Keystone/Affixe/Timer/Trash%/Tode)", false},
        {"  |cff88ff88+|r Pull-Timer (/pull), Raid-Werkzeuge + Welt-Marker", false},
        {"  |cff88ff88+|r Große-Truhe-Vorschau (/jugovault) + Battle-Rez-Anzeige", false},
        {"", false},
        {"|cffffcc00v1.0.30|r - Fokusziel", true},
        {"  |cff88ff88+|r Focus-Target-of-Target-Frame (wen greift dein Fokus an?)", false},
        {"  |cff88ff88+|r ToT von Target & Focus einzeln schaltbar (Unit Frames > PvP)", false},
        {"", false},
        {"|cffffcc00v1.0.29|r - Klartext", true},
        {"  |cffffa500~|r Komplettes Einstellungs-Menü auf Deutsch übersetzt", false},
        {"  |cffffa500~|r Einheitliche Abschnitte, lose Hinweise als saubere Beschreibungen", false},
        {"  |cffffa500~|r Castbar/Buffs/Tooltip/Nameplates/FCT/InfoBar/QoL/PvP/Skins überarbeitet", false},
        {"", false},
        {"|cffffcc00v1.0.28|r - Combat Fade", true},
        {"  |cff88ff88+|r Combat Fade: Bars/Taschen/Mikromenü out of combat ausblenden", false},
        {"  |cff88ff88+|r Treffer-Blitz ausblenden + Fehlertext-Filter", false},
        {"  |cffffa500~|r Eigene Cooldown-Zahlen auf den Action Bars (kein Taint)", false},
        {"", false},
        {"|cffffcc00v1.0.27|r - FCT Icons Safe", true},
        {"  |cffffa500~|r Combat Log entfernt (brach Action Bars) -> Action Bars heil", false},
        {"  |cff88ff88+|r Spell-Icons neben Combat-Text via letztem Cast (kein Taint)", false},
        {"", false},
        {"|cffffcc00v1.0.26|r - Spell Icons", true},
        {"  |cff88ff88+|r Combat-Text mit Spell-Icons + DoT-Erkennung (Combat Log)", false},
        {"  |cffffa500~|r Cooldown-Zahlen ohne Taint (Blizzard-CVar statt Hook)", false},
        {"  |cffffa500~|r UNIT_COMBAT als automatischer Fallback", false},
        {"", false},
        {"|cffffcc00v1.0.25|r - Combat Text Fixed", true},
        {"  |cffffa500~|r Combat-Text nutzt UNIT_COMBAT (retail-sicher, kein Taint)", false},
        {"  |cffffa500~|r ADDON_ACTION_FORBIDDEN-Spam komplett weg", false},
        {"  |cff88ff88+|r Verfehlt/Ausweichen/Pariert/Immun/Absorbiert-Anzeige", false},
        {"", false},
        {"|cffffcc00v1.0.24|r - Scrolling Text", true},
        {"  |cffffa500~|r Eigener scrollender Combat-Text (statt Blizzard)", false},
        {"  |cff88ff88+|r Kampflog reaktiviert, secret-safe; Blizzard-FCT aus", false},
        {"", false},
        {"|cffffcc00v1.0.23|r - Elite Plates", true},
        {"  |cff88ff88+|r HD-Glanz-Textur für Nameplate-Balken", false},
        {"  |cff88ff88+|r Neue Elite/Rare/Boss-Marker: groß, mit Glow, Boss pulsiert", false},
        {"", false},
        {"|cffffcc00v1.0.22|r - HD Frames", true},
        {"  |cffffa500~|r Action-Bar-Klick-Bug behoben (kein Nachbar-Spell mehr)", false},
        {"  |cff88ff88+|r Neue HD-Glanz-Texturen für Unitframe-Balken", false},
        {"", false},
        {"|cffffcc00v1.0.21|r - Clarity", true},
        {"  |cffffa500~|r Cursor-Marker: scharfe HD-Ringtextur statt Glow", false},
        {"  |cffffa500~|r Combat-Text scharf (kein Upscaling mehr)", false},
        {"  |cff88ff88+|r Kyrillische Namen lesbar (ARIALN-Font)", false},
        {"", false},
        {"|cffffcc00v1.0.20|r - Precision", true},
        {"  |cffffa500~|r Action-Bar-Klickflächen: keine Totzonen mehr", false},
        {"  |cffffa500~|r Combat-Text-Fix (Blizzard-FCT erzwungen)", false},
        {"  |cff88ff88+|r Cursor-Markierung (Ring um die Maus)", false},
        {"", false},
        {"|cffffcc00v1.0.19|r - Refinement", true},
        {"  |cff88ff88+|r Buff-Reminder: fehlende Buffs/Imbues (PvP)", false},
        {"  |cff88ff88+|r Proc-Glow auf den eigenen Action Bars", false},
        {"  |cffffa500~|r Doppelte Tracker entfernt (CC/Kick → BigDebuffs/EnemyCD)", false},
        {"", false},
        {"|cffffcc00v1.0.18|r - Toolkit", true},
        {"  |cff88ff88+|r Cooldown-Zahlen auf allen Cooldowns", false},
        {"  |cff88ff88+|r Daten-Leiste: Gold, Haltbarkeit, FPS, Latenz, Taschen …", false},
        {"  |cff88ff88+|r Event-Tracker: Weltevent-Countdowns (Feast, Time Rift …)", false},
        {"  |cff88ff88+|r Quest-Tracker im JugoUI-Stil + Combat-Fade", false},
        {"", false},
        {"|cffffcc00v1.0.17|r - Arena Suite", true},
        {"  |cff88ff88+|r Eigene Arena-Frames: Spec, Trinket, Racial, Dispel-CD", false},
        {"  |cff88ff88+|r Natives DR-Tray, Castbar, Absorbs, Target-of-Target", false},
        {"  |cff88ff88+|r Settings: Klapp-Sektionen, Farbbuttons, neue Icons", false},
        {"  |cff88ff88+|r CC-Overlays auf Unit-/Raidframes, Interrupt-Glow", false},
        {"  |cffffa500~|r Grosse CPU-Optimierung (Nameplates, Timer, Bars)", false},
        {"", false},
        {"|cffffcc00v1.0.16|r - High-Quality Textures", true},
        {"  |cff88ff88+|r 36 new custom TGA textures (~6.78MB)", false},
        {"  |cff88ff88+|r AFK Panel, Cast Bar, Nameplates, XP Bar textures", false},
        {"  |cff88ff88+|r Action Bars, Tooltip, Config panel textures", false},
        {"  |cff88ff88+|r Blizzard-like design aesthetic", false},
        {"", false},
        {"|cffffcc00v1.0.15|r - Class Resource Textures", true},
        {"  |cff88ff88+|r Custom 128x128 textures for all class resources", false},
        {"  |cff88ff88+|r Combo Points, Holy Power, Soul Shards, Chi", false},
        {"  |cff88ff88+|r Arcane Charges, Essence, Runes", false},
        {"", false},
        {"|cffffcc00v1.0.14|r - One Bag Feature", true},
        {"  |cff88ff88+|r Combined bags option like Blizzard UI", false},
        {"  |cff88ff88+|r Toggle in Settings > Bags > Layout", false},
        {"", false},
        {"|cffffcc00v1.0.13|r - Class Resources Overhaul", true},
        {"  |cff88ff88+|r Paladin Holy Power, Monk Chi/Stagger", false},
        {"  |cff88ff88+|r Mage Arcane Charges, Evoker Essence", false},
        {"  |cff88ff88+|r Alternate Mana Bar for hybrid specs", false},
        {"", false},
        {"|cffffcc00v1.0.12|r - Whisper & Search Fixes", true},
        {"  |cff88ff88+|r Outgoing whispers now displayed", false},
        {"  |cffffa500~|r Chat search shows all matching messages", false},
        {"", false},
        {"|cffffcc00v1.0.11|r - Chat Slider & World Markers", true},
        {"  |cff88ff88+|r Chat Slider completely rewritten", false},
        {"  |cff88ff88+|r Dynamic title, one window at a time", false},
        {"  |cffffa500~|r Fixed World Marker taint errors", false},
        {"", false},
        {"|cffffcc00v1.0.10|r - Ready Check & Role Icons", true},
        {"  |cff88ff88+|r Ready Check icons on raid frames", false},
        {"  |cff88ff88+|r Role Check dialog icons", false},
        {"  |cffffa500~|r Fixed Raid Marker taint errors", false},
        {"", false},
        {"|cffffcc00v1.0.3|r - Role Presets & InfoBar Overhaul", true},
        {"  |cff88ff88+|r Role Presets: Save/Load layouts for Tank, Healer, DPS", false},
        {"  |cff88ff88+|r Unlock All / Lock All buttons for easy UI customization", false},
        {"  |cff88ff88+|r InfoBar: Hover-to-switch between open dropdowns", false},
        {"  |cff88ff88+|r InfoBar: Lock/Unlock button for repositioning", false},
        {"  |cff88ff88+|r InfoBar: Live data updates while dropdown is open", false},
        {"  |cff88ff88+|r InfoBar: Click outside to close dropdown menus", false},
        {"  |cff88ff88+|r Custom icons for all Settings categories", false},
        {"  |cff88ff88+|r New icons: CastBar, Combat Text, XP Bar, PvP, PvE, Credits", false},
        {"  |cffffa500~|r Fixed dropdown content overlap (old text visible)", false},
        {"  |cffffa500~|r Fixed missing click handlers for InfoBar sections", false},
        {"  |cffffa500~|r Improved Chat module design and functionality", false},
        {"", false},
        {"|cffffcc00v1.0.2|r - UI Polish & Clean Design", true},
        {"  |cff88ff88+|r Removed all hard borders from UI elements", false},
        {"  |cff88ff88+|r Clean minimal design for UnitFrames", false},
        {"  |cff88ff88+|r Clean minimal design for Nameplates", false},
        {"  |cff88ff88+|r Clean minimal design for Settings panel", false},
        {"  |cff88ff88+|r Clean minimal design for Chat frames", false},
        {"  |cff88ff88+|r Redesigned AFK panel with modern look", false},
        {"  |cffff8888-|r Removed shadow/glow effects (cleaner look)", false},
        {"  |cffffa500~|r Fixed ActionBars bright line at top of buttons", false},
        {"", false},
        {"|cffffcc00v1.0.1|r - Bags & Fixes", true},
        {"  |cff88ff88+|r Bags: Improved item level display system", false},
        {"  |cff88ff88+|r Bags: Quality border colors for items", false},
        {"  |cff88ff88+|r Bags: Junk icon indicator on poor items", false},
        {"  |cff88ff88+|r Bags: Scale and transparency options", false},
        {"  |cffff8888-|r Removed empty Media placeholder folder", false},
        {"  |cffff8888-|r Removed CC Tracker chat spam on login", false},
        {"  |cffffa500~|r Fixed startup messages visibility", false},
        {"  |cffffa500~|r Simplified bag config options", false},
        {"", false},
        {"|cffffcc00v1.0.0|r - Initial Release", true},
        {"  |cff88ff88+|r Complete UI overhaul with modern design", false},
        {"  |cff88ff88+|r Custom Unit Frames with threat percentage", false},
        {"  |cff88ff88+|r Stylish Nameplates with DoT and CC tracking", false},
        {"  |cff88ff88+|r PvP module with trinket tracker", false},
        {"  |cff88ff88+|r Bag skinning with item level and junk display", false},
        {"  |cff88ff88+|r Modern Chat with copy button & URL links", false},
        {"  |cff88ff88+|r Enhanced Tooltip with item level display", false},
        {"  |cff88ff88+|r Quality of Life features (auto repair, fast loot)", false},
        {"  |cff88ff88+|r Profile system with character copy", false},
    }

    local clY = 0
    for _, entry in ipairs(changelog) do
        if entry[1] ~= "" then
            local text = Config.SectionParent(scrollChild):CreateFontString(nil, "OVERLAY")
            text:SetFont("Fonts\\FRIZQT__.TTF", entry[2] and 10 or 9, entry[2] and "OUTLINE" or "")
            text:SetPoint("TOPLEFT", 5, clY)
            text:SetWidth(430)
            text:SetJustifyH("LEFT")
            text:SetText(entry[1])
            text:SetTextColor(0.8, 0.8, 0.8)
        end
        clY = clY - (entry[2] and 16 or 13)
    end

    yPos = yPos - 195

    -- Credits section (compact)
    local creditsBox = CreateFrame("Frame", nil, Config.SectionParent(panel), "BackdropTemplate")
    creditsBox:SetSize(500, 90)
    creditsBox:SetPoint("TOP", 0, yPos)
    creditsBox:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    creditsBox:SetBackdropColor(0.03, 0.03, 0.05, 0.8)
    creditsBox:SetBackdropBorderColor(0.15, 0.15, 0.2, 1)

    local creditsTitle = creditsBox:CreateFontString(nil, "OVERLAY")
    creditsTitle:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    creditsTitle:SetPoint("TOP", 0, -8)
    creditsTitle:SetText(string.format("|cff%02x%02x%02xCredits & Connect|r", tr*255, tg*255, tb*255))

    local authorText = creditsBox:CreateFontString(nil, "OVERLAY")
    authorText:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    authorText:SetPoint("TOP", 0, -28)
    authorText:SetText("|cffffcc00Created by:|r |cffffffffJugoBetrugoTV|r (aka |cffaa88ffNovi|r)")

    -- Social links row (clickable buttons)
    local function CreateLinkButton(parent, x, y, icon_color, text, url, text_color)
        local btn = CreateFrame("Button", nil, parent)
        btn:SetSize(130, 20)
        btn:SetPoint("TOPLEFT", x, y)

        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(12, 12)
        icon:SetPoint("LEFT", 0, 0)
        icon:SetTexture("Interface\\Buttons\\WHITE8X8")
        icon:SetVertexColor(unpack(icon_color))

        local txt = btn:CreateFontString(nil, "OVERLAY")
        txt:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
        txt:SetPoint("LEFT", icon, "RIGHT", 5, 0)
        txt:SetText(text_color .. text .. "|r")
        btn.text = txt

        btn:SetScript("OnEnter", function(self)
            self.text:SetText("|cffffffffClick to copy!|r")
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(url, 1, 1, 1)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(self)
            self.text:SetText(text_color .. text .. "|r")
            GameTooltip:Hide()
        end)
        btn:SetScript("OnClick", function()
            -- Copy URL to chat editbox
            if ChatFrame1EditBox then
                ChatFrame1EditBox:Show()
                ChatFrame1EditBox:SetText(url)
                ChatFrame1EditBox:HighlightText()
                ChatFrame1EditBox:SetFocus()
            end
            print("|cff00ff00JugoUI:|r Link copied to chat: " .. url)
        end)

        return btn
    end

    CreateLinkButton(creditsBox, 60, -48, {0.57, 0.27, 1, 1}, "Twitch.tv/Novi_Live", "https://twitch.tv/Novi_Live", "|cff9146ff")
    CreateLinkButton(creditsBox, 200, -48, {0.35, 0.4, 0.95, 1}, "Discord.gg/rv2BsbE", "https://discord.gg/rv2BsbE", "|cff5865f2")

    -- Libraries text
    local libsText = creditsBox:CreateFontString(nil, "OVERLAY")
    libsText:SetFont("Fonts\\FRIZQT__.TTF", 8, "")
    libsText:SetPoint("BOTTOM", 0, 8)
    libsText:SetText("|cff555555Libraries: Ace3, LibSharedMedia, LibDBIcon|r")

    yPos = yPos - 100

    -- Thank you footer
    local thanksFooter = CreateFrame("Frame", nil, Config.SectionParent(panel), "BackdropTemplate")
    thanksFooter:SetSize(280, 32)
    thanksFooter:SetPoint("TOP", 0, yPos)
    thanksFooter:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    thanksFooter:SetBackdropColor(tr * 0.2, tg * 0.2, tb * 0.2, 0.9)
    thanksFooter:SetBackdropBorderColor(tr, tg, tb, 0.6)

    local thanksMsg = thanksFooter:CreateFontString(nil, "OVERLAY")
    thanksMsg:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
    thanksMsg:SetPoint("CENTER")
    thanksMsg:SetText(string.format("|cff%02x%02x%02xThank you for using JugoUI!|r |cffff6699<3|r", tr*255, tg*255, tb*255))

    return panel
end

-- Initialize
function Config:Initialize()
    C_Timer.After(0.1, function()
        self:CreateFrame()
    end)
    self.initialized = true
end

-- Toggle with animation
function Config:Toggle()
    if not self.frame then
        self:CreateFrame()
    end
    if not self.frame then
        print("|cffff0000JugoUI:|r Config error!")
        return
    end

    if self.frame:IsShown() then
        self:Close()
    else
        self:Open()
    end
end

-- Open with fade-in animation
function Config:Open()
    if not self.frame then self:CreateFrame() end

    -- Setup fade in
    self.frame:SetAlpha(0)
    self.frame:Show()

    -- Fit the scroll range to the visible panel (rects only exist once shown)
    local current = self.currentCategory and self.contentPanels and self.contentPanels[self.currentCategory]
    if current then self:FitScrollToPanel(current) end

    -- Create fade animation
    if not self.fadeInAnim then
        self.fadeInAnim = self.frame:CreateAnimationGroup()
        local fadeIn = self.fadeInAnim:CreateAnimation("Alpha")
        fadeIn:SetFromAlpha(0)
        fadeIn:SetToAlpha(1)
        fadeIn:SetDuration(0.2)
        fadeIn:SetSmoothing("OUT")
        self.fadeInAnim:SetScript("OnFinished", function()
            Config.frame:SetAlpha(1)
        end)
    end

    self.fadeInAnim:Play()
end

-- Close with fade-out animation
function Config:Close()
    if not self.frame or not self.frame:IsShown() then return end

    -- Create fade animation if needed
    if not self.fadeOutAnim then
        self.fadeOutAnim = self.frame:CreateAnimationGroup()
        local fadeOut = self.fadeOutAnim:CreateAnimation("Alpha")
        fadeOut:SetFromAlpha(1)
        fadeOut:SetToAlpha(0)
        fadeOut:SetDuration(0.15)
        fadeOut:SetSmoothing("IN")
        self.fadeOutAnim:SetScript("OnFinished", function()
            Config.frame:Hide()
            Config.frame:SetAlpha(1)
        end)
    end

    self.fadeOutAnim:Play()
end

-- Create Game Menu button (ESC menu)
-- Register JugoUI under ESC > Options > AddOns as a redirect to our settings.
-- We deliberately do NOT touch the secure GameMenuFrame anymore (any child,
-- hook, anchor or skin on it taints its callbacks -> ADDON_ACTION_FORBIDDEN on
-- logout). The official Settings/InterfaceOptions API is taint-safe.
function Config:CreateGameMenuButton()
    if self.optionsCategoryDone then return end
    self.optionsCategoryDone = true

    local panel = CreateFrame("Frame", "JugoUIOptionsPanel", UIParent)
    panel.name = "JugoUI"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("JugoUI")

    local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    desc:SetWidth(480)
    desc:SetJustifyH("LEFT")
    desc:SetText(JugoUI.T("Das vollständige JugoUI-Einstellungsfenster öffnen."))

    local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btn:SetSize(240, 28)
    btn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -16)
    btn:SetText(JugoUI.T("|cff00ff00JugoUI-Einstellungen öffnen|r"))
    btn:SetScript("OnClick", function()
        -- Close the options window first, then open ours.
        if _G.SettingsPanel and _G.SettingsPanel:IsShown() then
            if HideUIPanel then HideUIPanel(_G.SettingsPanel) else _G.SettingsPanel:Hide() end
        elseif _G.InterfaceOptionsFrame and _G.InterfaceOptionsFrame:IsShown() then
            if HideUIPanel then HideUIPanel(_G.InterfaceOptionsFrame) else _G.InterfaceOptionsFrame:Hide() end
        end
        Config:Toggle()
    end)
    panel.openBtn = btn

    local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -12)
    hint:SetText(JugoUI.T("Alternativ: /jugo"))

    -- Modern Settings API first, legacy InterfaceOptions as fallback.
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, "JugoUI")
        if ok and cat then
            pcall(Settings.RegisterAddOnCategory, cat)
            self.optionsCategory = cat
        end
    elseif InterfaceOptions_AddCategory then
        pcall(InterfaceOptions_AddCategory, panel)
    end

    self:CreateEscButton()
end

-- A JugoUI button that is visible WHILE the ESC game menu is open.
-- TAINT-SAFE design (this is why the old button was removed):
--   * The button lives on UIParent. It is NEVER parented or anchored to the
--     secure GameMenuFrame -- doing so tainted the menu's callback() (logout
--     ADDON_ACTION_FORBIDDEN).
--   * Visibility is driven by a poller that only READS GameMenuFrame:IsShown().
--     Reads never taint.
--   * The click opens ONLY our own config. It does NOT call Hide/HideUIPanel on
--     GameMenuFrame -- that call (from addon context) is exactly what tainted the
--     menu before. The config window is raised above the menu instead.
function Config:CreateEscButton()
    if self.escButton then return end

    local eb = CreateFrame("Button", "JugoUIEscButton", UIParent, "UIPanelButtonTemplate")
    eb:SetSize(150, 22)
    eb:SetFrameStrata("FULLSCREEN_DIALOG")
    eb:SetText("|cff00ff00JugoUI|r")
    -- Fallback position (used until we can read the menu's geometry).
    eb:SetPoint("CENTER", UIParent, "CENTER", 0, -270)
    eb:Hide()
    eb:SetScript("OnClick", function()
        Config:Toggle()
        if Config.frame and Config.frame:IsShown() then
            Config.frame:SetFrameStrata("FULLSCREEN_DIALOG")  -- above the ESC menu
            Config.frame:Raise()
        end
    end)
    self.escButton = eb

    -- Place the button just BELOW the game menu (under the other addons' buttons
    -- like EpicDM). We only READ GameMenuFrame's geometry (GetBottom/GetCenter --
    -- reads never taint) and anchor our UIParent button to those coordinates; we
    -- never SetPoint relative TO the secure menu (that would taint it).
    local function Reposition()
        local gm = _G.GameMenuFrame
        if not gm then return end
        local b, cx = gm:GetBottom(), gm:GetCenter()
        if not (b and cx) then return end
        local rel = (gm:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
        eb:ClearAllPoints()
        eb:SetPoint("TOP", UIParent, "BOTTOMLEFT", cx * rel, b * rel - 4)
    end

    local watcher = CreateFrame("Frame")
    local acc = 0
    watcher:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.15 then return end
        acc = 0
        local shown = _G.GameMenuFrame and _G.GameMenuFrame:IsShown()  -- read only
        if shown then
            Reposition()
            if not eb:IsShown() then eb:Show() end
        elseif eb:IsShown() then
            eb:Hide()
        end
    end)
    self.escWatcher = watcher
end

-- No longer used (kept so old call sites don't error).
function Config:PositionGameMenuButton() end

-- Search keywords for each category (includes setting names and aliases)
local SEARCH_KEYWORDS = {
    general = {"general", "settings", "allgemein", "einstellungen", "options", "optionen", "enable", "disable"},
    unitframes = {"unitframes", "unit frames", "player", "target", "focus", "health", "mana", "power", "portrait", "spieler", "ziel", "leben", "hp"},
    castbar = {"castbar", "cast bar", "casting", "spell", "zauber", "wirken", "timer"},
    actionbars = {"actionbars", "action bars", "buttons", "hotkeys", "keybinds", "aktionsleisten", "tasten"},
    buffs = {"buffs", "debuffs", "auras", "effects", "stärkungszauber", "schwächungszauber"},
    bags = {"bags", "inventory", "items", "backpack", "taschen", "inventar", "gegenstände"},
    chat = {"chat", "messages", "whisper", "guild", "nachrichten", "flüstern", "gilde"},
    minimap = {"minimap", "map", "compass", "minikarte", "karte", "kompass"},
    tooltip = {"tooltip", "hover", "info", "tooltips"},
    nameplates = {"nameplates", "name plates", "enemy", "healthbar", "namensschilder", "gegner"},
    fct = {"fct", "combat text", "damage", "healing", "floating", "schaden", "heilung", "kampftext"},
    xpbar = {"xpbar", "xp bar", "experience", "reputation", "level", "erfahrung", "ruf"},
    skins = {"skins", "theme", "color", "appearance", "farbe", "aussehen", "thema", "design"},
    qol = {"qol", "quality of life", "auto", "accept", "invite", "resurrect", "camera", "errors", "automatisch", "einladung",
           "databar", "data bar", "datenleiste", "infobar", "info bar", "fps", "latency", "memory", "gold", "durability", "informationsleiste"},
    pvp = {"pvp", "arena", "battleground", "interrupt", "trinket", "schlachtfeld"},
    pve = {"pve", "dungeon", "raid", "boss", "instance", "instanz"},
    profiles = {"profiles", "profile", "save", "load", "export", "import", "speichern", "laden"},
    credits = {"credits", "about", "author", "info", "über"},
}

-- Perform search across categories and settings
function Config:PerformSearch(query)
    if not query or query == "" then return end

    local matches = {}
    local tr, tg, tb = GetThemeColor()

    -- Search through categories
    for _, cat in ipairs(CATEGORIES) do
        local catName = cat.name:lower()
        local catId = cat.id:lower()
        local isMatch = false

        -- Check category name
        if catName:find(query, 1, true) or catId:find(query, 1, true) then
            isMatch = true
        end

        -- Check keywords
        if not isMatch and SEARCH_KEYWORDS[cat.id] then
            for _, keyword in ipairs(SEARCH_KEYWORDS[cat.id]) do
                if keyword:find(query, 1, true) then
                    isMatch = true
                    break
                end
            end
        end

        if isMatch then
            table.insert(matches, cat)
        end
    end

    -- Update category button highlighting
    if self.categoryButtons then
        for id, btn in pairs(self.categoryButtons) do
            local isMatch = false
            for _, match in ipairs(matches) do
                if match.id == id then
                    isMatch = true
                    break
                end
            end

            -- Matches light up via the hover background; the left accent
            -- notch (highlight) stays owned by AnimateButtonSelect.
            if isMatch then
                btn:SetAlpha(1)
                btn.searchMatch = true
                if btn.bg then btn.bg:SetAlpha(1) end
            else
                btn:SetAlpha(0.3)
                btn.searchMatch = false
                if btn.bg then btn.bg:SetAlpha(0) end
            end
        end
    end

    -- If only one match, optionally switch to that category
    if #matches == 1 then
        -- Auto-switch to single match after a short delay
        C_Timer.After(0.5, function()
            if self.searchBox and self.searchBox:GetText():lower() == query then
                self:SelectCategory(matches[1].id)
            end
        end)
    end

    return matches
end

-- Initialize Game Menu button on load
local gameMenuInitFrame = CreateFrame("Frame")
gameMenuInitFrame:RegisterEvent("PLAYER_LOGIN")
gameMenuInitFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        Config:CreateGameMenuButton()
    end)
end)
