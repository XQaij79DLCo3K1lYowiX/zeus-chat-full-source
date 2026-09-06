import os
import subprocess
import tempfile
from pathlib import Path


def obfuscate(script: str, server) -> str:
    """
    Obfuscate Lua code using Prometheus.

    Requirements:
    - Prometheus must exist in ./Prometheus
    - Lua must be installed and available in PATH
    """

    prometheus_dir = Path("./Prometheus").resolve()
    cli_path = prometheus_dir / "cli.lua"
    config_path = prometheus_dir / "config.lua"

    if not cli_path.exists():
        raise FileNotFoundError(f"Prometheus CLI not found: {cli_path}")

    if not config_path.exists():
        raise FileNotFoundError(f"Prometheus config not found: {config_path}")

    with tempfile.TemporaryDirectory() as temp_dir:
        temp_dir = Path(temp_dir)

        input_file = temp_dir / "input.lua"
        output_file = temp_dir / "input.obfuscated.lua"

        # Write the Lua script to a temporary file
        input_file.write_text(script, encoding="utf-8")
        if server == True:
            # Run Prometheus
            result = subprocess.run(
                [
                    "lua",
                    str(cli_path),
                    "--preset",
                    "Strong",
                    str(input_file),
                ],
                cwd=prometheus_dir,
                capture_output=True,
                text=True,
            )

        else:
            # Run Prometheus
            result = subprocess.run(
                [
                    "lua",
                    str(cli_path),
                    "--config",
                    str(config_path),
                    str(input_file),
                ],
                cwd=prometheus_dir,
                capture_output=True,
                text=True,
            )

        if result.returncode != 0:
            raise RuntimeError(
                f"Prometheus failed.\n"
                f"STDOUT:\n{result.stdout}\n"
                f"STDERR:\n{result.stderr}"
            )

        if not output_file.exists():
            raise FileNotFoundError(
                f"Prometheus completed, but output file was not created: {output_file}"
            )

        return output_file.read_text(encoding="utf-8")
