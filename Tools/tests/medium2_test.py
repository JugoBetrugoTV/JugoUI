"""Behavioural tests: PrivateAuras, PartyCooldowns, CombatFeedback (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["PrivateAuras/PrivateAuras", "PartyCooldowns/PartyCooldowns", "CombatFeedback/CombatFeedback"]', head, count=1, flags=re.S)

STUBS = r'''
lua.execute(r"""
local noop = function() end
local FM = getmetatable(UIParent)
function FM.HookScript(s, n, f) s.__hs = s.__hs or {}; s.__hs[n] = s.__hs[n] or {}; table.insert(s.__hs[n], f) end
function FM.RegisterUnitEvent(s, e, ...) s.__events[e] = true; s.__unitFilter = { ... } end
function FM.SetCooldown(s, a, b) s.__cd = { a, b } end
function FM.GetName(s) return s.__name end

-- private auras
__anchors, __removed, __nextId = {}, {}, 0
_G.C_UnitAuras = {
  AddPrivateAuraAnchor = function(d) __nextId = __nextId + 1; __anchors[__nextId] = d; return __nextId end,
  RemovePrivateAuraAnchor = function(id) table.insert(__removed, id) end,
}

-- party cooldowns
__n, __raid = 0, false
_G.GetNumGroupMembers = function() return __n end
_G.IsInRaid = function() return __raid end
_G.UnitGUID = function(u) return "G-" .. u end
_G.C_Spell = { GetSpellTexture = function(id) return 1000 + id end }
_G.CooldownFrameTemplate = true
JugoUI.RaidFrames = { partyFrames = {} }
for _, u in ipairs({ "player", "party1", "party2" }) do
  local f = CreateFrame("Button"); f.unit = u
  table.insert(JugoUI.RaidFrames.partyFrames, f)
end

-- combat feedback
_G.AbbreviateNumbers = function(n) return tostring(n) end
_G.DODGE = "Dodge"; _G.MISS = "Miss"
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
    if f.__events[event] and f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, ...) end
  end
end
local function onupdate(frame, dt) frame.__scripts.OnUpdate(frame, dt or 0.5) end
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]); __errors = {} end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end

local Core = J.Core
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local S, P = Core.moduleStatus, J.db.profile
for _, n in ipairs({ "PrivateAuras", "PartyCooldowns", "CombatFeedback" }) do check("enabled at login: " .. n, S[n] == true, S[n]) end
check("empty Character module is gone", J.Character == nil and S.Character == nil)

-- ============================================================================ PrivateAuras
step("== PrivateAuras")
local PA = J.PrivateAuras
check("active, container built", PA.active and PA.container and PA.container:IsShown())
check("4 anchors registered", count(__anchors) == 4)
check("anchor data", __anchors[1].unitToken == "player" and __anchors[1].auraIndex == 1 and __anchors[4].auraIndex == 4
  and __anchors[1].iconInfo.iconWidth == 32)
check("container sized from defaults", PA.container.__w == 4 * (32 + 4) - 4 and PA.container.__h == 32, PA.container.__w)
check("slots laid out", PA.container.slots[2].__points.LEFT[4] == 36, PA.container.slots[2].__points.LEFT and PA.container.slots[2].__points.LEFT[4])
P.privateauras = { enabled = true, size = 40, spacing = 2 }
__removed, __anchors = {}, {}; __nextId = 100
PA:ApplySettings()
check("settings: old anchors removed, new added", #__removed == 4 and count(__anchors) == 4, #__removed)
check("settings: new size", next(__anchors) and __anchors[101].iconInfo.iconWidth == 40 and PA.container.__w == 4 * 42 - 2)
__removed = {}; fire("PLAYER_ENTERING_WORLD")
check("anchors re-asserted after zoning", #__removed == 4)
-- drag
PA:Unlock()
check("unlocked: mouse on", PA.container.__mouse == true and PA.unlocked)
PA.container.__scripts.OnDragStart(PA.container)
check("drag starts only when unlocked", PA.container.__moving == true)
PA.container:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 10, -20)
PA.container.__scripts.OnDragStop(PA.container)
check("position saved", P.privateauras.position and P.privateauras.position.point == "TOPLEFT" and P.privateauras.position.x == 10)
PA:Lock()
check("locked: mouse off, still shown while active", PA.container.__mouse == false and PA.container:IsShown())
PA.container.__scripts.OnDragStart(PA.container); PA.container.__moving = false
PA.container.__scripts.OnDragStart(PA.container)
check("no drag while locked", PA.container.__moving == false)
-- disable
P.privateauras.enabled = false; __removed = {}
PA:ApplySettings()
check("disabled: anchors removed + container hidden", S.PrivateAuras == false and #__removed == 4 and not PA.container:IsShown() and not PA.active)
__nextId = 200; __anchors = {}; fire("PLAYER_ENTERING_WORLD")
check("disabled: no re-registration", count(__anchors) == 0)
PA:Unlock(); check("unlock works while disabled", PA.container:IsShown())
PA:Lock(); check("lock hides again while disabled", not PA.container:IsShown())
P.privateauras.enabled = true; PA:ApplySettings()
check("re-enabled", S.PrivateAuras == true and count(__anchors) == 4)
-- API missing
local add = C_UnitAuras.AddPrivateAuraAnchor
C_UnitAuras.AddPrivateAuraAnchor = nil
P.privateauras.enabled = false; PA:ApplySettings(); P.privateauras.enabled = true; PA:ApplySettings()
check("API missing: no crash, not active", not PA.active)
C_UnitAuras.AddPrivateAuraAnchor = add
noErrors("PrivateAuras")

-- ============================================================================ PartyCooldowns
step("== PartyCooldowns")
local PC = J.PartyCooldowns
local f1, f2 = J.RaidFrames.partyFrames[2], J.RaidFrames.partyFrames[3]   -- party1, party2
check("module running", PC.running and S.PartyCooldowns == true)
check("event registered while option on", (function() for _, f in ipairs(__frames) do if f.__events.UNIT_SPELLCAST_SUCCEEDED then return true end end end)())
fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 871)
check("solo: casts ignored", next(PC.active) == nil)
__n = 3; fire("GROUP_ROSTER_UPDATE"); flush()
__tickers = {}
fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 871)
check("tracked cast stored", PC.active["G-party1"] and PC.active["G-party1"][871].dur == 240)
local row = f1.jugoCDRow
check("row + icon created", row and row.icons[1] and row.icons[1]:IsShown())
check("icon texture + cooldown", row.icons[1].tex.__texture == 1871 and row.icons[1].cd.__cd[2] == 240, row.icons[1].tex.__texture)
check("ticker started", #__tickers == 1 and not __tickers[1].cancelled)
fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 871)
check("one ticker only", #__tickers == 1)
__time = __time + 1
fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 642)
check("second cooldown listed after first", row.icons[2] and row.icons[2]:IsShown() and row.icons[1].cd.__cd[2] == 240 and row.icons[2].cd.__cd[2] == 300)
fire("UNIT_SPELLCAST_SUCCEEDED", "party2", "cast", 12345)
check("untracked spell ignored", PC.active["G-party2"] == nil)
fire("UNIT_SPELLCAST_SUCCEEDED", "party2", "cast", "SECRET")
check("secret spell id ignored", PC.active["G-party2"] == nil)
fire("UNIT_SPELLCAST_SUCCEEDED", "SECRET", "cast", 871)
fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast", 871)
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate3", "cast", 871)
check("non-group units ignored", PC.active["G-target"] == nil and PC.active["G-nameplate3"] == nil)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 2825)
check("player tracked, frame found", PC.active["G-player"] and J.RaidFrames.partyFrames[1].jugoCDRow)
-- icon cap
for _, id in ipairs({ 1022, 6940, 204018, 31821, 1044, 498 }) do __time = __time + 0.1; fire("UNIT_SPELLCAST_SUCCEEDED", "party2", "cast", id) end
check("max 5 icons", f2.jugoCDRow.icons[5] and f2.jugoCDRow.icons[5]:IsShown() and not f2.jugoCDRow.icons[6])
-- expiry
__time = __time + 1000
__tickers[1].fn()
check("everything expired: icons hidden", not row.icons[1]:IsShown() and next(PC.active) == nil)
check("ticker stopped when idle", __tickers[1].cancelled and PC.ticker == nil)
-- roster
fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 871)
fire("GROUP_ROSTER_UPDATE"); flush()
check("roster change clears cooldowns", next(PC.active) == nil and not row.icons[1]:IsShown())
-- scope
__n = 11; fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 871)
check("big group: ignored", next(PC.active) == nil)
__n = 3
P.raidframes = P.raidframes or {}
P.raidframes.partyCDMax = 2
fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 871)
check("partyCDMax respected", next(PC.active) == nil)
P.raidframes.partyCDMax = 10
fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 871)
check("tracking again", PC.active["G-party1"] ~= nil)
P.raidframes.partyCDSize = 26; PC:ApplySettings()
check("size applied", row.icons[1].__w == 26, row.icons[1].__w)
-- option off
P.raidframes.showPartyCooldowns = false; PC:ApplySettings()
check("option off: icons hidden, ticker stopped", not row.icons[1]:IsShown() and PC.ticker == nil)
check("option off: event unregistered", (function() for _, f in ipairs(__frames) do if f.__events.UNIT_SPELLCAST_SUCCEEDED then return false end end return true end)())
P.raidframes.showPartyCooldowns = true; PC:ApplySettings()
check("option on again: event registered", (function() for _, f in ipairs(__frames) do if f.__events.UNIT_SPELLCAST_SUCCEEDED then return true end end end)())
-- module off
fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 871)
P.partycooldowns = { enabled = false }; PC:ApplySettings()
check("module off: stopped + wiped", S.PartyCooldowns == false and not PC.running and next(PC.active) == nil and PC.ticker == nil and not row.icons[1]:IsShown())
check("module off does not touch raidframes settings", P.raidframes.enabled == nil or P.raidframes.enabled ~= false)
fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 871)
check("module off: silent", next(PC.active) == nil)
P.partycooldowns = { enabled = true }; PC:ApplySettings()
check("module back on", S.PartyCooldowns == true and PC.running)
noErrors("PartyCooldowns")

-- ============================================================================ CombatFeedback
step("== CombatFeedback")
local CF = J.CombatFeedback
P.combatfeedback = P.combatfeedback or {}
check("active, anchor built", CF.active and CF.anchor and CF.anchor:IsShown())
check("Blizzard FCT off", __cvars.enableFloatingCombatText == "0" and __cvars.floatingCombatTextCombatDamage == "0")
check("unit event registered for player", CF.eventFrame.__events.UNIT_COMBAT == true and CF.eventFrame.__unitFilter[1] == "player")
local a = CF.anchor
local function shown() local n = 0; for _, t in ipairs(a.strings) do if t:IsShown() then n = n + 1 end end return n end
CF.eventFrame.__scripts.OnEvent(CF.eventFrame, "UNIT_COMBAT", "player", "WOUND", "CRITICAL", 1234, 4)
check("crit damage shown", shown() == 1 and a.animating[1].__text == "-1234!", a.animating[1] and a.animating[1].__text)
check("animation running", a.__scripts.OnUpdate ~= nil)
CF.eventFrame.__scripts.OnEvent(CF.eventFrame, "UNIT_COMBAT", "player", "HEAL", "NORMAL", 500, 2)
check("heal shown", shown() == 2 and a.animating[2].__text == "+500")
CF.eventFrame.__scripts.OnEvent(CF.eventFrame, "UNIT_COMBAT", "player", "DODGE", "NORMAL", 0, 1)
check("miss label shown", shown() == 3 and a.animating[3].__text == "Dodge")
CF.eventFrame.__scripts.OnEvent(CF.eventFrame, "UNIT_COMBAT", "target", "WOUND", "NORMAL", 999, 1)
CF.eventFrame.__scripts.OnEvent(CF.eventFrame, "UNIT_COMBAT", "player", "WOUND", "NORMAL", 0, 1)
CF.eventFrame.__scripts.OnEvent(CF.eventFrame, "UNIT_COMBAT", "player", "WOUND", "NORMAL", "SECRET", "SECRET")
check("other units / zero / secret amounts ignored", shown() == 3)
P.combatfeedback.abbreviate = false
CF.eventFrame.__scripts.OnEvent(CF.eventFrame, "UNIT_COMBAT", "player", "WOUND", "NORMAL", 77, 1)
check("alternate format", a.animating[4].__text == "-77")
onupdate(a, 0.5)
check("strings move", a.animating[1].__points.CENTER and a.animating[1].__points.CENTER[4] ~= 0)
onupdate(a, 1.0)
check("strings fade out and free", shown() == 0 and #a.animating == 0 and a.__scripts.OnUpdate == nil, shown())
for i = 1, 20 do CF.eventFrame.__scripts.OnEvent(CF.eventFrame, "UNIT_COMBAT", "player", "WOUND", "NORMAL", 10 + i, 1) end
check("pool recycles when full", shown() == 12 and #a.animating == 12, shown())
onupdate(a, 2.0)
-- zoning
__cvars.enableFloatingCombatText = "1"; fire("PLAYER_ENTERING_WORLD")
check("Blizzard FCT re-silenced after zoning", __cvars.enableFloatingCombatText == "0")
check("default spot without a player frame", CF.placedOnFrame == false)
local pf = CreateFrame("Frame"); J.UnitFrames = { frames = { player = pf } }
fire("PLAYER_ENTERING_WORLD")
check("moves above the player frame once it exists", CF.placedOnFrame == true and a.__points.BOTTOM and a.__points.BOTTOM[2] == pf)
-- settings
P.combatfeedback.scale = 1.5; CF:ApplySettings()
check("scale applied", a:GetScale() == 1.5)
-- unlock / drag
CF:Unlock()
check("unlock: mouse + demo number", a.__mouse == true and shown() == 1 and a.animating[1].__text == "-1234")
a.__scripts.OnDragStart(a); check("drag allowed while unlocked", a.__moving == true)
a:SetPoint("CENTER", UIParent, "CENTER", 7, 8)
a.__scripts.OnDragStop(a)
check("position saved", P.combatfeedback.position and P.combatfeedback.position.x == 7)
CF:Lock()
check("locked", a.__mouse == false and CF.unlocked == false and a:IsShown())
-- disable
P.combatfeedback.enabled = false; CF:ApplySettings()
check("disabled: Blizzard FCT restored", S.CombatFeedback == false and __cvars.enableFloatingCombatText == "1"
  and __cvars.floatingCombatTextFloatMode == "1" and __cvars.WorldTextScale == "0.9")
check("disabled: unit event gone, anchor hidden, strings freed", next(CF.eventFrame.__events) == nil and not a:IsShown() and shown() == 0)
CF.eventFrame.__scripts.OnEvent(CF.eventFrame, "UNIT_COMBAT", "player", "WOUND", "NORMAL", 99, 1)
check("disabled: nothing floats", shown() == 0)
fire("PLAYER_ENTERING_WORLD"); check("disabled: FCT left to Blizzard", __cvars.enableFloatingCombatText == "1")
CF:Unlock(); check("unlock works while disabled", a:IsShown()); CF:Lock(); check("lock hides again", not a:IsShown())
P.combatfeedback.enabled = true; CF:ApplySettings()
check("re-enabled: FCT silenced again", S.CombatFeedback == true and __cvars.enableFloatingCombatText == "0" and a:IsShown())
check("re-enabled: events back", CF.eventFrame.__events.UNIT_COMBAT == true)
-- disabled from the start
P.combatfeedback.enabled = false; CF:ApplySettings(); __cvars.enableFloatingCombatText = "0"
CF:OnInitialize()
check("start with module off hands FCT back", __cvars.enableFloatingCombatText == "1")
P.combatfeedback.enabled = true; CF:ApplySettings()
noErrors("CombatFeedback")

-- ============================================================================ integration
step("== integration")
__out = {}; Core:SlashCommand("status")
local text = table.concat(__out, "\n")
for _, n in ipairs({ "PrivateAuras", "PartyCooldowns", "CombatFeedback" }) do check("status lists " .. n, text:find(n, 1, true) ~= nil) end
P.privateauras.enabled = false; P.partycooldowns = { enabled = false }; P.combatfeedback.enabled = false
J.Database:OnProfileChanged()
check("profile change disables all", S.PrivateAuras == false and S.PartyCooldowns == false and S.CombatFeedback == false)
P.privateauras.enabled = true; P.partycooldowns = { enabled = true }; P.combatfeedback.enabled = true
J.Database:OnProfileChanged(); flush()
check("profile change re-enables all", S.PrivateAuras and S.PartyCooldowns and S.CombatFeedback)
Core:OnCombatStart(); Core:OnCombatEnd()
noErrors("integration")

io.stdout:write(string.format("[medium2] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[medium2]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_medium2_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_medium2_run.py", "exec"))
