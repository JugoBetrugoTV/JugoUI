"""Behavioural tests: Chat + Skins (Lua 5.1 via lupa)."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["Skins/Skins", "Chat/Chat"]', head, count=1, flags=re.S)

STUBS = r'''
lua.execute(r"""
local noop = function() end
local FM = getmetatable(UIParent)

-- richer frame behaviour -------------------------------------------------------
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
function FM.IsMouseWheelEnabled(s) return s.__wheel end
function FM.EnableMouseWheel(s, v) s.__wheel = v end
function FM.IsClampedToScreen(s) return s.__clamped end
function FM.SetClampedToScreen(s, v) s.__clamped = v end
function FM.SetFrameStrata(s, v) s.__strata = v end
function FM.GetFrameStrata(s) return s.__strata or "MEDIUM" end
function FM.SetFrameLevel(s, v) s.__level = v end
function FM.GetFrameLevel(s) return s.__level or 1 end
function FM.SetIgnoreParentAlpha(s, v) s.__ignoreAlpha = v end
function FM.IsIgnoringParentAlpha(s) return s.__ignoreAlpha or false end
function FM.SetFont(s, p, z, f) s.__font = { p, z, f } end
function FM.GetFont(s) local f = s.__font or { "Fonts\\ARIALN.TTF", 14, "" }; return f[1], f[2], f[3] end
function FM.SetBackdropColor(s, r, g, b, a) s.__bd = { r, g, b, a } end
function FM.SetBackdropBorderColor(s, r, g, b, a) s.__bdb = { r, g, b, a } end
function FM.SetAltArrowKeyMode(s, v) s.__alt = v end
function FM.GetAltArrowKeyMode(s) return s.__alt end
function FM.SetTextColor(s, r, g, b, a) s.__tc = { r, g, b, a } end
function FM.SetVertexColor(s, r, g, b, a) s.__vc = { r, g, b, a } end
function FM.SetColorTexture(s, r, g, b, a) s.__ct = { r, g, b, a } end
function FM.HasFocus(s) return s.__focus or false end
function FM.SetFocus(s) s.__focus = true end
function FM.ClearFocus(s) s.__focus = false end
function FM.HighlightText(s) s.__hl = true end
function FM.GetNumChildren() return 0 end

local baseCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
  local f = baseCreate(kind, name, parent, template)
  f.__parent = parent
  if kind == "ScrollingMessageFrame" then
    f.__lines = {}
    f.AddMessage = function(s, m, r, g, b)
      if m == "ERROR" and not s.__name then error("boom") end   -- only OUR displays fail
      table.insert(s.__lines, { m, r, g, b })
    end
    f.Clear = function(s) s.__lines = {} end
    f.GetNumMessages = function(s) return #s.__lines end
    f.GetMessageInfo = function(s, i) local l = s.__lines[i]; if l then return l[1], l[2], l[3], l[4] end end
  elseif kind == "EditBox" then
    f.__text = ""
  end
  return f
end

-- tooltip
local gt = _G.GameTooltip
gt.SetOwner = function(s, o) s.__owner = o; s.__hidden = false end
gt.GetOwner = function(s) return s.__owner end
gt.SetHyperlink = function(s, l) s.__hl = l end
gt.Hide = function(s) s.__hidden = true end

-- chat engine -------------------------------------------------------------------
_G.GENERAL = "General"
for i = 1, 10 do
  local cf = CreateFrame("ScrollingMessageFrame", "ChatFrame" .. i)
  cf.__mouse = true; cf.__wheel = true; cf.__clamped = true
  local tab = CreateFrame("Button", "ChatFrame" .. i .. "Tab"); tab.__mouse = true
  local bf = CreateFrame("Frame", "ChatFrame" .. i .. "ButtonFrame"); bf.__mouse = true
end
for _, n in ipairs({ "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton", "GeneralDockManager" }) do
  local f = CreateFrame("Frame", n); f.__mouse = true
end
_G.NUM_CHAT_WINDOWS = 10

local eb = CreateFrame("EditBox", "ChatFrame1EditBox")
eb:SetPoint("TOPLEFT", ChatFrame1, "BOTTOMLEFT", -5, -2)
eb:SetPoint("TOPRIGHT", ChatFrame1, "BOTTOMRIGHT", 5, -2)
eb.JugoBG = false   -- a real frame has no such field (the stub returns a no-op for unknown capitalised names)
eb:SetHeight(32); eb.__strata = "DIALOG"; eb.__level = 5; eb.__alt = true
for _, t in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
  CreateFrame("Frame", "ChatFrame1EditBox" .. t)
end

__wins = { { "General", true, true }, { "Combat Log", true, true }, { "", false, false } }
_G.GetChatWindowInfo = function(i)
  local w = __wins[i]
  if not w then return "" end
  return w[1], 14, 1, 1, 1, 1, w[2], false, w[3], false
end
_G.FCF_OpenNewWindow = noop; _G.FCF_Close = noop; _G.FCF_SetWindowName = noop
_G.FCF_Tab_OnClick = function(tab, btn) __tabClick = { tab, btn } end
_G.ChatEdit_ActivateChat = noop; _G.ChatEdit_DeactivateChat = noop
_G.ChatFrameUtil = { ActivateChat = noop, DeactivateChat = noop }
_G.SetItemRef = function(...) __itemref = { ... } end
_G.GetCVar = function(k) return __cvars[k] end
__cvars.chatClassColorOverride = "2"
__cvars.Sound_EnableAllSound = "1"
_G.ToggleFriendsFrame = function() __friends = true end
_G.ToggleChannelFrame = function() __channels = true end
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
local function occurrences(s, plain) local n, pos = 0, 1; while true do local a, b = s:find(plain, pos, true); if not a then return n end; n = n + 1; pos = b + 1 end end
local function childWith(parent, script)
  for _, f in ipairs(__frames) do if f.__parent == parent and f.__scripts[script] then return f end end
end

-- history that exists before the addon starts
ChatFrame1:AddMessage("old1", 1, 0, 0)
ChatFrame1:AddMessage("old2")
ChatFrame1:AddMessage("SECRET", "SECRET", "SECRET", "SECRET")

local Core = J.Core
Core:OnInitialize()
Core:OnEnable()
flush()
noErrors("startup")
local S, P = Core.moduleStatus, J.db.profile
setmetatable(P, { __index = function(t, k) if type(k) == "string" then local v = {}; rawset(t, k, v); return v end end })   -- sections appear on first use, as in the game
J.Config = { Toggle = function() __cfgToggled = true end }
for _, n in ipairs({ "Chat", "Skins" }) do check("enabled at login: " .. n, S[n] == true, S[n]) end

-- ============================================================================ Chat: window + Blizzard handoff
step("== Chat window")
local C = J.Chat
local win = C.win
check("active, window built + shown", C.active and win and win:IsShown() and win.__name == "JugoUI_ChatWindow")
check("window strata/level", win.__strata == "MEDIUM" and win.__level == 20)
check("default placement", win.__points.BOTTOMLEFT and win.__points.BOTTOMLEFT[4] == 30 and win.__w == 460 and win.__h == 280)
for i = 1, 10 do
  local cf, tab, bf = _G["ChatFrame" .. i], _G["ChatFrame" .. i .. "Tab"], _G["ChatFrame" .. i .. "ButtonFrame"]
  check("Blizzard chat " .. i .. " hidden + inert", cf.__alpha == 0 and cf.__mouse == false and cf.__wheel == false and cf.__clamped == false)
  check("Blizzard tab/buttons " .. i .. " hidden", tab.__alpha == 0 and tab.__mouse == false and bf.__alpha == 0 and bf.__mouse == false)
end
check("dock + menu buttons hidden", GeneralDockManager.__alpha == 0 and ChatFrameMenuButton.__alpha == 0 and QuickJoinToastButton.__alpha == 0)
ChatFrame1:SetAlpha(1); ChatFrame1Tab:SetAlpha(0.7)
check("alpha pinned against Blizzard fading", ChatFrame1.__alpha == 0 and ChatFrame1Tab.__alpha == 0)
noErrors("window")

-- ============================================================================ tabs
step("== Chat tabs")
check("tabs for existing windows only", C.tabIndexes and #C.tabIndexes == 2 and C.tabIndexes[1] == 1 and C.tabIndexes[2] == 2)
check("tab labels", C.tabs[1].text.__text == "General" and C.tabs[2].text.__text == "Combat Log" and C.tabs[3] == nil)
check("tabs laid out in a row", C.tabs[1].__points.TOPLEFT[2] == 38 and C.tabs[2].__points.TOPLEFT[2] == 102, C.tabs[2].__points.TOPLEFT[2])
check("plus button after the last tab", C.plusBtn:IsShown() and C.plusBtn.__points.TOPLEFT[2] == 166, C.plusBtn.__points.TOPLEFT and C.plusBtn.__points.TOPLEFT[2])
check("first tab selected", C.selected == 1 and C.smf[1] and C.smf[1]:IsShown())
check("combat log display created lazily", C.smf[2] == nil)
local hl = C.tabs[1].underline
check("selected tab underlined", hl.__shown ~= false and C.tabs[2].underline:IsShown() == false)

-- ============================================================================ messages
step("== Chat messages")
local s1 = C.smf[1]
check("history backfilled (3 lines)", #s1.__lines == 3, #s1.__lines)
check("backfill keeps text + colour, no timestamp", s1.__lines[1][1] == "old1" and s1.__lines[1][2] == 1 and s1.__lines[1][3] == 0 and s1.__lines[2][2] == 1)
check("secret history passes through untouched", s1.__lines[3][1] == "SECRET" and s1.__lines[3][2] == "SECRET")
ChatFrame1:AddMessage("hello world", 0.5, 0.6, 0.7)
local live = s1.__lines[4]
check("live message mirrored", live and live[1]:match("^|cff787b85%d%d:%d%d|r |cff45474f||r hello world$") ~= nil, live and live[1])
check("live colour", live[2] == 0.5 and live[3] == 0.6 and live[4] == 0.7)
ChatFrame1:AddMessage("SECRET", "SECRET", "SECRET", "SECRET")
check("secret live message untouched", s1.__lines[5][1] == "SECRET" and s1.__lines[5][4] == "SECRET")
ChatFrame1:AddMessage("ERROR")
ChatFrame1:AddMessage("after error")
check("display error does not leak", #__errors == 0 and s1.__lines[#s1.__lines][1]:find("after error", 1, true) ~= nil)
__errors = {}
__cvars.showTimestamps = "%H:%M"
ChatFrame1:AddMessage("blizz stamp")
check("no double timestamp when Blizzard shows its own", s1.__lines[#s1.__lines][1] == "blizz stamp", s1.__lines[#s1.__lines][1])
__cvars.showTimestamps = "none"
P.chat.timestamps = false; C:ApplySettings()
ChatFrame1:AddMessage("no stamp")
check("timestamps off", s1.__lines[#s1.__lines][1] == "no stamp")
P.chat.timestamps = true

step("== Chat URLs")
local function proc(m) return C:Process(m, false) end
local out = proc("see https://example.com/a?b=1, ok")
check("https URL becomes a link", out:find("|Hjugourl:https://example.com/a?b=1|hhttps://example.com/a?b=1|h|r, ok", 1, true) ~= nil, out)
check("link coloured with the theme", out:find("|cff00cc66|Hjugourl", 1, true) ~= nil, out)
check("trailing paren stays outside", proc("(https://x.org/y)"):find("|Hjugourl:https://x.org/y|h", 1, true) ~= nil)
check("www URL", proc("go www.test.org now"):find("|Hjugourl:www.test.org|h", 1, true) ~= nil)
check("http://www is ONE link", occurrences(proc("http://www.a.com/x"), "|Hjugourl:") == 1)
check("two URLs, two links", occurrences(proc("https://a.io and https://b.io"), "|Hjugourl:") == 2)
check("plain text unchanged", proc("no link here") == "no link here")
check("word before www is not a URL", proc("xwww.foo.com") == "xwww.foo.com")
check("colour codes survive", proc("|cffff0000red|r https://e.com"):find("^|cffff0000red|r |cff") ~= nil)
P.chat.urlLinks = false
check("urlLinks off", proc("https://a.io") == "https://a.io")
P.chat.urlLinks = true
check("secret strings are never touched", C:Process("SECRET", true) == "SECRET")
check("non-strings pass through", C:Process(nil, true) == nil and C:Process(5, true) == 5)

step("== Chat hyperlinks")
s1.__scripts.OnHyperlinkClick(s1, "jugourl:https://e.com/x", "t", "LeftButton")
local uf = C.urlFrame
check("URL link opens the copy box", uf and uf:IsShown() and uf.edit.__text == "https://e.com/x" and uf.edit.__focus == true)
uf.edit:SetText("zzz"); uf.edit.__scripts.OnTextChanged(uf.edit, true)
check("URL box is read-only", uf.edit.__text == "https://e.com/x")
uf.edit.__scripts.OnEscapePressed(uf.edit)
check("escape closes it", not uf:IsShown())
__itemref = nil
s1.__scripts.OnHyperlinkClick(s1, "item:123", "[Thing]", "LeftButton")
check("other links go to SetItemRef", __itemref and __itemref[1] == "item:123" and __itemref[4] == ChatFrame1)
__itemref = nil
s1.__scripts.OnHyperlinkClick(s1, "SECRET", "x", "LeftButton")
check("secret link does not break the click", __itemref and __itemref[1] == "SECRET" and not uf:IsShown())
GameTooltip.__hl = nil
s1.__scripts.OnHyperlinkEnter(s1, "item:123")
check("hover shows item tooltip", GameTooltip.__hl == "item:123" and GameTooltip.__owner == s1)
GameTooltip.__hl = nil
s1.__scripts.OnHyperlinkEnter(s1, "player:Bob:1")
check("no tooltip for player links", GameTooltip.__hl == nil)
s1.__scripts.OnHyperlinkEnter(s1, "SECRET")
s1.__scripts.OnHyperlinkLeave(s1)
check("leave hides it", GameTooltip.__hidden == true)
noErrors("hyperlinks")

step("== Chat scrolling")
local scrolled = {}
s1.ScrollUp = function() scrolled[#scrolled + 1] = "u" end; s1.ScrollDown = function() scrolled[#scrolled + 1] = "d" end
s1.ScrollToTop = function() scrolled[#scrolled + 1] = "T" end; s1.ScrollToBottom = function() scrolled[#scrolled + 1] = "B" end
s1.__scripts.OnMouseWheel(s1, 1); check("wheel up = 3 lines", table.concat(scrolled) == "uuu")
scrolled = {}; __ctrl = true; s1.__scripts.OnMouseWheel(s1, -1); __ctrl = false
check("ctrl+wheel = 10 lines", #scrolled == 10 and scrolled[1] == "d")
scrolled = {}; __shift = true; s1.__scripts.OnMouseWheel(s1, 1); s1.__scripts.OnMouseWheel(s1, -1); __shift = false
check("shift+wheel jumps", table.concat(scrolled) == "TB")

-- ============================================================================ tab switching
step("== Chat tab switching")
ChatFrame2:AddMessage("cl1", 1, 1, 0)
check("unopened tab costs nothing", C.smf[2] == nil)
C.tabs[2].__scripts.OnClick(C.tabs[2], "LeftButton")
local s2 = C.smf[2]
check("second tab selected, display created + backfilled", C.selected == 2 and s2 and s2:IsShown() and not s1:IsShown() and #s2.__lines == 1 and s2.__lines[1][1] == "cl1")
ChatFrame2:AddMessage("cl2")
check("second display mirrors live", #s2.__lines == 2 and s2.__lines[2][1]:find("cl2", 1, true) ~= nil)
check("first display still mirrors while hidden", (function() ChatFrame1:AddMessage("bg"); return s1.__lines[#s1.__lines][1]:find("bg", 1, true) ~= nil end)())
__tabClick = nil
C.tabs[2].__scripts.OnClick(C.tabs[2], "RightButton")
check("right click opens Blizzard's tab menu", __tabClick and __tabClick[1] == ChatFrame2Tab and __tabClick[2] == "RightButton")
C.tabs[1].__scripts.OnClick(C.tabs[1], "LeftButton")
check("back to the first tab", C.selected == 1 and s1:IsShown() and not s2:IsShown())
C.tabs[2].__scripts.OnEnter(C.tabs[2]); C.tabs[2].__scripts.OnLeave(C.tabs[2])
noErrors("tabs")

-- ============================================================================ rail
step("== Chat rail")
local R = C.railButtons
check("5 rail buttons", count(R) == 5 and R.social and R.sound and R.channels and R.copy and R.settings)
check("rail stacked", R.social.__points.TOP[5] == -6 and R.sound.__points.TOP[5] == -36 and R.copy.__points.TOP[5] == -96 and R.settings.__points.TOP[5] == -126)
check("friends badge", C.socialBadge.__text == 5, C.socialBadge.__text)
P.chat.copyChat = false; C:ApplySettings()
check("copyChat off hides the copy button + closes the gap", not R.copy:IsShown() and R.settings.__points.TOP[5] == -96)
P.chat.copyChat = true; C:ApplySettings()
check("copyChat on again", R.copy:IsShown() and R.settings.__points.TOP[5] == -126)
R.sound.__scripts.OnClick(R.sound)
check("sound button toggles", __cvars.Sound_EnableAllSound == "0" and __out[#__out]:find("Sound aus", 1, true) ~= nil, __out[#__out])
R.sound.__scripts.OnClick(R.sound); check("sound back on", __cvars.Sound_EnableAllSound == "1")
R.social.__scripts.OnClick(R.social); R.channels.__scripts.OnClick(R.channels); R.settings.__scripts.OnClick(R.settings)
check("friends / channels / settings buttons", __friends and __channels and __cfgToggled)
for _, b in pairs(R) do b.__scripts.OnEnter(b); b.__scripts.OnLeave(b) end
fire("FRIENDLIST_UPDATE"); fire("BN_FRIEND_INFO_CHANGED")
noErrors("rail")

-- ============================================================================ copy window
step("== Chat copy window")
ChatFrame1:AddMessage("|cffff0000|Hitem:1|h[Sword]|h|r bought")
C:ToggleCopy()
local cp = C.copyFrame
local text = cp.edit.__text
check("copy window opens, focused", cp:IsShown() and cp.edit.__focus == true and cp.edit.__hl == true)
check("lines plain, secret skipped", text:find("old1", 1, true) and text:find("[Sword] bought", 1, true) and not text:find("SECRET", 1, true) and not text:find("|c", 1, true), text)
check("timestamps readable in copy", text:match("%d%d:%d%d | hello world") ~= nil, text)
cp.search:SetText("HELLO"); cp.search.__scripts.OnTextChanged(cp.search, true)
check("search filters (case-insensitive)", cp.edit.__text:find("hello world", 1, true) and not cp.edit.__text:find("old1", 1, true), cp.edit.__text)
cp.search:SetText(""); cp.search.__scripts.OnTextChanged(cp.search, true)
check("empty search shows all", cp.edit.__text:find("old1", 1, true) ~= nil)
C:ToggleCopy()
check("toggle closes", not cp:IsShown())
C:ToggleCopy(); check("reopens with a clean search", cp:IsShown() and cp.search.__text == "")
C:ToggleCopy()
noErrors("copy")

-- ============================================================================ edit box
step("== Chat edit box")
local eb = ChatFrame1EditBox
check("docked into the footer", eb.__points.BOTTOMLEFT and eb.__points.BOTTOMLEFT[2] == win and eb.__points.BOTTOMLEFT[4] == 34
  and eb.__points.BOTTOMRIGHT[2] == win and eb.__points.BOTTOMRIGHT[4] == -4 and not eb.__points.TOPLEFT)
check("above the window", eb.__strata == "MEDIUM" and eb.__level == 50 and eb.__h == 22, eb.__level)
check("decorations hidden, background in", ChatFrame1EditBoxLeft.__alpha == 0 and ChatFrame1EditBoxFocusRight.__alpha == 0 and eb.JugoBG and eb.JugoBG:IsShown())
check("edit box visible although its parent is invisible", eb.__ignoreAlpha == true and eb.__alt == false)
check("edit font follows the size option", eb.__font[2] == (P.chat.fontSize or J.Chat.defaults.fontSize) + 1, eb.__font[2])
eb:ClearAllPoints(); eb:SetPoint("TOPLEFT", ChatFrame1, "BOTTOMLEFT", -5, -2)
ChatEdit_ActivateChat(eb)
check("re-docked after ChatEdit_ActivateChat", eb.__points.BOTTOMLEFT and eb.__points.BOTTOMLEFT[2] == win and not eb.__points.TOPLEFT)
eb:ClearAllPoints(); ChatFrameUtil.ActivateChat(eb)
check("re-docked after ChatFrameUtil.ActivateChat (12.x)", eb.__points.BOTTOMLEFT and eb.__points.BOTTOMLEFT[2] == win)
eb:ClearAllPoints(); eb.__hs.OnShow[1](eb)
check("re-docked on show", eb.__points.BOTTOMLEFT and eb.__points.BOTTOMLEFT[2] == win)
eb:ClearAllPoints(); ChatEdit_DeactivateChat({})
check("other edit boxes are left alone", not eb.__points.BOTTOMLEFT)
C:AnchorEditBox()
eb.__hs.OnEditFocusGained[1](eb); check("focus brightens the border", eb.JugoBG.__bdb[4] == 0.75)
eb.__hs.OnEditFocusLost[1](eb); check("blur dims it", eb.JugoBG.__bdb[4] == 0.12)
noErrors("editbox")

-- ============================================================================ settings
step("== Chat settings")
check("class colours forced on", __cvars.chatClassColorOverride == "0")
P.chat.classColors = false; C:ApplySettings()
check("class colours off: player's value restored", __cvars.chatClassColorOverride == "2", __cvars.chatClassColorOverride)
P.chat.classColors = true; C:ApplySettings()
check("class colours on again", __cvars.chatClassColorOverride == "0")
P.chat.fontSize = 18; P.chat.messageSpacing = 7; P.chat.bgAlpha = 0.5; P.chat.watermark = false
C:ApplySettings()
check("font size applied to displays + edit box", s1.__font[2] == 18 and eb.__font[2] == 19)
check("background opacity", win.__bd[4] == 0.5, win.__bd and win.__bd[4])
check("watermark off", not C.watermark:IsShown())
P.chat.watermark = true; C:ApplySettings(); check("watermark on", C.watermark:IsShown())
-- theme
P.theme = { r = 1, g = 0, b = 0, a = 0.8 }
C:ApplyThemeBorder()
check("theme repaints badge, edit box and tab", C.socialBadge.__tc[1] == 1 and C.socialBadge.__tc[2] == 0 and eb.JugoBG.accent.__ct[1] == 1 and C.tabs[1].underline.__vc[1] == 1)
P.theme = { r = 0, g = 0.8, b = 0.4, a = 0.8 }
-- window position
local drag, grip = childWith(win, "OnDragStart"), childWith(win, "OnMouseDown")
check("drag zone + grip exist", drag and grip)
drag.__scripts.OnDragStart(); check("header drags the window", win.__moving == true)
win:ClearAllPoints(); win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 12, -34)   -- a real window has ONE point after moving
drag.__scripts.OnDragStop()
local w = P.chat.win
check("position saved", w and w.point == "TOPLEFT" and w.relPoint == "TOPLEFT" and w.x == 12 and w.y == -34 and w.w == 460, w and w.point)
grip.__scripts.OnMouseDown(); check("grip sizes the window", win.__moving ~= nil)
win:SetSize(520, 310); grip.__scripts.OnMouseUp()
check("size saved", P.chat.win.w == 520 and P.chat.win.h == 310)
win:ClearAllPoints()
Core:UpdateAllModules()
check("profile reload restores placement", win.__points.TOPLEFT and win.__points.TOPLEFT[4] == 12 and win.__w == 520 and win.__h == 310, win.__w)
noErrors("settings")

-- ============================================================================ window list changes
step("== Chat window list")
FCF_OpenNewWindow(); FCF_OpenNewWindow(); FCF_Close(); FCF_SetWindowName()
check("rebuild requests are coalesced", #__timers == 1, #__timers)
__wins[3] = { "Whisper", true, true }
flush()
check("new window gets a tab", #C.tabIndexes == 3 and C.tabs[3]:IsShown() and C.tabs[3].text.__text == "Whisper")
__wins[3] = { "", false, false }
fire("UPDATE_CHAT_WINDOWS"); flush()
check("closed window loses its tab", #C.tabIndexes == 2 and not C.tabs[3]:IsShown())
C:SelectTab(2); __wins[2] = { "", false, false }
fire("UPDATE_FLOATING_CHAT_WINDOWS"); flush()
check("closing the selected window selects the first", C.selected == 1 and C.smf[1]:IsShown())
__wins[2] = { "Combat Log", true, true }; fire("UPDATE_CHAT_WINDOWS"); flush()
fire("PLAYER_ENTERING_WORLD"); check("zoning schedules one rebuild", #__timers == 1)
flush()
check("Blizzard chat still hidden after zoning", ChatFrame1.__alpha == 0)
noErrors("window list")

-- ============================================================================ off / on
step("== Chat disable / enable")
local lines = #s1.__lines
P.chat.enabled = false; C:ApplySettings()
check("module off", S.Chat == false and not C.active and not win:IsShown())
for i = 1, 10 do
  local cf = _G["ChatFrame" .. i]
  check("Blizzard chat " .. i .. " handed back", cf.__alpha == 1 and cf.__mouse == true and cf.__wheel == true and cf.__clamped == true)
  check("tab/button frame " .. i .. " handed back", _G["ChatFrame" .. i .. "Tab"].__alpha == 1 and _G["ChatFrame" .. i .. "Tab"].__mouse == true
    and _G["ChatFrame" .. i .. "ButtonFrame"].__alpha == 1 and _G["ChatFrame" .. i .. "ButtonFrame"].__mouse == true)
end
check("dock handed back", GeneralDockManager.__alpha == 1 and QuickJoinToastButton.__alpha == 1)
ChatFrame1:SetAlpha(0.4)
check("alpha pin is inert while off", ChatFrame1.__alpha == 0.4)
ChatFrame1:SetAlpha(1)
check("edit box handed back", eb.__points.TOPLEFT and eb.__points.TOPLEFT[2] == ChatFrame1 and eb.__points.TOPRIGHT and not eb.__points.BOTTOMLEFT
  and eb.__strata == "DIALOG" and eb.__level == 5 and eb.__h == 32 and eb.__alt == true and eb.__ignoreAlpha == false)
check("edit box font handed back", eb.__font[1] == "Fonts\\ARIALN.TTF" and eb.__font[2] == 14, eb.__font[2])
check("edit decorations back, background gone", ChatFrame1EditBoxLeft.__alpha == 1 and ChatFrame1EditBoxFocusLeft.__alpha == 1 and not eb.JugoBG:IsShown())
check("class colours: player's value back", __cvars.chatClassColorOverride == "2")
ChatFrame1:AddMessage("while off")
check("no mirroring while off", #s1.__lines == lines)
FCF_OpenNewWindow(); eb:ClearAllPoints(); ChatEdit_ActivateChat(eb)
check("hooks are inert while off", #__timers == 0 and not eb.__points.BOTTOMLEFT)
fire("PLAYER_ENTERING_WORLD"); check("no events while off", #__timers == 0)
noErrors("disable")

__invalid = { UPDATE_FLOATING_CHAT_WINDOWS = true, BN_FRIEND_ACCOUNT_ONLINE = true }
P.chat.enabled = true; C:ApplySettings()
__invalid = nil
check("re-enabled (unknown events tolerated)", S.Chat == true and C.active and win:IsShown())
check("Blizzard chat hidden again", ChatFrame1.__alpha == 0 and ChatFrame1.__mouse == false and ChatFrame1Tab.__alpha == 0)
check("edit box docked again", eb.__points.BOTTOMLEFT and eb.__points.BOTTOMLEFT[2] == win and eb.__ignoreAlpha == true and ChatFrame1EditBoxLeft.__alpha == 0 and eb.JugoBG:IsShown())
check("missed messages backfilled", (function() for _, l in ipairs(s1.__lines) do if l[1] == "while off" then return true end end end)())
local n = #s1.__lines
ChatFrame1:AddMessage("once")
check("exactly one mirror hook", #s1.__lines == n + 1, #s1.__lines - n)
check("class colours forced again", __cvars.chatClassColorOverride == "0")
check("selection kept", C.selected == 1 and s1:IsShown())
-- a player who already had the override on keeps it
P.chat.enabled = false; C:ApplySettings(); __cvars.chatClassColorOverride = "0"
P.chat.enabled = true; C:ApplySettings(); P.chat.enabled = false; C:ApplySettings()
check("own class-colour choice is never overwritten", __cvars.chatClassColorOverride == "0")
P.chat.enabled = true; C:ApplySettings()
noErrors("enable")

step("== Chat API gaps")
local gw = GetChatWindowInfo
_G.GetChatWindowInfo = nil
C:Rebuild()
check("no GetChatWindowInfo: general tab only", #C.tabIndexes == 1 and C.tabs[1].text.__text == "General")
_G.GetChatWindowInfo = gw
C:Rebuild()
check("window list back", #C.tabIndexes == 2)
local gc, sc = _G.GetCVar, _G.SetCVar
_G.GetCVar, _G.SetCVar = nil, nil
P.chat.enabled = false; C:ApplySettings(); P.chat.enabled = true; C:ApplySettings()
_G.GetCVar, _G.SetCVar = gc, sc
check("no CVar API: still works", S.Chat == true)
noErrors("gaps")

-- ============================================================================ Skins
step("== Skins")
local K = J.Skins
local function mkFrame(withNine)
  local f = { }
  if withNine then f.NineSlice = { SetBorderColor = function(s, r, g, b, a) s.__c = { r, g, b, a } end } end
  return f
end
_G.MerchantFrame = mkFrame(true)
_G.GossipFrame = mkFrame(false)
_G.MailFrame = { NineSlice = { SetBorderColor = function() error("nope") end } }
check("module active", K.active and S.Skins == true)
K:SkinBlizzardFrames()
check("frame skinned with the theme colour", MerchantFrame.NineSlice.__c and MerchantFrame.NineSlice.__c[1] == 0 and MerchantFrame.NineSlice.__c[2] == 0.8
  and MerchantFrame.NineSlice.__c[3] == 0.4 and MerchantFrame.NineSlice.__c[4] == 0.8)
check("Blizzard tables not polluted", MerchantFrame.JugoUISkinned == nil)
check("frames without NineSlice / failing ones are skipped", K:SkinFrame(GossipFrame) == false and K:SkinFrame(MailFrame) == false and K:SkinFrame(nil) == false)
check("SkinBlizzardFrames counts", K:SkinBlizzardFrames() == 1)

step("== Skins theme")
local calls = {}
local function spy(name) return { ApplySettings = function() calls[#calls + 1] = name end, ApplyThemeBorder = function() calls[#calls + 1] = name end } end
J.UnitFrames, J.Minimap, J.Bags, J.Nameplates = spy("UnitFrames"), spy("Minimap"), spy("Bags"), spy("Nameplates")
J.Tooltip, J.PlayerBuffs, J.CastBar, J.ActionBars, J.XPBar = spy("Tooltip"), spy("PlayerBuffs"), spy("CastBar"), spy("ActionBars"), spy("XPBar")
local chatCalls = 0
local origTB = C.ApplyThemeBorder
C.ApplyThemeBorder = function(...) chatCalls = chatCalls + 1; return origTB(...) end
local function slot() return { SetColorTexture = function(s, ...) s.__ct = { ... } end, SetAlpha = function(s, a) s.__a = a end,
  SetTextColor = function(s, ...) s.__tc = { ... } end, SetText = function(s, t) s.__text = t end,
  SetBackdropColor = function(s, ...) s.__bd = { ... } end, SetBackdropBorderColor = function(s, ...) s.__bdb = { ... } end,
  SetVertexColor = function(s, ...) s.__vc = { ... } end }  end
local configRepaints = 0
J.Config = { ApplyTheme = function() configRepaints = configRepaints + 1 end }

K:SetThemeColor(1, 0, 0)
local t = P.theme
check("theme stored", t.r == 1 and t.g == 0 and t.b == 0 and t.a == 0.8)
check("theme read back", select(1, K:GetThemeColor()) == 1 and select(4, K:GetThemeColor()) == 0.8)
check("every consumer repainted (9 spies + Chat)", #calls == 9, table.concat(calls, ","))
check("Chat repainted through ApplyThemeBorder", chatCalls == 1)
check("already skinned frame is recoloured on a theme change", MerchantFrame.NineSlice.__c[1] == 1 and MerchantFrame.NineSlice.__c[2] == 0)
check("the settings window is asked to repaint itself", configRepaints == 1, configRepaints)
noErrors("theme")

calls = {}
J.Nameplates.ApplySettings = function() error("np boom") end
K:SetThemeColor(0, 1, 0)
check("a failing consumer does not stop the others", #calls == 8 and #__errors == 1 and __errors[1]:find("Nameplates", 1, true) ~= nil, #calls)
__errors = {}
J.Nameplates.ApplySettings = function() calls[#calls + 1] = "Nameplates" end

check("presets: by name", K:ApplyPreset("Crimson") and select(1, K:GetThemeColor()) == 0.85 and select(2, K:GetThemeColor()) == 0.15)
check("presets: unknown name", K:ApplyPreset("Nope") == false and select(1, K:GetThemeColor()) == 0.85)
check("presets: categories", #K:GetPresetsByCategory("faction") == 3 and #K:GetPresetsByCategory("class") == 13 and #K:GetPresetsByCategory("standard") == 10 and #K:GetPresetsByCategory("expansion") == 6)
K:ApplyClassColor(); check("class colour", select(1, K:GetThemeColor()) == 0.78 and select(3, K:GetThemeColor()) == 0.43)
K:ApplyFactionColor(); check("faction colour (Alliance)", select(1, K:GetThemeColor()) == 0.2 and select(3, K:GetThemeColor()) == 0.8)
P.theme = {}
check("missing theme values fall back", select(1, K:GetThemeColor()) == 0 and select(2, K:GetThemeColor()) == 0.6 and select(3, K:GetThemeColor()) == 0.3 and select(4, K:GetThemeColor()) == 0.8)
K:SetThemeColor(0, 0.8, 0.4)

step("== Skins Blizzard frames")
J.db.profile.skins.skinBlizzard = false
K:ApplySettings()
check("skinBlizzard off: colour handed back", MerchantFrame.NineSlice.__c[1] == 1 and MerchantFrame.NineSlice.__c[2] == 1 and MerchantFrame.NineSlice.__c[4] == 1)
MerchantFrame.NineSlice.__c = nil
K:ApplyTheme(); fire("PLAYER_ENTERING_WORLD")
check("not skinned again by theme change or zoning", MerchantFrame.NineSlice.__c == nil)
J.db.profile.skins.skinBlizzard = true
K:ApplySettings()
check("skinBlizzard on again", MerchantFrame.NineSlice.__c and MerchantFrame.NineSlice.__c[2] == 0.8)
_G.QuestFrame = mkFrame(true)
fire("PLAYER_ENTERING_WORLD")
check("frames created later are skinned on zoning", QuestFrame.NineSlice.__c ~= nil)
J.db.profile.skins.enabled = false
K:ApplySettings()
check("module off: frames handed back", S.Skins == false and not K.active and MerchantFrame.NineSlice.__c[1] == 1 and QuestFrame.NineSlice.__c[4] == 1)
calls = {}; MerchantFrame.NineSlice.__c = nil
K:SetThemeColor(0.5, 0.5, 0.5)
check("theme API still works while off, no skinning", select(1, K:GetThemeColor()) == 0.5 and #calls == 9 and MerchantFrame.NineSlice.__c == nil)
J.db.profile.skins.enabled = true
K:ApplySettings()
check("module back on", S.Skins == true and MerchantFrame.NineSlice.__c ~= nil)
K:SetThemeColor(0, 0.8, 0.4)

step("== Skins helpers")
check("RGBToHex", K:RGBToHex(1, 0, 0) == "ff0000" and K:RGBToHex(0, 0.8, 0.4) == "00cc66" and K:RGBToHex(2, -1, 0.5) == "ff0080", K:RGBToHex(2, -1, 0.5))
check("ColorText", K:ColorText("x", 1, 0, 0) == "|cffff0000x|r")
check("ColorText defaults to the theme (all channels)", K:ColorText("x") == "|cff00cc66x|r", K:ColorText("x"))
check("ThemeText", K:ThemeText("y") == "|cff00cc66y|r")
local btn = K:CreateStyledButton(UIParent, "Go", 100, 20)
check("styled button", btn.text.__text == "Go" and btn.__w == 100 and btn.__bdb[1] == 0 and btn.__bdb[2] == 0.8)
K:SetThemeColor(1, 0, 0)
btn.__scripts.OnEnter(btn)
check("styled button hover uses the CURRENT theme", btn.__bdb[1] == 1 and btn.__bdb[2] == 0 and btn.__bdb[4] == 1)
btn.__scripts.OnLeave(btn); check("hover end", btn.__bdb[4] == 0.8)
local tf = K:CreateThemedFrame(UIParent, "JugoSkinTest")
check("themed frame", tf.__name == "JugoSkinTest" and tf.__bdb[1] == 1)
K:SetThemeColor(0, 0, 1); K:ApplyThemedBorder(tf)
check("themed border recoloured", tf.__bdb[3] == 1 and tf.__bdb[1] == 0)
K:ApplyThemedBorder(nil); K:ApplyThemedBorder({})
local glow = K:CreateGlow(tf, 6)
check("glow", glow and glow.__bdb[3] == 1 and glow.__bdb[4] == 0.3 and K:CreateGlow(nil) == nil)
K:SetThemeColor(0, 0.8, 0.4)
noErrors("skins")

-- ============================================================================ integration
step("== integration")
__out = {}; Core:SlashCommand("status")
local status = table.concat(__out, "\n")
for _, n in ipairs({ "Chat", "Skins" }) do check("status lists " .. n, status:find(n, 1, true) ~= nil) end
P.chat.enabled = false; P.skins.enabled = false
J.Database:OnProfileChanged()
check("profile change disables both", S.Chat == false and S.Skins == false and not win:IsShown())
P.chat.enabled = true; P.skins.enabled = true
J.Database:OnProfileChanged(); flush()
check("profile change re-enables both", S.Chat == true and S.Skins == true and win:IsShown())
Core:OnCombatStart(); Core:OnCombatEnd()
check("old self-bootstrap is gone", J.Chat.Initialize == nil and J.Skins.Initialize == nil)
noErrors("integration")

io.stdout:write(string.format("[chat+skins] %d passed, %d failed", passes, fails), string.char(10))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[chat+skins]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''

full = head + TESTS
open(os.path.join(HERE, "_chat_skins_run.py"), "w", encoding="utf-8").write(full)
exec(compile(full, "_chat_skins_run.py", "exec"))
