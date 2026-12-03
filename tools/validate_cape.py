#!/usr/bin/env python3
"""校验 .cape 是否符合 Mousecape 的解析要求。

Mousecape 解析主题时（MCCursor.m 的 `_readFromDictionary:ofVersion:`）会：

* 只接受 Version >= 2.0 的文档；
* 要求七个键齐全：FrameCount / FrameDuration / HotSpotX / HotSpotY /
  PointsWide / PointsHigh / Representations；
* 用 `pixelsWide / PointsWide` 反推每个位图的缩放倍率，
  并据 `PointsHigh × FrameCount × scale` 校验纵向像素数；
* 把 Representations 的每一项当作 PNG/TIFF 数据直接解码。

本脚本按同样的规则自检，避免把坏主题推给用户。

    python3 tools/validate_cape.py dist/Naiwa-macOS.cape
"""

from __future__ import annotations

import argparse
import io
import plistlib
import sys
from pathlib import Path

REQUIRED_TOP_LEVEL = (
    "Author",
    "CapeName",
    "CapeVersion",
    "Cloud",
    "Cursors",
    "HiDPI",
    "Identifier",
    "MinimumVersion",
    "Version",
)
REQUIRED_CURSOR_KEYS = (
    "FrameCount",
    "FrameDuration",
    "HotSpotX",
    "HotSpotY",
    "PointsHigh",
    "PointsWide",
    "Representations",
)
SUPPORTED_SCALES = {1, 2, 3, 4, 5, 6, 8, 10}


def validate(path: Path) -> list[str]:
    from PIL import Image

    errors: list[str] = []
    data = plistlib.loads(path.read_bytes())

    for key in REQUIRED_TOP_LEVEL:
        if key not in data:
            errors.append(f"缺少顶层键 {key}")

    if float(data.get("Version", 0)) < 2.0:
        errors.append(f"Version={data.get('Version')} 低于 Mousecape 要求的 2.0")
    if float(data.get("MinimumVersion", 0)) < 2.0:
        errors.append(f"MinimumVersion={data.get('MinimumVersion')} 低于 2.0")
    if not isinstance(data.get("Identifier"), str) or not data.get("Identifier"):
        errors.append("Identifier 必须是非空字符串")

    cursors = data.get("Cursors") or {}
    if not cursors:
        errors.append("Cursors 为空")

    rows = []
    for identifier, cursor in sorted(cursors.items()):
        for key in REQUIRED_CURSOR_KEYS:
            if key not in cursor:
                errors.append(f"{identifier}: 缺少 {key}")
        if any(key not in cursor for key in REQUIRED_CURSOR_KEYS):
            continue

        points_wide = float(cursor["PointsWide"])
        points_high = float(cursor["PointsHigh"])
        frames = int(cursor["FrameCount"])
        hot_x, hot_y = float(cursor["HotSpotX"]), float(cursor["HotSpotY"])

        if not (0 <= hot_x <= points_wide and 0 <= hot_y <= points_high):
            errors.append(
                f"{identifier}: 热点 ({hot_x},{hot_y}) 超出画布 {points_wide}x{points_high}"
            )
        if frames < 1:
            errors.append(f"{identifier}: FrameCount={frames} 非法")

        scales = []
        for index, blob in enumerate(cursor["Representations"]):
            try:
                image = Image.open(io.BytesIO(blob))
                image.load()
            except Exception as exc:  # noqa: BLE001 - 需要把任何解码失败都报出来
                errors.append(f"{identifier}: 第 {index} 个位图无法解码（{exc}）")
                continue

            scale = image.width / points_wide
            expected_height = points_high * frames * scale
            if abs(scale - round(scale)) > 1e-6 or round(scale) not in SUPPORTED_SCALES:
                errors.append(f"{identifier}: 位图宽度 {image.width} 不是 PointsWide 的整数倍")
            if abs(image.height - expected_height) > 0.5:
                errors.append(
                    f"{identifier}: 位图高 {image.height} ≠ PointsHigh×FrameCount×scale"
                    f"（期望 {expected_height:g}）"
                )
            scales.append(int(round(scale)))

        if not scales:
            errors.append(f"{identifier}: 没有任何可用位图")
        rows.append((identifier, points_wide, points_high, frames, (hot_x, hot_y), sorted(scales)))

    print(f"{path.name} · {data.get('CapeName')} · {len(cursors)} 个指针")
    print(f"{'identifier':<36}{'画布':<8}{'帧':<4}{'热点':<10}{'倍率'}")
    for identifier, wide, high, frames, hotspot, scales in rows:
        print(
            f"{identifier:<36}{f'{wide:g}x{high:g}':<8}{frames:<4}"
            f"{f'{hotspot[0]:g},{hotspot[1]:g}':<10}{','.join(map(str, scales))}"
        )
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description="校验 Mousecape .cape 主题")
    parser.add_argument("cape", nargs="?", default="dist/Naiwa-macOS.cape")
    args = parser.parse_args()

    path = Path(args.cape)
    if not path.exists():
        print(f"找不到 {path}", file=sys.stderr)
        return 2

    errors = validate(path)
    if errors:
        print("\n校验失败：")
        for error in errors:
            print(f"  - {error}")
        return 1

    print("\n校验通过：结构与 Mousecape 解析器要求一致。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
