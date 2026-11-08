--- AceConfigCmd-3.0 provides slash command processing for AceConfig options.
-- @class file
-- @name AceConfigCmd-3.0

local MAJOR, MINOR = "AceConfigCmd-3.0", 15
local AceConfigCmd = LibStub:NewLibrary(MAJOR, MINOR)

if not AceConfigCmd then return end

local AceConfigRegistry = LibStub("AceConfigRegistry-3.0")

local function print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(msg)
end

local function ProcessCommand(appName, input)
    local options = AceConfigRegistry:GetOptionsTable(appName, "cmd")
    if not options then
        print("No options table registered for: " .. appName)
        return
    end

    if not input or input == "" then
        if options.args then
            print("Available commands for " .. appName .. ":")
            for name, option in pairs(options.args) do
                if type(option) == "table" and option.name then
                    print("  " .. name .. " - " .. (option.desc or option.name))
                end
            end
        end
        return
    end

    local args = {}
    for word in input:gmatch("%S+") do
        tinsert(args, word)
    end

    local cmd = tremove(args, 1)
    local option = options.args and options.args[cmd]

    if not option then
        print("Unknown command: " .. cmd)
        return
    end

    if option.type == "execute" then
        if option.func then
            option.func()
        end
    elseif option.type == "toggle" then
        if option.get and option.set then
            local current = option.get()
            option.set(not current)
            print(option.name .. ": " .. (not current and "enabled" or "disabled"))
        end
    elseif option.type == "input" then
        if option.set and args[1] then
            option.set(nil, table.concat(args, " "))
            print(option.name .. " set.")
        end
    end
end

--- Create a chat command handler for an options table.
-- @param appName The name of the addon
-- @param slashcmd The slash command (without the /)
function AceConfigCmd:CreateChatCommand(appName, slashcmd)
    local cmd = slashcmd:upper()
    _G["SLASH_" .. cmd .. "1"] = "/" .. slashcmd
    SlashCmdList[cmd] = function(input)
        ProcessCommand(appName, input)
    end
end

--- Handle a command for an options table.
-- @param appName The name of the addon
-- @param input The command input string
function AceConfigCmd:HandleCommand(appName, input)
    ProcessCommand(appName, input)
end
