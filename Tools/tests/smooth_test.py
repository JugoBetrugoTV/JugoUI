"""Tests: smooth bars (Enum.StatusBarInterpolation), pixel helper, surface tokens."""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = []', head, count=1, flags=re.S)
head = head.replace('"Core/Utilities.lua",', '"Core/Utilities.lua", "Core/Design.lua",', 1)

TESTS = r'''
load("Core/MinimapButton.lua", ns)
lua.execute(r"""
local J = JugoUI
local Util = J.Util
passes, fails = 0, 0
function check(name, cond, extra)
  if cond then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or "")) end
end
local function Bar()
  local b = { calls = {} }
  function b:SetMinMaxValues(lo, hi) self.min, self.max = lo, hi end
  function b:SetValue(v, i) self.v, self.i = v, i; self.n = (self.n or 0) + 1 end
  return b
end

-- no Enum: plain SetValue
_G.Enum = nil
local b = Bar(); Util.SetBarValue(b, 5, 10, true)
check("no enum: value set without interpolation", b.v == 5 and b.max == 10 and b.i == nil)

-- with Enum: interpolation only when asked
_G.Enum = { StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 } }
b = Bar(); Util.SetBarValue(b, 5, 10, true)
check("smooth: ExponentialEaseOut passed", b.v == 5 and b.i == 1)
b = Bar(); Util.SetBarValue(b, 5, 10, false)
check("not smooth: plain", b.i == nil)
b = Bar(); Util.SetBarValue(b, 5, 10)
check("default is plain", b.i == nil)
b = Bar(); Util.SetBarValue(b, "SECRET", "SECRETMAX", true)
check("secret values are passed straight through", b.v == "SECRET" and b.max == "SECRETMAX" and b.i == 1)

-- SmoothFor: only the same unit smooths
local guid = "Player-1"
_G.UnitGUID = function(u) return guid end
J.db = { profile = { general = {} } }
local f = {}
check("first update of a unit: no smoothing", Util.SmoothFor(f, "k", "target") == false)
check("same unit again: smoothing", Util.SmoothFor(f, "k", "target") == true)
guid = "Creature-2"
check("unit switched: jump, no smoothing", Util.SmoothFor(f, "k", "target") == false)
check("and smooth again afterwards", Util.SmoothFor(f, "k", "target") == true)
J.db.profile.general.smoothBars = false
check("setting off: never smooth", Util.SmoothFor(f, "k", "target") == false)
J.db.profile.general.smoothBars = nil
_G.UnitGUID = function() return nil end
check("no guid: no smoothing", Util.SmoothFor(f, "k", "target") == false)
check("independent keys per bar", (function() guid = "A"; _G.UnitGUID = function() return "A" end; local g = {}; Util.SmoothFor(g, "h", "player"); return Util.SmoothFor(g, "p", "player") == false end)())

-- pixel helper
_G.GetPhysicalScreenSize = function() return 1920, 1080 end
UIParent.GetHeight = function() return 768 end
check("Px: 768 UI units over 1080 pixels", math.abs(Util.Px(1) - 768/1080) < 1e-9 and math.abs(Util.Px(2) - 2*768/1080) < 1e-9, Util.Px(1))
_G.GetPhysicalScreenSize = nil
check("Px falls back to n without the API", Util.Px(1) == 1 and Util.Px() == 1)
_G.GetPhysicalScreenSize = function() return 1920, 0 end
check("Px falls back on a bad screen size", Util.Px(1) == 1)
check("JugoUI.Px is exported", J.Px == Util.Px)

-- surface tokens
local S = J.Surface
check("surface tokens exist and are 4-number colours", S and #S.frame == 4 and #S.border == 4 and #S.barBg == 4 and #S.powerBg == 4)
check("Design re-exports them", J.Design and J.Design.surface == S)
-- pixel snapping of saved offsets
_G.GetPhysicalScreenSize = function() return 1920, 1080 end
UIParent.GetHeight = function() return 768 end
local px = 768 / 1080
local snapped = Util.SnapOffset(143.37)
check("SnapOffset lands on the pixel grid", math.abs(snapped / px - math.floor(snapped / px + 0.5)) < 1e-6, snapped)
check("SnapOffset keeps nil and non-numbers", Util.SnapOffset(nil) == nil and Util.SnapOffset("x") == "x")
check("SnapOffset moves by at most half a pixel", math.abs(snapped - 143.37) <= px / 2 + 1e-9)
_G.GetPhysicalScreenSize = nil
check("SnapOffset without the API: unchanged grid of 1", Util.SnapOffset(2.4) == 2)

-- health colour curve
local pts = {}
_G.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a, GetRGB = function(self) return self.r, self.g, self.b end } end
_G.Enum = { LuaCurveType = { Linear = 1 } }
_G.C_CurveUtil = { CreateColorCurve = function()
  local c = {}
  function c:SetType(t) self.t = t end
  function c:AddPoint(x, col) pts[#pts + 1] = x end
  return c
end }
_G.UnitHealthPercent = nil
check("no UnitHealthPercent: nil", Util.HealthColorCurve("target") == nil)
_G.UnitHealthPercent = function(unit, predicted, curve) return CreateColor(0.1, 0.9, 0.3, 1) end
local cr, cg, cb = Util.HealthColorCurve("target")
check("curve colour returned (3 points built once)", cr == 0.1 and cg == 0.9 and cb == 0.3 and #pts == 3, #pts)
Util.HealthColorCurve("target")
check("the curve is built only once", #pts == 3)
_G.UnitHealthPercent = function() error("restricted") end
check("an error inside UnitHealthPercent gives nil, not an error", Util.HealthColorCurve("target") == nil)

-- /jugo restrict
local cv = { secretCombatRestrictionsForced = "0", secretEncounterRestrictionsForced = "0" }
_G.GetCVar = function(n) return cv[n] end
_G.SetCVar = function(n, v) cv[n] = v end
local printed = {}
local oldPrint = Util.Print
Util.Print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local oldGPrint = _G.print
_G.print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
J.Core:SlashCommand("restrict on")
check("restrict on sets the known CVars", cv.secretCombatRestrictionsForced == "1" and cv.secretEncounterRestrictionsForced == "1")
J.Core:SlashCommand("restrict off")
check("restrict off clears them", cv.secretCombatRestrictionsForced == "0" and cv.secretEncounterRestrictionsForced == "0")
printed = {}
cv = {}
J.Core:SlashCommand("restrict on")
check("no such CVars: says so, sets nothing", next(cv) == nil)
cv = { taintLog = "0" }
J.Core:SlashCommand("taint on")
check("taint on sets taintLog 2", cv.taintLog == "2")
J.Core:SlashCommand("taint off")
check("taint off sets taintLog 0", cv.taintLog == "0")
cv = {}
J.Core:SlashCommand("taint on")
check("no taintLog CVar: nothing set", next(cv) == nil)
Util.Print = oldPrint
_G.print = oldGPrint

-- Addon Compartment entry points named in the TOC
local opened = 0
J.Config = { Toggle = function() opened = opened + 1 end, UnlockAll = function() J.__un = true end, LockAll = function() J.__un = false end }
JugoUI_OnAddonCompartmentClick("JugoUI", "LeftButton", {})
check("compartment left click opens the settings", opened == 1)
JugoUI_OnAddonCompartmentClick("JugoUI", "RightButton", {})
check("compartment right click unlocks", J.__un == true and opened == 1)
JugoUI_OnAddonCompartmentClick("JugoUI", "RightButton", {})
check("and locks again", J.__un == false)
check("enter / leave exist", type(JugoUI_OnAddonCompartmentEnter) == "function" and type(JugoUI_OnAddonCompartmentLeave) == "function")
local ok = pcall(JugoUI_OnAddonCompartmentEnter, "JugoUI", nil)
check("enter without a button does not raise", ok)

-- the cell helper (the action-bar look shared by every icon-like thing)
local FM = getmetatable(UIParent)
FM.SetColorTexture = function(s, r, g, b, a2) s.__ct = { r, g, b, a2 } end
FM.SetPoint = function(s, p, rel, rp, x, y) s.__points = s.__points or {}; s.__points[p] = { p, rel, rp, x, y } end
FM.SetTexCoord = function(s, ...) s.__tex8 = { ... } end
FM.SetFont = function(s, p, z, f) s.__font = { p, z, f } end
FM.ClearAllPoints = function(s) s.__points = {} end
FM.SetShown = function(s, v) s.__shown = v and true or false end
FM.IsShown = function(s) return s.__shown ~= false end
local cf = CreateFrame("Frame")
local cell = Util.AddCell(cf)
check("AddCell builds ring + body and remembers them", cell and cell.ring and cell.bg and cf.jugoCell == cell)
check("AddCell is idempotent", Util.AddCell(cf) == cell)
check("ring and body use the surface tokens", cell.ring.__ct[1] == J.Surface.ring[1] and cell.ring.__ct[4] == J.Surface.ring[4] and cell.bg.__ct[4] == J.Surface.cell[4])
Util.CellTint(cf, 0.2, 0.4, 0.6, 0.9)
check("CellTint colours the ring", cell.ring.__ct[1] == 0.2 and cell.ring.__ct[3] == 0.6 and cell.ring.__ct[4] == 0.9)
Util.CellTint(cf)
check("CellTint() gives the neutral ring back", cell.ring.__ct[1] == J.Surface.ring[1] and cell.ring.__ct[4] == J.Surface.ring[4])
Util.CellShow(cf, false)
check("CellShow(false) hides both", not cell.ring:IsShown() and not cell.bg:IsShown())
Util.CellShow(cf, true)
check("CellShow(true) shows both", cell.ring:IsShown() and cell.bg:IsShown())
check("CellTint / CellShow on a frame without a cell do nothing", pcall(Util.CellTint, CreateFrame("Frame"), 1, 1, 1) and pcall(Util.CellShow, CreateFrame("Frame"), true))
local icon = cf:CreateTexture()
Util.CellIcon(icon, cf)
check("CellIcon crops and insets by one pixel", icon.__tex8 and icon.__tex8[1] == 0.08 and icon.__points.TOPLEFT[4] == 1 and icon.__points.BOTTOMRIGHT[5] == 1)
local fs = cf:CreateFontString()
Util.CellText(fs, cf, "count")
check("CellText count: bottom right, 13", fs.__font[2] == 13 and fs.__font[3] == "OUTLINE" and fs.__points.BOTTOMRIGHT ~= nil)
Util.CellText(fs, cf, "time", 0.5)
check("CellText scales the size and moves the text", fs.__font[2] == 6 or fs.__font[2] == 8, fs.__font[2])
check("CellText: unknown kind is ignored", pcall(Util.CellText, fs, cf, "nonsense"))
check("IconBorderColor is the ring in the flat style", select(1, Util.IconBorderColor()) == J.Surface.ring[1] and select(4, Util.IconBorderColor()) == J.Surface.ring[4])

print(string.format("[smooth] %d passed, %d failed", passes, fails))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[smooth]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''
exec(compile(head + TESTS, "_smooth_run.py", "exec"))
