-- JugoUI Config -- core
--
-- The settings window is built from three layers:
--   Config.lua   (this file)  categories, settings access, panel registry,
--                             search index, open / close, ESC-menu entry points
--   Kit.lua                   the layout engine: panels made of collapsible sections
--                             with toggles, sliders, pickers, buttons ...
--   Window.lua                the window: header, navigation, search box, footer
--   Actions.lua               unlock / lock all, role presets, export / import
--   Panels*.lua, Credits.lua  one builder per category
--
-- A panel is a function(P) that describes its sections with P:Header / P:Toggle /
-- P:Slider ... -- no coordinates anywhere. Panels are built the first time they
-- are opened (or when a search needs them), not all at login.

local ADDON_NAME, JugoUI = ...

local Config = {}
JugoUI.Config = Config

Config.currentCategory = "general"
Config.builders = {}     -- id -> function(P)
Config.panels = {}       -- id -> built panel (see Kit.lua)
Config.index = {}        -- search entries of the built panels
Config.themed = {}       -- repaint functions: run when the theme colour changes

local function T(text)
    if JugoUI.T and type(text) == "string" then return JugoUI.T(text) end
    return text
end
Config.T = T

-- ============================================================================
-- Settings access
-- ============================================================================
function Config.Get(section, key, default)
    if section == "@spec" then                       -- per-character map specID -> profile name (not part of a profile)
        local v = JugoUI.SpecProfiles and JugoUI.SpecProfiles:Get(key)
        if v == nil then return default end
        return v
    end
    local profile = JugoUI.db and JugoUI.db.profile
    local s = profile and profile[section]
    if type(s) == "table" and s[key] ~= nil then return s[key] end
    return default
end

function Config.Set(section, key, value)
    if section == "@spec" then
        if JugoUI.SpecProfiles then JugoUI.SpecProfiles:Set(key, value) end
        return
    end
    local profile = JugoUI.db and JugoUI.db.profile
    if not profile then return end
    if type(profile[section]) ~= "table" then profile[section] = {} end
    profile[section][key] = value
end

-- Call JugoUI.<module>:<method>(...) if it exists.
function Config.Call(moduleName, method, ...)
    local module = JugoUI[moduleName]
    local fn = module and module[method]
    if fn then return fn(module, ...) end
end

-- A callback that calls JugoUI.<module>:<method>() (ApplySettings by default).
function Config.Applier(moduleName, method)
    method = method or "ApplySettings"
    return function() return Config.Call(moduleName, method) end
end

-- Let the modules that live in a profile section follow its `enabled` flag now.
-- Returns true when a module took the change live; legacy modules need a reload.
function Config.SyncSection(section)
    local Core = JugoUI.Core
    if not (Core and Core.modules) then return false end
    local synced = false
    for name, module in pairs(Core.modules) do
        if module.autoStart == true and (module.dbKey or name:lower()) == section then
            Core:SyncModule(name)
            synced = true
        end
    end
    return synced
end

function Config.GetTheme()
    local r, g, b = JugoUI.Util.GetThemeColor()
    return r, g, b, 0.8
end

-- Widgets and window parts register a function that repaints them from the current
-- theme colour; ApplyTheme runs them all (the Skins module calls it).
function Config:OnTheme(fn)
    self.themed[#self.themed + 1] = fn
    return fn
end

function Config:ApplyTheme()
    for _, fn in ipairs(self.themed) do
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(("Config theme: %s"):format(tostring(err))) end
    end
    if self.nav then self:PaintNav(self.currentCategory) end
end

-- ============================================================================
-- Categories
-- ============================================================================
local ICONS = {
    general    = "Interface\\Icons\\INV_Misc_Gear_01",
    unitframes = "Interface\\Icons\\INV_Misc_GroupLooking",
    raidframes = "Interface\\Icons\\Spell_Holy_PrayerOfHealing",
    actionbars = "Interface\\Icons\\Ability_Warrior_Charge",
    chat       = "Interface\\Icons\\INV_Letter_15",
    minimap    = "Interface\\Icons\\INV_Misc_Map_01",
    tooltip    = "Interface\\Icons\\INV_Misc_Note_01",
    bags       = "Interface\\Icons\\INV_Misc_Bag_08",
    nameplates = "Interface\\Icons\\Ability_Hunter_SniperShot",
    buffs      = "Interface\\Icons\\Spell_Holy_WordFortitude",
    skins      = "Interface\\Icons\\INV_Misc_Cape_18",
    qol        = "Interface\\Icons\\Trade_Engineering",
    profiles   = "Interface\\Icons\\INV_Misc_Book_09",
    castbar    = "Interface\\Icons\\Spell_Arcane_Blast",
    fct        = "Interface\\Icons\\Ability_Warrior_Rampage",
    xpbar      = "Interface\\Icons\\INV_Misc_Coin_01",
    afk        = "Interface\\Icons\\Spell_Nature_Sleep",
    debug      = "Interface\\Icons\\INV_Misc_Spyglass_02",
    pvp        = "Interface\\Icons\\Achievement_PVP_A_01",
    pve        = "Interface\\Icons\\Achievement_Boss_Ragnaros",
    credits    = "Interface\\Icons\\INV_Misc_Note_02",
    visibility = "Interface\\Icons\\Spell_Nature_Invisibility",
}
Config.ICONS = ICONS

-- Ordered and grouped for the navigation rail. `show` hides a category on clients
-- whose modules are not loaded (no arena on Classic Era, PvE only on MoP / retail).
Config.CATEGORIES = {
    { id = "general",    group = "START",     name = "Allgemein",       icon = ICONS.general,    desc = "Allgemeine Addon-Einstellungen und Theme" },
    { id = "unitframes", group = "KAMPF-UI",  name = "Unit Frames",     icon = ICONS.unitframes, desc = "Player-, Target- und Gruppen-Frames" },
    { id = "raidframes", group = "KAMPF-UI",  name = "Raid Frames",     icon = ICONS.raidframes, desc = "Gruppen- und Schlachtzug-Frames" },
    { id = "castbar",    group = "KAMPF-UI",  name = "Cast Bars",       icon = ICONS.castbar,    desc = "Castbar-Anpassung" },
    { id = "actionbars", group = "KAMPF-UI",  name = "Action Bars",     icon = ICONS.actionbars, desc = "Action-Bar-Layout und Tastenbelegung" },
    { id = "buffs",      group = "KAMPF-UI",  name = "Buffs & Debuffs", icon = ICONS.buffs,      desc = "Buff- und Debuff-Anzeige" },
    { id = "nameplates", group = "KAMPF-UI",  name = "Nameplates",      icon = ICONS.nameplates, desc = "Feindliche und freundliche Nameplates" },
    { id = "fct",        group = "KAMPF-UI",  name = "Combat Text",     icon = ICONS.fct,        desc = "Schwebender Kampftext" },
    { id = "chat",       group = "INTERFACE", name = "Chat",            icon = ICONS.chat,       desc = "Chatfenster- und Nachrichten-Einstellungen" },
    { id = "minimap",    group = "INTERFACE", name = "Minimap",         icon = ICONS.minimap,    desc = "Minimap-Anpassung" },
    { id = "tooltip",    group = "INTERFACE", name = "Tooltip",         icon = ICONS.tooltip,    desc = "Tooltip-Aussehen und Infos" },
    { id = "bags",       group = "INTERFACE", name = "Bags",            icon = ICONS.bags,       desc = "Inventar- und Taschen-Einstellungen" },
    { id = "xpbar",      group = "INTERFACE", name = "XP/Rep Bar",      icon = ICONS.xpbar,      desc = "Erfahrungs- und Ruf-Leisten" },
    { id = "skins",      group = "INTERFACE", name = "Skins",           icon = ICONS.skins,      desc = "UI-Frame-Skinning-Optionen" },
    { id = "qol",        group = "INTERFACE", name = "Quality of Life", icon = ICONS.qol,        desc = "Komfort-Funktionen" },
    { id = "pvp",        group = "KAMPF",     name = "PvP",             icon = ICONS.pvp,        desc = "PvP-bezogene Funktionen",   show = function() return JugoUI.HAS_ARENA end },
    { id = "pve",        group = "KAMPF",     name = "PvE",             icon = ICONS.pve,        desc = "PvE- und Dungeon-Funktionen", show = function() return JugoUI.HAS_PVE_MODULE end },
    { id = "visibility", group = "INTERFACE", name = "Sichtbarkeit",    icon = ICONS.visibility, desc = "Wann welches Element eingeblendet ist" },
    { id = "profiles",   group = "SYSTEM",    name = "Profile",         icon = ICONS.profiles,   desc = "Addon-Profile verwalten" },
    { id = "debug",      group = "SYSTEM",    name = "Debug",           icon = ICONS.debug,      desc = "Fehler-Log & Diagnose" },
    { id = "credits",    group = "SYSTEM",    name = "Credits",         icon = ICONS.credits,    desc = "Credits und Über" },
}

Config.categoryById = {}
for _, cat in ipairs(Config.CATEGORIES) do Config.categoryById[cat.id] = cat end

function Config:VisibleCategories()
    local list = {}
    for _, cat in ipairs(self.CATEGORIES) do
        if not cat.show or cat.show() then list[#list + 1] = cat end
    end
    return list
end

-- Extra words that lead to a category in the search.
Config.SEARCH_KEYWORDS = {
    general = { "general", "settings", "allgemein", "einstellungen", "options", "optionen", "enable", "disable", "module", "language", "sprache" },
    unitframes = { "unitframes", "unit frames", "player", "target", "focus", "health", "mana", "power", "portrait", "spieler", "ziel", "leben", "hp" },
    castbar = { "castbar", "cast bar", "casting", "spell", "zauber", "wirken", "timer" },
    actionbars = { "actionbars", "action bars", "buttons", "hotkeys", "keybinds", "aktionsleisten", "tasten" },
    buffs = { "buffs", "debuffs", "auras", "effects", "stärkungszauber", "schwächungszauber" },
    bags = { "bags", "inventory", "items", "backpack", "taschen", "inventar", "gegenstände" },
    chat = { "chat", "messages", "whisper", "guild", "nachrichten", "flüstern", "gilde" },
    minimap = { "minimap", "map", "compass", "minikarte", "karte", "kompass" },
    tooltip = { "tooltip", "hover", "info", "tooltips" },
    nameplates = { "nameplates", "name plates", "enemy", "healthbar", "namensschilder", "gegner" },
    fct = { "fct", "combat text", "damage", "healing", "floating", "schaden", "heilung", "kampftext" },
    xpbar = { "xpbar", "xp bar", "experience", "reputation", "level", "erfahrung", "ruf" },
    skins = { "skins", "theme", "color", "appearance", "farbe", "aussehen", "thema", "design" },
    qol = { "qol", "quality of life", "auto", "accept", "invite", "resurrect", "camera", "errors", "automatisch", "einladung",
            "databar", "data bar", "datenleiste", "infobar", "info bar", "fps", "latency", "memory", "gold", "durability", "informationsleiste" },
    pvp = { "pvp", "arena", "battleground", "interrupt", "trinket", "schlachtfeld" },
    pve = { "pve", "dungeon", "raid", "boss", "instance", "instanz", "mythic", "pull" },
    profiles = { "profiles", "profile", "save", "load", "export", "import", "speichern", "laden" },
    credits = { "credits", "about", "author", "info", "über", "changelog" },
}

-- ============================================================================
-- Panel registry
-- ============================================================================
-- Panels register a builder at load time; Kit.lua turns it into a frame on demand.
function Config:RegisterPanel(id, builder)
    self.builders[id] = builder
end

-- The built panel for a category (built now if necessary).
function Config:GetPanel(id)
    local panel = self.panels[id]
    if panel then return panel end
    local builder = self.builders[id]
    if not builder or not self.scrollChild then return nil end
    panel = self:BuildPanel(id, builder, self.scrollChild)   -- Kit.lua
    self.panels[id] = panel
    return panel
end

-- Everything that a full-text search must see.
function Config:BuildAllPanels()
    for _, cat in ipairs(self:VisibleCategories()) do self:GetPanel(cat.id) end
end

-- ============================================================================
-- Search
-- ============================================================================
-- Returns { categories = { cat... }, settings = { entry... } }.
-- Settings are matched on their label, description and section title.
function Config:Search(query)
    query = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local result = { categories = {}, settings = {} }
    if query == "" then return result end

    for _, cat in ipairs(self:VisibleCategories()) do
        local hit = T(cat.name):lower():find(query, 1, true) or cat.id:find(query, 1, true)
        if not hit then
            for _, keyword in ipairs(self.SEARCH_KEYWORDS[cat.id] or {}) do
                if keyword:find(query, 1, true) then hit = true break end
            end
        end
        if hit then result.categories[#result.categories + 1] = cat end
    end

    self:BuildAllPanels()
    for _, entry in ipairs(self.index) do
        if entry.haystack:find(query, 1, true) then
            result.settings[#result.settings + 1] = entry
        end
    end
    return result
end

-- ============================================================================
-- Open / close
-- ============================================================================
function Config:Initialize()
    self.initialized = true
    -- The window itself is built on first use; only the ESC-menu entry points are
    -- prepared at login.
    C_Timer.After(1, function() self:CreateGameMenuButton() end)
end

function Config:IsShown()
    return self.frame ~= nil and self.frame:IsShown()
end

function Config:Toggle()
    if self:IsShown() then self:Close() else self:Open() end
end

function Config:Open()
    if not self.frame then self:CreateFrame() end   -- Window.lua
    if not self.frame then
        print("|cffff0000JugoUI:|r Config error!")
        return
    end
    self:ShowCategory(self.currentCategory or "general", true)
    self.frame:SetAlpha(0)
    self.frame:Show()
    self.fade = self.fade or self:MakeFade(self.frame)
    self.fade:Fade(true)
end

function Config:Close()
    if not self:IsShown() then return end
    self.fade = self.fade or self:MakeFade(self.frame)
    self.fade:Fade(false)
end

-- Fade the window in / out; one animation group per direction.
function Config:MakeFade(frame)
    local function Group(from, to, duration, smoothing, onFinished)
        local group = frame:CreateAnimationGroup()
        local alpha = group:CreateAnimation("Alpha")
        alpha:SetFromAlpha(from)
        alpha:SetToAlpha(to)
        alpha:SetDuration(duration)
        alpha:SetSmoothing(smoothing)
        group:SetScript("OnFinished", onFinished)
        return group
    end
    local fadeIn = Group(0, 1, 0.2, "OUT", function() frame:SetAlpha(1) end)
    local fadeOut = Group(1, 0, 0.15, "IN", function()
        frame:Hide()
        frame:SetAlpha(1)
    end)
    return {
        Fade = function(_, show)
            if show then fadeOut:Stop() fadeIn:Play() else fadeIn:Stop() fadeOut:Play() end
        end,
    }
end

-- ============================================================================
-- ESC menu / options entry points
-- ============================================================================
-- JugoUI is registered under ESC > Options > AddOns as a redirect to our window.
-- The secure GameMenuFrame is never touched (any child, hook or anchor on it taints
-- its callbacks -> ADDON_ACTION_FORBIDDEN on logout); the official Settings API is
-- taint-safe.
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
    desc:SetText(T("Das vollständige JugoUI-Einstellungsfenster öffnen."))

    local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btn:SetSize(240, 28)
    btn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -16)
    btn:SetText(T("|cff00ff00JugoUI-Einstellungen öffnen|r"))
    btn:SetScript("OnClick", function()
        -- close the options window first, then open ours
        local settings = _G.SettingsPanel
        if settings and settings:IsShown() then
            if HideUIPanel then HideUIPanel(settings) else settings:Hide() end
        elseif _G.InterfaceOptionsFrame and _G.InterfaceOptionsFrame:IsShown() then
            if HideUIPanel then HideUIPanel(_G.InterfaceOptionsFrame) else _G.InterfaceOptionsFrame:Hide() end
        end
        Config:Toggle()
    end)
    panel.openBtn = btn

    local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -12)
    hint:SetText(T("Alternativ: /jugo"))

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, panel, "JugoUI")
        if ok and category then
            pcall(Settings.RegisterAddOnCategory, category)
            self.optionsCategory = category
        end
    elseif InterfaceOptions_AddCategory then
        pcall(InterfaceOptions_AddCategory, panel)
    end

    self:CreateEscButton()
end

-- A JugoUI button that is visible WHILE the ESC game menu is open. Taint-safe:
--   * it lives on UIParent and is never parented or anchored to GameMenuFrame
--     (doing so tainted the menu's callback -> logout ADDON_ACTION_FORBIDDEN);
--   * a poller only READS GameMenuFrame:IsShown() / its geometry -- reads never taint;
--   * the click opens our own window only and raises it above the menu.
function Config:CreateEscButton()
    if self.escButton then return end

    local button = CreateFrame("Button", "JugoUIEscButton", UIParent, "UIPanelButtonTemplate")
    button:SetSize(150, 22)
    button:SetFrameStrata("FULLSCREEN_DIALOG")
    button:SetText("|cff00ff00JugoUI|r")
    button:SetPoint("CENTER", UIParent, "CENTER", 0, -270)    -- until the menu's geometry is known
    button:Hide()
    button:SetScript("OnClick", function()
        Config:Toggle()
        if Config.frame and Config.frame:IsShown() then
            Config.frame:SetFrameStrata("FULLSCREEN_DIALOG")
            Config.frame:Raise()
        end
    end)
    self.escButton = button

    -- just below the game menu; only its geometry is read
    local function Reposition()
        local menu = _G.GameMenuFrame
        if not menu then return end
        local bottom, centerX = menu:GetBottom(), menu:GetCenter()
        if not (bottom and centerX) then return end
        local scale = (menu:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
        button:ClearAllPoints()
        button:SetPoint("TOP", UIParent, "BOTTOMLEFT", centerX * scale, bottom * scale - 4)
    end

    local watcher = CreateFrame("Frame")
    local waited = 0
    watcher:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited < 0.15 then return end
        waited = 0
        local shown = _G.GameMenuFrame and _G.GameMenuFrame:IsShown()
        if shown then
            Reposition()
            if not button:IsShown() then button:Show() end
        elseif button:IsShown() then
            button:Hide()
        end
    end)
    self.escWatcher = watcher
end
