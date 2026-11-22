-- JugoUI Core
-- Addon bootstrap and module manager.
--
-- Module lifecycle (one place, one order):
--     RegisterModule -> OnInitialize -> OnEnable ... OnDisable
--
--   * Every hook is optional and runs inside pcall: one broken module can no
--     longer abort the start of the others, and its error is kept in
--     Core.moduleErrors[name] (shown by /jugo status).
--   * Modules registered at file-load time are started by Core:OnEnable if they
--     are "managed":
--         module.autoStart == true            -> managed
--         module.autoStart == false           -> never started by the Core
--         module.autoStart == nil             -> managed iff it is listed in
--                                                JugoUI.ModuleLoadOrder (legacy)
--   * Modules registered LATER (e.g. on PLAYER_LOGIN) are started immediately
--     only with autoStart == true. Legacy modules that bootstrap themselves
--     (PLAYER_LOGIN + timer) therefore keep working unchanged and are never
--     initialised twice.
--     New / rewritten modules set autoStart = true and drop their own bootstrap.
--   * module.db is always JugoUI.db (also for modules registered before the
--     database exists -- it is back-filled in OnInitialize).
--
-- Modules created with CreateModule(name, true) additionally get:
--   * AceEvent (self:RegisterEvent / RegisterMessage / UnregisterAllEvents). Core
--     calls UnregisterAllEvents after OnDisable, so a disabled module is silent.
--   * module.defaults as fallback for GetSetting (settings the user never touched).
--   * module:Sync(): reconcile the runtime state with the saved `enabled` flag.
--     Config callbacks (ApplySettings / Update) call it, so ticking the checkbox
--     enables or disables the module live.
--
-- Messages (AceEvent): JUGOUI_MODULE_ENABLED / JUGOUI_MODULE_DISABLED (name),
-- JUGOUI_PROFILE_CHANGED.

local ADDON_NAME, JugoUI = ...

local AceAddon = LibStub("AceAddon-3.0")

local Core = AceAddon:NewAddon(ADDON_NAME, "AceEvent-3.0", "AceConsole-3.0", "AceHook-3.0")
JugoUI.Core = Core

local pcall, xpcall, pairs, ipairs, type, tostring = pcall, xpcall, pairs, ipairs, type, tostring
local tinsert, tconcat, sort = table.insert, table.concat, table.sort

Core.modules = {}        -- name -> module table
Core.moduleOrder = {}    -- names in registration order
Core.moduleStatus = {}   -- name -> true (enabled) / false (disabled)
Core.moduleErrors = {}   -- name -> last error string
Core.running = false     -- true once InitializeModules has run

local initialized = {}   -- name -> true once OnInitialize ran
local starting = {}      -- name -> true while its OnEnable is running

-- ---------------------------------------------------------------------------
-- helpers
-- ---------------------------------------------------------------------------

local function Print(...) JugoUI.Util.Print(...) end
local function Debug(...) JugoUI.Util.Debug(...) end

-- Run fn(module) protected. xpcall (not pcall) so the global error handler
-- (BugSack / our ErrorLog) sees the full stack; the failure is also recorded on
-- Core.moduleErrors and the caller carries on with the next module.
local function SafeCall(name, what, fn, module)
    local ok = xpcall(function() return fn(module) end, function(err)
        local msg = ("%s:%s failed: %s"):format(name, what, tostring(err))
        Core.moduleErrors[name] = msg
        local handler = geterrorhandler()
        if handler then return handler(msg) end
        return msg
    end)
    return ok
end

local function DBKey(module)
    return module.dbKey or module.name:lower()
end

-- Settings section of a module, or nil.
local function Section(module)
    local profile = JugoUI.db and JugoUI.db.profile
    local section = profile and profile[DBKey(module)]
    if type(section) == "table" then return section end
    return nil
end

-- Is the module switched on in the saved settings? Resolution order:
-- saved flag -> module.defaults.enabled -> on. Old profiles stored a bare boolean
-- instead of a table; normalise those.
local function IsEnabledInSettings(module)
    local profile = JugoUI.db and JugoUI.db.profile
    local fallback = true
    if module.defaults and module.defaults.enabled ~= nil then
        fallback = module.defaults.enabled and true or false
    end
    if not profile then return fallback end
    local key = DBKey(module)
    local section = profile[key]
    if type(section) == "table" then
        if section.enabled == nil then return fallback end
        return section.enabled ~= false
    elseif type(section) == "boolean" then
        profile[key] = { enabled = section }
        return section
    end
    return fallback
end

local function SaveEnabled(module, enabled)
    local profile = JugoUI.db and JugoUI.db.profile
    if not profile then return end
    local key = DBKey(module)
    if type(profile[key]) ~= "table" then profile[key] = {} end
    profile[key].enabled = enabled and true or false
end

local function IsManaged(name, module)
    if module.autoStart ~= nil then return module.autoStart and true or false end
    for _, listed in ipairs(JugoUI.ModuleLoadOrder or {}) do
        if listed == name then return true end
    end
    return false
end

-- ---------------------------------------------------------------------------
-- module registry
-- ---------------------------------------------------------------------------

-- Default implementations shared by every module made with CreateModule.
local ModuleMixin = {}

function ModuleMixin:GetSetting(key, default)
    local section = Section(self)
    local value = section and section[key]
    if value ~= nil then
        -- A hand-edited or very old SavedVariables file can hold the wrong type; the module
        -- code would then do arithmetic on a string or index a number. Repair what is
        -- clearly recoverable: numbers saved as text, anything but a table where a table
        -- belongs. A boolean where a number is expected stays (false often means "off").
        local d = self.defaults and self.defaults[key]
        local tv, td = type(value), type(d)
        if td == "number" and tv == "string" then
            return tonumber(value) or d
        elseif td == "table" and tv ~= "table" then
            return d
        end
        return value
    end
    if default == nil and self.defaults then return self.defaults[key] end
    return default
end

-- Register an event only if this client knows it (GLOBAL_MOUSE_DOWN, LOSS_OF_CONTROL_*
-- ... differ between Retail and the Classic flavours); an unknown name would throw.
function ModuleMixin:RegisterEventSafe(event, method)
    if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(event) then
        return false
    end
    return (pcall(self.RegisterEvent, self, event, method))
end

function ModuleMixin:Sync()
    return Core:SyncModule(self.name)
end

function ModuleMixin:SetSetting(key, value)
    local profile = JugoUI.db and JugoUI.db.profile
    if not profile then return end
    local dbKey = DBKey(self)
    if type(profile[dbKey]) ~= "table" then profile[dbKey] = {} end
    profile[dbKey][key] = value
end

function ModuleMixin:IsEnabled()
    return Core.moduleStatus[self.name] == true
end

function ModuleMixin:OnInitialize() end
function ModuleMixin:OnUpdate() end

function ModuleMixin:OnEnable()
    self.enabled = true
end

function ModuleMixin:OnDisable()
    self.enabled = false
end

-- Create a module table with the default hooks and settings accessors.
-- Pass autoStart = true for modules that should be started by the Core.
function Core:CreateModule(name, autoStart)
    local module = {
        name = name,
        enabled = false,
        autoStart = autoStart,
    }
    for k, v in pairs(ModuleMixin) do module[k] = v end
    if autoStart == true then
        LibStub("AceEvent-3.0"):Embed(module)
        -- Managed modules register themselves: a forgotten RegisterModule call
        -- would otherwise leave the module silently dead.
        self:RegisterModule(name, module, true)
    end
    return module
end

-- Register a module (legacy name kept: ~35 call sites). Returns the module.
-- Modules made with CreateModule(name, true) are registered automatically.
function Core:RegisterModule(name, module, deferStart)
    if type(name) ~= "string" or type(module) ~= "table" then
        JugoUI.Util.Error("RegisterModule: bad arguments", tostring(name))
        return
    end
    if self.modules[name] then
        JugoUI.Util.Error("Module already registered:", name)
        return self.modules[name]
    end

    self.modules[name] = module
    tinsert(self.moduleOrder, name)
    module.name = name
    module.Core = self
    module.db = JugoUI.db   -- nil before OnInitialize; back-filled there

    Debug("Module registered:", name)

    -- Registered after startup (e.g. on PLAYER_LOGIN): start it right away, but
    -- only on an explicit opt-in. Legacy modules that register late (Nameplates,
    -- RaidFrames, ...) bootstrap themselves and were never started by the Core;
    -- being listed in ModuleLoadOrder must not change that, or they would run
    -- their initialisation twice.
    if self.running and module.autoStart == true then
        if deferStart then
            -- Created via CreateModule: the file is still defining its hooks.
            C_Timer.After(0, function()
                if self.modules[name] == module and self.moduleStatus[name] == nil then
                    self:StartModule(name)
                end
            end)
        else
            self:StartModule(name)
        end
    end
    return module
end

function Core:GetModule(name)
    return self.modules[name]
end

function Core:IsModuleEnabled(name)
    return self.moduleStatus[name] == true
end

-- Initialise (once) and enable (if the settings allow) a single module.
function Core:StartModule(name)
    local module = self.modules[name]
    if not module then return false end

    if not initialized[name] then
        initialized[name] = true
        if module.OnInitialize then
            SafeCall(name, "OnInitialize", module.OnInitialize, module)
        end
    end

    if IsEnabledInSettings(module) then
        return self:EnableModule(name, true)
    end
    self.moduleStatus[name] = false
    return false
end

-- Iteration order: JugoUI.ModuleLoadOrder first (explicit dependencies), then
-- everything else in registration order.
local function StartupOrder(self)
    local order, seen = {}, {}
    for _, name in ipairs(JugoUI.ModuleLoadOrder or {}) do
        if self.modules[name] and not seen[name] then
            seen[name] = true
            tinsert(order, name)
        end
    end
    for _, name in ipairs(self.moduleOrder) do
        if not seen[name] then
            seen[name] = true
            tinsert(order, name)
        end
    end
    return order
end

function Core:InitializeModules()
    local disabled = {}

    for _, name in ipairs(StartupOrder(self)) do
        local module = self.modules[name]
        if module and IsManaged(name, module) then
            self:StartModule(name)
            -- Opt-in modules (defaults.enabled == false) are off by design: no notice.
            local optIn = module.defaults and module.defaults.enabled == false
            if self.moduleStatus[name] == false and not optIn then
                tinsert(disabled, name)
            end
        end
    end
    self.running = true

    -- Modules that registered before the manager started but are unmanaged keep
    -- their own bootstrap. Nothing to do for them here.

    if #disabled > 0 then
        print("|cff00ff00JugoUI|r |cffff6666Disabled:|r " .. tconcat(disabled, ", "))
    end
end

-- Enable a module. `silent` skips persisting the flag (used at startup).
function Core:EnableModule(name, silent)
    local module = self.modules[name]
    if not module then return false end
    if self.moduleStatus[name] then return true end
    if starting[name] then return false end   -- OnEnable calling back into Sync
    starting[name] = true

    if not initialized[name] then
        initialized[name] = true
        if module.OnInitialize then
            SafeCall(name, "OnInitialize", module.OnInitialize, module)
        end
    end

    local ok = true
    if module.OnEnable then
        ok = SafeCall(name, "OnEnable", module.OnEnable, module)
    end
    starting[name] = nil
    self.moduleStatus[name] = ok
    if not ok and module.UnregisterAllEvents then
        pcall(module.UnregisterAllEvents, module)   -- no half-started module
    end
    if ok then
        self.moduleErrors[name] = nil
        if not silent then SaveEnabled(module, true) end
        self:SendMessage("JUGOUI_MODULE_ENABLED", name)
    end
    return ok
end

function Core:DisableModule(name)
    local module = self.modules[name]
    if not module or not self.moduleStatus[name] then return false end

    if module.OnDisable then
        SafeCall(name, "OnDisable", module.OnDisable, module)
    end
    if module.UnregisterAllEvents then pcall(module.UnregisterAllEvents, module) end
    self.moduleStatus[name] = false
    SaveEnabled(module, false)
    self:SendMessage("JUGOUI_MODULE_DISABLED", name)
    return true
end

function Core:ToggleModule(name)
    if self.moduleStatus[name] then
        return self:DisableModule(name)
    end
    return self:EnableModule(name)
end

-- Make the runtime state match the saved `enabled` flag (used by the config
-- callbacks of modules that react to their own checkbox).
function Core:SyncModule(name)
    local module = self.modules[name]
    if not module then return false end
    local want = IsEnabledInSettings(module)
    local have = self.moduleStatus[name] == true
    if want and not have then
        return self:EnableModule(name, true)
    elseif have and not want then
        self:DisableModule(name)
    end
    return want
end

-- Ask every enabled module to re-read its settings (profile change, login).
function Core:UpdateAllModules()
    for _, name in ipairs(self.moduleOrder) do
        local module = self.modules[name]
        -- A profile switch can flip a module's `enabled` flag: reconcile first.
        if module and module.autoStart == true then self:SyncModule(name) end
        if module and self.moduleStatus[name] and module.OnUpdate then
            SafeCall(name, "OnUpdate", module.OnUpdate, module)
        end
    end
end

local function Dispatch(self, hook)
    for _, name in ipairs(self.moduleOrder) do
        local module = self.modules[name]
        if module and self.moduleStatus[name] and module[hook] then
            SafeCall(name, hook, module[hook], module)
        end
    end
end

-- ---------------------------------------------------------------------------
-- addon lifecycle
-- ---------------------------------------------------------------------------

function Core:OnInitialize()
    JugoUI.Database:Initialize()
    self.db = JugoUI.db

    -- Modules registered while the file chain was loading had no database yet.
    for _, module in pairs(self.modules) do module.db = JugoUI.db end

    self:RegisterChatCommand("jugo", "SlashCommand")
    self:RegisterChatCommand("jugoui", "SlashCommand")

    if JugoUI.Config then JugoUI.Config:Initialize() end

    Debug("Core initialized")
end

function Core:OnEnable()
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnPlayerEnteringWorld")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnCombatEnd")
    self:RegisterEvent("PLAYER_REGEN_DISABLED", "OnCombatStart")

    if JugoUI.MinimapButton then JugoUI.MinimapButton:Initialize() end

    -- the chosen style preset changes the shared surface tokens: before any frame is built
    if JugoUI.StylePresets then JugoUI.StylePresets:Load() end

    -- Always start the modules; the setup wizard runs modally on top and applies
    -- its choices through the final reload (skipping it must not leave a dead UI).
    self:InitializeModules()

    if JugoUI.Visibility then JugoUI.Visibility:Start() end
    if JugoUI.SpecProfiles then JugoUI.SpecProfiles:Start() end

    if JugoUI.Setup and JugoUI.Setup:ShouldRun() then
        C_Timer.After(1, function() JugoUI.Setup:Start() end)
    end

    Debug("Core enabled")
end

function Core:OnDisable()
    for _, name in ipairs(self.moduleOrder) do
        if self.moduleStatus[name] then
            local module = self.modules[name]
            if module and module.OnDisable then
                SafeCall(name, "OnDisable", module.OnDisable, module)
            end
            if module and module.UnregisterAllEvents then pcall(module.UnregisterAllEvents, module) end
            self.moduleStatus[name] = false
        end
    end
    self.running = false
    Debug("Core disabled")
end

function Core:OnPlayerEnteringWorld(_, isLogin, isReload)
    if isLogin or isReload then
        C_Timer.After(0.5, function() self:UpdateAllModules() end)
    end
end

function Core:OnCombatStart() Dispatch(self, "OnCombatStart") end
function Core:OnCombatEnd()   Dispatch(self, "OnCombatEnd")   end

-- ---------------------------------------------------------------------------
-- slash commands
-- ---------------------------------------------------------------------------

function Core:ToggleConfig()
    if JugoUI.Config then JugoUI.Config:Toggle() end
end

function Core:PrintStatus()
    Print("Module Status:")
    local names = {}
    for name in pairs(self.modules) do tinsert(names, name) end
    sort(names)
    for _, name in ipairs(names) do
        local state
        if self.moduleErrors[name] then
            state = "|cffff0000error|r"
        elseif self.moduleStatus[name] then
            state = "|cff00ff00enabled|r"
        elseif self.moduleStatus[name] == false then
            state = "|cffff6666disabled|r"
        else
            state = "|cff888888self-managed|r"
        end
        print(("  %s: %s"):format(name, state))
        if self.moduleErrors[name] then
            print("    |cffff6666" .. self.moduleErrors[name] .. "|r")
        end
    end
end

function Core:SlashCommand(input)
    input = (input or ""):trim()
    local cmd, arg = input:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "" or cmd == "config" or cmd == "options" then
        self:ToggleConfig()
    elseif cmd == "reset" then
        JugoUI.Database:ResetProfile()
    elseif cmd == "status" then
        self:PrintStatus()
    elseif cmd == "enable" or cmd == "disable" or cmd == "toggle" then
        local target
        for name in pairs(self.modules) do
            if name:lower() == arg:lower() then target = name break end
        end
        if not target then
            Print("Unknown module:", arg)
        elseif cmd == "enable" then
            self:EnableModule(target)
        elseif cmd == "disable" then
            self:DisableModule(target)
        else
            self:ToggleModule(target)
        end
    elseif cmd == "version" then
        Print(("v%s \"%s\" (%s, interface %s)"):format(
            JugoUI.VERSION, JugoUI.VERSION_NAME or "", JugoUI.FLAVOR or "?",
            tostring(JugoUI.WOW_VERSION)))
    elseif cmd == "restrict" then
        -- Test aid: Blizzard can force the Midnight restrictions (secret values) on outside real
        -- instances. With this on, arena / M+ / encounter behaviour can be tried on a training dummy.
        local names = { "secretCombatRestrictionsForced", "secretEncounterRestrictionsForced",
                        "secretChallengeModeRestrictionsForced", "secretPvPMatchRestrictionsForced" }
        local want = arg:lower()
        local known = 0
        for _, name in ipairs(names) do
            local ok, cur = pcall(GetCVar, name)
            if ok and cur ~= nil then
                known = known + 1
                if want == "on" or want == "off" then
                    pcall(SetCVar, name, want == "on" and "1" or "0")
                    cur = want == "on" and "1" or "0"
                end
                Print("  " .. name .. " = " .. tostring(cur))
            end
        end
        if known == 0 then
            Print("This client has no forced-restriction CVars (Retail 12.x only).")
        elseif want ~= "on" and want ~= "off" then
            Print("Usage: /jugo restrict on | off   (shows the state above; then /reload)")
        else
            Print("Restrictions " .. want .. ". /reload so every module re-reads the state.")
        end
    elseif cmd == "restore" then
        -- Hand back every game setting (CVar) JugoUI changed; the addon keeps running.
        local restored, left = JugoUI.Util.RestoreCVars()
        Print(("Restored %d game setting(s)%s."):format(restored, left > 0 and (", " .. left .. " could not be set right now (combat?)") or ""))
        if restored > 0 then Print("Switch the modules off in /jugo (or disable the addon) to keep Blizzard's defaults after /reload.") end
    elseif cmd == "taint" then
        -- Blizzard's own taint log: names the exact addon call that tainted a secure code path
        -- ("... while execution tainted by 'JugoUI'"). Written to Logs	aint.log in the WoW folder.
        local want = arg:lower()
        local ok, cur = pcall(GetCVar, "taintLog")
        if not ok or cur == nil then
            Print("This client has no taintLog CVar.")
        else
            if want == "on" or want == "off" then
                cur = want == "on" and "2" or "0"
                pcall(SetCVar, "taintLog", cur)
            end
            Print("taintLog = " .. tostring(cur) .. "  (2 = full log in Logs/taint.log)")
            if want ~= "on" and want ~= "off" then
                Print("Usage: /jugo taint on | off   then /reload, reproduce the error, send Logs/taint.log")
            elseif want == "on" then
                Print("Taint logging is on. /reload, reproduce the error, then send Logs/taint.log.")
            end
        end
    elseif cmd == "debug" then
        JugoUI.DEBUG = not JugoUI.DEBUG
        Print("Debug mode:", JugoUI.DEBUG and "enabled" or "disabled")
    else
        Print("Available commands:")
        Print("  /jugo - Open configuration")
        Print("  /jugo reset - Reset to defaults")
        Print("  /jugo status - Show module status")
        Print("  /jugo enable|disable|toggle <module>")
        Print("  /jugo version - Show version / client")
        Print("  /jugo restrict on|off - Force Midnight's secret-value restrictions for testing (Retail)")
        Print("  /jugo restore - Put back every game setting (CVar) JugoUI changed")
        Print("  /jugo taint on|off - Write Blizzard's taint log (Logs/taint.log) to find what tainted a Blizzard frame")
        Print("  /jugo debug - Toggle debug mode")
    end
end
