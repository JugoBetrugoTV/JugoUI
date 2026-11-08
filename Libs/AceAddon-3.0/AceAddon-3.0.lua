--- AceAddon-3.0 provides a framework for creating addons.
-- @class file
-- @name AceAddon-3.0
-- @release $Id: AceAddon-3.0.lua 1284 2022-09-25 09:15:30Z nevcairiel $

local MAJOR, MINOR = "AceAddon-3.0", 13
local AceAddon, oldminor = LibStub:NewLibrary(MAJOR, MINOR)

if not AceAddon then return end

AceAddon.frame = AceAddon.frame or CreateFrame("Frame", "AceAddon30Frame")
AceAddon.addons = AceAddon.addons or {}
AceAddon.statuses = AceAddon.statuses or {}
AceAddon.initializequeue = AceAddon.initializequeue or {}
AceAddon.enablequeue = AceAddon.enablequeue or {}
AceAddon.embeds = AceAddon.embeds or setmetatable({}, {__index = function(tbl, key) tbl[key] = {} return tbl[key] end})

local tinsert, tconcat, tremove = table.insert, table.concat, table.remove
local fmt = string.format
local pairs, next, type, tostring = pairs, next, type, tostring
local loadstring, assert, error = loadstring, assert, error
local setmetatable, getmetatable, rawset, rawget = setmetatable, getmetatable, rawset, rawget

local xpcall = xpcall

local function errorhandler(err)
    return geterrorhandler()(err)
end

local function safecall(func, ...)
    if func then
        return xpcall(func, errorhandler, ...)
    end
end

local Dispatchers = {}
setmetatable(Dispatchers, {__index = function(self, argCount)
    local code = [[
        local xpcall, eh = ...
        local method, ARGS
        local function call() return method(ARGS) end
        local function dispatch(func, ...)
            method = func
            if not method then return end
            ARGS = ...
            return xpcall(call, eh)
        end
        return dispatch
    ]]

    local ARGS = {}
    for i = 1, argCount do ARGS[i] = "arg"..i end
    code = code:gsub("ARGS", tconcat(ARGS, ", "))
    local func = assert(loadstring(code, "safecall Dispatcher["..argCount.."]"))(xpcall, errorhandler)
    rawset(self, argCount, func)
    return func
end})

Dispatchers[0] = function(func)
    return xpcall(func, errorhandler)
end

local function Dispatch(func, ...)
    return Dispatchers[select("#", ...)](func, ...)
end

local function AddonToString(self)
    return self.name
end

local Enable, Disable, EnableModule, DisableModule, Embed, NewModule, GetModule, GetName, SetDefaultModuleState, SetDefaultModuleLibraries, SetDefaultModulePrototype, SetEnabledState, SetDefaultModulePackages

function Enable(self)
    self:SetEnabledState(true)
    return AceAddon:EnableAddon(self)
end

function Disable(self)
    self:SetEnabledState(false)
    return AceAddon:DisableAddon(self)
end

function EnableModule(self, name)
    local module = self:GetModule(name)
    return module:Enable()
end

function DisableModule(self, name)
    local module = self:GetModule(name)
    return module:Disable()
end

function SetEnabledState(self, state)
    self.enabledState = state
end

function Embed(target, lib)
    local libobj = LibStub:GetLibrary(lib, true)
    if libobj then
        libobj:Embed(target)
    end
end

local function EmbedLibraries(self, ...)
    for i = 1, select("#", ...) do
        local lib = select(i, ...)
        Embed(self, lib)
        tinsert(AceAddon.embeds[self], lib)
    end
end

function GetName(self)
    return self.moduleName or self.name
end

local mixins = {
    "Enable", "Disable", "EnableModule", "DisableModule",
    "GetModule", "NewModule", "GetName", "SetDefaultModuleState",
    "SetDefaultModuleLibraries", "SetDefaultModulePrototype",
    "SetEnabledState", "IterateModules"
}

local function CreateAddon(name, obj)
    obj = obj or {}
    obj.name = name
    obj.modules = {}
    obj.orderedModules = {}
    obj.defaultModuleState = true
    obj.enabledState = true
    obj.defaultModuleLibraries = {}

    for _, method in pairs(mixins) do
        obj[method] = AceAddon[method]
    end

    setmetatable(obj, {__tostring = AddonToString})
    AceAddon.addons[name] = obj
    return obj
end

function AceAddon:NewAddon(objectorname, ...)
    local object, name
    local i = 1

    if type(objectorname) == "table" then
        object = objectorname
        name = ...
        i = 2
    else
        name = objectorname
    end

    if type(name) ~= "string" then
        error(("Usage: NewAddon([object,] name, [lib, lib, lib, ...]): 'name' - string expected got '%s'."):format(type(name)), 2)
    end
    if self.addons[name] then
        error(("Usage: NewAddon([object,] name, [lib, lib, lib, ...]): 'name' - Addon '%s' already exists."):format(name), 2)
    end

    object = CreateAddon(name, object)

    local args = {...}
    for j = i, select("#", ...) do
        local lib = args[j]
        if lib then
            Embed(object, lib)
            tinsert(AceAddon.embeds[object], lib)
        end
    end

    AceAddon:EmbedLibraries(object)

    tinsert(self.initializequeue, object)
    return object
end

function AceAddon:GetAddon(name, silent)
    if not silent and not self.addons[name] then
        error(("Usage: GetAddon(name): 'name' - Cannot find an AceAddon '%s'."):format(tostring(name)), 2)
    end
    return self.addons[name]
end

function AceAddon:EmbedLibraries(addon)
    for _, lib in pairs(AceAddon.embeds[addon]) do
        Embed(addon, lib)
    end
end

function AceAddon:EnableAddon(addon)
    if type(addon) == "string" then addon = self:GetAddon(addon) end
    if self.statuses[addon.name] or not addon.enabledState then return false end

    for _, module in pairs(addon.orderedModules) do
        self:EnableAddon(module)
    end

    self.statuses[addon.name] = true

    safecall(addon.OnEnable, addon)

    if addon.modules then
        for name, module in pairs(addon.modules) do
            self:EnableAddon(module)
        end
    end

    return true
end

function AceAddon:DisableAddon(addon)
    if type(addon) == "string" then addon = self:GetAddon(addon) end
    if not self.statuses[addon.name] then return false end

    for _, module in pairs(addon.orderedModules) do
        self:DisableAddon(module)
    end

    self.statuses[addon.name] = nil

    safecall(addon.OnDisable, addon)

    return true
end

function AceAddon:InitializeAddon(addon)
    safecall(addon.OnInitialize, addon)

    -- Call OnEmbedInitialize for all embedded libraries
    local embeds = self.embeds[addon]
    if embeds then
        for i = 1, #embeds do
            local lib = LibStub:GetLibrary(embeds[i], true)
            if lib and lib.OnEmbedInitialize then
                safecall(lib.OnEmbedInitialize, lib, addon)
            end
        end
    end

    tinsert(self.enablequeue, addon)
end

function AceAddon:IterateAddons() return pairs(self.addons) end
function AceAddon:IterateEmbedsOnAddon(addon) return pairs(self.embeds[addon]) end

function AceAddon.NewModule(self, name, ...)
    if type(name) ~= "string" then error(("Usage: NewModule(name, [prototype, [lib, lib, lib, ...]]): 'name' - string expected got '%s'."):format(type(name)), 2) end
    if self.modules[name] then error(("Usage: NewModule(name, [prototype, [lib, lib, lib, ...]]): 'name' - Module '%s' already exists."):format(name), 2) end

    local object = {}
    object.name = name
    object.moduleName = name
    object.IsModule = true
    object.modules = {}
    object.orderedModules = {}
    object.defaultModuleState = true
    object.enabledState = self.defaultModuleState
    object.defaultModuleLibraries = {}

    for _, method in pairs(mixins) do
        object[method] = AceAddon[method]
    end

    setmetatable(object, {__tostring = AddonToString})

    local prototype = ...
    if type(prototype) == "table" then
        local mt = getmetatable(object)
        mt.__index = prototype
        setmetatable(object, mt)
    end

    for i = 1, select("#", ...) do
        local lib = select(i, ...)
        if type(lib) == "string" then
            Embed(object, lib)
            tinsert(AceAddon.embeds[object], lib)
        end
    end

    for _, lib in ipairs(self.defaultModuleLibraries) do
        Embed(object, lib)
        tinsert(AceAddon.embeds[object], lib)
    end

    if self.defaultModulePrototype then
        local mt = getmetatable(object)
        mt.__index = self.defaultModulePrototype
        setmetatable(object, mt)
    end

    self.modules[name] = object
    tinsert(self.orderedModules, object)

    return object
end

function AceAddon.GetModule(self, name, silent)
    if not self.modules[name] and not silent then
        error(("Usage: GetModule(name, silent): 'name' - Cannot find module '%s'."):format(tostring(name)), 2)
    end
    return self.modules[name]
end

function AceAddon.SetDefaultModuleState(self, state)
    self.defaultModuleState = state
end

function AceAddon.SetDefaultModuleLibraries(self, ...)
    for i = 1, select("#", ...) do
        tinsert(self.defaultModuleLibraries, (select(i, ...)))
    end
end

function AceAddon.SetDefaultModulePrototype(self, prototype)
    self.defaultModulePrototype = prototype
end

function AceAddon.IterateModules(self)
    return pairs(self.modules)
end

local function OnEvent(this, event, arg1)
    if event == "ADDON_LOADED" then
        for i, addon in ipairs(AceAddon.initializequeue) do
            if addon.name == arg1 or (IsAddOnLoaded and IsAddOnLoaded(addon.name)) or (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon.name)) then
                AceAddon:InitializeAddon(addon)
                tremove(AceAddon.initializequeue, i)
                break
            end
        end
    elseif event == "PLAYER_LOGIN" then
        for i, addon in ipairs(AceAddon.enablequeue) do
            AceAddon:EnableAddon(addon)
        end
        wipe(AceAddon.enablequeue)
    end
end

AceAddon.frame:UnregisterAllEvents()
AceAddon.frame:RegisterEvent("ADDON_LOADED")
AceAddon.frame:RegisterEvent("PLAYER_LOGIN")
AceAddon.frame:SetScript("OnEvent", OnEvent)

for name, addon in pairs(AceAddon.addons) do
    EmbedLibraries(addon)
end
