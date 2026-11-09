"""Behavioural tests: ActionBars + CustomBars (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["ActionBars/ActionBars", "ActionBars/CustomBars"]', head, count=1, flags=re.S)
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
function FM.HookScript(s, n, f) s.__hs = s.__hs or {}; s.__hs[n] = s.__hs[n] or {}; table.insert(s.__hs[n], f) end
function FM.GetParent(s) return s.__parent end
function FM.SetParent(s, p) s.__parent = p end
function FM.IsProtected(s) return s.__protected or false end
function FM.GetName(s) return s.__name end
function FM.SetFrameStrata(s, v) s.__strata = v end
function FM.GetFrameStrata(s) return s.__strata or "MEDIUM" end
function FM.SetFrameLevel(s, v) s.__level = v end
function FM.GetFrameLevel(s) return s.__level or 1 end
function FM.SetFont(s, p, z, f) s.__font = { p, z, f } end
function FM.GetFont(s) local f = s.__font or { "Fonts\\ARIALN.TTF", 14, "" }; return f[1], f[2], f[3] end
function FM.SetTextColor(s, r, g, b, a) s.__tc = { r, g, b, a } end
function FM.GetTextColor(s) local c = s.__tc or { 1, 1, 1 }; return c[1], c[2], c[3] end
function FM.SetVertexColor(s, r, g, b, a) s.__vc = { r, g, b, a } end
function FM.GetVertexColor(s) local c = s.__vc or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
function FM.SetColorTexture(s, r, g, b, a) s.__ct = { r, g, b, a } end
function FM.SetTexCoord(s, ...) s.__tex8 = { ... } end
function FM.GetTexCoord(s) local t = s.__tex8 or { 0, 0, 0, 1, 1, 0, 1, 1 }; return unpack(t, 1, 8) end
function FM.GetSize(s) return s.__w, s.__h end
function FM.SetDrawEdge(s, v) s.__edge = v end
function FM.GetDrawEdge(s) if s.__edge == nil then return true end return s.__edge end
function FM.SetDrawBling(s, v) s.__bling = v end
function FM.GetDrawBling(s) if s.__bling == nil then return true end return s.__bling end
function FM.SetAttribute(s, k, v) s.__attr = s.__attr or {}; s.__attr[k] = v end
function FM.SetJustifyH(s, v) s.__just = v end
function FM.SetState(s, page, kind, slot) s.__states = s.__states or {}; s.__states[page] = slot end
function FM.UpdateConfig(s, cfg) s.__cfg = cfg; s.__cfgCalls = (s.__cfgCalls or 0) + 1 end
function FM.SetShown(s, v) s.__shown = v and true or false end

local baseCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
  local f = baseCreate(kind, name, parent, template)
  f.__parent = parent
  return f
end
_G.UnitExists = function(u) return __target end

-- Blizzard action buttons -----------------------------------------------------------
local function mkButton(name, w)
  local f = CreateFrame("CheckButton", name, UIParent)
  f.__w, f.__h = w or 45, w or 45
  f.GetObjectType = function() return "CheckButton" end
  _G[name .. "Icon"] = f:CreateTexture()
  _G[name .. "Icon"]:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
  _G[name .. "Icon"]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
  _G[name .. "Cooldown"] = CreateFrame("Cooldown", nil, f)
  _G[name .. "HotKey"] = f:CreateFontString(); _G[name .. "HotKey"]:SetFont("Fonts\\ARIALN.TTF", 14, "")
  _G[name .. "HotKey"]:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
  _G[name .. "Count"] = f:CreateFontString(); _G[name .. "Count"]:SetFont("Fonts\\ARIALN.TTF", 16, "")
  _G[name .. "Count"]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -5, 5)
  _G[name .. "Border"] = f:CreateTexture()
  _G[name .. "NormalTexture"] = f:CreateTexture()
  _G[name .. "Flash"] = f:CreateTexture()
  _G[name .. "Name"] = f:CreateFontString(); _G[name .. "Name"]:SetFont("Fonts\\ARIALN.TTF", 11, "")
  local hl, pushed, checked = f:CreateTexture(), f:CreateTexture(), f:CreateTexture()
  f.GetHighlightTexture = function() return hl end
  f.GetPushedTexture = function() return pushed end
  f.GetCheckedTexture = function() return checked end
  f.GetNormalTexture = function() return _G[name .. "NormalTexture"] end
  f.HotKey, f.Count, f.Border, f.NormalTexture, f.Flash, f.Name = false, false, false, false, false, false
  f.icon, f.cooldown = false, false
  f.__mouse = true
  return f
end
_G.mkButton = mkButton
for i = 1, 2 do mkButton("ActionButton" .. i) end
mkButton("MultiBarBottomLeftButton1")
mkButton("StanceButton1", 40)
mkButton("PetActionButton1", 40)

-- decoration
_G.MainMenuBar = CreateFrame("Frame", "MainMenuBar", UIParent)
MainMenuBar.ArtFrame = CreateFrame("Frame", nil, MainMenuBar)
MainMenuBar.ArtFrame.Background = MainMenuBar.ArtFrame:CreateTexture()
MainMenuBar.ArtFrame.BackgroundLarge, MainMenuBar.ArtFrame.BackgroundSmall = false, false
MainMenuBar.ActionBarPageNumber = CreateFrame("Frame", nil, MainMenuBar)
MainMenuBar.EndCaps = CreateFrame("Frame", nil, MainMenuBar)
MainMenuBar.EndCaps.LeftEndCap = MainMenuBar.EndCaps:CreateTexture()
MainMenuBar.EndCaps.RightEndCap = MainMenuBar.EndCaps:CreateTexture()
_G.StatusTrackingBarManager = CreateFrame("Frame", "StatusTrackingBarManager", UIParent); StatusTrackingBarManager.__mouse = true
for _, n in ipairs({ "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft" }) do
  _G[n] = CreateFrame("Frame", n, UIParent)
end

-- LibActionButton + secure API -----------------------------------------------------------------
__labButtons, __drivers, __binds, __keys = {}, {}, {}, {}
local LAB = LibStub:NewLibrary("LibActionButton-1.0-JugoUI", 1)
function LAB:CreateButton(id, name, header, cfg)
  local b = CreateFrame("CheckButton", name, header)
  b.__cfg = cfg
  b.icon = b:CreateTexture()
  b.HotKey = b:CreateFontString(); b.HotKey:SetText("SHIFT-F")
  b.NormalTexture = b:CreateTexture()
  b.Border, b.SlotBackground = false, false
  b.GetNormalTexture = function() return b.NormalTexture end
  table.insert(__labButtons, b)
  return b
end
_G.RegisterStateDriver = function(f, state, macro) __drivers[f] = macro end
_G.UnregisterStateDriver = function(f, state) __drivers[f] = nil end
_G.ClearOverrideBindings = function(f) __binds[f] = {} end
_G.SetOverrideBindingClick = function(f, priority, key, name) __binds[f] = __binds[f] or {}; table.insert(__binds[f], { key, name }) end
_G.GetBindingKey = function(binding) local k = __keys[binding]; if k then return unpack(k) end end
_G.GetCVarBool = function() return false end
__pvp = false
_G.Enum = { AddOnRestrictionType = { PvPMatch = 1 } }
_G.C_RestrictedActions = { IsAddOnRestrictionActive = function(t) return __pvp end }

_G.PetActionBar = CreateFrame("Frame", "PetActionBar", UIParent)
PetActionBar:SetPoint("BOTTOM", UIParent, "BOTTOM", 10, 20)
_G.StanceBar = CreateFrame("Frame", "StanceBar", UIParent)
StanceBar:SetPoint("BOTTOM", UIParent, "BOTTOM", -200, 20)
_G.ObjectiveTrackerFrame = CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
ObjectiveTrackerFrame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -30, -200)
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
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]); __errors = {} end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end
local function endCombat() __combat = false; fire("PLAYER_REGEN_ENABLED") end

local Core = J.Core
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local S, P = Core.moduleStatus, J.db.profile
local AB, CB, U = J.ActionBars, J.CustomBars, J.Util
for _, n in ipairs({ "ActionBars", "CustomBars" }) do check("enabled at login: " .. n, S[n] == true, S[n]) end

-- ============================================================================ Util.AfterCombat
step("== Util.AfterCombat")
local order = {}
check("runs at once out of combat", U.AfterCombat("k", function() order[#order + 1] = "now" end) == true and order[1] == "now")
__combat = true
check("queued in combat", U.AfterCombat("a", function() order[#order + 1] = "a1" end) == false and #order == 1)
U.AfterCombat("b", function() order[#order + 1] = "b" end)
U.AfterCombat("a", function() order[#order + 1] = "a2" end)
U.AfterCombat("boom", function() error("kaboom") end)
U.AfterCombat("c", function() order[#order + 1] = "c" end)
endCombat()
check("same key: latest wins, queue order kept, an error does not stop the rest", table.concat(order, ",") == "now,a2,b,c", table.concat(order, ","))
check("the error was reported", #__errors == 1 and __errors[1]:find("kaboom", 1, true) ~= nil); __errors = {}
order = {}; endCombat(); check("queue is empty afterwards", #order == 0)

-- ============================================================================ ActionBars
step("== ActionBars styling")
local ab1, ab2, ml1, st1, pet1 = ActionButton1, ActionButton2, MultiBarBottomLeftButton1, StanceButton1, PetActionButton1
check("active, buttons collected", AB.active and #AB.allButtons == 3 and #AB.stanceButtons == 1 and #AB.petButtons == 1, #AB.allButtons)
check("every button remembered", count(AB.styledButtons) == 5)
local icon = ActionButton1Icon
check("icon cropped + inset", icon.__tex8[1] == 0.08 and icon.__points.TOPLEFT[4] == 1 and icon.__points.TOPLEFT[5] == -1, icon.__points.TOPLEFT and icon.__points.TOPLEFT[4])
check("Blizzard frame art off", ActionButton1NormalTexture.__alpha == 0 and ActionButton1Border.__alpha == 0 and ab1:GetHighlightTexture().__alpha == 0 and ab1:GetPushedTexture().__alpha == 0)
local tr, tg, tb = U.GetThemeColor()
check("checked state in the theme colour", ab1:GetCheckedTexture().__vc[1] == tr and ab1:GetCheckedTexture().__vc[4] == 0.35)
check("own cell: ring + matte body", ab1.jugoCell and ab1.jugoUIGlow == ab1.jugoCell.ring and ab1.jugoUIGlow.__ct[1] == 1 and ab1.jugoUIBg == ab1.jugoCell.bg and ab1.jugoUIBg:IsShown())
check("hotkey + count restyled", ActionButton1HotKey.__font[2] == 11 and ActionButton1Count.__font[2] == 13 and ActionButton1HotKey.__points.TOPRIGHT[4] == -2)
check("cooldown without edge / bling", ActionButton1Cooldown.__edge == false and ActionButton1Cooldown.__bling == false)
check("sizes from the profile", ab1.__w == (P.actionbars.buttonSize or J.ActionBars.defaults.buttonSize) and st1.__w == (P.actionbars.stanceSize or J.ActionBars.defaults.stanceSize) and pet1.__w == (P.actionbars.petSize or J.ActionBars.defaults.petSize), ab1.__w)
noErrors("styling")

step("== ActionBars options")
P.actionbars.showHotkeys = false; P.actionbars.showMacroNames = false; P.actionbars.hideFlash = true
AB:ApplySettings()
check("hotkeys / macro names hidden through alpha", ActionButton1HotKey.__alpha == 0 and ActionButton1Name.__alpha == 0 and ActionButton1Flash.__alpha == 0)
P.actionbars.showHotkeys = true; P.actionbars.showMacroNames = true; P.actionbars.hideFlash = false
AB:ApplySettings()
check("and shown again", ActionButton1HotKey.__alpha == 1 and ActionButton1Name.__alpha == 1 and ActionButton1Flash.__alpha == 1)
P.actionbars.buttonSize = 40; P.actionbars.stanceSize = 28; P.actionbars.petSize = 26
AB:ApplySettings()
check("new sizes", ab1.__w == 40 and ml1.__h == 40 and st1.__w == 28 and pet1.__w == 26)

step("== ActionBars artwork")
P.actionbars.showGryphons = false; AB:ApplySettings()
check("decoration hidden", MainMenuBar.ArtFrame.__alpha == 0 and MainMenuBar.EndCaps.__alpha == 0 and not MainMenuBar.EndCaps:IsShown() and StatusTrackingBarManager.__alpha == 0
  and StatusTrackingBarManager.__mouse == false and not MainMenuBar.ActionBarPageNumber:IsShown())
P.actionbars.showGryphons = true; AB:ApplySettings()
check("gryphons: art frame back, only the background stays hidden", MainMenuBar.ArtFrame.__alpha == 1 and MainMenuBar.ArtFrame.Background.__alpha == 0 and MainMenuBar.EndCaps:IsShown()
  and MainMenuBar.EndCaps.__alpha == 1 and MainMenuBar.EndCaps.LeftEndCap:IsShown())
P.actionbars.showGryphons = false; AB:ApplySettings()
noErrors("options")

step("== ActionBars fade")
P.actionbars.fadeOutOfCombat = true; P.actionbars.fadeAlpha = 40
AB:ApplySettings()
local ff = AB.fadeFrame
check("poller installed only now", ff and ff.__scripts.OnUpdate ~= nil and AB.targetAlpha == 0.4, AB.targetAlpha)
ff.__scripts.OnUpdate(ff, 0.2); ff.__scripts.OnUpdate(ff, 0.5)
check("buttons fade to the configured alpha", math.abs(ab1.__alpha - 0.4) < 0.001 and math.abs(st1.__alpha - 0.4) < 0.001, ab1.__alpha)
__target = true; ff.__scripts.OnUpdate(ff, 0.2); ff.__scripts.OnUpdate(ff, 0.5)
check("a target brings them back", ab1.__alpha == 1)
__target = nil; ff.__scripts.OnUpdate(ff, 0.2); ff.__scripts.OnUpdate(ff, 0.5)
ab2.__mouseOver = true; ff.__scripts.OnUpdate(ff, 0.2); ff.__scripts.OnUpdate(ff, 0.5)
check("mouse over a button brings them back", ab1.__alpha == 1); ab2.__mouseOver = false
ff.__scripts.OnUpdate(ff, 0.2); ff.__scripts.OnUpdate(ff, 0.5)
Core:OnCombatStart()
ff.__scripts.OnUpdate(ff, 0.2); ff.__scripts.OnUpdate(ff, 0.5)
check("combat brings them back", AB.inCombat and ab1.__alpha == 1)
Core:OnCombatEnd()
P.actionbars.fadeOutOfCombat = false; AB:ApplySettings()
check("fade off: poller gone, alpha 1", ff.__scripts.OnUpdate == nil and ab1.__alpha == 1 and st1.__alpha == 1)
noErrors("fade")

step("== ActionBars in combat")
__combat = true
P.actionbars.buttonSize = 33
AB:ApplySettings()
check("protected sizes wait for the end of combat", ab1.__w == 40)
local late = mkButton("ActionButton3")
endCombat()
check("applied after combat, a late button is styled too", ab1.__w == 33 and late.__w == 33 and #AB.allButtons == 4 and AB.styledButtons[late] ~= nil, ab1.__w)
P.actionbars.buttonSize = 40; AB:ApplySettings()

step("== ActionBars theme")
P.theme = { r = 1, g = 0, b = 0, a = 0.8 }
AB:ApplyThemeBorder()
check("theme repaints the checked state, the ring stays neutral", ab1.jugoUIGlow.__ct[2] == 1 and ab1:GetCheckedTexture().__vc[1] == 1)
P.theme = { r = 0, g = 0.8, b = 0.4, a = 0.8 }; AB:ApplyThemeBorder()

step("== ActionBars disable / enable")
P.actionbars.enabled = false; AB:ApplySettings()
check("module off", S.ActionBars == false and not AB.active)
check("sizes back", ab1.__w == 45 and ml1.__w == 45 and st1.__w == 40 and pet1.__w == 40 and late.__w == 45, ab1.__w)
check("icon back", icon.__tex8[1] == 0 and icon.__tex8[2] == 0 and icon.__points.TOPLEFT[2] == ab1 and icon.__points.TOPLEFT[3] == "TOPLEFT" and icon.__points.TOPLEFT[4] == 4, icon.__points.TOPLEFT and icon.__points.TOPLEFT[4])
check("Blizzard art + text back", ActionButton1NormalTexture.__alpha == 1 and ActionButton1Border.__alpha == 1 and ab1:GetHighlightTexture().__alpha == 1 and ab1:GetPushedTexture().__alpha == 1
  and ab1:GetCheckedTexture().__vc[1] == 1 and ab1:GetCheckedTexture().__vc[4] == 1)
check("hotkey + count back", ActionButton1HotKey.__font[2] == 14 and ActionButton1HotKey.__points.TOPRIGHT[4] == -5 and ActionButton1Count.__font[2] == 16 and ActionButton1Count.__points.BOTTOMRIGHT[4] == -5)
check("cooldown back", ActionButton1Cooldown.__edge == true and ActionButton1Cooldown.__bling == true)
check("our textures hidden", not ab1.jugoUIGlow:IsShown() and not ab1.jugoUIBg:IsShown())
check("decoration back", MainMenuBar.ArtFrame.__alpha == 1 and MainMenuBar.EndCaps.__alpha == 1 and MainMenuBar.EndCaps:IsShown() and StatusTrackingBarManager.__alpha == 1
  and StatusTrackingBarManager.__mouse == true and MainMenuBar.ActionBarPageNumber:IsShown() and MainMenuBar.ArtFrame.Background.__alpha == 1)
check("nothing styled any more", count(AB.styledButtons) == 0)
fire("PLAYER_ENTERING_WORLD"); check("silent while off", ab1.__w == 45)
P.actionbars.enabled = true; AB:ApplySettings()
check("on again", S.ActionBars and ab1.__w == 40 and icon.__tex8[1] == 0.08 and count(AB.styledButtons) == 6)
-- disabled in combat: restore waits
__combat = true; P.actionbars.enabled = false; AB:ApplySettings()
check("disable in combat: restore queued", S.ActionBars == false and ab1.__w == 40)
endCombat()
check("restored after combat", ab1.__w == 45)
P.actionbars.enabled = true; AB:ApplySettings()
noErrors("ActionBars disable")

-- ============================================================================ CustomBars
step("== CustomBars build")
check("migration flag set", P.custombars._defaultsV2 == true and P.custombars.bar4 == true)
check("live", CB.active and CB.supported and CB.live and not CB.pvpFallback)
for _, k in ipairs({ "bar1", "bar2", "bar3", "bar4", "bar5", "petbar", "stancebar" }) do check("frame " .. k, CB.bars[k] ~= nil) end
local bar1, bar4 = CB.bars.bar1, CB.bars.bar4
check("bar1 horizontal 12 x (38 + 4) - 4", bar1.__w == 500 and bar1.__h == 38 and bar1.__name == "JugoUIBar1" and #bar1.buttons == 12, bar1.__w)
check("bar4 vertical", bar4.__w == 38 and bar4.__h == 500)
check("buttons laid out", bar1.buttons[3].__points.LEFT[4] == 84 and bar4.buttons[2].__points.TOP[5] == -42 and bar1.buttons[1].__w == 38)
check("default spots", bar1.__points.BOTTOM and bar1.__points.BOTTOM[5] == 70 and bar4.__points.RIGHT and bar4.__points.RIGHT[4] == -4)
check("main bar paging", __drivers[bar1] and __drivers[bar1]:find("[overridebar] 18", 1, true) and bar1.__attr["_onstate-page"] ~= nil and __drivers[CB.bars.bar2] == nil)
check("page -> action slot", bar1.buttons[5].__states[3] == 2 * 12 + 5 and bar1.buttons[5].__states[0] == 5 and CB.bars.bar2.buttons[5].__states[0] == 65 and bar4.buttons[1].__states[0] == 25)
local cfg = bar1.buttons[1].__cfg
check("button config", cfg.keyBoundTarget == "ACTIONBUTTON1" and cfg.outOfRangeColoring == "button" and cfg.showGrid == true and cfg.handleOverlay == true and CB.bars.bar5.buttons[2].__cfg.keyBoundTarget == "MULTIACTIONBAR4BUTTON2")
local b = bar1.buttons[1]
check("buttons styled", b.NormalTexture.__alpha == 0 and b.jugoBG and b.icon.__tex8[1] == 0.08 and b.postKeybind ~= nil and b.HotKey.__text == "S-F", b.HotKey.__text)
b.HotKey:SetText("MOUSEWHEELUP"); b.postKeybind(nil, b); check("hotkey abbreviations", b.HotKey.__text == "WU")
b.HotKey:SetText("CTRL-NUMPAD5"); b.postKeybind(nil, b); check("more abbreviations", b.HotKey.__text == "C-N5", b.HotKey.__text)
check("Blizzard bars hidden", MainMenuBar.__alpha == 0 and MultiBarBottomLeft.__alpha == 0 and ActionButton1.__mouse == false and MultiBarBottomLeftButton1.__mouse == false)
noErrors("build")

step("== CustomBars bindings")
__keys.ACTIONBUTTON1 = { "1", "SHIFT-1" }; __keys.MULTIACTIONBAR1BUTTON2 = { "F2" }
fire("UPDATE_BINDINGS")
check("keys routed to our buttons", #__binds[bar1] == 2 and __binds[bar1][1][1] == "1" and __binds[bar1][1][2] == "JugoUIBar1Button1" and __binds[CB.bars.bar2][1][2] == "JugoUIBar2Button2")
__keys.ACTIONBUTTON1 = { "Q" }; fire("UPDATE_BINDINGS")
check("rebinding replaces the old ones", #__binds[bar1] == 1 and __binds[bar1][1][1] == "Q")
__combat = true; __keys.ACTIONBUTTON1 = { "E" }; fire("UPDATE_BINDINGS")
check("no binding changes in combat", __binds[bar1][1][1] == "Q")
endCombat()
check("applied after combat", __binds[bar1][1][1] == "E")

step("== CustomBars pet / stance / tracker")
local holder = CB.bars.petbar
check("pet bar sits in its holder", PetActionBar:GetParent() == holder and PetActionBar.__points.CENTER[2] == holder and StanceBar:GetParent() == CB.bars.stancebar)
local pp = P.custombars.positions.petbar
check("holder position", (pp and holder.__points[pp.point] and holder.__points[pp.point][4] == pp.x) or (not pp and holder.__points.BOTTOM and holder.__points.BOTTOM[5] == 200), pp and pp.x)
PetActionBar:ClearAllPoints(); PetActionBar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
check("Edit Mode re-anchor pinned back", PetActionBar.__points.CENTER and PetActionBar.__points.CENTER[2] == holder and not PetActionBar.__points.BOTTOM)
__combat = true; PetActionBar:ClearAllPoints(); PetActionBar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
check("no re-pin in combat", PetActionBar.__points.BOTTOM ~= nil); endCombat()
CB:AttachPetStance()
local tracker = ObjectiveTrackerFrame
check("tracker moved left of bars 4 + 5", tracker.__points.TOPRIGHT[2] == UIParent and tracker.__points.TOPRIGHT[4] == -(10 + 2 * 42 + 8) and tracker.__points.TOPRIGHT[5] == -280, tracker.__points.TOPRIGHT and tracker.__points.TOPRIGHT[4])
tracker:ClearAllPoints(); tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -5, -5)
check("tracker pinned against Edit Mode", tracker.__points.TOPRIGHT[4] == -102)
noErrors("pet")

step("== CustomBars settings")
P.custombars.size = 44; P.custombars.spacing = 2
CB:ApplySettings()
check("bars + buttons resized", bar1.__w == 12 * 46 - 2 and bar1.__h == 44 and bar1.buttons[2].__w == 44 and bar1.buttons[2].__points.LEFT[4] == 46 and bar4.__h == 550, bar1.__w)
check("UpdateConfig keeps the hotkey target (LAB merges with its defaults only)", bar1.buttons[1].__cfgCalls >= 1 and bar1.buttons[1].__cfg.outOfRangeColoring == "button" and bar1.buttons[1].__cfg.keyBoundTarget == "ACTIONBUTTON1" and bar4.buttons[3].__cfg.keyBoundTarget == "MULTIACTIONBAR3BUTTON3")
check("tracker offset follows the size", tracker.__points.TOPRIGHT[4] == -(10 + 2 * 46 + 8), tracker.__points.TOPRIGHT[4])
P.custombars.rangeIndicator = false; P.custombars.procGlow = false; P.custombars.showEmpty = false
CB:ApplySettings()
local c2 = bar1.buttons[1].__cfg
check("range / glow / grid options reach LAB", c2.outOfRangeColoring == "none" and c2.handleOverlay == false and c2.showGrid == false)
P.custombars.rangeIndicator = true; P.custombars.procGlow = true; P.custombars.showEmpty = true
P.custombars.bar3 = false; CB:ApplySettings()
check("bar3 hidden", not CB.bars.bar3:IsShown() and bar1:IsShown())
P.custombars.bar3 = true; P.custombars.moveTracker = false; CB:ApplySettings()
check("moveTracker off: original anchors back", tracker.__points.TOPRIGHT[4] == -5 and tracker.__points.TOPRIGHT[5] == -5 or tracker.__points.TOPRIGHT[4] == -30, tracker.__points.TOPRIGHT[4])
tracker:ClearAllPoints(); tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -9, -9)
check("and no longer pinned", tracker.__points.TOPRIGHT[4] == -9)
P.custombars.moveTracker = true; P.custombars.size = 38; P.custombars.spacing = 4; CB:ApplySettings()
check("back to 38 / 4", bar1.__w == 500 and tracker.__points.TOPRIGHT[4] == -102)
__combat = true; P.custombars.size = 30; CB:ApplySettings()
check("secure layout waits for the end of combat", bar1.__w == 500)
endCombat()
check("applied afterwards", bar1.__w == 12 * 34 - 4, bar1.__w)
P.custombars.size = 38; CB:ApplySettings()
noErrors("settings")

step("== CustomBars unlock / lock")
CB:Unlock()
check("overlays on every frame", CB.unlocked and bar1.dragOverlay:IsShown() and bar4.dragOverlay:IsShown() and holder.dragOverlay:IsShown())
bar1.dragOverlay.__scripts.OnDragStart(); check("drag", bar1.__moving == true)
bar1:ClearAllPoints(); bar1:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 15, -25)
bar1.dragOverlay.__scripts.OnDragStop()
local sp = P.custombars.positions.bar1
check("position saved with its anchor", sp.point == "TOPLEFT" and sp.relPoint == "TOPLEFT" and sp.x == 15 and sp.y == -25)
CB:PlaceFrame(bar1, "bar1", { "BOTTOM", 0, 70 })
check("restored from the save", bar1.__points.TOPLEFT and bar1.__points.TOPLEFT[4] == 15)
P.custombars.positions.bar2 = { point = "BOTTOM", x = 3, y = 4 }
CB:PlaceFrame(CB.bars.bar2, "bar2", { "BOTTOM", 0, 112 })
check("old save format (no relPoint) still loads", CB.bars.bar2.__points.BOTTOM[4] == 3 and CB.bars.bar2.__points.BOTTOM[3] == "BOTTOM")
P.custombars.positions.bar2 = nil
CB:Lock(); check("locked", not CB.unlocked and not bar1.dragOverlay:IsShown())
noErrors("unlock")

step("== CustomBars PvP fallback")
__pvp = true; __out = {}; fire("ADDON_RESTRICTION_STATE_CHANGED")
check("restricted match: Blizzard's bars back, ours hidden", CB.pvpFallback and not bar1:IsShown() and MainMenuBar.__alpha == 1 and ActionButton1.__mouse == true and __out[#__out]:find("PvP", 1, true) ~= nil)
CB:ApplySettings(); check("settings do not show the bars during the match", not bar1:IsShown())
__pvp = false; fire("ADDON_RESTRICTION_STATE_CHANGED")
check("match over: ours back, Blizzard's hidden", not CB.pvpFallback and bar1:IsShown() and MainMenuBar.__alpha == 0 and ActionButton1.__mouse == false)
__combat = true; __pvp = true; fire("ADDON_RESTRICTION_STATE_CHANGED")
check("change in combat waits", not CB.pvpFallback and bar1:IsShown())
endCombat(); check("then applies", CB.pvpFallback)
__pvp = false; fire("ADDON_RESTRICTION_STATE_CHANGED")
noErrors("pvp")

step("== CustomBars zoning + combat end")
MainMenuBar:SetAlpha(1)
Core:OnCombatEnd()
check("Blizzard bar that came back in combat is hidden again", MainMenuBar.__alpha == 0)
tracker:ClearAllPoints(); tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -1, -1)
fire("PLAYER_ENTERING_WORLD"); flush()
check("zoning re-asserts bindings + tracker", tracker.__points.TOPRIGHT[4] == -102)
noErrors("zoning")

step("== CustomBars disable / enable")
local made = #__labButtons
P.custombars.enabled = false; CB:ApplySettings()
check("module off: dark", S.CustomBars == false and not CB.live and not bar1:IsShown() and not CB.bars.bar5:IsShown())
check("paging stopped, keys released", __drivers[bar1] == nil and #__binds[bar1] == 0 and #__binds[bar4] == 0)
check("Blizzard's bars back", MainMenuBar.__alpha == 1 and MultiBarBottomLeft.__alpha == 1 and ActionButton1.__mouse == true and MultiBarBottomLeftButton1.__mouse == true)
check("pet + stance bars handed back", PetActionBar:GetParent() == UIParent and PetActionBar.__points.BOTTOM and PetActionBar.__points.BOTTOM[4] == 10 and StanceBar:GetParent() == UIParent and not holder:IsShown())
check("tracker back where Blizzard had it", tracker.__points.TOPRIGHT[4] == -9 and tracker.__points.TOPRIGHT[5] == -9, tracker.__points.TOPRIGHT[4])
tracker:ClearAllPoints(); tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -7, -7)
check("no longer pinned", tracker.__points.TOPRIGHT[4] == -7)
PetActionBar:ClearAllPoints(); PetActionBar:SetPoint("BOTTOM", UIParent, "BOTTOM", 1, 1)
check("pet bar no longer pinned", PetActionBar.__points.BOTTOM ~= nil and not PetActionBar.__points.CENTER)
__keys.ACTIONBUTTON1 = { "Z" }; fire("UPDATE_BINDINGS"); check("silent while off", #__binds[bar1] == 0)
__out = {}; CB:Unlock(); check("unlock says it is off", not CB.unlocked and __out[#__out]:find("nicht aktiv", 1, true) ~= nil)
P.custombars.enabled = true; CB:ApplySettings()
check("on again, same frames", S.CustomBars and CB.live and #__labButtons == made and bar1:IsShown() and __drivers[bar1] ~= nil and MainMenuBar.__alpha == 0, #__labButtons - made)
check("keys, pet bar, tracker back", __binds[bar1][1][1] == "Z" and PetActionBar:GetParent() == holder and tracker.__points.TOPRIGHT[4] == -102)
__combat = true; P.custombars.enabled = false; CB:ApplySettings()
check("disable in combat: still live until combat ends", CB.live and bar1:IsShown())
endCombat(); check("then dark", not CB.live and not bar1:IsShown() and MainMenuBar.__alpha == 1)
__combat = true; P.custombars.enabled = true; CB:ApplySettings()
check("enable in combat: waits", not CB.live)
endCombat(); check("then live", CB.live and bar1:IsShown() and MainMenuBar.__alpha == 0)
J.IS_CLASSIC = true; P.custombars.enabled = false; CB:ApplySettings(); CB.supported = nil
P.custombars.enabled = true; CB:ApplySettings()
check("Classic flavours keep Blizzard's bars", S.CustomBars == true and not CB.live and MainMenuBar.__alpha == 1)
J.IS_CLASSIC = false; P.custombars.enabled = false; CB:ApplySettings(); P.custombars.enabled = true; CB:ApplySettings()
check("retail again", CB.live)
noErrors("CustomBars disable")

-- ============================================================================ integration
step("== integration")
check("CombatFade sees the bars", count(J.CustomBars.bars) == 7)
__out = {}; Core:SlashCommand("status")
local status = table.concat(__out, "\n")
for _, n in ipairs({ "ActionBars", "CustomBars" }) do check("status lists " .. n, status:find(n, 1, true) ~= nil) end
P.actionbars.enabled = false; P.custombars.enabled = false
J.Database:OnProfileChanged()
check("profile change disables both", S.ActionBars == false and S.CustomBars == false and not CB.live and ab1.__w == 45)
P.actionbars.enabled = true; P.custombars.enabled = true
J.Database:OnProfileChanged(); flush()
check("profile change re-enables both", S.ActionBars and S.CustomBars and CB.live and ab1.__w == 40)
Core:OnCombatStart(); Core:OnCombatEnd()
check("old self-bootstrap is gone", CB.Initialize == nil and AB.StyleBlizzardBars == nil)
noErrors("integration")

io.stdout:write(string.format("[bars] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[bars]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_bars_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_bars_run.py", "exec"))
