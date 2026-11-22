"""Behavioural tests: localisation (Lua 5.1 via lupa)."""
import os, re, sys, glob

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = []', head, count=1, flags=re.S)
head = head.replace('"Core/Utilities.lua",', '"Core/Utilities.lua", "Core/Design.lua",', 1)
head = head.replace('"Core/Core.lua"]', '"Core/Core.lua", "Core/Skin.lua"]', 1)
head += '''
for f in ["Core", "enUS", "deDE"]:
    load("Locales/%s.lua" % f, ns)
for f in ["Config", "Kit", "Window", "Actions", "Changelog", "Panels1", "Panels2", "Panels3", "Panels4", "Credits"]:
    load("Core/Config/%s.lua" % f, ns)
'''

PRE = r'''
lua.execute(r"""
local FM = getmetatable(UIParent)
function FM.GetFontString(s) s.__fs = s.__fs or s:CreateFontString(); return s.__fs end
function FM.HasFocus(s) return s.__focus or false end
function FM.SetFocus(s) s.__focus = true end
function FM.ClearFocus(s) s.__focus = false end
function FM.SetPoint(s, p, rel, rp, x, y) s.__points[p] = { p, rel, rp, x, y } end
_G.time = os.time
_G.StaticPopupDialogs = {}; _G.StaticPopup_Show = function() end; _G.UISpecialFrames = {}
_G.GameFontNormal = {}; _G.ChatFontNormal = {}
_G.GetRealmName = function() return "Realm" end; _G.GetCVar = function() return "1" end
JugoUI.Media = JugoUI.Media or { textures = {}, fontList = {} }
JugoUI.HAS_ARENA = true; JugoUI.HAS_PVE_MODULE = true
__locale = "enUS"
_G.GetLocale = function() return __locale end
""")
'''
head = head.replace("for m in MODULES:", PRE + "\nfor m in MODULES:", 1)

# every German-authored string in code that ends up on screen is read from the sources here
TESTS = r'''
print("running tests", flush=True)
import json
ADDON_ROOT = ADDON
sources = ""
for path in glob.glob(os.path.join(ADDON_ROOT, "Modules", "**", "*.lua"), recursive=True) + glob.glob(os.path.join(ADDON_ROOT, "Core", "**", "*.lua"), recursive=True):
    sources += open(path, encoding="utf-8", errors="replace").read()
sources = sources.replace('\\"', '"')
lua.globals().__sources_len = len(sources)

lua.execute(r"""
local J = JugoUI
passes, fails = 0, 0
local function step(n) io.stdout:write(n, string.char(10)); io.stdout:flush() end
function check(name, cond, extra)
  if cond then passes = passes + 1 else fails = fails + 1; io.stdout:write("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or ""), string.char(10)); io.stdout:flush() end
end
local T, Locale = J.T, J.Locale

step("== language choice")
J.db = { profile = { general = {} } }
__locale = "enUS"; check("English client -> en", J.ActiveLang() == "en")
__locale = "deDE"; check("German client -> de", J.ActiveLang() == "de")
__locale = "frFR"; check("French client without a French table -> en", J.ActiveLang() == "en")
__locale = "koKR"; check("unknown client -> en", J.ActiveLang() == "en")
J.db.profile.general.language = "en"; __locale = "deDE"; check("setting wins over the client", J.ActiveLang() == "en")
J.db.profile.general.language = "de"; __locale = "enUS"; check("and the other way", J.ActiveLang() == "de")
J.db.profile.general.language = "xx"; __locale = "deDE"; check("an unknown setting falls back to auto", J.ActiveLang() == "de")
J.db.profile.general.language = nil
J.db = nil; __locale = "deDE"; check("before the profile exists: client language", J.ActiveLang() == "de")

step("== translating")
J.db = { profile = { general = { language = "en" } } }
check("German -> English", T("Allgemein") == "General" and T("Bereit-Prüfung") == "Ready check")
check("the Great Vault is not a bag any more", T("Große Truhe") == "Great Vault")
check("a missing text is shown as written", T("Nicht übersetzter Text") == "Nicht übersetzter Text")
check("non-strings pass through", T(5) == 5 and T(nil) == nil)
check("English-authored text stays English in English", T("Drag to move") == "Drag to move")
check("TF translates, then formats", J.TF("Entsperrt: %s", "A, B") == "Unlocked: A, B")
check("colour codes and escapes are part of the key", T("|cff555555Shift+Ziehen|r") == "|cff555555Shift+drag|r")
check("keys with line breaks", T("Arena Frames\n(ziehen zum Verschieben)") == "Arena frames\n(drag to move)")
J.db.profile.general.language = "de"
check("German interface: German text unchanged", T("Allgemein") == "Allgemein")
check("German interface: English-authored text in German", T("Drag to move") == "Ziehen zum Verschieben" and T("Maximum level reached!") == "Maximalstufe erreicht!")
check("and the tooltip lines", T("Item Level: |cff00ff00%d|r"):format(480) == "Gegenstandsstufe: |cff00ff00480|r")
check("TF in German", J.TF("Target: %s%s|r", "|cffff0000", "Bob") == "Ziel: |cffff0000Bob|r")

step("== registering a language")
Locale.Register("fr", { ["Allgemein"] = "Général" })
check("a registered language is a choice", table.concat(Locale.Choices(), ",") == "auto,de,en,fr")
J.db.profile.general.language = "fr"; check("selectable", J.ActiveLang() == "fr" and T("Allgemein") == "Général" and T("Module") == "Module")
J.db.profile.general.language = nil; __locale = "frFR"; check("used by the matching client", J.ActiveLang() == "fr")
Locale.Register("fr", { ["Module"] = "Modules" }); check("registering again merges", T("Allgemein") == "Général" and T("Module") == "Modules")
Locale.strings.fr = nil; __locale = "enUS"

step("== the tables")
local en = Locale.strings.en
local n, empty, same = 0, 0, 0
for k, v in pairs(en) do
  n = n + 1
  if v == "" or v:match("^%s*$") then empty = empty + 1 end
  if v == k then same = same + 1 end
end
check("English table is large", n > 800, n)
check("no empty translations", empty == 0, empty)
check("no entry translates to itself", same == 0, same)
-- a format specifier in the source must survive the translation
local mismatched = {}
local function specifiers(s) local t = {}; for spec in s:gmatch("%%[%-%d%.]*[sdfx]") do t[#t + 1] = spec end return table.concat(t, ",") end
for k, v in pairs(en) do if specifiers(k) ~= specifiers(v) then mismatched[#mismatched + 1] = k end end
check("format specifiers are kept", #mismatched == 0, mismatched[1])
local colour = {}
local function colours(s) local c = 0; for _ in s:gmatch("|c%x%x%x%x%x%x%x%x") do c = c + 1 end return c end
for k, v in pairs(en) do if colours(k) ~= colours(v) or select(2, k:gsub("|r", "")) ~= select(2, v:gsub("|r", "")) then colour[#colour + 1] = k end end
check("colour codes are kept", #colour == 0, colour[1])
local de = Locale.strings.de
local deBad = {}
for k, v in pairs(de) do if specifiers(k) ~= specifiers(v) or colours(k) ~= colours(v) then deBad[#deBad + 1] = k end end
check("German table keeps specifiers and colours", #deBad == 0, deBad[1])
check("no key is in both directions with a different meaning", (function()
  for k in pairs(de) do if en[k] then return false end end
  return true
end)())

step("== coverage")
-- every English entry belongs to a text that still exists in the sources
J.db = { profile = { general = { language = "en" } } }
local stale = {}
for k in pairs(en) do stale[#stale + 1] = k end
__stale_keys = stale
""")
stale = [str(k) for k in lua.globals().__stale_keys.values()]
dead = [k for k in stale if k.replace(chr(10), chr(92) + "n") not in sources and k not in sources]
print("entries without a source:", len(dead))
for k in dead[:40]:
    print("   dead:", k[:90])
lua.globals().__dead = len(dead)

sys.stdout.flush()

# the settings window: every text it shows has an English version
lua.execute(r"""
local J = JugoUI
local Core, Config = J.Core, J.Config
J.db = nil
Core:OnInitialize()
J.db.profile.general.language = "en"
local EN = J.Locale.strings.en
local realT = J.T
__missing = {}
J.T = function(s)
  if type(s) == "string" and s ~= "" and EN[s] == nil then __missing[s] = true end
  return realT(s)
end
Config.scrollChild = CreateFrame("Frame")
Config:Open()
Config:BuildAllPanels()
for _, cat in ipairs(Config:VisibleCategories()) do Config:ShowCategory(cat.id) end
Config:ShowResults("zz"); Config:ShowResults("a")
Config:CreateGameMenuButton(); Config:ShowExportFrame(); Config:ShowImportFrame()
Config:ImportSettings("bad"); Config:ImportSettings('JugoUI:{["a"]=print()}')
Config:UnlockAll(); Config:LockAll()
local list = {}
for s in pairs(__missing) do list[#list + 1] = s end
table.sort(list)
__missing_list = list
J.T = realT
""")
missing = [str(s) for s in lua.globals().__missing_list.values()]
GERMAN = re.compile(r"[äöüÄÖÜß]|\b(nicht|und|oder|zeigen|zeige|Einstellung\w*|Fenster|entsperr\w*|gesperrt|Kampf|wird|werden|Spieler|Gruppe|Fehler|bitte|aktiv\w*|Gegner|Leiste|ziehen|kein\w*|für|fuer|ist|sind|auf|aus|nur|alle|deine\w*|eigene\w*|mit|Ziel|Rahmen)\b")
german_missing = [s for s in missing if GERMAN.search(s)]
print("window texts without English:", len(missing), "- German-looking:", len(german_missing))
for s in german_missing:
    print("   missing:", s[:100])

lua.execute(r"""
io.stdout:write(string.format("[locale] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
extra_fail = len(german_missing) + (1 if dead else 0)
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL"):
        print(line)
sys.exit(1 if (lua.globals().__fails or extra_fail) else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_locale_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_locale_run.py", "exec"))
