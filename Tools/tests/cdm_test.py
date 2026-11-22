"""Tests: the optional Cooldown Manager skin (v1.9.0): lifecycle, restore, defensive behaviour (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["CooldownSkin/CooldownSkin"]', head, count=1, flags=re.S)

panel = open(os.path.join(HERE, "..", "..", "Core", "Config", "Panels2.lua"), encoding="utf-8").read()
missing = [k for k in ("enabled", "essential", "utility", "buffs", "bars", "ring", "zoom", "flat", "textScale")
           if not re.search(r'"cooldownskin",\s*"%s"' % k, panel)]
MISSING = ",".join(missing)

TESTS = r'''
print("running tests", flush=True)
lua.globals()["__missingKeys"] = MISSING
lua.execute(r"""
local J = JugoUI
local fails, passes = 0, 0
local function step(n) io.stdout:write(n, string.char(10)); io.stdout:flush() end
local function check(name, cond, extra)
  if cond then passes = passes + 1 else fails = fails + 1; io.stdout:write("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or ""), string.char(10)); io.stdout:flush() end
end
local function flush() for i = 1, 4 do local q = __timers; __timers = {}; for _, fn in ipairs(q) do fn() end end end
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]); __errors = {} end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end
local function near(a, b) return math.abs(a - b) < 0.0001 end

-- ---- mocks of the Cooldown Manager (field names as the module expects them) ------------------------
local function mkTexture(atlas)
  local t = CreateFrame("Frame")
  t.GetObjectType = function() return "Texture" end
  t.GetAtlas = function() return atlas end
  return t
end
local function mkIcon(item, mask)
  local i = CreateFrame("Frame")
  i.GetObjectType = function() return "Texture" end
  i.__coords = { 0, 0, 0, 1, 1, 0, 1, 1 }
  i.GetTexCoord = function(s) return unpack(s.__coords) end
  i.SetTexCoord = function(s, ...) s.__coords = { ... } end
  i.__pts = { { "CENTER", item, "CENTER", 0, 0 } }
  i.GetNumPoints = function(s) return #s.__pts end
  i.GetPoint = function(s, n) local p = s.__pts[n]; return p[1], p[2], p[3], p[4], p[5] end
  i.ClearAllPoints = function(s) s.__pts = {} end
  i.SetPoint = function(s, a, b, c, d, e) s.__pts[#s.__pts + 1] = { a, b, c, d, e } end
  i.__masks = mask and { mask } or {}
  i.GetNumMaskTextures = function(s) return #s.__masks end
  i.GetMaskTexture = function(s, n) return s.__masks[n] end
  i.RemoveMaskTexture = function(s, m) for k, v in ipairs(s.__masks) do if v == m then table.remove(s.__masks, k) break end end end
  i.AddMaskTexture = function(s, m) s.__masks[#s.__masks + 1] = m end
  return i
end
local function mkFont(size)
  local f = CreateFrame("Frame")
  f.__font = { "Fonts/FRIZQT__.TTF", size, "" }
  f.GetFont = function(s) return unpack(s.__font) end
  f.SetFont = function(s, a, b, c) s.__font = { a, b, c } end
  return f
end
local function mkBar()
  local bar = CreateFrame("Frame")
  bar.GetObjectType = function() return "StatusBar" end
  local tex = CreateFrame("Frame")
  tex.GetAtlas = function() return "orig-bar-atlas" end
  bar.GetStatusBarTexture = function() return tex end
  bar.SetStatusBarTexture = function(s, v) s.__set = v end
  bar.BarBG = mkTexture("bar-bg")
  return bar
end
local function mkItem(kind)
  local item = CreateFrame("Frame")
  item.__mask = CreateFrame("Frame")
  item.Icon = mkIcon(item, item.__mask)
  item.__overlay = mkTexture("UI-HUD-CoolDownManager-IconOverlay")
  item.__debuff = mkTexture("UI-HUD-CoolDownManager-DebuffBorder")
  item.__other = mkTexture("SomethingElse")
  item.GetRegions = function(s) return s.Icon, s.__overlay, s.__debuff, s.__other end
  item.Applications = CreateFrame("Frame")
  item.Applications.Applications = mkFont(14)
  if kind == "bar" then item.Bar = mkBar(); item.Duration = mkFont(12); item.Name = mkFont(12) end
  return item
end
local function mkViewer(name, items)
  local v = CreateFrame("Frame", name)
  v.__kids = {}
  for _, it in ipairs(items) do v.__kids[#v.__kids + 1] = it end
  v.__kids[#v.__kids + 1] = CreateFrame("Frame")     -- a child that is not an item (no Icon)
  v.GetChildren = function(s) return unpack(s.__kids) end
  v.RefreshLayout = function() end
  return v
end

local itemsE = { mkItem(), mkItem() }
local itemsU = { mkItem() }
local itemsB = { mkItem() }
local itemsBar = { mkItem("bar") }
mkViewer("EssentialCooldownViewer", itemsE)
mkViewer("UtilityCooldownViewer", itemsU)
mkViewer("BuffIconCooldownViewer", itemsB)
mkViewer("BuffBarCooldownViewer", itemsBar)

local Core = J.Core
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local S, P = Core.moduleStatus, J.db.profile
local CS = J.CooldownSkin

-- ============================================================================ opt-in
step("== off by default")
check("the module is registered and OFF by default (opt-in)", CS and S.CooldownSkin == false)
local noticed = false
for _, line in ipairs(__out) do if tostring(line):find("CooldownSkin", 1, true) then noticed = true end end
check("no 'Disabled:' notice for an opt-in module", not noticed)
local hooksBase = #__hooks
check("nothing was touched while it is off", itemsE[1].Icon.__coords[1] == 0 and #itemsE[1].Icon.__masks == 1 and count(CS.skinned) == 0)
check("four viewers are known", count(CS.viewers) == 4)

-- ============================================================================ enable
step("== enable")
local framesBefore = #__frames
P.cooldownskin = { enabled = true }
CS:ApplySettings()
flush()
noErrors("enable")
check("enabled", S.CooldownSkin == true and CS.active)
check("every real item of the four viewers is skinned (5 + 1 bar), the odd child is not", count(CS.skinned) == 5, count(CS.skinned))
local it1 = itemsE[1]
check("zoom: icon crop", near(it1.Icon.__coords[1], 0.08) and near(it1.Icon.__coords[2], 0.92))
check("ring: icon sits one pixel inside the item", #it1.Icon.__pts == 2 and it1.Icon.__pts[1][2] == it1 and it1.Icon.__pts[1][1] == "TOPLEFT" and it1.Icon.__pts[2][1] == "BOTTOMRIGHT")
check("flat: the rounded mask is gone", #it1.Icon.__masks == 0)
check("flat: Blizzard's overlay texture is hidden", it1.__overlay:GetAlpha() == 0)
check("an unrelated texture is left alone", it1.__other:GetAlpha() == 1)
check("a debuff border is left alone", it1.__debuff:GetAlpha() == 1)
check("our own font replaces Blizzard's, size kept (100 %)", it1.Applications.Applications.__font[2] == 14 and it1.Applications.Applications.__font[1] ~= "Fonts/FRIZQT__.TTF"
      and it1.Applications.Applications.__font[3] == "OUTLINE", table.concat(it1.Applications.Applications.__font, ","))
check("the ring lives on our own child frame", CS.skinned[it1].host and CS.skinned[it1].host.jugoCell and #__frames > framesBefore)
local foreign = {}
for k in pairs(it1) do if type(k) == "string" and k:lower():find("jugo", 1, true) then foreign[#foreign + 1] = k end end
check("NOTHING of ours is written as a field onto Blizzard's item frame", #foreign == 0, foreign[1])
local bar = itemsBar[1]
check("bar: flat texture", bar.Bar.__set == "Interface\\Buttons\\WHITE8X8")
check("bar: Blizzard's bar background hidden behind our cell", bar.Bar.BarBG:GetAlpha() == 0 and CS.skinned[bar].barHost)
check("bar: the icon keeps its place (own cell), picture zoomed", #bar.Icon.__pts == 1 and near(bar.Icon.__coords[1], 0.08))
check("bar: durations and names restyled", bar.Duration.__font[3] == "OUTLINE" and bar.Name.__font[3] == "OUTLINE")

-- ============================================================================ hooks / new items
step("== refresh hooks")
check("hooks were installed on the four viewers", #__hooks - hooksBase >= 4, #__hooks - hooksBase)
local newItem = mkItem()
local E = _G.EssentialCooldownViewer
table.insert(E.__kids, 1, newItem)
E:RefreshLayout()
check("a refresh of the viewer schedules a pass (no work inside Blizzard's call)", count(CS.skinned) == 5 and #__timers >= 1)
flush()
check("the new item is skinned after the pass", count(CS.skinned) == 6 and near(newItem.Icon.__coords[1], 0.08))
local timersBefore = #__timers
E:RefreshLayout(); E:RefreshLayout(); E:RefreshLayout()
check("many refreshes are coalesced into one pass", #__timers - timersBefore == 1, #__timers - timersBefore)
flush()
noErrors("refresh")

-- ============================================================================ options
step("== options")
P.cooldownskin.zoom = false
CS:ApplySettings(); flush()
check("zoom off: the original crop is back", it1.Icon.__coords[1] == 0 and it1.Icon.__coords[2] == 0 and it1.Icon.__coords[4] == 1)
P.cooldownskin.ring = false
CS:ApplySettings(); flush()
check("ring off: original anchors back", #it1.Icon.__pts == 1 and it1.Icon.__pts[1][1] == "CENTER")
check("ring off: cell hidden", CS.skinned[it1].host == nil or CS.skinned[it1].host.jugoCell.ring:IsShown() == false)
P.cooldownskin.flat = false
CS:ApplySettings(); flush()
check("flat off: mask back, overlay visible again", #it1.Icon.__masks == 1 and it1.__overlay:GetAlpha() == 1)
P.cooldownskin.ring, P.cooldownskin.zoom, P.cooldownskin.flat, P.cooldownskin.textScale = true, true, true, 150
CS:ApplySettings(); flush()
check("text scale 150 %: 14 -> 21", it1.Applications.Applications.__font[2] == 21, it1.Applications.Applications.__font[2])
P.cooldownskin.textScale = 100
P.cooldownskin.utility = false
CS:ApplySettings(); flush()
check("a viewer switched off is handed back, the others stay skinned", itemsU[1].Icon.__coords[1] == 0 and #itemsU[1].Icon.__masks == 1 and near(itemsE[1].Icon.__coords[1], 0.08))
P.cooldownskin.utility = true
CS:ApplySettings(); flush()
check("and comes back", near(itemsU[1].Icon.__coords[1], 0.08))
noErrors("options")

-- ============================================================================ disable
step("== disable")
P.cooldownskin.enabled = false
CS:ApplySettings(); flush()
check("disabled", S.CooldownSkin == false and not CS.active)
local allBack = true
for _, list in ipairs({ itemsE, itemsU, itemsB }) do
  for _, it in ipairs(list) do
    local ic = it.Icon
    if not (ic.__coords[1] == 0 and ic.__coords[2] == 0 and #ic.__pts == 1 and ic.__pts[1][1] == "CENTER" and #ic.__masks == 1
            and it.__overlay:GetAlpha() == 1 and it.Applications.Applications.__font[1] == "Fonts/FRIZQT__.TTF"
            and it.Applications.Applications.__font[2] == 14) then allBack = false end
  end
end
check("everything of Blizzard's is exactly as before", allBack)
check("the bar is exactly as before", bar.Bar.__set == "orig-bar-atlas" and bar.Bar.BarBG:GetAlpha() == 1 and bar.Duration.__font[2] == 12 and bar.Duration.__font[1] == "Fonts/FRIZQT__.TTF")
check("no record kept", count(CS.skinned) == 0)
local before = count(CS.skinned)
E:RefreshLayout(); flush()
check("a refresh after disabling does nothing", count(CS.skinned) == before and itemsE[1].Icon.__coords[1] == 0)
noErrors("disable")

-- ============================================================================ defensive behaviour
step("== defensive")
-- an item whose icon throws on every call must not stop the other items or raise
local bad = mkItem()
bad.Icon.GetTexCoord = function() error("boom") end
table.insert(E.__kids, 1, bad)
P.cooldownskin.enabled = true
CS:ApplySettings(); flush()
check("a failing item raises nothing and the others are still skinned", near(itemsE[1].Icon.__coords[1], 0.08) and #__errors == 0, __errors[1])
__errors = {}
-- forbidden viewer / unknown fields
local odd = CreateFrame("Frame"); odd.IsForbidden = function() return true end; odd.Icon = mkIcon(odd, nil)
table.insert(E.__kids, odd)
CS:Pass(); flush()
check("a forbidden frame is skipped", odd.Icon.__coords[1] == 0)
-- a client without any of the viewers
local savedViewers = { _G.EssentialCooldownViewer, _G.UtilityCooldownViewer, _G.BuffIconCooldownViewer, _G.BuffBarCooldownViewer }
_G.EssentialCooldownViewer, _G.UtilityCooldownViewer, _G.BuffIconCooldownViewer, _G.BuffBarCooldownViewer = nil, nil, nil, nil
check("without the viewers a pass is a no-op", pcall(CS.Pass, CS) and #__errors == 0)
check("Frames() is empty without viewers", #CS:Frames() == 0)
_G.EssentialCooldownViewer, _G.UtilityCooldownViewer, _G.BuffIconCooldownViewer, _G.BuffBarCooldownViewer = unpack(savedViewers)
check("Frames() lists the four viewers", #CS:Frames() == 4)
-- a viewer without any known refresh entry point falls back to a slow check
local plain = { GetObjectType = function() return "Frame" end, GetChildren = function() return end }
_G.EssentialCooldownViewer = plain
__tickers = {}
CS.needsPoll = false
CS:Pass()
check("no hookable method: a 1 second check replaces the hooks", CS.needsPoll == true and #__tickers == 1)
P.cooldownskin.enabled = false
CS:ApplySettings(); flush()
check("disabling cancels the check", __tickers[1].cancelled == true and CS.ticker == nil)
_G.EssentialCooldownViewer = savedViewers[1]
noErrors("defensive")

-- ============================================================================ visibility rule + config
step("== visibility element")
local e = J.Visibility.byKey.cdm
check("the Visibility page has a Cooldown-Manager entry", e and e.name == "Cooldown-Manager")
check("its frames are the four viewers", #e.frames() == 4)

-- ============================================================================ config panel
step("== config")
check("the qol panel offers every cooldownskin option: " .. __missingKeys, __missingKeys == "")
noErrors("config")

print(string.format("[cdm] %d passed, %d failed", passes, fails))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[cdm]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''
exec(compile(head + TESTS, "_cdm_run.py", "exec"))
