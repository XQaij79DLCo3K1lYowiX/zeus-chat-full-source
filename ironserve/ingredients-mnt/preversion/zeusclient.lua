local brod = _G.brodcastRemote
local rec = _G.receiveRemote
local Service = game:GetService("TextChatService")
--local chatrep = game.ReplicatedStorage.zs_com.chat
local emojis = require(_G.emojiModule)

local debug = false

local function log(message)
	if debug then
		print("[CLIENT - CHAT] " .. message)
	end
end

local function getuserfromname(name)
	local targetFolder = _G.usersFolder
	for _, obj in ipairs(targetFolder:GetChildren()) do
		if obj.Value == name then
			return obj
		end
	end
end

local function createGradientText(hexColorStart, hexColorEnd, text)
	local startColor = Color3.fromHex(hexColorStart)
	local endColor = Color3.fromHex(hexColorEnd)

	local graphemes = {}
	for first, last in utf8.graphemes(text) do
		table.insert(graphemes, text:sub(first, last))
	end

	local numCharacters = #graphemes
	local gradientText = {}

	if numCharacters == 0 then
		return ""
	elseif numCharacters == 1 then
		return string.format("<font color='#%s'>%s</font>", hexColorStart, text)
	end

	for i, char in ipairs(graphemes) do
		local alpha = (i - 1) / (numCharacters - 1)

		local interpolatedColor = startColor:Lerp(endColor, alpha)
		local hexCode = interpolatedColor:ToHex()

		table.insert(gradientText, string.format("<font color='#%s'>%s</font>", hexCode, char))
	end
	return table.concat(gradientText)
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

rec.OnClientEvent:Connect(function(name, message, nc, char, color, senderuserid)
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

		local coloredName
		local playerobj = game.Players:GetPlayerByUserId(senderuserid)
		local user = getuserfromname(playerobj.Name)
		--local user = getuserfromname("lukiebubsAlt")

		if user:FindFirstChild("alias") then
			name = user.alias.Value
		end

		name = name .. ": "
		if user:FindFirstChild("grad1") and user:FindFirstChild("grad2") then -- APPLY GRADIENT TO NAME
			coloredName = createGradientText(user.grad1.Value, user.grad2.Value, name)

			--coloredName = '<font color="#7700ff">zeus</font>: '
			--coloredName = "<font color='7700ff'>z</font><font color='8100ff'>e</font><font color='8b00ff'>u</font><font color='9600ff'>s</font><font color='a000ff'>:</font><font color='aa00ff'> </font>"
		else -- normie ahh name
			local hexCode = string.format("#%02x%02x%02x", nc.R * 255, nc.G * 255, nc.B * 255)
			coloredName = string.format("<font color='%s'>%s</font>", hexCode, name)
		end

		if user:FindFirstChild("tag") then
			local tag = user.tag.Value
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

_G.zcloaded = true
