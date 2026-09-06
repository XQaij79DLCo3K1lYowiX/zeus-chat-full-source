# zeus-chat-full-source
This repo contains the full source for the obfuscated or unreleased parts of zeus chat's infrastructure. It is to be made public automatically in the event I am unable to continue to maintain it. 
##  Usage
There are two primary scenarios in which the repository can be used, see below.
<details>
  <summary>Restoring functionality to your zeus chat instance without a server</summary>

  ### Explanation
  This section will detail how to make zeus chat work again if ironserve is down, and no alternative server is avaliable. This is recomended for non-technical users who just want it to work again.
  ### Steps
  1. Check the current zeus chat version in your game. You can find this in `ReplicatedStorage.zcRep.config`.
  2. Once you find the version, In this repo click on "Ironserve" and then "Ingredients-mnt". From there, open the folder that matches your version.
  3. Open zeusclient.lua, copy the contents, and paste it into `StarterGui.zcGui.fetchandrun`
  4. Repeat the previous step, however this time with the zeusserver.lua file, and pasting it into `ServerScriptService.zcServer.fetchremotes`
</details>

<details>
  <summary>Selfhosting Ironserve</summary>

  ### Pre-requisites
  1. A server that has a domain name with ssl, and is open to the public internet.

</details>
