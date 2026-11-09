"""Tests: Compat never writes into Blizzard's tables or globals (taint), and the shims still work."""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = []', head, count=1, flags=re.S)

SETUP = r'''
lua.execute(r"""
passes, fails = 0, 0
function check(name, cond, extra)
  if cond then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or "")) end
end
function keys(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end

-- a classic-like client: old spell/aura globals, real (but incomplete) C_Spell / C_UnitAuras tables,
-- no specialization API
JugoUI.IS_MAINLINE = false
_G.GetSpecialization, _G.GetSpecializationInfo = nil, nil
_G.GetSpellTexture = function(id) return "tex" .. id end
_G.GetSpellInfo = function(id) return "Spell" .. id, nil, "icon" .. id, 1500, 0, 40, id end
_G.GetSpellCharges = function(id) return 2, 3, 10, 5, 1 end
_G.GetSpellCooldown = function(id) return 1, 2, 1, 1 end
_G.UnitAura = function(unit, i, filter)
  if i == 1 then return "Buff", "icon", 3, "Magic", 10, 20, "player", false, nil, 4242 end
end
realGetName = function(id) return "RealName" .. id end
_G.C_Spell = { GetSpellName = realGetName }
_G.C_UnitAuras = { GetDebuffDataByIndex = function() return "real-debuff" end }
spellKeysBefore, auraKeysBefore = keys(C_Spell), keys(C_UnitAuras)
gBefore = {}; gBefore.gBefore = true
for k in pairs(_G) do gBefore[k] = true end
""")
load("Core/Compat.lua", ns)
lua.execute(r"""
local J = JugoUI
-- 1. nothing was written into Blizzard's tables or the global namespace
check("C_Spell gained no keys", keys(C_Spell) == spellKeysBefore)
check("C_UnitAuras gained no keys", keys(C_UnitAuras) == auraKeysBefore)
check("no GetSpecialization / GetSpecializationInfo global appeared", _G.GetSpecialization == nil and _G.GetSpecializationInfo == nil)
local newGlobals = {}
for k in pairs(_G) do if not gBefore[k] then newGlobals[#newGlobals + 1] = k end end
check("no new globals at all", #newGlobals == 0, table.concat(newGlobals, ","))

-- 2. the C_Spell view: the client's own function wins, shims fill the gaps
local V = J.CSpell
check("view returns the real function when the client has it", V.GetSpellName == realGetName)
check("view fills a gap with the shim", V.GetSpellTexture(5) == "tex5")
local info = V.GetSpellInfo(7)
check("GetSpellInfo shim packs the table", info and info.name == "Spell7" and info.iconID == "icon7" and info.spellID == 7)
local ch = V.GetSpellCharges(1)
check("GetSpellCharges shim", ch and ch.currentCharges == 2 and ch.maxCharges == 3)
check("GetSpellCooldown shim", V.GetSpellCooldown(1).duration == 2)
check("an unknown name is nil, not an error", V.NoSuchThing == nil)
check("the view is read-only", not pcall(function() V.GetSpellTexture = 1 end))

-- 3. auras through SafeAuras: real functions first, shims for the rest
local A = J.SafeAuras
check("SafeAuras: the real function wins", A.GetDebuffDataByIndex("target", 1) == "real-debuff")
local b = A.GetBuffDataByIndex("player", 1)
check("SafeAuras: the shim fills the gap", b and b.name == "Buff" and b.applications == 3 and b.isHelpful == true and b.dispelName == "Magic")
check("SafeAuras: an index past the end gives nil", A.GetBuffDataByIndex("player", 2) == nil)
local p = A.GetPlayerAuraBySpellID(4242)
check("SafeAuras: by spell id through the shim", p and p.spellId == 4242)
check("SafeAuras: unknown spell id", A.GetPlayerAuraBySpellID(1) == nil)
check("the real C_UnitAuras still has no shim keys afterwards", keys(C_UnitAuras) == auraKeysBefore)

-- 4. spec helpers
check("API.GetSpecialization: nil without the API", J.API.GetSpecialization() == nil and J.API.GetSpecializationInfo(1) == nil)
_G.GetSpecialization = function() return 2 end
_G.GetSpecializationInfo = function(i) return i, "Frost" end
check("API.GetSpecialization: forwards when the client has it", J.API.GetSpecialization() == 2 and select(2, J.API.GetSpecializationInfo(2)) == "Frost")

-- 5. on mainline Compat adds the views and helpers but no shims
J.IS_MAINLINE = true
check("RegEvent exists", type(J.RegEvent) == "function")
print(string.format("[compat] %d passed, %d failed", passes, fails))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[compat]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''
exec(compile(head + SETUP, "_compat_run.py", "exec"))
