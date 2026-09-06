-- end
--local crypto = require(script.cryptography)
--local buff = require(script.buff)

--SHA256 = crypto.Hashing.SHA256

local counter = 0

local function stringStartsWith(prefix, inputString)
	return inputString:find(prefix, 1, true) == 1
end

wait(0.1)
local ep = require(_G.ep)

local brod = _G.brodcastRemote
local rec = _G.receiveRemote
local snd = _G.snd
local relay = _G.relay -- used for key exchange (when I add it) and sending word analytics
local config = ep.loadconfig()
local Service = game:GetService("TextChatService")
local Players = game:GetService("Players")
--local chatrep = game.ReplicatedStorage.zs_com.chat
local emojis = ep.safeload(_G.emojiModule)
--local aes = require(script.AES)

local wordlist = {}

local debug = false

local function log(message)
	if debug then
		print("[CLIENT - CHAT] " .. message)
	end
end

local function getuserfromnamebetter(name)
	local targetFolder = _G.usersFolder
	for key, value in pairs(config.users) do
		if type(key) == "number" then
			-- array-like entry
			if value == name then
				return value -- return the username string
			end
		else
			-- dictionary-like entry
			if key == name then
				return value -- return the table with user data
			end
		end
	end

	if config["whitelist"] == false then
		return name
	end
end

--[[
local function getuserfromname(name)
        local targetFolder = _G.usersFolder
        for _, obj in ipairs(targetFolder:GetChildren()) do
                if obj.Value == name then
                        return obj
                end
        end
end]]

local function hexToColor3(hex)
	hex = hex:gsub("#", "")

	local r = tonumber(hex:sub(1, 2), 16) / 255
	local g = tonumber(hex:sub(3, 4), 16) / 255
	local b = tonumber(hex:sub(5, 6), 16) / 255

	return Color3.new(r, g, b)
end

local function color3ToHex(c)
	return string.format("%02x%02x%02x", math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255))
end
--LARP color
local function lerpColor(c1, c2, t)
	return Color3.new(c1.R + (c2.R - c1.R) * t, c1.G + (c2.G - c1.G) * t, c1.B + (c2.B - c1.B) * t)
end

local function createGradientText(hexStart, hexEnd, text)
	if not text or text == "" then
		return ""
	end

	local startColor = hexToColor3(hexStart)
	local endColor = hexToColor3(hexEnd)

	local length = #text
	local result = {}

	if length == 1 then
		return string.format("<font color='#%s'>%s</font>", hexStart:gsub("#", ""), text)
	end

	for i = 1, length do
		local char = text:sub(i, i)
		local alpha = (i - 1) / (length - 1)

		local color = lerpColor(startColor, endColor, alpha)
		local hex = color3ToHex(color)

		result[i] = string.format("<font color='#%s'>%s</font>", hex, char)
	end

	return table.concat(result)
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

game.ReplicatedStorage.zcRep.snd.Event:Connect(function(command, p1, p2, p3, p4)
	if command == "send_private" then
		--TODO: implement private chat if key exchange wasnt performed yet, error out.
		-- otherwise, encrypt the message and send it.
		local message = p2

		if stringStartsWith(";", message) or stringStartsWith(":", message) then
			-- its a command. send it unencrypted.
			log("sent command unencrypted")
			brod:fireServer(message)
			return
		end

		local wordstoadd = string.split(message, " ")

		for _, value in ipairs(wordstoadd) do
			table.insert(wordlist, value)
		end

		brod:fireServer(message)
	elseif command == "init_private" then
		print()
	--TODO: do key exchange with target client via relay remote event.
	elseif command == "send" then
		local message = p1
		brod:fireServer(message)

		local wordstoadd = string.split(message, " ")

		for _, value in ipairs(wordstoadd) do
			table.insert(wordlist, value)
		end
	end

	--local keyphrase = "ZEUS" ..
	--      tostring(Players.LocalPlayer.UserId) .. tostring(game.GameId) .. game.JobId                            -- I love security through obscurity
	--local s, Key = SHA256(buff.fromstring(keyphrase))
	--local IV = buff.GenerateNonce()

	--local Plaintext = buff.fromstring(message)
	--local Ciphertext, Tag = aes.Encrypt(Plaintext, Key, IV)

	--Ciphertext = buff.tostring(Ciphertext)

	--local dec = {
	--      ["iv"] = IV,
	--      ["tag"] = Tag,
	--}
end)

local rng = Random.new()
task.spawn(function()
	while true do
		task.wait(60)
		rng:Shuffle(wordlist)
		if #wordlist > 10 then
			relay:fireServer("RegisterWords", wordlist)
			wordlist = {}
		end
	end
end)

rec.OnClientEvent:Connect(function(name, message, nc, char, color, senderuserid, dec)
	--TODO: if message encrypted and addressed to us then attempt to decrypt it, otherwise drop it.
	log("message recieved")
	if nc == nil and char == nil then
		log("message from discord")
		-- discord message
		name = name .. ": "

		--local hexCode = string.format("#%02x%02x%02x", nc.R * 255, nc.G * 255, nc.B * 255)
		local coloredName
		if color then
			coloredName = string.format("<font color='%s'>%s</font>", color, name)
		else
			coloredName = string.format("<font color='#9ec4f0'>%s</font>", name)
		end

		local whiteMessage = string.format("<font color='#ffffff'>%s</font>", message)
		local Tag = "[<font color='#5865F2'>Discord</font>] "
		local formattedMessage = Tag .. coloredName .. whiteMessage

		Service.TextChannels.RBXSystem:DisplaySystemMessage(formattedMessage)
	else
		-- normal message
		log("message from roblox")

		if dec ~= nil then
			log("dec is NOT nil, move forward with decryption")
			local keyphrase = "ZEUS" .. tostring(Players.LocalPlayer.UserId) .. tostring(game.GameId) .. game.JobId

			local tag = dec.tag
			local iv = dec.iv

			local s, key = SHA256(buff.fromstring(keyphrase))

			local success, ms = aes.Decrypt(buff.fromstring(message), key, iv, tag)

			if success == false then
				warn("Decryption failed. Message not shown")
				return
			end

			message = buff.tostring(ms)
		end
		log(message)

		local coloredName
		local playerobj = game.Players:GetPlayerByUserId(senderuserid)
		--local user = getuserfromname(playerobj.Name)
		local user2 = ep.checkUser(playerobj.Name, config).data
		--local user = getuserfromname("lukiebubsAlt")
		if not user2 then
			user2 = {}
		end

		if user2["alias"] then
			name = user2["alias"]
		end

		name = name .. ": "
		if user2["gradient"] then -- APPLY GRADIENT TO NAME
			coloredName = createGradientText(user2["gradient"][1], user2["gradient"][2], name)
		else -- normie ahh name
			local hexCode = string.format("#%02x%02x%02x", nc.R * 255, nc.G * 255, nc.B * 255)
			coloredName = string.format("<font color='%s'>%s</font>", hexCode, name)
		end

		if user2["tag"] then
			local tag = user2["tag"]
			coloredName = "[" .. tag .. "] " .. coloredName
		end

		local whiteMessage
		if string.sub(message, 1, 1) == ">" then
			whiteMessage = string.format("<font color='#9bdb4d'>%s</font>", message)

			if string.sub(message, 1, 2) == "> " then
				Service:DisplayBubble(char, string.sub(message, 3))
			else
				Service:DisplayBubble(char, string.sub(message, 2))
			end
		else
			whiteMessage = string.format("<font color='#ffffff'>%s</font>", message)
			Service:DisplayBubble(char, message)
		end
		--print(coloredName)
		local formattedMessage = coloredName .. whiteMessage

		Service.TextChannels.RBXSystem:DisplaySystemMessage(formattedMessage)
	end
end)

if config.jlmessages ~= nil and config.jlmessages == true then
	Players.PlayerAdded:Connect(function(player)
		local channel = Service.TextChannels:FindFirstChild("RBXSystem")
		if channel then
			channel:DisplaySystemMessage("<font color='#42c75a'>▶</font> <b>" .. player.Name .. "</b> joined")
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		local channel = Service.TextChannels:FindFirstChild("RBXSystem")
		if channel then
			channel:DisplaySystemMessage("<font color='#c74242'>◀</font> <b>" .. player.Name .. "</b> left")
		end
	end)
end

if _G.defaltConfig then
	local channel = Service.TextChannels:FindFirstChild("RBXSystem")
	channel:DisplaySystemMessage(
		"<font color='#c74242'>Config failed to load. Falling back to default config. please check log</font>"
	)
end
--print("HELLO FROM ZEUS CLIENT")
_G.zcloaded = true
