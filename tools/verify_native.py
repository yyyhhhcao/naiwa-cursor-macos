#!/usr/bin/env python3
"""确认原生注入是否真的生效。

对比两件事：.cape 里声明的画布尺寸，与本机当前注册光标表里的实际尺寸。
命中说明系统已经在用主题位图；仍是系统默认则说明那次注册没落地。

    python3 tools/verify_native.py
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROBE = ROOT / "build" / "probe_cursors"

# 这两类光标由系统按 CGSCursorID 维护，用户态按名字注册会被忽略，
# 需要 root 权限的特权 helper（Mousecape 的 mousecloak）才能替换。
NEEDS_PRIVILEGE = {"com.apple.coregraphics.Arrow", "com.apple.coregraphics.IBeam"}


def read_live() -> dict[str, tuple[int, int]]:
    result = subprocess.run([str(PROBE), "", "1", "300"], capture_output=True, text=True)
    live: dict[str, tuple[int, int]] = {}
    for line in result.stdout.splitlines():
        fields = line.split("\t")
        if len(fields) != 6 or not fields[0].startswith("com.apple."):
            continue
        try:
            live[fields[0]] = (int(float(fields[1])), int(float(fields[2])))
        except ValueError:
            continue
    return live


def main() -> int:
    if not PROBE.exists():
        print("缺少 build/probe_cursors，请先运行 make probe", file=sys.stderr)
        return 2

    theme = json.loads((ROOT / "theme.json").read_text(encoding="utf-8"))
    canvas = int(theme["canvas"])
    live = read_live()

    ok = pending = blocked = 0
    print(f"{'标识符':<38}{'声明':<10}{'当前':<10}状态")
    for entry in theme["cursors"]:
        target = entry.get("macos")
        if not target:
            continue
        for identifier in [target] if isinstance(target, str) else target:
            declared = f"{canvas}x{canvas}"
            actual = live.get(identifier)
            actual_text = f"{actual[0]}x{actual[1]}" if actual else "未注册"
            if actual == (canvas, canvas):
                state = "已生效"
                ok += 1
            elif identifier in NEEDS_PRIVILEGE:
                state = "需特权（系统内置，用户态不可改）"
                blocked += 1
            else:
                state = "未生效"
                pending += 1
            print(f"{identifier:<38}{declared:<10}{actual_text:<10}{state}")

    total = ok + pending + blocked
    print(f"\n{ok}/{total} 已生效")
    if blocked:
        print(f"{blocked} 个系统内置光标需要 root 权限的 helper 才能替换（见 README「已知限制」）。")
    if pending:
        print(f"{pending} 个未生效，检查 agent 是否在运行：launchctl print gui/$UID/com.github.naiwa-cursor-macos.agent")
    return 0 if pending == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
