# test file from when I was using luaobfuscator API.

curl -X POST https://api.luaobfuscator.com/v1/obfuscator/newscript \
	-H "Content-type: multipart/form-data" \
	-H "apikey: Removed before upload" \
	-F script.lua=@script.lua |
	curl -X POST https://api.luaobfuscator.com/v1/obfuscator/obfuscate \
		-H "Content-type: application/json" \
		-H "apikey: API_KEY_HERE" \
		--data "@config.json" \
		-H "sessionId: $(grep -o -P '(?<="sessionId":").*(?="})')" |
	jq -r ".code" \
		>obfuscated.lua
