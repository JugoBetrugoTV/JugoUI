"""Behavioural tests: Buffs + PlayerBuffs + CastBar (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["Buffs/Buffs", "PlayerBuffs/PlayerBuffs", "CastBar/CastBar"]', head, count=1, flags=re.S)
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
function FM.RegisterUnitEvent(s, e, ...) s.__events[e] = true; s.__unitFilter = { ... } end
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
function FM.SetBackdropColor(s, r, g, b, a) s.__bd = { r, g, b, a } end
function FM.SetBackdropBorderColor(s, r, g, b, a) s.__bdb = { r, g, b, a } end
function FM.SetTextColor(s, r, g, b, a) s.__tc = { r, g, b, a } end
function FM.GetTextColor(s) local c = s.__tc or { 1, 1, 1 }; return c[1], c[2], c[3] end
function FM.SetVertexColor(s, r, g, b, a) s.__vc = { r, g, b, a } end
function FM.SetColorTexture(s, r, g, b, a) s.__ct = { r, g, b, a } end
function FM.SetTexCoord(s, ...) s.__tex8 = { ... } end
function FM.GetTexCoord(s) local t = s.__tex8 or { 0, 0, 0, 1, 1, 0, 1, 1 }; return unpack(t, 1, 8) end
function FM.GetLeft(s) return s.__l end
function FM.GetRight(s) return s.__r end
function FM.GetTop(s) return s.__t end
function FM.GetBottom(s) return s.__b end
function FM.SetAlphaFromBoolean(s, v) s.__afb = v end
function FM.StartSizing(s) s.__sizing = true end
function FM.SetAlpha(s, a) s.__alpha = a end
function FM.SetCooldown(s, a, b) s.__cd = { a, b } end
function FM.Clear(s) s.__cleared = true end

local baseCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
  local f = baseCreate(kind, name, parent, template)
  f.__parent = parent
  if kind == "StatusBar" then
    f.SetStatusBarTexture = function(s, t) s.__st = t end
    f.SetStatusBarColor = function(s, r, g, b) s.__sc = { r, g, b } end
    f.GetStatusBarTexture = function(s) s.__sbt = s.__sbt or s:CreateTexture(); return s.__sbt end
    f.SetTimerDuration = function(s, ...) s.__timer = { ... } end
  elseif kind == "Cooldown" then
    f.SetHideCountdownNumbers = function(s, v) s.__hideNums = v end
  end
  return f
end

__hider = nil
_G.GetNetStats = function() return 0, 0, 35, 60 end
_G.DebuffTypeColor = { Magic = { r = 0.2, g = 0.6, b = 1 } }

-- Blizzard frames ----------------------------------------------------------------
local function aura(parent, debuff)
  local b = CreateFrame("Button", nil, parent)
  b.Icon = b:CreateTexture(); b.Border = b:CreateTexture(); b.Symbol = false
  b.Duration = b:CreateFontString(); b.Count = b:CreateFontString()
  b.Duration:SetFont("Fonts\\ARIALN.TTF", 11, ""); b.Duration:SetPoint("TOP", b, "BOTTOM", 0, -2)
  b.Count:SetFont("Fonts\\ARIALN.TTF", 14, ""); b.Count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
  b.Icon:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0); b.Icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
  if debuff then b.Update = function() end end
  return b
end
_G.BuffFrame = CreateFrame("Frame", "BuffFrame", UIParent)
BuffFrame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -205, -13)
BuffFrame.__events.UNIT_AURA = true
BuffFrame.__scripts.OnShow = "blizzard-onshow"
BuffFrame.UpdateAuraButtons = function() end
BuffFrame.auraFrames = { aura(BuffFrame), aura(BuffFrame) }
_G.DebuffFrame = CreateFrame("Frame", "DebuffFrame", UIParent)
DebuffFrame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -205, -110)
DebuffFrame.__events.UNIT_AURA = true
DebuffFrame.auraFrames = { aura(DebuffFrame, true) }

_G.PlayerCastingBarFrame = CreateFrame("Frame", "PlayerCastingBarFrame", UIParent)
PlayerCastingBarFrame.__events.UNIT_SPELLCAST_START = true
PlayerCastingBarFrame.__scripts.OnEvent = "blizzard-onevent"
_G.TargetFrameSpellBar = CreateFrame("Frame", "TargetFrameSpellBar", UIParent)
_G.FocusFrameSpellBar = CreateFrame("Frame", "FocusFrameSpellBar", UIParent)
_G.PetCastingBarFrame = CreateFrame("Frame", "PetCastingBarFrame", UIParent)

-- fake AuraContainer ---------------------------------------------------------------
__acAvail, __acCreated, __acUpdates, __acFailDebuff = true, {}, {}, false
local function fakeAC(parent, cfg)
  local c = { parent = parent, cfg = cfg, enabled = true, shown = true }
  function c:SetEnabled(v) self.enabled = v end
  function c:SetShown(v) self.shown = v end
  function c:Hide() self.shown = false end
  return c
end
JugoUI.AuraContainer = {
  IsAvailable = function() return __acAvail end,
  Create = function(parent, cfg)
    if cfg.filter == "HARMFUL" and __acFailDebuff then return nil end
    local c = fakeAC(parent, cfg); table.insert(__acCreated, c); return c
  end,
  Update = function(c, changes) table.insert(__acUpdates, { c, changes }); for k, v in pairs(changes) do c.cfg[k] = v end end,
}

-- aura API for the fallback renderer
__buffs, __debuffs = {}, {}
_G.C_UnitAuras = {
  GetBuffDataByIndex = function(unit, i) return __buffs[i] end,
  GetDebuffDataByIndex = function(unit, i) return __debuffs[i] end,
}

-- casting API --------------------------------------------------------------------
__casts, __channels, __stageMs = {}, {}, { 500, 500, 500 }
_G.UnitCastingInfo = function(unit)
  local c = __casts[unit]; if not c then return nil end
  return c.name, "text", c.texture or 1, c.start, c.finish, false, "cast-id", c.locked, c.spell
end
_G.UnitChannelInfo = function(unit)
  local c = __channels[unit]; if not c then return nil end
  return c.name, "text", c.texture or 2, c.start, c.finish, false, c.locked, c.spell, c.empowered, c.stages
end
_G.UnitCastingDuration = function() return "CAST_DUR" end
_G.UnitChannelDuration = function() return "CHAN_DUR" end
_G.GetUnitEmpowerStageDuration = function(unit, i) return __stageMs[i + 1] end
""")
'''
head = head.replace("for m in MODULES:", STUBS + "\nfor m in MODULES:", 1)

TESTS = r'''
print("running tests", flush=True)
lua.execute(r"""
__testLocale = "enUS"   -- these suites check English-authored texts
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
    if f.__events[event] and f.__unitFilter and f.__unitFilter[1] == unit and f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, unit) end
  end
end
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]); __errors = {} end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end
local function hidden(frame) local p = frame:GetParent(); return p ~= nil and p ~= UIParent and not p:IsShown() end

local Core = J.Core
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local S, P = Core.moduleStatus, J.db.profile
for _, n in ipairs({ "Buffs", "PlayerBuffs", "CastBar" }) do check("enabled at login: " .. n, S[n] == true, S[n]) end
local B, PB, C = J.Buffs, J.PlayerBuffs, J.CastBar

-- ============================================================================ utilities
step("== HideBlizzardFrame")
local U = J.Util
local f = CreateFrame("Frame", nil, UIParent)
check("hide parks the frame", U.HideBlizzardFrame(f) and hidden(f) and U.IsBlizzardFrameHidden(f))
local hiderFrame = f:GetParent()
check("hide twice keeps the ORIGINAL parent", U.HideBlizzardFrame(f) and U.RestoreBlizzardFrame(f) and f:GetParent() == UIParent and not U.IsBlizzardFrameHidden(f))
U.HideBlizzardFrame(f); f:SetParent(UIParent)
check("a re-parented frame is parked again", U.HideBlizzardFrame(f) and f:GetParent() == hiderFrame)
U.RestoreBlizzardFrame(f)
check("restoring an untouched frame is a no-op", U.RestoreBlizzardFrame(CreateFrame("Frame")) == true)
f.__protected = true; __combat = true
check("protected frame in combat: refuses", U.HideBlizzardFrame(f) == false and f:GetParent() == UIParent)
__combat = false; f.__protected = false
check("nil is safe", U.HideBlizzardFrame(nil) == false and U.RestoreBlizzardFrame(nil) == true)

-- ============================================================================ PlayerBuffs on (default)
step("== PlayerBuffs container renderer")
check("PlayerBuffs active, AuraContainer renderer", PB.active and PB.renderer == "container" and #__acCreated == 2)
local bc, dc = PB.buffContainer, PB.debuffContainer
check("holders built", bc and dc and bc.__name == "JugoUI_BuffContainer" and dc.__name == "JugoUI_DebuffContainer" and bc:IsShown() and dc:IsShown())
check("holder size follows size / per-row", bc.__w == 12 * 36 and bc.__h == 96 and dc.__w == 8 * 40 and dc.__h == 72, bc.__w)
local bp = P.playerBuffs.buffPosition
check("saved position used", bc.__points[bp[1]] and bc.__points[bp[1]][4] == bp[3], bp[3])
local b, d = __acCreated[1].cfg, __acCreated[2].cfg
check("buff container config", b.unit == "player" and b.filter == "HELPFUL" and b.size == 32 and b.perRow == 12 and b.growth == "LEFT" and b.max == 40 and b.cancelOnRightClick and b.showDuration)
check("debuff container config", d.filter == "HARMFUL" and d.size == 36 and d.perRow == 8 and d.max == 20 and d.dispelBorder)
check("containers enabled", __acCreated[1].enabled and __acCreated[1].shown and __acCreated[2].enabled)
noErrors("PlayerBuffs on")

step("== Blizzard frames hidden (reversible)")
check("mode hidden", B.mode == "hidden")
check("BuffFrame + DebuffFrame parked", hidden(BuffFrame) and hidden(DebuffFrame))
check("their events and scripts are untouched", BuffFrame.__events.UNIT_AURA == true and BuffFrame.__scripts.OnShow == "blizzard-onshow")
check("no movers built while hidden", B.frames.buffMover == nil)

step("== PlayerBuffs settings")
P.playerBuffs.buffSize = 40; P.playerBuffs.buffsPerRow = 10; P.playerBuffs.debuffGrowth = "RIGHT"; P.playerBuffs.showDebuffDurations = false
__acUpdates = {}
PB:ApplySettings()
check("containers updated through AuraContainer.Update", #__acUpdates == 2 and __acUpdates[1][2].size == 40 and __acUpdates[1][2].perRow == 10 and __acUpdates[2][2].growth == "RIGHT" and __acUpdates[2][2].showDuration == false)
check("holders resized", bc.__w == 10 * 44 and bc.__h == 120, bc.__w)
P.playerBuffs.buffSize = 32; P.playerBuffs.buffsPerRow = 12; P.playerBuffs.debuffGrowth = "LEFT"; P.playerBuffs.showDebuffDurations = true
PB:ApplySettings()
noErrors("settings")

step("== PlayerBuffs unlock / lock / reset")
PB:Unlock()
check("unlocked: holders take the mouse, overlay shown", PB.unlocked and bc.__mouse == true and bc.unlockOverlay:IsShown() and dc.unlockOverlay:IsShown())
bc.unlockOverlay.__scripts.OnDragStart(bc.unlockOverlay)
check("overlay forwards the drag to the holder", bc.__moving == true)
bc:ClearAllPoints(); bc:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 11, -22)
bc.unlockOverlay.__scripts.OnDragStop(bc.unlockOverlay)
local saved = P.playerBuffs.buffPosition
check("position saved", saved[1] == "TOPLEFT" and saved[2] == "TOPLEFT" and saved[3] == 11 and saved[4] == -22)
bc.__moving = false; __combat = true
bc.unlockOverlay.__scripts.OnDragStart(bc.unlockOverlay)
check("no drag in combat", bc.__moving ~= true)
__combat = false
PB:Lock()
check("locked: mouse off, overlay hidden", not PB.unlocked and bc.__mouse == false and not bc.unlockOverlay:IsShown())
PB:ResetPosition()
check("reset stores the default explicitly", P.playerBuffs.buffPosition[3] == -180 and P.playerBuffs.buffPosition[4] == -5 and P.playerBuffs.debuffPosition[4] == -5 - 96 - 10, P.playerBuffs.debuffPosition[4])
check("reset placed the holders", bc.__points.TOPRIGHT and bc.__points.TOPRIGHT[4] == -180 and dc.__points.TOPRIGHT[5] == -111, dc.__points.TOPRIGHT and dc.__points.TOPRIGHT[5])
noErrors("unlock")

-- ============================================================================ PlayerBuffs off -> Blizzard frames styled
step("== PlayerBuffs off: styled Blizzard frames")
P.playerBuffs.enabled = false
PB:ApplySettings()
check("PlayerBuffs off: containers hidden, AuraContainers disabled", S.PlayerBuffs == false and not PB.active and not bc:IsShown() and not dc:IsShown()
  and __acCreated[1].enabled == false and __acCreated[1].shown == false and __acCreated[2].enabled == false)
check("mode styled", B.mode == "styled")
local mb, md = B.frames.buffMover, B.frames.debuffMover
check("movers built", mb and md and mb.__name == "JugoUI_BuffMover" and mb.__w == 320 and mb.__h == 100 and md.__h == 60 and mb:IsShown())
check("Blizzard frames un-parked and moved into the movers", BuffFrame:GetParent() == mb and DebuffFrame:GetParent() == md and not hidden(BuffFrame))
check("anchored to the movers", BuffFrame.__points.TOPRIGHT[2] == mb and DebuffFrame.__points.TOPRIGHT[2] == md)
check("default mover spots", mb.__points.TOPRIGHT[4] == -205 and mb.__points.TOPRIGHT[5] == -13 and md.__points.TOPRIGHT[5] == -115)
check("Config finds the movers by name", B.buffMover == mb and B.debuffMover == md)

local bb = BuffFrame.auraFrames[1]
check("aura buttons styled", bb.jugoCell and bb.jugoCell.ring:IsShown() and bb.jugoCell.bg and bb.Icon.__tex8[1] == 0.08 and bb.Border.__alpha == 0
  and bb.Duration.__font[2] == 11 and bb.Count.__font[2] == 12, bb.Icon.__tex8 and bb.Icon.__tex8[1])
check("buff border themed, debuff border red", bb.jugoCell.ring.__ct[1] == 1 and DebuffFrame.auraFrames[1].jugoCell.ring.__ct[1] == 0.9)
DebuffFrame.auraFrames[1].debuffType = "Magic"; DebuffFrame.auraFrames[1].Update(DebuffFrame.auraFrames[1])
check("debuff border follows the type", DebuffFrame.auraFrames[1].jugoCell.ring.__ct[3] == 1)

P.buffs.buffScale = 150; P.buffs.buffSize = 40; P.buffs.buffMoverWidth = 400
B:ApplySettings()
check("scale, button size and mover size applied", BuffFrame.__scale == 1.5 and bb.__w == 40 and mb.__w == 400, BuffFrame.__scale)
P.buffs.buffScale = 100; P.buffs.buffSize = 32; P.buffs.buffMoverWidth = 320; B:ApplySettings()

-- Edit Mode re-anchors the frame -> pinned back
BuffFrame:ClearAllPoints(); BuffFrame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -5, -5)
check("Edit Mode re-anchor is pinned back to the mover", BuffFrame.__points.TOPRIGHT[2] == mb)
__combat = true
BuffFrame:ClearAllPoints(); BuffFrame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -5, -5)
check("no re-pin in combat", BuffFrame.__points.TOPRIGHT[2] == UIParent)
__combat = false; fire("PLAYER_REGEN_ENABLED"); B.control.__scripts.OnEvent(B.control, "PLAYER_REGEN_ENABLED")
check("re-pinned after combat", BuffFrame.__points.TOPRIGHT[2] == mb)

step("== Buffs movers")
B:Unlock()
check("movers unlocked", B.unlocked and mb.__mouse == true and mb.overlay:IsShown() and mb.label:IsShown() and mb.resizeHandle:IsShown())
mb.__scripts.OnDragStart(mb); check("mover drags", mb.__moving == true)
mb:ClearAllPoints(); mb:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 7, -9)
mb.__scripts.OnDragStop(mb)
check("mover position saved", P.buffs.positions.buffs[1] == "TOPLEFT" and P.buffs.positions.buffs[3] == 7)
mb:SetSize(450, 130); mb.resizeHandle.__scripts.OnMouseDown(mb.resizeHandle, "LeftButton"); mb.resizeHandle.__scripts.OnMouseUp(mb.resizeHandle, "LeftButton")
check("resize saved", mb.__sizing == true and P.buffs.buffMoverWidth == 450 and P.buffs.buffMoverHeight == 130)
B:Lock()
check("movers locked", not B.unlocked and mb.__mouse == false and not mb.overlay:IsShown() and not mb.resizeHandle:IsShown())
B:ResetPositions()
check("reset positions", next(P.buffs.positions) == nil and mb.__points.TOPRIGHT[4] == -205)
P.buffs.buffMoverWidth = 320; P.buffs.buffMoverHeight = 100; B:ApplySettings()

step("== Buffs clip to bounds")
mb.__l, mb.__r, mb.__t, mb.__b = 0, 320, 100, 0
local inside, outside = BuffFrame.auraFrames[1], BuffFrame.auraFrames[2]
inside.__l, inside.__r, inside.__t, inside.__b = 10, 42, 90, 58
outside.__l, outside.__r, outside.__t, outside.__b = 400, 432, 90, 58
__tickers = {}
P.buffs.clipToBounds = true; B:ApplySettings()
check("clipping hides auras outside the mover", outside.__alpha == 0 and inside.__alpha == 1, outside.__alpha)
check("one ticker while clipping", #__tickers == 1 and not __tickers[1].cancelled)
B:ApplySettings(); check("ticker not duplicated", #__tickers == 1)
P.buffs.clipToBounds = false; B:ApplySettings()
check("clipping off: auras come back, ticker stops", outside.__alpha == 1 and __tickers[1].cancelled == true)

step("== Buffs styling toggle")
P.buffs.styleBlizzard = false; B:ApplySettings()
check("styling off hands the buttons back", bb.Border.__alpha == 1 and bb.Icon.__tex8[1] == 0 and bb.Icon.__tex8[2] == 0 and bb.Duration.__font[2] == 11 and bb.Count.__font[2] == 14 and not bb.jugoCell.ring:IsShown(), bb.Border.__alpha)
check("original icon anchors back", bb.Icon.__points.TOPLEFT[2] == bb and bb.Duration.__points.TOP[2] == bb)
P.buffs.styleBlizzard = true; B:ApplySettings()
check("styling on again", bb.Border.__alpha == 0 and bb.jugoCell.ring:IsShown())

step("== Buffs: PlayerBuffs hides, module off, defaults")
P.playerBuffs.hideBlizzardWhenOff = true; PB:ApplySettings()
check("'no buffs at all': frames parked again, styling undone, movers hidden", B.mode == "hidden" and hidden(BuffFrame) and hidden(DebuffFrame) and not mb:IsShown()
  and bb.Border.__alpha == 1 and BuffFrame:GetScale() == 1)
P.playerBuffs.hideBlizzardWhenOff = false; PB:ApplySettings()
check("back to styled", B.mode == "styled" and BuffFrame:GetParent() == mb and mb:IsShown() and bb.Border.__alpha == 0)
P.buffs.enabled = false; B:ApplySettings()
check("Buffs module off: Blizzard's frames fully back", S.Buffs == false and B.mode == "default" and BuffFrame:GetParent() == UIParent and DebuffFrame:GetParent() == UIParent
  and BuffFrame.__points.TOPRIGHT[2] == UIParent and BuffFrame.__points.TOPRIGHT[4] == -205 and BuffFrame.__points.TOPRIGHT[5] == -13 and DebuffFrame.__points.TOPRIGHT[5] == -110
  and not mb:IsShown() and bb.Border.__alpha == 1, B.mode)
P.playerBuffs.hideBlizzardWhenOff = true; PB:ApplySettings()
check("module off + hide flag: still parked (Evaluate works without the module)", B.mode == "hidden" and hidden(BuffFrame))
P.playerBuffs.hideBlizzardWhenOff = false; PB:ApplySettings()
P.buffs.enabled = true; B:ApplySettings()
check("module on again", S.Buffs == true and B.mode == "styled" and BuffFrame:GetParent() == mb)
P.playerBuffs.enabled = true; PB:ApplySettings()
check("PlayerBuffs back on: hidden, containers shown + enabled", S.PlayerBuffs == true and B.mode == "hidden" and hidden(BuffFrame) and bc:IsShown() and __acCreated[1].enabled and __acCreated[1].shown)
check("no second container pair created", #__acCreated == 2)
noErrors("styled")

step("== Buffs in combat")
P.playerBuffs.enabled = false; __combat = true
PB:ApplySettings()
check("in combat nothing moves, change is pending", B.mode == "hidden" and hidden(BuffFrame) and B.pending == true)
__combat = false; B.control.__scripts.OnEvent(B.control, "PLAYER_REGEN_ENABLED")
check("applied after combat", B.mode == "styled" and BuffFrame:GetParent() == mb and not B.pending)
-- zoning re-asserts
P.playerBuffs.enabled = true; PB:ApplySettings()
BuffFrame:SetParent(UIParent)
B.control.__scripts.OnEvent(B.control, "PLAYER_ENTERING_WORLD"); flush()
check("zoning parks a frame Blizzard re-parented", hidden(BuffFrame))
noErrors("combat")

step("== Unlock all / lock all / reset all")
local uf = {}
J.UnitFrames = { UnlockAuras = function() uf.u = true end, LockAuras = function() uf.l = true end, ResetAuraPositions = function() uf.r = true end }
B:UnlockAll(); check("unlock all: JugoUI buffs + unit frame auras", PB.unlocked and uf.u)
B:LockAll(); check("lock all", not PB.unlocked and uf.l)
B:ResetAll(); check("reset all", uf.r and P.playerBuffs.buffPosition[3] == -180)
J.UnitFrames = nil
B:UnlockUnitFrameAuras(); B:LockUnitFrameAuras(); B:ResetUnitFrameAuraPositions(); B:ApplyUnitFrameAuras()
check("unit frame helpers survive a missing UnitFrames", __out[#__out]:find("not available", 1, true) ~= nil)
SlashCmdList.JUGOBUFFS("unlockall"); SlashCmdList.JUGOBUFFS("lockall"); SlashCmdList.JUGOBUFFS("")
noErrors("all")

-- ============================================================================ fallback renderer
step("== PlayerBuffs fallback renderer")
P.playerBuffs.enabled = false; PB:ApplySettings()
PB.renderer = nil; __acAvail = false
P.playerBuffs.enabled = true
__buffs = {
  { icon = 11, applications = 3, auraInstanceID = 1, duration = 60, expirationTime = 1030 },
  { icon = 12, applications = "SECRET", auraInstanceID = 2, duration = "SECRET", expirationTime = "SECRET" },
}
for i = 3, 14 do __buffs[i] = { icon = 20 + i, applications = 1, auraInstanceID = i } end
__debuffs = { { icon = 31, dispelName = "Magic", applications = 1, auraInstanceID = 50 }, { icon = 32, dispelName = "SECRET", auraInstanceID = 51 } }
PB:ApplySettings()
check("no AuraContainer: icon renderer", PB.renderer == "icons" and PB.active)
check("icons created lazily, one per aura", #PB.buffIcons == 14 and #PB.debuffIcons == 2, #PB.buffIcons)
local i1, i13 = PB.buffIcons[1], PB.buffIcons[13]
check("icon content", i1:IsShown() and i1.texture.__texture == 11 and i1.stacks.__text == 3 and i1.auraIndex == 1)
check("plain cooldown fallback", i1.cooldown.__cd and i1.cooldown.__cd[1] == 970 and i1.cooldown.__cd[2] == 60, i1.cooldown.__cd and i1.cooldown.__cd[1])
check("secret aura data tolerated", PB.buffIcons[2]:IsShown() and PB.buffIcons[2].stacks.__text == "" and PB.buffIcons[2].cooldown.__cd == nil)
check("grows left, wraps after 12", i1.__points.TOPRIGHT[4] == 0 and PB.buffIcons[2].__points.TOPRIGHT[4] == -36 and i13.__points.TOPRIGHT[4] == 0 and i13.__points.TOPRIGHT[5] == -36)
check("debuff border by type", PB.debuffIcons[1].jugoCell.ring.__ct[3] == 1 and PB.debuffIcons[2].jugoCell.ring.__ct[1] == 0.8)
check("unit-filtered UNIT_AURA", PB.auraFrame.__events.UNIT_AURA == true and PB.auraFrame.__unitFilter[1] == "player")
__timers = {}
fireUnit("UNIT_AURA", "player"); fireUnit("UNIT_AURA", "player"); fireUnit("UNIT_AURA", "player")
check("aura bursts are coalesced", #__timers == 1)
__buffs = { __buffs[1] }; flush()
check("refresh hides surplus icons", PB.buffIcons[1]:IsShown() and not PB.buffIcons[2]:IsShown() and not PB.buffIcons[14]:IsShown())
P.playerBuffs.buffGrowth = "RIGHT"; P.playerBuffs.buffSize = 20; PB:ApplySettings()
check("settings re-applied to the pools", PB.buffIcons[1].__w == 20 and PB.buffIcons[1].__points.TOPLEFT ~= nil)
P.playerBuffs.buffGrowth = "LEFT"; P.playerBuffs.buffSize = 32; PB:ApplySettings()
-- tooltip + cancel
local __oldAura = GameTooltip.SetUnitAura
GameTooltip.SetUnitAura = function(s, unit, idx, filter) s.__tipIdx = idx; s.__tipFilter = filter end
PB.buffIcons[1].__scripts.OnEnter(PB.buffIcons[1])
check("tooltip by aura index (SetUnitAura first)", GameTooltip.__tipIdx == 1 and GameTooltip.__tipFilter == "HELPFUL")
GameTooltip.SetUnitAura = function() error("Auras cannot be accessed when secret") end
local __ok = pcall(PB.buffIcons[1].__scripts.OnEnter, PB.buffIcons[1])
check("a restricted aura tooltip does not raise", __ok)
GameTooltip.SetUnitAura = __oldAura
_G.CancelUnitBuff = function(unit, idx) __cancelled = idx end
PB.buffIcons[1].__scripts.OnClick(PB.buffIcons[1], "RightButton"); check("right click cancels", __cancelled == 1)
__combat = true; __cancelled = nil; PB.buffIcons[1].__scripts.OnClick(PB.buffIcons[1], "RightButton"); __combat = false
check("no cancel in combat", __cancelled == nil)
PB:Unlock()
check("icons let the drag through while unlocked", PB.buffIcons[1].__mouse == false and bc.__mouse == true)
PB:Lock(); check("icons clickable again", PB.buffIcons[1].__mouse == true)
P.playerBuffs.enabled = false; PB:ApplySettings()
check("off: icons hidden, event unregistered", not PB.buffIcons[1]:IsShown() and PB.auraFrame.__events.UNIT_AURA == nil and not bc:IsShown())
__timers = {}; fireUnit("UNIT_AURA", "player"); check("silent while off", #__timers == 0)
P.playerBuffs.enabled = true; PB:ApplySettings()
check("on again", PB.buffIcons[1]:IsShown() and bc:IsShown())
noErrors("fallback")

step("== AuraContainer half-built")
P.playerBuffs.enabled = false; PB:ApplySettings()
PB.renderer = nil; PB.buffAC, PB.debuffAC = nil, nil; __acAvail = true; __acFailDebuff = true; __acCreated = {}
P.playerBuffs.enabled = true; PB:ApplySettings()
check("debuff container fails: buff container disabled again, icon renderer", PB.renderer == "icons" and #__acCreated == 1 and __acCreated[1].enabled == false and __acCreated[1].shown == false)
__acFailDebuff = false
noErrors("half-built")

-- ============================================================================ CastBar
step("== CastBar setup")
check("CastBar active, three bars", C.active and count(C.bars) == 3 and C.bars.player.__name == "JugoUI_CastBar_player")
for _, u in ipairs({ "player", "target", "focus" }) do
  check("bar " .. u .. " hidden + mouse off", not C.bars[u]:IsShown() and C.bars[u].__mouse == false)
end
check("Blizzard bars parked, events + scripts untouched", hidden(PlayerCastingBarFrame) and hidden(TargetFrameSpellBar) and hidden(FocusFrameSpellBar) and hidden(PetCastingBarFrame)
  and PlayerCastingBarFrame.__events.UNIT_SPELLCAST_START == true and PlayerCastingBarFrame.__scripts.OnEvent == "blizzard-onevent")
local pb, tb = C.bars.player, C.bars.target
local pw, ph = C:GetSize("player")
check("size from the profile", pb.__w == pw + ph + 6 + 8 and pb.__h == ph + 8 and ph == (P.castbar.playerHeight or J.CastBar.defaults.playerHeight), pb.__w)
check("bar anchored right of the icon", pb.bar.__points.LEFT[2] == pb.iconBg and pb.bar.__points.RIGHT[2] == pb and pb.bar.__h == ph)
check("saved / default positions", tb.__points.CENTER and tb.__points.CENTER[4] == P.castbar.positions.target[3] and pb.__points.BOTTOM and pb.__points.BOTTOM[5] == 200)
check("events are unit-filtered per bar", tb.__events.UNIT_SPELLCAST_START and tb.__unitFilter[1] == "target" and pb.__unitFilter[1] == "player" and C.bars.focus.__unitFilter[1] == "focus")
check("empower events registered", pb.__events.UNIT_SPELLCAST_EMPOWER_START == true)
check("flat style default", pb.bar.__st == (J.Util.IsFlat() and "Interface\\AddOns\\JugoUI\\Textures\\Flat" or pb.bar.__st))
noErrors("CastBar setup")

step("== CastBar player cast")
__time = 1000
__casts.player = { name = "Fireball", texture = 135812, start = 1000 * 1000, finish = 1002 * 1000, locked = false, spell = 133 }
fireUnit("UNIT_SPELLCAST_START", "player")
check("bar shows the cast", pb:IsShown() and pb.mode == "cast" and pb.spellName.__text == "Fireball" and pb.icon.__texture == 135812)
check("duration + timer script", pb.duration == 2 and pb.__scripts.OnUpdate ~= nil and pb.bar.__value == 0)
check("own cast colour, no shield", pb.bar.__sc[1] == 1 and pb.bar.__sc[2] == 0.62 and not pb.shield:IsShown())
check("latency zone for plain casts", pb.latencyZone:IsShown())
__time = 1001; pb.__scripts.OnUpdate(pb, 0.1)
check("progress + remaining text", pb.bar.__value == 0.5 and pb.castTime.__text == "1.0", pb.bar.__value)
__time = 1002.1; pb.__scripts.OnUpdate(pb, 0.1)
check("finished: hidden, timer removed", not pb:IsShown() and pb.mode == nil and pb.__scripts.OnUpdate == nil)
-- delayed: the cast is simply read again
__time = 1000; __casts.player.finish = 1003 * 1000
fireUnit("UNIT_SPELLCAST_START", "player"); __casts.player.finish = 1004 * 1000; fireUnit("UNIT_SPELLCAST_DELAYED", "player")
check("delayed cast re-read", pb.duration == 4)
__casts.player = nil; fireUnit("UNIT_SPELLCAST_STOP", "player")
check("stop hides the bar", not pb:IsShown() and pb.mode == nil)
-- failed event of ANOTHER spell while a cast is running
__casts.player = { name = "Fireball", start = 1000 * 1000, finish = 1002 * 1000 }
fireUnit("UNIT_SPELLCAST_START", "player"); fireUnit("UNIT_SPELLCAST_FAILED", "player")
check("a FAILED of another spell does not hide a running cast", pb:IsShown() and pb.mode == "cast")
__casts.player = nil; fireUnit("UNIT_SPELLCAST_STOP", "player")
noErrors("player cast")

step("== CastBar channel + ticks")
__channels.player = { name = "Mind Flay", start = 1000 * 1000, finish = 1003 * 1000, spell = 15407 }
fireUnit("UNIT_SPELLCAST_CHANNEL_START", "player")
check("channel mode, drains, channel colour", pb.mode == "channel" and pb.bar.__value == 1 and pb.bar.__sc[3] == 1 and pb.bar.__sc[1] == 0.1)
check("5 tick lines for 6 ticks", pb.ticks and #pb.ticks == 5 and pb.ticks[5]:IsShown())
check("no latency zone on channels", not pb.latencyZone:IsShown())
__time = 1001.5; pb.__scripts.OnUpdate(pb, 0.1)
check("channel progress", pb.bar.__value == 0.5 and pb.castTime.__text == "1.5", pb.bar.__value)
__channels.player = nil; fireUnit("UNIT_SPELLCAST_CHANNEL_STOP", "player")
check("ticks hidden after the channel", not pb.ticks[1]:IsShown())
P.castbar.castTicks = false
__channels.player = { name = "Mind Flay", start = 1000 * 1000, finish = 1003 * 1000, spell = 15407 }
__time = 1000; fireUnit("UNIT_SPELLCAST_CHANNEL_START", "player")
check("castTicks off: no ticks", not pb.ticks[1]:IsShown())
P.castbar.castTicks = true
__channels.player = nil; fireUnit("UNIT_SPELLCAST_CHANNEL_STOP", "player")

step("== CastBar empowered")
__channels.player = { name = "Fire Breath", start = 1000 * 1000, finish = 1003 * 1000, spell = 357208, empowered = true, stages = 3 }
fireUnit("UNIT_SPELLCAST_EMPOWER_START", "player")
check("empower fills up like a cast", pb.mode == "empower" and pb.empowered == true and pb.bar.__value == 0)
check("3 stage pips at the real boundaries", pb.empowerStageEnds and #pb.empowerStageEnds == 3 and pb.empowerStageEnds[3] == 1.5 and pb.empowerPips[1]:IsShown() and pb.empowerPips[3]:IsShown())
__time = 1001.2; pb.__scripts.OnUpdate(pb, 0.1)
check("stage 2 reached: colour + label", pb.empowerStage == 2 and pb.bar.__sc[2] == 0.82 and pb.castTime.__text == "II", pb.castTime.__text)
__channels.player = nil; fireUnit("UNIT_SPELLCAST_EMPOWER_STOP", "player")
check("pips hidden", not pb.empowerPips[1]:IsShown() and pb.empowerStage == nil)
__stageMs = { 500, 0, 500 }
__channels.player = { name = "Fire Breath", start = 1000 * 1000, finish = 1003 * 1000, empowered = true, stages = 3 }
__time = 1000; fireUnit("UNIT_SPELLCAST_EMPOWER_START", "player")
check("unreliable stage data: no pips, no crash", pb.empowerStageEnds == nil)
__stageMs = { 500, 500, 500 }
__channels.player = nil; fireUnit("UNIT_SPELLCAST_EMPOWER_STOP", "player")
noErrors("channel + empower")

step("== CastBar enemy casts")
__casts.target = { name = "Shadow Bolt", start = 1000 * 1000, finish = 1002 * 1000, locked = false }
fireUnit("UNIT_SPELLCAST_START", "target")
check("kickable enemy cast: green + pulse", tb:IsShown() and tb.bar.__sc[2] == 0.85 and tb.alertAg.__playing == true and not tb.shield:IsShown())
__casts.target.locked = true; fireUnit("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
check("locked: red + shield, no pulse", tb.bar.__sc[1] == 0.75 and tb.shield:IsShown() and tb.shield.__alpha == 1 and tb.alertAg.__playing == false)
__casts.target.locked = false; fireUnit("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
check("kickable again", tb.bar.__sc[2] == 0.85 and not tb.shield:IsShown())
P.castbar.castGlow = false; fireUnit("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
check("castGlow off: no pulse", tb.alertAg.__playing == false); P.castbar.castGlow = true
-- secret
__casts.target = { name = "SECRET", start = "SECRET", finish = "SECRET", locked = "SECRET" }
fireUnit("UNIT_SPELLCAST_START", "target")
check("secret times: timer-driven fill, no OnUpdate, no text", tb.bar.__timer and tb.bar.__timer[1] == "CAST_DUR" and tb.bar.__timer[3] == 0 and tb.__scripts.OnUpdate == nil and tb.castTime.__text == "" and tb.duration == nil)
check("secret interruptibility drives shield + red tint", tb.shield.__afb == "SECRET" and tb.lockTint.__afb == "SECRET" and tb.alertAg.__playing == false, tb.shield.__afb)
check("secret name shown", tb.spellName.__text == "SECRET")
__casts.target = nil; __channels.target = { name = "Drain", start = "SECRET", finish = "SECRET", locked = false }
fireUnit("UNIT_SPELLCAST_CHANNEL_START", "target")
check("secret channel drains", tb.bar.__timer[1] == "CHAN_DUR" and tb.bar.__timer[3] == 1)
__channels.target = nil; fireUnit("UNIT_SPELLCAST_CHANNEL_STOP", "target")
check("stopped", not tb:IsShown() and tb.lockTint.__alpha == 0)
-- target change
__casts.target = { name = "Frostbolt", start = 1000 * 1000, finish = 1002 * 1000 }
fire("PLAYER_TARGET_CHANGED"); check("new target already casting: bar appears", tb:IsShown() and tb.spellName.__text == "Frostbolt")
__casts.target = nil; fire("PLAYER_TARGET_CHANGED"); check("new target not casting: bar goes", not tb:IsShown())
__casts.focus = { name = "Polymorph", start = 1000 * 1000, finish = 1002 * 1000 }
fire("PLAYER_FOCUS_CHANGED"); check("focus change", C.bars.focus:IsShown())
__casts.focus = nil; fire("PLAYER_FOCUS_CHANGED")
noErrors("enemy casts")

step("== CastBar interrupts")
__casts.target = { name = "Shadow Bolt", start = 1000 * 1000, finish = 1002 * 1000 }
fireUnit("UNIT_SPELLCAST_START", "target")
__timers = {}
fireUnit("UNIT_SPELLCAST_INTERRUPTED", "target")
check("interrupt flash: full red bar + text", tb.flashing and tb.bar.__value == 1 and tb.bar.__sc[1] == 0.85 and tb.spellName.__text == "Unterbrochen" and tb:IsShown() and tb.mode == nil)
__casts.target = nil; fireUnit("UNIT_SPELLCAST_STOP", "target")
check("the STOP after an interrupt does not cut the flash", tb:IsShown() and tb.flashing)
flush()
check("flash ends: hidden", not tb:IsShown() and not tb.flashing)
__casts.target = { name = "Shadow Bolt", start = 1000 * 1000, finish = 1002 * 1000 }
fireUnit("UNIT_SPELLCAST_START", "target"); __timers = {}; fireUnit("UNIT_SPELLCAST_INTERRUPTED", "target")
__casts.target = { name = "Next", start = 1000 * 1000, finish = 1002 * 1000 }; fireUnit("UNIT_SPELLCAST_START", "target")
flush()
check("a new cast during the flash survives the old timer", tb:IsShown() and tb.spellName.__text == "Next" and not tb.flashing)
P.castbar.interruptFlash = false
fireUnit("UNIT_SPELLCAST_INTERRUPTED", "target")
check("interruptFlash off: gone at once", not tb:IsShown()); P.castbar.interruptFlash = true
__casts.target = nil
noErrors("interrupts")

step("== CastBar settings")
P.castbar.playerIcon = false; P.castbar.playerTimer = false; P.castbar.showSpark = false; P.castbar.playerWidth = 300; P.castbar.playerHeight = 30
C:ApplySettings()
check("no icon: bar starts at the frame edge, frame narrower", not pb.iconBg:IsShown() and not pb.iconDivider:IsShown() and pb.bar.__points.LEFT[2] == pb and pb.__w == 308 and pb.__h == 38 and pb.bar.__h == 30, pb.__w)
check("timer + spark hidden", not pb.castTime:IsShown() and not pb.spark:IsShown())
P.castbar.playerIcon = true; P.castbar.playerTimer = true; P.castbar.showSpark = true
C:ApplySettings()
check("icon back: bar anchored to the icon again (no stale points)", pb.iconBg:IsShown() and pb.bar.__points.LEFT[2] == pb.iconBg and pb.__w == 300 + 30 + 6 + 8 and count(pb.bar.__points) == 2, count(pb.bar.__points))
P.castbar.playerWidth, P.castbar.playerHeight = pw, ph; C:ApplySettings()
-- style
P.general.flatStyle = false; C:ApplySettings()
check("themed style: Skin fill, gloss shown", pb.bar.__st ~= "Interface\\AddOns\\JugoUI\\Textures\\Flat" and pb.bar._gloss:IsShown())
P.general.flatStyle = true; C:ApplySettings()
check("flat style: gloss hidden", pb.bar.__st == "Interface\\AddOns\\JugoUI\\Textures\\Flat" and not pb.bar._gloss:IsShown())
noErrors("CastBar settings")

step("== CastBar unlock / lock / reset")
C:Unlock()
check("unlocked: all bars shown, draggable", C.unlocked and pb:IsShown() and tb:IsShown() and C.bars.focus:IsShown() and pb.__mouse == true and pb.unlockOverlay:IsShown() and pb.spellName.__text == "Drag to move")
tb.__scripts.OnDragStart(tb); check("drag starts", tb.__moving == true)
tb:ClearAllPoints(); tb:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -50)
tb.__scripts.OnDragStop(tb)
check("position saved per unit", P.castbar.positions.target[1] == "TOPLEFT" and P.castbar.positions.target[3] == 40 and P.castbar.positions.focus ~= nil)
fireUnit("UNIT_SPELLCAST_STOP", "target"); check("a stop does not hide an unlocked bar", tb:IsShown())
C:Lock()
check("locked: hidden, mouse off", not C.unlocked and not tb:IsShown() and tb.__mouse == false and not tb.unlockOverlay:IsShown())
C:ResetPositions()
check("reset stores + applies the defaults", P.castbar.positions.player[4] == 200 and P.castbar.positions.target[4] == 380 and tb.__points.BOTTOM and tb.__points.BOTTOM[5] == 380 and C.bars.focus.__points.LEFT[4] == 50)
SlashCmdList.JUGOCASTBAR("unlock"); SlashCmdList.JUGOCASTBAR("lock"); SlashCmdList.JUGOCASTBAR("reset"); SlashCmdList.JUGOCASTBAR("")
noErrors("unlock")

step("== CastBar disable / enable")
P.castbar.enabled = false; C:ApplySettings()
check("module off: bars hidden, Blizzard bars back", S.CastBar == false and not C.active and not pb:IsShown() and PlayerCastingBarFrame:GetParent() == UIParent and TargetFrameSpellBar:GetParent() == UIParent
  and FocusFrameSpellBar:GetParent() == UIParent and PetCastingBarFrame:GetParent() == UIParent)
check("Blizzard bar still has its events + scripts", PlayerCastingBarFrame.__events.UNIT_SPELLCAST_START == true and PlayerCastingBarFrame.__scripts.OnEvent == "blizzard-onevent")
check("our events are gone", pb.__events.UNIT_SPELLCAST_START == nil and tb.__events.UNIT_SPELLCAST_STOP == nil)
__casts.player = { name = "Fireball", start = 1000 * 1000, finish = 1005 * 1000 }
fireUnit("UNIT_SPELLCAST_START", "player"); fire("PLAYER_TARGET_CHANGED")
check("silent while off", not pb:IsShown())
P.castbar.enabled = true; C:ApplySettings()
check("re-enabled in the middle of a cast: picked up", S.CastBar == true and pb:IsShown() and pb.mode == "cast" and hidden(PlayerCastingBarFrame))
__casts.player = nil; fireUnit("UNIT_SPELLCAST_STOP", "player")
PlayerCastingBarFrame:SetParent(UIParent); fire("PLAYER_ENTERING_WORLD")
check("zoning parks a re-parented Blizzard bar again", hidden(PlayerCastingBarFrame))
-- protected frame in combat
P.castbar.enabled = false; C:ApplySettings()
TargetFrameSpellBar.__protected = true; __combat = true
P.castbar.enabled = true; C:ApplySettings()
check("protected Blizzard bar in combat: others parked, retry pending", hidden(PlayerCastingBarFrame) and not hidden(TargetFrameSpellBar) and C.blizzardPending == true)
__combat = false; Core:OnCombatEnd()
check("parked after combat", hidden(TargetFrameSpellBar) and not C.blizzardPending)
TargetFrameSpellBar.__protected = false
noErrors("CastBar disable")

-- ============================================================================ integration
step("== integration")
__out = {}; Core:SlashCommand("status")
local status = table.concat(__out, "\n")
for _, n in ipairs({ "Buffs", "PlayerBuffs", "CastBar" }) do check("status lists " .. n, status:find(n, 1, true) ~= nil) end
P.castbar.enabled = false; P.playerBuffs.enabled = false; P.buffs.enabled = false
J.Database:OnProfileChanged()
check("profile change disables all three", S.CastBar == false and S.PlayerBuffs == false and S.Buffs == false)
check("profile change: Blizzard buffs back (module off, PlayerBuffs off)", B.mode == "default" and BuffFrame:GetParent() == UIParent)
P.castbar.enabled = true; P.playerBuffs.enabled = true; P.buffs.enabled = true
J.Database:OnProfileChanged(); flush()
check("profile change re-enables all three", S.CastBar and S.PlayerBuffs and S.Buffs and B.mode == "hidden")
Core:OnCombatStart(); Core:OnCombatEnd()
check("old self-bootstrap is gone", C.Initialize == nil and PB.Initialize == nil and B.Initialize == nil)
noErrors("integration")

io.stdout:write(string.format("[buffs+cast] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[buffs+cast]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_buffs_cast_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_buffs_cast_run.py", "exec"))
