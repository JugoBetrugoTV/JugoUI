--- AceDBOptions-3.0 provides a pre-built profile options panel for AceDB-3.0.
-- @class file
-- @name AceDBOptions-3.0

local MAJOR, MINOR = "AceDBOptions-3.0", 15
local AceDBOptions = LibStub:NewLibrary(MAJOR, MINOR)

if not AceDBOptions then return end

AceDBOptions.optionTables = AceDBOptions.optionTables or {}
AceDBOptions.handlers = AceDBOptions.handlers or {}

local L = {
    choose = "Choose",
    choose_desc = "Choose a profile.",
    choose_sub = "Select a profile to use.",
    copy = "Copy From",
    copy_desc = "Copy settings from another profile.",
    current = "Current Profile:",
    default = "Default",
    delete = "Delete",
    delete_confirm = "Are you sure you want to delete the selected profile?",
    delete_desc = "Delete an unused profile.",
    delete_sub = "Delete a profile from the database.",
    intro = "You can change the active database profile, allowing you to have different settings for each character.",
    new = "New",
    new_sub = "Create a new empty profile.",
    reset = "Reset Profile",
    reset_desc = "Reset the current profile to its defaults.",
    reset_sub = "Reset the current profile to its defaults.",
    profiles = "Profiles",
    profiles_sub = "Manage Profiles",
}

local defaultProfiles
local tmpprofiles = {}

local function getProfileList(db, common, nocurrent)
    wipe(tmpprofiles)

    local curProfile = db:GetCurrentProfile()
    for i, v in pairs(db:GetProfiles(tmpprofiles)) do
        if not (nocurrent and curProfile == v) then
            tmpprofiles[v] = v
        end
    end

    if common and not tmpprofiles["Default"] then
        tmpprofiles["Default"] = "Default"
    end

    return tmpprofiles
end

local function OptionsHandlerFactory(db)
    local handler = {}

    function handler:GetProfiles()
        return getProfileList(db, true, nil)
    end

    function handler:GetCurrentProfile()
        return db:GetCurrentProfile()
    end

    function handler:SetProfile(key)
        db:SetProfile(key)
    end

    function handler:GetCopyProfiles()
        return getProfileList(db, true, true)
    end

    function handler:CopyProfile(key)
        db:CopyProfile(key)
    end

    function handler:GetDeleteProfiles()
        return getProfileList(db, nil, true)
    end

    function handler:DeleteProfile(key)
        db:DeleteProfile(key)
    end

    function handler:ResetProfile()
        db:ResetProfile()
    end

    return handler
end

function AceDBOptions:GetOptionsTable(db)
    local tbl = AceDBOptions.optionTables[db] or {
        type = "group",
        name = L.profiles,
        desc = L.profiles_sub,
        args = {
            intro = {
                order = 1,
                type = "description",
                name = L.intro,
            },
            current = {
                order = 10,
                type = "description",
                name = function()
                    return L.current .. " " .. db:GetCurrentProfile()
                end,
            },
            choose = {
                order = 20,
                type = "select",
                name = L.choose,
                desc = L.choose_desc,
                get = function()
                    return db:GetCurrentProfile()
                end,
                set = function(_, value)
                    db:SetProfile(value)
                end,
                values = function()
                    return getProfileList(db, true, nil)
                end,
            },
            new = {
                order = 30,
                type = "input",
                name = L.new,
                desc = L.new_sub,
                get = false,
                set = function(_, value)
                    db:SetProfile(value)
                end,
            },
            copy = {
                order = 40,
                type = "select",
                name = L.copy,
                desc = L.copy_desc,
                get = false,
                set = function(_, value)
                    db:CopyProfile(value)
                end,
                values = function()
                    return getProfileList(db, true, true)
                end,
                disabled = function() return not next(getProfileList(db, true, true)) end,
            },
            delete = {
                order = 50,
                type = "select",
                name = L.delete,
                desc = L.delete_desc,
                get = false,
                set = function(_, value)
                    db:DeleteProfile(value)
                end,
                values = function()
                    return getProfileList(db, nil, true)
                end,
                disabled = function() return not next(getProfileList(db, nil, true)) end,
                confirm = true,
                confirmText = L.delete_confirm,
            },
            reset = {
                order = 60,
                type = "execute",
                name = L.reset,
                desc = L.reset_desc,
                func = function()
                    db:ResetProfile()
                end,
                confirm = true,
                confirmText = L.reset_desc,
            },
        },
    }

    AceDBOptions.optionTables[db] = tbl
    return tbl
end
