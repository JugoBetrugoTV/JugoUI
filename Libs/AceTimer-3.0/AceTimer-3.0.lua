--- **AceTimer-3.0** provides a central facility for registering timers.
-- AceTimer supports one-shot timers and repeating timers. All timers are stored in an efficient
-- data structure that allows easy dispatching and management.
--
-- **AceTimer-3.0** can be embedded into your addon, either explicitly by calling AceTimer:Embed(MyAddon) or by
-- specifying it as an embedded library in your AceAddon. All functions will be available on your addon object
-- and can be accessed directly, without having to explicitly call AceTimer itself.\\
-- It is recommended to embed AceTimer, otherwise you'll have to specify a custom `self` on all calls you
-- make into AceTimer.
-- @class file
-- @name AceTimer-3.0
-- @release $Id: AceTimer-3.0.lua 1284 2022-09-25 09:15:30Z nevcairiel $

local MAJOR, MINOR = "AceTimer-3.0", 17
local AceTimer, oldminor = LibStub:NewLibrary(MAJOR, MINOR)

if not AceTimer then return end

AceTimer.activeTimers = AceTimer.activeTimers or {}
local activeTimers = AceTimer.activeTimers

-- Lua APIs
local type, unpack, next, error, select = type, unpack, next, error, select

-- WoW APIs
local GetTime = GetTime

local function new(self, loop, func, delay, ...)
	if delay < 0.01 then
		delay = 0.01
	end

	local timer = {
		object = self,
		func = func,
		looping = loop,
		argsCount = select("#", ...),
		delay = delay,
		ends = GetTime() + delay,
		...
	}

	activeTimers[timer] = timer
	return timer
end

local function OnFinished(handle)
	local timer = activeTimers[handle]
	if timer then
		if timer.looping then
			timer.ends = GetTime() + timer.delay
		else
			activeTimers[handle] = nil
		end

		if type(timer.func) == "string" then
			timer.object[timer.func](timer.object, unpack(timer, 1, timer.argsCount))
		else
			timer.func(unpack(timer, 1, timer.argsCount))
		end
	end
end

-- WoW 10.0 compatible timer handling
local timerFrame = CreateFrame("Frame")
local lastUpdate = 0

timerFrame:SetScript("OnUpdate", function(self, elapsed)
	lastUpdate = lastUpdate + elapsed
	if lastUpdate < 0.01 then return end
	lastUpdate = 0

	local now = GetTime()
	for handle, timer in next, activeTimers do
		if timer.ends <= now then
			OnFinished(handle)
		end
	end
end)

--- Schedule a new one-shot timer.
-- The timer will fire once in `delay` seconds, unless canceled before.
-- @param callback Callback function for the timer pulse (funcref or method name).
-- @param delay Delay for the timer, in seconds.
-- @param ... An optional, unlimited amount of arguments to pass to the callback function.
-- @usage
-- MyAddOn = LibStub("AceAddon-3.0"):NewAddon("MyAddOn", "AceTimer-3.0")
--
-- function MyAddOn:OnEnable()
--   self:ScheduleTimer("TimerFeedback", 5)
-- end
--
-- function MyAddOn:TimerFeedback()
--   print("5 seconds passed")
-- end
function AceTimer:ScheduleTimer(callback, delay, ...)
	if not callback or not delay then
		error(MAJOR..": ScheduleTimer(callback, delay, args...): 'callback' and 'delay' must have set values.", 2)
	end
	if type(callback) == "string" then
		if type(self) ~= "table" then
			error(MAJOR..": ScheduleTimer(callback, delay, args...): 'self' - Loss of selfhood.", 2)
		elseif not self[callback] then
			error(MAJOR..": ScheduleTimer(callback, delay, args...): Tried to register '"..callback.."' as the callback, but it doesn't exist in the module.", 2)
		end
	end
	return new(self, nil, callback, delay, ...)
end

--- Schedule a repeating timer.
-- The timer will fire every `delay` seconds, until canceled.
-- @param callback Callback function for the timer pulse (funcref or method name).
-- @param delay Delay for the timer, in seconds.
-- @param ... An optional, unlimited amount of arguments to pass to the callback function.
-- @usage
-- MyAddOn = LibStub("AceAddon-3.0"):NewAddon("MyAddOn", "AceTimer-3.0")
--
-- function MyAddOn:OnEnable()
--   self.timerCount = 0
--   self.testTimer = self:ScheduleRepeatingTimer("TimerFeedback", 5)
-- end
--
-- function MyAddOn:TimerFeedback()
--   self.timerCount = self.timerCount + 1
--   print(("%d seconds passed"):format(5 * self.timerCount))
--   -- run 30 seconds in total
--   if self.timerCount == 6 then
--     self:CancelTimer(self.testTimer)
--   end
-- end
function AceTimer:ScheduleRepeatingTimer(callback, delay, ...)
	if not callback or not delay then
		error(MAJOR..": ScheduleRepeatingTimer(callback, delay, args...): 'callback' and 'delay' must have set values.", 2)
	end
	if type(callback) == "string" then
		if type(self) ~= "table" then
			error(MAJOR..": ScheduleRepeatingTimer(callback, delay, args...): 'self' - Loss of selfhood.", 2)
		elseif not self[callback] then
			error(MAJOR..": ScheduleRepeatingTimer(callback, delay, args...): Tried to register '"..callback.."' as the callback, but it doesn't exist in the module.", 2)
		end
	end
	return new(self, true, callback, delay, ...)
end

--- Cancels a timer with the given handle, registered by the same addon object as used for `:ScheduleTimer`
-- Both one-shot and repeating timers can be canceled with this function, as long as the `handle` is valid
-- and the timer has not fired yet or was canceled before.
-- @param handle The handle of the timer, as returned by `:ScheduleTimer` or `:ScheduleRepeatingTimer`
-- @param silent If true, no error is raised if the timer handle is invalid (expired or already canceled)
-- @return True if the timer was successfully cancelled.
function AceTimer:CancelTimer(handle, silent)
	if not handle then return false end
	if type(handle) ~= "table" then
		if not silent then
			error(MAJOR..": CancelTimer(handle): 'handle' - expected a valid timer handle, got '"..type(handle).."'.", 2)
		end
		return false
	end
	if not activeTimers[handle] then
		if not silent then
			error(MAJOR..": CancelTimer(handle): the given timer is already cancelled or has expired.", 2)
		end
		return false
	end
	activeTimers[handle] = nil
	return true
end

--- Cancels all timers registered to the current addon object ('self')
function AceTimer:CancelAllTimers()
	for handle, timer in next, activeTimers do
		if timer.object == self then
			activeTimers[handle] = nil
		end
	end
end

--- Returns the time left for a timer with the given handle, registered by the current addon object ('self').
-- This function will raise a warning when the handle is invalid, but not cancel the timer.
-- @param handle The handle of the timer, as returned by `:ScheduleTimer` or `:ScheduleRepeatingTimer`
-- @return The time left on the timer, or false if the handle is invalid.
function AceTimer:TimeLeft(handle)
	if not handle then return false end
	if type(handle) ~= "table" then
		return false
	end
	local timer = activeTimers[handle]
	if not timer then
		return false
	end
	return timer.ends - GetTime()
end

-- AceTimer:Embed( target )
-- target (object) - target object to embed AceTimer in
--
-- Embeds AceTimer into the target object making the functions from the mixins list available on target:..
function AceTimer:Embed(target)
	for _, v in pairs({"ScheduleTimer", "ScheduleRepeatingTimer", "CancelTimer", "CancelAllTimers", "TimeLeft"}) do
		target[v] = self[v]
	end
	return target
end

-- AceTimer:OnEmbedDisable( target )
-- target (object) - target object that is being disabled
--
-- Cancels all timers when the target disables.
function AceTimer:OnEmbedDisable(target)
	target:CancelAllTimers()
end
