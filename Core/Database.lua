-- JugoUI Database
-- SavedVariables layer on top of AceDB-3.0.
--
-- Compatibility contract (do not break): the SavedVariable is still `JugoUIDB`
-- with one profile per character ("Name - Realm"), and every profile key keeps
-- its name and meaning. Existing profiles are therefore picked up unchanged.
-- Schema changes go through the numbered migrations below -- never edit saved
-- data anywhere else.

local ADDON_NAME, JugoUI = ...

JugoUI.Database = {}
local Database = JugoUI.Database

local type, pairs, ipairs, next, tostring = type, pairs, ipairs, next, tostring
local sort, tconcat = table.sort, table.concat

-- Bump when adding a migration. The version is stored PER PROFILE
-- (profile._schema) because profiles can be copied/switched between characters
-- and may be older than the one currently loaded.
local DB_VERSION = 2

-- ---------------------------------------------------------------------------
-- migrations: [n] upgrades a profile from schema n-1 to n
-- ---------------------------------------------------------------------------
local migrations = {}

-- v2: some old profiles stored a bare boolean for a module section
--     (`profile.chat = true`) where the code now expects a table
--     (`profile.chat.enabled`). Convert those, but only for keys that really are
--     module sections (their default is a table), so unrelated flags such as
--     `_accentGreenV1 = true` stay untouched.
migrations[2] = function(profile)
    -- a section is one of JugoUI.Defaults' tables or the profile section of a module
    local sections = {}
    for key, value in pairs(JugoUI.Defaults and JugoUI.Defaults.profile or {}) do
        if type(value) == "table" then sections[key] = true end
    end
    for name, module in pairs(JugoUI.Core and JugoUI.Core.modules or {}) do
        sections[module.dbKey or name:lower()] = true
    end
    for key, value in pairs(profile) do
        if type(value) == "boolean" and sections[key] then
            profile[key] = { enabled = value }
        end
    end
end

function Database:Migrate(profile)
    if type(profile) ~= "table" then return end
    local from = profile._schema or 0
    if from >= DB_VERSION then return end

    for version = from + 1, DB_VERSION do
        local step = migrations[version]
        if step then
            local ok, err = pcall(step, profile)
            if not ok then
                -- Keep the profile usable and report; do not stamp the failed
                -- version so the step is retried next login.
                JugoUI.Util.Error("DB migration to v" .. version .. " failed:", err)
                return
            end
        end
        profile._schema = version
    end
    JugoUI.Util.Debug("Profile migrated", from, "->", DB_VERSION)
end

-- ---------------------------------------------------------------------------
-- initialisation
-- ---------------------------------------------------------------------------

-- Is there no saved profile for this character yet? Looked up in the raw SavedVariable
-- BEFORE AceDB runs: AceDB copies the defaults into the profile table, so a profile can
-- never be recognised as new from its contents afterwards.
local function IsNewProfile()
    local sv = _G.JugoUIDB
    if type(sv) ~= "table" then return true end
    local name, realm = UnitFullName("player")
    if not realm or realm == "" then realm = GetRealmName() or "Unknown" end
    local profileName = sv.profileKeys and sv.profileKeys[(name or "Unknown") .. " - " .. realm]
    if not profileName then return true end
    local saved = sv.profiles and sv.profiles[profileName]
    return type(saved) ~= "table" or next(saved) == nil
end

-- Copy the seed into the profile value by value: a section of the seed must not replace
-- a whole section of the defaults (positions, sizes ...), only override its keys.
local function MergeSeed(dest, seed)
    for key, value in pairs(seed) do
        if type(value) == "table" and type(dest[key]) == "table" then
            MergeSeed(dest[key], value)
        else
            dest[key] = JugoUI.Util.DeepCopy(value)
        end
    end
end

function Database:Initialize()
    local AceDB = LibStub("AceDB-3.0")
    local isNew = IsNewProfile()

    -- "char": every character gets its own profile by default.
    JugoUI.db = AceDB:New("JugoUIDB", JugoUI.Defaults, "char")
    JugoUICharDB = JugoUICharDB or {}

    -- A character without a saved profile starts from the recommended DefaultProfile,
    -- once. Existing profiles are never touched.
    if isNew and JugoUI.DefaultProfile then
        local ok, err = pcall(MergeSeed, JugoUI.db.profile, JugoUI.DefaultProfile)
        if not ok then JugoUI.Util.Error("DefaultProfile could not be applied:", err) end
        -- A seeded profile is already current: skip migrations.
        JugoUI.db.profile._schema = DB_VERSION
    end

    self:Migrate(JugoUI.db.profile)

    JugoUI.db.RegisterCallback(self, "OnProfileChanged", "OnProfileChanged")
    JugoUI.db.RegisterCallback(self, "OnProfileCopied", "OnProfileChanged")
    JugoUI.db.RegisterCallback(self, "OnProfileReset", "OnProfileChanged")

    JugoUI.Util.Debug("Database initialized")
end

function Database:OnProfileChanged()
    if JugoUI.Visibility then JugoUI.Visibility:Refresh() end   -- the rules belong to the profile
    self:Migrate(JugoUI.db.profile)

    local core = JugoUI.Core
    if core then
        core:UpdateAllModules()
        core:SendMessage("JUGOUI_PROFILE_CHANGED")
    end
end

-- ---------------------------------------------------------------------------
-- path access: Database:Get("chat.fontSize", 12)
-- ---------------------------------------------------------------------------

local function SplitPath(path)
    local keys = {}
    for part in tostring(path):gmatch("[^%.]+") do keys[#keys + 1] = part end
    return keys
end

function Database:Get(path, default)
    local value = JugoUI.db and JugoUI.db.profile
    for _, key in ipairs(SplitPath(path)) do
        if type(value) ~= "table" then return default end
        value = value[key]
    end
    if value == nil then return default end
    return value
end

function Database:Set(path, value)
    local current = JugoUI.db and JugoUI.db.profile
    if not current then return false end

    local keys = SplitPath(path)
    if #keys == 0 then return false end

    for i = 1, #keys - 1 do
        local key = keys[i]
        if type(current[key]) ~= "table" then current[key] = {} end
        current = current[key]
    end
    current[keys[#keys]] = value
    return true
end

function Database:Toggle(path)
    local new = not self:Get(path, false)
    self:Set(path, new)
    return new
end

-- ---------------------------------------------------------------------------
-- reset
-- ---------------------------------------------------------------------------

function Database:ResetSection(section)
    -- the section goes back to JugoUI.Defaults; without an entry there the saved values
    -- are dropped, which leaves the module's own defaults
    local defaults = JugoUI.Defaults and JugoUI.Defaults.profile[section]
    JugoUI.db.profile[section] = defaults and JugoUI.Util.DeepCopy(defaults) or nil
    JugoUI.Util.Print("Section '" .. section .. "' reset to defaults.")
    return true
end

function Database:ResetProfile()
    JugoUI.db:ResetProfile()   -- fires OnProfileReset -> OnProfileChanged
    JugoUI.Util.Print("Einstellungen auf Standard zurückgesetzt.")
end

-- ---------------------------------------------------------------------------
-- export (human readable Lua-style dump of the current profile)
-- ---------------------------------------------------------------------------

local function SortedKeys(tbl)
    local keys = {}
    for k in pairs(tbl) do keys[#keys + 1] = k end
    sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta < tb end        -- numbers before strings
        return a < b
    end)
    return keys
end

local function Serialize(value, indent, out)
    local t = type(value)
    if t == "table" then
        out[#out + 1] = "{\n"
        local pad = ("  "):rep(indent + 1)
        for _, k in ipairs(SortedKeys(value)) do
            local key = type(k) == "string" and ("[%q]"):format(k) or ("[" .. tostring(k) .. "]")
            out[#out + 1] = pad .. key .. " = "
            Serialize(value[k], indent + 1, out)
            out[#out + 1] = ",\n"
        end
        out[#out + 1] = ("  "):rep(indent) .. "}"
    elseif t == "string" then
        out[#out + 1] = ("%q"):format(value)
    else
        out[#out + 1] = tostring(value)   -- number / boolean
    end
end

function Database:Export()
    local out = {}
    Serialize(JugoUI.db.profile, 0, out)
    return tconcat(out)
end

-- ---------------------------------------------------------------------------
-- per-character data (SavedVariablesPerCharacter: JugoUICharDB)
-- ---------------------------------------------------------------------------

function Database:GetCharDB()
    JugoUICharDB = JugoUICharDB or {}
    return JugoUICharDB
end

function Database:SetCharDB(key, value)
    self:GetCharDB()[key] = value
end
