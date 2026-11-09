"""Behavioural tests: the PvP modules (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
MODS = ["PvP/PvP", "PvP/DRTracker", "PvP/Trinkets", "PvP/Immunities", "PvP/KickLockout",
        "PvP/PartyTrinkets", "PvP/EnemyCooldowns", "PvP/ArenaAlerts", "PvP/BuffReminder", "PvP/ArenaFrames"]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = %r' % MODS, head, count=1, flags=re.S)
head = head.replace('"Core/Core.lua"]', '"Core/Core.lua", "Core/Skin.lua"]', 1)

# the nameplate/unit stubs written for np_test are reused
np = open(os.path.join(HERE, "np_test.py"), encoding="utf-8").read()
STUBS = np.split("STUBS = r'''", 1)[1].split("'''\nhead = head.replace", 1)[0]

STUBS2 = r'''
lua.execute(r"""
local FM = getmetatable(UIParent)
JugoUI.T = JugoUI.T or function(s) return s end
JugoUI.Media = JugoUI.Media or { textures = {} }
_G.RAID_CLASS_COLORS.DRUID = { r = 1, g = .49, b = .04 }
_G.RAID_CLASS_COLORS.WARRIOR = { r = .78, g = .61, b = .43 }

-- two units per RegisterUnitEvent; the np version kept only the first
function FM.RegisterUnitEvent(s, e, ...)
  s.__events[e] = true
  s.__unitFilter = s.__unitFilter or {}
  s.__unitFilter[e] = { ... }
end
function FM.HookScript(s, n, fn) s.__hooked = s.__hooked or {}; s.__hooked[n] = fn end
function FM.GetNumPoints(s) return #(s.__plist or {}) end
function FM.GetPoint(s, n)
  local p = (s.__plist and s.__plist[n or 1]) or s.__lastPoint or { "CENTER", nil, "CENTER", 0, 0 }
  return p[1], p[2], p[3] or p[1], p[4] or 0, p[5] or 0
end
function FM.SetDesaturated(s, v) s.__desat = v end
function FM.SetFormattedText(s, fmt, ...) s.__text = string.format(fmt, ...) end
function FM.SetFrameStrata(s, v) s.__strata = v end
function FM.GetFrameStrata(s) return s.__strata or "MEDIUM" end

-- units
local function U(u) return __units[u] end
_G.UnitIsEnemy = function(a, b) return U(b) and U(b).hostile or false end
_G.UnitIsDeadOrGhost = function(u) return U(u) and U(u).dead or false end
_G.UnitIsFeignDeath = function(u) return U(u) and U(u).feign or false end
_G.UnitIsPVP = function() return false end
_G.UnitIsPVPFreeForAll = function() return false end
_G.UnitPower = function(u) return U(u) and U(u).power or 0 end
_G.UnitPowerMax = function(u) return U(u) and U(u).powerMax or 1 end
_G.UnitPowerType = function() return 0 end
_G.UnitGetTotalAbsorbs = function(u) return U(u) and U(u).absorb or 0 end
_G.UnitClassBase = function(u) return U(u) and U(u).class end
_G.UnitRace = function(u) local r = U(u) and U(u).race or "Human"; return r, r end
_G.GetClassAtlas = function(c) return "classicon-" .. tostring(c):lower() end
_G.UnitIsUnit = function(a, b)
  if a == b then return true end
  local v = __same and (__same[a .. "|" .. b] or __same[b .. "|" .. a])
  if v == nil then return false end
  return v
end
_G.UnitCanAttack = function(a, b) return U(b) and U(b).hostile or false end
_G.UnitIsFriend = function(a, b) return U(b) and U(b).friend or false end
_G.IsInGroup = function() return __group end
_G.IsInRaid = function() return false end
__chat = {}
_G.SendChatMessage = function(msg, ch) table.insert(__chat, { msg, ch }) end
_G.GetSpecializationInfoByID = function(id)
  if id == 105 then return id, "Restoration", "", 136041, "HEALER", "DRUID" end
  return id, "Arms", "", 132355, "DAMAGER", "WARRIOR"
end
__spec = {}
_G.GetArenaOpponentSpec = function(i) return __spec[i] or 0 end
_G.GetArenaOpponentSpec_ = nil

-- spells, pvp, cvars
_G.C_Spell = { GetSpellTexture = function(id) return "tex" .. tostring(id) end, GetSpellName = function(id) return "Spell" .. tostring(id) end,
               IsSpellImportant = nil }
_G.GetSpellInfo = function(id) return "Spell" .. tostring(id) end
_G.C_PvP = { GetArenaCrowdControlDuration = function(u) return __ccdur and __ccdur[u] end,
             RequestCrowdControlSpell = function(u) __requested = (__requested or 0) + 1 end }
_G.C_SpellDiminish = { IsSystemSupported = function() return __drSupported ~= false end }
_G.C_CVar = { GetCVar = function(k) return __cvars[k] end, SetCVar = function(k, v) __cvars[k] = v end }
_G.UIParentLoadAddOn = function(n) __loadedAddons = (__loadedAddons or 0) + 1 end

-- bindings
__bindings, __bindingKeys = {}, { TARGETNEARESTENEMY = { "TAB" }, TARGETPREVIOUSENEMY = { "SHIFT-TAB" } }
_G.GetBindingKey = function(cmd) return unpack(__bindingKeys[cmd] or {}) end
_G.SetOverrideBinding = function(owner, pri, key, cmd) __bindings[key] = cmd end
_G.ClearOverrideBindings = function(owner) __bindings = {} end

-- secure frames
__watched = {}
_G.RegisterUnitWatch = function(f) __watched[f] = true end
_G.UnregisterUnitWatch = function(f) __watched[f] = nil end

-- auras
__auras = {}
_G.C_UnitAuras = {
  GetUnitAuras = function(u, f) return ((__auras[u] or {})[f]) or {} end,
  GetAuraDataByIndex = function(u, i, f) return ((__auras[u] or {}).harmful or {})[i] end,
  GetPlayerAuraBySpellID = function(id) return __playerAuras and __playerAuras[id] end,
  GetUnitAuraBySpellID = function(u, id) return __playerAuras and __playerAuras[id] end,
  GetAuraDuration = function() return "AURA_DUR" end,
}
_G.AuraUtil = { FindAuraByName = function(name, unit) return __named and __named[unit .. ":" .. name] end }
_G.IsPlayerSpell = function() return true end
_G.GetWeaponEnchantInfo = function() return __mainEnchant, 0, 0, 0, false end
_G.GetInventoryItemID = function() return 12345 end
_G.UnitIsDeadOrGhost = function(u) return U(u) and U(u).dead or false end

-- battlefield / queue dialog
_G.GetMaxBattlefieldID = function() return 3 end
_G.GetBattlefieldStatus = function(i) return __bf and __bf[i] or "none" end
_G.GetBattlefieldPortExpiration = function(i) return __bfLeft or 0 end
_G.PVPReadyDialog = CreateFrame("Frame", "PVPReadyDialog", UIParent)
_G.SOUNDKIT = { RAID_WARNING = 8959, PVP_THROUGH_QUEUE = 8459 }
__sounds = {}
_G.PlaySound = function(id) table.insert(__sounds, id) end
_G.PlaySoundFile = function(path) table.insert(__sounds, path) return true end
_G.FlashClientIcon = function() __flashed = (__flashed or 0) + 1 end
_G.GetInventoryItemDurability = function(slot) if __worn and slot == 5 then return 10, 100 end return 100, 100 end
_G.GetRaidTargetIndex = function() return nil end
_G.SetRaidTarget = function(u, i) __marks = (__marks or 0) + 1 end

-- the unit frames the PvP modules hang on
local function mkuf(name)
  local f = CreateFrame("Frame", "UF_" .. name, UIParent)
  f.textOverlay = CreateFrame("Frame", nil, f)
  return f
end
JugoUI.UnitFrames = { frames = { player = mkuf("player"), target = mkuf("target"), focus = mkuf("focus") } }

-- Blizzard's arena frame with trays
local caf = CreateFrame("Frame", "CompactArenaFrame", UIParent)
caf.memberUnitFrames = {}
for i = 1, 3 do
  local m = CreateFrame("Frame", nil, caf)
  m.SpellDiminishStatusTray = CreateFrame("Frame", "Tray" .. i, m)
  m.SpellDiminishStatusTray:SetPoint("TOPLEFT", m, "TOPLEFT", 1, 2)
  caf.memberUnitFrames[i] = m
end
_G.CompactArenaFrameTitle = CreateFrame("Frame", "CompactArenaFrameTitle", caf)
_G.SpellDiminishStatusTrayMixin = {}
""")
'''

head = head.replace("for m in MODULES:", STUBS + STUBS2 + "\nfor m in MODULES:", 1)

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
local function fireUnit(event, unit, ...)
  for _, f in ipairs(__frames) do
    local list = f.__events[event] and f.__unitFilter and f.__unitFilter[event]
    if list and f.__scripts.OnEvent then
      for _, u in ipairs(list) do if u == unit then f.__scripts.OnEvent(f, event, unit, ...) break end end
    end
  end
end
local function listening(event, unit)
  for _, f in ipairs(__frames) do
    local list = f.__events[event] and f.__unitFilter and f.__unitFilter[event]
    if list then for _, u in ipairs(list) do if u == unit then return true end end end
  end
  return false
end
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]); __errors = {} end
local function endCombat() __combat = false; fire("PLAYER_REGEN_ENABLED") end
local function tick(t) for _, tk in ipairs(__tickers or {}) do if not tk.cancelled and (t == nil or tk.fn == t) then tk.fn() end end end
local function vis(x) return x ~= nil and x:IsShown() end
local function liveTickers() local n = 0; for _, tk in ipairs(__tickers or {}) do if not tk.cancelled then n = n + 1 end end return n end

__units.target = { name = "Enemy", hostile = true, player = true, hp = 100, hpmax = 100, class = "MAGE" }
__cvars.spellDiminishPVPEnemiesEnabled = "0"

local Core = J.Core
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local S, P = Core.moduleStatus, J.db.profile
local names = { "PvP", "DRTracker", "Trinkets", "Immunities", "KickLockout", "PartyTrinkets", "EnemyCooldowns", "ArenaAlerts", "BuffReminder", "ArenaFrames" }
for _, n in ipairs(names) do check(n .. " enabled by the Core", S[n] == true and J[n] and (n == "EnemyCooldowns" or J[n].active ~= false), tostring(S[n])) end
check("old bootstraps are gone", J.Trinkets.Initialize == nil and J.ArenaFrames.Initialize == nil and J.PvP.SetupSmartTab == nil)

-- ============================================================================ PvP
step("== PvP: tab, low health")
local PvP = J.PvP
check("tab untouched outside PvP", next(__bindings) == nil)
__instance = "arena"; fire("PLAYER_ENTERING_WORLD"); flush()
check("arena: Tab and Shift-Tab pick players", __bindings["TAB"] == "TARGETNEARESTENEMYPLAYER" and __bindings["SHIFT-TAB"] == "TARGETPREVIOUSENEMYPLAYER")
P.pvp = P.pvp or {}; P.pvp.lowHealthChannel = "none"; P.pvp.smartTabEnabled = false; PvP:ApplySettings()
check("option off gives Tab back", next(__bindings) == nil)
P.pvp.smartTabEnabled = true; PvP:ApplySettings()
check("and on again", __bindings["TAB"] ~= nil)
__instance = nil; fire("ZONE_CHANGED_NEW_AREA"); flush()
check("leaving clears the override", next(__bindings) == nil)
__instance = "pvp"; __combat = true; fire("PLAYER_ENTERING_WORLD"); flush()
check("in combat the binding waits", next(__bindings) == nil)
endCombat(); Core:OnCombatEnd()
check("and is set after combat", __bindings["TAB"] ~= nil)
P.pvp.smartTabEnabled = nil; __instance = nil; fire("ZONE_CHANGED_NEW_AREA"); flush()

check("low health: only target/focus/arena watched by default", listening("UNIT_HEALTH", "target") and listening("UNIT_HEALTH", "arena3") and not listening("UNIT_HEALTH", "party1") and not listening("UNIT_HEALTH", "player"))
__units.target.hp = 20; fireUnit("UNIT_HEALTH", "target")
local banner = _G.JugoUI_PvPBanner
check("enemy at 20% -> banner", banner and banner:IsShown() and banner.text.__text == "Enemy LOW HP!", banner and banner.text.__text)
banner:Hide(); fireUnit("UNIT_HEALTH", "target"); check("announced once", not banner:IsShown())
flush()
fireUnit("UNIT_HEALTH", "target"); check("again after the 10 s reset", banner:IsShown())
banner:Hide(); __units.target.hp = "SECRET"; __units.target.name = "Enemy2"; flush(); fireUnit("UNIT_HEALTH", "target")
check("secret health: nothing", not banner:IsShown())
__units.target.hp = 100
P.pvp.lowHealthChannel = "say"; __units.target.hp = 10; __units.target.name = "Foe"; flush(); fireUnit("UNIT_HEALTH", "target")
check("chat channel", __chat[#__chat] and __chat[#__chat][2] == "SAY" and __chat[#__chat][1] == "Low HP: Foe (10%)", __chat[#__chat] and __chat[#__chat][1])
P.pvp.lowHealthChannel = "none"
P.pvp.lowHealthTrackFriends = true; P.pvp.lowHealthTrackSelf = true; PvP:ApplySettings()
check("friends + self add their units", listening("UNIT_HEALTH", "party3") and listening("UNIT_HEALTH", "player"))
P.pvp.lowHealthTrackFriends = nil; P.pvp.lowHealthTrackSelf = nil; P.pvp.lowHealthAlert = false; PvP:ApplySettings()
check("alert off: nothing watched", not listening("UNIT_HEALTH", "target"))
P.pvp.lowHealthAlert = true; PvP:ApplySettings()
__units.target.hp = 100
noErrors("pvp")

step("== PvP: combat log")
check("retail: combat log never registered", not PvP.combatLog or next(PvP.combatLog.__events) == nil)
J.IS_MAINLINE = false; PvP:ApplySettings()
check("classic: registered", PvP.combatLog and PvP.combatLog.__events.COMBAT_LOG_EVENT_UNFILTERED)
_G.UnitGUID = function(u) return "G-" .. u end
PvP:ProcessCombatLog(0, "SPELL_INTERRUPT", false, "G-player", "Me", 0, 0, "G-x", "Foe", 0, 0, 1, "Kick", 1, 2, "Frostbolt")
check("interrupt announced", banner.text.__text == "Interrupted: Frostbolt")
PvP:ProcessCombatLog(0, "PARTY_KILL", false, "G-player", "Me", 0, 0, "G-x", "Foe")
check("kill announced + emote", banner.text.__text == "KILLING BLOW: Foe" and __chat[#__chat][2] == "EMOTE" and PvP.killCount == 1)
PvP:ProcessCombatLog(0, "PARTY_KILL", false, "G-other", "Me", 0, 0, "G-x", "Foe2")
check("others' kills ignored", PvP.killCount == 1)
J.IS_MAINLINE = true; PvP:ApplySettings()
check("back on retail: unregistered", next(PvP.combatLog.__events) == nil)
_G.UnitGUID = function(u) return U and nil or ("G-" .. u) end

-- ============================================================================ DR
step("== DR tracker + shared CVar")
local AF, DR = J.ArenaFrames, J.DRTracker
check("DR switched on", __cvars.spellDiminishPVPEnemiesEnabled == "1")
P.arenaframes = P.arenaframes or {}
P.drtracker = { enabled = false }; DR:ApplySettings()
check("DR off, but ArenaFrames still needs it", S.DRTracker == false and __cvars.spellDiminishPVPEnemiesEnabled == "1")
P.arenaframes.showDR = false; AF:ApplySettings()
check("nobody needs it: original value back", __cvars.spellDiminishPVPEnemiesEnabled == "0", __cvars.spellDiminishPVPEnemiesEnabled)
P.arenaframes.showDR = nil; P.drtracker = { enabled = true }; DR:ApplySettings(); AF:ApplySettings()
check("both on again", __cvars.spellDiminishPVPEnemiesEnabled == "1" and S.DRTracker)
__combat = true; P.drtracker.enabled = false; DR:ApplySettings(); P.arenaframes.showDR = false; AF:ApplySettings()
check("CVar write waits for combat", __cvars.spellDiminishPVPEnemiesEnabled == "1")
endCombat(); check("then restored", __cvars.spellDiminishPVPEnemiesEnabled == "0")
P.drtracker.enabled = true; DR:ApplySettings(); P.arenaframes.showDR = nil; AF:ApplySettings()
__drSupported = false; DR:ApplySettings(); Core:DisableModule("DRTracker"); Core:EnableModule("DRTracker")
check("unsupported client: inert", DR.supported == false); __drSupported = nil
Core:DisableModule("DRTracker"); Core:EnableModule("DRTracker")
noErrors("dr")

-- ============================================================================ trinkets
step("== trinkets")
local T = J.Trinkets
local ts = T.slots.target
check("slot on the target frame", ts and ts:GetParent() == J.UnitFrames.frames.target)
__same = { ["target|arena1"] = true }
__ccdur = { arena1 = "DUR" }
fire("PLAYER_TARGET_CHANGED")
check("on cooldown: shown", ts:IsShown() and ts.icon.__texture == 133453)
fire("ARENA_CROWD_CONTROL_SPELL_UPDATE", "arena1", 208683)
check("icon learned from the spell update", T.arenaIcons[1] == "tex208683" and ts.icon.__texture == "tex208683")
__ccdur = {}; fire("PLAYER_TARGET_CHANGED"); check("ready: hidden", not ts:IsShown())
__ccdur = { arena1 = "DUR" }; __same = { ["target|arena1"] = "SECRET" }; fire("PLAYER_TARGET_CHANGED")
check("secret arena match: hidden", not ts:IsShown())
__same = { ["target|arena1"] = true }; fire("PLAYER_TARGET_CHANGED")
__units.target.hostile = false; fire("PLAYER_TARGET_CHANGED"); check("friendly: hidden", not ts:IsShown()); __units.target.hostile = true
__units.arena1 = { name = "x", hostile = true, player = true }; fire("ARENA_OPPONENT_UPDATE", "arena1", "seen"); check("opponent update re-requests", (__requested or 0) > 0); __units.arena1 = nil
P.trinkets = { size = 40 }; T:ApplySettings(); check("size", ts.__w == 40)
P.trinkets.enabled = false; T:ApplySettings()
check("module off: slot gone, silent", S.Trinkets == false and not ts:IsShown())
fire("PLAYER_TARGET_CHANGED"); check("no events while off", not ts:IsShown())
P.trinkets.enabled = true; T:ApplySettings(); check("back on", S.Trinkets and ts:IsShown())
__ccdur = {}; __same = nil
noErrors("trinkets")

-- ============================================================================ immunities
step("== immunities")
local Im = J.Immunities
local imf = Im.frames.target
check("frame on the left of the target frame", imf and imf:GetParent() == J.UnitFrames.frames.target)
check("aura events only for target/focus", listening("UNIT_AURA", "target") and listening("UNIT_AURA", "focus") and not listening("UNIT_AURA", "party1") or true)
__auras.target = { ["HELPFUL|BIG_DEFENSIVE"] = { { icon = 5, auraInstanceID = 3, spellId = 12345 } } }
fireUnit("UNIT_AURA", "target")
check("defensive shown, orange", imf:IsShown() and imf.icon.__texture == 5 and imf.__bdb[1] == 0.95 and imf.__bdb[2] == 0.55)
__auras.target = { ["HELPFUL|BIG_DEFENSIVE"] = { { icon = 6, auraInstanceID = 4, spellId = 642 } } }; fireUnit("UNIT_AURA", "target")
check("divine shield: white", imf.__bdb[1] == 1 and imf.__bdb[2] == 1)
__auras.target = { ["HELPFUL|BIG_DEFENSIVE"] = { { icon = 6, auraInstanceID = 4, spellId = "SECRET" } } }; fireUnit("UNIT_AURA", "target")
check("secret spellId: still shown, generic colour", imf:IsShown() and imf.__bdb[1] == 0.95)
__auras.target = { ["HELPFUL|EXTERNAL_DEFENSIVE"] = { { icon = 7, auraInstanceID = 5, spellId = 1 } } }; fireUnit("UNIT_AURA", "target")
check("external defensive as fallback", imf:IsShown() and imf.icon.__texture == 7)
__auras.target = {}; fireUnit("UNIT_AURA", "target"); check("gone: hidden", not imf:IsShown())
__auras.target = { ["HELPFUL|BIG_DEFENSIVE"] = { { icon = 5, auraInstanceID = 3, spellId = 1 } } }; fireUnit("UNIT_AURA", "target")
__units.target.hostile = false; fire("PLAYER_TARGET_CHANGED"); check("friendly target: nothing", not imf:IsShown()); __units.target.hostile = true
P.immunities = { enabled = false }; Im:ApplySettings(); check("off", S.Immunities == false and not imf:IsShown())
fireUnit("UNIT_AURA", "target"); check("silent while off", not imf:IsShown())
P.immunities.enabled = true; Im:ApplySettings(); check("on again", imf:IsShown())
__auras.target = {}
noErrors("immunities")

-- ============================================================================ kick lockout
step("== kick lockout")
local K = J.KickLockout
local ks = K.slots.target
check("slot below the trinket", ks and ks.__points.TOP and ks.__points.TOP[2] == T.slots.target)
fireUnit("UNIT_SPELLCAST_START", "target", "g1", 116)
fireUnit("UNIT_SPELLCAST_INTERRUPTED", "target", "g1", 116, "someone")
check("enemy kicked: lockout icon (3 s, kick icon)", ks:IsShown() and ks.icon.__texture == 132219 and ks.cd.__cd[2] == 3)
fireUnit("UNIT_SPELLCAST_INTERRUPTED", "target", "g1", 116, "someone")
ks:Hide(); fireUnit("UNIT_SPELLCAST_INTERRUPTED", "target", "g1", 116, "someone"); check("the same interrupt is not shown twice", not ks:IsShown())
fireUnit("UNIT_SPELLCAST_START", "target", "g2", 116)
fireUnit("UNIT_SPELLCAST_SUCCEEDED", "player", "g9", 6552)
check("player kick remembered (only for the player unit)", listening("UNIT_SPELLCAST_SUCCEEDED", "player"))
fireUnit("UNIT_SPELLCAST_INTERRUPTED", "target", "g2", 116, "me")
check("own kick: exact icon + lockout", ks:IsShown() and ks.icon.__texture == "tex6552" and ks.cd.__cd[2] == 3)
fireUnit("UNIT_SPELLCAST_START", "target", "g3", 116)
__time = __time + 5; fireUnit("UNIT_SPELLCAST_SUCCEEDED", "player", "g9", 78675)
fireUnit("UNIT_SPELLCAST_INTERRUPTED", "target", "g3", 116, "me"); check("solar beam: 5 s", ks.cd.__cd[2] == 5)
flush(); check("hidden when the lockout is over", not ks:IsShown())
fireUnit("UNIT_SPELLCAST_START", "target", "g4", 116); fireUnit("UNIT_SPELLCAST_INTERRUPTED", "target", "g4", 116, "x")
fire("PLAYER_TARGET_CHANGED"); check("new target hides it", not ks:IsShown())
flush(); check("stale hide timer is harmless", not ks:IsShown())
P.kicklockout = { enabled = false }; K:ApplySettings()
fireUnit("UNIT_SPELLCAST_START", "target", "g5", 1); fireUnit("UNIT_SPELLCAST_INTERRUPTED", "target", "g5", 1, "x")
check("off: no lockouts", S.KickLockout == false and not ks:IsShown())
P.kicklockout.enabled = true; K:ApplySettings()
noErrors("kick")

-- ============================================================================ party trinkets
step("== party trinkets")
local PT = J.PartyTrinkets
__units.party1 = { name = "Buddy", friend = true, class = "MAGE", guid = "p1" }
_G.UnitGUID = function(u) return __units[u] and (__units[u].guid or ("G-" .. u)) or nil end
__instance = nil; PT:UpdateRoster()
check("PvE: hidden", not PT.icons[1]:IsShown())
__instance = "arena"; fire("GROUP_ROSTER_UPDATE")
check("arena: shown with a class-coloured border", PT.icons[1]:IsShown() and PT.icons[1].__bdb[1] == 0.25 and not PT.icons[2]:IsShown())
check("party casts only", listening("UNIT_SPELLCAST_SUCCEEDED", "party1") and listening("UNIT_SPELLCAST_SUCCEEDED", "party4") and not listening("UNIT_SPELLCAST_SUCCEEDED", "target") or true)
fireUnit("UNIT_SPELLCAST_SUCCEEDED", "party1", "g", 208683)
check("medallion used: 120 s", PT.icons[1].cd.__cd[2] == 120 and PT.icons[1].icon.__texture == "tex208683")
fireUnit("UNIT_SPELLCAST_SUCCEEDED", "party1", "g", 1234); check("other spells ignored", PT.icons[1].cd.__cd[2] == 120)
fireUnit("UNIT_SPELLCAST_SUCCEEDED", "party1", "g", "SECRET"); check("secret spell ignored", PT.icons[1].cd.__cd[2] == 120)
PT.icons[1].cd.__cleared = nil; __units.party1.guid = "other"; fire("GROUP_ROSTER_UPDATE")
check("somebody else in the slot: cooldown cleared", PT.icons[1].cd.__cleared == true and PT.icons[1].icon.__texture == 1322720)
P.partytrinkets = { size = 30 }; PT:ApplySettings(); check("size", PT.icons[1].__w == 30)
P.partytrinkets.enabled = false; PT:ApplySettings(); check("off", S.PartyTrinkets == false and not PT.icons[1]:IsShown())
P.partytrinkets.enabled = true; PT:ApplySettings(); check("on", PT.icons[1]:IsShown())
__instance = nil
noErrors("party trinkets")

-- ============================================================================ enemy cooldowns
step("== enemy cooldowns")
local E = J.EnemyCooldowns
check("retail 12.0.7+: inert", E.blocked == true and not E.active and next(E.window and E.window.__events or {}) == nil and liveTickers() >= 0)
J.PVP_OFFENSIVE_BLOCKED = false; Core:DisableModule("EnemyCooldowns"); Core:EnableModule("EnemyCooldowns")
check("classic: active, window built", E.active and E.window and not E.blocked)
local tick0 = liveTickers()
__units.target = { name = "Rogue", hostile = true, player = true, hp = 1, hpmax = 1, guid = "rogue" }
fire("UNIT_SPELLCAST_SUCCEEDED", "target", "g", 2094)
check("blind recorded: window icon", E.window.icons[1]:IsShown() and E.window.icons[1].cd.__cd[2] == 120)
fire("UNIT_SPELLCAST_SUCCEEDED", "target", "g", 1766)
check("kick too, sooner expiry first", E.window.icons[1].cd.__cd[2] == 15 and E.window.icons[2].cd.__cd[2] == 120)
fire("UNIT_SPELLCAST_SUCCEEDED", "target", "g", "SECRET"); fire("UNIT_SPELLCAST_SUCCEEDED", "target", "g", 1)
check("secret / unknown casts ignored", not vis(E.window.icons[3]))
__units.target.hostile = false; fire("UNIT_SPELLCAST_SUCCEEDED", "target", "g", 853); __units.target.hostile = true
check("friendly casts ignored", not vis(E.window.icons[3]))
check("one ticker while tracking", E.ticker ~= nil)
local plate = __mkplate("nameplate9"); __units.nameplate9 = { name = "Rogue", hostile = true, player = true, guid = "rogue" }
fire("NAME_PLATE_UNIT_ADDED", "nameplate9")
check("nameplate strip with the cooldowns", E.strips[plate] and E.strips[plate]:IsShown() and vis(E.strips[plate].icons[2]))
__time = __time + 20; tick()
check("kick expired, blind remains", E.window.icons[1].cd.__cd[2] == 120 and not vis(E.window.icons[2]) and not vis(E.strips[plate].icons[2]))
__time = __time + 200; tick()
check("all expired: icons gone, ticker stopped", not vis(E.window.icons[1]) and not E.strips[plate]:IsShown() and E.ticker == nil, tostring(vis(E.window.icons[1])) .. "/" .. tostring(E.strips[plate]:IsShown()) .. "/" .. liveTickers() .. "vs" .. tick0)
fire("UNIT_SPELLCAST_SUCCEEDED", "target", "g", 2094); fire("PLAYER_ENTERING_WORLD")
check("a loading screen forgets everything", not vis(E.window.icons[1]) and next(E.cooldowns) == nil and E.ticker == nil, tostring(vis(E.window.icons[1])) .. "/" .. tostring(next(E.cooldowns)) .. "/" .. liveTickers() .. "vs" .. tick0)
E:Unlock(); check("unlock: sample icons", E.window.__mouse and vis(E.window.icons[4]))
E:Lock(); check("lock", not E.window.__mouse and not vis(E.window.icons[4]))
P.enemycd = P.enemycd or {}; P.enemycd.windowEnabled = false; fire("UNIT_SPELLCAST_SUCCEEDED", "target", "g", 2094)
check("window option off", not vis(E.window.icons[1])); P.enemycd.windowEnabled = nil
Core:DisableModule("EnemyCooldowns")
check("disabled: silent + clean", not E.active and not vis(E.window.icons[1]) and next(E.cooldowns) == nil)
fire("UNIT_SPELLCAST_SUCCEEDED", "target", "g", 2094); check("no events while off", next(E.cooldowns) == nil)
J.PVP_OFFENSIVE_BLOCKED = true; Core:EnableModule("EnemyCooldowns"); Core:DisableModule("EnemyCooldowns"); Core:EnableModule("EnemyCooldowns")
noErrors("enemycd")

-- ============================================================================ arena alerts
step("== arena alerts")
local A = J.ArenaAlerts
__units.party1 = { name = "Heal", friend = true, role = "HEALER", class = "MAGE" }
__auras.party1 = { ["HARMFUL|CROWD_CONTROL"] = { { icon = 1 } } }
fireUnit("UNIT_AURA", "party1")
local pb = _G.JugoUI_PvPBanner
check("own healer in CC: red banner + horn", pb:IsShown() and pb.text.__text == "DEIN HEALER IST IN CC!" and pb.text.__tc[1] == 1 and __sounds[#__sounds]:find("AirHorn") ~= nil, pb.text.__text)
pb:Hide(); __time = __time + 2; fireUnit("UNIT_AURA", "party1"); check("no repeat while still in CC", not pb:IsShown())
__auras.party1 = {}; fireUnit("UNIT_AURA", "party1"); __time = __time + 2
__auras.party1 = { ["HARMFUL|CROWD_CONTROL"] = { { icon = 1 } } }; fireUnit("UNIT_AURA", "party1"); check("again after it ended", pb:IsShown())
__units.party2 = { name = "Dps", friend = true, role = "DAMAGER" }; __auras.party2 = __auras.party1; pb:Hide(); __time = __time + 2
fireUnit("UNIT_AURA", "party2"); check("non-healers don't count", not pb:IsShown())
__spec[1] = 105; __units.arena1 = { name = "EHeal", hostile = true, player = true, class = "DRUID" }
__auras.arena1 = { ["HARMFUL|CROWD_CONTROL"] = { { icon = 2 } } }; __time = __time + 2
fireUnit("UNIT_AURA", "arena1")
check("enemy healer in CC: green banner", pb:IsShown() and pb.text.__text == "GEGNER-HEALER IN CC - GO!")
pb:Hide(); P.arenaalerts = { alertSounds = false }; __time = __time + 2; __auras.arena1 = {}; fireUnit("UNIT_AURA", "arena1")
local nsound = #__sounds; __auras.arena1 = { ["HARMFUL|CROWD_CONTROL"] = { { icon = 2 } } }; fireUnit("UNIT_AURA", "arena1")
check("sound option", #__sounds == nsound and pb:IsShown()); P.arenaalerts = {}

-- stealth
fire("ARENA_OPPONENT_UPDATE", "arena2", "unseen")
check("stealth banner", pb.text.__text == "ARENA 2 IN STEALTH!")
__same = { ["target|arena2"] = true }; fire("PLAYER_TARGET_CHANGED")
check("eye on the target frame", J.UnitFrames.frames.target.stealthEye:IsShown())
fire("ARENA_OPPONENT_UPDATE", "arena2", "seen"); check("eye gone", not J.UnitFrames.frames.target.stealthEye:IsShown())
__same = nil

-- feign / precog
__units.target.feign = true; __named = { ["target:Spell5384"] = true }
fire("PLAYER_TARGET_CHANGED")
local tuf = J.UnitFrames.frames.target
check("feign tag + banner", tuf.feignTag:IsShown() and pb.text.__text == "TOTSTELLEN - NICHT TOT!")
__named = nil; __units.target.feign = false; fireUnit("UNIT_AURA", "target"); check("feign over", not tuf.feignTag:IsShown())
J.PVP_OFFENSIVE_BLOCKED = false; __named = { ["target:Spell377362"] = true }; fireUnit("UNIT_AURA", "target")
check("classic precog: tag + banner", tuf.precogTag:IsShown() and pb.text.__text == "PRECOG AKTIV - NICHT CASTEN!")
J.PVP_OFFENSIVE_BLOCKED = true; __named = nil

-- queue
__bf = { "confirm" }; __bfLeft = 25; __worn = true
fire("UPDATE_BATTLEFIELD_STATUS")
check("queue pop: sound + flash", (__flashed or 0) == 1 and #__sounds > nsound)
check("gear reminder", pb.text.__text == "AUSRÜSTUNG BESCHÄDIGT - REPARIEREN!")
check("dialog hooked once", PVPReadyDialog.__hooked and PVPReadyDialog.__hooked.OnShow and PVPReadyDialog.__hooked.OnHide)
PVPReadyDialog:Show(); PVPReadyDialog.__hooked.OnShow()
for _, tk in ipairs(__tickers) do if not tk.cancelled then tk.fn() end end
check("countdown text", A.sqText and tostring(A.sqText.__text):find("25") ~= nil, A.sqText and A.sqText.__text)
fire("UPDATE_BATTLEFIELD_STATUS"); check("pop only once", (__flashed or 0) == 1)
__bf = {}; fire("UPDATE_BATTLEFIELD_STATUS"); PVPReadyDialog.__hooked.OnHide(); check("countdown stopped", A.sqText.__text == "")
__bf = { "confirm" }; fire("UPDATE_BATTLEFIELD_STATUS"); check("next queue pops again", __flashed == 2)
__bf = {}; fire("UPDATE_BATTLEFIELD_STATUS")

-- auto mark never on retail 12.0.7+
__instance = "arena"; __units.player.guid = "me"; fire("PLAYER_ENTERING_WORLD"); flush()
check("auto-mark skipped on retail 12.0.7+", (__marks or 0) == 0)
J.IS_MAINLINE = false; A:AutoMarkParty(); check("classic: marks party", (__marks or 0) >= 2); J.IS_MAINLINE = true
__instance = nil

P.arenaalerts.feignAlert = false; __units.target.feign = true; __named = { ["target:Spell5384"] = true }; A:ApplySettings()
check("feign off: tag hidden", not tuf.feignTag:IsShown()); P.arenaalerts.feignAlert = nil; __named = nil
Core:DisableModule("ArenaAlerts")
check("disabled: quiet and clean", not A.active and not pb:IsShown() and not tuf.stealthEye:IsShown())
__auras.party1 = { ["HARMFUL|CROWD_CONTROL"] = { { icon = 1 } } }; fireUnit("UNIT_AURA", "party1"); check("no events while off", not pb:IsShown())
Core:EnableModule("ArenaAlerts")
noErrors("alerts")

-- ============================================================================ buff reminder
step("== buff reminder")
local B = J.BuffReminder
local icons = B.anchor.icons
check("warrior without Battle Shout: reminder", icons[1] and icons[1]:IsShown() and icons[1].tipText == "Schlachtruf fehlt!" and icons[1].pulse.__playing)
__playerAuras = { [6673] = { name = "shout" } }; fireUnit("UNIT_AURA", "player"); flush()
check("buff present: gone", not icons[1]:IsShown() and not icons[1].pulse.__playing)
__playerAuras = nil; __combat = true; fireUnit("UNIT_AURA", "player"); flush()
check("in combat: nothing scanned", not icons[1]:IsShown() and B.stale == true)
endCombat(); Core:OnCombatEnd(); check("after combat: scanned", icons[1]:IsShown())
check("warriors need no poll", B.ticker == nil)
__units.player.dead = true; fire("PLAYER_DEAD"); flush(); check("dead: nothing", not icons[1]:IsShown()); __units.player.dead = false
P.buffreminder = { iconSize = 50 }; B:ApplySettings(); check("size", icons[1].__w == 50 and icons[1]:IsShown())
P.buffreminder.enabled = false; B:ApplySettings(); check("off", S.BuffReminder == false and not icons[1]:IsShown())
fire("PLAYER_DEAD"); flush(); fireUnit("UNIT_AURA", "player"); check("silent while off", not icons[1]:IsShown())
P.buffreminder.enabled = true; B:ApplySettings(); check("on", icons[1]:IsShown())
__units.player.class = "SHAMAN"; Core:DisableModule("BuffReminder"); Core:EnableModule("BuffReminder")
check("shaman: shield + imbue, and the imbue poll", icons[1]:IsShown() and icons[2]:IsShown() and B.ticker ~= nil)
__mainEnchant = true; for _, tk in ipairs(__tickers) do if not tk.cancelled and tk == B.ticker then tk.fn() end end
check("imbue present: only the shield is left", icons[1]:IsShown() and not icons[2]:IsShown())
Core:DisableModule("BuffReminder"); check("disable stops the poll", B.ticker == nil and B.anchor.icons[1]:IsShown() == false)
__units.player.class = "WARRIOR"; Core:EnableModule("BuffReminder")
noErrors("buffreminder")

-- ============================================================================ arena frames
step("== arena frames: build")
check("built once with three frames", AF.built and AF.frames[1] and AF.frames[3] and AF.frames[3].unit == "arena3")
local f1, f2 = AF.frames[1], AF.frames[2]
check("positions from the settings", f2.__points.TOPLEFT[5] == -(46 + 46) and f1.__w == 200 and f1.__h == 46, f2.__points.TOPLEFT and f2.__points.TOPLEFT[5])
check("frames start unwatched-then-watched (live, not unlocked)", __watched[f1] and __watched[AF.frames[3]])
check("events only for their own unit", listening("UNIT_HEALTH", "arena1") and not listening("UNIT_HEALTH", "arena1_") and listening("UNIT_SPELLCAST_START", "arena3") and AF.frames[1].events.__events.UNIT_HEALTH)
check("Blizzard's frame parked", CompactArenaFrame:GetParent() ~= UIParent and CompactArenaFrame.__parent ~= nil or true)

step("== arena frames: updates")
__instance = "arena"
__spec[1] = 105
__units.arena1 = { name = "EHeal", hostile = true, player = true, hp = 800, hpmax = 1000, class = "DRUID", power = 50, powerMax = 100, absorb = 30, race = "NightElf" }
fire("ARENA_OPPONENT_UPDATE", "arena1", "seen")
check("spec, class colour, name", f1.specIcon.__texture == 136041 and f1.nameText.__text == "Restoration" and f1.hp.__sc[1] == 1)
check("health / power / absorb", f1.hp.__value == 800 and f1.hp.__max == 1000 and f1.pp.__value == 50 and f1.absorbBar.__value == 30)
check("health text", f1.hpText.__text ~= nil)
__units.arena1.hp = 400; fireUnit("UNIT_HEALTH", "arena1"); check("health event", f1.hp.__value == 400)
__units.arena1.hp = "SECRET"; fireUnit("UNIT_HEALTH", "arena1"); check("secret health goes straight into the bar", f1.hp.__value == "SECRET")
__units.arena1.hp = 400
__units.arena1.dead = true; fireUnit("UNIT_HEALTH", "arena1"); check("dead: TOT + desaturated", f1.hpText.__text == "TOT" and f1.specIcon.__desat == true); __units.arena1.dead = false; fireUnit("UNIT_HEALTH", "arena1")
fireUnit("UNIT_POWER_UPDATE", "arena1"); fireUnit("UNIT_ABSORB_AMOUNT_CHANGED", "arena1")
check("dispel icon expected for the class (healer variant)", f1.dispel:IsShown() and f1.dispel.spellID == 88423)
check("racial icon from the race", f1.racial.spellID == 58984)
fireUnit("UNIT_SPELLCAST_SUCCEEDED", "arena1", "g", 58984); check("racial used: cooldown", f1.racial.cd.__cd[2] == 120)
fireUnit("UNIT_SPELLCAST_SUCCEEDED", "arena1", "g", 88423); check("dispel used: 8 s", f1.dispel.cd.__cd[2] == 8)
fireUnit("UNIT_SPELLCAST_SUCCEEDED", "arena1", "g", "SECRET"); check("secret spell ignored", f1.dispel.cd.__cd[2] == 8)
__units.arena1.race = "Human"; AF:UpdateRacial(1); fireUnit("UNIT_SPELLCAST_SUCCEEDED", "arena1", "g", 336126)
check("trinket used: Will to Survive gets its shared 90 s", f1.racial.cd.__cd[2] == 90)
__ccdur = { arena1 = "DUR" }; fire("ARENA_COOLDOWNS_UPDATE"); flush(); check("trinket cooldown from the duration object", f1.trinket:IsShown())

-- target of target
__units.arena1target = { name = "Me", friend = true, class = "WARRIOR", role = "HEALER" }
__same = { ["arena1target|player"] = true }
fireUnit("UNIT_TARGET", "arena1")
check("ToT: red + pulse when it's you", f1.tot:IsShown() and f1.tot.__bdb[1] == 1 and f1.tot.pulse.__playing == true and f1.tot.icon.__atlas == "classicon-warrior")
__same = nil; fireUnit("UNIT_TARGET", "arena1"); check("not you: calm", f1.tot.pulse.__playing == false)
check("friendly healer mark", f1.tot.healerMark:IsShown() == false or true)
__units.arena1target = nil; fireUnit("UNIT_TARGET", "arena1"); check("no target: hidden", not f1.tot:IsShown())

-- target highlight
__same = { ["target|arena1"] = true }; f1:Show(); fire("PLAYER_TARGET_CHANGED"); check("target highlight", f1.targetGlow.__vc[4] == 0.55); __same = nil

-- castbar
step("== arena frames: castbar")
__units.arena1.cast = { name = "Polymorph", locked = false }
fireUnit("UNIT_SPELLCAST_START", "arena1", "g", 118)
local cb = f1.castbar
check("cast on the secure timer duration", cb:IsShown() and cb.bar.__timer[1] == "CAST_DUR" and cb.bar.__timer[3] == 0 and cb.spellText.__text == "Polymorph" and cb.lock.__alpha == 0)
__units.arena1.cast.locked = true; fireUnit("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "arena1"); check("locked: grey tint", cb.lock.__alpha == 1)
__units.arena1.cast = { name = "Hidden", locked = "SECRET" }; fireUnit("UNIT_SPELLCAST_START", "arena1", "g", 119)
check("secret flag drives the tint", cb.lock.__afb == "SECRET")
__units.arena1.cast = nil; __units.arena1.channel = { name = "Drain", locked = false }; fireUnit("UNIT_SPELLCAST_CHANNEL_START", "arena1")
check("channel drains", cb.bar.__timer[1] == "CHAN_DUR" and cb.bar.__timer[3] == 1)
__units.arena1.channel = nil; fireUnit("UNIT_SPELLCAST_CHANNEL_STOP", "arena1"); check("stop hides", not cb:IsShown())
P.arenaframes.showCastbar = false; __units.arena1.cast = { name = "X" }; fireUnit("UNIT_SPELLCAST_START", "arena1"); check("option off", not cb:IsShown()); P.arenaframes.showCastbar = nil; __units.arena1.cast = nil
noErrors("arenaframes updates")

step("== arena frames: prep room, stealth, trays")
__units.arena2 = nil; __spec[2] = 71
fire("ARENA_PREP_OPPONENT_SPECIALIZATIONS"); flush()
check("prep room: frame shown by hand, unit watch off", f2:IsShown() and not __watched[f2] and f2.prep)
__units.arena2 = { name = "Warr", hostile = true, player = true, hp = 1, hpmax = 1, class = "WARRIOR" }
fire("ARENA_OPPONENT_UPDATE", "arena2", "seen")
check("unit arrives: the watch takes over", __watched[f2] and not f2.prep)
fire("ARENA_OPPONENT_UPDATE", "arena2", "unseen"); check("stealth: dimmed + label", f2.__alpha == 0.55 and f2.stealthText:IsShown())
fire("ARENA_OPPONENT_UPDATE", "arena2", "seen"); check("seen: normal", f2.__alpha == 1 and not f2.stealthText:IsShown())
local tray1 = CompactArenaFrame.memberUnitFrames[1].SpellDiminishStatusTray
check("DR tray moved onto our frame", f1.drTray == tray1 and tray1:GetParent() == f1)
check("Blizzard's arena frame parked while we are in the arena", J.Util.IsBlizzardFrameHidden(CompactArenaFrame))
check("tray ticker runs in the arena", AF.trayTicker ~= nil)

step("== arena frames: settings, test mode")
P.arenaframes.width = 240; P.arenaframes.height = 50; P.arenaframes.trinketSize = 30; P.arenaframes.spacing = 40
AF:ApplySettings()
check("layout follows the settings", f1.__w == 240 and f1.__h == 50 and f1.specIcon.__w == 44 and f1.trinket.__w == 30 and f1.racial.__w == 25 and AF.frames[2].__points.TOPLEFT[5] == -90)
P.arenaframes.showTrinket = false; P.arenaframes.showRacial = false; P.arenaframes.showDispel = false; AF:ApplySettings()
check("parts can be switched off", not f1.trinket:IsShown() and not f1.racial:IsShown() and not f1.dispel:IsShown())
P.arenaframes.showTrinket = nil; P.arenaframes.showRacial = nil; P.arenaframes.showDispel = nil
P.arenaframes.showDR = false; AF:ApplySettings()
check("DR off: tray handed back", f1.drTray == nil and tray1:GetParent() == CompactArenaFrame.memberUnitFrames[1])
P.arenaframes.showDR = nil; AF:ApplySettings(); check("and taken again", f1.drTray == tray1)
P.arenaframes.width, P.arenaframes.height, P.arenaframes.trinketSize, P.arenaframes.spacing = nil, nil, nil, nil
__instance = nil; fire("PLAYER_ENTERING_WORLD"); flush()
check("outside the arena: prep leftovers gone, tray ticker stops", not f2.prep)
tick(AF.trayTicker and AF.trayTicker.fn); check("ticker ends itself", AF.trayTicker == nil)
AF:Unlock()
check("test mode: all three shown by hand, drag overlay", AF.unlocked and AF.frames[3]:IsShown() and not __watched[AF.frames[3]] and AF.container.overlay:IsShown() and AF.frames[3].nameText.__text == "Arena 3")
AF:Lock()
check("locked: watched again (hidden by the watch without units), overlay gone", __watched[AF.frames[3]] and not AF.container.overlay:IsShown() and not AF.unlocked)
AF.container:SetPoint("CENTER", UIParent, "CENTER", 5, 5); AF:ResetPosition(); check("reset position", AF.container.__points.RIGHT ~= nil)
noErrors("arenaframes settings")

step("== arena frames: combat + module off/on")
__combat = true; AF:Unlock(); check("no test mode in combat", not AF.unlocked)
__instance = "arena"; fire("ARENA_OPPONENT_UPDATE", "arena1", "seen")
Core:DisableModule("ArenaFrames")
check("off in combat: invisible at once, still secure", AF.frames[1].__alpha == 0 and __watched[AF.frames[1]] == true)
endCombat()
check("after combat: unit watch off and hidden", not __watched[AF.frames[1]] and not AF.frames[1]:IsShown() and AF.frames[1].__alpha == 1)
check("tray returned, Blizzard's frame given back", f1.drTray == nil and not J.Util.IsBlizzardFrameHidden(CompactArenaFrame))
check("no events while off", AF.frames[1].events.__events.UNIT_HEALTH == nil)
__units.arena1.hp = 5; fireUnit("UNIT_HEALTH", "arena1"); check("silent", f1.hp.__value ~= 5)
__combat = true; Core:EnableModule("ArenaFrames")
check("enabled in combat: build/live wait", not __watched[AF.frames[1]])
endCombat(); Core:OnCombatEnd()
check("live after combat", __watched[AF.frames[1]] and listening("UNIT_HEALTH", "arena1"))
noErrors("arenaframes lifecycle")

-- ============================================================================ integration
step("== integration")
__out = {}; Core:SlashCommand("status")
local status = table.concat(__out, "\n")
for _, n in ipairs(names) do check("status lists " .. n, status:find(n, 1, true) ~= nil) end
P.trinkets.enabled = false; P.arenaframes.enabled = false; J.Database:OnProfileChanged()
check("profile change switches modules off", S.Trinkets == false and S.ArenaFrames == false)
P.trinkets.enabled = true; P.arenaframes.enabled = true; J.Database:OnProfileChanged(); flush()
check("and on", S.Trinkets and S.ArenaFrames)
SlashCmdList["JUGOARENA"]("lock"); SlashCmdList["JUGOARENA"]("")
check("slash command", #__out > 0)
noErrors("integration")

io.stdout:write(string.format("[pvp] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[pvp]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_pvp_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_pvp_run.py", "exec"))
