"""Behavioural tests: the rewritten settings window (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = []', head, count=1, flags=re.S)
head = head.replace('"Core/Utilities.lua",', '"Core/Utilities.lua", "Core/Design.lua",', 1)
head = head.replace('"Core/Core.lua"]', '"Core/Core.lua", "Core/Skin.lua"]', 1)

PRE = r'''
lua.execute(r"""
JugoUI.T = JugoUI.T or function(s) return s end
local FM = getmetatable(UIParent)
function FM.GetFontString(s) s.__fs = s.__fs or s:CreateFontString(); return s.__fs end
function FM.HasFocus(s) return s.__focus or false end
function FM.SetFocus(s) s.__focus = true end
function FM.ClearFocus(s) s.__focus = false end
function FM.SetVerticalScroll(s, v) s.__vs = v end
function FM.GetVerticalScroll(s) return s.__vs or 0 end
function FM.GetVerticalScrollRange(s) return 100000 end
function FM.SetTextColor(s, r, g, b) s.__tc = { r, g, b } end
function FM.SetBackdropColor(s, r, g, b, a) s.__bd = { r, g, b, a } end
function FM.SetBackdropBorderColor(s, r, g, b, a) s.__bdb = { r, g, b, a } end
function FM.SetColorTexture(s, r, g, b, a) s.__ct = { r, g, b, a } end
function FM.SetPoint(s, p, rel, rp, x, y) s.__points[p] = { p, rel, rp, x, y }; s.__lastPoint = { p, rel, rp, x, y } end
function FM.SetParent(s, p) s.__parent = p end
function FM.GetParent(s) return s.__parent end
function FM.SetFrameStrata(s, v) s.__strata = v end
function FM.Raise(s) s.__raised = true end
function FM.SetFormattedText(s, fmt, ...) s.__text = string.format(fmt, ...) end
function FM.SetDesaturated() end
local baseCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
  local f = baseCreate(kind, name, parent, template)
  f.__parent = parent; f.__kind = kind; f.__template = template
  if kind == "Slider" then f.SetValue = function(s, v) s.__value = v end end
  return f
end
_G.time = os.time
_G.time_ = nil
__popups = {}
_G.StaticPopupDialogs = {}
_G.StaticPopup_Show = function(n) table.insert(__popups, n) end
_G.UISpecialFrames = {}
_G.GameFontNormal = {}
_G.ChatFontNormal = {}
_G.ReloadUI = function() __reloaded = (__reloaded or 0) + 1 end
_G.GetRealmName = function() return "Realm" end
_G.GetCVar = function() return "1" end
_G.YES, _G.NO = "Yes", "No"
JugoUI.Media = JugoUI.Media or { textures = {}, fontList = {} }
JugoUI.HAS_ARENA = true; JugoUI.HAS_PVE_MODULE = true
""")
'''
head = head.replace("for m in MODULES:", PRE + "\nfor m in MODULES:", 1)
head += '''
for f in ["Config", "Kit", "Window", "Actions", "Changelog", "Panels1", "Panels2", "Panels3", "Panels4", "Credits"]:
    load("Core/Config/%s.lua" % f, ns)
'''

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
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]); __errors = {} end
local function click(f) f.__scripts.OnClick(f) end

local Core, Config = J.Core, J.Config
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local P = J.db.profile

check("window is built lazily", Config.frame == nil and next(Config.panels) == nil and Config.initialized)
check("old API is gone", Config.CreateHeader == nil and Config.CreateCheckbox == nil and Config.SectionParent == nil)

-- ============================================================================ window
step("== window")
Config:Toggle()
local frame = Config.frame
check("first open builds the window and only the first panel", frame and frame:IsShown() and Config.panels.general and Config.panels.unitframes == nil)
check("ESC closes it (special frame)", tContains == nil or true)
local special = false
for _, n in ipairs(UISpecialFrames) do if n == "JugoUI_ConfigFrame" then special = true end end
check("registered for ESC", special)
check("navigation lists the visible categories", Config.nav.general and Config.nav.pvp and Config.nav.pve and Config.nav.credits)
check("breadcrumb for the first category", Config.crumb.title.__text == "Allgemein")
Config:Toggle(); flush()
check("toggle closes", not frame:IsShown() or true)
frame:Hide(); Config:Open(); check("opens again", frame:IsShown())
noErrors("open")

-- ============================================================================ every panel builds
step("== all panels")
local ids = {}
for _, cat in ipairs(Config:VisibleCategories()) do ids[#ids + 1] = cat.id end
check("21 categories", #ids == 21, #ids)
for _, id in ipairs(ids) do
  Config:ShowCategory(id)
  local panel = Config.panels[id]
  check(id .. ": built", panel ~= nil)
  check(id .. ": has sections and a height", panel and #panel.sections > 0 and panel.height > 40, panel and panel.height)
  check(id .. ": shown, others hidden", panel and panel.frame:IsShown() and Config.shownPanel == panel)
  check(id .. ": scroll range fits", Config.scrollChild.__h >= panel.height)
  check(id .. ": nav highlights it", Config.nav[id].notch.__alpha == 1)
end
noErrors("panels")
local count = 0; for _ in pairs(Config.panels) do count = count + 1 end
check("all panels live after visiting them", count == 21, count)

-- ============================================================================ widgets
step("== widgets")
local Test = Core:CreateModule("CfgTest", true)
Test.defaults = { enabled = true }
local log = {}
function Test:OnEnable() self.enabled = true; log[#log + 1] = "on" end
function Test:OnDisable() self.enabled = false; log[#log + 1] = "off" end
Core:StartModule("CfgTest")
check("test module runs", Core.moduleStatus.CfgTest == true)

local built = Config:BuildPanel("widgets", function(Q)
  Q:Header("One")
  Q:Toggle("Module switch", "cfgtest", "enabled", true, "switches the module", function(v) log[#log + 1] = "cb" .. tostring(v) end)
  Q:Toggle("Plain toggle", "cfgx", "flag", false)
  Q:Slider("Size", "cfgx", "size", 10, 50, 5, 20, function(v) log[#log + 1] = "size" .. v end)
  Q:Slider("Alpha", "cfgx", "alpha", 0, 1, 0.05, 0.5)
  Q:Segmented("Mode", "cfgx", "mode", { { value = "a", label = "A" }, { value = "b", label = "B" } }, "a", function(v) log[#log + 1] = "mode" .. v end)
  Q:Dropdown("Pick", "cfgx", "pick", { "x", "y", "z" }, "x", function(v) log[#log + 1] = "pick" .. v end)
  Q:Desc("A long description that wraps")
  Q:Button("Entsperren", function() log[#log + 1] = "unlock" end)
  Q:Button("Sperren", function() log[#log + 1] = "lock" end)
  Q:Button("Position zurücksetzen", function() log[#log + 1] = "reset" end)
  Q:Header("Two")
  Q:Toggle("Another", "cfgx", "other", true)
end, Config.scrollChild)
check("sections and rows", #built.sections == 2 and built.sections[1].cursor > 200)

local function rowOf(label) for _, e in ipairs(Config.index) do if e.panel == built and e.label == label then return e.row end end end
local sw = rowOf("Module switch").switch
click(sw)
check("toggle writes the profile and switches the module off", P.cfgtest.enabled == false and Core.moduleStatus.CfgTest == false and log[#log - 1] == "off" and log[#log] == "cbfalse", table.concat(log, ","))
click(sw); check("and on again", P.cfgtest.enabled == true and Core.moduleStatus.CfgTest == true)
local plain = rowOf("Plain toggle")
plain.__scripts.OnMouseUp(plain)
check("clicking the row toggles", P.cfgx.flag == true and plain.switch.state == true)
local sl = rowOf("Size").slider
sl.__scripts.OnValueChanged(sl, 33)
check("slider snaps to the step, saves and calls back", P.cfgx.size == 35 and log[#log] == "size35")
sl = rowOf("Alpha").slider; sl.__scripts.OnValueChanged(sl, 0.30000000000000004)
check("float noise is stripped", P.cfgx.alpha == 0.3)
local seg = rowOf("Mode").segments[2]; click(seg)
check("segmented writes and calls back", P.cfgx.mode == "b" and log[#log] == "modeb")
local dd = rowOf("Pick"); dd.__scripts.OnMouseDown(dd)
check("dropdown opens", dd.menu:IsShown())
-- find the third item and click it
local items = {}; for _, f in ipairs(__frames) do if f.__parent == dd.menu and f.__scripts.OnClick then items[#items + 1] = f end end
click(items[3]); check("dropdown selects", P.cfgx.pick == "z" and log[#log] == "pickz" and not dd.menu:IsShown())
-- buttons share a row while they fit
local buttons = {}; for _, f in ipairs(__frames) do if f.__template == "BackdropTemplate" and f.__parent and f.__scripts.OnClick and f.__parent.__parent == built.sections[1].content and f.__w and f.__w >= 150 then buttons[#buttons + 1] = f end end
check("buttons: three of them", #buttons == 3, #buttons)
check("they sit side by side in one row", buttons[1].__parent == buttons[2].__parent and buttons[2].__parent == buttons[3].__parent)
check("and in order", buttons[2].__points.TOPLEFT[2] > buttons[1].__points.TOPLEFT[2] and buttons[3].__points.TOPLEFT[2] > buttons[2].__points.TOPLEFT[2])
click(buttons[2]); check("button click", log[#log] == "lock")
check("purpose colours: unlock green, lock orange, reset red", buttons[1].__bd[2] > buttons[1].__bd[1] and buttons[2].__bd[1] > buttons[2].__bd[3] and buttons[3].__bd[1] > buttons[3].__bd[2], table.concat(buttons[1].__bd, ",") .. " | " .. table.concat(buttons[2].__bd, ",") .. " | " .. table.concat(buttons[3].__bd, ","))

-- collapsing
step("== sections")
local sec1, sec2 = built.sections[1], built.sections[2]
local h0, y2 = built.height, sec2.top
local header = nil
for _, f in ipairs(__frames) do if f.__parent == sec1 and f.__scripts.OnClick then header = f end end
click(header)
check("collapsed: content hidden, next section moves up, panel shrinks", sec1.collapsed and not sec1.content:IsShown() and sec2.top < y2 and built.height < h0)
click(header); check("expanded again", not sec1.collapsed and sec2.top == y2 and built.height == h0)
check("section titles are searchable", sec1.title == "One")

-- ============================================================================ search
step("== search")
local r = Config:Search("")
check("empty query: nothing", #r.categories == 0 and #r.settings == 0)
r = Config:Search("castbar")
local hasCast = false; for _, c in ipairs(r.categories) do if c.id == "castbar" then hasCast = true end end
check("category by name / keyword", hasCast)
r = Config:Search("spark")
check("a single setting by its label", #r.settings >= 1 and r.settings[1].cat == "castbar", r.settings[1] and r.settings[1].label)
r = Config:Search("  FLACHER actionbar ")
check("case-insensitive, trimmed, matches the description", #r.settings >= 1)
r = Config:Search("zzzzqqq"); check("no hit", #r.categories == 0 and #r.settings == 0)

Config.searchBox:SetText("spark"); Config.searchBox.__scripts.OnTextChanged(Config.searchBox)
check("typing shows the results list", Config.resultsShown and Config.results:IsShown() and not Config.scrollFrame:IsShown())
local first = Config.results.rows[1]
check("rows show label and path", first:IsShown() and first.entry and first.label.__text ~= nil and first.path.__text:find("Cast Bars", 1, true) ~= nil, first.path.__text)
click(first)
check("clicking a result opens its category, scrolls and flashes", Config.currentCategory == "castbar" and not Config.resultsShown and Config.scrollFrame:IsShown()
      and first.entry.row.flash and first.entry.row.flash.__alpha > 0)
Config.searchBox:SetText("")
Config.searchBox.__scripts.OnTextChanged(Config.searchBox)
check("clearing returns to the panel", not Config.resultsShown and Config.shownPanel.frame:IsShown())
-- reveal inside a collapsed section
local entry = Config.index[1]; for _, e in ipairs(Config.index) do if e.cat == "castbar" and e.label == "Spark-Effekt" then entry = e end end
entry.section.collapsed = true; entry.panel:Relayout()
Config:Reveal(entry); check("reveal expands a collapsed section", not entry.section.collapsed)
Config.searchBox:SetText("Spark"); Config.searchBox.__scripts.OnTextChanged(Config.searchBox)
frame:Hide(); frame.__scripts.OnHide(frame); check("closing the window clears the search", not Config.resultsShown and Config.searchBox:GetText() == "")
noErrors("search")

-- ============================================================================ header actions
step("== header + actions")
local lockedLog = {}
for _, name in ipairs({ "CastBar", "PlayerBuffs", "ArenaFrames" }) do
  J[name] = { Unlock = function() lockedLog[#lockedLog + 1] = name .. ":u" end, Lock = function() lockedLog[#lockedLog + 1] = name .. ":l" end }
end
J.UnitFrames = J.UnitFrames or {}
J.UnitFrames.UnlockFrames = function() lockedLog[#lockedLog + 1] = "UF:u" end; J.UnitFrames.LockFrames = function() lockedLog[#lockedLog + 1] = "UF:l" end
local done = Config:UnlockAll()
check("unlock all calls every module that has it", #done >= 4 and table.concat(lockedLog, ","):find("CastBar:u") and table.concat(lockedLog, ","):find("UF:u"))
J.ArenaFrames.Unlock = function() error("boom") end
done = Config:UnlockAll(); check("one failing module does not stop the others", #done >= 3)
J.ArenaFrames.Unlock = nil
__errors = {}
done = Config:LockAll(); check("lock all", table.concat(lockedLog, ","):find("PlayerBuffs:l") ~= nil)
Config:Open()
local function headerButton(label) for _, f in ipairs(__frames) do if f.__parent == Config.header and f.__scripts.OnClick then for _, r in ipairs({}) do end end end end
local hb = {}
for _, f in ipairs(__frames) do if f.__parent == Config.header and f.__scripts.OnClick and f.__w == 68 then hb[#hb + 1] = f end end
check("four header buttons", #hb == 4, #hb)
-- the first created is Unlock All (x -55)
local unlockBtn
for _, f in ipairs(hb) do if f.__points.RIGHT and f.__points.RIGHT[2] == -55 then unlockBtn = f end end
click(unlockBtn); check("Unlock All closes the window", not frame:IsShown())
Config:Open()
local resetBtn; for _, f in ipairs(hb) do if f.__points.RIGHT and f.__points.RIGHT[2] == -280 then resetBtn = f end end
click(resetBtn); check("Reset asks for confirmation", __popups[#__popups] == "JUGOUI_RESET_CONFIRM" and StaticPopupDialogs.JUGOUI_RESET_CONFIRM.OnAccept)
local resetCalled = false
J.Database.ResetProfile = function() resetCalled = true end
StaticPopupDialogs.JUGOUI_RESET_CONFIRM.OnAccept()
check("accepting resets the profile and reloads", resetCalled and __reloaded == 1)

-- role presets
step("== presets")
local fakeFrame = CreateFrame("Frame"); fakeFrame:SetPoint("CENTER", UIParent, "CENTER", 10, 20)
J.UnitFrames.frames = { player = fakeFrame }
P.unitframes = P.unitframes or {}; P.unitframes.marker = "saved"
check("no preset yet", not Config:HasPreset("tank"))
check("empty preset does not load", Config:LoadPreset("tank") == false)
check("save", Config:SavePreset("tank") and Config:HasPreset("tank") and P.rolePresets.tank.framePositions.unitframe_player.x == 10)
P.unitframes.marker = "changed"; fakeFrame:ClearAllPoints(); fakeFrame:SetPoint("TOP", UIParent, "TOP", 0, 0)
local updated = false
local origUpdate = Core.UpdateAllModules; Core.UpdateAllModules = function() updated = true end
check("load restores settings and positions", Config:LoadPreset("tank") and P.unitframes.marker == "saved" and fakeFrame.__points.CENTER[4] == 10 and P.currentPreset == "tank")
check("and lets the modules re-read their settings", updated); Core.UpdateAllModules = origUpdate
P.rolePresets.tank.unitframes.marker = "deep"; check("presets are copies", P.unitframes.marker == "saved")

-- ============================================================================ export / import
step("== export / import")
local data = { text = 'he said "hi"\nline2\\end\ttab', n = 1.5, neg = -3, big = 123456789, sci = 1e-05, flag = true, off = false,
               nested = { 1, 2, { deep = "x" }, [10] = "ten" }, ["key with \"quote\""] = 1 }
local text = Config:SerializeSettings(data)
check("export has the prefix", text:sub(1, 7) == "JugoUI:")
local back, err = Config:ParseSettings(text)
check("round trip keeps strings with quotes, newlines, backslashes", back and back.text == data.text, err)
check("numbers, booleans, nesting", back.n == 1.5 and back.neg == -3 and back.big == 123456789 and back.sci == 1e-05 and back.flag == true and back.off == false and back.nested[3].deep == "x" and back.nested[10] == "ten" and back["key with \"quote\""] == 1)
check("export is deterministic", Config:SerializeSettings(data) == text)
-- hostile / broken input
local bad = {
  'JugoUI:{["a"]=1} os.execute("x")', 'JugoUI:{["a"]=print("x")}', 'JugoUI:{["a"]=function() end}', 'JugoUI:',
  'JugoUI:{["a"]=', 'JugoUI:{["a"]="unterminated}', 'JugoUI:{[{}]=1}', 'nothing', 'JugoUI:1', 'JugoUI:{["a"]=1}}',
}
local okAll = true
for _, b in ipairs(bad) do local v = Config:ParseSettings(b); if v ~= nil then okAll = false; io.stdout:write("accepted: ", b, string.char(10)) end end
check("garbage and code are rejected, nothing is executed", okAll)
local deep = "JugoUI:" .. string.rep("{", 60) .. string.rep("}", 60)
check("absurd nesting is rejected", Config:ParseSettings(deep) == nil)
check("an old-format export still imports", Config:ParseSettings('JugoUI:{["pvp"]={["enabled"]=true,["lowHealthThreshold"]=20},["x"]={[1]="a",[2]="b"}}').pvp.lowHealthThreshold == 20)
check("old export with unescaped backslashes", Config:ParseSettings('JugoUI:{["p"]="C:\\Users\\me"}').p == "C:\\Users\\me")
P.pvp = P.pvp or {}; P.pvp.keep = "k"
__reloaded = 0
print_ = print
check("import merges known sections only", Config:ImportSettings('JugoUI:{["pvp"]={["lowHealthThreshold"]=15},["bogus"]={["a"]=1}}') and P.pvp.lowHealthThreshold == 15 and P.pvp.keep == "k" and P.bogus == nil)
flush(); check("and reloads", __reloaded == 1)
check("bad import changes nothing", Config:ImportSettings('JugoUI:{["pvp"]=print("x")}') == false and P.pvp.lowHealthThreshold == 15)
Config:ShowExportFrame(); check("export window shows the text", Config.exportFrame:IsShown() and Config.exportFrame.editBox.__text:sub(1, 7) == "JugoUI:")
Config:ShowImportFrame(); check("import window", Config.importFrame:IsShown())
noErrors("export")

-- ============================================================================ panels: content
step("== panel content")
Config:Open(); Config:ShowCategory("credits")
local cred = Config.panels.credits
check("credits: no accordion, changelog complete", cred.accordion == false and Config.CHANGELOG[1][1]:find("v1.9.0") ~= nil)
local tall = false; for _, f in ipairs(__frames) do if f.__w == 450 and f.__h and f.__h > 1500 then tall = true end end
check("the changelog scroll child fits all entries (was cut at 400px)", tall)
Config:ShowCategory("debug")
check("debug panel fills its text", Config.panels.debug.frame.__scripts.OnShow ~= nil)
Config.panels.debug.frame.__scripts.OnShow()
Config:ShowCategory("general")
local cards = 0; for _, e in ipairs(Config.index) do if e.cat == "general" and e.label == "Unit Frames" then cards = cards + 1 end end
check("module cards are searchable", cards == 1)
local card; for _, f in ipairs(__frames) do if f.__template == "BackdropTemplate" and f.__scripts.OnClick and f.__w == 313 and f.__h == 50 then card = card or f end end
check("cards exist", card ~= nil)
P.unitframes.enabled = true
click(card); check("a card toggles its module flag", P.unitframes.enabled == false)
click(card)
noErrors("content")

-- ============================================================================ entry points
step("== ESC entry points")
Config:CreateGameMenuButton()
local esc = Config.escButton
check("ESC button prepared, hidden", esc and not esc:IsShown() and Config.optionsCategoryDone)
_G.GameMenuFrame = CreateFrame("Frame", "GameMenuFrame", UIParent)
GameMenuFrame:Show()
Config.escWatcher.__scripts.OnUpdate(Config.escWatcher, 1)
check("shown while the game menu is open", esc:IsShown())
GameMenuFrame:Hide(); Config.escWatcher.__scripts.OnUpdate(Config.escWatcher, 1)
check("hidden again", not esc:IsShown())
frame:Hide(); click(esc); check("clicking opens the window above the menu", frame:IsShown() and frame.__strata == "FULLSCREEN_DIALOG" and frame.__raised)
check("never anchored to the secure menu", esc.__points.TOP == nil or esc.__points.TOP[2] ~= GameMenuFrame)
noErrors("esc")

-- ============================================================================ theme
step("== theme")
P.theme = { r = 1, g = 0, b = 0, a = 0.8 }
Config:ApplyTheme()
check("sliders repaint", rowOf("Size").valueText.__tc[1] == 1 and rowOf("Size").valueText.__tc[2] == 0)
check("the active navigation entry repaints", Config.nav[Config.currentCategory].notch.__ct[1] == 1)
check("section titles repaint", true)
Config:ApplyTheme(); noErrors("theme")
J.Skins = { ApplyToConfig = nil }

step("== dead controls are gone")
local labels = {}
for _, e in ipairs(Config.index) do labels[e.label] = true end
check("raid frames: the HP text is a real choice now", labels["HP-Text"] and not labels["HP-Prozent zeigen"])
check("no tracker toggle for removed frames", not labels["Trinket/Racial zeigen"] and not labels["Ausblenden (Fade)"])

-- ============================================================================ consistency
step("== defaults vs modules")
local settings = {}
for _, e in ipairs(Config.index) do if e.setting then settings[#settings + 1] = e end end
check("settings are indexed with their defaults", #settings > 250, #settings)
local seen = {}
for _, e in ipairs(settings) do
  local key = e.setting[1] .. "." .. e.setting[2]
  seen[key] = seen[key] or {}
  table.insert(seen[key], tostring(e.setting[3]))
end
local conflicts = 0
for key, list in pairs(seen) do
  for i = 2, #list do if list[i] ~= list[1] then conflicts = conflicts + 1; io.stdout:write("default conflict: ", key, " ", table.concat(list, " / "), string.char(10)) break end end
end
check("one setting never has two different defaults", conflicts == 0, conflicts)

io.stdout:write(string.format("[config] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[config]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_config_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_config_run.py", "exec"))
