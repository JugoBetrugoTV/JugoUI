--- **AceBucket-3.0** provides throttling of events that fire in bursts.
--
-- In WoW, it is common to have an event fire in bursts that are very close together
-- in time. For example, BAG_UPDATE fires after every single item in your bags is changed,
-- so swapping two items will fire two events, which for many purposes could be handled
-- just once.
--
-- AceBucket-3.0 helps throttle these events into a single callback.
--
-- **AceBucket-3.0** can be embedded into your addon, either explicitly by calling AceBucket:Embed(MyAddon) or by
-- specifying it as an embedded library in your AceAddon. All functions will be available on your addon object
-- and can be accessed directly, without having to explicitly call AceBucket itself.
-- It is recommended to embed AceBucket, otherwise you'll have to specify a custom `self` on all calls you
-- make into AceBucket.
-- @class file
-- @name AceBucket-3.0
-- @release $Id: AceBucket-3.0.lua 1284 2022-09-25 09:15:30Z nevcairiel $

local MAJOR, MINOR = "AceBucket-3.0", 4
local AceBucket, oldminor = LibStub:NewLibrary(MAJOR, MINOR)

if not AceBucket then return end

local AceEvent = LibStub("AceEvent-3.0", true)
local AceTimer = LibStub("AceTimer-3.0", true)

AceBucket.buckets = AceBucket.buckets or {}
AceBucket.embeds = AceBucket.embeds or {}

-- Lua APIs
local tinsert, tremove = table.insert, table.remove
local type, next, pairs, unpack = type, next, pairs, unpack
local error, assert = error, assert

-- Local data
local bucketCache = setmetatable({}, {__mode = "k"})

-- AceBucket:RegisterBucketEvent(event, interval, callback)
-- event (string or table) - either a single event name (string), or a table of events
-- interval (number) - Throttle time in seconds
-- callback (function or string) - callback for the bucket event
--
-- Registers a bucketed event. The callback will be called after no more
-- events have fired for the given period of time (interval).
function AceBucket:RegisterBucketEvent(event, interval, callback)
	if not callback then
		if type(event) == "string" then
			callback = event
		else
			error("Usage: RegisterBucketEvent(event, interval, callback): 'callback' - expected a string or function, got nil", 2)
		end
	end

	if not AceEvent then
		error("AceBucket requires AceEvent-3.0", 2)
	end
	if not AceTimer then
		error("AceBucket requires AceTimer-3.0", 2)
	end

	if type(event) == "table" then
		for i = 1, #event do
			self:RegisterBucketEvent(event[i], interval, callback)
		end
		return
	end

	local buckets = AceBucket.buckets
	if not buckets[self] then
		buckets[self] = {}
	end

	local bucket = {
		callback = callback,
		interval = interval,
		received = {},
	}

	AceEvent.RegisterEvent(self, event, function(_, ...)
		local now = GetTime()
		tinsert(bucket.received, {...})

		if bucket.timer then
			AceTimer.CancelTimer(self, bucket.timer)
		end

		bucket.timer = AceTimer.ScheduleTimer(self, function()
			local received = bucket.received
			bucket.received = {}
			bucket.timer = nil

			if type(bucket.callback) == "string" then
				self[bucket.callback](self, received)
			else
				bucket.callback(received)
			end
		end, interval)
	end)

	buckets[self][event] = bucket
	return true
end

-- AceBucket:RegisterBucketMessage(message, interval, callback)
-- message (string or table) - either a single message name (string), or a table of messages
-- interval (number) - Throttle time in seconds
-- callback (function or string) - callback for the bucket message
--
-- Same as RegisterBucketEvent, but for messages sent via AceEvent's SendMessage.
function AceBucket:RegisterBucketMessage(message, interval, callback)
	if not callback then
		if type(message) == "string" then
			callback = message
		else
			error("Usage: RegisterBucketMessage(message, interval, callback): 'callback' - expected a string or function, got nil", 2)
		end
	end

	if not AceEvent then
		error("AceBucket requires AceEvent-3.0", 2)
	end
	if not AceTimer then
		error("AceBucket requires AceTimer-3.0", 2)
	end

	if type(message) == "table" then
		for i = 1, #message do
			self:RegisterBucketMessage(message[i], interval, callback)
		end
		return
	end

	local buckets = AceBucket.buckets
	if not buckets[self] then
		buckets[self] = {}
	end

	local bucket = {
		callback = callback,
		interval = interval,
		received = {},
	}

	AceEvent.RegisterMessage(self, message, function(_, ...)
		local now = GetTime()
		tinsert(bucket.received, {...})

		if bucket.timer then
			AceTimer.CancelTimer(self, bucket.timer)
		end

		bucket.timer = AceTimer.ScheduleTimer(self, function()
			local received = bucket.received
			bucket.received = {}
			bucket.timer = nil

			if type(bucket.callback) == "string" then
				self[bucket.callback](self, received)
			else
				bucket.callback(received)
			end
		end, interval)
	end)

	buckets[self]["msg:" .. message] = bucket
	return true
end

-- AceBucket:UnregisterBucket(bucket)
-- bucket (string) - Event/Message name to unregister
--
-- Unregisters a previously registered bucket.
function AceBucket:UnregisterBucket(bucket)
	local buckets = AceBucket.buckets[self]
	if buckets and buckets[bucket] then
		local data = buckets[bucket]
		if data.timer then
			AceTimer.CancelTimer(self, data.timer)
		end
		if bucket:find("^msg:") then
			AceEvent.UnregisterMessage(self, bucket:sub(5))
		else
			AceEvent.UnregisterEvent(self, bucket)
		end
		buckets[bucket] = nil
		return true
	end
	return false
end

-- AceBucket:UnregisterAllBuckets()
--
-- Unregisters all buckets for the current addon.
function AceBucket:UnregisterAllBuckets()
	local buckets = AceBucket.buckets[self]
	if buckets then
		for bucket in pairs(buckets) do
			self:UnregisterBucket(bucket)
		end
	end
end

-- AceBucket:Embed(target)
-- target (object) - target object to embed AceBucket in
--
-- Embeds AceBucket into the target object making the functions from the mixins list available on target:..
function AceBucket:Embed(target)
	for _, v in pairs({"RegisterBucketEvent", "RegisterBucketMessage", "UnregisterBucket", "UnregisterAllBuckets"}) do
		target[v] = self[v]
	end
	self.embeds[target] = true
	return target
end

-- AceBucket:OnEmbedDisable(target)
-- target (object) - target object that is being disabled
--
-- Unregisters all buckets when the target disables.
function AceBucket:OnEmbedDisable(target)
	target:UnregisterAllBuckets()
end

for addon in pairs(AceBucket.embeds) do
	AceBucket:Embed(addon)
end
