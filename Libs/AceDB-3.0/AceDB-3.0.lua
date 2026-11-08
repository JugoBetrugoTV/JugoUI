--- AceDB-3.0 manages saved variables.
-- @class file
-- @name AceDB-3.0

local MAJOR, MINOR = "AceDB-3.0", 28
local AceDB = LibStub:NewLibrary(MAJOR, MINOR)

if not AceDB then return end

local type, pairs, next, error = type, pairs, next, error
local setmetatable, rawset, rawget = setmetatable, rawset, rawget
local tinsert = table.insert

local CallbackHandler
local CallbackDummy = { Fire = function() end }

AceDB.db_registry = AceDB.db_registry or {}
AceDB.frame = AceDB.frame or CreateFrame("Frame")

local DBMethods = {}

local function copyTable(src, dest)
    if type(dest) ~= "table" then dest = {} end
    if type(src) == "table" then
        for k, v in pairs(src) do
            if type(v) == "table" then
                v = copyTable(v, dest[k])
            end
            dest[k] = v
        end
    end
    return dest
end

local function copyDefaults(dest, src)
    for k, v in pairs(src) do
        if k == "*" or k == "**" then
            if type(v) == "table" then
                setmetatable(dest, {
                    __index = function(t, key)
                        if key == nil then return nil end
                        if rawget(t, key) == nil then
                            rawset(t, key, {})
                            copyDefaults(t[key], v)
                        end
                        return rawget(t, key)
                    end
                })
            else
                setmetatable(dest, {
                    __index = function(t, key)
                        if key == nil then return nil end
                        if rawget(t, key) == nil then
                            rawset(t, key, v)
                        end
                        return rawget(t, key)
                    end
                })
            end
        elseif type(v) == "table" then
            if not rawget(dest, k) then rawset(dest, k, {}) end
            if type(dest[k]) == "table" then
                copyDefaults(dest[k], v)
            end
        else
            if rawget(dest, k) == nil then
                rawset(dest, k, v)
            end
        end
    end
end

local function removeDefaults(db, defaults)
    if not defaults or type(db) ~= "table" then return end

    for k, v in pairs(defaults) do
        if k == "*" or k == "**" then
            for key, value in pairs(db) do
                if type(v) == "table" then
                    removeDefaults(value, v)
                    if next(value) == nil then
                        db[key] = nil
                    end
                elseif value == v then
                    db[key] = nil
                end
            end
        elseif type(v) == "table" and type(db[k]) == "table" then
            removeDefaults(db[k], v)
            if next(db[k]) == nil then
                db[k] = nil
            end
        elseif db[k] == v then
            db[k] = nil
        end
    end
end

local function initSection(db, section, svstore, key, defaults)
    local sv = rawget(db, "sv")

    local tableCreated
    if not sv[svstore] then sv[svstore] = {} end
    if not sv[svstore][key] then
        sv[svstore][key] = {}
        tableCreated = true
    end

    local tbl = sv[svstore][key]

    if defaults then
        copyDefaults(tbl, defaults)
    end

    rawset(db, section, tbl)

    return tableCreated, tbl
end

local dbMethods = {
    profile = true,
    profiles = true,
    global = true,
    char = true,
    realm = true,
    class = true,
    race = true,
    faction = true,
    factionrealm = true,
    factionrealmregion = true,
    locale = true,
}

local function validateDefaults(defaults, keyTbl, offset)
    if not defaults then return end
    offset = offset or 0
    for k in pairs(defaults) do
        if not dbMethods[k] and k ~= "*" and k ~= "**" then
            error(("AceDB-3.0: Unknown key '%s' in defaults table."):format(k), 3 + offset)
        end
    end
end

function DBMethods:RegisterDefaults(defaults)
    if defaults and type(defaults) ~= "table" then
        error("Usage: db:RegisterDefaults(defaults): 'defaults' - table or nil expected.", 2)
    end

    validateDefaults(defaults, nil, 1)

    self.defaults = defaults

    for section, key in pairs(self.keys) do
        if defaults and defaults[section] then
            copyDefaults(self.sv[section][key], defaults[section])
        end
    end
end

function DBMethods:ResetProfile(noChildren, noCallbacks)
    local profile = self.profile

    for k, v in pairs(profile) do
        profile[k] = nil
    end

    if self.defaults and self.defaults.profile then
        copyDefaults(profile, self.defaults.profile)
    end

    if not noCallbacks then
        self.callbacks:Fire("OnProfileReset", self)
    end
end

function DBMethods:ResetDB(defaultProfile)
    local sv = self.sv
    for k, v in pairs(sv) do
        sv[k] = nil
    end

    local parent = self.parent

    initSection(self, "profile", "profiles", self.keys.profile, self.defaults and self.defaults.profile)
    initSection(self, "char", "char", self.keys.char, self.defaults and self.defaults.char)
    initSection(self, "realm", "realm", self.keys.realm, self.defaults and self.defaults.realm)
    initSection(self, "class", "class", self.keys.class, self.defaults and self.defaults.class)
    initSection(self, "race", "race", self.keys.race, self.defaults and self.defaults.race)
    initSection(self, "faction", "faction", self.keys.faction, self.defaults and self.defaults.faction)
    initSection(self, "factionrealm", "factionrealm", self.keys.factionrealm, self.defaults and self.defaults.factionrealm)
    initSection(self, "global", "global", true, self.defaults and self.defaults.global)

    self.callbacks:Fire("OnDatabaseReset", self)
    self.callbacks:Fire("OnProfileChanged", self, self.keys.profile)

    return self
end

function DBMethods:SetProfile(name)
    if type(name) ~= "string" then
        error("Usage: db:SetProfile(name): 'name' - string expected.", 2)
    end

    local oldProfile = self.keys.profile
    local defaults = self.defaults and self.defaults.profile

    if defaults then
        removeDefaults(self.profile, defaults)
    end

    self.keys.profile = name

    initSection(self, "profile", "profiles", name, defaults)

    self.callbacks:Fire("OnProfileChanged", self, name)
end

function DBMethods:GetProfiles(tbl)
    if tbl and type(tbl) ~= "table" then
        error("Usage: db:GetProfiles(tbl): 'tbl' - table or nil expected.", 2)
    end

    if not tbl then tbl = {} end

    local curProfile = self.keys.profile

    local i = 0
    for profileKey in pairs(self.profiles) do
        i = i + 1
        tbl[i] = profileKey
    end

    for j = #tbl, i + 1, -1 do
        tbl[j] = nil
    end

    return tbl, curProfile
end

function DBMethods:GetCurrentProfile()
    return self.keys.profile
end

function DBMethods:DeleteProfile(name, silent)
    if type(name) ~= "string" then
        error("Usage: db:DeleteProfile(name): 'name' - string expected.", 2)
    end

    if self.keys.profile == name then
        error("Usage: db:DeleteProfile(name): 'name' - Cannot delete the active profile.", 2)
    end

    if not self.profiles[name] and not silent then
        error(("Usage: db:DeleteProfile(name): 'name' - Profile '%s' does not exist."):format(name), 2)
    end

    self.profiles[name] = nil

    self.callbacks:Fire("OnProfileDeleted", self, name)
end

function DBMethods:CopyProfile(name, silent)
    if type(name) ~= "string" then
        error("Usage: db:CopyProfile(name): 'name' - string expected.", 2)
    end

    if not self.profiles[name] and not silent then
        error(("Usage: db:CopyProfile(name): 'name' - Profile '%s' does not exist."):format(name), 2)
    end

    local profile = self.profile
    local source = self.profiles[name]

    copyTable(source, profile)

    self.callbacks:Fire("OnProfileCopied", self, name)
end

function AceDB:New(tbl, defaults, defaultProfile)
    if type(tbl) == "string" then
        local name = tbl
        tbl = _G[name]
        if not tbl then
            tbl = {}
            _G[name] = tbl
        end
    end

    if type(tbl) ~= "table" then
        error("Usage: AceDB:New(tbl, defaults, defaultProfile): 'tbl' - table expected.", 2)
    end

    validateDefaults(defaults, nil, 1)

    if not CallbackHandler then
        CallbackHandler = LibStub:GetLibrary("CallbackHandler-1.0", true)
    end

    local db = setmetatable({}, {
        __index = function(t, section)
            return rawget(t, section)
        end
    })

    db.sv = tbl
    db.profiles = tbl.profiles or {}
    tbl.profiles = db.profiles

    local name, realm = UnitFullName("player")
    if not name or name == "" or name == "Unknown" then name = "Unknown" end
    if not realm or realm == "" then realm = GetRealmName() or "Unknown" end
    local region = GetCurrentRegion and GetCurrentRegion() or 1

    local charKey = name .. " - " .. realm
    local realmKey = realm
    local _, classKey = UnitClass("player")
    local _, raceKey = UnitRace("player")
    local factionKey = UnitFactionGroup("player")
    local factionRealmKey = factionKey .. " - " .. realm
    local factionRealmRegionKey = factionKey .. " - " .. realm .. " - " .. region
    local localeKey = GetLocale and GetLocale() or "enUS"

    defaultProfile = defaultProfile or charKey

    db.keys = {
        char = charKey,
        realm = realmKey,
        class = classKey,
        race = raceKey,
        faction = factionKey,
        factionrealm = factionRealmKey,
        factionrealmregion = factionRealmRegionKey,
        profile = tbl.profileKeys and tbl.profileKeys[charKey] or defaultProfile,
        locale = localeKey,
    }

    tbl.profileKeys = tbl.profileKeys or {}
    tbl.profileKeys[charKey] = db.keys.profile

    db.defaults = defaults or {}
    db.callbacks = CallbackHandler and CallbackHandler:New(db) or CallbackDummy

    initSection(db, "profile", "profiles", db.keys.profile, db.defaults.profile)
    initSection(db, "char", "char", db.keys.char, db.defaults.char)
    initSection(db, "realm", "realm", db.keys.realm, db.defaults.realm)
    initSection(db, "class", "class", db.keys.class, db.defaults.class)
    initSection(db, "race", "race", db.keys.race, db.defaults.race)
    initSection(db, "faction", "faction", db.keys.faction, db.defaults.faction)
    initSection(db, "factionrealm", "factionrealm", db.keys.factionrealm, db.defaults.factionrealm)
    initSection(db, "global", "global", true, db.defaults.global)

    for name, method in pairs(DBMethods) do
        db[name] = method
    end

    AceDB.db_registry[db] = true

    return db
end

function AceDB:GetDBOptions(db, ...)
    return db
end
