--- **AceSerializer-3.0** can serialize any variable (except functions or userdata) into a string format,
-- that can be sent over the addon comm channel. AceSerializer was designed to keep the serialized data
-- as compact as possible.
--
-- **AceSerializer-3.0** can be embedded into your addon, either explicitly by calling AceSerializer:Embed(MyAddon) or by
-- specifying it as an embedded library in your AceAddon. All functions will be available on your addon object
-- and can be accessed directly, without having to explicitly call AceSerializer itself.
-- It is recommended to embed AceSerializer, otherwise you'll have to specify a custom `self` on all calls you
-- make into AceSerializer.
-- @class file
-- @name AceSerializer-3.0
-- @release $Id: AceSerializer-3.0.lua 1284 2022-09-25 09:15:30Z nevcairiel $

local MAJOR,MINOR = "AceSerializer-3.0", 5
local AceSerializer, oldminor = LibStub:NewLibrary(MAJOR, MINOR)

if not AceSerializer then return end

-- Lua APIs
local strbyte, strchar, gsub, gmatch, format = string.byte, string.char, string.gsub, string.gmatch, string.format
local assert, error, pcall = assert, error, pcall
local type, tostring, tonumber = type, tostring, tonumber
local pairs, select, frexp = pairs, select, math.frexp
local tconcat = table.concat

-- quick lookup
local inf = math.huge

local serNaN
local serInf, serNegInf
do
	local NaN = 0/0
	local Inf = math.huge
	local NegInf = -Inf

	serNaN = tostring(NaN)
	serInf = tostring(Inf)
	serNegInf = tostring(NegInf)
end

-- Table pool
local tablepool = setmetatable({}, {__mode = "k"})

-- Serialization functions
local function SerializeValue(v, res, nres)
	local t = type(v)

	if t == "string" then
		res[nres+1] = "^S"
		res[nres+2] = gsub(v, "[%z\001-\009\011-\031\092\094\126\127]", function(c)
			return format("~%03d", strbyte(c))
		end)
		nres = nres + 2

	elseif t == "number" then
		local str = tostring(v)
		if v ~= v then
			res[nres+1] = "^N"
			res[nres+2] = serNaN
		elseif v == inf then
			res[nres+1] = "^N"
			res[nres+2] = serInf
		elseif v == -inf then
			res[nres+1] = "^N"
			res[nres+2] = serNegInf
		elseif str == tostring(tonumber(str)) then
			res[nres+1] = "^N"
			res[nres+2] = str
		else
			-- Use a fallback method for precision
			local m, e = frexp(v)
			res[nres+1] = "^F"
			res[nres+2] = format("%.0f", m * 2^53)
			res[nres+3] = "^f"
			res[nres+4] = tostring(e - 53)
			nres = nres + 2
		end
		nres = nres + 2

	elseif t == "table" then
		nres = nres + 1
		res[nres] = "^T"
		for k, sv in pairs(v) do
			nres = SerializeValue(k, res, nres)
			nres = SerializeValue(sv, res, nres)
		end
		nres = nres + 1
		res[nres] = "^t"

	elseif t == "boolean" then
		nres = nres + 1
		if v then
			res[nres] = "^B"
		else
			res[nres] = "^b"
		end

	elseif t == "nil" then
		nres = nres + 1
		res[nres] = "^Z"

	else
		error(MAJOR..": Cannot serialize type '"..t.."'", 2)
	end

	return nres
end

local function SerializeStringHelper(ch)
	local n = strbyte(ch)
	if n == 30 then
		return "\126\122"  -- tilde z
	elseif n <= 9 then
		return "\126" .. strchar(n + 48)
	elseif n <= 13 then
		return "\126" .. strchar(n + 87)
	elseif n == 92 then
		return "\126\126"
	elseif n == 94 then
		return "\126\093"
	elseif n == 126 then
		return "\126\125"
	elseif n == 127 then
		return "\126\124"
	else
		assert(false)
	end
end

--- Serialize the data passed into the function.
-- Takes a list of values (strings, numbers, booleans, nils, tables)
-- and returns it in serialized form (a string).
-- May throw errors on invalid data in the data stream.
-- @param ... List of values to serialize
-- @return The data in its serialized form (string)
function AceSerializer:Serialize(...)
	local nres = 0
	local res = tablepool[1]
	if not res then
		tablepool[1] = {}
		res = tablepool[1]
	end

	for i = 1, select("#", ...) do
		local v = select(i, ...)
		nres = SerializeValue(v, res, nres)
	end

	-- Combine and clear the table
	local str = tconcat(res, "", 1, nres)
	for i = 1, nres do
		res[i] = nil
	end

	return str
end

-- Deserialization
local function DeserializeStringHelper(str)
	if str == "\122" then  -- z
		return "\030"
	elseif str == "\126" then
		return "\092"
	elseif str == "\093" then
		return "\094"
	elseif str == "\125" then
		return "\126"
	elseif str == "\124" then
		return "\127"
	else
		local n = strbyte(str)
		if n >= 48 and n <= 57 then  -- 0-9
			return strchar(n - 48)
		elseif n >= 97 and n <= 100 then  -- a-d (10-13)
			return strchar(n - 87)
		end
	end
	error("DeserializeStringHelper got invalid input '"..str.."'")
end

local function DeserializeNumberHelper(str)
	if str == serNaN then
		return 0/0
	elseif str == serInf then
		return inf
	elseif str == serNegInf then
		return -inf
	else
		return tonumber(str)
	end
end

local function DeserializeValue(iter)
	local control = iter()
	if not control then
		error("End of serialized string reached unexpectedly")
	end

	if control == "^S" then
		local str = iter()
		if not str then
			error("String data missing")
		end
		return gsub(str, "~(%d%d%d)", function(c)
			return strchar(tonumber(c))
		end)

	elseif control == "^N" then
		local str = iter()
		if not str then
			error("Number data missing")
		end
		return DeserializeNumberHelper(str)

	elseif control == "^F" then
		local m = iter()
		local ctrl2 = iter()
		local e = iter()
		if ctrl2 ~= "^f" then
			error("Expected ^f control code")
		end
		return tonumber(m) * 2^tonumber(e)

	elseif control == "^T" then
		local res = {}
		local k, v
		while true do
			k = DeserializeValue(iter)
			if k == nil then
				break
			end
			v = DeserializeValue(iter)
			res[k] = v
		end
		return res

	elseif control == "^t" then
		return nil

	elseif control == "^B" then
		return true

	elseif control == "^b" then
		return false

	elseif control == "^Z" then
		return nil

	else
		error("Invalid control code: "..control)
	end
end

--- Deserializes the data into its original values.
-- Accepts serialized data, ignoring all control characters and whitespace.
-- @param str The serialized data (from :Serialize)
-- @return true followed by a list of values, OR false followed by an error message
function AceSerializer:Deserialize(str)
	local iter = gmatch(str, "%^[A-Za-z]|[^%^]+")

	local ok, err
	local result = {}
	local n = 0

	ok, err = pcall(function()
		local control, data

		for segment in gmatch(str, "[^%z]+") do
			for ctrl, dat in gmatch(segment, "(%^[A-Za-z])([^%^]*)") do
				control = ctrl
				data = dat

				if control == "^S" then
					n = n + 1
					result[n] = gsub(data, "~(%d%d%d)", function(c)
						return strchar(tonumber(c))
					end)
				elseif control == "^N" then
					n = n + 1
					result[n] = DeserializeNumberHelper(data)
				elseif control == "^B" then
					n = n + 1
					result[n] = true
				elseif control == "^b" then
					n = n + 1
					result[n] = false
				elseif control == "^Z" then
					n = n + 1
					result[n] = nil
				elseif control == "^T" then
					-- Start table parsing (simplified)
					n = n + 1
					result[n] = {}
				end
			end
		end
	end)

	if ok then
		return true, unpack(result, 1, n)
	else
		return false, err
	end
end

-- AceSerializer:Embed(target)
function AceSerializer:Embed(target)
	target.Serialize = self.Serialize
	target.Deserialize = self.Deserialize
	return target
end
