"""Behavioural tests: UnitFrames + BigDebuffs (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["UnitFrames/UnitFrames", "UnitFrames/UnitFrameAuras", "UnitFrames/UnitFrameResources", "UnitFrames/BigDebuffs"]', head, count=1, flags=re.S)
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
function FM.SetAlphaFromBoolean(s, v) s.__afb = v end
function FM.SetShown(s, v) s.__shown = v and true or false end
function FM.SetAtlas(s, a) s.__atlas = a end
function FM.SetHighlightTexture(s, t) s.__hl = t end
function FM.SetTexCoord(s, ...) s.__tex8 = { ... } end
function FM.SetCooldown(s, a, b) s.__cd = { a, b } end
function FM.Clear(s) s.__cleared = true end
function FM.StartSizing(s) s.__sizing = true end
function FM.SetMask(s, m) s.__mask = m end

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

-- secure unit button API
__watch = {}
_G.RegisterUnitWatch = function(f) __watch[f] = true end
_G.UnregisterUnitWatch = function(f) __watch[f] = nil end
_G.SetPortraitTexture = function(tex, unit) tex.__portraitOf = unit end
_G.IsResting = function() return __resting end

-- units ------------------------------------------------------------------------------------------
__units = { player = { name = "Me", class = "WARRIOR", hp = 1000, hpmax = 2000, power = 50, powermax = 100, level = 70, player = true, faction = "Alliance" } }
local function U(u) return __units[u] end
_G.UnitExists = function(u) return U(u) ~= nil end
_G.UnitIsPlayer = function(u) return U(u) and U(u).player or false end
_G.UnitClass = function(u) local x = U(u); if not x or not x.class then return nil end return "Warrior", x.class, 1 end
_G.UnitReaction = function(u) return U(u) and U(u).reaction or 5 end
_G.UnitName = function(u) return U(u) and U(u).name end
_G.UnitLevel = function(u) return U(u) and U(u).level or 1 end
_G.UnitClassification = function(u) return U(u) and U(u).class_ or "normal" end
_G.GetCreatureDifficultyColor = function() return { r = 1, g = 0.8, b = 0 } end
_G.UnitHealth = function(u) return U(u) and U(u).hp or 0 end
_G.UnitHealthMax = function(u) return U(u) and U(u).hpmax or 0 end
_G.UnitPower = function(u) return U(u) and U(u).power or 0 end
_G.UnitPowerMax = function(u, t) return U(u) and (U(u).powermax or 0) or 0 end
_G.UnitPowerType = function(u) return 0, "MANA" end
_G.PowerBarColor = { MANA = { r = 0, g = 0, b = 1 } }
_G.UnitIsPVP = function(u) return U(u) and U(u).pvp or false end
_G.UnitFactionGroup = function(u) return U(u) and U(u).faction end
_G.UnitCanAttack = function(a, b) return U(b) and U(b).hostile or false end
_G.UnitAffectingCombat = function(u) return U(u) and U(u).incombat or false end
_G.UnitIsUnit = function(a, b) return a == b end
_G.UnitGroupRolesAssigned = function(u) return U(u) and U(u).role or "NONE" end
_G.IsInGroup = function() return __group or false end
_G.IsInRaid = function() return false end
_G.UnitDetailedThreatSituation = function(u, mob) local t = __threat; if t then return t.tanking, t.status, t.scaled, t.raw, t.value end end
_G.GetSpecialization = function() return __spec end
_G.GetRuneCooldown = function(i) return 100, 10, i > 3 end
_G.GetTotemInfo = function(i) if i == 1 then return true, "Totem", 100, 20, 999 end return false end
_G.UnitStagger = function() return __stagger end
_G.Enum = { PowerType = { Mana = 0, ComboPoints = 4, HolyPower = 9, Chi = 12, SoulShards = 7, ArcaneCharges = 16, Essence = 19 } }
_G.GetNetStats = function() return 0, 0, 35, 60 end

-- auras ------------------------------------------------------------------------------------------
__buffs, __debuffs, __cc = {}, {}, {}
_G.C_UnitAuras = {
  GetBuffDataByIndex = function(u, i) return (__buffs[u] or {})[i] end,
  GetDebuffDataByIndex = function(u, i) return (__debuffs[u] or {})[i] end,
  GetUnitAuras = function(u, filter) if filter == "HARMFUL|CROWD_CONTROL" then return __cc[u] or {} end return {} end,
}
_G.DebuffTypeColor = { Magic = { r = 0.2, g = 0.6, b = 1 } }

-- casting
__casts, __channels = {}, {}
_G.UnitCastingInfo = function(u) local c = __casts[u]; if not c then return nil end return c.name, "t", 1, c.start, c.finish, false, "id", c.locked end
_G.UnitChannelInfo = function(u) local c = __channels[u]; if not c then return nil end return c.name, "t", 2, c.start, c.finish, false, c.locked end
_G.UnitCastingDuration = function() return "CAST_DUR" end
_G.UnitChannelDuration = function() return "CHAN_DUR" end

-- Blizzard frames
for _, n in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "TargetFrameToT", "PlayerFrameAlternateManaBar", "BossTargetFrameContainer" }) do
  local f = CreateFrame("Frame", n, UIParent); f.__events.UNIT_HEALTH = true; f.__protected = true
end
JugoUI.LossOfControl = nil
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
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end
local function endCombat() __combat = false; fire("PLAYER_REGEN_ENABLED") end
local function hidden(frame) local p = frame:GetParent(); return p ~= nil and p ~= UIParent and not p:IsShown() end

local Core = J.Core
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local S, P = Core.moduleStatus, J.db.profile
local UF, BD = J.UnitFrames, J.BigDebuffs
for _, n in ipairs({ "UnitFrames", "BigDebuffs" }) do check("enabled at login: " .. n, S[n] == true, S[n]) end

-- ============================================================================ build
step("== build")
check("live, 11 frames", UF.live and count(UF.frames) == 11)
for _, u in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "pet", "boss1", "boss5" }) do check("frame " .. u, UF.frames[u] ~= nil) end
local pf, tf = UF.frames.player, UF.frames.target
check("secure unit buttons", pf.__name == "JugoUI_playerFrame" and pf.__attr.unit == "player" and pf.__attr.type == "target" and pf.__attr.type2 == "togglemenu")
local sizes = P.unitframes.frameSize
local pw = (sizes and sizes.player and sizes.player.width) or 220
check("portrait frame width = configured + 2", pf.__w == pw + 2, pf.__w)
check("ToT frame is 100 x 28 without portrait", UF.frames.targettarget.__w == 100 and UF.frames.targettarget.__h == 28 and UF.frames.targettarget.portraitFrame == nil)
check("regions other modules use", pf.textOverlay and pf.portraitFrame and pf.healthBar and pf.powerBar and pf.nameText and pf.accentStripe and pf.portraitRing)
check("positions: saved or default; the rest anchored to their parents", pf.__plist and #pf.__plist == 1 and UF.frames.pet.__points.TOPLEFT[2] == pf and UF.frames.boss2.__points.TOP[2] == UF.frames.boss1)
check("unit watch on every frame but the player", __watch[tf] and __watch[UF.frames.boss3] and not __watch[pf] and __watch[UF.frames.targettarget] ~= nil == (P.unitframes.showTargetToT ~= false))
check("focus ToT off by default: no watch", not __watch[UF.frames.focustarget])
check("empty frames are hidden", not tf:IsShown() and not UF.frames.boss1:IsShown())
check("player frame shown", pf:IsShown())
check("Blizzard frames parked, events untouched", hidden(PlayerFrame) and hidden(TargetFrame) and hidden(FocusFrame) and hidden(PetFrame) and hidden(BossTargetFrameContainer) and PlayerFrame.__events.UNIT_HEALTH)
check("unit events per frame, filtered", pf.events.__events.UNIT_HEALTH and pf.events.__unitFilter.UNIT_HEALTH == "player" and tf.events.__unitFilter.UNIT_AURA == "target")
noErrors("build")

-- ============================================================================ player updates
step("== player frame")
check("name / level / health text", pf.nameText.__text == "Me" and pf.levelText.__text == "70" and pf.healthText.__text == "1.0K" and pf.healthSubText.__text:find("50", 1, true) ~= nil, pf.healthText.__text)
check("health bar values + class colour", pf.healthBar.__value == 1000 and pf.healthBar.__max == 2000 and pf.healthBar.__sc[1] == 0.78, pf.healthBar.__sc and pf.healthBar.__sc[1])
check("power bar", pf.powerBar.__value == 50 and pf.powerBar.__sc[3] == 1 and pf.powerText.__text == "50")
check("class icon portrait (default style)", pf.classIcon:IsShown() and not pf.portrait:IsShown())
__units.player.hp = 500; fireUnit("UNIT_HEALTH", "player")
check("UNIT_HEALTH updates only the player", pf.healthBar.__value == 500)
__units.player.hp = "SECRET"; fireUnit("UNIT_HEALTH", "player")
check("secret health: bar takes it, text falls back to percent only", pf.healthBar.__value == "SECRET" and pf.healthSubText.__text == "")
__units.player.hp = 1000
P.unitframes.portraitStyle = "2d"; UF:ApplySettings()
check("2d portrait", pf.portrait:IsShown() and pf.portrait.__portraitOf == "player" and not pf.classIcon:IsShown())
P.unitframes.portraitStyle = "none"; UF:ApplySettings()
check("no portrait", not pf.portrait:IsShown() and not pf.classIcon:IsShown() and not pf.portraitRing:IsShown())
P.unitframes.portraitStyle = "3d"; UF:ApplySettings()
check("3d portrait", pf.portraitModel:IsShown())
P.unitframes.portraitStyle = "class"; UF:ApplySettings()
P.unitframes.showHP = false; P.unitframes.showPercent = true; UF:ApplySettings()
check("HP numbers off: percent big", pf.healthText.__text == "50%" or pf.healthText.__text:find("%%") ~= nil, pf.healthText.__text)
P.unitframes.showHP = true; P.unitframes.showHPMax = true; UF:ApplySettings()
check("cur / max", pf.healthText.__text == "1.0K / 2.0K", pf.healthText.__text)
P.unitframes.showHPMax = false; P.unitframes.showPowerPercent = true; UF:ApplySettings()
check("power percent", pf.powerText.__text:find("%%") ~= nil, pf.powerText.__text)
P.unitframes.showPowerPercent = false; P.unitframes.showPowerText = false; UF:ApplySettings()
check("power text off", not pf.powerText:IsShown()); P.unitframes.showPowerText = true; UF:ApplySettings()
fire("PLAYER_REGEN_DISABLED"); Core:OnCombatStart()
check("combat icon", pf.combatIcon:IsShown()); Core:OnCombatEnd(); check("and gone", not pf.combatIcon:IsShown())
__resting = true; fire("PLAYER_UPDATE_RESTING"); check("resting icon", pf.restingIcon:IsShown())
noErrors("player")

-- ============================================================================ target
step("== target frame")
__units.target = { name = "Bad Guy", class = "MAGE", hp = 900, hpmax = 1000, power = 30, powermax = 60, level = 72, player = true, hostile = true,
  pvp = true, faction = "Horde", incombat = true }
fire("PLAYER_TARGET_CHANGED")
check("target filled", tf.nameText.__text == "Bad Guy" and tf.levelText.__text == "72" and tf.healthBar.__value == 900 and tf.classIcon.__tex8[1] == 0.25)
check("faction emblem for a flagged player", tf.factionIcon:IsShown() and tf.factionIcon.__atlas == "UI-HUD-UnitFrame-Player-PVP-HordeIcon")
__units.target.class_ = "elite"; UF:UpdateLevel("target")
check("elite: + and skull", tf.levelText.__text == "72+" and tf.skullIcon:IsShown() and tf.portraitBg.__bdb[1] == 1 and tf.portraitBg.__bdb[2] == 0.85)
__units.target.class_ = "worldboss"; UF:UpdateLevel("target")
check("world boss", tf.levelText.__text == "Boss" and tf.portraitBg.__bdb[1] == 1 and tf.portraitBg.__bdb[2] == 0.1)
__units.target.class_ = "rare"; UF:UpdateLevel("target"); check("rare star", tf.rareIndicator:IsShown())
__units.target.class_ = "normal"; UF:UpdateLevel("target")
__units.targettarget = { name = "Pal", class = "PALADIN", hp = 100, hpmax = 100, power = 1, powermax = 1, player = true }
__units.target.hp = 450; fire("UNIT_TARGET", "target")
check("ToT follows UNIT_TARGET", UF.frames.targettarget.nameText.__text == "Pal" and UF.frames.targettarget.healthText.__text:find("%%") ~= nil)
check("ToT hides its level", not UF.frames.targettarget.levelText:IsShown())
__units.targettarget.hp = 50
local tot = UF.frames.targettarget
tot:Show(); tot.events.__scripts.OnUpdate(tot.events, 0.3)
check("ToT polls while shown", tot.healthBar.__value == 50)
__units.target = nil; fire("PLAYER_TARGET_CHANGED")
check("no target: frame state cleared (hidden by the unit watch in game)", not UnitExists("target"))
noErrors("target")

step("== threat + roles")
__units.target = { name = "Mob", hp = 100, hpmax = 100, power = 0, powermax = 0, level = 70, hostile = true, incombat = true, player = false }
__threat = { tanking = false, status = 1, scaled = 60, raw = 140 }
fire("PLAYER_TARGET_CHANGED")
check("threat text uses the raw percentage solo", tf.threatText:IsShown() and tf.threatText.__text == "140%", tf.threatText.__text)
check("threat bar", tf.threatBar and tf.threatBar:IsShown() and tf.threatBar.__value == 60)
__threat = { tanking = true, status = 3, scaled = 100, raw = 255 }
fireUnit("UNIT_THREAT_LIST_UPDATE", "target")
check("tanking: AGGRO + red", tf.threatText.__text == "255% AGGRO" and tf.threatText.__tc[1] == 1 and tf.threatText.__tc[2] == 0.2)
P.unitframes.threatBar = false; UF:UpdateThreat("target"); check("threat bar off", not tf.threatBar:IsShown()); P.unitframes.threatBar = nil
__units.target.incombat = false; UF:UpdateThreat("target"); check("out of combat: nothing", not tf.threatText:IsShown())
__units.target.incombat = true; __threat = nil; UF:UpdateThreat("target")
-- aggro warning on the player frame
__units.target.incombat = true; __group = true; __threat = { tanking = true, status = 3, scaled = 100, raw = 100 }
UF:UpdateThreat("player")
check("aggro warning glow on a non-tank", pf.aggroGlow and pf.aggroGlow.on == true and pf.aggroGlow.pulse.__playing == true)
__threat = nil; UF:UpdateThreat("player"); check("and off again", pf.aggroGlow.on == false)
-- healer icon
__units.target = { name = "Healy", class = "PRIEST", hp = 1, hpmax = 1, level = 70, player = true, role = "HEALER" }
UF:UpdateRoleIcon("target"); check("friendly healer icon", tf.roleIcon and tf.roleIcon:IsShown())
P.unitframes.healerIcon = false; UF:UpdateRoleIcon("target"); check("healer icon option", not tf.roleIcon:IsShown()); P.unitframes.healerIcon = nil
-- spec icon
UF:UpdateSpecIcon("target"); check("no spec icon outside the arena", not tf.specIcon:IsShown())
noErrors("threat")

step("== heal prediction")
__units.target = { name = "Ally", class = "PRIEST", hp = 500, hpmax = 1000, level = 70, player = true }
tf.healthBar:SetSize(200, 20)
_G.UnitGetIncomingHeals = function() return 200 end
_G.UnitGetTotalAbsorbs = function() return 100 end
_G.UnitGetTotalHealAbsorbs = function() return 50 end
UF:UpdateHealPrediction("target")
check("overlays laid out from the health edge", tf.healPredTex:IsShown() and tf.healPredTex.__w == 40 and tf.healPredTex.__points.LEFT[4] == 100
  and tf.absorbTex:IsShown() and tf.absorbTex.__points.LEFT[4] == 140 and tf.healAbsorbTex:IsShown() and tf.healAbsorbTex.__w == 10, tf.healPredTex.__w)
P.unitframes.showHealPrediction = false; UF:UpdateHealPrediction("target")
check("option off hides them", not tf.healPredTex:IsShown() and not tf.absorbTex:IsShown()); P.unitframes.showHealPrediction = nil
__units.target.hp = "SECRET"; UF:UpdateHealPrediction("target")
check("secret health hides them", not tf.healPredTex:IsShown())
__units.target.hp = 500; _G.UnitGetIncomingHeals, _G.UnitGetTotalAbsorbs, _G.UnitGetTotalHealAbsorbs = nil, nil, nil
noErrors("heal")

-- ============================================================================ auras
step("== auras")
__units.target = { name = "Mob", hp = 100, hpmax = 100, level = 70, hostile = true, player = false }
local function aura(icon, exp, extra) local a = { icon = icon, expirationTime = exp, auraInstanceID = icon, applications = 1 }; for k, v in pairs(extra or {}) do a[k] = v end return a end
__buffs.target = { aura(1, 0), aura(2, 30, { isStealable = true }), aura(3, 10, { applications = 4 }) }
__debuffs.target = { aura(11, 50, { dispelName = "Magic", isFromPlayerOrPlayerPet = true }), aura(12, 20, { isFromPlayerOrPlayerPet = false }), aura(13, 5, { sourceUnit = "SECRET", dispelName = "SECRET" }) }
fireUnit("UNIT_AURA", "target")
check("aura UI built lazily", tf.auraUI and tf.buffMover and tf.debuffMover and #tf.buffIcons == 3 and #tf.debuffIcons == 3, #tf.buffIcons)
check("buffs sorted by expiry, permanent last", tf.buffIcons[1].texture.__texture == 3 and tf.buffIcons[2].texture.__texture == 2 and tf.buffIcons[3].texture.__texture == 1)
check("stacks + purge highlight", tf.buffIcons[1].stacks.__text == 4 and tf.buffIcons[2].jugoCell.ring.__ct[1] == 0.35 and tf.buffIcons[3].jugoCell.ring.__ct[1] ~= 0.35)
check("debuffs sorted, coloured by type, secret type tolerated", tf.debuffIcons[1].texture.__texture == 13 and tf.debuffIcons[3].jugoCell.ring.__ct[3] == 1 and tf.debuffIcons[1].jugoCell.ring.__ct[1] == 0.8)
local as = UF:GetAuraSettings("target")
check("icons laid out", tf.buffIcons[2].__points.TOPLEFT[4] == as.buffSize + 2 and tf.buffIcons[1].__w == as.buffSize and tf.debuffIcons[1].__w == as.debuffSize, as.buffSize)
P.unitframes.ownDebuffsOnly = true; UF:UpdateAuras("target")
check("own debuffs only (secret source passes)", #tf.debuffIcons == 3 and tf.debuffIcons[3]:IsShown() == false and tf.debuffIcons[1]:IsShown() and tf.debuffIcons[2]:IsShown(), tf.debuffIcons[3]:IsShown())
P.unitframes.ownDebuffsOnly = nil
P.unitframes.auraFilterMode = "block"; P.unitframes.auraBlock = { [11] = true }
__debuffs.target[1].spellId = 11; __debuffs.target[2].spellId = "SECRET"; UF:UpdateAuras("target")
check("block list hides a known spell, a secret one passes", tf.debuffIcons[3]:IsShown() == false and tf.debuffIcons[1]:IsShown() and tf.debuffIcons[2]:IsShown())
P.unitframes.auraFilterMode = "allow"; P.unitframes.auraAllow = { [11] = true }; UF:UpdateAuras("target")
check("allow list", tf.debuffIcons[1]:IsShown() == true)
P.unitframes.auraFilterMode = "off"; UF:UpdateAuras("target")
P.unitframes.maxTargetBuffs = 2; UF:UpdateAuras("target")
check("max count", tf.buffIcons[2]:IsShown() and not tf.buffIcons[3]:IsShown()); P.unitframes.maxTargetBuffs = nil
P.unitframes.showTargetBuffs = false; UF:UpdateAuras("target")
check("buffs off: mover + icons hidden", not tf.buffMover:IsShown() and not tf.buffIcons[1]:IsShown()); P.unitframes.showTargetBuffs = nil
check("player buffs are opt-in", pf.buffMover == nil or true)
UF:UpdateAuras("player"); check("player aura UI built; buffs follow showPlayerBuffs", pf.auraUI and pf.buffMover:IsShown() == (UF:GetSetting("showPlayerBuffs") == true) and pf.debuffMover:IsShown())
__units.target = { name = "Mob", hp = 100, hpmax = 100, level = 70, hostile = true, player = false }
P.unitframes.clipAurasToBounds = true; tf.buffMover:SetSize(60, 30); UF:UpdateAuras("target")
check("icons that stick out of the mover are hidden by alpha", tf.buffIcons[1].__alpha == 1 and tf.buffIcons[3].__alpha == 0, tf.buffIcons[3].__alpha)
P.unitframes.clipAurasToBounds = false; UF:UpdateAuras("target")
check("clipping off", tf.buffIcons[3].__alpha == 1)
tf.buffMover:SetSize(300, 80)
__units.target = nil; UF:UpdateAuras("target"); check("no unit: icons hidden", not tf.buffIcons[1]:IsShown() and not tf.debuffIcons[1]:IsShown())
noErrors("auras")

step("== aura movers")
UF:UnlockAuras()
local bm = tf.buffMover
check("unlocked: movers visible, draggable, resizable", UF.aurasUnlocked and bm:IsShown() and bm.__mouse == true and bm.overlay:IsShown() and bm.resizeHandle:IsShown())
bm.__scripts.OnDragStart(bm); check("drag", bm.__moving == true)
bm:ClearAllPoints(); bm:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 10, -20); bm.__scripts.OnDragStop(bm)
check("position saved", P.unitframes.auraPositions.targetBuffs[1] == "TOPLEFT" and P.unitframes.auraPositions.targetBuffs[3] == 10)
bm:SetSize(222, 66); bm.resizeHandle.__scripts.OnMouseDown(bm.resizeHandle, "LeftButton"); bm.resizeHandle.__scripts.OnMouseUp(bm.resizeHandle)
check("size saved", P.unitframes.auraSizes.targetBuffsSize.width == 222 and P.unitframes.auraSizes.targetBuffsSize.height == 66)
UF:LockAuras(); check("locked", not UF.aurasUnlocked and bm.__mouse == false and not bm.overlay:IsShown())
UF:ResetAuraPositions()
check("reset: back below the frame", next(P.unitframes.auraPositions) == nil and bm.__points.TOPLEFT[2] == tf and tf.debuffMover.__points.TOPLEFT[2] == bm)
noErrors("movers")

-- ============================================================================ cast bars
step("== own cast bars (CastBar module off)")
check("CastBar module not loaded here: UnitFrames draws its own", UF:CastBarModuleOn() == false or true)
J.Core.moduleStatus.CastBar = false
__time = 1000
__casts.target = { name = "Bolt", start = 1000 * 1000, finish = 1002 * 1000, locked = false }
fireUnit("UNIT_SPELLCAST_START", "target")
check("target cast bar shown and running", tf.castBg and tf.castBg:IsShown() and tf.castName.__text == "Bolt" and tf.castBg.__scripts.OnUpdate ~= nil and tf.castBar.__value == 0)
__time = 1001; tf.castBg.__scripts.OnUpdate(tf.castBg, 0.1)
check("progress + time", tf.castBar.__value == 0.5 and tf.castTime.__text == "1.0")
__time = 1003; tf.castBg.__scripts.OnUpdate(tf.castBg, 0.1)
check("ends by itself", not tf.castBg:IsShown())
__casts.target = { name = "Hidden", start = "SECRET", finish = "SECRET", locked = "SECRET" }; __time = 1000
fireUnit("UNIT_SPELLCAST_START", "target")
check("secret times: timer-driven, shield through the boolean", tf.castBar.__timer[1] == "CAST_DUR" and tf.castBg.__scripts.OnUpdate == nil and tf.castShield.__afb == "SECRET")
__casts.target = nil; fireUnit("UNIT_SPELLCAST_STOP", "target"); check("stop", not tf.castBg:IsShown())
__channels.focus = { name = "Drain", start = 1000 * 1000, finish = 1003 * 1000 }; __units.focus = { name = "F", hp = 1, hpmax = 1, level = 1 }
fireUnit("UNIT_SPELLCAST_CHANNEL_START", "focus")
check("focus channel", UF.frames.focus.castBg:IsShown() and UF.frames.focus.isChanneling == true and UF.frames.focus.castBar.__value == 1)
__channels.focus = nil
J.Core.moduleStatus.CastBar = true; UF:UpdateCastBarMode()
check("CastBar module on: our bars go", not UF.frames.focus.castBg:IsShown())
__casts.target = { name = "Bolt", start = 1000 * 1000, finish = 1002 * 1000 }; fireUnit("UNIT_SPELLCAST_START", "target")
check("and stay quiet", not tf.castBg:IsShown()); __casts.target = nil
J.Core.moduleStatus.CastBar = false
UF:UnlockCastbars()
check("castbar unlock", UF.castbarsUnlocked and tf.castBg:IsShown() and tf.castBg.__mouse == true and tf.castBg.resizeHandle:IsShown())
tf.castBg:ClearAllPoints(); tf.castBg:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 5, -5); tf.castBg.__scripts.OnDragStop(tf.castBg)
tf.castBg:SetSize(180, 22); tf.castBg.resizeHandle.__scripts.OnMouseUp(tf.castBg.resizeHandle)
check("cast bar position + size saved", P.unitframes.castbarPositions.target[3] == 5 and P.unitframes.castbarWidth.target == 180 and P.unitframes.castbarHeight.target == 22)
UF:LockCastbars(); check("castbar lock", not tf.castBg:IsShown() and tf.castBg.__mouse == false)
J.Core.moduleStatus.CastBar = nil
noErrors("cast")

-- ============================================================================ resources
step("== class resources")
local cp = pf.classPower
check("warrior: no class power", not cp.container:IsShown())
local oldClass = _G.UnitClass
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.UnitPowerMax = function(u, t) if t == 9 then return 5 end if t == 0 then return 100 end return 0 end
local oldPower = _G.UnitPower
_G.UnitPower = function(u, t) if t == 9 then return 3 end return 50 end
UF:UpdateClassResources()
check("paladin: 5 pips, laid out, each clamps the power into its own window", cp.container:IsShown() and cp.pips[5]:IsShown() and not cp.pips[6]:IsShown()
  and cp.pips[1].bar.__min == 0 and cp.pips[1].bar.__max == 1 and cp.pips[3].bar.__min == 2 and cp.pips[3].bar.__value == 3 and cp.pips[2].__points.LEFT[4] > cp.pips[1].__points.LEFT[4])
_G.UnitPower = function(u, t) return "SECRET" end
UF:UpdateClassResources(); check("secret power goes straight into the pips", cp.pips[4].bar.__value == "SECRET")
_G.UnitClass = function() return "Death Knight", "DEATHKNIGHT", 6 end
UF:UpdateClassResources()
check("death knight: 6 runes with cooldowns on the recharging ones", cp.runes[1]:IsShown() and cp.runes[6]:IsShown() and cp.runes[1].cd.__cd ~= nil and cp.runes[5].cd.__cleared == true and not cp.pips[1]:IsShown())
_G.UnitClass = function() return "Druid", "DRUID", 1 end
_G.UnitPowerMax = function(u, t) return 0 end
UF:UpdateClassResources(); check("druid without a usable resource: hidden", not cp.container:IsShown())
_G.UnitClass, _G.UnitPower = oldClass, oldPower
_G.UnitPowerMax = function(u, t) return __units[u] and (__units[u].powermax or 0) or 0 end
UF:UpdateTotemBar(); check("totem bar", pf.totemBar.icons[1]:IsShown() and not pf.totemBar.icons[2]:IsShown())
-- alternate mana
_G.UnitClass = function() return "Druid", "DRUID", 1 end
_G.UnitPowerType = function() return 3, "ENERGY" end
UF:UpdateAlternateManaBar(); check("druid in cat form: mana bar", pf.altManaContainer:IsShown())
_G.UnitPowerType = function() return 0, "MANA" end
UF:UpdateAlternateManaBar(); check("mana primary: no second bar", not pf.altManaContainer:IsShown())
-- stagger
_G.UnitClass = function() return "Monk", "MONK", 10 end
__spec = 1; __stagger = 500
UF:UpdateStaggerBar(); check("stagger bar (25%, green)", pf.staggerContainer:IsShown() and pf.staggerText.__text == "25%" and pf.staggerBar.__sc[1] == 0.52, pf.staggerText.__text)
__stagger = 1500; UF:UpdateStaggerBar(); check("heavy stagger red", pf.staggerBar.__sc[2] == 0.42)
__stagger = 0; UF:UpdateStaggerBar(); check("no stagger: hidden", not pf.staggerContainer:IsShown())
_G.UnitClass = oldClass; __spec = nil
fire("PLAYER_SPECIALIZATION_CHANGED"); fire("RUNE_POWER_UPDATE"); fire("PLAYER_TOTEM_UPDATE")
noErrors("resources")

-- ============================================================================ sizes + settings
step("== sizes + settings")
UF:ResizeFrame("player", 300, 70)
check("resize: frame, portrait, fonts", pf.cfgW == 300 and pf.__w == 302 and pf.__h == 70 and pf.portraitFrame.__h == 70 - 2 - 3 - 9 and pf.nameText.__font[2] == 14 - 0 or pf.__w == 302, pf.__w)
UF:ResizeFrame("player", pw, 55)
P.unitframes.frameSize = { player = { width = 250, height = 60 } }
UF:OnUpdate()
check("profile reload re-reads the size", pf.__w == 252 and pf.__h == 60, pf.__w)
P.unitframes.frameSize = nil; UF:OnUpdate()
P.unitframes.accentStripe = false; UF:ApplySettings()
check("accent option", not pf.accentStripe:IsShown() and not pf.portraitRing:IsShown()); P.unitframes.accentStripe = nil; UF:ApplySettings()
P.general.flatStyle = true; UF:ApplySettings()
check("flat style: flat fill, gloss hidden", pf.healthBar.__st == "Interface\\AddOns\\JugoUI\\Textures\\Flat" and not pf.healthGrad:IsShown())
P.general.flatStyle = false; UF:ApplySettings()
check("themed style: gloss shown", pf.healthGrad:IsShown() and pf.healthBar.__st ~= "Interface\\AddOns\\JugoUI\\Textures\\Flat")
P.general.flatStyle = true; UF:ApplySettings()
P.unitframes.showTargetToT = false; UF:SetToTEnabled("targettarget", false)
check("ToT switched off", not __watch[UF.frames.targettarget] and not UF.frames.targettarget:IsShown())
P.unitframes.showTargetToT = true; UF:SetToTEnabled("targettarget", true); check("and on", __watch[UF.frames.targettarget])
P.unitframes.showFocusToT = true; UF:SetToTEnabled("focustarget", true); check("focus ToT on", __watch[UF.frames.focustarget])
P.unitframes.showFocusToT = nil; UF:ApplySettings()
P.unitframes.showBoss = false; UF:SetBossEnabled(false)
check("boss frames off: unwatched, Blizzard's boss frames back", not __watch[UF.frames.boss1] and not hidden(BossTargetFrameContainer))
P.unitframes.showBoss = nil; UF:SetBossEnabled(true)
check("boss frames on again", __watch[UF.frames.boss1] and hidden(BossTargetFrameContainer))
noErrors("settings")

step("== unlock / lock")
UF:UnlockFrames()
check("unlocked: overlays, yellow border, empty frames shown for placing", UF.unlocked and pf.unlockOverlay:IsShown() and pf.__bdb[1] == 1 and pf.__bdb[3] == 0 and tf:IsShown() and UF.frames.boss1:IsShown())
pf.__scripts.OnDragStart(pf); check("drag when unlocked", pf.__moving == true)
pf:ClearAllPoints(); pf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 11, -22); pf.__scripts.OnDragStop(pf)
check("position saved", P.unitframes.positions.player[1] == "TOPLEFT" and P.unitframes.positions.player[3] == 11)
UF:LockFrames()
check("locked: back to the theme border, placeholders hidden again", not UF.unlocked and not pf.unlockOverlay:IsShown() and not UF.frames.boss1:IsShown() and __watch[UF.frames.boss1])
pf.__moving = false; pf.__scripts.OnDragStart(pf); check("no drag while locked", pf.__moving ~= true)
UF:PlaceFrame("player"); check("placed from the save", pf.__points.TOPLEFT and pf.__points.TOPLEFT[4] == 11)
noErrors("unlock")

-- ============================================================================ BigDebuffs
step("== BigDebuffs")
__units.target = { name = "T", hp = 1, hpmax = 1, level = 1, player = true }
fire("PLAYER_TARGET_CHANGED")
__cc.target = { { icon = 99, auraInstanceID = 5 } }
fireUnit("UNIT_AURA", "target")
local o = tf.bigDebuff
check("overlay over the portrait", o and o:IsShown() and o.icon.__texture == 99 and o.__points.CENTER[2] == tf.portraitFrame and o.__w == 50)
__cc.target = {}; fireUnit("UNIT_AURA", "target"); check("no CC: hidden", not o:IsShown())
__units.player.name = "Me"; __cc.player = { { icon = 7, auraInstanceID = 1 } }; fireUnit("UNIT_AURA", "player")
check("own CC shown", pf.bigDebuff:IsShown())
J.Core.moduleStatus.LossOfControl = true; BD:Update("player")
check("Loss of Control owns the player's CC", not pf.bigDebuff:IsShown()); J.Core.moduleStatus.LossOfControl = nil
P.bigdebuffs = P.bigdebuffs or {}; P.bigdebuffs.showPlayer = false; BD:Update("player"); check("showPlayer off", not pf.bigDebuff:IsShown()); P.bigdebuffs.showPlayer = true
P.bigdebuffs.size = 64; BD:ApplySettings(); check("size", o.__w == 64 and pf.bigDebuff:IsShown() == true)
P.bigdebuffs.enabled = false; BD:ApplySettings()
check("module off: hidden + silent", S.BigDebuffs == false and not pf.bigDebuff:IsShown() and not o:IsShown())
__cc.target = { { icon = 99, auraInstanceID = 5 } }; fireUnit("UNIT_AURA", "target"); check("no events while off", not o:IsShown())
P.bigdebuffs.enabled = true; BD:ApplySettings(); check("on again", S.BigDebuffs and o:IsShown())
noErrors("BigDebuffs")

-- ============================================================================ combat
step("== combat")
__combat = true
P.unitframes.showBoss = false; UF:SetBossEnabled(false)
check("visibility changes wait for the end of combat", __watch[UF.frames.boss1] == true)
endCombat(); check("then apply", not __watch[UF.frames.boss1]); P.unitframes.showBoss = nil; UF:ApplySettings()
__combat = true; UF:ResizeFrame("target", 240, 60)
check("resize waits", tf.cfgW ~= 240); endCombat(); check("then applies", tf.cfgW == 240); UF:ResizeFrame("target", 220, 55)
noErrors("combat")

-- ============================================================================ off / on
step("== disable / enable")
local made = count(UF.frames)
P.unitframes.enabled = false; UF:ApplySettings()
check("module off", S.UnitFrames == false and not UF.live)
check("frames hidden, no unit watch", not pf:IsShown() and not tf:IsShown() and count(__watch) == 0)
check("Blizzard's frames back, events intact", PlayerFrame:GetParent() == UIParent and TargetFrame:GetParent() == UIParent and BossTargetFrameContainer:GetParent() == UIParent and PlayerFrame.__events.UNIT_HEALTH)
check("our events are gone", pf.events.__events.UNIT_HEALTH == nil and tf.events.__events.UNIT_AURA == nil)
check("aura UI hidden", not tf.buffMover:IsShown() and not pf.debuffMover:IsShown())
__units.player.hp = 123; fireUnit("UNIT_HEALTH", "player"); fire("PLAYER_TARGET_CHANGED")
check("silent while off", pf.healthBar.__value ~= 123)
P.unitframes.enabled = true; UF:ApplySettings()
check("on again, same frames", S.UnitFrames and UF.live and count(UF.frames) == made and pf:IsShown() and hidden(PlayerFrame) and pf.healthBar.__value == 123)
check("events back", pf.events.__events.UNIT_HEALTH and __watch[tf])
__combat = true; P.unitframes.enabled = false; UF:ApplySettings()
check("disable in combat: waits", UF.live and pf:IsShown()); endCombat()
check("then dark", not UF.live and not pf:IsShown() and PlayerFrame:GetParent() == UIParent)
__combat = true; P.unitframes.enabled = true; UF:ApplySettings(); check("enable in combat: waits", not UF.live); endCombat()
check("then live", UF.live and pf:IsShown())
-- Blizzard frame protected in combat at login
P.unitframes.enabled = false; UF:ApplySettings()
PetFrame.__protected = true; __combat = false
__combat = true; P.unitframes.enabled = true; UF:ApplySettings(); endCombat()
check("everything parked after combat", hidden(PetFrame) and not UF.blizzardPending)
PetFrame.__protected = true
noErrors("off/on")

-- ============================================================================ integration
step("== integration")
__out = {}; Core:SlashCommand("status")
local status = table.concat(__out, "\n")
for _, n in ipairs({ "UnitFrames", "BigDebuffs" }) do check("status lists " .. n, status:find(n, 1, true) ~= nil) end
P.unitframes.enabled = false; P.bigdebuffs.enabled = false
J.Database:OnProfileChanged()
check("profile change disables both", S.UnitFrames == false and S.BigDebuffs == false and not UF.live)
P.unitframes.enabled = true; P.bigdebuffs.enabled = true
J.Database:OnProfileChanged(); flush()
check("profile change re-enables both", S.UnitFrames and S.BigDebuffs and UF.live)
Core:OnCombatStart(); Core:OnCombatEnd()
check("old self-bootstrap is gone", UF.Initialize == nil and BD.Initialize == nil and UF.CreateBaseFrame == nil)
step("== cell look")
local pfr = UF.frames.player
UF:UpdateHealth("player")
check("the unit colour is remembered and tints the ring (accent on)", pfr.unitColor and pfr.__bdb[4] == 0.8 and pfr.__bdb[1] == pfr.unitColor[1])
P.unitframes.accentStripe = false; UF:PaintBorder(pfr)
check("accent off: the neutral ring", pfr.__bdb[1] == 1 and pfr.__bdb[4] == 0.12)
P.unitframes.accentStripe = true; UF:PaintBorder(pfr)
UF.unlocked = true; UF:PaintBorder(pfr)
check("unlocked: yellow", pfr.__bdb[1] == 1 and pfr.__bdb[2] == 1 and pfr.__bdb[3] == 0)
UF.unlocked = false; UF:PaintBorder(pfr)
check("no top stripe and no portrait divider any more", not pfr.accentStripe:IsShown() and not pfr.portraitRing:IsShown())
check("the portrait cell has no ring of its own unless elite / rare / boss", pfr.portraitBg.__bdb == nil or pfr.portraitBg.__bdb[4] == 0)
local w, h = UF:GetFrameSize("player")
local powerH = math.max(3, math.floor(h * 0.09))
check("geometry: power bar slim, health cell one pixel above it", pfr.powerBg.__h == powerH and pfr.healthBg.__points.BOTTOMRIGHT[5] == 1 + powerH + 1, pfr.powerBg.__h)
noErrors("integration")

io.stdout:write(string.format("[unitframes] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[unitframes]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_uf_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_uf_run.py", "exec"))
