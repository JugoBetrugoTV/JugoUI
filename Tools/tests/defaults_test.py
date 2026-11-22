"""Tests: JugoUI.Defaults / DefaultProfile are clean and agree with the modules and the settings window."""
import os, re, sys, glob, json

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = []', head, count=1, flags=re.S)
head = head.replace('"Core/Utilities.lua",', '"Core/Utilities.lua", "Core/Design.lua",', 1)
head = head.replace('"Core/Core.lua"]', '"Core/Core.lua", "Core/Skin.lua"]', 1)

TESTS = r'''
lua.execute(r"""
local FM = getmetatable(UIParent)
function FM.GetFontString(s) s.__fs = s.__fs or s:CreateFontString(); return s.__fs end
function FM.HasFocus(s) return s.__focus or false end
function FM.SetPoint(s, p, rel, rp, x, y) s.__points[p] = { p, rel, rp, x, y } end
_G.time = os.time
_G.StaticPopupDialogs = {}; _G.StaticPopup_Show = function() end; _G.UISpecialFrames = {}
_G.GameFontNormal = {}; _G.ChatFontNormal = {}
_G.GetRealmName = function() return "Realm" end; _G.GetCVar = function() return "1" end
_G.Enum = _G.Enum or {}
JugoUI.HAS_ARENA = true; JugoUI.HAS_PVE_MODULE = true
""")
_order = []
for xml in sorted(glob.glob(os.path.join(ADDON, "Modules", "*", "load.xml"))):
    d = os.path.dirname(xml)
    for f in re.findall(r'Script file="([^"]+)"', open(xml, encoding="utf-8").read()):
        _order.append(os.path.join(d, f))
for path in _order:
    rel = os.path.relpath(path, ADDON).replace("\\", "/")
    try:
        load(rel, ns)
    except Exception as e:
        print("could not load", rel, str(e)[:80])
for f in ["Config", "Kit", "Window", "Actions", "Changelog", "Panels1", "Panels2", "Panels3", "Panels4", "Credits"]:
    load("Core/Config/%s.lua" % f, ns)

# --- what the code reads ---------------------------------------------------------------------------------------
sources = ""
for f in glob.glob(os.path.join(ADDON, "Modules", "**", "*.lua"), recursive=True) + [os.path.join(ADDON, "Core", n) for n in
        ("Core.lua", "Utilities.lua", "Midnight.lua", "MinimapButton.lua", "Skin.lua", "Media.lua", "AuraContainer.lua", "Setup.lua", "Database.lua", "Design.lua", "Visibility.lua", "SpecProfiles.lua", "StylePresets.lua")] + [os.path.join(ADDON, "Core", "Config", "Actions.lua")]:
    sources += open(f, encoding="utf-8", errors="replace").read() + "\n"
DYNAMIC = [r"^(player|target|focus)(Buff|Debuff)Size$", r"^(player|target|focus)AurasPerRow$",
           r"^max(Player|Target|Focus)(Buffs|Debuffs)$", r"^show(Player|Target|Focus)(Buffs|Debuffs)$"]
FLAGS = {"_accentGreenV1"}
def is_read(key):
    return key in FLAGS or re.search(r'\b%s\b' % re.escape(key), sources) is not None or any(re.match(p, key) for p in DYNAMIC)
lua.globals().is_read = is_read

lua.execute(r"""
local J = JugoUI
local Core, Config = J.Core, J.Config
passes, fails = 0, 0
function check(name, cond, extra)
  if cond then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or "")) end
end
local D, S = J.Defaults.profile, J.DefaultProfile
local modDefaults, managedKeys = {}, {}
for name, m in pairs(Core.modules) do
  if m.defaults then modDefaults[(m.dbKey or name:lower())] = m.defaults end
  managedKeys[(m.dbKey or name:lower())] = m.autoStart == true
end

-- 1. every key is read by something
local unread = {}
for sec, tbl in pairs(D) do if type(tbl) == "table" then for k in pairs(tbl) do if not is_read(k) then unread[#unread + 1] = "defaults " .. sec .. "." .. k end end end end
for sec, tbl in pairs(S) do if type(tbl) == "table" then for k in pairs(tbl) do if not is_read(k) then unread[#unread + 1] = "seed " .. sec .. "." .. k end end end end
table.sort(unread)
check("no default or seed key is unread", #unread == 0, table.concat(unread, ", "))

-- 2. sections belong to a module or to the core
local KNOWN = { general = true, theme = true, minimapButton = true, media = true, _accentGreenV1 = true, rolePresets = true, currentPreset = true,
                skins = true, positions = false, visibility = true }
local strange = {}
for sec in pairs(D) do if not (modDefaults[sec] or KNOWN[sec] or sec == "unitframes") then strange[#strange + 1] = "defaults " .. sec end end
for sec in pairs(S) do if not (modDefaults[sec] or KNOWN[sec] or sec == "unitframes" or sec == "bigdebuffs" or sec:sub(1, 1) == "_") then strange[#strange + 1] = "seed " .. sec end end
check("every section is a module's or the core's", #strange == 0, table.concat(strange, ", "))
check("afkmode, not afkMode", D.afkMode == nil and S.afkMode == nil)

-- 3. no duplicate truth: a key the module states is not repeated in the defaults
local dup = {}
for sec, tbl in pairs(D) do
  if modDefaults[sec] and type(tbl) == "table" then for k, v in pairs(tbl) do if modDefaults[sec][k] ~= nil and k ~= "enabled" then dup[#dup + 1] = sec .. "." .. k end end end
end
table.sort(dup)
check("defaults do not repeat what the module states", #dup == 0, table.concat(dup, ", "))

-- 4. the seed does not repeat a default
local redundant = {}
local function same(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
for sec, tbl in pairs(S) do
  if type(tbl) == "table" then
    for k, v in pairs(tbl) do
      local d = (type(D[sec]) == "table" and D[sec][k]) or (modDefaults[sec] and modDefaults[sec][k])
      if d ~= nil and same(d, v) then redundant[#redundant + 1] = sec .. "." .. k end
    end
  end
end
table.sort(redundant)
check("the seed lists only values that differ from the defaults", #redundant == 0, table.concat(redundant, ", "))

-- 5. the settings window shows the same defaults the modules use
Config.scrollChild = CreateFrame("Frame")
for _, cat in ipairs(Config:VisibleCategories()) do Config:GetPanel(cat.id) end
local mismatch = {}
for _, e in ipairs(Config.index) do
  if e.setting then
    local sec, key, shown = e.setting[1], e.setting[2], e.setting[3]
    local actual
    if type(D[sec]) == "table" then actual = D[sec][key] end
    if actual == nil and modDefaults[sec] then actual = modDefaults[sec][key] end
    if actual ~= nil and tostring(actual) ~= tostring(shown) then mismatch[#mismatch + 1] = string.format("%s.%s (window %s, code %s)", sec, key, tostring(shown), tostring(actual)) end
  end
end
table.sort(mismatch)
check("window defaults equal the code's defaults", #mismatch == 0, #mismatch .. ": " .. table.concat(mismatch, "; "))

-- 6. a plain table: nothing but data, no function, no cycle
local function plain(t, depth)
  if depth > 12 then return false end
  for k, v in pairs(t) do
    local tv = type(v)
    if tv == "function" or tv == "userdata" then return false end
    if tv == "table" and not plain(v, depth + 1) then return false end
  end
  return true
end
check("defaults and seed are plain data", plain(D, 0) and plain(S, 0))
-- 7. old profiles that stored a bare boolean for a module section are repaired
local old = { chat = true, nameplates = false, theme = true, _accentGreenV1 = true, someFlag = true }
J.Database:Migrate(old)
check("bare booleans become sections (module sections, not flags)", type(old.chat) == "table" and old.chat.enabled == true
      and type(old.nameplates) == "table" and old.nameplates.enabled == false and old._accentGreenV1 == true and old.someFlag == true and old._schema == 2)
J.Core:OnInitialize()
J.db.profile.nameplates = { width = 150 }
J.Database.ResetSection(J.Database, "nameplates")
check("ResetSection drops saved values of a section without defaults", J.db.profile.nameplates == nil)
J.db.profile.theme = { r = 1, g = 1, b = 1, a = 1 }
J.Database.ResetSection(J.Database, "theme")
check("and restores the table defaults of one with them", J.db.profile.theme.b == 0.4)

-- 8. the starting profile reaches new characters, and only them
local function init(saved)
  JugoUIDB = saved
  J.db = nil
  J.Database:Initialize()
  return J.db.profile
end
local p1 = init(nil)
check("no saved data: the seed is applied", p1.nameplates.width == 150 and p1.theme.r == 0.2 and p1._schema == 2, p1.nameplates and p1.nameplates.width)
check("the interface language is not part of it", p1.general.language == nil)
check("it adds to the defaults instead of replacing sections", p1.unitframes.positions ~= nil and p1.unitframes.portraitStyle == "2d", tostring(p1.unitframes.positions) .. "|" .. tostring(p1.unitframes.portraitStyle) .. "|" .. tostring(p1.unitframes.showHP))
local p2 = init({ profileKeys = { ["Tester - Realm"] = "Tester - Realm" }, profiles = { ["Tester - Realm"] = { _schema = 2, nameplates = { width = 99 } } } })
check("an existing profile is left alone", p2.nameplates.width == 99 and p2.theme.r == 0)
local p3 = init({ profileKeys = { ["Tester - Realm"] = "Tester - Realm" }, profiles = { ["Tester - Realm"] = {} } })
check("an empty saved profile counts as new", p3.nameplates.width == 150)
local p4 = init({ profileKeys = { ["Other - Realm"] = "Other - Realm" }, profiles = { ["Other - Realm"] = { _schema = 2, nameplates = { width = 99 } } } })
check("a new character of an old account is seeded", p4.nameplates.width == 150)
local p5 = init({ profileKeys = { ["Tester - Realm"] = "Shared" }, profiles = { Shared = { _schema = 2, nameplates = { width = 70 } } } })
check("a character on a shared profile keeps it", p5.nameplates.width == 70)
print(string.format("[defaults] %d passed, %d failed", passes, fails))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[defaults]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''
full = head + TESTS
exec(compile(full, "_defaults_test_run.py", "exec"))
