-- JugoUI Spec profiles -- switch to a chosen profile automatically when the specialization changes.
--
-- The mapping (specID -> profile name) is stored per CHARACTER (db.char.specProfiles), not in the
-- profile: a profile switch must not change what the next switch does. Clients without
-- specializations (Classic Era, WoW Forever) simply have nothing to map.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local SpecProfiles = {}
JugoUI.SpecProfiles = SpecProfiles

-- specID -> profile name ("" or nil = leave the profile alone)
function SpecProfiles:Map()
    local char = JugoUI.db and JugoUI.db.char
    if not char then return {} end
    if type(char.specProfiles) ~= "table" then char.specProfiles = {} end
    return char.specProfiles
end

function SpecProfiles:Get(specID)
    local name = self:Map()[tonumber(specID) or specID]
    if type(name) ~= "string" or name == "" then return nil end
    return name
end

function SpecProfiles:Set(specID, name)
    local map = self:Map()
    if name == nil or name == "" then map[tonumber(specID) or specID] = nil else map[tonumber(specID) or specID] = name end
end

-- The specializations of this character: { { id, name, icon }, ... }
function SpecProfiles:Specs()
    local list = {}
    local count = (_G.GetNumSpecializations and _G.GetNumSpecializations()) or 0
    for i = 1, count do
        local id, name, _, icon = JugoUI.API.GetSpecializationInfo(i)
        if id then list[#list + 1] = { id = id, name = name or tostring(id), icon = icon } end
    end
    return list
end

function SpecProfiles:CurrentSpecID()
    local index = JugoUI.API.GetSpecialization()
    if not index then return nil end
    return (JugoUI.API.GetSpecializationInfo(index))
end

function SpecProfiles:ProfileExists(name)
    local db = JugoUI.db
    if not (db and db.GetProfiles) then return false end
    for _, p in ipairs(db:GetProfiles()) do
        if p == name then return true end
    end
    return false
end

-- Profile choices for a dropdown: leave alone + every profile that exists
function SpecProfiles:Choices()
    local list = { { value = "", label = "(Profil nicht wechseln)" } }
    local db = JugoUI.db
    if db and db.GetProfiles then
        local names = {}
        for _, p in ipairs(db:GetProfiles()) do names[#names + 1] = p end
        table.sort(names)
        for _, p in ipairs(names) do list[#list + 1] = { value = p, label = p } end
    end
    return list
end

-- Switch to the profile mapped to the current spec. Returns true when a switch happened.
function SpecProfiles:Apply()
    local db = JugoUI.db
    if not db then return false end
    local id = self:CurrentSpecID()
    local name = id and self:Get(id)
    if not name then return false end
    if db:GetCurrentProfile() == name then return false end
    if not self:ProfileExists(name) then return false end
    if InCombatLockdown and InCombatLockdown() then
        -- a profile switch re-lays-out secure frames: wait for the end of combat
        Util.AfterCombat("SpecProfiles.apply", function() SpecProfiles:Apply() end)
        return false
    end
    db:SetProfile(name)           -- fires OnProfileChanged: every module re-reads its settings
    Util.Print(JugoUI.TF and JugoUI.TF("Spezialisierung gewechselt: Profil \"%s\" geladen.", name) or ("Profile: " .. name))
    return true
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
    SpecProfiles:Apply()
end)

function SpecProfiles:Start()
    if self.started then return end
    self.started = true
    pcall(events.RegisterEvent, events, "PLAYER_SPECIALIZATION_CHANGED")
    -- the spec is known a moment after login
    if C_Timer and C_Timer.After then C_Timer.After(2, function() SpecProfiles:Apply() end) end
end
