local HttpService = game:GetService("HttpService")
local DataStoreService = game:GetService("DataStoreService")
local baseurl = "https://egotripping.dev/ironserve/"

-- Define the DataStore we will use for caching scripts
local ScriptCacheStore = DataStoreService:GetDataStore("ZeusScriptCache")

local customLoadstring = require(script.fiu)

local conf = _G.config
local waits = 0
while not conf do
	if waits > 10 then
		error("timeout")
		return
	end
	waits += 1
	task.wait(0.4)
	conf = _G.config
end

local config = require(conf)
local currentVersion = config.version

if config["baseserveurl"] then
	baseurl = config["baseserveurl"]
end

-- The new version check endpoint
local VERSIONS_URL = baseurl .. "versions"

-- Base64 Encoder & Decoder
local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local function to_base64(data)
	return (
		(data:gsub(".", function(x)
			local r, b_val = "", x:byte()
			for i = 8, 1, -1 do
				r = r .. (b_val % 2 ^ i - b_val % 2 ^ (i - 1) > 0 and "1" or "0")
			end
			return r
		end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
			if #x < 6 then
				return ""
			end
			local c = 0
			for i = 1, 6 do
				c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0)
			end
			return b:sub(c + 1, c + 1)
		end) .. ({ "", "==", "=" })[#data % 3 + 1]
	)
end

local function from_base64(data)
	data = string.gsub(data, "[^" .. b .. "=]", "")
	return (
		data:gsub(".", function(x)
			if x == "=" then
				return ""
			end
			local r, f = "", (b:find(x) - 1)
			for i = 6, 1, -1 do
				r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0")
			end
			return r
		end):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
			if #x ~= 8 then
				return ""
			end
			local c = 0
			for i = 1, 8 do
				c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0)
			end
			return string.char(c)
		end)
	)
end

-- 1. Fetch and Parse Version Data
local successVersions, versionsDataRaw = pcall(function()
	return HttpService:GetAsync(VERSIONS_URL)
end)

local isDeprecated = false
local isOutOfDate = false

if successVersions and versionsDataRaw then
	local successDecode, versionsData = pcall(function()
		return HttpService:JSONDecode(versionsDataRaw)
	end)

	if successDecode then
		-- Check if deprecated
		if versionsData.deprecated then
			for _, depVer in ipairs(versionsData.deprecated) do
				if depVer == currentVersion then
					isDeprecated = true
					break
				end
			end
		end

		-- Check if out of date
		if not isDeprecated and currentVersion ~= versionsData.current then
			isOutOfDate = true
			warn("-[[ZC:remote]]- Version is out of date! Version: " .. tostring(currentVersion))
		end
	end
else
	warn("-[[ZC:remote]]- Failed to fetch version data.")
end

local encodedClientCode = ""

-- 2. Execute based on Version Status
if isDeprecated then
	warn("-[[ZC:remote]]- Version " .. tostring(currentVersion) .. " is deprecated.")

	local loadedFromCache = false

	if config.cacheversion then
		warn("-[[ZC:remote]]- Attempting to load deprecated version from DataStore cache...")
		local cachedData = ScriptCacheStore:GetAsync(tostring(currentVersion))
		print(cachedData)
		if cachedData and cachedData.serverCode and cachedData.clientCode then
			loadedFromCache = true
			warn("-[[ZC:remote]]- Successfully pulled scripts from cache.")

			-- Decode and Run Cached Server Code
			local decodedServerCode = from_base64(cachedData.serverCode)
			local func, err = customLoadstring.luau_load(decodedServerCode, getfenv())
			if func then
				coroutine.wrap(func)()
				warn("-[[ZC:remote]]- Cached zeusserver.lua ran")
			else
				warn("-[[ZC:remote]]- Cached zeusserver.lua failed to run, using backup script")
				customLoadstring.luau_load(script:WaitForChild("backup").Value, getfenv())()
			end

			-- Client code is already stored in Base64, pass it directly
			encodedClientCode = cachedData.clientCode
		end
	end

	if not loadedFromCache then
		warn("-[[ZC:remote]]- Aborting fetch. No valid cache found.")
		encodedClientCode = "deprecated"
	end
else
	local SERVER_URL = baseurl .. currentVersion .. "/zeusserver.lua"
	local CLIENT_URL = baseurl .. currentVersion .. "/zeusclient.lua"

	-- Fetch Server Code
	local successServer, serverCode = pcall(function()
		return HttpService:GetAsync(SERVER_URL)
	end)

	if successServer and serverCode then
		local func, err = customLoadstring.luau_load(serverCode, getfenv())
		if func then
			coroutine.wrap(func)()
			--      func()
			warn("-[[ZC:remote]]- zeusserver.lua ran")
		else
			warn("-[[ZC:remote]]- zeusserver.lua fetch failed, running on backup script")
			customLoadstring.luau_load(script:WaitForChild("backup").Value, getfenv())()
		end
	else
		print("Fetch Error: " .. tostring(serverCode))
	end

	-- Fetch Client Code
	local successClient, clientCode = pcall(function()
		return HttpService:GetAsync(CLIENT_URL)
	end)

	if successClient and clientCode then
		encodedClientCode = to_base64(clientCode)
	end

	-- CACHE LOGIC: Save the fetched code to DataStore encoded in Base64
	if config.cacheversion and successServer and serverCode and successClient and clientCode then
		local successCacheSave, errCacheSave = pcall(function()
			ScriptCacheStore:SetAsync(tostring(currentVersion), {
				serverCode = to_base64(serverCode),
				clientCode = encodedClientCode, -- Reusing the variable we just encoded above
			})
		end)

		if successCacheSave then
			warn("-[[ZC:remote]]- Version " .. tostring(currentVersion) .. " cached safely in Base64 to DataStore.")
		else
			warn("-[[ZC:remote]]- Failed to cache to DataStore: " .. tostring(errCacheSave))
		end
	end
end

-- 3. Expose to Client
task.wait(1)
local fetchRemote = _G.fetch

if fetchRemote then
	fetchRemote.OnServerInvoke = function(player)
		--local hash, dig = require(game.ReplicatedStorage.SHA256)(buffer.fromstring(encodedClientCode))
		return encodedClientCode, isOutOfDate
	end
else
	warn("-[[ZC:remote]]- fetchRemote not found in _G!")
end
