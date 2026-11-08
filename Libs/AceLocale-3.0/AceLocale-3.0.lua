--- **AceLocale-3.0** manages localization in addons, allowing for multiple locale to be registered with fallback to the base locale for untranslated strings.
-- @class file
-- @name AceLocale-3.0
-- @release $Id: AceLocale-3.0.lua 1284 2022-09-25 09:15:30Z nevcairiel $
local MAJOR,MINOR = "AceLocale-3.0", 6

local AceLocale, oldminor = LibStub:NewLibrary(MAJOR, MINOR)
if not AceLocale then return end

-- Lua APIs
local assert, tostring, error = assert, tostring, error
local getmetatable, setmetatable, rawset, rawget = getmetatable, setmetatable, rawset, rawget

-- Global vars/functions that we don't upvalue since they might get hooked, or upgraded
-- List them here for Conditions/Mikk's FindGlobals script
-- GLOBALS: GAME_LOCALE, GetLocale

local gameLocale = GetLocale()
if gameLocale == "enGB" then
	gameLocale = "enUS"
end

AceLocale.apps = AceLocale.apps or {}
AceLocale.appnames = AceLocale.appnames or {}

-- This metatable is used on all tables returned from GetLocale
local readmeta = {
	__index = function(self, key)
		rawset(self, key, key)
		return key
	end
}

-- This metatable is used on all tables returned from GetLocale if the silent flag is set to true
local readmetaaliased = {
	__index = function(self, key)
		return rawget(self, key) or key
	end
}

-- Remember the locale table being registered right now (it gets set by :NewLocale())
-- NOTE: Do never try to register 2 locales at once and mix their declerations.
local registering

-- local assert false function
local assertaliased

-- This metatable proxy is used when registering non-default locales
local writeproxy = setmetatable({}, {
	__newindex = function(self, key, value)
		rawset(registering, key, value == true and key or value)
	end,
	__index = function(self, key)
		if assertaliased then
			return rawget(registering, key)
		else
			if not rawget(registering, key) then
				error("Locale key '"..tostring(key).."' was not found", 2)
			end
			return rawget(registering, key)
		end
	end
})

-- This metatable proxy is used when registering the default locale.
-- It refuses to overwrite existing values
local writedefaultproxy = setmetatable({}, {
	__newindex = function(self, key, value)
		if not rawget(registering, key) then
			rawset(registering, key, value == true and key or value)
		end
	end,
	__index = function(self, key)
		if assertaliased then
			return rawget(registering, key)
		else
			if not rawget(registering, key) then
				error("Locale key '"..tostring(key).."' was not found", 2)
			end
			return rawget(registering, key)
		end
	end
})

--- Register a new locale (or extend an existing one) for the specified application.
-- :NewLocale will return a table you can fill your locale into, or nil if the locale isn't needed for the players
-- game locale.
-- @paramsig application, locale[, isDefault[, silent]]
-- @param application Unique name of addon / module
-- @param locale Name of the locale to register, e.g. "enUS", "deDE", etc.
-- @param isDefault If this is the default locale being registered (your addon is written in this locale, English usually)
-- @param silent If true, the locale will not issue warnings for missing keys. Must be set on the first locale registered. If set to "raw", nils will be returned for unknown keys (no metatable used).
-- @usage
-- -- enUS.lua
-- local L = LibStub("AceLocale-3.0"):NewLocale("TestLocale", "enUS", true)
-- L["string1"] = true
--
-- -- move into a different file, e.g. deDE.lua
-- local L = LibStub("AceLocale-3.0"):NewLocale("TestLocale", "deDE")
-- if not L then return end
-- L["string1"] = "Zeichenkette1"
-- @return Locale Table to add localizations to, or nil if the locale is not needed.
function AceLocale:NewLocale(application, locale, isDefault, silent)
	-- GAME_LOCALE allows translators to test translations of addons without having that
	-- having that locale installed. This is needed since not all locales are available
	-- under all game versions, thus testing localizations is difficult.
	local gameLocale = GAME_LOCALE or gameLocale

	if silent and type(silent) ~= "boolean" and silent ~= "raw" then
		error("Usage: NewLocale(application, locale[, isDefault[, silent]]): 'silent' - boolean or \"raw\" expected.", 2)
	end
	if not self.apps[application] then
		self.apps[application] = {}
		self.appnames[application] = application
	end
	if locale ~= gameLocale and not isDefault then
		return
	end
	registering = self.apps[application]
	assertaliased = silent
	if isDefault then
		return writedefaultproxy
	end
	return writeproxy
end

--- Returns localizations for the current locale (or default locale if translations are missing).
-- Errors if nothing is registered (spank developer, not player).
-- @param application Unique name of addon / module
-- @param silent If true, the locale is optional, silently return nil if it's not found (defaults to false, optional)
-- @return The locale table for the current language.
function AceLocale:GetLocale(application, silent)
	if not silent and not self.apps[application] then
		error("Usage: GetLocale(application[, silent]): 'application' - No locales registered for '"..tostring(application).."'", 2)
	end
	local app = self.apps[application]
	if app then
		if getmetatable(app) == nil then
			if app._silent_ then
				setmetatable(app, readmetaaliased)
			else
				setmetatable(app, readmeta)
			end
		end
	end
	return app
end
