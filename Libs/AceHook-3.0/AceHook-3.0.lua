--- AceHook-3.0 provides hooking functions.
-- @class file
-- @name AceHook-3.0

local MAJOR, MINOR = "AceHook-3.0", 9
local AceHook = LibStub:NewLibrary(MAJOR, MINOR)

if not AceHook then return end

AceHook.embeds = AceHook.embeds or {}
AceHook.hooks = AceHook.hooks or {}

local _G = _G
local pairs, type, tostring = pairs, type, tostring
local rawset, rawget = rawset, rawget
local error = error
local issecurevariable = issecurevariable
local hooksecurefunc = hooksecurefunc

local function createHookScript(self, frame, script, handler)
    local orig = frame:GetScript(script)
    if type(handler) == "string" then
        if orig then
            frame:SetScript(script, function(f, ...)
                if self.hooks[frame] and self.hooks[frame][script] then
                    return self[handler](self, f, ...)
                else
                    return orig(f, ...)
                end
            end)
        else
            frame:SetScript(script, function(f, ...)
                if self.hooks[frame] and self.hooks[frame][script] then
                    return self[handler](self, f, ...)
                end
            end)
        end
    else
        if orig then
            frame:SetScript(script, function(f, ...)
                if self.hooks[frame] and self.hooks[frame][script] then
                    return handler(f, ...)
                else
                    return orig(f, ...)
                end
            end)
        else
            frame:SetScript(script, function(f, ...)
                if self.hooks[frame] and self.hooks[frame][script] then
                    return handler(f, ...)
                end
            end)
        end
    end
    return orig
end

local function createSecureHook(self, obj, method, handler, script)
    local orig
    if script then
        orig = obj:GetScript(method) or function() end
    else
        orig = obj[method]
    end

    self.hooks[obj] = self.hooks[obj] or {}
    self.hooks[obj][method] = orig

    if type(handler) == "string" then
        if script then
            obj:HookScript(method, function(...) self[handler](self, ...) end)
        else
            hooksecurefunc(obj, method, function(...) self[handler](self, ...) end)
        end
    else
        if script then
            obj:HookScript(method, handler)
        else
            hooksecurefunc(obj, method, handler)
        end
    end
end

--- Hook a function.
-- @param obj The object to hook (optional, defaults to _G)
-- @param method The method to hook
-- @param handler The handler function or method name
function AceHook:Hook(obj, method, handler)
    if type(obj) == "string" then
        handler = method
        method = obj
        obj = _G
    end

    if handler == nil then handler = method end

    if not obj[method] then
        error(("Usage: Hook(object, method, handler): 'method' - '%s' does not exist."):format(tostring(method)), 2)
    end

    self.hooks[obj] = self.hooks[obj] or {}

    local orig = obj[method]
    self.hooks[obj][method] = orig

    if type(handler) == "string" then
        obj[method] = function(...)
            return self[handler](self, ...)
        end
    else
        obj[method] = function(...)
            return handler(...)
        end
    end

    return orig
end

--- SecureHook a function.
-- @param obj The object to hook (optional, defaults to _G)
-- @param method The method to hook
-- @param handler The handler function or method name
function AceHook:SecureHook(obj, method, handler)
    if type(obj) == "string" then
        handler = method
        method = obj
        obj = _G
    end

    if handler == nil then handler = method end

    self.hooks[obj] = self.hooks[obj] or {}
    self.hooks[obj][method] = obj[method] or true

    if type(handler) == "string" then
        hooksecurefunc(obj, method, function(...) self[handler](self, ...) end)
    else
        hooksecurefunc(obj, method, handler)
    end
end

--- Hook a script.
-- @param frame The frame to hook
-- @param script The script to hook
-- @param handler The handler function or method name
function AceHook:HookScript(frame, script, handler)
    if handler == nil then handler = script end
    self.hooks[frame] = self.hooks[frame] or {}
    self.hooks[frame][script] = createHookScript(self, frame, script, handler)
end

--- SecureHookScript a script.
-- @param frame The frame to hook
-- @param script The script to hook
-- @param handler The handler function or method name
function AceHook:SecureHookScript(frame, script, handler)
    if handler == nil then handler = script end
    createSecureHook(self, frame, script, handler, true)
end

--- Raw hook (pre-hook).
-- @param obj The object to hook (optional, defaults to _G)
-- @param method The method to hook
-- @param handler The handler function or method name
function AceHook:RawHook(obj, method, handler)
    if type(obj) == "string" then
        handler = method
        method = obj
        obj = _G
    end

    if handler == nil then handler = method end

    if not obj[method] then
        error(("Usage: RawHook(object, method, handler): 'method' - '%s' does not exist."):format(tostring(method)), 2)
    end

    self.hooks[obj] = self.hooks[obj] or {}

    local orig = obj[method]
    self.hooks[obj][method] = orig

    if type(handler) == "string" then
        obj[method] = function(...)
            return self[handler](self, ...)
        end
    else
        obj[method] = handler
    end

    return orig
end

--- Unhook a function.
-- @param obj The object to unhook (optional)
-- @param method The method to unhook
function AceHook:Unhook(obj, method)
    if type(obj) == "string" then
        method = obj
        obj = _G
    end

    if self.hooks[obj] and self.hooks[obj][method] then
        if type(self.hooks[obj][method]) == "function" then
            obj[method] = self.hooks[obj][method]
        end
        self.hooks[obj][method] = nil
    end
end

--- Unhook all hooks.
function AceHook:UnhookAll()
    for obj, hooks in pairs(self.hooks) do
        for method, orig in pairs(hooks) do
            if type(orig) == "function" then
                obj[method] = orig
            end
        end
    end
    self.hooks = {}
end

--- Check if a function is hooked.
-- @param obj The object to check (optional)
-- @param method The method to check
function AceHook:IsHooked(obj, method)
    if type(obj) == "string" then
        method = obj
        obj = _G
    end
    return self.hooks[obj] and self.hooks[obj][method] and true or false
end

--- Embed AceHook into a target object.
-- @param target The target object
function AceHook:Embed(target)
    for _, method in pairs({"Hook", "SecureHook", "HookScript", "SecureHookScript", "RawHook", "Unhook", "UnhookAll", "IsHooked"}) do
        target[method] = self[method]
    end
    target.hooks = target.hooks or {}
    self.embeds[target] = true
    return target
end

for target, _ in pairs(AceHook.embeds) do
    AceHook:Embed(target)
end
