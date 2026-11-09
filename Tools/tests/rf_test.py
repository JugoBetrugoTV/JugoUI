"""Behavioural tests: RaidFrames (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["RaidFrames/RaidFrames"]', head, count=1, flags=re.S)
head = head.replace('"Core/Core.lua"]', '"Core/Core.lua", "Core/Skin.lua"]', 1)

STUBS = r'''
lua.execute(r"""
local noop = function() end
local FM = getmetatable(UIParent)

function FM.SetPoint(s, p, rel, rp, x, y)
  s.__plist = s.__plist or {}
  for i, e in ipairs(s.__plist) do if e[1] == p then table.remove(s.__plist, i); break end end
  table.insert(s.__plist, { p, rel, rp, x, y })
  s.__points[p] = { p, rel, rp, x, y }; s.__lastPoint = { p, rel, rp, x, y }
end
function FM.ClearAllPoints(s) s.__points = {}; s.__plist = {} end
function FM.GetNumPoints(s) return #(s.__plist or {}) end
function FM.GetPoint(s, i)
  local e = (s.__plist and s.__plist[i or 1]) or s.__lastPoint or { "CENTER", nil, "CENTER", 0, 0 }
  return e[1], e[2], e[3] or e[1], e[4] or 0, e[5] or 0
end
function FM.RegisterUnitEvent(s, e, ...) s.__events[e] = true; s.__unitFilter = s.__unitFilter or {}; s.__unitFilter[e] = ... end
function FM.GetParent(s) return s.__parent end
function FM.SetParent(s, p) s.__parent = p end
function FM.IsProtected(s) return s.__protected or false end
function FM.GetName(s) return s.__name end
function FM.SetFrameStrata(s, v) s.__strata = v end
function FM.GetFrameLevel(s) return s.__level or 1 end
function FM.SetFrameLevel(s, v) s.__level = v end
function FM.SetFont(s, p, z, f) s.__font = { p, z, f } end
function FM.SetTextColor(s, r, g, b, a) s.__tc = { r, g, b, a } end
function FM.SetVertexColor(s, r, g, b, a) s.__vc = { r, g, b, a } end
function FM.SetColorTexture(s, r, g, b, a) s.__ct = { r, g, b, a } end
function FM.SetBackdropColor(s, r, g, b, a) s.__bd = { r, g, b, a } end
function FM.SetBackdropBorderColor(s, r, g, b, a) s.__bdb = { r, g, b, a } end
function FM.SetAttribute(s, k, v) s.__attr = s.__attr or {}; s.__attr[k] = v end
function FM.SetShown(s, v) s.__shown = v and true or false end
function FM.SetTexCoord(s, ...) s.__tex8 = { ... } end
function FM.SetCooldown(s, a, b) s.__cd = { a, b } end
function FM.Clear(s) s.__cleared = true end
function FM.SetMinMaxValues(s, a, b) s.__min, s.__max = a, b end
function FM.GetHeight(s) return s.__h end

local baseCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
  local f = baseCreate(kind, name, parent, template)
  f.__parent = parent
  if kind == "StatusBar" then
    f.SetStatusBarTexture = function(s, t) s.__st = t end
    f.SetStatusBarColor = function(s, r, g, b) s.__sc = { r, g, b } end
    f.GetStatusBarTexture = function(s) s.__sbt = s.__sbt or s:CreateTexture(); return s.__sbt end
  end
  return f
end
_G.JugoUICharDB = {}
_G.hooksecurefunc = function(a, b, c)
  local t, name, fn = a, b, c
  if type(a) == "string" then t, name, fn = _G, a, b end
  local orig = t[name]
  t[name] = function(...) local r = orig and orig(...); fn(...); return r end
end

-- roster -------------------------------------------------------------------------------------------
__units, __raid, __group = {}, false, false
local function mk(name, class, role) return { name = name, class = class, hp = 800, hpmax = 1000, power = 40, powermax = 100, role = role or "DAMAGER", online = true } end
__units.player = mk("Me", "PRIEST", "HEALER")
_G.UnitExists = function(u) return __units[u] ~= nil end
_G.UnitName = function(u) return __units[u] and __units[u].name end
_G.UnitIsPlayer = function(u) return __units[u] ~= nil and not __units[u].npc end
_G.UnitClass = function(u) local x = __units[u]; if not x then return nil end return x.class, x.class, 1 end
_G.UnitHealth = function(u) return __units[u] and __units[u].hp or 0 end
_G.UnitHealthMax = function(u) return __units[u] and __units[u].hpmax or 0 end
_G.UnitPower = function(u) return __units[u] and __units[u].power or 0 end
_G.UnitPowerMax = function(u) return __units[u] and __units[u].powermax or 0 end
_G.UnitPowerType = function(u) return "MANA", "MANA" end
_G.PowerBarColor = { MANA = { r = 0, g = 0, b = 1 } }
_G.UnitIsUnit = function(a, b) return a == b or (__same and __same[a .. b]) or false end
_G.UnitGroupRolesAssigned = function(u) return __units[u] and __units[u].role or "NONE" end
_G.UnitIsGroupLeader = function(u) return __units[u] and __units[u].leader or false end
_G.UnitIsGroupAssistant = function(u) return __units[u] and __units[u].assist or false end
_G.GetPartyAssignment = function(kind, u) return __units[u] and __units[u][kind] or false end
_G.GetRaidTargetIndex = function(u) return __units[u] and __units[u].mark end
_G.SetRaidTargetIconTexture = function(tex, i) tex.__mark = i end
_G.UnitThreatSituation = function(u) return __units[u] and __units[u].threat end
_G.GetThreatStatusColor = function(s) return 1, 0.5, 0 end
_G.UnitIsDead = function(u) return __units[u] and __units[u].dead or false end
_G.UnitIsGhost = function() return false end
_G.UnitIsConnected = function(u) return not (__units[u] and __units[u].offline) end
_G.UnitInRange = function(u) return not (__units[u] and __units[u].far), true end
_G.UnitHealthMissing = function(u) return (__units[u].hpmax - __units[u].hp) end
_G.UnitHasIncomingResurrection = function(u) return __units[u] and __units[u].rez or false end
_G.IsInRaid = function() return __raid end
_G.IsInGroup = function() return __group end
_G.GetRaidRosterInfo = function(i) local u = __units["raid" .. i]; if not u then return nil end return u.name, 0, u.subgroup or 1 end
_G.GetNumGroupMembers = function() return 1 end
_G.UnitGetIncomingHeals = function(u) return __units[u] and __units[u].incoming or 0 end
_G.UnitGetTotalAbsorbs = function(u) return __units[u] and __units[u].absorb or 0 end
_G.UnitGetTotalHealAbsorbs = function() return 0 end
_G.UnitIsUnit = _G.UnitIsUnit

__auras = {}      -- unit -> { raid = {}, cc = {}, debuffs = {}, buffs = {} }
_G.C_UnitAuras = {
  GetUnitAuras = function(u, filter)
    local a = __auras[u] or {}
    if filter == "HARMFUL|RAID" then return a.raid or {} end
    if filter == "HARMFUL|CROWD_CONTROL" then return a.cc or {} end
    return {}
  end,
  GetDebuffDataByIndex = function(u, i) return ((__auras[u] or {}).debuffs or {})[i] end,
  GetBuffDataByIndex = function(u, i) return ((__auras[u] or {}).buffs or {})[i] end,
}
_G.DebuffTypeColor = { Magic = { r = 0.2, g = 0.6, b = 1 } }

-- Blizzard compact frames
for _, n in ipairs({ "CompactRaidFrameContainer", "CompactRaidFrameManager", "PartyFrame" }) do
  local f = CreateFrame("Frame", n, UIParent)
end
_G.CompactRaidFrameManager_UpdateShown = function(f) end
""")
'''
head = head.replace("for m in MODULES:", STUBS + "\nfor m in MODULES:", 1)

TESTS = r'''
print("running tests", flush=True)
lua.execute(r"""
local J = JugoUI
local fails, passes = 0, 0
local function step(n) io.stdout:write(n, string.char(10)); io.stdout:flush() end
local function check(name, cond, extra)
  if cond then passes = passes + 1 else fails = fails + 1; io.stdout:write("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or ""), string.char(10)); io.stdout:flush() end
end
local function flush() for i = 1, 4 do local q = __timers; __timers = {}; for _, fn in ipairs(q) do fn() end end end
local function fire(event, ...)
  for _, f in ipairs(__frames) do
    if f.__events[event] and f.__scripts.OnEvent and not f.__unitFilter then f.__scripts.OnEvent(f, event, ...) end
  end
end
local function fireUnit(event, unit)
  for _, f in ipairs(__frames) do
    if f.__events[event] and f.__unitFilter and f.__unitFilter[event] == unit and f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, unit) end
  end
end
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]); __errors = {} end
local function endCombat() __combat = false; fire("PLAYER_REGEN_ENABLED") end

local Core = J.Core
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local S, P = Core.moduleStatus, J.db.profile
local RF = J.RaidFrames

-- ============================================================================ default: Blizzard mode
step("== default (Blizzard mode)")
check("migration flags set, module off by default", P.raidframes._blizzModeV1 == true and P.raidframes._auraFilterV3 == true and P.raidframes.enabled == false and P.raidframes.hideBlizzard == false)
check("off: nothing built, Blizzard's frames untouched", S.RaidFrames == false and not RF.built and CompactRaidFrameContainer.__alpha == 1)
RF:Unlock(); check("unlock does nothing while off", RF.anchor == nil)

-- ============================================================================ enable
step("== enable")
P.raidframes.enabled = true; P.raidframes.hideBlizzard = true
RF:ApplySettings()
check("live, 5 party + 40 raid frames, anchor + container", S.RaidFrames and RF.live and #RF.partyFrames == 5 and #RF.raidFrames == 40 and RF.anchor and RF.container)
check("frames are secure unit buttons with click casting", RF.raidFrames[3].__attr.unit == "raid3" and RF.raidFrames[3].__attr.type1 == "target" and RF.raidFrames[3].__attr.type2 == "togglemenu" and ClickCastFrames[RF.raidFrames[3]])
check("solo: nothing shown", not RF.partyFrames[1]:IsShown())
check("Blizzard's frames faded out", CompactRaidFrameContainer.__alpha == 0 and CompactRaidFrameManager.__alpha == 0 and PartyFrame.__alpha == 0)
CompactRaidFrameManager:SetAlpha(1); CompactRaidFrameManager_UpdateShown(CompactRaidFrameManager)
check("and kept faded when Blizzard shows the manager again", CompactRaidFrameManager.__alpha == 0)
noErrors("enable")

-- ============================================================================ party
step("== party")
__group = true
__units.party1 = { name = "Tanky", class = "WARRIOR", hp = 500, hpmax = 1000, power = 10, powermax = 100, role = "TANK", leader = true, mark = 8, MAINTANK = true, online = true }
__units.party2 = { name = "Dps", class = "MAGE", hp = 1000, hpmax = 1000, power = 90, powermax = 100, role = "DAMAGER", online = true }
fire("GROUP_ROSTER_UPDATE")
local f1, f2, f3 = RF.partyFrames[1], RF.partyFrames[2], RF.partyFrames[3]
check("three party frames, bound to player / party1 / party2", f1:IsShown() and f2:IsShown() and f3:IsShown() and not RF.partyFrames[4]:IsShown()
  and f1.__attr.unit == "player" and f2.__attr.unit == "party1" and f3.unit == "party2")
check("laid out downwards", f2.__points.TOPLEFT[2] == RF.anchor and f2.__points.TOPLEFT[5] == -(46 + 2) and f3.__points.TOPLEFT[5] == -96 and f1.__points.TOPLEFT[5] == 0, f2.__points.TOPLEFT[5])
check("each frame hears only its own unit", f2.events.__unitFilter.UNIT_HEALTH == "party1" and f3.events.__unitFilter.UNIT_AURA == "party2" and f1.events.__unitFilter.UNIT_HEALTH == "player")
check("name, health, text", f2.name.__text == "Tanky" and f2.health.__value == 500 and f2.health.__max == 1000 and f2.healthText.__text:find("50", 1, true) ~= nil, f2.healthText.__text)
check("class colour", f2.health.__sc[1] == 0.78 and f2.name.__tc[1] == 0.78)
check("power bar", f2.power:IsShown() and f2.power.__value == 10 and f2.power.__sc[3] == 1)
check("indicators: role, leader, main tank, raid target", f2.roleIcon:IsShown() and f2.roleIcon.__tex8[1] == 0 and f2.leaderIcon:IsShown() and f2.tankIcon:IsShown() and f2.raidTarget:IsShown() and f2.raidTarget.__mark == 8)
check("no indicators for a plain dps", f3.roleIcon:IsShown() and not f3.leaderIcon:IsShown() and not f3.tankIcon:IsShown() and not f3.raidTarget:IsShown())
__units.party1.hp = 250; fireUnit("UNIT_HEALTH", "party1")
check("health event updates just that frame", f2.health.__value == 250 and f3.health.__value == 1000)
__units.party1.hp = "SECRET"; fireUnit("UNIT_HEALTH", "party1")
check("secret health: bar takes it, no crash", f2.health.__value == "SECRET")
__units.party1.hp = 1000
P.raidframes.healthTextMode = "DEFICIT"; __units.party1.hp = 400; RF:UpdateText(f2)
check("deficit text", f2.healthText.__text == "-600" or f2.healthText.__text == "-0.6K" or f2.healthText.__text:sub(1, 1) == "-", f2.healthText.__text)
P.raidframes.healthTextMode = "BOTH"; RF:UpdateText(f2); check("both", f2.healthText.__text:find("/", 1, true) ~= nil)
P.raidframes.healthTextMode = "NONE"; RF:UpdateText(f2); check("none", f2.healthText.__text == "")
P.raidframes.healthTextMode = "PERCENT"
__units.party1.hp = 1000
-- status
__units.party2.dead = true; fireUnit("UNIT_HEALTH", "party2")
check("dead", f3.deadText:IsShown() and f3.deadText.__text == "DEAD")
__units.party2.dead = false; __units.party2.offline = true; fireUnit("UNIT_CONNECTION", "party2")
check("offline", f3.deadText.__text == "OFFLINE"); __units.party2.offline = false; fireUnit("UNIT_CONNECTION", "party2")
check("and back", not f3.deadText:IsShown())
__units.party2.rez = true; fireUnit("UNIT_PHASE", "party2"); check("incoming resurrection icon", f3.statusIcon:IsShown()); __units.party2.rez = false
-- threat + target
__units.party2.threat = 3; fireUnit("UNIT_THREAT_SITUATION_UPDATE", "party2")
check("aggro: red border", f3.threatBorder.__bdb[1] == 1 and f3.threatBorder.__bdb[4] == 1 and f3.aggroHighlight.__vc[4] == 0.25)
__units.party2.threat = "SECRET"; fireUnit("UNIT_THREAT_SITUATION_UPDATE", "party2"); check("secret threat: cleared", f3.threatBorder.__bdb[4] == 0)
__units.target = __units.party1; __same = { ["party1target"] = true }
fire("PLAYER_TARGET_CHANGED")
check("target highlight", f2.targetBorder.__bdb[2] == 1 and f2.targetBorder.__bdb[4] == 1 and f3.targetBorder.__bdb[4] == 0)
__units.target = nil; __same = nil
-- incoming heals / absorbs
__units.party1.hp = 500; __units.party1.incoming = 200; __units.party1.absorb = 100
f2.health:SetSize(70, 30); RF:UpdateBars(f2)
check("incoming heal + absorb overlays", f2.incomingHeal:IsShown() and f2.incomingHeal.__w == 14 and f2.absorbBar:IsShown() and f2.absorbBar.__w == 7, f2.incomingHeal.__w)
__units.party1.incoming = 0; __units.party1.absorb = 0; RF:UpdateBars(f2); check("overlays off", not f2.incomingHeal:IsShown() and not f2.absorbBar:IsShown())
__units.party1.hp = 1000
-- power bar options
P.raidframes.healerPowerBarOnly = true; RF:UpdateBars(f2)
check("healer-only power bar: tank has none, the health bar grows", not f2.power:IsShown() and f2.health.__points.BOTTOMRIGHT[5] == 1)
RF:UpdateBars(f1); check("healer has it", f1.power:IsShown() and f1.health.__points.BOTTOMRIGHT[5] == 6)
P.raidframes.healerPowerBarOnly = false; RF:UpdateBars(f2)
noErrors("party")

step("== auras")
__auras.party1 = {
  raid = { { icon = 31, auraInstanceID = 1, dispelName = "Magic", applications = 2, spellId = 100 } },
  cc = { { icon = 77, auraInstanceID = 2 } },
  debuffs = { { icon = 41, auraInstanceID = 3 }, { icon = 42, auraInstanceID = 4 } },
  buffs = { { icon = 51, auraInstanceID = 5, spellId = 33206 }, { icon = 52, auraInstanceID = 6, spellId = 999 }, { icon = 53, auraInstanceID = 7, spellId = "SECRET" } },
}
fireUnit("UNIT_AURA", "party1")
check("dispellable-only debuffs (the game's HARMFUL|RAID list)", f2.debuffIcons[1]:IsShown() and f2.debuffIcons[1].icon.__texture == 31 and f2.debuffIcons[1].count.__text == 2 and not f2.debuffIcons[2]:IsShown() and f2.debuffIcons[1].__bdb[3] == 1)
check("dispel highlight", f2.dispelHighlight.__alpha == 0.4)
check("crowd-control overlay", f2.ccOverlay:IsShown() and f2.ccOverlay.icon.__texture == 77)
check("no buffs by default", not f2.buffIcons[1]:IsShown())
P.raidframes.showDispellableOnly = false; RF:UpdateAuras(f2)
check("all debuffs when the filter is off", f2.debuffIcons[1].icon.__texture == 41 and f2.debuffIcons[2]:IsShown())
P.raidframes.showBuffs = true; RF:UpdateAuras(f2)
check("important buffs only: the listed one + the unreadable one", f2.buffIcons[1].icon.__texture == 51 and f2.buffIcons[1].__bdb[2] == 1 and f2.buffIcons[2].icon.__texture == 53 and not f2.buffIcons[3]:IsShown())
P.raidframes.showAllBuffs = true; RF:UpdateAuras(f2); check("all buffs", f2.buffIcons[3]:IsShown() and f2.buffIcons[3].icon.__texture == 53 or f2.buffIcons[3].icon.__texture == 52)
P.raidframes.showBuffs = false; P.raidframes.showAllBuffs = false; P.raidframes.showDispellableOnly = true
__auras.party1 = {}; fireUnit("UNIT_AURA", "party1")
check("auras gone", not f2.debuffIcons[1]:IsShown() and f2.dispelHighlight.__alpha == 0 and not f2.ccOverlay:IsShown())
P.raidframes.showCC = false; __auras.party1 = { cc = { { icon = 77, auraInstanceID = 2 } } }; RF:UpdateAuras(f2)
check("CC overlay option", not f2.ccOverlay:IsShown()); P.raidframes.showCC = true
noErrors("auras")

step("== ready check")
fire("READY_CHECK")
check("waiting icon on every shown frame", f1.readyCheck:IsShown() and f3.readyCheck:IsShown() and not RF.partyFrames[4].readyCheck:IsShown())
fire("READY_CHECK_CONFIRM", "party1", true); check("confirmed", f2.readyCheck.__texture:find("Ready", 1, true) ~= nil and f2.readyCheck.__texture:find("NotReady", 1, true) == nil)
fire("READY_CHECK_CONFIRM", "party2", false); check("declined", f3.readyCheck.__texture:find("NotReady", 1, true) ~= nil)
fire("READY_CHECK_FINISHED"); flush(); check("hidden afterwards", not f2.readyCheck:IsShown())
noErrors("ready")

-- ============================================================================ range
step("== range")
check("range ticker runs while frames are shown", RF.rangeTicker ~= nil)
__units.party2.far = true
RF.rangeTicker.fn(); check("out of range: faded", f3:GetAlpha() == P.raidframes.rangeAlpha or f3.__alpha == 0.4, f3.__alpha)
__units.party2.far = false; RF.rangeTicker.fn(); check("back in range", f3.__alpha == 1)
P.raidframes.rangeCheck = false; RF:ApplySettings()
check("range option off: ticker stopped, full alpha", RF.rangeTicker == nil and f3.__alpha == 1); P.raidframes.rangeCheck = true; RF:ApplySettings()
noErrors("range")

-- ============================================================================ raid
step("== raid")
__raid, __group = true, true
for i = 1, 6 do __units["raid" .. i] = { name = "R" .. (7 - i), class = (i % 2 == 0) and "MAGE" or "PRIEST", hp = 100, hpmax = 100, power = 1, powermax = 1,
  role = (i == 3) and "TANK" or ((i == 5) and "HEALER" or "DAMAGER"), subgroup = (i <= 3) and 1 or 2, online = true } end
fire("GROUP_ROSTER_UPDATE")
local r = RF.raidFrames
check("raid frames shown, party frames hidden", r[1]:IsShown() and r[6]:IsShown() and not r[7]:IsShown() and not f1:IsShown())
check("by group then index", r[1].unit == "raid1" and r[4].unit == "raid4" and r[1].group == 1 and r[4].group == 2)
check("groups laid out side by side, members downwards", r[1].__points.TOPLEFT[4] == 0 and r[2].__points.TOPLEFT[5] == -48 and r[4].__points.TOPLEFT[4] == 72 + 8 and r[4].__points.TOPLEFT[5] == 0 and r[5].__points.TOPLEFT[5] == -48, r[4].__points.TOPLEFT[4])
P.raidframes.sortBy = "NAME"; RF:UpdateVisibility()
check("sorted by name", r[1].unit == "raid6" and r[6].unit == "raid1", r[1].unit)
P.raidframes.sortBy = "ROLE"; RF:UpdateVisibility()
check("sorted by role: tank, healer, dps", r[1].unit == "raid3" and r[2].unit == "raid5", r[1].unit)
P.raidframes.sortBy = "GROUP"
P.raidframes.groupFilter = { true, false, true, true, true, true, true, true }; RF:UpdateVisibility()
check("group filter", r[3]:IsShown() and not r[4]:IsShown() and r[3].unit == "raid3")
P.raidframes.groupFilter = { true, true, true, true, true, true, true, true }
P.raidframes.showRaid = false; RF:UpdateVisibility(); check("raid option off", not r[1]:IsShown()); P.raidframes.showRaid = true; RF:UpdateVisibility()
fireUnit("UNIT_HEALTH", "raid2"); check("raid frames hear their own unit", r[2].events.__unitFilter.UNIT_HEALTH == "raid2")
fire("ROLE_CHANGED_INFORM"); fire("RAID_TARGET_UPDATE")
noErrors("raid")

-- back to a small group, solo
step("== solo + pets")
for i = 1, 6 do __units["raid" .. i] = nil end
__raid, __group = false, false
fire("GROUP_ROSTER_UPDATE"); check("solo: nothing", not f1:IsShown() and RF.rangeTicker == nil)
P.raidframes.showSolo = true; RF:UpdateVisibility(); check("solo option: just the player", f1:IsShown() and f1.unit == "player" and not f2:IsShown())
P.raidframes.showSolo = false
__group = true; __units.pet = { name = "Pet", class = "HUNTER", hp = 1, hpmax = 1, power = 0, powermax = 0 }
P.raidframes.showPets = true; RF:ApplySettings()
check("pet frames are created on demand", RF.petFrames[1] and RF.petFrames[1]:IsShown() and RF.petFrames[1].unit == "pet", RF.petFrames[1] and RF.petFrames[1].unit)
P.raidframes.showPets = false; RF:UpdateVisibility(); check("pets off", not RF.petFrames[1]:IsShown())
noErrors("solo")

-- ============================================================================ settings
step("== settings")
P.raidframes.frameWidth = 90; P.raidframes.frameHeight = 50; P.raidframes.nameSize = 13; P.raidframes.powerBarHeight = 6
P.raidframes.maxDebuffs = 5; P.raidframes.debuffSize = 22; P.raidframes.maxBuffs = 2
RF:ApplySettings()
check("size, fonts, power bar", f2.__w == 90 and f2.__h == 50 and f2.name.__font[2] == 14 and f2.power.__h == 6 and f2.health.__points.BOTTOMRIGHT[5] == 8, f2.__w)
check("aura slots follow the maximum and size", #f2.debuffIcons == 5 and f2.debuffIcons[5].__w == 22 and f2.debuffContainer.__w == 22 * 5 + 8)
P.raidframes.maxDebuffs = 2; RF:ApplySettings(); check("lower maximum hides the extra slots", not f2.debuffIcons[5]:IsShown())
P.raidframes.showPowerBar = false; RF:ApplySettings()
check("power bar off: health to the bottom", not f2.power:IsShown() and f2.health.__points.BOTTOMRIGHT[5] == 1)
P.raidframes.showPowerBar = true
P.raidframes.growthDirection = "RIGHT"; P.raidframes.frameWidth = 72; P.raidframes.frameHeight = 46; RF:ApplySettings()
check("growth direction", f2.__points.TOPLEFT[4] == 74 and f2.__points.TOPLEFT[5] == 0, f2.__points.TOPLEFT[4]); P.raidframes.growthDirection = "DOWN"; RF:ApplySettings()
P.raidframes.hideBlizzard = false; RF:ApplySettings(); check("hideBlizzard off gives Blizzard's frames back", CompactRaidFrameContainer.__alpha == 1 and PartyFrame.__alpha == 1)
P.raidframes.hideBlizzard = true; RF:ApplySettings(); check("and on again", CompactRaidFrameContainer.__alpha == 0)
noErrors("settings")

step("== anchor")
RF:Unlock()
check("unlock shows the anchor", RF.unlocked and RF.anchor:IsShown())
RF.anchor:ClearAllPoints(); RF.anchor:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 30, -40); RF.anchor.__scripts.OnDragStop(RF.anchor)
check("position saved in the character DB", JugoUICharDB.raidFramesPosition.point == "TOPLEFT" and JugoUICharDB.raidFramesPosition.x == 30)
RF.anchor:ClearAllPoints(); RF:PlaceAnchor(); check("and restored", RF.anchor.__points.TOPLEFT[4] == 30)
RF:Lock(); check("lock", not RF.anchor:IsShown())
RF:ToggleAnchor(); check("toggle", RF.anchor:IsShown()); RF:ToggleAnchor()

-- ============================================================================ combat
step("== combat")
__combat = true
__units.party3 = { name = "Late", class = "ROGUE", hp = 1, hpmax = 1, power = 1, powermax = 1 }
fire("GROUP_ROSTER_UPDATE")
check("roster change in combat waits", RF.pendingVisibility == true and not RF.partyFrames[4]:IsShown())
P.raidframes.frameWidth = 80; RF:ApplySettings(); check("settings wait too", f2.__w == 72)
endCombat(); Core:OnCombatEnd()
check("applied after combat", RF.partyFrames[4]:IsShown() and RF.partyFrames[4].unit == "party3" and f2.__w == 80, f2.__w)
P.raidframes.frameWidth = 72; RF:ApplySettings()
noErrors("combat")

-- ============================================================================ off / on
step("== disable / enable")
local made = #RF.raidFrames
P.raidframes.enabled = false; RF:ApplySettings()
check("module off", S.RaidFrames == false and not RF.live)
check("frames hidden, events gone, ticker stopped", not f2:IsShown() and not r[1]:IsShown() and f2.events.__events.UNIT_HEALTH == nil and RF.rangeTicker == nil)
check("Blizzard's frames back", CompactRaidFrameContainer.__alpha == 1 and CompactRaidFrameManager.__alpha == 1 and PartyFrame.__alpha == 1)
fire("GROUP_ROSTER_UPDATE"); fire("PLAYER_TARGET_CHANGED"); check("silent while off", not f2:IsShown())
P.raidframes.enabled = true; RF:ApplySettings()
check("on again, same frames", S.RaidFrames and RF.live and #RF.raidFrames == made and f2:IsShown() and CompactRaidFrameContainer.__alpha == 0)
__combat = true; P.raidframes.enabled = false; RF:ApplySettings()
check("disable in combat waits", RF.live); endCombat()
check("then dark", not RF.live and not f2:IsShown())
P.raidframes.enabled = true; RF:ApplySettings()
noErrors("off/on")

-- ============================================================================ integration
step("== integration")
__out = {}; Core:SlashCommand("status")
check("status lists RaidFrames", table.concat(__out, "\n"):find("RaidFrames", 1, true) ~= nil)
P.raidframes.enabled = false; J.Database:OnProfileChanged()
check("profile change disables", S.RaidFrames == false and not RF.live)
P.raidframes.enabled = true; J.Database:OnProfileChanged(); flush()
check("profile change enables", S.RaidFrames and RF.live)
Core:OnCombatStart(); Core:OnCombatEnd()
check("old self-bootstrap is gone", RF.Initialize == nil and RF.RegisterEvents == nil and RF.CreateControlPanel == nil)
noErrors("integration")

io.stdout:write(string.format("[raidframes] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[raidframes]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_rf_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_rf_run.py", "exec"))
