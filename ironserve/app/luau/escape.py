import sys

# Replace 'compiled.luau' with your actual compiled file path
file_path = 'out.luac' 

try:
    with open(file_path, 'rb') as f:
        bytecode = f.read()
    
    # Convert every byte to \ddd format
    escaped_bytecode = "".join(f"\\{byte}" for byte in bytecode)
    
    # Print the final Luau code snippet
    print(f'local Bytecode = "{escaped_bytecode}"')

except FileNotFoundError:
    print(f"Error: Could not find file '{file_path}'")
