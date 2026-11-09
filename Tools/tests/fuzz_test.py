"""Fuzz: wrong-typed saved settings must not raise Lua errors in a module's settings/apply paths."""
import os, re, sys, glob
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "modules_test.py"), encoding="utf-8").read()
head = src.split('print("running tests", flush=True)')[0]
head = re.sub(r'MODULES = \[.*?\]', 'MODULES = []', head, count=1, flags=re.S)
head = head.replace('"Core/Utilities.lua",', '"Core/Utilities.lua", "Core/Design.lua",', 1)
head = head.replace('"Core/Core.lua"]', '"Core/Core.lua", "Core/Skin.lua"]', 1)

TESTS = r'''
lua.execute(r"""
local FM = getmetatable(UIParent)
function FM.GetFontString(s) s.__fs = s.__fs or s:CreateFontString(); return s.__fs end
function FM.HasFocus(s) return s.__focus or false end
_G.time = os.time
_G.StaticPopupDialogs = {}; _G.StaticPopup_Show = function() end; _G.UISpecialFrames = {}
_G.GameFontNormal = {}; _G.ChatFontNormal = {}
_G.GetRealmName = function() return "Realm" end; _G.GetCVar = function() return "1" end
_G.Enum = _G.Enum or {}
_G.UnitExists = _G.UnitExists or function() return false end
JugoUI.HAS_ARENA = true; JugoUI.HAS_PVE_MODULE = true
""")
_order = []
for xml in sorted(glob.glob(os.path.join(ADDON, "Modules", "*", "load.xml"))):
    d = os.path.dirname(xml)
    for f in re.findall(r'Script file="([^"]+)"', open(xml, encoding="utf-8").read()):
        _order.append(os.path.join(d, f))
for path in _order:
    rel = os.path.relpath(path, ADDON).replace("\\", "/")
    try:
        load(rel, ns)
    except Exception as e:
        pass
lua.execute(r"""
local J = JugoUI
local Core = J.Core
J.Core:OnInitialize()
local profile = J.db.profile

local function wrong(v)
  local t = type(v)
  if t == "number" then return "abc" end
  if t == "string" then return 12345 end
  if t == "boolean" then return "yes" end
  if t == "table" then return "oops" end
  return {}
end

local baseline, errs = {}, {}
local function try(label, fn, sink)
  local ok, err = pcall(fn)
  if not ok then sink[label] = tostring(err):gsub("^.-:%d+: ", "") end
end

local names = {}
for name, m in pairs(Core.modules) do if m.defaults and m.autoStart then names[#names + 1] = name end end
table.sort(names)

local function run(m, label, sink)
  try(label .. " Sync", function() m:Sync() end, sink)
  if m.ApplySettings then try(label .. " ApplySettings", function() m:ApplySettings() end, sink) end
  if m.OnUpdate then try(label .. " OnUpdate", function() m:OnUpdate() end, sink) end
end

-- baseline: defaults only (errors here are stub gaps, not type bugs)
for _, name in ipairs(names) do run(Core.modules[name], name .. " [baseline]", baseline) end

local tested = 0
for _, name in ipairs(names) do
  local m = Core.modules[name]
  local key = m.dbKey or name:lower()
  local keys = {}
  for k in pairs(m.defaults) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    if k ~= "enabled" and k ~= "position" and k ~= "positions" then
      profile[key] = profile[key] or {}
      local old = profile[key][k]
      profile[key][k] = wrong(m.defaults[k])
      tested = tested + 1
      local sink = {}
      run(m, name .. "." .. k, sink)
      for label, e in pairs(sink) do
        local base = baseline[name .. " [baseline] " .. label:match("(%S+)$")]
        if not base then errs[label] = e end
      end
      profile[key][k] = old
    end
  end
end

local out = {}
for label, e in pairs(errs) do out[#out + 1] = label .. " -> " .. e end
table.sort(out)
for _, l in ipairs(out) do print("FUZZ: " .. l) end
local nb = 0; for _ in pairs(baseline) do nb = nb + 1 end
print(string.format("[fuzz] %d settings tested, %d findings (%d baseline stub errors ignored)", tested, #out, nb))
__fails = #out
""")
for i in range(1, len(lua.globals().__out) + 1):
    line = lua.globals().__out[i]
    if line.startswith("FUZZ") or line.startswith("[fuzz]"):
        print(line)
sys.exit(1 if lua.globals().__fails else 0)
'''
exec(compile(head + TESTS, "_fuzz_run.py", "exec"))
