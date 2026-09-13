# zeus-chat-full-source
This repo contains the full source for the obfuscated or unreleased parts of zeus chat's infrastructure. It is to be made public automatically in the event I am unable to continue to maintain it. 
##  Usage
There are two primary scenarios in which the repository can be used, see below.
<details>
  <summary>Restoring functionality to your zeus chat instance without a server</summary>

  ### Explanation
  This section will detail how to make zeus chat work again if ironserve is down, and no alternative server is available. This is recommended for non-technical users who just want it to work again.
  Its also important to keep in mind this process will detriment the security of zc and could potentially get your game banned
  ### Steps
  1. Check the current zeus chat version in your game. You can find this in `ReplicatedStorage.zcRep.config`.
  2. Once you find the version, In this repo click on "Ironserve" and then "Ingredients-mnt". From there, open the folder that matches your version.
  3. Open zeusclient.lua, copy the contents, and paste it into `StarterGui.zcGui.fetchandrun`
  4. Repeat the previous step, however this time with the zeusserver.lua file, and pasting it into `ServerScriptService.zcServer.fetchremotes`
</details>

<details>
  <summary>Selfhosting Ironserve</summary>
  This sections details the process for setting up ironserve on your own debian server. 

  ### Pre-requisites
  1. A server that has a domain name with ssl, and is open to the public internet.
  2. Docker
  3. git

  ### Steps
  1. clone the repo and navigate to it
    - `git clone https://github.com/XQaij79DLCo3K1lYowiX/zeus-chat-full-source.git`
    - `cd zeus-chat-full-source`
  2. Set URL for the server in the source
    - `cd ingredients-mnt/preversion`
    - edit serverremotes.lua, and replace the value of the baseurl variable with the server URL
    - `cd ../..`
  3. Build the docker image
    - `docker build -t ironserve .`
  4. Deploy the container
(replace the bind address and volume path with your own)
```
docker run -d \                              
  --name ironserve \
  -p 127.0.0.1:5543:5543 -v /home/keymash/api/ironserve/ingredients-mnt:/app/ingredients \
  --restart no \
  ironserve
```

</details>
