"""Tests: nothing is ever put into a Blizzard frame (UIErrorsFrame.AddMessage) - that tainted every click."""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = ["CombatFade/CombatFade", "QoL/QoL"]', head, count=1, flags=re.S)

TESTS = r'''
lua.execute(r"""
passes, fails = 0, 0
function check(name, cond, extra)
  if cond then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or "")) end
end
local J = JugoUI
function flush() local q = __timers; __timers = {}; for _, fn in ipairs(q) do fn() end end

-- Blizzard's error frame, as it is: it listens to UI_ERROR_MESSAGE and has its own AddMessage
local errFrame = CreateFrame("Frame", "UIErrorsFrame")
errFrame.__ev = { UI_ERROR_MESSAGE = true }
function errFrame:RegisterEvent(e) self.__ev[e] = true end
function errFrame:UnregisterEvent(e) self.__ev[e] = nil end
errFrame.shown = {}
blizzAddMessage = function(self, text, r, g, b) self.shown[#self.shown + 1] = text end
_G.ERR_OUT_OF_RANGE = "Out of range."
errFrame.AddMessage = blizzAddMessage
_G.UIErrorsFrame = errFrame

-- 1. Midnight.lua: loads, waits for its timer, and changes nothing in Blizzard's frame
JugoUI.Midnight = nil
""")
load("Core/Midnight.lua", ns)
load("Core/ErrorLog.lua", ns)
lua.execute(r"""
local J = JugoUI
flush()
check("UIErrorsFrame.AddMessage is still Blizzard's own function", UIErrorsFrame.AddMessage == blizzAddMessage)
check("no marker field was written into the frame", rawget(UIErrorsFrame, "_jugoFiltered") == nil)
check("the frame still listens to its event", UIErrorsFrame.__ev.UI_ERROR_MESSAGE == true)
UIErrorsFrame:AddMessage("Spell is not ready yet.")
check("a message reaches Blizzard's own AddMessage unchanged (nothing in between)", UIErrorsFrame.shown[1] == "Spell is not ready yet.")
UIErrorsFrame:AddMessage("something tainted by JugoUI")
check("even a message that mentions JugoUI is not filtered", UIErrorsFrame.shown[2] == "something tainted by JugoUI")

-- 2. blocked / forbidden actions of JugoUI are recorded, not swallowed
J.ErrorLog:Clear()
""")
for i in range(1):
    pass
lua.execute(r"""
local J = JugoUI
-- find the listener the ErrorLog created: it is the only frame registered for ADDON_ACTION_FORBIDDEN
local listener
for _, f in ipairs(__frames or {}) do
  if f.__events and f.__events.ADDON_ACTION_FORBIDDEN then listener = f end
end
if listener and listener.__scripts and listener.__scripts.OnEvent then
  listener.__scripts.OnEvent(listener, "ADDON_ACTION_FORBIDDEN", "JugoUI", "SetPreferredGamepadInteractTarget()")
  listener.__scripts.OnEvent(listener, "ADDON_ACTION_BLOCKED", "SomeOtherAddon", "Foo()")
  check("a JugoUI blocked action is recorded with the function name",
        J.ErrorLog.count == 1 and J.ErrorLog.entries[1]:find("SetPreferredGamepadInteractTarget", 1, true) ~= nil)
  check("another addon's blocked action is not our business", J.ErrorLog.count == 1)
else
  check("the error log listens for blocked actions (frame found)", false, "listener not found")
end

-- 3. CombatFade: hiding errors forwards the event, it does not replace AddMessage
J.Core:OnInitialize()
local CF = J.CombatFade
local P = J.db.profile
P.combatfade = P.combatfade or {}
P.combatfade.hideErrors = true
CF:ApplyErrorFilter()
check("filter on: the frame is off the event, our listener is on it", UIErrorsFrame.__ev.UI_ERROR_MESSAGE == nil and CF.errListener and CF.errListener.__events.UI_ERROR_MESSAGE)
check("AddMessage is still Blizzard's own", UIErrorsFrame.AddMessage == blizzAddMessage)
UIErrorsFrame.shown = {}
local on = CF.errListener.__scripts.OnEvent
on(CF.errListener, "UI_ERROR_MESSAGE", 0, _G.ERR_OUT_OF_RANGE or "Out of range.")
on(CF.errListener, "UI_ERROR_MESSAGE", 0, "You cannot do that right now.")
check("a suppressed error is dropped, another one is forwarded by calling AddMessage",
      #UIErrorsFrame.shown == 1 and UIErrorsFrame.shown[1] == "You cannot do that right now.", #UIErrorsFrame.shown)
check("(an older client passing the message alone works too)", pcall(on, CF.errListener, "UI_ERROR_MESSAGE", "plain message") and UIErrorsFrame.shown[2] == "plain message")
P.combatfade.hideErrors = false
CF:ApplyErrorFilter()
check("filter off: the event goes back to Blizzard's frame", UIErrorsFrame.__ev.UI_ERROR_MESSAGE == true and not CF.errListener.__events.UI_ERROR_MESSAGE)
P.combatfade.hideErrors = true
CF:ApplyErrorFilter()
CF:OnDisable()
check("module off: Blizzard's frame has its event again", UIErrorsFrame.__ev.UI_ERROR_MESSAGE == true)

-- 4. the QoL option "hide the error frame" keeps it off the event even when CombatFade lets go
J.QoL.errorsHidden = true
UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
P.combatfade.hideErrors = true
CF:ApplyErrorFilter()
P.combatfade.hideErrors = false
CF:ApplyErrorFilter()
check("QoL hiding all errors wins over CombatFade giving the event back", UIErrorsFrame.__ev.UI_ERROR_MESSAGE == nil)

print(string.format("[taint] %d passed, %d failed", passes, fails))
__fails = fails
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FAIL") or line.startswith("[taint]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''
exec(compile(head + TESTS, "_taint_run.py", "exec"))
