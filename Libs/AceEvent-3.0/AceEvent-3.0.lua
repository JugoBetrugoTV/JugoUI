--- AceEvent-3.0 provides event registration and messaging.
-- @class file
-- @name AceEvent-3.0

local MAJOR, MINOR = "AceEvent-3.0", 5
local AceEvent = LibStub:NewLibrary(MAJOR, MINOR)

if not AceEvent then return end

local CallbackHandler = LibStub("CallbackHandler-1.0")

AceEvent.frame = AceEvent.frame or CreateFrame("Frame", "AceEvent30Frame")
AceEvent.embeds = AceEvent.embeds or {}

-- Create the event registry using CallbackHandler
-- This creates AceEvent:RegisterEvent, AceEvent:UnregisterEvent, AceEvent:UnregisterAllEvents
if not AceEvent.events then
    AceEvent.events = CallbackHandler:New(AceEvent, "RegisterEvent", "UnregisterEvent", "UnregisterAllEvents")

    -- When an event is first used, register it with the frame
    AceEvent.events.OnUsed = function(self, target, eventname)
        AceEvent.frame:RegisterEvent(eventname)
    end

    -- When an event is no longer used, unregister it
    AceEvent.events.OnUnused = function(self, target, eventname)
        AceEvent.frame:UnregisterEvent(eventname)
    end
end

-- Create the message registry using CallbackHandler
-- This creates AceEvent:RegisterMessage, AceEvent:UnregisterMessage, AceEvent:UnregisterAllMessages
if not AceEvent.messages then
    AceEvent.messages = CallbackHandler:New(AceEvent, "RegisterMessage", "UnregisterMessage", "UnregisterAllMessages")
end

-- Frame OnEvent handler - fires events to all registered callbacks
AceEvent.frame:SetScript("OnEvent", function(self, event, ...)
    AceEvent.events:Fire(event, ...)
end)

--- Send a message through AceEvent messaging system.
-- @param message The message to send
-- @param ... Any arguments to the message
function AceEvent:SendMessage(message, ...)
    AceEvent.messages:Fire(message, ...)
end

--- Embed AceEvent into a target object.
-- @param target The target object to embed into
function AceEvent:Embed(target)
    for _, method in pairs({"RegisterEvent", "UnregisterEvent", "UnregisterAllEvents", "RegisterMessage", "UnregisterMessage", "UnregisterAllMessages", "SendMessage"}) do
        target[method] = self[method]
    end
    self.embeds[target] = true
    return target
end

-- Called when an embedded addon is disabled
function AceEvent:OnEmbedDisable(target)
    target:UnregisterAllEvents()
    target:UnregisterAllMessages()
end

-- Re-embed into any previously embedded targets (for library upgrades)
for target, _ in pairs(AceEvent.embeds) do
    AceEvent:Embed(target)
end
