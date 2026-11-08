-- JugoUI Database
-- Database initialization and management

local ADDON_NAME, JugoUI = ...

JugoUI.Database = {}
local Database = JugoUI.Database

-- Database structure version for migrations
local DB_VERSION = 1

-- Initialize database with defaults
function Database:Initialize()
    local AceDB = LibStub("AceDB-3.0")

    -- Create database with character-specific profiles
    -- Using "char" means each character gets its own profile by default (Character - Realm)
    JugoUI.db = AceDB:New("JugoUIDB", JugoUI.Defaults, "char")

    -- First install: seed a brand-new (empty) profile with the recommended
    -- DefaultProfile. AceDB only iterates EXPLICITLY-set keys, so next()==nil
    -- means a truly fresh profile (new char / after a full reset). Existing
    -- profiles are never touched. pcall-guarded so a bad table can't block login.
    if JugoUI.DefaultProfile and next(JugoUI.db.profile) == nil then
        pcall(function()
            for k, v in pairs(JugoUI.DefaultProfile) do
                JugoUI.db.profile[k] = JugoUI.Util.DeepCopy(v)
            end
        end)
    end

    -- Set up callbacks for profile changes
    JugoUI.db.RegisterCallback(self, "OnProfileChanged", "OnProfileChanged")
    JugoUI.db.RegisterCallback(self, "OnProfileCopied", "OnProfileChanged")
    JugoUI.db.RegisterCallback(self, "OnProfileReset", "OnProfileChanged")

    -- Check for database version and migrate if needed
    self:CheckVersion()

    JugoUI.Util.Debug("Database initialized")
end

-- Handle profile changes
function Database:OnProfileChanged()
    JugoUI.Util.Debug("Profile changed")

    -- Notify all modules of the profile change
    if JugoUI.Core and JugoUI.Core.UpdateAllModules then
        JugoUI.Core:UpdateAllModules()
    end
end

-- Check database version and run migrations if needed
function Database:CheckVersion()
    local db = JugoUI.db.global
    db.version = db.version or 0

    if db.version < DB_VERSION then
        self:RunMigrations(db.version, DB_VERSION)
        db.version = DB_VERSION
    end
end

-- Run database migrations
function Database:RunMigrations(fromVersion, toVersion)
    JugoUI.Util.Debug("Running migrations from", fromVersion, "to", toVersion)

    -- Add migration logic here as needed
    -- Example:
    -- if fromVersion < 1 then
    --     self:MigrateToV1()
    -- end
end

-- Get a setting value with optional default
function Database:Get(path, default)
    local db = JugoUI.db.profile
    local keys = JugoUI.Util.Split(path, ".")

    local value = db
    for _, key in ipairs(keys) do
        if type(value) ~= "table" then
            return default
        end
        value = value[key]
    end

    if value == nil then
        return default
    end

    return value
end

-- Set a setting value
function Database:Set(path, value)
    local db = JugoUI.db.profile
    local keys = JugoUI.Util.Split(path, ".")

    local current = db
    for i = 1, #keys - 1 do
        local key = keys[i]
        if type(current[key]) ~= "table" then
            current[key] = {}
        end
        current = current[key]
    end

    current[keys[#keys]] = value
end

-- Toggle a boolean setting
function Database:Toggle(path)
    local current = self:Get(path, false)
    self:Set(path, not current)
    return not current
end

-- Reset a section to defaults
function Database:ResetSection(section)
    local defaults = JugoUI.Defaults.profile[section]
    if defaults then
        JugoUI.db.profile[section] = JugoUI.Util.DeepCopy(defaults)
        JugoUI.Util.Print("Section '" .. section .. "' reset to defaults.")
    end
end

-- Reset entire profile to defaults
function Database:ResetProfile()
    JugoUI.db:ResetProfile()
    JugoUI.Util.Print(JugoUI.L["Settings reset to defaults."])
end

-- Export current profile as a string
function Database:Export()
    local profile = JugoUI.db.profile

    -- Simple serialization
    local serialized = ""
    local function serialize(tbl, indent)
        indent = indent or 0
        local prefix = string.rep("  ", indent)

        for k, v in pairs(tbl) do
            local keyStr = type(k) == "string" and k or ("[" .. k .. "]")

            if type(v) == "table" then
                serialized = serialized .. prefix .. keyStr .. " = {\n"
                serialize(v, indent + 1)
                serialized = serialized .. prefix .. "},\n"
            elseif type(v) == "string" then
                serialized = serialized .. prefix .. keyStr .. ' = "' .. v .. '",\n'
            elseif type(v) == "boolean" then
                serialized = serialized .. prefix .. keyStr .. " = " .. tostring(v) .. ",\n"
            else
                serialized = serialized .. prefix .. keyStr .. " = " .. tostring(v) .. ",\n"
            end
        end
    end

    serialized = "{\n"
    serialize(profile, 1)
    serialized = serialized .. "}"

    return serialized
end

-- Get character-specific database
function Database:GetCharDB()
    return JugoUICharDB or {}
end

-- Save character-specific data
function Database:SetCharDB(key, value)
    JugoUICharDB = JugoUICharDB or {}
    JugoUICharDB[key] = value
end
