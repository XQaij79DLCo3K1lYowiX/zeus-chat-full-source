wait(0.1)
local ep = require(_G.ep)

local brod = _G.brodcastRemote
local TextChatService = game:GetService("TextChatService")

local rec = _G.receiveRemote
local config = ep.loadconfig()

local chatted = _G.chatted
local color = require(_G.nameColorModule)
local bridge
local command
local relay = _G.relay

local bridgeEnabled = false
local commandEnabled = false

if game.ServerScriptService:FindFirstChild("zs_scripts") then
	bridge = require(game.ServerScriptService.zs_scripts.bridge["bridge module"])
	bridgeEnabled = true
end

if game.ServerStorage:FindFirstChild("command") then
	command = game.ServerStorage.command
	commandEnabled = true
end

local msg = game:GetService("MessagingService")
local HttpService = game:GetService("HttpService")

local ChatService = game:GetService("TextChatService")
local debug = false

local function log(message)
	if game:GetService("RunService"):IsStudio() and debug == true then
		print("[SERVER - CHAT] " .. message)
	end
end

local function filterMessage(message)
	local currentMessage = message
	local hasProfanity = false
	local attempts = 0
	local maxAttempts = 5

	while attempts < maxAttempts do
		local success, result = pcall(function()
			return HttpService:RequestAsync({
				Url = "https://vector.profanity.dev",
				Method = "POST",
				Headers = {
					["Content-Type"] = "application/json",
				},
				Body = HttpService:JSONEncode({
					message = currentMessage,
				}),
			})
		end)

		-- If the API fails mid-loop, return whatever we have filtered so far
		if not success or not result.Success then
			warn("Profanity API request failed or returned error code.")
			return currentMessage
		end

		local data = HttpService:JSONDecode(result.Body)

		-- If the message comes back clean, break the loop
		if not data.isProfanity then
			break
		end

		-- Mark that we found profanity and increment our safety counter
		hasProfanity = true
		attempts = attempts + 1

		-- If the API flags it but doesn't tell us the word, censor the whole thing
		if not data.flaggedFor or data.flaggedFor == "" then
			return "[message filtered]"
		end

		local flaggedWord = data.flaggedFor
		local hashReplacement = string.rep("#", string.len(flaggedWord))

		local escapedWord = string.gsub(flaggedWord, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1")
		local caseInsensitivePattern = string.gsub(escapedWord, "%a", function(char)
			return string.format("[%s%s]", string.lower(char), string.upper(char))
		end)

		-- Apply the replacement and count how many times it was replaced
		local newMessage, replacements = string.gsub(currentMessage, caseInsensitivePattern, hashReplacement)

		-- ANTI-INFINITE LOOP: If the API flagged a word but string.gsub couldn't find it,
		-- we must censor the whole message. Otherwise, we'll keep sending the same text forever.
		if replacements == 0 then
			return "[message filtered]"
		end

		currentMessage = newMessage
	end

	-- If we hit the cap of 10 attempts
	if attempts >= maxAttempts then
		return "[message filtered]"
	end

	return currentMessage
end

relay.OnServerEvent:Connect(function(player, command, p1, p2, p3) -- literally just passes it along, doesnt even care
	if command == "exchange" then -- key exchange
		local target = p1
		local messageType = p2
		local data = p3

		if game.Players:FindFirstChild(target) then
			-- send to taget        sender username   message type   key
			relay:FireClient(game.Players[target], player.Name, messageType, data)
		end
	end
end)

chatted.Event:Connect(function(message, player)
	for key, user in pairs(config.users) do
		local userPlayer = game.Players[user.Value]
		-- todo, transition over to automatic detection, which i KNOW is possible cause I did it client side
		if user.verified == false or ChatService:CanUserChatAsync(userPlayer.UserId) then
			log("found unverified user")
			-- code here will be ran for every unverified user found, idk maybe works, I forgot what I did to fix robloxes gay unverified thing
			--local userPlayer = game.Players[user.Value]

			local text = message
			local sender = player.DisplayName
			local nc = color.GetNameColor(player.Name)

			local char = player.Character

			rec:FireClient(userPlayer, sender, message, nc, char, nil, player.UserId)

			if bridgeEnabled then
				local servername = bridge.servername(_G.gameid)

				bridge.send_message(servername, player.DisplayName, message, player.UserId)
			end
		end
	end
end)

local function stringStartsWith(prefix, inputString)
	return inputString:find(prefix, 1, true) == 1
end

local function check(targetString)
	for key, value in pairs(config.users) do
		if type(key) == "number" then
			-- array-like entry
			if value == targetString then
				return true -- return the username string
			end
		else
			-- dictionary-like entry
			if key == targetString then
				return true
			end
		end
	end

	if config.whitelist == false then
		return true
	end

	return false
end

brod.OnServerEvent:Connect(function(player, message, dec) -- if dec is preset, its a encrypted private message
	log("recieved message to broadcast") -- nice try mossad, but its e2e 🤣
	if ep.checkUser(player.Name, config) then
		log("check passed")
		--print(message) -- whoops

		if bridgeEnabled then
			local servername = bridge.servername(_G.gameid)
		end

		local nc = color.GetNameColor(player.Name)
		local name = player.DisplayName
		local message = message
		local char = player.Character

		-- if the client sends a command it should be unencrypted, if not then whatever, not the servers problem
		if commandEnabled and (stringStartsWith(";", message) or stringStartsWith(":", message)) then --message = message:sub(2) -- chop off the command character
			local split = string.split(message, " ") -- spit it up by spaces to get arguments

			local commandName = split[1] -- command
			local args = {} -- arguments

			for i = 2, #split do
				table.insert(args, split[i])
			end

			command:Fire(player, "iXhZwIZRdyQSFNVBB7B92HZG9FueZW", commandName, args) -- mayve should make this a secret, idk never used that feature before. seems cool.
		else
			if not stringStartsWith("!", message) and bridgeEnabled and not dec then
				coroutine.wrap(function()
					bridge.send_message(bridge.servername(_G.gameid), player.DisplayName, message, player.UserId, dec)
				end)()

				log("fired on bridge")
			end

			if not dec and config.filter == true then
				log("message is not encrypted and tags are enabled. filtering message")
				-- the message is NOT encrypted, and filtering is enabled, so lets filter it

				message = filterMessage(message)
			end

			rec:FireAllClients(name, message, nc, char, nil, player.UserId, dec)
			log("forwarded to clients")
		end
	end
end)

--print("HELLO FROM ZC SERVER")
