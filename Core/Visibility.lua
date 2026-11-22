-- JugoUI Visibility -- per-element rules: WHEN is an element of the UI shown?
--
-- Every element (the player frame, the chat, the minimap ...) has one rule in the profile
-- (profile.visibility.<key> = "combat" | "outofcombat" | "target" | "combattarget" | "group" |
-- "instance" | "dismounted"; nothing or "always" = no rule). While its condition is false the
-- element fades to a low alpha (default 0) and comes back when the condition turns true or the
-- mouse is over it.
--
-- Only ALPHA is ever touched: SetAlpha is allowed on any frame at any time (also in combat, also on
-- secure unit frames), unlike Show / Hide / SetPoint. Nothing is hooked, nothing is written into a
-- Blizzard table. A light poll (5x per second, running only while a rule is active) corrects frames
-- whose own module resets their alpha.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local Vis = {}
JugoUI.Visibility = Vis

local POLL = 0.2
local ipairs, pairs, type, next, pcall = ipairs, pairs, type, next, pcall

-- ---- conditions -------------------------------------------------------------------------------
local function InCombat()
    return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) or false
end

local function Conditions()
    local combat = InCombat() and true or false
    local instanceType = "none"
    if IsInInstance then
        local _, t = IsInInstance()
        instanceType = t or "none"
    end
    return {
        combat = combat,
        outofcombat = not combat,
        target = (UnitExists and UnitExists("target")) and true or false,
        group = (IsInGroup and IsInGroup()) and true or false,
        instance = instanceType ~= "none",
        dismounted = not (IsMounted and IsMounted()),
    }
end
Vis.Conditions = Conditions

-- a mode is shown when ANY of its conditions is true
local MODES = {
    combat       = { "combat" },
    outofcombat  = { "outofcombat" },
    target       = { "target" },
    combattarget = { "combat", "target" },
    group        = { "group" },
    instance     = { "instance" },
    dismounted   = { "dismounted" },
}

-- the choices the settings panel offers (value, label)
Vis.CHOICES = {
    { value = "always",       label = "Immer" },
    { value = "combat",       label = "Nur im Kampf" },
    { value = "outofcombat",  label = "Nur außerhalb des Kampfes" },
    { value = "target",       label = "Nur mit Ziel" },
    { value = "combattarget", label = "Im Kampf oder mit Ziel" },
    { value = "group",        label = "Nur in einer Gruppe" },
    { value = "instance",     label = "Nur in Instanzen" },
    { value = "dismounted",   label = "Nicht auf dem Reittier" },
}

function Vis.ModeVisible(mode, cond)
    if mode == nil or mode == "always" then return true end
    local list = MODES[mode]
    if not list then return true end          -- an unknown value from a hand-edited file: no rule
    for _, name in ipairs(list) do
        if cond[name] then return true end
    end
    return false
end

-- ---- elements -----------------------------------------------------------------------------------
local function UnitFrames(units)
    return function()
        local list, m = {}, JugoUI.UnitFrames
        if m and m.frames then
            for _, unit in ipairs(units) do
                if m.frames[unit] then list[#list + 1] = m.frames[unit] end
            end
        end
        return list
    end
end

local function Fields(module, ...)
    local names = { ... }
    return function()
        local list, m = {}, JugoUI[module]
        if m then
            for _, key in ipairs(names) do
                if m[key] then list[#list + 1] = m[key] end
            end
        end
        return list
    end
end

local function BuffFrames()
    local list, pb = {}, JugoUI.PlayerBuffs
    if pb and pb.ContainerOf then
        for _, kind in ipairs({ "buff", "debuff" }) do
            local ok, c = pcall(pb.ContainerOf, pb, kind)
            if ok and c then list[#list + 1] = c end
        end
    end
    if #list == 0 then                          -- Blizzard's own frames, when our renderer is off
        if _G.BuffFrame then list[#list + 1] = _G.BuffFrame end
        if _G.DebuffFrame then list[#list + 1] = _G.DebuffFrame end
    end
    return list
end

-- key, label, frame getter. Keys are also the profile keys: no dots, no spaces.
Vis.elements = {
    { key = "uf_player",  name = "Spieler-Frame",    frames = UnitFrames({ "player" }) },
    { key = "uf_target",  name = "Ziel-Frame",       frames = UnitFrames({ "target" }) },
    { key = "uf_focus",   name = "Fokus-Frame",      frames = UnitFrames({ "focus" }) },
    { key = "uf_other",   name = "Pet, Ziel-des-Ziels, Boss", frames = UnitFrames({ "pet", "targettarget", "focustarget",
                                                                                      "boss1", "boss2", "boss3", "boss4", "boss5" }) },
    { key = "raid",       name = "Raid-/Gruppen-Frames", frames = Fields("RaidFrames", "container") },
    { key = "buffs",      name = "Buffs & Debuffs",  frames = BuffFrames },
    { key = "chat",       name = "Chat",             frames = Fields("Chat", "win") },
    { key = "minimap",    name = "Minimap",          frames = function() return _G.Minimap and { _G.Minimap } or {} end },
    { key = "databar",    name = "Datenleiste",      frames = Fields("DataBar", "bar") },
    { key = "cdm",        name = "Cooldown-Manager", frames = function()
        local m = JugoUI.CooldownSkin
        return m and m.Frames and m:Frames() or {}
    end },
    { key = "objectives", name = "Ziel-Tracker (Quests)", frames = function() return _G.ObjectiveTrackerFrame and { _G.ObjectiveTrackerFrame } or {} end },
}
Vis.byKey = {}
for _, e in ipairs(Vis.elements) do Vis.byKey[e.key] = e end

-- ---- settings -------------------------------------------------------------------------------------
local function Section()
    local profile = JugoUI.db and JugoUI.db.profile
    local s = profile and profile.visibility
    if type(s) ~= "table" then return nil end
    return s
end

function Vis.Option(key, default)
    local s = Section()
    local v = s and s[key]
    if v == nil then return default end
    return v
end

function Vis.Mode(key)
    local v = Vis.Option(key, "always")
    if type(v) ~= "string" then return "always" end
    return v
end

local function HiddenAlpha()
    local v = tonumber(Vis.Option("hiddenAlpha", 0)) or 0
    return math.max(0, math.min(0.5, v / 100))      -- stored as a percent, 0 .. 50
end

local function FadeTime()
    local v = tonumber(Vis.Option("fade", 0.2)) or 0
    return math.max(0, math.min(1, v))
end

-- ---- applying -------------------------------------------------------------------------------------
local managed = setmetatable({}, { __mode = "k" })   -- frame -> true while a rule drives its alpha
local target = setmetatable({}, { __mode = "k" })    -- frame -> the alpha it is fading to
local fading = {}                                    -- frames still on their way (strong refs, short lived)

local driver = CreateFrame("Frame")
local acc, anim = 0, false

local function Fade(frame, to)
    local seconds = FadeTime()
    if seconds <= 0 then
        target[frame] = nil
        fading[frame] = nil
        frame:SetAlpha(to)
        return
    end
    if target[frame] == to then return end
    target[frame] = to
    fading[frame] = true
    anim = true
end

local function Step(elapsed)
    local seconds = FadeTime()
    local step = seconds > 0 and (elapsed / seconds) or 1
    for frame in pairs(fading) do
        local to = target[frame]
        if to == nil then
            fading[frame] = nil
        else
            local cur = frame:GetAlpha() or 1
            local diff = to - cur
            if math.abs(diff) <= step then
                frame:SetAlpha(to)
                fading[frame] = nil
                target[frame] = nil
            else
                frame:SetAlpha(cur + (diff > 0 and step or -step))
            end
        end
    end
    if next(fading) == nil then anim = false end
end

local function MouseOver(frames)
    for _, f in ipairs(frames) do
        if f.IsMouseOver and f:IsMouseOver() then return true end
    end
    return false
end

-- One evaluation of every element. Returns true while at least one rule is active.
function Vis:Tick()
    local cond = Conditions()
    local hidden = HiddenAlpha()
    local reveal = Vis.Option("mouseover", true) ~= false
    local active = false
    for _, e in ipairs(self.elements) do
        local mode = Vis.Mode(e.key)
        local ok, frames = pcall(e.frames)
        if not (ok and type(frames) == "table") then frames = {} end
        if mode == "always" or not MODES[mode] then
            -- no rule (any more): hand the frames back
            for _, f in ipairs(frames) do
                if managed[f] then
                    managed[f] = nil
                    target[f] = nil
                    fading[f] = nil
                    f:SetAlpha(1)
                end
            end
        else
            active = true
            local visible = Vis.ModeVisible(mode, cond)
            if not visible and reveal and MouseOver(frames) then visible = true end
            for _, f in ipairs(frames) do
                managed[f] = true
                Fade(f, visible and 1 or hidden)
            end
        end
    end
    return active
end

function Vis:Refresh()
    if not self.started then return end
    local active = self:Tick()
    driver:SetShown(active or anim)
end

driver:SetScript("OnUpdate", function(_, elapsed)
    if anim then Step(elapsed) end
    acc = acc + elapsed
    if acc >= POLL then
        acc = 0
        local active = Vis:Tick()
        if not active and not anim then driver:Hide() end
    end
end)
driver:Hide()

local EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE",
                 "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_UPDATE_RESTING" }
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function() Vis:Refresh() end)

function Vis:Start()
    if self.started then return end
    self.started = true
    for _, event in ipairs(EVENTS) do
        if JugoUI.RegEvent then JugoUI.RegEvent(events, event) else pcall(events.RegisterEvent, events, event) end
    end
    self:Refresh()
    -- frames of other modules appear a moment later
    if C_Timer and C_Timer.After then C_Timer.After(1.5, function() Vis:Refresh() end) end
end

-- Test / debug helper: forget everything (frames are handed back by the next Tick with no rule).
function Vis:Reset()
    for f in pairs(managed) do f:SetAlpha(1) end
    wipe(managed); wipe(target); wipe(fading)
    anim = false
end
