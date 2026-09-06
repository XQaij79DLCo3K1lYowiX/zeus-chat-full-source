local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Service = game:GetService("TextChatService")

local conf = _G.config
local waits = 0
while not conf do
  if waits > 10 then
    error("timeout")
    return
  end
  waits += 1
  task.wait(0.4) -- Note: Swapped wait() for task.wait() for better performance
  conf = _G.config
end

local config = require(conf)

-- Reconstructed Base64 Decoder
local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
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

task.wait(1)

-- 1. Fetch from Server
local fetchRemote = _G.fetch

encodedCode, isOutOfDate = fetchRemote:InvokeServer()
-- 2. Decode and Execute

if encodedCode == "deprecated" then
  Service.TextChannels.RBXSystem:DisplaySystemMessage(
    "<font color='#f70019'>[ZC]</font> <b>The Zeus chat version you are using is deprecated and no longer being hosted. Please update</b>"
  )
  wait(1)
  game.TextChatService.ChatInputBarConfiguration.Enabled = true
end

if isOutOfDate and config.updateWarning then
  Service.TextChannels.RBXSystem:DisplaySystemMessage(
    "<font color='#f7a900'>[ZC]</font> <b>The Zeus chat version you are using is out of date. You can disable this warning in the config. If you don't intend to update please enable cacheversion in the config.</b>"
  )
end

if encodedCode and encodedCode ~= "" then
  local decodedCode = from_base64(encodedCode)
  local func, err = require(script.fiu).luau_load(decodedCode, getfenv())

  if func then
    coroutine.wrap(func)()
    warn("-[[ZC:remote]]- zeusclient.lua ran")
    print([[zc loaded...
,-, ,-. . . ,-.
 /  |-' | | `-.
'-' `-' `-` `-'
]])
  end
end
--[[
-- 3. Custom System Chat Messages (Extracted from your blob)
Players.PlayerAdded:Connect(function(player)
  local channel = TextChatService.TextChannels:FindFirstChild("RBXSystem")
  if channel then
    channel:DisplaySystemMessage("<font color='#42c75a'>&#9654;</font> <b>" .. player.Name .. "</b> joined")
  end
end)

Players.PlayerRemoving:Connect(function(player)
  local channel = TextChatService.TextChannels:FindFirstChild("RBXSystem")
  if channel then
    channel:DisplaySystemMessage("<font color='#c74242'>&#9664;</font> <b>" .. player.Name .. "</b> left")
  end
end)]]
