"""Behavioural tests: Nameplates (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["Nameplates/Nameplates"]', head, count=1, flags=re.S)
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
function FM.RegisterUnitEvent(s, e, ...) s.__events[e] = true; s.__unitFilter = s.__unitFilter or {}; s.__unitFilter[e] = ... end
function FM.GetParent(s) return s.__parent end
function FM.SetParent(s, p) s.__parent = p end
function FM.GetName(s) return s.__name end
function FM.SetFrameLevel(s, v) s.__level = v end
function FM.GetFrameLevel(s) return s.__level or 1 end
function FM.SetFont(s, p, z, f) s.__font = { p, z, f } end
function FM.SetTextColor(s, r, g, b, a) s.__tc = { r, g, b, a } end
function FM.SetVertexColor(s, r, g, b, a) s.__vc = { r, g, b, a } end
function FM.SetColorTexture(s, r, g, b, a) s.__ct = { r, g, b, a } end
function FM.SetBackdropColor(s, r, g, b, a) s.__bd = { r, g, b, a } end
function FM.SetBackdropBorderColor(s, r, g, b, a) s.__bdb = { r, g, b, a } end
function FM.SetAlphaFromBoolean(s, v) s.__afb = v end
function FM.SetShown(s, v) s.__shown = v and true or false end
function FM.SetAtlas(s, a) s.__atlas = a end
function FM.SetTexCoord(s, ...) s.__tex8 = { ... } end
function FM.Clear(s) s.__cleared = true end
function FM.SetCooldown(s, a, b) s.__cd = { a, b } end

local baseCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
  local f = baseCreate(kind, name, parent, template)
  f.__parent = parent
  if kind == "StatusBar" then
    f.SetStatusBarTexture = function(s, t) s.__st = t end
    f.SetStatusBarColor = function(s, r, g, b) s.__sc = { r, g, b } end
    f.GetStatusBarTexture = function(s) s.__sbt = s.__sbt or s:CreateTexture(); return s.__sbt end
    f.SetTimerDuration = function(s, ...) s.__timer = { ... } end
    f.SetMinMaxValues = function(s, a, b) s.__min, s.__max = a, b end
  end
  return f
end
_G.hooksecurefunc = function(a, b, c)
  local t, name, fn = a, b, c
  if type(a) == "string" then t, name, fn = _G, a, b end
  local orig = t[name]
  t[name] = function(...) local r = orig and orig(...); fn(...); return r end
end
_G.GetCVar = function(k) return __cvars[k] end
_G.IsInInstance = function() return __instance ~= nil, __instance end

-- units
_G.RAID_CLASS_COLORS.MAGE = { r = .25, g = .78, b = .92, colorStr = "ff3fc7eb" }
_G.RAID_CLASS_COLORS.PRIEST = { r = 1, g = 1, b = 1 }
__units = { player = { name = "Me", class = "WARRIOR", player = true, friend = true, hp = 1, hpmax = 1 } }
local function U(u) return __units[u] end
_G.UnitExists = function(u) return U(u) ~= nil end
_G.UnitIsUnit = function(a, b) if a == b then return true end return (__same and (__same[a .. "|" .. b] or __same[b .. "|" .. a])) or false end
_G.UnitName = function(u) return U(u) and U(u).name or "" end
_G.UnitIsPlayer = function(u) return U(u) and U(u).player or false end
_G.UnitClass = function(u) local x = U(u); if not x or not x.class then return nil end return x.class, x.class end
_G.UnitReaction = function(u) return U(u) and U(u).reaction or 2 end
_G.UnitCanAttack = function(a, b) if U(b) and U(b).secretAttack then return "SECRET" end return U(b) and U(b).hostile or false end
_G.UnitIsFriend = function(a, b) return U(b) and U(b).friend or false end
_G.UnitFactionGroup = function(u) if u == "player" then return "Alliance", "Alliance" end return U(u) and U(u).faction end
_G.UnitHealth = function(u) return U(u) and U(u).hp or 0 end
_G.UnitHealthMax = function(u) return U(u) and U(u).hpmax or 1 end
_G.UnitClassification = function(u) return U(u) and U(u).cls or "normal" end
_G.UnitGUID = function(u) return U(u) and ("G-" .. u) end
_G.UnitInParty = function(u) return U(u) and U(u).party or false end
_G.UnitInRaid = function() return false end
_G.UnitGroupRolesAssigned = function(u) return U(u) and U(u).role or "NONE" end
_G.UnitDetailedThreatSituation = function(a, b) local t = U(b) and U(b).threat; if t then return t.tanking, t.status, t.pct end end
_G.GetRaidTargetIndex = function(u) return U(u) and U(u).mark end
_G.SetRaidTargetIconTexture = function(tex, i) tex.__mark = i end
_G.GetNumArenaOpponentSpecs = function() return __arena or 0 end
_G.GetArenaOpponentSpec = function(i) return 105 end
_G.GetSpecializationInfoByID = function(id) return id, "Resto", "", 1, "HEALER" end
_G.UnitCastingInfo = function(u) local c = U(u) and U(u).cast; if not c then return nil end return c.name, "t", 5, 0, 0, false, "id", c.locked end
_G.UnitChannelInfo = function(u) local c = U(u) and U(u).channel; if not c then return nil end return c.name, "t", 6, 0, 0, false, c.locked end
_G.UnitCastingDuration = function() return "CAST_DUR" end
_G.UnitChannelDuration = function() return "CHAN_DUR" end
_G.Enum = _G.Enum or {}
_G.Enum.TooltipDataLineType = { QuestTitle = 17, QuestObjective = 8 }

__auras = {}
_G.C_UnitAuras = {
  GetUnitAuras = function(u, f) return ((__auras[u] or {})[f]) or {} end,
  GetAuraDataByIndex = function(u, i, f) return ((__auras[u] or {}).harmful or {})[i] end,
}
__tooltip = {}
_G.C_TooltipInfo = { GetUnit = function(u) return __tooltip[u] end }

-- plates
__plates = {}
_G.C_NamePlate = {
  GetNamePlateForUnit = function(u) return __plates[u] end,
  GetNamePlates = function() local l = {}; for _, p in pairs(__plates) do l[#l + 1] = p end return l end,
}
function __mkplate(token)
  local plate = CreateFrame("Frame", nil, UIParent)
  plate.namePlateUnitToken = token
  local uf = CreateFrame("Frame", nil, plate); plate.UnitFrame = uf
  uf.CastBar = CreateFrame("Frame", nil, uf)
  uf.healthBar = CreateFrame("Frame", nil, uf)
  uf.selectionHighlight = false; uf.SelectionHighlight = false; uf.aggroHighlight = false; uf.AggroHighlight = false
  uf.SoftTargetFrame = false; uf.HealthBar = false
  __plates[token] = plate
  return plate
end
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
    if f.__events[event] and f.__scripts.OnEvent and not (f.__unitFilter and f.__unitFilter[event]) then f.__scripts.OnEvent(f, event, ...) end
  end
end
local function fireUnit(event, unit)
  for _, f in ipairs(__frames) do
    if f.__events[event] and f.__unitFilter and f.__unitFilter[event] == unit and f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, unit) end
  end
end
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]); __errors = {} end
local function endCombat() __combat = false; fire("PLAYER_REGEN_ENABLED") end

__cvars.nameplateMotion = "0"; __cvars.nameplateMaxDistance = "41"
local Core = J.Core
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local S, P = Core.moduleStatus, J.db.profile
setmetatable(P, { __index = function(t, k) if type(k) == "string" then local v = {}; rawset(t, k, v); return v end end })   -- sections appear on first use, as in the game
local NP = J.Nameplates
check("enabled at login", S.Nameplates == true and NP.active)

-- ============================================================================ CVars
step("== CVars")
check("stacking CVars set", __cvars.nameplateMotion == "1" and __cvars.nameplateOverlapV == "2.2" and __cvars.nameplateOverlapH == "1" and __cvars.nameplateMotionSpeed == "0.08", __cvars.nameplateOverlapV)
check("distance, scale, unclamped insets", __cvars.nameplateMaxDistance == "60" and __cvars.nameplateMinScale == "1" and __cvars.nameplateOtherTopInset == "-1" and __cvars.nameplateLargeTopInset == "-1")
check("content type CVars (open world)", __cvars.nameplateShowEnemyMinions == "0" and __cvars.nameplateShowEnemyTotems == "1" and __cvars.nameplateOtherBottomInset == "0.1")
check("target CVars", __cvars.nameplateSelectedAlpha == "1" and __cvars.nameplateNotSelectedAlpha == "0.85" and __cvars.nameplateTargetBehindMaxDistance == "40")
__instance = "raid"; fire("PLAYER_ENTERING_WORLD"); flush()
check("raid: minions on, tighter bottom inset", __cvars.nameplateShowEnemyMinions == "1" and __cvars.nameplateOtherBottomInset == "0.08")
__instance = "arena"; fire("ZONE_CHANGED_NEW_AREA"); flush()
check("arena: pets on, minions off", __cvars.nameplateShowEnemyPets == "1" and __cvars.nameplateShowEnemyMinions == "0")
__instance = nil; fire("PLAYER_ENTERING_WORLD"); fire("ZONE_CHANGED_NEW_AREA"); flush()
noErrors("cvars")

-- ============================================================================ a plate
step("== plate")
__units.nameplate1 = { name = "Murloc", hostile = true, hp = 1000, hpmax = 1000, reaction = 2, threat = { tanking = false, status = 1, pct = 45 } }
local plate = __mkplate("nameplate1")
fire("NAME_PLATE_CREATED", plate)
local f = NP.plates[plate]
check("our frame built on the plate", f and f.plate == plate and f.hpBg and f.cast)
check("Blizzard's art held at alpha 0", plate.UnitFrame.__alpha == 0 and plate.UnitFrame.CastBar.__alpha == 0 and plate.UnitFrame.healthBar.__alpha == 0)
plate.UnitFrame:SetAlpha(1); plate.UnitFrame.CastBar:SetAlpha(0.8)
check("and kept there when Blizzard raises it", plate.UnitFrame.__alpha == 0 and plate.UnitFrame.CastBar.__alpha == 0)
fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("shown for an enemy", f:IsShown() and f.unit == "nameplate1" and f.name.__text == "Murloc")
check("size from the settings", f.hpBg.__w == NP:GetSetting("width") and f.hpBg.__h == NP:GetSetting("height"), f.hpBg.__w)
check("events filtered to this plate's token", f.events.__unitFilter.UNIT_HEALTH == "nameplate1" and f.events.__unitFilter.UNIT_AURA == "nameplate1" and f.events.__unitFilter.UNIT_SPELLCAST_START == "nameplate1")
check("hostile colour, hp text hidden at full health", f.hp.__sc[1] == 0.85 and f.hp.__sc[2] == 0.25 and not f.hpText:IsShown() or f.hp.__sc[1] == 1)
__units.nameplate1.hp = 500; fireUnit("UNIT_HEALTH", "nameplate1")
check("health event: bar + percent", f.hp.__value == 500 and f.hpText:IsShown() and f.hpText.__text:find("%%") ~= nil, f.hpText.__text)
check("threat colour (status 1 yellow) + threat text", f.hp.__sc[1] == 1 and f.hp.__sc[2] == 0.9 and f.threatText.__text == "45%" and f.threatText:IsShown())
__units.nameplate1.threat = { tanking = true, status = 3, pct = 100 }; fireUnit("UNIT_THREAT_LIST_UPDATE", "nameplate1")
check("tanking: red + 100%", f.hp.__sc[1] == 1 and f.hp.__sc[2] == 0.2 and f.threatText.__tc[1] == 1 and f.threatText.__tc[2] == 0.2)
__units.nameplate1.threat = nil; fireUnit("UNIT_THREAT_LIST_UPDATE", "nameplate1")
__units.nameplate1.hp = "SECRET"; fireUnit("UNIT_HEALTH", "nameplate1")
check("secret health: bar takes it", f.hp.__value == "SECRET")
__units.nameplate1.hp = 1000
P.nameplates.classColors = true
__units.nameplate1.player = true; __units.nameplate1.class = "MAGE"; fireUnit("UNIT_NAME_UPDATE", "nameplate1")
check("player plate: class colour", f.name.__tc[1] == 0.25 or f.name.__tc[1] > 0.2 and f.name.__tc[1] < 0.3, f.name.__tc[1])
__units.nameplate1.player = false; __units.nameplate1.class = nil; fireUnit("UNIT_NAME_UPDATE", "nameplate1")
__units.nameplate1.name = "A really very long mob name here"; fireUnit("UNIT_NAME_UPDATE", "nameplate1")
check("long name truncated", f.name.__text == "A really very long.." or #f.name.__text <= 19, f.name.__text)
__units.nameplate1.name = "SECRET"; fireUnit("UNIT_NAME_UPDATE", "nameplate1"); check("secret name: no crash", f.name.__text == "SECRET")
__units.nameplate1.name = "Murloc"
noErrors("plate")

step("== target / focus / marks")
__units.target = __units.nameplate1; __same = { ["nameplate1|target"] = true }
fire("PLAYER_TARGET_CHANGED")
check("target: scale, glow, arrows", f.__scale == 1.15 and f.targetGlow.__vc[4] == 0.55 and f.arrowL:IsShown() and f.arrowR:IsShown())
__units.nameplate2 = { name = "Other", hostile = true, hp = 1, hpmax = 1 }
local plate2 = __mkplate("nameplate2"); fire("NAME_PLATE_CREATED", plate2); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
local f2 = NP.plates[plate2]
check("non-targets dimmed", f2.__alpha == 0.70 and f.__alpha == 1 and f2.__scale == 1)
P.nameplates.dimNonTargets = false; fire("PLAYER_TARGET_CHANGED"); check("dimming option", f2.__alpha == 1); P.nameplates.dimNonTargets = nil
__units.target = nil; __same = nil; fire("PLAYER_TARGET_CHANGED")
check("target cleared", f.__scale == 1 and not f.arrowL:IsShown() and f.targetGlow.__vc[4] == 0)
__units.focus = __units.nameplate2; __same = { ["nameplate2|focus"] = true }; fire("PLAYER_FOCUS_CHANGED")
check("focus: purple border", f2.hpBg.__bdb[1] == 0.65 and f2.hpBg.__bdb[3] == 1)
__units.focus = nil; __same = nil; fire("PLAYER_FOCUS_CHANGED"); check("focus cleared", f2.hpBg.__bdb[1] ~= 0.65)
__units.nameplate1.mark = 8; fire("RAID_TARGET_UPDATE")
check("raid marker on our plate", f.raidTarget:IsShown() and f.raidTarget.__mark == 8)
__units.nameplate1.mark = nil; fire("RAID_TARGET_UPDATE"); check("marker gone", not f.raidTarget:IsShown())
__units.nameplate1.hp = 150; fireUnit("UNIT_HEALTH", "nameplate1")
check("execute-range glow (15% <= 20%)", f.execGlow.__alpha == 0.8)
__units.nameplate1.hp = 600; fireUnit("UNIT_HEALTH", "nameplate1"); check("no glow above the threshold", f.execGlow.__alpha == 0)
P.nameplates.executePct = 60; fireUnit("UNIT_HEALTH", "nameplate1"); check("threshold setting", f.execGlow.__alpha == 0.8); P.nameplates.executePct = nil
__units.nameplate1.hp = 1000; fireUnit("UNIT_HEALTH", "nameplate1")
-- classification
__units.nameplate1.cls = "elite"; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("elite marker + gold border", f.eliteIcon:IsShown() and f.hpBg.__bdb[1] == 1 and f.hpBg.__bdb[2] == 0.82 and f.classGlow:IsShown())
__units.nameplate1.cls = "worldboss"; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("boss: skull, red border, pulse", f.bossIcon:IsShown() and not f.eliteIcon:IsShown() and f.hpBg.__bdb[1] == 0.95 and f.bossPulse.__playing == true)
__units.nameplate1.cls = "rare"; fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); check("rare: silver", f.rareIcon:IsShown() and not f.bossIcon:IsShown() and f.bossPulse.__playing == false)
__units.nameplate1.cls = "normal"; fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); check("normal: none", not f.rareIcon:IsShown() and not f.classGlow:IsShown())
noErrors("target")

step("== quest + pvp markers")
__tooltip.nameplate1 = { lines = { { type = 17 }, { type = 8, leftText = "Kill Murlocs: 2/5" } } }
NP:OnQuestLog(); check("quest mob: !", f.questIcon:IsShown() and f.questIcon.__atlas == "QuestNormal")
__tooltip.nameplate1 = { lines = { { type = 17 }, { type = 8, leftText = "Kill Murlocs: 5/5" } } }
NP:UpdateQuestIcon(f, "nameplate1"); check("cached until the quest log changes", f.questIcon.__atlas == "QuestNormal")
NP:OnQuestLog(); check("complete: ?", f.questIcon.__atlas == "QuestTurnin")
__instance = "party"; NP:UpdateQuestIcon(f, "nameplate1"); __instance = nil
P.nameplates.questIcons = false; NP:OnQuestLog(); check("option off", not f.questIcon:IsShown()); P.nameplates.questIcons = nil
-- arena
__arena = 2; __units.nameplate2.player = true; __units.nameplate2.class = "PRIEST"; __same = { ["nameplate2|arena2"] = true }
fireUnit("UNIT_NAME_UPDATE", "nameplate2")
check("arena number + healer cross on an enemy", f2.arenaNum:IsShown() and f2.arenaNum.__text == 2 and f2.healerIcon:IsShown() and f2.healerIcon.__atlas == "UI-LFG-RoleIcon-Healer")
P.nameplates.arenaNumbers = false; P.nameplates.healerIcon = false; fireUnit("UNIT_NAME_UPDATE", "nameplate2")
check("options off", not f2.arenaNum:IsShown() and not f2.healerIcon:IsShown()); P.nameplates.arenaNumbers = nil; P.nameplates.healerIcon = nil
__units.nameplate2.hostile = false; __units.nameplate2.friend = true; __units.nameplate2.party = true; __units.nameplate2.role = "HEALER"; __same = nil
fireUnit("UNIT_NAME_UPDATE", "nameplate2"); check("friendly group healer cross", f2.healerIcon:IsShown() and not f2.arenaNum:IsShown())
__units.nameplate2.hostile, __units.nameplate2.friend, __units.nameplate2.party, __units.nameplate2.player = true, false, false, false; __arena = 0
noErrors("quest")

-- ============================================================================ auras
step("== CC + DoTs")
__auras.nameplate1 = {
  ["HARMFUL|CROWD_CONTROL"] = { { icon = 77, auraInstanceID = 9 } },
  harmful = { { icon = 11, auraInstanceID = 1, isFromPlayerOrPlayerPet = true, applications = 3 }, { icon = 12, auraInstanceID = 2, isFromPlayerOrPlayerPet = false },
              { icon = 13, auraInstanceID = 3, isFromPlayerOrPlayerPet = true } },
}
fireUnit("UNIT_AURA", "nameplate1")
check("CC icon through the CROWD_CONTROL filter", f.cc:IsShown() and f.cc.icon.__texture == 77 and f.cc.text.__text == "")
check("own DoTs only", f.dotIcons[1].icon.__texture == 11 and f.dotIcons[1]:IsShown() and f.dotIcons[2].icon.__texture == 13 and f.dotIcons[2]:IsShown() and not f.dotIcons[3]:IsShown())
check("stacks", f.dotIcons[1].stacks:IsShown() and f.dotIcons[1].stacks.__text == 3 and not f.dotIcons[2].stacks:IsShown())
P.nameplates.ownDotsOnly = false; NP:UpdateDots(f, "nameplate1"); check("all debuffs when ownDotsOnly is off", f.dotIcons[3]:IsShown() and f.dotIcons[2].icon.__texture == 12)
P.nameplates.ownDotsOnly = nil
P.nameplates.maxDots = 1; NP:RefreshAll(); check("max dots", f.dotIcons[1]:IsShown() and not f.dotIcons[2]:IsShown())
P.nameplates.maxDots = 5; NP:RefreshAll()
P.nameplates.ccOnly = true; NP:UpdateDots(f, "nameplate1")
check("CC-only mode shows the CC list instead", f.dotIcons[1].icon.__texture == 77 and not f.dotIcons[2]:IsShown()); P.nameplates.ccOnly = false
P.nameplates.showDots = false; NP:UpdateDots(f, "nameplate1"); check("dots off", not f.dotIcons[1]:IsShown()); P.nameplates.showDots = true
P.nameplates.showCC = false; NP:UpdateCC(f, "nameplate1"); check("CC off", not f.cc:IsShown()); P.nameplates.showCC = true
__auras.nameplate1 = {}; fireUnit("UNIT_AURA", "nameplate1")
check("no auras: all gone", not f.cc:IsShown() and not f.dotIcons[1]:IsShown())
noErrors("auras")

-- ============================================================================ casting
step("== casting")
__units.nameplate1.cast = { name = "Frostbolt", locked = false }
fireUnit("UNIT_SPELLCAST_START", "nameplate1")
check("kickable enemy cast: green, pulsing, timer-driven", f.castBg:IsShown() and f.cast.__timer[1] == "CAST_DUR" and f.cast.__timer[3] == 0 and f.cast.__sc[2] == 0.85 and f.castAlertAg.__playing == true and not f.castShield:IsShown() and f.spellName.__text == "Frostbolt")
__units.nameplate1.cast.locked = true; fireUnit("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "nameplate1")
check("locked: red + shield, no pulse", f.cast.__sc[1] == 0.75 and f.castShield:IsShown() and f.castShield.__alpha == 1 and f.castAlertAg.__playing == false)
__units.nameplate1.cast = { name = "Hidden", locked = "SECRET" }; fireUnit("UNIT_SPELLCAST_START", "nameplate1")
check("secret locking: shield + tint by boolean", f.castShield.__afb == "SECRET" and f.castLock.__afb == "SECRET" and f.castAlertAg.__playing == false)
__units.nameplate1.cast = { name = "Next", locked = false }; fireUnit("UNIT_SPELLCAST_START", "nameplate1")
check("a new cast replaces the old one at once", f.spellName.__text == "Next" and f.cast.__sc[2] == 0.85 and f.castLock.__alpha == 0)
__units.nameplate1.cast = nil; fireUnit("UNIT_SPELLCAST_STOP", "nameplate1")
check("stop hides it", not f.castBg:IsShown() and f.spellName.__text == "")
__units.nameplate1.channel = { name = "Drain", locked = false }; fireUnit("UNIT_SPELLCAST_CHANNEL_START", "nameplate1")
check("channel drains", f.cast.__timer[1] == "CHAN_DUR" and f.cast.__timer[3] == 1)
__units.nameplate1.channel = nil; fireUnit("UNIT_SPELLCAST_CHANNEL_STOP", "nameplate1")
P.nameplates.showCastBar = false; __units.nameplate1.cast = { name = "X" }; fireUnit("UNIT_SPELLCAST_START", "nameplate1")
check("cast bar option", not f.castBg:IsShown()); P.nameplates.showCastBar = true; __units.nameplate1.cast = nil; fireUnit("UNIT_SPELLCAST_STOP", "nameplate1")
P.nameplates.castAlert = false; __units.nameplate1.cast = { name = "X", locked = false }; fireUnit("UNIT_SPELLCAST_START", "nameplate1")
check("pulse option", f.castAlertAg.__playing ~= true); P.nameplates.castAlert = nil; __units.nameplate1.cast = nil; fireUnit("UNIT_SPELLCAST_STOP", "nameplate1")
-- a cast that is already running when the plate shows up
__units.nameplate3 = { name = "Caster", hostile = true, hp = 1, hpmax = 1, cast = { name = "Early", locked = false } }
local plate3 = __mkplate("nameplate3"); fire("NAME_PLATE_CREATED", plate3); fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
check("running cast picked up on add", NP.plates[plate3].castBg:IsShown() and NP.plates[plate3].spellName.__text == "Early")
fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")
check("removed: hidden + silent", not NP.plates[plate3]:IsShown() and NP.plates[plate3].events.__events.UNIT_HEALTH == nil)
noErrors("casting")

-- ============================================================================ visibility + settings
step("== visibility + settings")
P.nameplates.showEnemies = false; NP:ApplySettings(); check("enemies off: hidden", not f:IsShown()); P.nameplates.showEnemies = true; NP:ApplySettings()
check("and back", f:IsShown())
__units.nameplate2.hostile = false; __units.nameplate2.friend = true; P.nameplates.showFriendly = false; NP:ApplySettings()
check("friendly off", not f2:IsShown() and __cvars.nameplateShowFriends == "0"); P.nameplates.showFriendly = true; NP:ApplySettings()
__units.nameplate2.hostile, __units.nameplate2.friend = true, false
__instance = "party"; P.nameplates.showInDungeon = false; NP:ApplySettings(); check("per content type", not f:IsShown()); P.nameplates.showInDungeon = true; __instance = nil; NP:ApplySettings()
__units.nameplate1.player = true; __units.nameplate1.faction = "Horde"; P.nameplates.showHorde = false; NP:ApplySettings()
check("faction filter", not f:IsShown()); P.nameplates.showHorde = true; __units.nameplate1.player = false; NP:ApplySettings()
__units.nameplate1.secretAttack = true; NP:ApplySettings(); check("unreadable attack state counts as an enemy (arena)", f:IsShown()); __units.nameplate1.secretAttack = nil
P.nameplates.width = 100; P.nameplates.height = 10; P.nameplates.castbarHeight = 6; P.nameplates.fontSize = 10; P.nameplates.dotSize = 16; P.nameplates.maxDots = 7
NP:ApplySettings()
check("size, cast bar, fonts, dot row", f.hpBg.__w == 100 and f.hpBg.__h == 10 and f.castBg.__h == 9 and f.name.__font[2] == 10 and f.hpText.__font[2] == 10 and #f.dotIcons == 7 and f.dotIcons[7].__w == 16, #f.dotIcons)
P.nameplates.showCastIcon = false; NP:ApplySettings(); check("cast icon option", not f.castIcon:IsShown()); P.nameplates.showCastIcon = true
P.nameplates.width = nil; P.nameplates.height = nil; P.nameplates.castbarHeight = nil; P.nameplates.fontSize = nil; P.nameplates.dotSize = nil; P.nameplates.maxDots = nil
P.nameplates.stacking = false; NP:ApplySettings(); check("stacking off", __cvars.nameplateMotion == "0"); P.nameplates.stacking = true
P.nameplates.clampTop = true; NP:ApplySettings(); check("clamp to the screen top", __cvars.nameplateOtherTopInset == "0.08"); P.nameplates.clampTop = false
P.nameplates.maxDistance = 40; NP:ApplySettings(); check("max distance", __cvars.nameplateMaxDistance == "40"); P.nameplates.maxDistance = nil; NP:ApplySettings()
noErrors("settings")

step("== combat")
__combat = true; P.nameplates.maxDistance = 30; NP:ApplySettings()
check("protected CVars wait for the end of combat", __cvars.nameplateMaxDistance == "60")
endCombat(); Core:OnCombatEnd()
check("applied afterwards", __cvars.nameplateMaxDistance == "30"); P.nameplates.maxDistance = nil; NP:ApplySettings()

-- ============================================================================ off / on
step("== disable / enable")
P.nameplates.enabled = false; NP:ApplySettings()
check("module off", S.Nameplates == false and not NP.active)
check("our frames hidden, events off", not f:IsShown() and not f2:IsShown() and f.events.__events.UNIT_HEALTH == nil)
check("Blizzard's plate art given back", plate.UnitFrame.__alpha == 1 and plate.UnitFrame.CastBar.__alpha == 1 and plate2.UnitFrame.__alpha == 1)
plate.UnitFrame:SetAlpha(0.5); check("and the pin is inert", plate.UnitFrame.__alpha == 0.5)
check("CVars restored to what the player had", __cvars.nameplateMotion == "0" and __cvars.nameplateMaxDistance == "41", __cvars.nameplateMotion)
fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); check("silent while off", not f:IsShown())
P.nameplates.enabled = true; NP:ApplySettings()
check("on again: existing plates picked up", S.Nameplates and f:IsShown() and f.unit == "nameplate1" and plate.UnitFrame.__alpha == 0 and __cvars.nameplateMotion == "1")
__combat = true; P.nameplates.enabled = false; NP:ApplySettings()
check("CVar restore in combat waits", __cvars.nameplateMotion == "1"); endCombat()
check("then restored", __cvars.nameplateMotion == "0")
P.nameplates.enabled = true; NP:ApplySettings()
noErrors("off/on")

-- ============================================================================ integration
step("== integration")
__out = {}; Core:SlashCommand("status")
check("status lists Nameplates", table.concat(__out, "\n"):find("Nameplates", 1, true) ~= nil)
P.nameplates.enabled = false; J.Database:OnProfileChanged()
check("profile change disables", S.Nameplates == false)
P.nameplates.enabled = true; J.Database:OnProfileChanged(); flush()
check("profile change enables", S.Nameplates == true and f:IsShown())
check("old self-bootstrap is gone", NP.Initialize == nil and NP.SetupCVars == nil)
noErrors("integration")

step("== forbidden plate")
__units.nameplate2 = { name = "Protected", hostile = true, hp = 1000, hpmax = 1000, reaction = 2 }
local fplate = __mkplate("nameplate2")
fplate.IsForbidden = function() return true end
local okc = pcall(fire, "NAME_PLATE_CREATED", fplate)
local oka = pcall(fire, "NAME_PLATE_UNIT_ADDED", "nameplate2")
check("a forbidden plate is neither built nor touched, and nothing raises", okc and oka and NP.plates[fplate] == nil)
check("Blizzard's art on it is left alone", fplate.UnitFrame.__alpha == nil or fplate.UnitFrame.__alpha == 1)
io.stdout:write(string.format("[nameplates] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[nameplates]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_np_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_np_run.py", "exec"))
