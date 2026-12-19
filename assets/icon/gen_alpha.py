"""Compatibility entry point. The fork uses its own M + play artwork."""
import subprocess
from pathlib import Path

if __name__ == "__main__":
    root = Path(__file__).resolve().parents[2]
    subprocess.run(["node", "tools/maher_brand/generate.mjs"], cwd=root, check=True)
