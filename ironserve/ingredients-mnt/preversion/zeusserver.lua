local brod = _G.brodcastRemote
local TextChatService = game:GetService("TextChatService")

local rec = _G.receiveRemote

local chatted = _G.chatted
local color = require(_G.nameColorModule)
local bridge
local command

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

chatted.Event:Connect(function(message, player)
	for _, user in ipairs(_G.usersFolder:GetChildren()) do
		if user:GetAttribute("unv") then
			print("found unverified user")
			-- code here will be ran for every unverified user found
			local userPlayer = game.Players[user.Value]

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
	local targetFolder = _G.usersFolder

	if not targetFolder or not targetFolder:IsA("Instance") then
		return false
	end

	for _, child in ipairs(targetFolder:GetChildren()) do
		if child:IsA("StringValue") then
			if child.Value == targetString then
				return true
			end
		end
	end

	return false
end

brod.OnServerEvent:Connect(function(player, message)
	log("recieved message to broadcast")
	if check(player.Name) then
		log("check passed")

		if bridgeEnabled then
			local servername = bridge.servername(_G.gameid)
		end

		local nc = color.GetNameColor(player.Name)
		local name = player.DisplayName
		local message = message
		local char = player.Character

		if commandEnabled and (stringStartsWith(";", message) or stringStartsWith(":", message)) then --message = message:sub(2) -- chop off the command character
			local split = string.split(message, " ") -- spit it up by spaces

			local commandName = split[1] -- command
			local args = {} -- arguments

			for i = 2, #split do
				table.insert(args, split[i])
			end

			command:Fire(player, "iXhZwIZRdyQSFNVBB7B92HZG9FueZW", commandName, args)
		else
			if not stringStartsWith("!", message) and bridgeEnabled then
				coroutine.wrap(function()
					bridge.send_message(bridge.servername(_G.gameid), player.DisplayName, message, player.UserId)
				end)()

				log("fired on bridge")
			end

			rec:FireAllClients(name, message, nc, char, nil, player.UserId)
			log("forwarded to clients")
		end
	end
end)
--game.Players.PlayerAdded:Connect(function(player)
--	player.Chatted:Connect(function(message)
--			end)
--end)
