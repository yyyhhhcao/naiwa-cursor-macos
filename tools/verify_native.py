#!/usr/bin/env python3
"""核对 AppKit 角色返回的光标图像和热点，每款素材只计一次。"""
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

if __name__ == "__main__":
    subprocess.run(["make", "build/native_roles"], cwd=ROOT, check=True)
    raise SystemExit(subprocess.call([ROOT / "build/native_roles", "verify", ROOT]))
