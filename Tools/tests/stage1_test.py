"""Tests: visibility rules, spec profiles, style presets, CVar ledger (v1.8.0)."""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = []', head, count=1, flags=re.S)

TESTS = r'''
load("Core/Config/Config.lua", ns)
lua.execute(r"""
passes, fails = 0, 0
function check(name, cond, extra)
  if cond then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or "")) end
end
local J = JugoUI
local Util = J.Util
local FM = getmetatable(UIParent)
FM.SetAlpha = function(s, a) s.__alpha = a end
FM.GetAlpha = function(s) return s.__alpha == nil and 1 or s.__alpha end
FM.IsMouseOver = function(s) return s.__mouse == true end

__combat, __target, __group, __inst, __mounted = false, false, false, "none", false
_G.InCombatLockdown = function() return __combat end
_G.UnitAffectingCombat = function() return __combat end
_G.UnitExists = function(u) return u == "target" and __target end
_G.IsInGroup = function() return __group end
_G.IsInInstance = function() return __inst ~= "none", __inst end
_G.IsMounted = function() return __mounted end

J.Core:OnInitialize()
local P = J.db.profile
local Vis = J.Visibility

-- ------------------------------------------------------------------------------------------ visibility
check("modes: always / no rule is always visible", Vis.ModeVisible(nil, {}) and Vis.ModeVisible("always", {}))
check("modes: an unknown value is no rule", Vis.ModeVisible("nonsense", {}))
local c = { combat = true, outofcombat = false, target = false, group = false, instance = false, dismounted = true }
check("modes: combat", Vis.ModeVisible("combat", c) and not Vis.ModeVisible("outofcombat", c))
check("modes: combat or target needs one of them", Vis.ModeVisible("combattarget", c) and not Vis.ModeVisible("combattarget", { combat = false, target = false }))
check("modes: dismounted", Vis.ModeVisible("dismounted", c) and not Vis.ModeVisible("dismounted", { dismounted = false }))
check("eight choices for the panel, 'always' first", #Vis.CHOICES == 8 and Vis.CHOICES[1].value == "always")
check("eleven elements with unique keys", #Vis.elements == 11 and Vis.byKey.uf_player and Vis.byKey.chat and Vis.byKey.minimap)

local live = Vis.Conditions()
check("Conditions reads the game state", live.combat == false and live.outofcombat == true and live.target == false and live.group == false and live.instance == false and live.dismounted == true)
__combat, __target, __group, __inst, __mounted = true, true, true, "party", true
live = Vis.Conditions()
check("Conditions follows combat / target / group / instance / mount", live.combat and not live.outofcombat and live.target and live.group and live.instance and not live.dismounted)
__combat, __target, __group, __inst, __mounted = false, false, false, "none", false

local pf, tf, chat = CreateFrame("Frame"), CreateFrame("Frame"), CreateFrame("Frame")
J.UnitFrames = { frames = { player = pf, target = tf } }
J.Chat = { win = chat }
P.visibility = P.visibility or {}
P.visibility.fade = 0            -- instant, for the first checks
local pf0, tf0 = pf.__alpha, tf.__alpha

check("no rule: a Tick touches nothing and reports no active rule", Vis:Tick() == false and pf.__alpha == pf0 and tf.__alpha == tf0)

P.visibility.uf_player = "combat"
check("a rule is active", Vis:Tick() == true)
check("out of combat the player frame fades to the hidden alpha (0), others are untouched", pf.__alpha == 0 and tf.__alpha == tf0, pf.__alpha)
__combat = true
Vis:Tick()
check("in combat it is shown again", pf.__alpha == 1)
__combat = false
P.visibility.hiddenAlpha = 20
Vis:Tick()
check("hidden alpha is a percent (20 -> 0.2)", math.abs(pf.__alpha - 0.2) < 1e-9, pf.__alpha)
P.visibility.hiddenAlpha = 999
Vis:Tick()
check("and is capped at 50%", pf.__alpha == 0.5, pf.__alpha)
P.visibility.hiddenAlpha = 0
pf.__mouse = true
Vis:Tick()
check("mouse over a hidden element reveals it", pf.__alpha == 1)
P.visibility.mouseover = false
Vis:Tick()
check("unless the option is off", pf.__alpha == 0)
P.visibility.mouseover = true
pf.__mouse = false

P.visibility.chat = "target"
Vis:Tick()
check("a second element follows its own rule", chat.__alpha == 0 and pf.__alpha == 0)
__target = true
Vis:Tick()
check("with a target the chat is shown", chat.__alpha == 1 and pf.__alpha == 0)
__target = false

P.visibility.uf_player = "always"
Vis:Tick()
check("removing a rule hands the frame back (alpha 1)", pf.__alpha == 1)
P.visibility.chat = "nonsense"
Vis:Tick()
check("an unknown mode from a hand-edited file counts as no rule", chat.__alpha == 1)

-- a frame whose module resets its alpha is corrected by the next tick
P.visibility.uf_target = "combat"
Vis:Tick()
tf:SetAlpha(1)
Vis:Tick()
check("alpha reset by someone else is corrected", tf.__alpha == 0)
P.visibility.uf_target = nil
Vis:Tick()

-- fading
P.visibility.fade = 0.2
P.visibility.uf_player = "combat"
pf:SetAlpha(1)
Vis:Tick()
check("with a fade time the alpha does not jump", pf.__alpha == 1, pf.__alpha)
for i = 1, 4 do for _, f in ipairs(__frames) do if f.__scripts and f.__scripts.OnUpdate then pcall(f.__scripts.OnUpdate, f, 0.1) end end end
check("but gets there within the fade time", pf.__alpha == 0, pf.__alpha)
P.visibility.fade = 0
P.visibility.uf_player = nil
Vis:Tick()

-- robustness
J.UnitFrames, J.Chat = nil, nil
P.visibility.uf_player = "combat"
check("elements whose module is not loaded are skipped without an error", pcall(Vis.Tick, Vis))
P.visibility.uf_player = nil
Vis.started = true
check("Refresh and the profile hook do not raise", pcall(Vis.Refresh, Vis) and pcall(J.Database.OnProfileChanged, J.Database))
P.visibility = { hiddenAlpha = "abc", fade = {}, mouseover = "x" }
check("garbage in the options falls back to the defaults", pcall(Vis.Tick, Vis))

-- ------------------------------------------------------------------------------------------ spec profiles
local SP = J.SpecProfiles
_G.GetNumSpecializations = function() return 2 end
_G.GetSpecialization = function() return __specIndex or 1 end
_G.GetSpecializationInfo = function(i) return 100 + i, "Spec" .. i, "d", "icon" .. i end
__specIndex = 1
local specs = SP:Specs()
check("the specs of the character", #specs == 2 and specs[1].id == 101 and specs[2].name == "Spec2")
check("current spec id", SP:CurrentSpecID() == 101)
check("nothing mapped: Apply does nothing", SP:Apply() == false)
SP:Set(101, "Healer")
check("the mapping is per character (db.char), not part of the profile", J.db.char.specProfiles[101] == "Healer" and P.specProfiles == nil)
check("Get returns it", SP:Get(101) == "Healer")
SP:Set(101, "")
check("'' clears it", SP:Get(101) == nil)
SP:Set(101, "Healer")
check("a profile that does not exist is not switched to", SP:Apply() == false and J.db:GetCurrentProfile() ~= "Healer")
J.db:SetProfile("Healer"); J.db:SetProfile("Tester - Realm")
check("the existing profiles are the dropdown choices", #SP:Choices() >= 3 and SP:Choices()[1].value == "")
__combat = true
check("in combat the switch waits", SP:Apply() == false and J.db:GetCurrentProfile() == "Tester - Realm")
__combat = false
check("out of combat the mapped profile is loaded", SP:Apply() == true and J.db:GetCurrentProfile() == "Healer")
check("and a second call is a no-op", SP:Apply() == false)
SP:Set(102, "Tester - Realm")
__specIndex = 2
check("changing the spec switches back", SP:Apply() == true and J.db:GetCurrentProfile() == "Tester - Realm")
_G.GetNumSpecializations = nil
check("a client without specs has nothing to map", #SP:Specs() == 0)
_G.GetSpecialization, _G.GetSpecializationInfo = nil, nil
check("and Apply is a no-op there", SP:Apply() == false)
J.Config.Set("@spec", "105", "X")
check("Config.Get/Set reach the per-character map through the '@spec' section", J.Config.Get("@spec", "105", "") == "X")

-- ------------------------------------------------------------------------------------------ style presets
local SPr = J.StylePresets
local S = Util.Surface
check("five presets", #SPr.list == 5 and #SPr:Choices() == 5 and SPr.byId.slate and SPr.byId.glass)
check("slate equals the built-in surface values", SPr.byId.slate.cell[1] == 0.070 and SPr.byId.slate.ring[4] == 0.12)
SPr:ApplySurface("glass")
check("a preset changes the shared tokens in place", S.cell[4] == 0.70 and S.frame[4] == 0.70 and S.ring[4] == 0.20 and S.border[4] == 0.20)
SPr:ApplySurface("no such preset")
check("an unknown preset falls back to slate", S.cell[4] == 0.95 and S.ring[4] == 0.12)
local tableId = S
SPr:ApplySurface("contrast")
check("the table itself is kept (frames hold references)", S == tableId and S.cell[1] == 0.015)
P.general = P.general or {}
P.general.stylePreset = nil
check("Current defaults to slate", SPr:Current() == "slate")
P.general.stylePreset = "bogus"
check("and ignores a bogus saved id", SPr:Current() == "slate")
check("Choose stores the id, applies the tokens", SPr:Choose("graphite") and P.general.stylePreset == "graphite" and S.cell[4] == 0.97)
SPr:Choose("midnight")
check("a preset with an accent sets the theme colour", P.theme.r == 0.35 and P.theme.g == 0.55 and P.theme.b == 1.0)
P.theme.r = 0.9
SPr:Choose("slate")
check("a preset without an accent leaves the theme alone", P.theme.r == 0.9)
check("Choose refuses an unknown id", SPr:Choose("nope") == false)
P.general.stylePreset = "glass"
SPr:Load()
check("Load applies the saved preset at startup", S.cell[4] == 0.70)
SPr:ApplySurface("slate")

-- ------------------------------------------------------------------------------------------ CVar ledger
__cv = { a = "1", b = "5" }
__failSet = false
_G.GetCVar = function(n) return __cv[n] end
_G.SetCVar = function(n, v) if __failSet then error("protected") end __cv[n] = v end
J.db.global.cvarLedger = nil
check("ledger starts empty", Util.CVarLedgerCount() == 0)
check("SetCVar reports success", Util.SetCVar("a", "2") == true and __cv.a == "2")
check("the original is recorded", J.db.global.cvarLedger.a == "1" and Util.CVarLedgerCount() == 1)
Util.SetCVar("a", "3")
check("the FIRST original is kept", J.db.global.cvarLedger.a == "1" and __cv.a == "3")
Util.SetCVar("a", "1")
check("going back to the original clears the entry", J.db.global.cvarLedger.a == nil and Util.CVarLedgerCount() == 0)
Util.SetCVar("b", "5")
check("setting the value it already has records nothing", Util.CVarLedgerCount() == 0)
Util.SetCVar("n", 2.6)
check("a number is handed to the game unchanged", __cv.n == 2.6)
Util.SetCVar("a", "9"); Util.SetCVar("b", "8")
local restored, left = Util.RestoreCVars()
check("RestoreCVars puts everything back", restored == 2 and left == 0 and __cv.a == "1" and __cv.b == "5" and Util.CVarLedgerCount() == 0, restored)
Util.SetCVar("a", "7")
__failSet = true
restored, left = Util.RestoreCVars()
check("a CVar that cannot be set now stays in the ledger", restored == 0 and left == 1 and Util.CVarLedgerCount() == 1)
__failSet = false
check("Util.SetCVar under a protected failure returns false instead of raising", (function() __failSet = true; local ok = Util.SetCVar("a", "5"); __failSet = false; return ok == false end)())
local printed = {}
local oldPrint = Util.Print
local oldGPrint = _G.print
Util.Print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
_G.print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
J.Core:SlashCommand("restore")
check("/jugo restore restores and reports", __cv.a == "1" and Util.CVarLedgerCount() == 0 and #printed >= 1)
Util.Print = oldPrint
_G.print = oldGPrint
local savedDb = J.db
J.db = nil
check("without a database nothing is recorded and nothing raises", pcall(Util.SetCVar, "a", "2") and select(1, Util.RestoreCVars()) == 0)
J.db = savedDb

print(string.format("[stage1] %d passed, %d failed", passes, fails))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[stage1]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''
exec(compile(head + TESTS, "_stage1_run.py", "exec"))
