"""Behavioural tests: PvE module (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["PvE/PvE"]', head, count=1, flags=re.S)
head = head.replace('"Core/Core.lua"]', '"Core/Core.lua", "Core/Skin.lua"]', 1)

STUBS = r'''
lua.execute(r"""
local FM = getmetatable(UIParent)
JugoUI.T = JugoUI.T or function(s) return s end
JugoUI.Media = JugoUI.Media or { textures = {} }
function FM.SetPoint(s, p, rel, rp, x, y)
  s.__points[p] = { p, rel, rp, x, y }; s.__lastPoint = { p, rel, rp, x, y }
end
function FM.RegisterUnitEvent(s, e, ...) s.__events[e] = true; s.__unitFilter = s.__unitFilter or {}; s.__unitFilter[e] = { ... } end
function FM.HookScript(s, n, fn) s.__hooked = s.__hooked or {}; s.__hooked[n] = fn end
function FM.SetAttribute(s, k, v) s.__attr = s.__attr or {}; s.__attr[k] = v end
function FM.SetTextColor(s, r, g, b) s.__tc = { r, g, b } end
function FM.SetBackdropColor(s, r, g, b, a) s.__bd = { r, g, b, a } end
function FM.SetScale(s, v) s.__scale = v end
function FM.SetStatusBarColor(s, r, g, b) s.__sc = { r, g, b } end
function FM.SetVertexColor(s, r, g, b, a) s.__vc = { r, g, b, a } end
local baseCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
  local f = baseCreate(kind, name, parent, template)
  f.__parent = parent; f.__template = template
  return f
end
_G.GameTooltip.SetOwner = function() end; _G.GameTooltip.SetText = function() end; _G.GameTooltip.Show = function() end; _G.GameTooltip.Hide = function() end
_G.GameTooltip.AddLine = function(s, t) __tip = __tip or {}; table.insert(__tip, t) end
_G.GameTooltip.AddDoubleLine = function(s, a, b) __tip = __tip or {}; table.insert(__tip, a .. "|" .. b) end

_G.RAID_CLASS_COLORS.WARRIOR = { r = .78, g = .61, b = .43 }
_G.IsInInstance = function() return __instance ~= nil, __instance end
_G.IsInGroup = function() return __group end
_G.IsPlayerSpell = function(id) return __known and __known[id] end
_G.UnitIsGroupLeader = function() return __leader end
_G.UnitIsGroupAssistant = function() return false end
__actions = {}
_G.DoReadyCheck = function() table.insert(__actions, "ready") end
_G.InitiateRolePoll = function() table.insert(__actions, "roles") end
_G.C_PartyInfo = { DoCountdown = function(n) table.insert(__actions, "count" .. n) end, ConvertToRaid = function() table.insert(__actions, "raid") end }
_G.Enum = _G.Enum or {}
_G.Enum.StartTimerType = { PlayerCountdown = 3 }
_G.Enum.WeeklyRewardChestThresholdType = { Raid = 3, Activities = 1, World = 6, RankedPvP = 2 }

-- challenge mode
__mplus = nil
_G.C_ChallengeMode = {
  GetActiveChallengeMapID = function() return __mplus and __mplus.map end,
  GetMapUIInfo = function() return "Mists of Tirna Scithe", 1, 1800 end,
  GetActiveKeystoneInfo = function() return __mplus.level, __mplus.affixes end,
  GetAffixInfo = function(id) return "Affix" .. id, "desc" .. id, 100 + id end,
  GetDeathCount = function() return __mplus.deaths, __mplus.lost end,
}
_G.C_MythicPlus = { GetSeasonBestAffixScoreInfoForMap = function() return nil, 245 end }
_G.C_Scenario = { GetStepInfo = function() return "x", "y", #__mplus.criteria end }
_G.C_ScenarioInfo = { GetCriteriaInfo = function(i) return __mplus.criteria[i] end }
__elapsed = 0
_G.GetWorldElapsedTimers = function() return { 1 } end
_G.GetWorldElapsedTime = function() return "t", __elapsed end

-- vault
__vault = {}
_G.C_WeeklyRewards = { GetActivities = function() return __vault end }

-- rez + lust
__charges = nil
_G.C_Spell = { GetSpellCharges = function(id) return __charges end }
__auras = {}
_G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return __auras[id] end }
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
    local list = f.__events[event] and f.__unitFilter and f.__unitFilter[event]
    if list and f.__scripts.OnEvent then for _, u in ipairs(list) do if u == unit then f.__scripts.OnEvent(f, event, unit) break end end end
  end
end
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]); __errors = {} end
local function endCombat() __combat = false; fire("PLAYER_REGEN_ENABLED") end
local function vis(x) return x ~= nil and x:IsShown() end
local function tick() for _, tk in ipairs(__tickers or {}) do if not tk.cancelled then tk.fn() end end end
local function liveTickers() local n = 0; for _, tk in ipairs(__tickers or {}) do if not tk.cancelled then n = n + 1 end end return n end

local Core = J.Core
Core:OnInitialize(); Core:OnEnable(); flush()
noErrors("startup")
local S, P = Core.moduleStatus, J.db.profile
local PvE = J.PvE
check("enabled by the Core, nothing built yet", S.PvE == true and PvE.active and not PvE.mplusFrame and not PvE.raidFrame and liveTickers() == 0)
check("old bootstrap helpers are gone", PvE.EnsureDB == nil and PvE.RegisterEvents == nil and PvE.RegisterSlash == nil)
check("slash commands", SlashCmdList.JUGOPULL and SlashCmdList.JUGOVAULT and SlashCmdList.JUGOMPLUS)

-- ============================================================================ M+
step("== Mythic+")
__mplus = { map = 375, level = 12, affixes = { 9, 10, 8 }, deaths = 3, lost = 15,
  criteria = { { isWeightedProgress = true, totalQuantity = 300, quantity = 120, quantityString = "40%", completed = false },
               { completed = true }, { completed = false } } }
__elapsed = 600
fire("CHALLENGE_MODE_START")
local m = PvE.mplusFrame
check("dashboard built and shown", m and m:IsShown())
check("title: level, dungeon, score", m.title.__text:find("+12", 1, true) and m.title.__text:find("Mists", 1, true) and m.title.__text:find("245", 1, true), m.title.__text)
check("affix icons", m.affixes[1].frame:IsShown() and m.affixes[1].icon.__texture == 109 and m.affixes[3].frame:IsShown() and not m.affixes[4].frame:IsShown())
check("timer: +3 pace, remaining time", m.timerBar.__value > 0.6 and m.timerBar.__sc[2] == 0.8 and m.timerText.__text == "20:00 / 30:00" and m.paceText.__text == "+3 Pace", m.timerText.__text)
check("trash percent from the quantity string", m.forcesBar:IsShown() and m.forcesBar.__value == 40 and m.forcesText.__text:find("40%%") ~= nil, m.forcesText.__text)
check("bosses and deaths", m.bossText.__text:find("1/2") ~= nil and m.deaths.__text == "Tode: 3  (+15s)", m.deaths.__text)
check("+3 threshold tick placed", m.tick.__points.LEFT ~= nil)
check("ticker runs while it is shown", liveTickers() == 1)
__elapsed = 1500; tick()
check("later: +2 pace", m.paceText.__text == "+2 Pace" and m.timerBar.__sc[1] == 0.9)
__elapsed = 1900; tick(); check("over time", m.paceText.__text == "über Zeit" and m.timerText.__text == "0:00 / 30:00")
m.timerBar.__scripts.OnEnter(m.timerBar); check("hover tooltip works (FmtTime was nil before)", __tip and __tip[2] and __tip[2]:find("30:00") ~= nil)
m.affixes[1].frame.__scripts.OnEnter(m.affixes[1].frame); check("affix tooltip", __tip[#__tip] == "desc9")
__mplus.criteria[1].completed = true; fire("SCENARIO_CRITERIA_UPDATE"); check("forces complete", m.forcesText.__text == "Trash: 100%")
__mplus.criteria[1] = { isWeightedProgress = true, totalQuantity = 1, quantity = 1 }; __mplus.deaths = 0; fire("SCENARIO_UPDATE")
check("single-value forces, no deaths", m.deaths.__text == "Tode: 0")
__mplus = nil; fire("CHALLENGE_MODE_COMPLETED")
check("run over: hidden", not m:IsShown())
tick(); check("ticker stops when nothing needs it", liveTickers() == 0)
P.pve = P.pve or {}
__mplus = { map = 375, level = 5, affixes = {}, deaths = 0, lost = 0, criteria = {} }
P.pve.mplus = false; PvE:ApplySettings(); check("option off", not m:IsShown()); P.pve.mplus = nil; PvE:ApplySettings(); check("option on", m:IsShown())
__mplus = nil; PvE:Refresh()
PvE:TestMPlus(); check("test mode sample", m:IsShown() and m.title.__text:find("Test-Dungeon", 1, true) ~= nil and m.timerText.__text == "16:30 / 30:00")
fire("SCENARIO_UPDATE"); check("test mode survives updates", m:IsShown())
flush(); check("and ends by itself", not m:IsShown() and not m._testMode)
noErrors("mplus")

-- ============================================================================ positions
step("== positions")
m.__lastPoint = { "TOPLEFT", UIParent, "TOPLEFT", 50, -60 }
m.__scripts.OnDragStop(m)
local saved = P.pve.positions and P.pve.positions.mplus
check("position saved as { point, relPoint, x, y }", saved and saved[1] == "TOPLEFT" and saved[3] == 50 and saved[4] == -60)
PvE:RestorePosition(m, "mplus", "TOP", 0, -120)
check("restored with the right arguments (was shifted before)", m.__points.TOPLEFT and m.__points.TOPLEFT[3] == "TOPLEFT" and m.__points.TOPLEFT[4] == 50 and m.__points.TOPLEFT[5] == -60)
__shift = false; m.__moving = false; m.__scripts.OnDragStart(m); check("no drag without shift", not m.__moving)
__shift = true; m.__scripts.OnDragStart(m); check("shift drags", m.__moving); __shift = false

-- ============================================================================ pull
step("== pull timer")
fire("START_TIMER", 3, 8, 10)
local pf = PvE.pullFrame
check("countdown overlay from the group timer (remaining, not total)", pf:IsShown() and pf.__scripts.OnUpdate ~= nil)
pf.__scripts.OnUpdate(pf); check("number shown", pf.num.__text == "8")
__time = __time + 6; pf.__scripts.OnUpdate(pf); check("last seconds are red", pf.num.__tc[1] == 0.95 and pf.num.__text == "2")
__time = __time + 3; pf.__scripts.OnUpdate(pf); check("hides itself", not pf:IsShown() and pf.__scripts.OnUpdate == nil)
fire("START_TIMER", 1, 8, 8); check("other timer types ignored", not pf:IsShown())
fire("START_TIMER", 3, 5, 5); fire("STOP_TIMER_OF_TYPE", 3); check("cancelled countdown hides", not pf:IsShown())
__group = true; __actions = {}
SlashCmdList.JUGOPULL("8"); check("/pull 8 broadcasts and shows", __actions[1] == "count8" and pf:IsShown())
SlashCmdList.JUGOPULL("0"); check("/pull 0 cancels", __actions[2] == "count0" and not pf:IsShown())
SlashCmdList.JUGOPULL("1"); check("short pulls are clamped to 3 s", __actions[3] == "count3")
SlashCmdList.JUGOPULL(""); check("default 8 s", __actions[4] == "count8")
P.pve.pull = false; PvE:ApplySettings(); check("overlay option off hides it", not pf:IsShown())
fire("START_TIMER", 3, 5, 5); check("and stays off", not pf:IsShown()); P.pve.pull = nil
Core:DisableModule("PvE"); __actions = {}
SlashCmdList.JUGOPULL("8"); check("module off: /pull still broadcasts, no overlay", __actions[1] == "count8" and not pf:IsShown())
Core:EnableModule("PvE")
noErrors("pull")

-- ============================================================================ raid tools
step("== raid tools")
__group = false; PvE:Refresh(); check("solo: hidden", not vis(PvE.raidFrame))
__group = true; fire("GROUP_ROSTER_UPDATE")
local rf = PvE.raidFrame
check("in a group: panel shown", rf and rf:IsShown())
local macros = {}
for _, f in ipairs(__frames) do if f.__template and f.__template:find("SecureActionButtonTemplate") and f.__attr then macros[#macros + 1] = f.__attr.macrotext end end
check("nine secure macro buttons (/wm 1-8, /cwm)", #macros == 9 and macros[1] == "/wm 1" and macros[9] == "/cwm", #macros)
local function btn(label) for _, f in ipairs(__frames) do if f.__template == "BackdropTemplate" and f.text and f.text.__text == label then return f end end end
__leader = false; btn("Bereit-Prüfung").__scripts.OnClick(); check("ready check needs lead", __actions[#__actions] ~= "ready")
__leader = true; btn("Bereit-Prüfung").__scripts.OnClick(); btn("Rollen-Abfrage").__scripts.OnClick()
check("leader: ready check + role poll", __actions[#__actions - 1] == "ready" and __actions[#__actions] == "roles")
btn("In Schlachtzug umwandeln").__scripts.OnClick(); check("convert", __actions[#__actions] == "raid")
__group = false; fire("GROUP_ROSTER_UPDATE"); check("left the group: hidden", not rf:IsShown())
__combat = true; __group = true; fire("GROUP_ROSTER_UPDATE")
check("in combat the panel waits", not rf:IsShown())
endCombat(); Core:OnCombatEnd(); check("shown after combat", rf:IsShown())
__combat = true; __group = false; fire("GROUP_ROSTER_UPDATE"); check("hide waits too", rf:IsShown()); endCombat(); check("then hidden", not rf:IsShown())
__group = true; P.pve.raidTools = false; PvE:ApplySettings(); check("option off", not rf:IsShown()); P.pve.raidTools = nil; PvE:ApplySettings(); check("on", rf:IsShown())
noErrors("raid tools")

-- ============================================================================ vault
step("== vault")
__vault = {}
SlashCmdList.JUGOVAULT(); local vf = PvE.vaultFrame
check("empty week", vf:IsShown() and vf.lines[1].__text:find("noch keine") ~= nil)
SlashCmdList.JUGOVAULT(); check("toggles off", not vf:IsShown())
__vault = { { type = 1, index = 2, progress = 4, threshold = 4 }, { type = 1, index = 1, progress = 1, threshold = 1 },
            { type = 3, index = 1, progress = 0, threshold = 2 } }
SlashCmdList.JUGOVAULT()
check("categories in a stable order, sorted thresholds", vf.lines[1].__text:find("Schlachtzug") ~= nil and vf.lines[2].__text:find("Mythisch") ~= nil
      and vf.lines[2].__text:find("1/1.*4/4") ~= nil and vf.__h == 34 + 2 * 22 + 16, vf.lines[2].__text)
__vault = { { type = 1, index = 1, progress = 1, threshold = 1 } }; fire("WEEKLY_REWARDS_UPDATE"); check("live update while open", vf.lines[1].__text:find("Mythisch") ~= nil)
vf:Hide()
noErrors("vault")

-- ============================================================================ raid cooldowns
step("== battle rez + lust")
__instance = "raid"; __known = { [20484] = true }
__charges = { currentCharges = 2 }
fire("PLAYER_ENTERING_WORLD")
local bf = PvE.brezFrame
check("shown in a raid group", bf and bf:IsShown() and bf.rezText.__text == "Battle-Rez: 2" and bf.lustText.__text == "Lust bereit")
check("ticker while shown", liveTickers() == 1)
__charges = { currentCharges = 0, cooldownStartTime = __time, cooldownDuration = 600 }; tick()
check("no charge: time to the next", bf.rezText.__text == "Rez in 10:00", bf.rezText.__text)
__charges = { currentCharges = "SECRET" }; tick(); check("secret charges: icon hidden, no error", not bf.rezIcon:IsShown())
__charges = { currentCharges = 0, cooldownStartTime = "SECRET", cooldownDuration = "SECRET" }
-- the Plain guard makes currentCharges plain (0) here
tick(); check("secret cooldown numbers: generic text", bf.rezText.__text == "Rez lädt")
__auras[2825] = { expirationTime = __time + 30 }; fireUnit("UNIT_AURA", "player")
check("player aura event: lust active with seconds", bf.lustText.__text == "Lust aktiv (30s)")
__auras[2825] = { expirationTime = "SECRET" }; tick(); check("secret expiry: no countdown", bf.lustText.__text == "Lust aktiv")
__auras[2825] = nil; __auras[57724] = {}; fireUnit("UNIT_SPELLCAST_SUCCEEDED", "player"); check("sated", bf.lustText.__text == "Lust verbraucht")
__known = {}; __charges = nil; tick(); check("no rez spell: icon hidden", not bf.rezIcon:IsShown())
__instance = nil; fire("PLAYER_ENTERING_WORLD"); check("outside instances: hidden", not bf:IsShown()); tick(); check("ticker stops", liveTickers() == 0)
__instance = "party"; P.pve.battleRez = false; PvE:ApplySettings(); check("option off", not bf:IsShown()); P.pve.battleRez = nil
__instance = nil; __auras = {}
noErrors("brez")

-- ============================================================================ combat timer
step("== combat timer")
Core:OnCombatStart()
local ct = PvE.ctFrame
check("combat starts the timer", ct and ct:IsShown() and PvE.combatRunning and liveTickers() == 1)
__time = __time + 75; tick(); check("elapsed time", ct.text.__text == "1:15")
fire("ENCOUNTER_START"); check("boss pull restarts it", ct.text.__text == "0:00")
__time = __time + 20; tick(); fire("ENCOUNTER_END"); check("encounter end stops it, final time stays", ct:IsShown() and not PvE.combatRunning and ct.text.__text == "0:20")
flush(); check("hides a moment later", not ct:IsShown())
Core:OnCombatStart(); Core:OnCombatEnd(); Core:OnCombatStart(); flush()
check("a new fight cancels the old hide", ct:IsShown() and PvE.combatRunning)
tick(); Core:OnCombatEnd(); flush(); tick(); check("ticker stops after the fight", liveTickers() == 0)
P.pve.combatTimer = false; Core:OnCombatStart(); check("option off: no timer", not ct:IsShown()); P.pve.combatTimer = nil
noErrors("combat timer")

-- ============================================================================ off / on
step("== disable / enable")
__mplus = { map = 375, level = 5, affixes = {}, deaths = 0, lost = 0, criteria = {} }; __group = true; __instance = "party"; __known = { [20484] = true }; __charges = { currentCharges = 1 }
PvE:Refresh(); Core:OnCombatStart()
check("everything on screen", m:IsShown() and rf:IsShown() and bf:IsShown() and ct:IsShown())
P.pve.enabled = false; PvE:ApplySettings()
check("module off: panels gone, ticker stopped, silent", S.PvE == false and not m:IsShown() and not rf:IsShown() and not bf:IsShown() and not ct:IsShown() and liveTickers() == 0)
fire("GROUP_ROSTER_UPDATE"); fire("CHALLENGE_MODE_START"); Core:OnCombatStart(); check("no events while off", not m:IsShown() and not rf:IsShown() and not ct:IsShown())
SlashCmdList.JUGOMPLUS(); check("explicit test still works", m:IsShown()); flush(); check("and ends", not m:IsShown())
P.pve.enabled = true; PvE:ApplySettings(); check("back on", S.PvE and m:IsShown() and rf:IsShown() and bf:IsShown())
P.pve.enabled = false; J.Database:OnProfileChanged(); check("profile change switches it off", S.PvE == false)
P.pve.enabled = true; J.Database:OnProfileChanged(); check("and on", S.PvE == true)
__out = {}; Core:SlashCommand("status"); check("status lists PvE", table.concat(__out, "\n"):find("PvE", 1, true) ~= nil)
noErrors("lifecycle")

io.stdout:write(string.format("[pve] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[pve]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_pve_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_pve_run.py", "exec"))
