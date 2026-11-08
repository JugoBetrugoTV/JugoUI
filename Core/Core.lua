-- JugoUI Core
-- Main addon initialization and module management

local ADDON_NAME, JugoUI = ...

-- Create the main addon object with Ace3
local AceAddon = LibStub("AceAddon-3.0")
local AceEvent = LibStub("AceEvent-3.0")
local AceConsole = LibStub("AceConsole-3.0")
local AceHook = LibStub("AceHook-3.0")

-- Create the addon
local Core = AceAddon:NewAddon(ADDON_NAME, "AceEvent-3.0", "AceConsole-3.0", "AceHook-3.0")
JugoUI.Core = Core

-- Module registry
Core.modules = {}
Core.moduleStatus = {}

-- Called when the addon is initialized
function Core:OnInitialize()
    -- Initialize database
    JugoUI.Database:Initialize()

    -- Store reference to settings
    self.db = JugoUI.db

    -- Register slash commands
    self:RegisterChatCommand("jugo", "SlashCommand")
    self:RegisterChatCommand("jugoui", "SlashCommand")

    -- Initialize the config system
    if JugoUI.Config then
        JugoUI.Config:Initialize()
    end

    JugoUI.Util.Debug("Core initialized")
end

-- Called when the addon is enabled
function Core:OnEnable()
    -- Register events
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnPlayerEnteringWorld")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnCombatEnd")
    self:RegisterEvent("PLAYER_REGEN_DISABLED", "OnCombatStart")

    -- Create minimap button
    if JugoUI.MinimapButton then
        JugoUI.MinimapButton:Initialize()
    end

    -- (No chat spam on login.)

    -- ALWAYS initialize the modules -- the setup wizard runs modally on top and
    -- applies its choices via the finishing reload. (Previously modules were
    -- skipped while the wizard was due: pressing "Skip" then left a dead UI with
    -- no frames/bars until a manual reload.)
    self:InitializeModules()

    -- First-run: show the setup wizard on top
    if JugoUI.Setup and JugoUI.Setup:ShouldRun() then
        C_Timer.After(1, function()
            JugoUI.Setup:Start()
        end)
    end

    JugoUI.Util.Debug("Core enabled")
end

-- Called when the addon is disabled
function Core:OnDisable()
    -- Disable all modules
    for name, module in pairs(self.modules) do
        if module.OnDisable then
            module:OnDisable()
        end
    end

    JugoUI.Util.Debug("Core disabled")
end

-- Handle slash commands
function Core:SlashCommand(input)
    input = input and input:trim():lower() or ""

    if input == "" or input == "config" or input == "options" then
        self:ToggleConfig()
    elseif input == "reset" then
        JugoUI.Database:ResetProfile()
    elseif input == "status" then
        self:PrintStatus()
    elseif input == "debug" then
        JugoUI.DEBUG = not JugoUI.DEBUG
        JugoUI.Util.Print("Debug mode:", JugoUI.DEBUG and "enabled" or "disabled")
    else
        JugoUI.Util.Print("Available commands:")
        JugoUI.Util.Print("  /jugo - Open configuration")
        JugoUI.Util.Print("  /jugo reset - Reset to defaults")
        JugoUI.Util.Print("  /jugo status - Show module status")
        JugoUI.Util.Print("  /jugo debug - Toggle debug mode")
    end
end

-- Toggle configuration window
function Core:ToggleConfig()
    if JugoUI.Config then
        JugoUI.Config:Toggle()
    end
end

-- Print module status
function Core:PrintStatus()
    JugoUI.Util.Print("Module Status:")
    for _, name in ipairs(JugoUI.ModuleLoadOrder) do
        local module = self.modules[name]
        if module then
            local status = self.moduleStatus[name] and "|cff00ff00enabled|r" or "|cffff0000disabled|r"
            print("  " .. name .. ": " .. status)
        end
    end
end

-- Initialize all modules
function Core:InitializeModules()
    local loadedModules = {}

    for _, name in ipairs(JugoUI.ModuleLoadOrder) do
        local module = self.modules[name]
        if module then
            local success, err = pcall(function()
                if module.OnInitialize then
                    module:OnInitialize()
                end

                -- Check if module is enabled in settings
                local dbKey = name:lower()
                local dbSection = self.db.profile[dbKey]

                -- Ensure dbSection is a table, not a boolean
                local enabled = true  -- Default to enabled
                if type(dbSection) == "table" then
                    enabled = dbSection.enabled ~= false
                elseif type(dbSection) == "boolean" then
                    enabled = dbSection
                    -- Fix the database to use proper table structure
                    self.db.profile[dbKey] = { enabled = dbSection }
                end

                if enabled then
                    if module.OnEnable then
                        module:OnEnable()
                    end
                    self.moduleStatus[name] = true
                    table.insert(loadedModules, name)
                else
                    self.moduleStatus[name] = false
                end
            end)

            if not success then
                JugoUI.Util.Error("Failed to initialize module:", name, err)
            else
                JugoUI.Util.Debug("Module initialized:", name)
            end
        end
    end

    -- Only show disabled modules (if any)
    local disabledModules = {}
    for _, name in ipairs(JugoUI.ModuleLoadOrder) do
        if self.moduleStatus[name] == false then
            table.insert(disabledModules, name)
        end
    end
    if #disabledModules > 0 then
        print("|cff00ff00JugoUI|r |cffff6666Disabled:|r " .. table.concat(disabledModules, ", "))
    end
end

-- Register a new module
function Core:RegisterModule(name, module)
    if self.modules[name] then
        JugoUI.Util.Error("Module already registered:", name)
        return
    end

    self.modules[name] = module
    module.name = name
    module.Core = self
    module.db = JugoUI.db

    JugoUI.Util.Debug("Module registered:", name)
end

-- Get a module by name
function Core:GetModule(name)
    return self.modules[name]
end

-- Enable a module
function Core:EnableModule(name)
    local module = self.modules[name]
    if module and not self.moduleStatus[name] then
        if module.OnEnable then
            module:OnEnable()
        end
        self.moduleStatus[name] = true

        -- Save to database
        local dbKey = name:lower()
        if self.db.profile[dbKey] then
            self.db.profile[dbKey].enabled = true
        end

    end
end

-- Disable a module
function Core:DisableModule(name)
    local module = self.modules[name]
    if module and self.moduleStatus[name] then
        if module.OnDisable then
            module:OnDisable()
        end
        self.moduleStatus[name] = false

        -- Save to database
        local dbKey = name:lower()
        if self.db.profile[dbKey] then
            self.db.profile[dbKey].enabled = false
        end

    end
end

-- Toggle a module
function Core:ToggleModule(name)
    if self.moduleStatus[name] then
        self:DisableModule(name)
    else
        self:EnableModule(name)
    end
end

-- Update all modules
function Core:UpdateAllModules()
    for name, module in pairs(self.modules) do
        if self.moduleStatus[name] and module.OnUpdate then
            module:OnUpdate()
        end
    end
end

-- Event: Player entering world
function Core:OnPlayerEnteringWorld(event, isLogin, isReload)
    if isLogin or isReload then
        -- Update all modules
        C_Timer.After(0.5, function()
            self:UpdateAllModules()
        end)
    end
end

-- Event: Combat started
function Core:OnCombatStart()
    -- Notify modules of combat start
    for name, module in pairs(self.modules) do
        if self.moduleStatus[name] and module.OnCombatStart then
            module:OnCombatStart()
        end
    end
end

-- Event: Combat ended
function Core:OnCombatEnd()
    -- Notify modules of combat end
    for name, module in pairs(self.modules) do
        if self.moduleStatus[name] and module.OnCombatEnd then
            module:OnCombatEnd()
        end
    end
end

-- Create a simple module template
function Core:CreateModule(name)
    local module = {
        name = name,
        enabled = false,
    }

    function module:OnInitialize()
        -- Override in implementation
    end

    function module:OnEnable()
        self.enabled = true
    end

    function module:OnDisable()
        self.enabled = false
    end

    function module:OnUpdate()
        -- Override in implementation
    end

    function module:GetSetting(key, default)
        local dbKey = self.name:lower()
        local section = JugoUI.db.profile[dbKey]
        if section and section[key] ~= nil then
            return section[key]
        end
        return default
    end

    function module:SetSetting(key, value)
        local dbKey = self.name:lower()
        if not JugoUI.db.profile[dbKey] then
            JugoUI.db.profile[dbKey] = {}
        end
        JugoUI.db.profile[dbKey][key] = value
    end

    return module
end
