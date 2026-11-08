--- AceConfigRegistry-3.0 handles registering options tables.
-- @class file
-- @name AceConfigRegistry-3.0

local MAJOR, MINOR = "AceConfigRegistry-3.0", 21
local AceConfigRegistry = LibStub:NewLibrary(MAJOR, MINOR)

if not AceConfigRegistry then return end

AceConfigRegistry.tables = AceConfigRegistry.tables or {}

local CallbackHandler = LibStub("CallbackHandler-1.0")

if not AceConfigRegistry.callbacks then
    AceConfigRegistry.callbacks = CallbackHandler:New(AceConfigRegistry)
end

local function validateOptions(options, name, errlvl)
    errlvl = (errlvl or 0) + 1
    if type(options) ~= "table" then
        error(MAJOR..": RegisterOptionsTable(name, options): 'options' - table expected.", errlvl)
    end
    if type(name) ~= "string" then
        error(MAJOR..": RegisterOptionsTable(name, options): 'name' - string expected.", errlvl)
    end
end

--- Register an options table.
-- @param appName The name of the addon
-- @param options The options table or a function that returns the options table
-- @param skipValidation Skip validation of the options table
function AceConfigRegistry:RegisterOptionsTable(appName, options, skipValidation)
    if not skipValidation then
        validateOptions(type(options) == "function" and options() or options, appName, 1)
    end

    self.tables[appName] = options
    self.callbacks:Fire("ConfigTableChange", appName)
end

--- Get an options table.
-- @param appName The name of the addon
-- @param uiType The type of UI ("cmd", "dialog", or "dropdown")
-- @param uiName The name of the UI element
function AceConfigRegistry:GetOptionsTable(appName, uiType, uiName)
    local options = self.tables[appName]
    if not options then
        return nil
    end

    if type(options) == "function" then
        options = options(uiType, uiName)
    end

    return options
end

--- Iterate over registered options tables.
function AceConfigRegistry:IterateOptionsTables()
    return pairs(self.tables)
end

--- Notify that an options table has changed.
-- @param appName The name of the addon
function AceConfigRegistry:NotifyChange(appName)
    self.callbacks:Fire("ConfigTableChange", appName)
end
