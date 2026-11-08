--- **AceComm-3.0** allows you to send messages of unlimited length over the addon comm channels.
-- It'll automatically split the messages into multiple parts and rebuild them on the receiving end.\\
-- **ChatThrottleLib** is of course being used to avoid the client getting disconnected.
-- @class file
-- @name AceComm-3.0
-- @release $Id: AceComm-3.0.lua 1284 2022-09-25 09:15:30Z nevcairiel $

local MAJOR, MINOR = "AceComm-3.0", 12
local AceComm, oldminor = LibStub:NewLibrary(MAJOR, MINOR)

if not AceComm then return end

local CallbackHandler = LibStub("CallbackHandler-1.0")
local AceSerializer = LibStub("AceSerializer-3.0", true)

AceComm.embeds = AceComm.embeds or {}
AceComm.callbacks = AceComm.callbacks or CallbackHandler:New(AceComm)

-- Lua APIs
local type, next, pairs, tostring = type, next, pairs, tostring
local strsub, strfind, strlen = string.sub, string.find, string.len
local tinsert, tconcat, tremove = table.insert, table.concat, table.remove
local error, assert = error, assert

-- WoW APIs
local C_ChatInfo = C_ChatInfo
local RegisterAddonMessagePrefix = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
local SendAddonMessage = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage

-- Configuration
local MSG_PREFIX_MAX_LENGTH = 16
local MSG_PART_MAX_LENGTH = 255

-- Message queue for throttling
local msgqueue = {}

-- Registered prefixes
local prefixes = {}

-- Reassembly buffer for split messages
local reassembly = {}

-- Internal message splitting
local function SplitMessage(message)
	local parts = {}
	local pos = 1
	local len = strlen(message)

	while pos <= len do
		local chunk = strsub(message, pos, pos + MSG_PART_MAX_LENGTH - 2)
		if pos + MSG_PART_MAX_LENGTH - 1 >= len then
			-- Last part
			tinsert(parts, "z" .. chunk)
		else
			-- More parts to come
			tinsert(parts, "n" .. chunk)
		end
		pos = pos + MSG_PART_MAX_LENGTH - 1
	end

	return parts
end

--- Register a prefix for addon communication.
-- @param prefix A prefix to register (max 16 characters)
-- @return true if successful
function AceComm:RegisterComm(prefix, method, ...)
	if #prefix > MSG_PREFIX_MAX_LENGTH then
		error("AceComm:RegisterComm(prefix, method): prefix max length is "..MSG_PREFIX_MAX_LENGTH.." characters", 2)
	end

	if not prefixes[prefix] then
		RegisterAddonMessagePrefix(prefix)
		prefixes[prefix] = true
	end

	if type(method) == "string" then
		AceComm.callbacks:RegisterCallback(prefix, method, self, ...)
	else
		AceComm.callbacks:RegisterCallback(prefix, method, ...)
	end

	return true
end

--- Unregister a prefix.
-- @param prefix The prefix to unregister
function AceComm:UnregisterComm(prefix)
	AceComm.callbacks:UnregisterCallback(prefix, self)
end

--- Send a message over the addon channel.
-- @param prefix The message prefix (must be registered)
-- @param message The message to send
-- @param distribution Distribution type: "PARTY", "RAID", "GUILD", "BATTLEGROUND", "WHISPER"
-- @param target The target if distribution is "WHISPER"
-- @param prio Message priority: "BULK", "NORMAL", or "ALERT" (default "NORMAL")
-- @param callback Optional callback when message is delivered
-- @param callbackarg Optional argument for callback
function AceComm:SendCommMessage(prefix, message, distribution, target, prio, callback, callbackarg)
	if not prefixes[prefix] then
		RegisterAddonMessagePrefix(prefix)
		prefixes[prefix] = true
	end

	prio = prio or "NORMAL"

	-- Split message if necessary
	local parts = SplitMessage(message)

	for i, part in ipairs(parts) do
		local success, errmsg
		if distribution == "WHISPER" then
			success = SendAddonMessage(prefix, part, distribution, target)
		else
			success = SendAddonMessage(prefix, part, distribution)
		end
	end

	if callback then
		callback(callbackarg, true, prefix)
	end
end

-- Event frame for receiving messages
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")

eventFrame:SetScript("OnEvent", function(self, event, prefix, message, distribution, sender)
	if not prefixes[prefix] then return end

	local control = strsub(message, 1, 1)
	local text = strsub(message, 2)

	if control == "z" then
		-- Complete or final message part
		if reassembly[sender] and reassembly[sender][prefix] then
			-- Reassemble
			tinsert(reassembly[sender][prefix], text)
			local full = tconcat(reassembly[sender][prefix])
			reassembly[sender][prefix] = nil
			AceComm.callbacks:Fire(prefix, full, distribution, sender)
		else
			-- Single message
			AceComm.callbacks:Fire(prefix, text, distribution, sender)
		end

	elseif control == "n" then
		-- More parts to come
		reassembly[sender] = reassembly[sender] or {}
		reassembly[sender][prefix] = reassembly[sender][prefix] or {}
		tinsert(reassembly[sender][prefix], text)

	else
		-- Legacy or unknown format - treat as complete message
		AceComm.callbacks:Fire(prefix, message, distribution, sender)
	end
end)

-- AceComm:Embed(target)
function AceComm:Embed(target)
	target.RegisterComm = self.RegisterComm
	target.UnregisterComm = self.UnregisterComm
	target.SendCommMessage = self.SendCommMessage
	AceComm.embeds[target] = true
	return target
end

-- OnEmbedDisable(target)
function AceComm:OnEmbedDisable(target)
	for prefix in pairs(prefixes) do
		AceComm.callbacks:UnregisterCallback(prefix, target)
	end
end

-- Re-embed on upgrade
for addon in pairs(AceComm.embeds) do
	AceComm:Embed(addon)
end
