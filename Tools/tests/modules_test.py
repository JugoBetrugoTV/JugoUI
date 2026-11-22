"""Behavioural tests for the rewritten small modules (Lua 5.1 via lupa)."""
import os, sys
from lupa.lua51 import LuaRuntime

ADDON = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))   # the addon folder
lua = LuaRuntime(unpack_returned_tuples=True)

lua.execute(r"""
debug.sethook(function() error("INSTRUCTION LIMIT " .. debug.traceback()) end, "", 3000000)
-- ===================================================================== WoW stubs
local noop = function() end
do  -- WoW's xpcall forwards extra arguments; stock Lua 5.1 does not
  local raw = xpcall
  _G.xpcall = function(f, handler, ...)
    local args, n = { ... }, select("#", ...)
    return raw(function() return f(unpack(args, 1, n)) end, handler)
  end
end
__frames, __errors, __out, __timers, __cvars, __fades, __hooks = {}, {}, {}, {}, {}, {}, {}
__time, __combat, __shift, __ctrl = 1000, false, false, false

local FrameMT = {}
FrameMT.__index = function(t, k)
  local v = rawget(FrameMT, k)
  if v ~= nil then return v end
  if type(k) == "string" and k:match("^%u") then return noop end   -- unknown method: harmless no-op
  return nil                                                      -- unknown field: nil, like a real frame
end

local function newObj(kind)
  local o = setmetatable({ __kind = kind, __events = {}, __scripts = {}, __shown = true,
                           __alpha = 1, __scale = 1, __w = 100, __h = 20, __points = {}, __children = {} }, FrameMT)
  return o
end
function FrameMT.RegisterEvent(s, e) s.__events[e] = true end
function FrameMT.UnregisterEvent(s, e) s.__events[e] = nil end
function FrameMT.UnregisterAllEvents(s) s.__events = {} end
function FrameMT.SetScript(s, n, f) s.__scripts[n] = f end
function FrameMT.GetScript(s, n) return s.__scripts[n] end
function FrameMT.HookScript(s, n, f) end
function FrameMT.Show(s) s.__shown = true end
function FrameMT.Hide(s) s.__shown = false end
function FrameMT.SetShown(s, v) s.__shown = v and true or false end
function FrameMT.IsShown(s) return s.__shown end
function FrameMT.IsVisible(s) return s.__shown end
function FrameMT.SetAlpha(s, a) s.__alpha = a end
function FrameMT.GetAlpha(s) return s.__alpha end
function FrameMT.SetScale(s, a) s.__scale = a end
function FrameMT.GetScale(s) return s.__scale end
function FrameMT.GetEffectiveScale(s) return 1 end
function FrameMT.SetSize(s, w, h) s.__w, s.__h = w, h end
function FrameMT.SetWidth(s, w) s.__w = w end
function FrameMT.SetHeight(s, h) s.__h = h end
function FrameMT.GetWidth(s) return s.__w end
function FrameMT.GetHeight(s) return s.__h end
function FrameMT.SetPoint(s, p, rel, rp, x, y) s.__points[p] = { p, rel, rp, x, y } ; s.__lastPoint = { p, rel, rp, x, y } end
function FrameMT.ClearAllPoints(s) s.__points = {} end
function FrameMT.GetPoint(s) local p = s.__lastPoint or { "CENTER", nil, "CENTER", 0, 0 }; return p[1], p[2], p[3] or p[1], p[4] or 0, p[5] or 0 end
function FrameMT.GetFrameLevel(s) return 1 end
function FrameMT.GetStringWidth(s) return 40 end
function FrameMT.SetText(s, t) s.__text = t end
function FrameMT.GetText(s) return s.__text end
function FrameMT.SetTexture(s, t) s.__texture = t end
function FrameMT.SetValue(s, v) s.__value = v end
function FrameMT.GetValue(s) return s.__value or 0 end
function FrameMT.SetMinMaxValues(s, a, b) s.__min, s.__max = a, b end
function FrameMT.IsMouseOver(s) return s.__mouseOver or false end
function FrameMT.GetChildren(s) return end
function FrameMT.GetRegions(s) return end
function FrameMT.CreateTexture(s) return newObj("Texture") end
function FrameMT.CreateFontString(s) return newObj("FontString") end
function FrameMT.CreateAnimationGroup(s) return newObj("AnimGroup") end
function FrameMT.CreateAnimation(s) return newObj("Animation") end
function FrameMT.IsMouseEnabled(s) return s.__mouse end
function FrameMT.EnableMouse(s, v) s.__mouse = v end
function FrameMT.SetFont() end
function FrameMT.StartMoving(s) s.__moving = true end
function FrameMT.StopMovingOrSizing(s) s.__moving = false end
function FrameMT.Play(s) s.__playing = true end
function FrameMT.Stop(s) s.__playing = false end
function FrameMT.StatusBarTexture() end

_G.CreateFrame = function(kind, name, parent)
  local f = newObj(kind or "Frame")
  f.__name = name
  if name then _G[name] = f end
  table.insert(__frames, f)
  return f
end
_G.UIParent = newObj("Frame")
_G.GameTooltip = newObj("Tooltip")
_G.GameTooltip.AddLine = noop; _G.GameTooltip.AddDoubleLine = noop
_G.GetTime = function() return __time end
_G.InCombatLockdown = function() return __combat end
_G.IsShiftKeyDown = function() return __shift end
_G.IsControlKeyDown = function() return __ctrl end
_G.UIFrameFadeIn = function(f, d, a, b) table.insert(__fades, { "in", f, b }); f:SetAlpha(b) end
_G.UIFrameFadeOut = function(f, d, a, b) table.insert(__fades, { "out", f, b }); f:SetAlpha(b) end
_G.SetCVar = function(k, v) __cvars[k] = v; __cvarlog = (__cvarlog or {}); table.insert(__cvarlog, k .. "=" .. v) end
_G.hooksecurefunc = function(t, name, fn)
  local orig = t[name]
  t[name] = function(...) local r = orig and orig(...); fn(...); return r end
  table.insert(__hooks, name)
end
_G.C_Timer = {
  After = function(d, fn) table.insert(__timers, fn) end,
  NewTicker = function(d, fn) local t = { fn = fn, cancelled = false }; function t:Cancel() self.cancelled = true end; __tickers = __tickers or {}; table.insert(__tickers, t); return t end,
}
_G.C_EventUtils = { IsEventValid = function(e) return not (__invalid and __invalid[e]) end }
_G.GetCursorPosition = function() return 500, 400 end
_G.UnitName = function() return "Tester" end
_G.UnitFullName = function() return "Tester", "Realm" end
-- an existing profile: the suites test the modules against the plain defaults, not the starting-profile seed
JugoUIDB = { profileKeys = { ["Tester - Realm"] = "Tester - Realm" }, profiles = { ["Tester - Realm"] = { _schema = 2 } } }
_G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
_G.UnitRace = function() return "Human", "Human" end
_G.UnitFactionGroup = function() return "Alliance" end
_G.UnitSex = function() return 2 end
_G.UnitLevel = function() return __level or 70 end
_G.GetZoneText = function() return "Stormwind" end
_G.GetLocale = function() return __testLocale or "deDE" end
_G.RAID_CLASS_COLORS = { WARRIOR = { r = .78, g = .61, b = .43 } }
_G.GetBuildInfo = function() return "12.1.0", "1", "x", 120100 end
_G.geterrorhandler = function() return function(e) table.insert(__errors, e) end end
_G.seterrorhandler = noop
_G.IsInInstance = function() return false end
_G.SlashCmdList = {}
_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
_G.date = os.date
string.trim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.format = string.format
_G.strmatch, _G.strfind, _G.strsub, _G.strlen = string.match, string.find, string.sub, string.len
_G.strlower, _G.strupper, _G.strrep, _G.gsub, _G.gmatch = string.lower, string.upper, string.rep, string.gsub, string.gmatch
_G.tinsert, _G.tconcat, _G.tremove, _G.sort = table.insert, table.concat, table.remove, table.sort
_G.max, _G.min, _G.floor, _G.ceil, _G.abs = math.max, math.min, math.floor, math.ceil, math.abs
_G.issecretvalue = function(v) return v == "SECRET" end
_G.print = function(...) table.insert(__out, table.concat({...}, " ", 1, select("#", ...))) end
_G.C_AddOns = { GetAddOnMetadata = function() end, IsAddOnLoaded = function() return false end }
_G.EditModeManagerFrame = nil
_G.UnitIsAFK = function() return __afk end
-- DataBar API
_G.GetMoney = function() return 123456789 end
_G.BreakUpLargeNumbers = function(n) return tostring(n) end
_G.GetInventoryItemDurability = function(slot) if slot <= 3 then return 40, 100 end end
_G.GetInventoryItemLink = function() return "[Item]" end
_G.GetFramerate = function() return 143.4 end
_G.GetNetStats = function() return 0, 0, 35, 60 end
_G.NUM_BAG_SLOTS = 4
_G.C_Container = { GetContainerNumFreeSlots = function() return 5 end, GetContainerNumSlots = function() return 20 end }
_G.C_FriendList = { GetNumOnlineFriends = function() return 3 end }
_G.BNGetNumFriends = function() return 5, 2 end
_G.IsInGuild = function() return true end
_G.GetNumGuildMembers = function() return 100, 12 end
_G.GetGameTime = function() return 13, 7 end
_G.C_DateAndTime = { GetCurrentCalendarTime = function() return { monthDay = 8, month = 11, year = 2026 } end }
_G.C_Map = { GetBestMapForUnit = function() return 84 end, GetPlayerMapPosition = function() return { x = 0.5, y = 0.25 } end }
_G.ToggleCharacter = noop; _G.ToggleAllBags = noop; _G.ToggleFriendsFrame = noop
-- XPBar API
_G.GetMaxLevelForPlayerExpansion = function() return 80 end
_G.UnitXP = function() return 2500 end
_G.UnitXPMax = function() return 10000 end
_G.GetXPExhaustion = function() return 1200 end
_G.C_Reputation = { GetWatchedFactionData = function() return __faction end }
-- LoC API
_G.C_LossOfControl = {
  GetActiveLossOfControlDataCount = function() return __loc and 1 or 0 end,
  GetActiveLossOfControlData = function() return __loc end,
}
""")

def load(path, ns):
    src = open(os.path.join(ADDON, path), "rb").read().decode("utf-8", "replace")
    runner = lua.eval("function(src, name, ns) local f, e = loadstring(src, name); if not f then error(e) end; f('JugoUI', ns) end")
    print("loading", path, flush=True)
    runner(src, "@" + path, ns)

ns = lua.table()
for f in ["Libs/LibStub/LibStub.lua", "Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua",
          "Libs/AceAddon-3.0/AceAddon-3.0.lua", "Libs/AceEvent-3.0/AceEvent-3.0.lua",
          "Libs/AceConsole-3.0/AceConsole-3.0.lua", "Libs/AceHook-3.0/AceHook-3.0.lua",
          "Libs/AceDB-3.0/AceDB-3.0.lua",
          "Locales/Core.lua", "Locales/enUS.lua", "Locales/deDE.lua",
          "Core/Constants.lua", "Core/Defaults.lua", "Core/Compat.lua", "Core/Utilities.lua",
          "Core/DefaultProfile.lua", "Core/Database.lua", "Core/Visibility.lua", "Core/SpecProfiles.lua", "Core/StylePresets.lua", "Core/Core.lua"]:
    load(f, ns)
lua.globals()["JugoUI"] = ns

MODULES = ["Cooldowns/Cooldowns", "CursorMarker/CursorMarker", "CombatFade/CombatFade",
           "LossOfControl/LossOfControl", "Objectives/Objectives", "AFKMode/AFKMode",
           "DataBar/DataBar", "XPBar/XPBar"]
# a tracker + bars that exist before login
lua.execute(r"""
_G.ObjectiveTrackerFrame = CreateFrame("Frame", "ObjectiveTrackerFrame")
ObjectiveTrackerFrame.Header = CreateFrame("Frame"); ObjectiveTrackerFrame.Header.Text = CreateFrame("Frame")
ObjectiveTrackerFrame.modules = {}
_G.MainMenuBar = CreateFrame("Frame", "MainMenuBar")
_G.MicroMenuContainer = CreateFrame("Frame", "MicroMenuContainer")
_G.BagsBar = CreateFrame("Frame", "BagsBar")
_G.LossOfControlFrame = CreateFrame("Frame", "LossOfControlFrame")
_G.UIErrorsFrame = { __events = { UI_ERROR_MESSAGE = true }, AddMessage = function(self, m) __lastMsg = m end,
  RegisterEvent = function(self, e) self.__events[e] = true end, UnregisterEvent = function(self, e) self.__events[e] = nil end }
_G.PlayerFrame = nil
""")
for m in MODULES:
    load("Modules/%s.lua" % m, ns)

print("running tests", flush=True)
lua.execute(r"""
__testLocale = "enUS"   -- these suites check English-authored texts
local J = JugoUI
local fails, passes = 0, 0
local function step(n) io.stdout:write(n, string.char(10)); io.stdout:flush() end
local function check(name, cond, extra)
  if cond then passes = passes + 1 else fails = fails + 1; io.stdout:write("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or ""), string.char(10)); io.stdout:flush() end
end
local function flush()                       -- run queued C_Timer.After callbacks
  local q = __timers; __timers = {}
  for _, fn in ipairs(q) do fn() end
end
local function fire(event, ...)               -- deliver a game event to every frame registered for it
  for _, f in ipairs(__frames) do
    if f.__events[event] and f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, ...) end
  end
end
local function onupdate(frame, dt) frame.__scripts.OnUpdate(frame, dt or 0.5) end
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]) ; __errors = {} end

local Core = J.Core
step("init")
Core:OnInitialize()
step("enable")
Core:OnEnable()
step("enabled")
noErrors("startup")

local S = Core.moduleStatus
for _, n in ipairs({ "Cooldowns", "CursorMarker", "LossOfControl", "Objectives", "AFKMode", "DataBar", "XPBar" }) do
  check("enabled at login: " .. n, S[n] == true, S[n])
end
check("CombatFade opt-in stays off", S.CombatFade == false)
for _, line in ipairs({ unpack(__out) }) do check("no 'Disabled:' notice for opt-in module", not line:find("CombatFade"), line) end
check("modules got db", J.Cooldowns.db == J.db)

step("== Cooldowns")
check("Cooldowns CVar on", __cvars.countdownForCooldowns == "1", __cvars.countdownForCooldowns)
J.db.profile.cooldowns = { enabled = false }
J.Cooldowns:ApplySettings()
check("Cooldowns disabled via config", S.Cooldowns == false and __cvars.countdownForCooldowns == "0")
J.db.profile.cooldowns.enabled = true
J.Cooldowns:ApplySettings()
check("Cooldowns re-enabled", S.Cooldowns == true and __cvars.countdownForCooldowns == "1")
__cvars.countdownForCooldowns = "0"; fire("PLAYER_ENTERING_WORLD")
check("Cooldowns re-asserts on zoning", __cvars.countdownForCooldowns == "1")
noErrors("Cooldowns")

step("== CursorMarker")
local CM = J.CursorMarker
check("CursorMarker frame shown", CM.frame and CM.frame:IsShown())
onupdate(CM.frame)
check("CursorMarker follows cursor", CM.frame.__points.CENTER and CM.frame.__points.CENTER[4] == 500)
J.db.profile.cursormarker = { combatOnly = true }
CM:ApplySettings()
check("CursorMarker combatOnly hides out of combat", not CM.frame:IsShown())
__combat = true; fire("PLAYER_REGEN_DISABLED")
check("CursorMarker shows in combat", CM.frame:IsShown())
fire("GLOBAL_MOUSE_DOWN")
check("CursorMarker ping created", CM.frame.ping ~= nil)
__combat = false; fire("PLAYER_REGEN_ENABLED")
check("CursorMarker hides after combat", not CM.frame:IsShown())
J.db.profile.cursormarker = { enabled = false }
CM:ApplySettings()
check("CursorMarker disabled", S.CursorMarker == false and not CM.frame:IsShown())
__combat = true; fire("PLAYER_REGEN_DISABLED"); __combat = false
check("CursorMarker silent while disabled", not CM.frame:IsShown())
J.db.profile.cursormarker = { enabled = true, size = 64 }
CM:ApplySettings()
check("CursorMarker back + size applied", S.CursorMarker == true and CM.frame:GetWidth() == 64 and CM.frame:IsShown())
-- unknown event on this client must not break enabling
__invalid = { GLOBAL_MOUSE_DOWN = true }
J.db.profile.cursormarker.enabled = false; CM:ApplySettings(); J.db.profile.cursormarker.enabled = true; CM:ApplySettings()
check("CursorMarker survives unknown event", S.CursorMarker == true)
__invalid = nil
noErrors("CursorMarker")

step("== CombatFade")
local CF = J.CombatFade
J.db.profile.combatfade = { enabled = true, fadedAlpha = 0.1 }
CF:ApplySettings()
check("CombatFade enabled via config", S.CombatFade == true)
check("CombatFade fades out of combat", MainMenuBar:GetAlpha() == 0.1 and BagsBar:GetAlpha() == 0.1 and MicroMenuContainer:GetAlpha() == 0.1,
  MainMenuBar:GetAlpha())
check("CombatFade poller running", CF.poller and CF.poller:IsShown())
__combat = true; fire("PLAYER_REGEN_DISABLED")
check("CombatFade restores in combat", MainMenuBar:GetAlpha() == 1)
check("CombatFade poller stops in combat", not CF.poller:IsShown())
__combat = false; fire("PLAYER_REGEN_ENABLED")
check("CombatFade fades again", MainMenuBar:GetAlpha() == 0.1)
MainMenuBar.__mouseOver = true; onupdate(CF.poller, 0.5)
check("CombatFade mouseover reveals", MainMenuBar:GetAlpha() == 1)
MainMenuBar.__mouseOver = false; onupdate(CF.poller, 0.5)
check("CombatFade hides after mouseover", MainMenuBar:GetAlpha() == 0.1)
-- error filter
J.db.profile.combatfade.hideErrors = true
_G.ERR_OUT_OF_RANGE = "Out of range."
CF:ApplySettings()
-- the filter works on the UI_ERROR_MESSAGE event; AddMessage itself is never replaced
local errListener = CF.errListener
check("CombatFade moves the event to its own listener", errListener and errListener.__events.UI_ERROR_MESSAGE and not UIErrorsFrame.__events.UI_ERROR_MESSAGE)
errListener.__scripts.OnEvent(errListener, "UI_ERROR_MESSAGE", 0, "Out of range.")
check("CombatFade swallows range error", __lastMsg == nil)
errListener.__scripts.OnEvent(errListener, "UI_ERROR_MESSAGE", 0, "Inventory full")
check("CombatFade lets other errors through (by calling AddMessage)", __lastMsg == "Inventory full")
J.db.profile.combatfade.hideErrors = false
CF:ApplyErrorFilter()
check("CombatFade error filter respects setting: the frame has its event back", UIErrorsFrame.__events.UI_ERROR_MESSAGE and not errListener.__events.UI_ERROR_MESSAGE)
J.db.profile.combatfade.enabled = false
CF:ApplySettings()
check("CombatFade disable restores bars", S.CombatFade == false and MainMenuBar:GetAlpha() == 1 and not CF.poller:IsShown())
noErrors("CombatFade")

step("== LossOfControl")
local LoC = J.LossOfControl
check("LoC hid Blizzard alert", not LossOfControlFrame:IsShown())
check("LoC idle: hidden", not (LoC.frame and LoC.frame:IsShown()))
__loc = { iconTexture = 12345, displayText = "Stunned", startTime = 1000, duration = 4 }
fire("LOSS_OF_CONTROL_ADDED")
check("LoC shows on CC", LoC.frame:IsShown() and LoC.frame.icon.__texture == 12345 and LoC.frame.nameText.__text == "Stunned")
__time = 1001.5; onupdate(LoC.frame, 0.2)
check("LoC countdown", LoC.frame.cdText.__text == "2.5", LoC.frame.cdText.__text)
__loc = { iconTexture = 1, displayText = "Fear", startTime = "SECRET", duration = "SECRET", timeRemaining = "SECRET" }
fire("LOSS_OF_CONTROL_UPDATE")
check("LoC tolerates secret values", LoC.frame:IsShown() and LoC.expiry == nil)
__loc = nil; fire("LOSS_OF_CONTROL_UPDATE")
check("LoC hides when CC ends", not LoC.frame:IsShown())
LoC:Unlock()
check("LoC unlock placeholder", LoC.frame:IsShown() and LoC.unlocked)
fire("LOSS_OF_CONTROL_UPDATE")
check("LoC unlocked ignores events", LoC.frame:IsShown())
LoC.frame.__scripts.OnDragStart(LoC.frame); check("LoC drag when unlocked", LoC.frame.__moving)
LoC.frame.__scripts.OnDragStop(LoC.frame)
check("LoC position saved", type(J.db.profile.lossofcontrol.position) == "table")
LoC:Lock()
check("LoC locked -> idle hidden", not LoC.frame:IsShown())
J.db.profile.lossofcontrol.enabled = false
__loc = { iconTexture = 1, displayText = "x", startTime = 1000, duration = 4 }
LoC:Update()
check("LoC disabled via config", S.LossOfControl == false and not LoC.frame:IsShown())
fire("LOSS_OF_CONTROL_ADDED")
check("LoC silent when disabled", not LoC.frame:IsShown())
J.db.profile.lossofcontrol.enabled = true; LoC:Update()
check("LoC re-enabled shows active CC", S.LossOfControl == true and LoC.frame:IsShown())
__loc = nil
noErrors("LossOfControl")

step("== Objectives")
local Obj = J.Objectives
check("Objectives anchor created + tracker pinned", Obj.anchor ~= nil and ObjectiveTrackerFrame.__points.TOPRIGHT ~= nil and ObjectiveTrackerFrame.__points.TOPRIGHT[2] == Obj.anchor)
-- height limit: a second anchor point keeps a long list on screen
Obj.anchor.GetRight = function() return 1800 end; Obj.anchor.GetTop = function() return 800 end
Obj.pin()
local br = ObjectiveTrackerFrame.__points.BOTTOMRIGHT
check("Objectives limits the height: bottom right point 200 px above the lower edge, right edge of the anchor", br and br[2] == UIParent and br[3] == "BOTTOMLEFT" and br[4] == 1800 and br[5] == 200, br and br[5])
check("Objectives keeps the top right point on its anchor", ObjectiveTrackerFrame.__points.TOPRIGHT[2] == Obj.anchor)
J.db.profile.objectives = { bottomMargin = 0 }; Obj.pin()
check("Objectives margin 0 = Blizzard height (no bottom point)", ObjectiveTrackerFrame.__points.BOTTOMRIGHT == nil)
J.db.profile.objectives = { bottomMargin = 780 }; Obj.pin()
check("Objectives never squeezes the list below 120 px", ObjectiveTrackerFrame.__points.BOTTOMRIGHT[5] == 680, ObjectiveTrackerFrame.__points.BOTTOMRIGHT and ObjectiveTrackerFrame.__points.BOTTOMRIGHT[5])
J.db.profile.objectives = nil; Obj.anchor.GetRight = nil; Obj.anchor.GetTop = nil
flush()
fire("QUEST_LOG_UPDATE"); fire("QUEST_LOG_UPDATE"); fire("ZONE_CHANGED_NEW_AREA")
check("Objectives coalesces style passes (1 per module: Objectives + XPBar)", #__timers == 2, #__timers)
flush()
J.db.profile.objectives = { combatFade = true }
Obj:ApplySettings()
__combat = true; fire("PLAYER_REGEN_DISABLED")
check("Objectives combat fade", ObjectiveTrackerFrame:GetAlpha() == 0.15)
__combat = false; fire("PLAYER_REGEN_ENABLED")
check("Objectives fade ends", ObjectiveTrackerFrame:GetAlpha() == 1)
-- Blizzard re-anchors -> pulled back (once)
ObjectiveTrackerFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
check("Objectives re-pins after Blizzard moves it", ObjectiveTrackerFrame.__points.TOPRIGHT and ObjectiveTrackerFrame.__points.TOPRIGHT[2] == Obj.anchor)
Obj:Unlock(); check("Objectives unlock", Obj.anchor.__mouse == true)
Obj.anchor.__scripts.OnDragStop(Obj.anchor)
check("Objectives position saved", type(J.db.profile.objectives.position) == "table")
Obj:Lock(); check("Objectives lock", Obj.anchor.__mouse == false)
J.db.profile.objectives.enabled = false; Obj:ApplySettings()
check("Objectives disabled, tracker NOT hidden", S.Objectives == false and ObjectiveTrackerFrame:IsShown() and ObjectiveTrackerFrame:GetAlpha() == 1)
__combat = true; fire("PLAYER_REGEN_DISABLED"); __combat = false
check("Objectives silent when disabled", ObjectiveTrackerFrame:GetAlpha() == 1)
J.db.profile.objectives.enabled = true; Obj:ApplySettings()
check("Objectives re-enabled", S.Objectives == true and Obj.active)
noErrors("Objectives")

-- tracker created late: module polls for it
do
  local saved = _G.ObjectiveTrackerFrame
  Core:DisableModule("Objectives"); Obj.active = false; Obj.anchor = nil
  _G.ObjectiveTrackerFrame = nil
  Core:EnableModule("Objectives")
  check("Objectives waits for missing tracker", not Obj.active)
  flush(); check("Objectives still waiting", not Obj.active)
  _G.ObjectiveTrackerFrame = saved
  flush()
  check("Objectives starts once tracker exists", Obj.active and Obj.anchor ~= nil)
end
noErrors("Objectives late tracker")

step("== AFKMode")
local AFK = J.AFKMode
__afk = true; fire("PLAYER_FLAGS_CHANGED", "player")
check("AFK screen shown", AFK.screen and AFK.screen:IsShown() and AFK.active)
check("AFK name filled", AFK.screen.nameText.__text == "Tester")
onupdate(AFK.screen, 1.2)
check("AFK clock filled", AFK.screen.clock.__text ~= nil)
__afk = false; fire("PLAYER_FLAGS_CHANGED", "party1")
check("AFK ignores other units", AFK.active == true)
fire("PLAYER_FLAGS_CHANGED", "player"); flush()
check("AFK hides when back", not AFK.active and not AFK.screen:IsShown())
__afk = "SECRET"; fire("PLAYER_FLAGS_CHANGED", "player")
check("AFK treats secret boolean as not AFK", not AFK.active)
__afk = true; __combat = true; fire("PLAYER_FLAGS_CHANGED", "player")
check("AFK never shows in combat", not AFK.active)
__combat = false; fire("PLAYER_FLAGS_CHANGED", "player"); check("AFK shows after combat", AFK.active)
__combat = true; fire("PLAYER_REGEN_DISABLED"); check("AFK hides when combat starts", not AFK.active)
__combat = false
fire("PLAYER_FLAGS_CHANGED", "player")
J.db.profile.afkmode = { enabled = false }; AFK:ApplySettings(); flush()
check("AFK disabled hides screen", S.AFKMode == false and not AFK.active)
fire("PLAYER_FLAGS_CHANGED", "player"); check("AFK silent when disabled", not AFK.active)
J.db.profile.afkmode.enabled = true; __afk = false; AFK:ApplySettings()
check("AFK re-enabled", S.AFKMode == true)
noErrors("AFKMode")

step("== DataBar")
local DB = J.DataBar
check("DataBar bar built", DB.bar and DB.bar:IsShown())
check("DataBar has all 9 segments", #DB.bar.order == 9, #DB.bar.order)
local live = 0; for _, t in ipairs(__tickers or {}) do if not t.cancelled then live = live + 1 end end
check("DataBar ticker running", DB.ticker and not DB.ticker.cancelled and live >= 1)
DB:UpdateAll()
check("DataBar gold text", DB.bar.segments.gold.txt.__text:find("12345"), DB.bar.segments.gold.txt.__text)
check("DataBar durability text", DB.bar.segments.durability.txt.__text:find("40%%"), DB.bar.segments.durability.txt.__text)
check("DataBar layout sized bar", DB.bar:GetWidth() > 120)
fire("BAG_UPDATE"); fire("BAG_UPDATE"); fire("PLAYER_MONEY")
check("DataBar coalesces event bursts", #__timers == 1, #__timers); flush()
J.db.profile.databar = { showGold = false, showCoords = false, height = 30 }
DB:ApplySettings()
check("DataBar segment toggles", DB.bar.segments.gold == nil and DB.bar.segments.coords == nil and #DB.bar.order == 7, #DB.bar.order)
check("DataBar height applied", DB.bar:GetHeight() == 30)
DB.bar.segments.time.__scripts.OnEnter(DB.bar.segments.time); DB.bar.segments.time.__scripts.OnLeave(DB.bar.segments.time)
__shift = true; DB.bar.__scripts.OnDragStart(DB.bar); check("DataBar shift-drag", DB.bar.__moving); __shift = false
DB.bar.__scripts.OnDragStop(DB.bar)
check("DataBar position saved", type(J.db.profile.databar.position) == "table")
local t = DB.ticker
J.db.profile.databar.enabled = false; DB:ApplySettings()
check("DataBar disabled stops ticker + hides", t.cancelled and not DB.bar:IsShown() and S.DataBar == false)
J.db.profile.databar.enabled = true; DB:ApplySettings()
check("DataBar re-enabled new ticker", S.DataBar == true and DB.ticker ~= t and DB.bar:IsShown())
noErrors("DataBar")

step("== XPBar")
local XP = J.XPBar
check("XPBar built", XP.mainFrame and XP.mainFrame:IsShown())
check("XPBar xp text", XP.xpBar.text.__text:find("XP: 2.5K / 10.0K"), XP.xpBar.text.__text)
check("XPBar rested bar", XP.restedBar:IsShown() and XP.restedBar.__value == 3700)
check("XPBar no faction text", XP.repBar.text.__text == "No faction watched")
check("XPBar both rows height", XP.mainFrame:GetHeight() == 2 + 8 + 8 + 1, XP.mainFrame:GetHeight())
__faction = { name = "Stormwind", reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 4500, factionID = 72 }
fire("UPDATE_FACTION"); flush()
check("XPBar faction text", XP.repBar.text.__text:find("Stormwind %- Friendly"), XP.repBar.text.__text)
check("XPBar faction values", XP.repBar.__max == 6000 and XP.repBar.__value == 1500)
C_MajorFactions = { GetMajorFactionData = function() return { renownLevel = 12, renownReputationEarned = 100, renownLevelThreshold = 2500 } end }
fire("UPDATE_FACTION"); flush()
check("XPBar renown text", XP.repBar.text.__text:find("Renown 12"), XP.repBar.text.__text)
C_MajorFactions = nil
XP:ShowTooltip()
XP.mainFrame.__scripts.OnEnter(XP.mainFrame); XP.mainFrame.__scripts.OnLeave(XP.mainFrame)
__shift = true; XP.mainFrame.__scripts.OnMouseWheel(XP.mainFrame, 1)
check("XPBar shift+wheel scales", math.abs(XP.mainFrame:GetScale() - 1.1) < 1e-9 and math.abs(J.db.profile.xpbar.scale - 1.1) < 1e-9)
__shift = false; __ctrl = true; XP.mainFrame.__scripts.OnMouseWheel(XP.mainFrame, -1)
check("XPBar ctrl+wheel resizes", XP.mainFrame:GetWidth() == 550 and J.db.profile.xpbar.width == 550)
__ctrl = false
__shift = true; XP.mainFrame.__scripts.OnDragStart(XP.mainFrame); __shift = false
XP.mainFrame.__scripts.OnDragStop(XP.mainFrame)
check("XPBar position saved", J.db.profile.xpbar.position ~= nil)
XP:ResetPosition(); check("XPBar position reset", J.db.profile.xpbar.position == nil)
__level = 80
fire("PLAYER_LEVEL_UP"); flush()
check("XPBar max level hides xp row", not XP.xpContainer:IsShown() and XP.mainFrame:GetHeight() == 2 + 8, XP.mainFrame:GetHeight())
J.db.profile.xpbar.autoHideMaxLevel = true; XP:ApplySettings()
check("XPBar autoHide at max level", not XP.mainFrame:IsShown())
J.db.profile.xpbar.autoHideMaxLevel = false; XP:ApplySettings()
check("XPBar shown again", XP.mainFrame:IsShown())
__level = 70
J.db.profile.xpbar.showRep = false; J.db.profile.xpbar.height = 10; XP:ApplySettings()
check("XPBar showRep off + height", not XP.repContainer:IsShown() and XP.mainFrame:GetHeight() == 12, XP.mainFrame:GetHeight())
J.db.profile.xpbar.enabled = false; XP:ApplySettings()
check("XPBar disabled", S.XPBar == false and not XP.mainFrame:IsShown())
fire("PLAYER_XP_UPDATE"); flush()
check("XPBar silent when disabled", not XP.mainFrame:IsShown())
rawset(J.db.profile, "xpbar", nil)
XP:Refresh(); XP:Sync()
local raw = rawget(J.db.profile, "xpbar")
check("XPBar does not write defaults into the profile", raw == nil or next(raw) == nil, raw and next(raw))
noErrors("XPBar")

step("== Core integration")
-- profile switch that flips a module off
J.db.profile.cursormarker.enabled = false
J.Database:OnProfileChanged()
check("Profile change disables module", S.CursorMarker == false and not J.CursorMarker.frame:IsShown())
J.db.profile.cursormarker.enabled = true
J.Database:OnProfileChanged()
check("Profile change re-enables module", S.CursorMarker == true)
-- /jugo status mentions all
__out = {}; Core:SlashCommand("status")
local text = table.concat(__out, "\n")
for _, n in ipairs({ "Cooldowns", "CursorMarker", "CombatFade", "LossOfControl", "Objectives", "AFKMode", "DataBar", "XPBar" }) do
  check("status lists " .. n, text:find(n, 1, true) ~= nil)
end
Core:OnCombatStart(); Core:OnCombatEnd()
noErrors("integration")

io.stdout:write(string.format("[modules] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[modules]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
