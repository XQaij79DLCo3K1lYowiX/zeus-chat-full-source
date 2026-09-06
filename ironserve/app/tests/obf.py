# a test script from when I was using luaobfuscator API

import requests

API_KEY = "Removed before uplaod"
BASE_URL = "https://api.luaobfuscator.com/v1/obfuscator"


# 1. Upload your script to get a sessionId
script_content = """
local test = "Hello World"
print(test)
"""

upload_headers = {
    "apikey": API_KEY,
    "content-type": "text"
}
response = requests.post(f"{BASE_URL}/newscript", headers=upload_headers, data=script_content)
session_id = response.json().get("sessionId")

if not session_id:
    print("Failed to get sessionId:", response.text)
    exit()
else:
    print(session_id)

# 2. Obfuscate the script using Virtualization
# Note: 'Virtualize' and 'MinifiyAll' are root config nodes

# "Virtualize": True,
obfuscate_payload = { 
    "MinifiyAll": True,
    "Virtualize": True,
    "CustomPlugins": {
    }
}

obfuscate_headers = {
    "apikey": API_KEY,
    "sessionId": session_id,
    "content-type": "application/json"
}

obf_response = requests.post(f"{BASE_URL}/obfuscate", headers=obfuscate_headers, json=obfuscate_payload)
obfuscated_code = obf_response.json().get("code")

if obfuscated_code:
    with open("obfuscated.lua", "w") as f:
        f.write(obfuscated_code)
    print("Successfully obfuscated! Saved to obfuscated.lua")
else:
    print("Obfuscation failed:", obf_response.text)
