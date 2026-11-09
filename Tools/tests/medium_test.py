"""Behavioural tests for the rewritten medium modules (Tooltip, Minimap, Bags, QoL)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["Tooltip/Tooltip", "Minimap/Minimap", "Bags/Bags", "QoL/QoL"]', head, count=1, flags=re.S)

STUBS = r'''
lua.execute(r"""
local noop = function() end
local FM = getmetatable(UIParent)
function FM.HookScript(s, n, f) s.__hs = s.__hs or {}; s.__hs[n] = s.__hs[n] or {}; table.insert(s.__hs[n], f) end
function FM.GetName(s) return s.__name end
function FM.IsObjectType(s, k) return s.__kind == k end
function FM.GetSize(s) return s.__w, s.__h end
function FM.SetMaskTexture(s, t) s.__mask = t end
function FM.GetNormalTexture(s) s.__nt = s.__nt or s:CreateTexture(); return s.__nt end
function FM.SetOwner(s, p, a) s.__anchor = a end

_G.hooksecurefunc = function(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end      -- hooksecurefunc("Global", fn)
  local orig = t[name]
  t[name] = function(...) local r = orig and orig(...); fn(...); return r end
  table.insert(__hooks, name)
end
_G.Enum = { TooltipDataType = { Unit = 1, Item = 2, Spell = 3 }, ItemQuality = { Poor = 0 } }
__post = {}
_G.TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) __post[kind] = __post[kind] or {}; table.insert(__post[kind], fn) end }
_G.GameTooltip_SetDefaultAnchor = function() end

local function mkTooltip(name)
  local t = CreateFrame("GameTooltip", name)
  t.NineSlice = CreateFrame("Frame")
  t.NineSlice.SetCenterColor = function(s, r, g, b, a) s.center = { r, g, b, a } end
  t.NineSlice.SetBorderColor = function(s, r, g, b, a) s.border = { r, g, b, a } end
  t.__lines = {}
  t.AddLine = function(s, text)
    table.insert(s.__lines, text)
    local fs = CreateFrame("Frame"); fs:SetText(text)
    _G[name .. "TextLeft" .. #s.__lines] = fs
  end
  t.ClearLines = function(s) s.__lines = {} end
  t.NumLines = function(s) return #s.__lines end
  t.GetUnit = function() return "Tester", __tunit end
  t.GetItem = function() return "Item", __titem end
  t.Hide = function(s) s.__shown = false; s.__hides = (s.__hides or 0) + 1 end
  return t
end
for _, n in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1" }) do mkTooltip(n) end

__isPlayer, __isUnit, __reaction, __hp, __hpmax, __targetExists = true, false, 5, 50000, 100000, false
_G.UnitIsPlayer = function() return __isPlayer end
_G.UnitIsUnit = function(a, b) return a == b or __isUnit end
_G.UnitReaction = function() return __reaction end
_G.UnitHealth = function() return __hp end
_G.UnitHealthMax = function() return __hpmax end
_G.UnitExists = function() return __targetExists end
_G.GetGuildInfo = function() return __guild, __rank end
_G.AbbreviateNumbers = function(n) return tostring(n) end
_G.HEALTH = "Health"
_G.GetAverageItemLevel = function() return 500, 480 end
_G.GetSpecialization = function() return 1 end
_G.GetSpecializationInfo = function() return 71, "Arms" end
_G.GetPersonalRatedInfo = function(i) return i == 2 and 2150 or 0 end
_G.GetItemInfo = function(link) return "Name", link, 4 end
_G.GetItemInfoInstant = function() return 1, "Armor", "Plate", "INVTYPE_HEAD", 0, 4 end
_G.GetItemQualityColor = function() return 0.64, 0.21, 0.93 end

-- bags / items
__ilvl = 489
_G.C_Item = {
  GetItemInfoInstant = function(link) if link == "bagpotion" then return 2, "Consumable", "x", "", 0, 0 end return 1, "Armor", "Plate", "INVTYPE_HEAD", 0, 4 end,
  GetItemQualityColor = function() return 0.64, 0.21, 0.93, "a335ee" end,
  DoesItemExist = function() return true end,
  GetCurrentItemLevel = function() return __ilvl end,
  GetDetailedItemLevelInfo = function() return __ilvl end,
  GetItemInfo = function(link) return "n", link, 0, 0, 0, "", "", 1, "", 0, __price and __price[link] end,
}
_G.ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag, slot } end }
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.CloseAllBags = function() __closed = (__closed or 0) + 1 end
_G.OpenAllBags = function() __opened = (__opened or 0) + 1 end
_G.ToggleAllBags = function() end
_G.C_Container.GetContainerItemInfo = function(bag, slot) return __bag and __bag[bag] and __bag[bag][slot] end
_G.C_Container.GetCombinedBagsSetting = function() return __combined or false end
_G.C_Container.SetCombinedBagsSetting = function(v) __combined = v; __setCombined = (__setCombined or 0) + 1 end
_G.C_Container.UseContainerItem = function(bag, slot) __sold = __sold or {}; table.insert(__sold, bag .. ":" .. slot) end
_G.C_Container.SortBags = function() __sorted = (__sorted or 0) + 1 end

local function mkButton(bag, slot)
  local b = CreateFrame("Button")
  b.icon = b:CreateTexture()
  b.NormalTexture = b:CreateTexture()
  b.GetBagID = function() return bag end
  b.GetID = function() return slot end
  return b
end
local function mkContainer(name, buttons)
  local f = CreateFrame("Frame", name)
  f.NineSlice = CreateFrame("Frame"); f.Bg = CreateFrame("Frame")
  f.__items = buttons
  f.EnumerateValidItems = function(self)
    local i = 0
    return function() i = i + 1; if self.__items[i] then return i, self.__items[i] end end
  end
  f.UpdateItems = function() end
  return f
end
_G.ContainerFrame1 = mkContainer("ContainerFrame1", { mkButton(0, 1), mkButton(0, 2), mkButton(0, 3) })
_G.ContainerFrameCombinedBags = mkContainer("ContainerFrameCombinedBags", { mkButton(0, 1) })
ContainerFrameCombinedBags.__shown = false
__bag = { [0] = {
  [1] = { quality = 4, hyperlink = "epic" },
  [2] = { quality = 0, hyperlink = "junk" },
  [3] = { quality = 1, hyperlink = "bagpotion" },
} }

-- minimap
_G.Minimap = CreateFrame("Frame", "Minimap")
_G.MinimapCluster = CreateFrame("Frame", "MinimapCluster")
MinimapCluster.Tracking = CreateFrame("Frame")
MinimapCluster.IndicatorFrame = { MailFrame = CreateFrame("Frame") }
MinimapCluster.IndicatorFrame.MailFrame.__shown = false
_G.GameTimeFrame = CreateFrame("Frame", "GameTimeFrame")
_G.ExpansionLandingPageMinimapButton = CreateFrame("Frame", "ExpansionLandingPageMinimapButton")
ExpansionLandingPageMinimapButton:SetSize(36, 36)
_G.GetMinimapZoneText = function() return "Elwynn" end
_G.GetRealZoneText = function() return "Elwynn Forest" end
_G.GetZonePVPInfo = function() return __pvp end
_G.ToggleCalendar = function() __calendar = (__calendar or 0) + 1 end
_G.ToggleWorldMap = noop
_G.HasNewMail = function() return __mail end
_G.tContains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end end

-- QoL
_G.NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
_G.C_Container.GetContainerNumSlots = function() return 3 end
_G.C_FriendList.IsFriend = function(g) return g == "friend-guid" end
_G.CanMerchantRepair = function() return true end
_G.CanGuildBankRepair = function() return true end
_G.GetGuildBankWithdrawMoney = function() return -1 end
__repair = 0
_G.GetRepairAllCost = function() return __repair, __repair > 0 end
_G.RepairAllItems = function(guild) __repaired = (guild and "guild" or "own"); if not (guild and __guildEmpty) then __repair = 0 end end
_G.GetNumLootItems = function() return 3 end
_G.LootSlot = function(i) __loot = __loot or {}; table.insert(__loot, i) end
_G.GetCVarBool = function() return false end
_G.IsModifiedClick = function() return false end
_G.GetCVar = function(k) return __cvars[k] end
_G.GetCVarDefault = function(k) return k == "cameraZoomSpeed" and "20" or "1.9" end
_G.DELETE_ITEM_CONFIRM_STRING = "DELETE"
__editBox = CreateFrame("EditBox")
_G.StaticPopup_FindVisible = function() return { editBox = __editBox } end
_G.StaticPopup_Visible = function() return true end
_G.StaticPopup_Hide = noop
_G.AcceptResurrect = function() __rez = (__rez or 0) + 1 end
_G.C_SummonInfo = { ConfirmSummon = function() __summon = (__summon or 0) + 1 end }
_G.AcceptGroup = function() __accepted = (__accepted or 0) + 1 end
_G.CancelDuel = function() __duel = (__duel or 0) + 1 end
_G.RepopMe = function() __repop = (__repop or 0) + 1 end
_G.UnitIsDeadOrGhost = function() return true end
_G.IsInGroup = function() return __inGroup or false end
_G.UnitIsGroupLeader = function() return __leader or false end
_G.UnitIsGroupAssistant = function() return false end
_G.C_PartyInfo = { InviteUnit = function(n) __invited = n end }
_G.CinematicFrame_CancelCinematic = function() __cine = (__cine or 0) + 1 end
_G.MovieFrame = CreateFrame("Frame", "MovieFrame")
_G.Screenshot = function() __shot = (__shot or 0) + 1 end
_G.MuteSoundFile = function() __muted = (__muted or 0) + 1 end
_G.UnmuteSoundFile = function() __unmuted = (__unmuted or 0) + 1 end
_G.QuestGetAutoAccept = function() return __autoAccept end
_G.AcceptQuest = function() __q = "accept" end
_G.CloseQuest = function() __q = "close" end
_G.IsQuestCompletable = function() return true end
_G.CompleteQuest = function() __q = "complete" end
_G.GetNumQuestChoices = function() return __choices or 0 end
_G.GetQuestReward = function(i) __reward = i end
_G.C_GossipInfo = {
  GetActiveQuests = function() return __active or {} end,
  GetAvailableQuests = function() return __available or {} end,
  SelectActiveQuest = function(id) __gossip = "active" .. id end,
  SelectAvailableQuest = function(id) __gossip = "avail" .. id end,
}
_G.UIErrorsFrame = CreateFrame("Frame", "UIErrorsFrame")
UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
_G.TalkingHeadFrame = CreateFrame("Frame", "TalkingHeadFrame")
TalkingHeadFrame:RegisterEvent("TALKINGHEAD_REQUESTED")
_G.DurabilityFrame = CreateFrame("Frame", "DurabilityFrame")
_G.CharacterFrame = CreateFrame("Frame", "CharacterFrame")
CharacterFrame.__shown = false
for _, n in ipairs({ "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand" }) do
  CreateFrame("Button", "Character" .. n .. "Slot")
end
_G.GetInventoryItemQuality = function() return 4 end
_G.PlayerFrame = CreateFrame("Frame", "PlayerFrame")
_G.IsInGuild = function() return true end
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
    if f.__events[event] and f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, ...) end
  end
end
local function onupdate(frame, dt) frame.__scripts.OnUpdate(frame, dt or 0.5) end
local function noErrors(label) check(label .. ": no Lua errors", #__errors == 0, __errors[1]); __errors = {} end
local function has(list, needle) for _, l in ipairs(list) do if tostring(l):find(needle, 1, true) then return true end end return false end
local function setLines(tt, ...) tt.__lines = {}; for _, l in ipairs({ ... }) do tt:AddLine(l) end end

local Core = J.Core
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local S = Core.moduleStatus
for _, n in ipairs({ "Tooltip", "Minimap", "Bags", "QoL" }) do check("enabled at login: " .. n, S[n] == true, S[n]) end
local P = J.db.profile
setmetatable(P, { __index = function(t, k) if type(k) == "string" then local v = {}; rawset(t, k, v); return v end end })   -- sections appear on first use, as in the game

-- ============================================================================ Tooltip
step("== Tooltip")
local TT, gt = J.Tooltip, _G.GameTooltip
check("Tooltip active", TT.active == true)
check("dark background applied", gt.NineSlice.center and gt.NineSlice.center[1] == 0.055, gt.NineSlice.center and gt.NineSlice.center[1])
check("themed border applied", gt.NineSlice.border ~= nil)
check("other tooltips styled too", _G.ItemRefTooltip.NineSlice.center ~= nil)
check("one OnShow hook", gt.__hs and gt.__hs.OnShow and #gt.__hs.OnShow == 1)
check("post calls for unit/item/spell", __post[1] and #__post[1] == 1 and #__post[2] == 1 and #__post[3] == 1)
check("scale from profile", gt:GetScale() == (P.tooltip.scale or TT.defaults.scale) / 100, gt:GetScale())
P.tooltip.scale = 130; TT:ApplySettings()
check("scale applied live", gt:GetScale() == 1.3)
P.tooltip.darkBg = false; TT:ApplySettings()
check("blizzard-like background live", gt.NineSlice.center[1] == 0.09)
P.tooltip.darkBg = true; TT:ApplySettings()
gt.NineSlice.center = nil; gt.__hs.OnShow[1](gt)
check("OnShow restyles", gt.NineSlice.center ~= nil)
P.tooltip.hideInCombat = true; __combat = true
gt.__hs.OnShow[1](gt)
check("hideInCombat hides on show", (gt.__hides or 0) == 1)
fire("PLAYER_REGEN_DISABLED")
check("hideInCombat hides on combat start", gt.__hides == 2, gt.__hides)
__combat = false; P.tooltip.hideInCombat = false

-- unit tooltip
__tunit = "mouseover"; __isPlayer = true; __isUnit = false
P.tooltip.classBorder = true; P.tooltip.showHealthValue = true; P.tooltip.showTarget = true
setLines(gt, "Tester"); local data = {}
__post[1][1](gt, data)
check("class border", gt.NineSlice.border[1] == 0.78, gt.NineSlice.border[1])
check("health line", has(gt.__lines, "Health: 50000 / 100000 (50%)"), table.concat(gt.__lines, "|"))
local n1 = #gt.__lines
__post[1][1](gt, data)
check("same data, lines kept: no duplicates", #gt.__lines == n1, #gt.__lines)
setLines(gt, "Tester")
__post[1][1](gt, data)
check("tooltip rebuilt: lines added again", has(gt.__lines, "Health:"))
-- guild rank
__guild, __rank = "Guild", "Officer"
setLines(gt, "Tester", "<Guild>"); __post[1][1](gt, {})
check("guild rank appended", _G.GameTooltipTextLeft2:GetText() == "<Guild> - Officer", _G.GameTooltipTextLeft2:GetText())
P.tooltip.showGuild = false
setLines(gt, "Tester", "<Guild>"); __post[1][1](gt, {})
check("showGuild off: line untouched", _G.GameTooltipTextLeft2:GetText() == "<Guild>")
P.tooltip.showGuild = true
-- self info
__isUnit = true
setLines(gt, "Tester"); __post[1][1](gt, {})
check("own item level", has(gt.__lines, "Item Level: |cff00ff00480|r"), table.concat(gt.__lines, "|"))
check("own spec", has(gt.__lines, "Spec: |cff00ff00Arms|r"))
check("own pvp rating", has(gt.__lines, "2150"))
P.tooltip.showIlvl = false; P.tooltip.showSpec = false; P.tooltip.showPvP = false
setLines(gt, "Tester"); __post[1][1](gt, {})
check("self options off", not has(gt.__lines, "Item Level") and not has(gt.__lines, "Spec:") and not has(gt.__lines, "PvP:"))
P.tooltip.showIlvl = true; P.tooltip.showSpec = true; P.tooltip.showPvP = true
-- target
__targetExists = true
setLines(gt, "Tester"); __post[1][1](gt, {})
check("target line with <YOU>", has(gt.__lines, "<YOU>"), table.concat(gt.__lines, "|"))
P.tooltip.showTarget = false
setLines(gt, "Tester"); __post[1][1](gt, {})
check("showTarget off", not has(gt.__lines, "Target:"))
P.tooltip.showTarget = true; __targetExists = false; __isUnit = false
-- secret unit
__tunit = "SECRET"; setLines(gt, "Tester"); __post[1][1](gt, {})
check("secret unit ignored", #gt.__lines == 1)
-- npc reaction
__tunit = "mouseover"; __isPlayer = false; __reaction = 2
setLines(gt, "Boar"); __post[1][1](gt, {})
check("hostile npc border", gt.NineSlice.border[1] == 0.8 and gt.NineSlice.border[2] == 0.2)
__reaction = "SECRET"; setLines(gt, "Boar"); __post[1][1](gt, {})
check("secret reaction survives", true)
__hp = "SECRET"; setLines(gt, "Boar"); __post[1][1](gt, {})
check("secret health: no health line", not has(gt.__lines, "Health:"))
__hp = 50000; __isPlayer = true; __reaction = 5
-- item
__titem = "epic"
local __oldInfo = C_Item.GetItemInfo
C_Item.GetItemInfo = function(link) return "Name", link, 4 end
gt.NineSlice.border = nil; setLines(gt, "Helm")
__post[2][1](gt)
check("item quality border", gt.NineSlice.border and gt.NineSlice.border[1] == 0.64)
C_Item.GetItemInfo = __oldInfo
check("item level line", has(gt.__lines, "Item Level:|r 489"), table.concat(gt.__lines, "|"))
local ln = #gt.__lines; __post[2][1](gt)
check("item level not duplicated", #gt.__lines == ln)
P.tooltip.itemBorder = false; gt.NineSlice.border = nil; __post[2][1](gt)
check("itemBorder off", gt.NineSlice.border == nil)
P.tooltip.itemBorder = true
__post[3][1](gt)
check("spell border", gt.NineSlice.border[1] == 0.3 and gt.NineSlice.border[3] == 0.8)
-- anchor
P.tooltip.anchorCursor = true
_G.GameTooltip_SetDefaultAnchor(gt, UIParent)
check("anchored to cursor", gt.__anchor == "ANCHOR_CURSOR", gt.__anchor)
P.tooltip.anchorCursor = false; gt.__anchor = nil
_G.GameTooltip_SetDefaultAnchor(gt, UIParent)
check("anchorCursor off", gt.__anchor == nil)
-- other tooltips are not touched by data post calls
local other = _G.ItemRefTooltip; other.__lines = {}
__post[1][1](other, {})
check("only GameTooltip gets unit info", #other.__lines == 0)
-- disable
P.tooltip.enabled = false; TT:ApplySettings()
check("Tooltip disabled", S.Tooltip == false and not TT.active)
check("scale restored", gt:GetScale() == 1)
check("blizzard border restored", gt.NineSlice.border[1] == 1)
setLines(gt, "Tester"); __post[1][1](gt, {})
check("no lines while disabled", #gt.__lines == 1)
gt.NineSlice.center = nil; gt.__hs.OnShow[1](gt)
check("OnShow inert while disabled", gt.NineSlice.center == nil)
P.tooltip.enabled = true; TT:ApplySettings()
check("Tooltip re-enabled, hooks not duplicated", TT.active and #gt.__hs.OnShow == 1 and #__post[1] == 1)
noErrors("Tooltip")

-- ============================================================================ Minimap
step("== Minimap")
local MM, mp = J.Minimap, _G.Minimap
check("Minimap active", MM.active == true)
check("decor built", MM.decor and MM.infoBar and MM.zoneFrame)
check("square mask", mp.__mask == "Interface\\ChatFrame\\ChatFrameBackground")
check("size + scale from profile", mp.__w == (P.minimap.size or MM.defaults.size) and mp:GetScale() == (P.minimap.scale or MM.defaults.scale), mp:GetScale())
check("info bar width follows size", MM.infoBar.__w == (P.minimap.size or MM.defaults.size))
check("GetMinimapShape square when active", GetMinimapShape() == "SQUARE")
check("zone shown", MM.zoneFrame:IsShown() and MM.zoneText:GetText() == "Elwynn")
check("info bar shown", MM.infoBar:IsShown() and MM.coordsText:IsShown() and MM.clockText:IsShown() and MM.separator:IsShown())
P.minimap.showRealTime = false
onupdate(MM.infoBar, 0.5)
check("coords", MM.coordsText:GetText() == "50.0, 25.0", MM.coordsText:GetText())
check("game clock", MM.clockText:GetText() == "13:07", MM.clockText:GetText())
P.minimap.showRealTime = true; onupdate(MM.infoBar, 0.5)
check("real time clock", MM.clockText:GetText() == date("%H:%M"), MM.clockText:GetText())
C_Map.GetPlayerMapPosition = function() return { x = "SECRET", y = "SECRET" } end
onupdate(MM.infoBar, 0.5)
check("secret position -> dashes", MM.coordsText:GetText() == "--")
C_Map.GetPlayerMapPosition = function() return nil end
onupdate(MM.infoBar, 0.5)
check("no position -> dashes", MM.coordsText:GetText() == "--")
C_Map.GetPlayerMapPosition = function() return { x = 0.5, y = 0.25 } end
local before = MM.coordsText:GetText()
onupdate(MM.infoBar, 0.05)
check("info throttled", MM.coordsText:GetText() == before)

MM.zoneText.SetTextColor = function(s, r, g, b) s.__c = { r, g, b } end
__pvp = "sanctuary"; fire("ZONE_CHANGED")
check("zone event updates colour", MM.zoneText.__c and MM.zoneText.__c[1] == 0.4, MM.zoneText.__c and MM.zoneText.__c[1])
__pvp = "hostile"; fire("ZONE_CHANGED_NEW_AREA")
check("hostile zone is red", MM.zoneText.__c[1] == 1 and MM.zoneText.__c[2] == 0.1)
__pvp = nil; fire("PLAYER_ENTERING_WORLD")
check("neutral zone is gold", MM.zoneText.__c[2] == 0.82)
P.minimap.showZone = false; MM:ApplySettings()
check("showZone off", not MM.zoneFrame:IsShown())
P.minimap.showZone = true; P.minimap.showCoords = false; MM:ApplySettings()
check("coords off keeps clock", not MM.coordsText:IsShown() and MM.clockText:IsShown() and not MM.separator:IsShown() and MM.infoBar:IsShown())
P.minimap.showClock = false; MM:ApplySettings()
check("both off hides bar", not MM.infoBar:IsShown())
P.minimap.showCoords = true; P.minimap.showClock = true; MM:ApplySettings()
P.minimap.hideBorder = true; MM:ApplySettings()
check("hideBorder", not MM.decor.border:IsShown())
P.minimap.hideBorder = false; MM:ApplySettings()
check("border back", MM.decor.border:IsShown())
P.minimap.size = 200; MM:ApplySettings()
check("size applied", mp.__w == 200 and MM.infoBar.__w == 200 and MM.zoneText.__w == 190)

-- blizzard elements
local trk, mail, cal, gar = MinimapCluster.Tracking, MinimapCluster.IndicatorFrame.MailFrame, _G.GameTimeFrame, _G.ExpansionLandingPageMinimapButton
P.minimap.hideTracking = true; P.minimap.hideCalendar = true; P.minimap.hideGarrison = true; MM:ApplySettings()
check("tracking hidden", trk:GetAlpha() == 0 and not trk:IsShown())
check("calendar hidden", cal:GetAlpha() == 0 and not cal:IsShown())
check("garrison hidden", gar:GetAlpha() == 0 and not gar:IsShown())
check("mail not forced onto the screen", not mail:IsShown() and mail:GetAlpha() == 1)
P.minimap.hideTracking = false; P.minimap.hideCalendar = false; P.minimap.hideGarrison = false; MM:ApplySettings()
check("tracking restored", trk:GetAlpha() == 1 and trk:IsShown())
check("calendar restored", cal:GetAlpha() == 1 and cal:IsShown())
check("garrison restored with size", gar:GetAlpha() == 1 and gar:IsShown() and gar.__w == 36, gar.__w)
__mail = true; MM:ApplySettings()
check("mail shown when there is mail", mail:IsShown())
P.minimap.hideMail = true; MM:ApplySettings()
check("hideMail", not mail:IsShown() and mail:GetAlpha() == 0)
P.minimap.hideMail = false; MM:ApplySettings()
check("mail back", mail:IsShown() and mail:GetAlpha() == 1)
__mail = false

-- input
check("drag + click hooks", #mp.__hs.OnDragStart == 1 and #mp.__hs.OnDragStop == 1 and #mp.__hs.OnMouseUp == 1)
check("wheel zoom added when missing", mp.__scripts.OnMouseWheel ~= nil)
__shift = false
mp.__hs.OnDragStart[1](mp)
check("no shift: no move", not mp.__moving)
__shift = true; __combat = true
mp.__hs.OnDragStart[1](mp)
check("combat: no move", not mp.__moving)
__combat = false
mp.__hs.OnDragStart[1](mp)
check("shift-drag moves", mp.__moving == true)
mp:SetPoint("TOPLEFT", MinimapCluster, "TOPLEFT", 12, -34)
mp.__hs.OnDragStop[1](mp)
local pos = P.minimap.position
check("position saved with anchor name", pos and pos[1] == "TOPLEFT" and pos[3] == 12 and pos[4] == -34 and pos[5] == "MinimapCluster", pos and pos[5])
mp:ClearAllPoints(); MM:ApplySettings()
check("position restored relative to saved anchor", mp.__points.TOPLEFT and mp.__points.TOPLEFT[2] == MinimapCluster and mp.__points.TOPLEFT[4] == 12)
P.minimap.position = { "CENTER", "CENTER", 5, 6 }   -- old 4-entry format
mp:ClearAllPoints(); MM:ApplySettings()
check("old position format still works", mp.__points.CENTER and mp.__points.CENTER[2] == UIParent and mp.__points.CENTER[4] == 5)
__shift = false
mp.__hs.OnMouseUp[1](mp, "MiddleButton")
check("middle click opens calendar", __calendar == 1)
mp.__hs.OnMouseUp[1](mp, "LeftButton")
check("left click ignored", __calendar == 1)
mp.__scripts.OnMouseWheel(mp, 1)

-- buttons along the edge
local ok = pcall(function() MM:RepositionAddonButtons() end)
check("RepositionAddonButtons runs", ok)
flush()

-- disable / enable
P.minimap.enabled = false; MM:ApplySettings()
check("Minimap disabled", S.Minimap == false and not MM.active)
check("decor hidden", not MM.infoBar:IsShown() and not MM.zoneFrame:IsShown() and not MM.decor.border:IsShown())
check("GetMinimapShape round when off", GetMinimapShape() == "ROUND")
check("toggleable elements back", trk:GetAlpha() == 1 and cal:GetAlpha() == 1)
MM.zoneText:SetText("x"); fire("ZONE_CHANGED")
check("zone events off while disabled", MM.zoneText:GetText() == "x")
__calendar = 0; mp.__hs.OnMouseUp[1](mp, "MiddleButton")
check("hooks inert while disabled", __calendar == 0)
P.minimap.enabled = true; MM:ApplySettings()
check("Minimap re-enabled", S.Minimap == true and MM.infoBar:IsShown() and #mp.__hs.OnDragStart == 1)
noErrors("Minimap")

-- ============================================================================ Bags
step("== Bags")
local B, cf1 = J.Bags, _G.ContainerFrame1
flush()
check("Bags active", B.active == true)
check("container skinned", cf1.jugoSkinned and cf1.jugoBackdrop ~= nil)
check("blizzard art hidden", not cf1.NineSlice:IsShown() and not cf1.Bg:IsShown())
local b1, b2, b3 = cf1.__items[1], cf1.__items[2], cf1.__items[3]
check("buttons skinned", b1.jugoSkinned and b1.jugoBG ~= nil)
check("equipment item level", b1.jugoIlvl:GetText() == 489, b1.jugoIlvl:GetText())
check("junk coin on poor item", b2.jugoJunk:IsShown() and not b1.jugoJunk:IsShown())
check("no ilvl on a potion", b3.jugoIlvl:GetText() == "")
check("UpdateItems hooked once", (function() local n = 0; for _, h in ipairs(__hooks) do if h == "UpdateItems" then n = n + 1 end end return n == 2 end)())
P.bags.showItemLevel = false; P.bags.showJunk = false; B:ApplySettings(); flush()
check("showItemLevel off", b1.jugoIlvl:GetText() == "")
check("showJunk off", not b2.jugoJunk:IsShown())
P.bags.showItemLevel = true; P.bags.showJunk = true; B:ApplySettings(); flush()
check("options back", b1.jugoIlvl:GetText() == 489 and b2.jugoJunk:IsShown())
P.bags.scale = 120; P.bags.alpha = 80; B:ApplySettings(); flush()
check("scale + alpha applied", cf1:GetScale() == 1.2 and cf1:GetAlpha() == 0.8, cf1:GetScale())
__combat = true; P.bags.scale = 90; B:SetScale(90)
check("scale deferred in combat", cf1:GetScale() == 1.2)
__combat = false; fire("PLAYER_REGEN_ENABLED")
check("scale applied after combat", cf1:GetScale() == 0.9, cf1:GetScale())
-- hook path
b1.jugoIlvl:SetText("")
cf1.UpdateItems(cf1)
check("UpdateItems hook refreshes buttons", b1.jugoIlvl:GetText() == 489)
-- shown frames only
ContainerFrameCombinedBags.__shown = false
-- sort on open
P.bags.autoSort = true; __sorted = 0
OpenAllBags(); flush()
check("autoSort on open", __sorted == 1, __sorted)
__combat = true; OpenAllBags(); flush(); __combat = false
check("no autoSort in combat", __sorted == 1)
P.bags.autoSort = false
-- one bag
check("oneBag untouched while unset", (__setCombined or 0) == 0)
B:SetOneBag(true)
check("SetOneBag applies and stores", __combined == true and P.bags.oneBag == true)
flush(); check("open bags reopened", (__closed or 0) == 1)
-- disable
P.bags.enabled = false; B:ApplySettings()
check("Bags disabled", S.Bags == false and not B.active)
check("container unskinned", not cf1.jugoBackdrop:IsShown() and cf1.NineSlice:IsShown() and cf1.Bg:IsShown())
check("buttons unskinned", not b1.jugoBG:IsShown() and b1.jugoIlvl:GetText() == "")
check("scale + alpha reset", cf1:GetScale() == 1 and cf1:GetAlpha() == 1)
cf1.UpdateItems(cf1)
check("hook inert while disabled", b1.jugoIlvl:GetText() == "")
P.bags.enabled = true; B:ApplySettings(); flush()
check("Bags re-enabled and reskinned", cf1.jugoBackdrop:IsShown() and b1.jugoBG:IsShown() and b1.jugoIlvl:GetText() == 489)
noErrors("Bags")

-- ============================================================================ QoL
step("== QoL")
local Q = J.QoL
check("QoL active", Q.active == true)
-- vendor
__out = {}; __price = { junk = 10 }
__bag = { [0] = {
  [1] = { quality = 0, hyperlink = "junk", stackCount = 3 },
  [2] = { quality = 1, hyperlink = "white", stackCount = 1 },
  [3] = { quality = 0, hyperlink = "grey2", hasNoValue = true },
} }
__repair = 500; __repaired = nil; __sold = nil
fire("MERCHANT_SHOW"); flush()
check("only valuable junk sold", __sold and #__sold == 1 and __sold[1] == "0:1", __sold and table.concat(__sold, ","))
check("sold message", has(__out, "Sold junk for"))
check("guild repair used", __repaired == "guild" and has(__out, "guild funds"), __repaired)
__repair = 500; __guildEmpty = true; __out = {}
fire("MERCHANT_SHOW"); flush()
check("guild bank empty -> own gold", __repaired == "own" and has(__out, "Repaired:"), __repaired)
__guildEmpty = false
P.qol.useGuildRepair = false; __repair = 500; __repaired = nil
fire("MERCHANT_SHOW"); flush()
check("useGuildRepair off", __repaired == "own")
P.qol.autoRepair = false; P.qol.autoSellJunk = false; __repair = 500; __repaired = nil; __sold = nil
fire("MERCHANT_SHOW"); flush()
check("repair + sell off", __repaired == nil and __sold == nil)
P.qol.autoRepair = true; P.qol.autoSellJunk = true; P.qol.useGuildRepair = true
-- loot
fire("LOOT_READY", true)
check("fast loot takes everything", __loot and table.concat(__loot, ",") == "3,2,1", __loot and table.concat(__loot, ","))
fire("LOOT_READY", true)
check("double event throttled", #__loot == 3)
__time = __time + 1; __loot = nil; fire("LOOT_READY", false)
check("no autoloot -> manual", __loot == nil)
__time = __time + 1; P.qol.fastLoot = false; fire("LOOT_READY", true)
check("fastLoot off", __loot == nil)
P.qol.fastLoot = true
-- delete
fire("DELETE_ITEM_CONFIRM")
check("DELETE typed", __editBox:GetText() == "DELETE")
__editBox:SetText(""); P.qol.easyDelete = false; fire("DELETE_ITEM_CONFIRM")
check("easyDelete off", __editBox:GetText() == "")
P.qol.easyDelete = true
-- accept
fire("RESURRECT_REQUEST", "Bob"); flush(); check("resurrect accepted", __rez == 1)
P.qol.autoAcceptResurrect = false; fire("RESURRECT_REQUEST", "Bob"); flush(); check("resurrect option off", __rez == 1)
fire("CONFIRM_SUMMON"); flush(); check("summon accepted", __summon == 1)
P.qol.autoAcceptInvites = true
fire("PARTY_INVITE_REQUEST", "Stranger", false, false, "other-guid")
check("stranger invite ignored", (__accepted or 0) == 0)
fire("PARTY_INVITE_REQUEST", "Pal", false, false, "friend-guid")
check("friend invite accepted", __accepted == 1)
fire("PARTY_INVITE_REQUEST", "SECRET", false, false, "friend-guid")
check("secret inviter ignored", __accepted == 1)
P.qol.autoAcceptInvites = false
fire("PARTY_INVITE_REQUEST", "Pal", false, false, "friend-guid"); check("invite option off", __accepted == 1)
-- duel / release / whisper
fire("DUEL_REQUESTED", "Foe"); check("duel kept while off", (__duel or 0) == 0)
P.qol.autoDeclineDuels = true; fire("DUEL_REQUESTED", "Foe"); check("duel declined", __duel == 1)
P.qol.autoReleaseBG = true; fire("PLAYER_DEAD"); flush(); check("no release outside pvp", (__repop or 0) == 0)
IsInInstance = function() return true, "pvp" end
fire("PLAYER_DEAD"); flush(); check("released in battleground", __repop == 1)
fire("CHAT_MSG_WHISPER", "inv", "Bob-Realm"); check("whisper invite off by default", __invited == nil)
P.qol.whisperInvite = true
fire("CHAT_MSG_WHISPER", "inv", "Bob-Realm"); check("whisper invite uses full name", __invited == "Bob-Realm", __invited)
__invited = nil; fire("CHAT_MSG_WHISPER", "hello", "Bob-Realm"); check("other whispers ignored", __invited == nil)
fire("CHAT_MSG_WHISPER", "SECRET", "Bob-Realm"); check("secret whisper ignored", __invited == nil)
__inGroup = true; fire("CHAT_MSG_WHISPER", "inv", "Bob-Realm"); check("member cannot invite", __invited == nil)
__leader = true; fire("CHAT_MSG_WHISPER", "inv", "Bob-Realm"); check("leader can invite", __invited == "Bob-Realm")
__inGroup = false
-- cinematics / screenshot
P.qol.skipCinematics = false
fire("CINEMATIC_START"); check("cinematic kept while off", (__cine or 0) == 0)
P.qol.skipCinematics = true; fire("CINEMATIC_START"); check("cinematic skipped", __cine == 1)
MovieFrame.__shown = true; fire("PLAY_MOVIE"); check("movie hidden", not MovieFrame:IsShown())
fire("ACHIEVEMENT_EARNED"); flush(); check("no screenshot by default", (__shot or 0) == 0)
P.qol.autoScreenshotAchievement = true; fire("ACHIEVEMENT_EARNED"); flush(); check("achievement screenshot", __shot == 1)
-- quests
P.qol.autoQuest = false; fire("QUEST_DETAIL"); check("autoQuest off", __q == nil)
P.qol.autoQuest = true
__autoAccept = false; fire("QUEST_DETAIL"); check("quest accepted", __q == "accept")
__autoAccept = true; fire("QUEST_DETAIL"); check("auto-accepted quest closed", __q == "close")
__q = nil; __shift = true; fire("QUEST_DETAIL"); check("shift bypasses", __q == nil); __shift = false
fire("QUEST_PROGRESS"); check("quest completed", __q == "complete")
__choices = 0; fire("QUEST_COMPLETE"); check("turn in without choice", __reward == 0, __reward)
__choices = 1; fire("QUEST_COMPLETE"); check("turn in single reward", __reward == 1)
__reward = nil; __choices = 3; fire("QUEST_COMPLETE"); check("several rewards: player chooses", __reward == nil)
__active = { { questID = 1, isComplete = true } }; __available = { { questID = 2 } }
fire("GOSSIP_SHOW"); check("gossip: turn in first", __gossip == "active1", __gossip)
__active = { { questID = 1, isComplete = false } }
fire("GOSSIP_SHOW"); check("gossip: then pick up", __gossip == "avail2", __gossip)
__available = { { questID = 3, isLegendary = true } }; __gossip = nil
fire("GOSSIP_SHOW"); check("legendary quests skipped", __gossip == nil)
-- camera
check("camera distance set", __cvars.cameraDistanceMaxZoomFactor == 2.6, __cvars.cameraDistanceMaxZoomFactor)
check("camera speed set", __cvars.cameraZoomSpeed == 50)
P.qol.maxCameraDistance = false; Q:ApplySettings()
check("camera distance restored to default", __cvars.cameraDistanceMaxZoomFactor == "1.9", __cvars.cameraDistanceMaxZoomFactor)
check("camera speed untouched", __cvars.cameraZoomSpeed == 50)
__cvars.cameraZoomSpeed = 35; P.qol.fasterCamera = false; Q:ApplySettings()
check("user's own camera value kept", __cvars.cameraZoomSpeed == 35)
P.qol.maxCameraDistance = true; P.qol.fasterCamera = true; Q:ApplySettings()
-- error frame / talking head
check("talking head silenced", not TalkingHeadFrame:IsShown() and next(TalkingHeadFrame.__events) == nil)
check("error frame event kept by default", UIErrorsFrame.__events.UI_ERROR_MESSAGE == true)
P.general.hideErrorFrame = true; Q:ApplySettings()
check("hideErrorFrame unregisters", UIErrorsFrame.__events.UI_ERROR_MESSAGE == nil)
P.general.hideErrorFrame = false; Q:ApplySettings()
check("error frame event restored", UIErrorsFrame.__events.UI_ERROR_MESSAGE == true)
-- sounds
P.qol.muteAnnoyingSounds = true; Q:ApplySettings(); check("sounds muted", __muted == 10, __muted)
Q:ApplySettings(); check("muted once", __muted == 10)
P.qol.muteAnnoyingSounds = false; Q:ApplySettings(); check("sounds unmuted", __unmuted == 10, __unmuted)
-- character sheet
local head, chest = _G.CharacterHeadSlot, _G.CharacterChestSlot
check("slot item level", head.jugoIlvl and head.jugoIlvl:GetText() == 489 and head.jugoIlvl:IsShown())
check("slot durability", head.jugoDur and head.jugoDur:GetText() == "40%", head.jugoDur and head.jugoDur:GetText())
check("no durability on neck", _G.CharacterNeckSlot.jugoDur == nil)
check("blizzard durability figure invisible", DurabilityFrame:GetAlpha() == 0)
DurabilityFrame:SetAlpha(1); DurabilityFrame.__hs.OnShow[1](DurabilityFrame)
check("re-show keeps it invisible", DurabilityFrame:GetAlpha() == 0)
__ilvl = 500; CharacterFrame.__shown = false; fire("PLAYER_EQUIPMENT_CHANGED")
check("no update while the sheet is closed", head.jugoIlvl:GetText() == 489)
CharacterFrame.__shown = true; fire("PLAYER_EQUIPMENT_CHANGED")
check("update while open", head.jugoIlvl:GetText() == 500)
CharacterFrame.__hs.OnShow[1](CharacterFrame)
P.qol.showItemLevel = false; Q:ApplySettings()
check("overlays hidden", not head.jugoIlvl:IsShown() and not head.jugoDur:IsShown() and DurabilityFrame:GetAlpha() == 1)
DurabilityFrame.__hs.OnShow[1](DurabilityFrame)
check("durability figure not forced when option off", DurabilityFrame:GetAlpha() == 1)
P.qol.showItemLevel = true; Q:ApplySettings()
check("overlays back", head.jugoIlvl:IsShown())
-- movable frames (opt-in)
check("frames not movable by default", PlayerFrame.__hs == nil)
P.qol.moveFrames = true; Q:ApplySettings()
check("frames movable when enabled", PlayerFrame.__hs and #PlayerFrame.__hs.OnDragStart == 1)
Q:ApplySettings()
check("move hooks not duplicated", #PlayerFrame.__hs.OnDragStart == 1)
PlayerFrame.__hs.OnDragStart[1](PlayerFrame); check("drag starts", PlayerFrame.__moving == true)
PlayerFrame.__hs.OnDragStop[1](PlayerFrame); check("drag stops", PlayerFrame.__moving == false)
__combat = true; PlayerFrame.__hs.OnDragStart[1](PlayerFrame); check("no drag in combat", PlayerFrame.__moving == false); __combat = false
P.qol.moveFrames = false
PlayerFrame.__hs.OnDragStart[1](PlayerFrame); check("drag off again", PlayerFrame.__moving == false)
-- disable
P.qol.enabled = false; Q:ApplySettings()
check("QoL disabled", S.QoL == false and not Q.active)
check("camera restored on disable", __cvars.cameraDistanceMaxZoomFactor == "1.9")
check("overlays hidden on disable", not head.jugoIlvl:IsShown() and DurabilityFrame:GetAlpha() == 1)
__repair = 500; __repaired = nil; fire("MERCHANT_SHOW"); flush()
check("silent while disabled", __repaired == nil)
P.qol.enabled = true; Q:ApplySettings()
check("QoL re-enabled", S.QoL == true and head.jugoIlvl:IsShown())
noErrors("QoL")

-- ============================================================================ integration
step("== integration")
__out = {}; Core:SlashCommand("status")
local text = table.concat(__out, "\n")
for _, n in ipairs({ "Tooltip", "Minimap", "Bags", "QoL" }) do check("status lists " .. n, text:find(n, 1, true) ~= nil) end
P.minimap.enabled = false; P.bags.enabled = false; P.tooltip.enabled = false; P.qol.enabled = false
J.Database:OnProfileChanged()
check("profile change disables all four", S.Minimap == false and S.Bags == false and S.Tooltip == false and S.QoL == false)
P.minimap.enabled = true; P.bags.enabled = true; P.tooltip.enabled = true; P.qol.enabled = true
J.Database:OnProfileChanged(); flush()
check("profile change re-enables all four", S.Minimap and S.Bags and S.Tooltip and S.QoL)
Core:OnCombatStart(); Core:OnCombatEnd()
noErrors("integration")

io.stdout:write(string.format("[medium] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[medium]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_medium_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_medium_run.py", "exec"))
