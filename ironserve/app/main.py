import os
import hashlib
import subprocess
import tempfile
import requests  # Added for proxy requests
from flask import Flask, abort, Response, send_from_directory, request  # Added request object

from obfuscator import obfuscate

INGREDIENTS_DIR = "ingredients"
CACHE_DIR = "cache"
LUAU_COMPILE_BIN = "luau/luau-compile" # Update this path if necessary

app = Flask(__name__)

# version/filename -> sha256 hash of original source
file_hashes: dict[str, str] = {}


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(8192), b""):
            h.update(chunk)
    return h.hexdigest()


def get_paths(filename: str, version: str | None):
    if version:
        src = os.path.join(INGREDIENTS_DIR, version, filename)
        cached = os.path.join(CACHE_DIR, version, filename)
    else:
        # fallback for legacy clients
        src = os.path.join(INGREDIENTS_DIR, "preversion", filename)
        cached = os.path.join(CACHE_DIR, "preversion", filename)

    return src, cached


def should_compile(version: str | None) -> bool:
    """Check if the version is 0.2.6 or greater."""
    if not version or version == "preversion":
        return False
    try:
        # Split version string '0.2.6' into a tuple (0, 2, 6) for safe comparison
        parts = tuple(map(int, version.split(".")))
        return parts >= (0, 2, 6)
    except ValueError:
        # Fallback if version string is malformed
        return False


def compile_to_bytecode(source_code: str) -> bytes:
    """Compiles Luau source code to raw binary bytecode."""
    with tempfile.NamedTemporaryFile(mode="w", suffix=".lua", delete=False, encoding="utf-8") as temp_in:
        temp_in.write(source_code)
        temp_in_path = temp_in.name

    try:
        result = subprocess.run(
            [LUAU_COMPILE_BIN, "--binary", temp_in_path],
            capture_output=True,
            check=True
        )
        # Return the raw stdout bytes directly! No escaping string formatting.
        return result.stdout
    except subprocess.CalledProcessError as e:
        print(f"Luau compilation failed: {e.stderr.decode()}")
        raise
    finally:
        if os.path.exists(temp_in_path):
            os.remove(temp_in_path)

def serve_logic(filename: str, version: str | None):
    # Prevent path traversal
    if "/" in filename or "\\" in filename:
        abort(400)

    if version and ("/" in version or "\\" in version):
        abort(400)

    src_path, cache_path = get_paths(filename, version)

    if not os.path.isfile(src_path):
        abort(404)

    cache_key = f"{version or 'preversion'}/{filename}"

    current_hash = sha256_file(src_path)
    cached_exists = os.path.isfile(cache_path)
    known_hash = file_hashes.get(cache_key)

    # Determine mimetype up front
    is_bytecode = should_compile(version)
    mimetype = "application/octet-stream" if is_bytecode else "text/plain"

    # Cache hit and unchanged
    if cached_exists and known_hash == current_hash:
        # FIX: Open as binary ("rb") so it safely reads bytecode without crashing
        with open(cache_path, "rb") as f:
            return Response(f.read(), mimetype=mimetype)

    # Cache miss or file changed → regenerate
    with open(src_path, "r", encoding="utf-8") as f:
        source_code = f.read()

    if "zeusserver" in src_path:
        obfuscated = obfuscate(source_code, False)
    else:
        obfuscated = obfuscate(source_code, False)

    # Convert everything to bytes uniformly before writing
    if is_bytecode:
        final_output = compile_to_bytecode(obfuscated)  # Already returns bytes
    else:
        final_output = obfuscated.encode('utf-8')       # Convert plain text to bytes

    os.makedirs(os.path.dirname(cache_path), exist_ok=True)
    # Write as binary ("wb")
    with open(cache_path, "wb") as f:
        f.write(final_output)

    file_hashes[cache_key] = current_hash

    return Response(final_output, mimetype=mimetype)

@app.route("/")
def index():
    return send_from_directory(".", "index.html")


@app.route("/versions")
def versions():
    return send_from_directory(INGREDIENTS_DIR, "versions.json")


# --- PROXY ENDPOINT ---
# --- PROXY ENDPOINT (UPDATED TO STRIP ROBLOX HEADERS) ---
@app.route("/prox/<path:path>", methods=["GET", "POST", "PUT", "DELETE", "PATCH"])
def roblox_users_proxy(path):
    """Proxies requests to users.roblox.com while stripping Roblox headers."""
    target_url = f"https://users.roblox.com/{path}"
    
    if request.query_string:
        target_url = f"{target_url}?{request.query_string.decode('utf-8')}"
    
    # 1. Completely ignore request.headers to drop all Roblox Studio/Server signatures.
    # 2. Provide a clean, generic browser header so the API doesn't reject an empty UA.
    headers = {
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
        "Accept": "application/json"
    }
    
    # Keep only the Content-Type if the incoming request is sending data (like a POST json payload)
    if "Content-Type" in request.headers:
        headers["Content-Type"] = request.headers["Content-Type"]
    
    try:
        response = requests.request(
            method=request.method,
            url=target_url,
            headers=headers,  # Sending the clean headers
            data=request.get_data(),
            cookies=request.cookies,
            allow_redirects=False
        )
        
        # Clean up response headers going back to Roblox
        excluded_headers = ["content-encoding", "content-length", "transfer-encoding", "connection"]
        response_headers = [(k, v) for k, v in response.raw.headers.items() if k.lower() not in excluded_headers]
        
        return Response(response.content, response.status_code, response_headers)
    except requests.exceptions.RequestException as e:
        return Response(f"Proxy request failed: {str(e)}", status=502)


@app.route("/<version>/<filename>")
def serve_versioned_file(version: str, filename: str):
    return serve_logic(filename, version)


@app.route("/<filename>")
def serve_legacy_file(filename: str):
    return serve_logic(filename, None)


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5543, debug=False)
