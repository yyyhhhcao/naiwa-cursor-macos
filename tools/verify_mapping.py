#!/usr/bin/env python3
"""核对 theme.json 里的 macOS 光标标识符在本机是否真实存在。

`com.apple.cursor.NN` 是系统内序号，Apple 在不同版本里会增删。构建出来的
.cape 只有在标识符存在（或会被系统按需注册）时才生效，所以发布前值得跑一次。

流程：编译并运行 tools/probe_cursors.c → 解析实际光标表 → 与 theme.json 比对。

    python3 tools/verify_mapping.py
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROBE_SRC = ROOT / "tools" / "probe_cursors.c"
PROBE_BIN = ROOT / "build" / "probe_cursors"

# Mousecape 的 mousecloak 带 listen 守护，这些名字即使当前未注册，
# 也会在系统首次使用该光标时被替换，因此不算错误。
KNOWN_LAZY = {
    "com.apple.coregraphics.Alias",
    "com.apple.coregraphics.Copy",
    "com.apple.coregraphics.ArrowCtx",
    "com.apple.coregraphics.IBeamXOR",
    "com.apple.cursor.7",   # Crosshair
    "com.apple.cursor.41",  # Cell
}


def compile_probe() -> bool:
    if PROBE_BIN.exists() and PROBE_BIN.stat().st_mtime >= PROBE_SRC.stat().st_mtime:
        return True
    PROBE_BIN.parent.mkdir(parents=True, exist_ok=True)
    command = [
        "clang", "-O2", "-o", str(PROBE_BIN), str(PROBE_SRC),
        "-F/System/Library/PrivateFrameworks", "-framework", "SkyLight",
        "-framework", "CoreFoundation", "-framework", "CoreGraphics",
        "-framework", "ImageIO",
    ]
    print(f"编译探测工具：{' '.join(command[:4])} …")
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != 0:
        print(result.stderr.strip(), file=sys.stderr)
        return False
    return True


def live_table() -> dict[str, dict[str, str]]:
    result = subprocess.run([str(PROBE_BIN), "", "1", "300"], capture_output=True, text=True)
    table: dict[str, dict[str, str]] = {}
    for line in result.stdout.splitlines():
        fields = line.split("\t")
        if len(fields) != 6 or not fields[0].startswith("com.apple."):
            continue
        name, width, height, frames, hot_x, hot_y = fields
        table[name] = {
            "width": width,
            "height": height,
            "frames": frames,
            "hotspot": f"{hot_x},{hot_y}",
        }
    return table


def main() -> int:
    theme = json.loads((ROOT / "theme.json").read_text(encoding="utf-8"))

    if not compile_probe():
        print("无法编译 probe_cursors，跳过动态核对。", file=sys.stderr)
        return 1
    table = live_table()
    print(f"本机已注册 {len(table)} 个光标\n")

    problems: list[str] = []
    results = []
    print(f"{'theme.json 标识符':<38}{'状态':<10}{'系统尺寸':<12}{'帧':<5}{'热点'}")
    for entry in theme["cursors"]:
        targets = entry.get("macos")
        if not targets:
            continue
        for identifier in [targets] if isinstance(targets, str) else targets:
            info = table.get(identifier)
            if info and info["width"] != "-":
                state = "已注册"
                detail = (f"{info['width']}x{info['height']}", info["frames"], info["hotspot"])
            elif identifier in KNOWN_LAZY:
                state = "按需注册"
                detail = ("-", "-", "-")
            else:
                state = "缺失"
                detail = ("-", "-", "-")
                problems.append(identifier)
            results.append(
                {
                    "identifier": identifier,
                    "source": entry["source"],
                    "state": state,
                    "system_size": detail[0],
                    "frames": detail[1],
                    "hotspot": detail[2],
                }
            )
            print(f"{identifier:<38}{state:<10}{detail[0]:<12}{detail[1]:<5}{detail[2]}")

    (ROOT / "build").mkdir(exist_ok=True)
    (ROOT / "build" / "mapping-check.json").write_text(
        json.dumps({"live_cursor_count": len(table), "results": results}, indent=2, ensure_ascii=False)
        + "\n",
        encoding="utf-8",
    )

    print()
    if problems:
        print("以下标识符在本机不存在，主题里对应指针不会生效：")
        for identifier in problems:
            print(f"  - {identifier}")
        print("请在 theme.json 中把它们改成实际存在的标识符（可参考 build/mapping-check.json）。")
        return 1
    print("核对通过：所有标识符在本机均可用（含按需注册项）。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
