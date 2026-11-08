--- AceConsole-3.0 provides registration facilities for slash commands.
-- @class file
-- @name AceConsole-3.0

local MAJOR, MINOR = "AceConsole-3.0", 8
local AceConsole = LibStub:NewLibrary(MAJOR, MINOR)

if not AceConsole then return end

AceConsole.embeds = AceConsole.embeds or {}
AceConsole.commands = AceConsole.commands or {}

local tmp = {}
local function ParseArgs(str)
    wipe(tmp)
    local word
    for s in string.gmatch(str, "%S+") do
        tinsert(tmp, s)
    end
    return unpack(tmp)
end

--- Print to the chat frame.
-- @param ... The values to print
function AceConsole:Print(...)
    local text = ""
    local n = select("#", ...)
    for i = 1, n do
        local v = select(i, ...)
        text = text .. (i > 1 and " " or "") .. tostring(v)
    end

    local name = self.baseName or self.name or "AceConsole"
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99" .. name .. "|r: " .. text)
end

--- Printf formatted print to the chat frame.
-- @param fmt The format string
-- @param ... Format arguments
function AceConsole:Printf(fmt, ...)
    local name = self.baseName or self.name or "AceConsole"
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99" .. name .. "|r: " .. string.format(fmt, ...))
end

--- Register a slash command.
-- @param command The slash command (without leading /)
-- @param func The handler function or method name
-- @param persist Whether to persist the command (default true)
function AceConsole:RegisterChatCommand(command, func, persist)
    if type(command) ~= "string" then error([[Usage: AceConsole:RegisterChatCommand("command", func): 'command' - expected a string]], 2) end

    if persist == nil then persist = true end

    if type(func) == "string" then
        local handler = self[func]
        if not handler then
            error(([[Usage: AceConsole:RegisterChatCommand("command", "method"): 'method' - method '%s' not found]]):format(func), 2)
        end
        func = function(input) handler(self, input) end
    end

    local name = "ACECONSOLE_" .. command:upper()

    if _G["SLASH_" .. name .. "1"] then
        -- Command already registered, just update the function
        SlashCmdList[name] = func
    else
        _G["SLASH_" .. name .. "1"] = "/" .. command:lower()
        SlashCmdList[name] = func
    end

    AceConsole.commands[command] = name
    return true
end

--- Unregister a slash command.
-- @param command The slash command to unregister
function AceConsole:UnregisterChatCommand(command)
    local name = AceConsole.commands[command]
    if name then
        SlashCmdList[name] = nil
        _G["SLASH_" .. name .. "1"] = nil
        AceConsole.commands[command] = nil
        return true
    end
    return false
end

--- Get an iterator for all registered commands.
function AceConsole:IterateChatCommands()
    return pairs(AceConsole.commands)
end

--- Embed AceConsole into a target object.
-- @param target The target object
function AceConsole:Embed(target)
    for _, method in pairs({"Print", "Printf", "RegisterChatCommand", "UnregisterChatCommand", "IterateChatCommands"}) do
        target[method] = self[method]
    end
    self.embeds[target] = true
    return target
end

for target, _ in pairs(AceConsole.embeds) do
    AceConsole:Embed(target)
end
