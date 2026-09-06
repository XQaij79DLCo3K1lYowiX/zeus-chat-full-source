-- end
local crypto = require(script.cryptography)
local CSPRNG = crypto.Utilities.CSPRNG
local X25519 = crypto.Verification.EdDSA.X25519
local SHA256 = crypto.Hashing.SHA2.SHA256
local AEAD = crypto.Encryption.AEAD

PrivSessions = {}
local lastTarget = nil

local counter = 0

local function stringStartsWith(prefix, inputString)
	return inputString:find(prefix, 1, true) == 1
end

wait(0.1)
local ep = require(_G.ep)

local brod = _G.brodcastRemote
local rec = _G.receiveRemote
local snd = _G.snd
local relay = _G.relay -- used for key exchange (I added it) and sending word analytics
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

local function initializeSession(targetUsername) -- generate keypair and send to relay
	if PrivSessions[targetUsername] then
		return
	end

	--Service.TextChannels.RBXSystem:DisplaySystemMessage("No sessions for this user. Generating keypair...")
	local secretKey = CSPRNG.Ed25519Random()
	local maskedSecret = X25519.Mask(secretKey)
	local myPublicKey = X25519.PublicKey(maskedSecret)
	log("Keypair generated")

	PrivSessions[targetUsername] = {
		MaskedSecretKey = maskedSecret,
		SharedKey = nil, -- we'll get this part later dont worry
	}
	log("session created")

	relay:FireServer("exchange", targetUsername, "HANDSHAKE_INIT", myPublicKey)
	--Service.TextChannels.RBXSystem:DisplaySystemMessage("Performing key exchange...")
	log("sent public key to relay")
end

relay.OnClientEvent:Connect(function(senderUsername, messageType, data1, data2)
	if messageType == "HANDSHAKE_INIT" then
		log("recieved public key")
		local theirPublicKey = data1

		local secretKey = CSPRNG.Ed25519Random()
		local maskedSecret = X25519.Mask(secretKey)
		local myPublicKey = X25519.PublicKey(maskedSecret)
		log("Generated keypair using public key")

		local shared1, shared2 = X25519.Exchange(maskedSecret, theirPublicKey)
		log("derrived shared")

		local finalSymmetricKey = shared1 -- probably should hash or whatevr (I dont, too much work)

		PrivSessions[senderUsername] = {
			SharedKey = finalSymmetricKey,
		}
		local hash, dig = SHA256(shared1)
		log("Shared key hash: " .. hash)

		relay:FireServer("exchange", senderUsername, "HANDSHAKE_REPLY", myPublicKey)
	elseif messageType == "HANDSHAKE_REPLY" then
		log("recieved reply")

		local theirPublicKey = data1
		local sessionData = PrivSessions[senderUsername]

		if sessionData and sessionData.MaskedSecretKey then
			local shared1, shared2 = X25519.Exchange(sessionData.MaskedSecretKey, theirPublicKey)

			-- stoy away the shared key and no more secrets
			sessionData.SharedKey = shared1
			sessionData.MaskedSecretKey = nil
			log("Secure tunnel established with " .. senderUsername)
			--Service.TextChannels.RBXSystem:DisplaySystemMessage(
			--	"Exchange complete, secure tunnel opened with target user"
			--)
			local hash, dig = SHA256(shared1)
			log("Shared key hash: " .. hash)
		end
	end
end)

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

local function createGradientText(hexStart, hexEnd, text) -- I love pretty colors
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
		local message = p2
		local to = p1

		lastTarget = to

		if stringStartsWith(";", message) or stringStartsWith(":", message) then
			-- its a command. send it unencrypted, nobodys going to see it anyway
			log("sent command unencrypted")
			brod:fireServer(message)
			return
		end

		-- encryption start.

		local ptbuff = buffer.fromstring(message)
		local nonce = CSPRNG.RandomBytes(24)
		local ct, tag = AEAD.Encrypt(ptbuff, PrivSessions[to].SharedKey, nonce, nil, nil, true)

		local dec = {
			["nonce"] = nonce,
			["tag"] = tag,
		}

		--local h1, d1 = crypto.Hashing.SHA2.SHA256(PrivSessions[to].SharedKey)
		--local h2, d2 = crypto.Hashing.SHA2.SHA256(nonce)
		--local h3, d3 = crypto.Hashing.SHA2.SHA256(tag)
		--log("message sent. Variable hashes: --------")
		--log("Key: " .. h1)
		--log("nonce: " .. h2)
		--log("tag: " .. h3) -- slight troubleshooting, not needed.

		brod:fireServer(buffer.tostring(ct), dec)
	elseif command == "init_private" then
		initializeSession(p1)
	elseif command == "send" then
		local message = p1
		if message == "!version" then
			Service.TextChannels.RBXSystem:DisplaySystemMessage([[<b><font face="RobotoMono">,-, ,-. . . ,-.
 /  |-' | | `-.
'-' `-' `-` `-'</font></b>
<font size="11">FUCK ROBLOX</font>
<font color="rgb(217, 0, 255)">Zeus chat version 0.2.6</font>]])
			return
		end
		brod:fireServer(message)

		local wordstoadd = string.split(message, " ")

		for _, value in ipairs(wordstoadd) do
			table.insert(wordlist, value)
		end
	end

	--local keyphrase = "ZEUS" ..																											-- keeping this here because the old implimentation was so shit it was really funny
	--	tostring(Players.LocalPlayer.UserId) .. tostring(game.GameId) .. game.JobId   -- I love security through obscurity
	--local s, Key = SHA256(buff.fromstring(keyphrase))
	--local IV = buff.GenerateNonce()

	--local Plaintext = buff.fromstring(message)
	--local Ciphertext, Tag = aes.Encrypt(Plaintext, Key, IV)

	--Ciphertext = buff.tostring(Ciphertext)

	--local dec = {
	--	["iv"] = IV,
	--	["tag"] = Tag,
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

		local side = nil

		if dec ~= nil then
			local session = nil
			if PrivSessions[name] then
				session = PrivSessions[name]
				side = "recipient"
			elseif PrivSessions[lastTarget] then
				session = PrivSessions[lastTarget]
				side = "sender"
			else
				return
			end

			local tag = dec.tag
			local nonce = dec.nonce

			local decryptedBuffer =
				AEAD.Decrypt(buffer.fromstring(message), session.SharedKey, nonce, tag, nil, nil, true)

			if decryptedBuffer == nil then
				return
			end

			message = buffer.tostring(decryptedBuffer)
			log("dec is NOT nil, move forward with decryption attempt")
		end
		log(message)

		local playerobj = game.Players:GetPlayerByUserId(senderuserid)
		local user2 = ep.checkUser(playerobj.Name, config).data
		if not user2 then
			user2 = {}
		end

		local structuralColor = "#212121"

		-- 80% of this is never used by anyone because people are too lazy to configure a table and also dont know these things exist
		local nameToStyle = name
		if user2["alias"] then
			nameToStyle = user2["alias"]
		end

		if side == "sender" then
			nameToStyle = "You"
		end
		local styledSenderName
		if user2["gradient"] then
			styledSenderName = createGradientText(user2["gradient"][1], user2["gradient"][2], nameToStyle)
		else
			local hexCode = string.format("#%02x%02x%02x", nc.R * 255, nc.G * 255, nc.B * 255)
			styledSenderName = string.format("<font color='%s'>%s</font>", hexCode, nameToStyle)
		end

		-- make layout (gayout)
		local coloredName
		if side == "recipient" then
			--  [Colored Sender Name] ▶ You:
			local structure = string.format(
				"<stroke color='#c9c9c9' thickness='0.5' transparency='0.25' joins='miter'><font color='%s'> ▶ You:</font></stroke> ",
				structuralColor
			)
			coloredName = styledSenderName .. structure
		elseif side == "sender" then
			-- [Colored "You"] ▶ Target Name:
			local targetName = lastTarget or "User"
			local structure = string.format(
				"<stroke color='#c9c9c9' thickness='0.5' transparency='0.25' joins='miter'><font color='%s'> ▶ %s:</font></stroke> ",
				structuralColor,
				targetName
			)
			coloredName = styledSenderName .. structure
		else
			local hexCode = string.format("#%02x%02x%02x", nc.R * 255, nc.G * 255, nc.B * 255)
			local structure = string.format("<font color='%s'>:</font> ", hexCode)
			coloredName = styledSenderName .. structure
		end

		if user2["tag"] then
			local tag = user2["tag"]
			coloredName = "[<font color='#9ec4f0'>" .. tag .. "</font>] " .. coloredName
		end

		-- Make bubble chat black on send

		local whiteMessage
		if string.sub(message, 1, 1) == ">" then
			whiteMessage = string.format("<font color='#9bdb4d'>%s</font>", message)

			if string.sub(message, 1, 2) == "> " then
				Service:DisplayBubble(char, string.sub(message, 3))
			else
				Service:DisplayBubble(char, string.sub(message, 2))
			end
		else
			if dec then
				whiteMessage = string.format("<font color='#a6a6a6'>%s</font>", message)
			else
				whiteMessage = string.format("<font color='#ffffff'>%s</font>", message)
			end

			Service:DisplayBubble(char, message)
		end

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
--print("HELLO FROM ZEUS CLIENT") -- I was very very frusterated when I wrote this
_G.zcloaded = true

--if game.Players.LocalPlayer.Name == "Player1" then
--	print("WAITING...")
--	wait(5)
--	print("DOING IT")
--	initializeSession("Player2")
--end
