#!/usr/bin/env python3
"""把上游 Windows .cur 素材构建成 macOS 可用的 Mousecape 主题。

产物：

    assets/cursors/<state>@1x.png  …  每档像素尺寸
    dist/<主题>.cape                  Mousecape 主题包
    assets/preview.png                预览总览图
    build/report.json                 构建报告（热点、尺寸、校验和）

用法::

    python3 tools/build_theme.py                # 按 theme.json 构建
    python3 tools/build_theme.py --canvas 28    # 换画布尺寸（point）

依赖 Pillow。
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import plistlib
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

from cur_decode import read_cur  # noqa: E402

# 与 Mousecape 源码 MCDefs.m 对齐：解析器只接受 Version/MinimumVersion 2.0 的文档。
CAPE_VERSION = 1.0
CURSOR_VERSION = 2.0
CURSOR_MINIMUM_VERSION = 2.0
HOTSPOT_BASIS = 256  # 上游 manifest 的热点都以 256 px 画布为基准

# (路径, ttc 索引) —— 依次尝试，取第一个真正带有汉字字形的组合。
FONT_CANDIDATES = (
    ("/System/Library/Fonts/PingFang.ttc", 0),
    ("/System/Library/Fonts/Hiragino Sans GB.ttc", 2),  # W6
    ("/System/Library/Fonts/Hiragino Sans GB.ttc", 0),  # W3
    ("/System/Library/Fonts/STHeiti Medium.ttc", 0),
    ("/System/Library/Fonts/Supplemental/Arial Unicode.ttf", 0),
)


def round_half_up(value: float) -> int:
    return int(value + 0.5)


def has_cjk_glyph(font: ImageFont.FreeTypeFont) -> bool:
    """用 .notdef 对比判断字体是否真的有汉字字形（防止渲染成豆腐块）。"""
    def render(char: str) -> bytes:
        probe = Image.new("L", (72, 72), 0)
        ImageDraw.Draw(probe).text((6, 4), char, font=font, fill=255)
        return probe.tobytes()

    return render("奶") != render("\uffff")


def load_font(size: int) -> ImageFont.FreeTypeFont:
    for path, index in FONT_CANDIDATES:
        if not Path(path).exists():
            continue
        try:
            font = ImageFont.truetype(path, size=size, index=index)
        except OSError:
            continue
        if has_cjk_glyph(font):
            return font
    return ImageFont.load_default(size)  # type: ignore[arg-type]


def hotspot_for(source: str, canvas: int) -> tuple[int, int]:
    """热点优先级：.cur 最大尺寸项 → manifest 的 hotspot_256 → 画布中心。"""
    cur_path = ROOT / "source" / "cur" / f"{source}.cur"
    if cur_path.exists():
        largest = max(read_cur(cur_path), key=lambda image: image.width * image.height)
        hx, hy = largest.hotspot
        basis = largest.width
    else:
        manifest = json.loads((ROOT / "source" / "manifest.json").read_text(encoding="utf-8"))
        match = next(
            (state for state in manifest["states"] if state["file"] == f"{source}.cur"), None
        )
        if match is None:
            return canvas // 2, canvas // 2
        hx, hy = match["hotspot_256"]
        basis = HOTSPOT_BASIS

    scale = canvas / basis
    return (
        min(canvas, max(0, round_half_up(hx * scale))),
        min(canvas, max(0, round_half_up(hy * scale))),
    )


def png_bytes(image: Image.Image) -> bytes:
    buffer = io.BytesIO()
    image.save(buffer, format="PNG", optimize=True)
    return buffer.getvalue()


def build(theme_path: Path, canvas_override: int | None) -> dict:
    theme = json.loads(theme_path.read_text(encoding="utf-8"))
    canvas = canvas_override or int(theme["canvas"])
    scales = [int(scale) for scale in theme["scales"]]

    cursors_dir = ROOT / "assets" / "cursors"
    dist_dir = ROOT / "dist"
    build_dir = ROOT / "build"
    for directory in (cursors_dir, dist_dir, build_dir):
        directory.mkdir(parents=True, exist_ok=True)

    cape_cursors: dict[str, dict] = {}
    report_cursors: list[dict] = []

    for entry in theme["cursors"]:
        source = entry["source"]
        master_path = ROOT / "source" / "masters" / f"{source}.png"
        if not master_path.exists():
            raise SystemExit(f"缺少母版：{master_path}")

        master = Image.open(master_path).convert("RGBA")
        # 母版是满幅 1024 方图：直接等比缩放到画布，不裁切、不补边。
        images: dict[int, Image.Image] = {}
        for scale in scales:
            size = canvas * scale
            image = master.resize((size, size), Image.LANCZOS)
            images[scale] = image
            image.save(cursors_dir / f"{source}@{scale}x.png", format="PNG", optimize=True)

        hotspot = hotspot_for(source, canvas)
        report_cursors.append(
            {
                "source": source,
                "name_zh": entry["name_zh"],
                "windows_role": entry["windows_role"],
                "macos": entry.get("macos"),
                "macos_name": entry["macos_name"],
                "hotspot_points": list(hotspot),
                "canvas": canvas,
                "files": [f"assets/cursors/{source}@{scale}x.png" for scale in scales],
                "sha256": {
                    str(scale): hashlib.sha256(
                        (cursors_dir / f"{source}@{scale}x.png").read_bytes()
                    ).hexdigest()
                    for scale in scales
                },
            }
        )

        macos = entry.get("macos")
        if not macos:
            print(f"  [skip] {source:<28} macOS 无对应角色，仅导出素材")
            continue

        # 允许一个素材同时写入多个标识符（如 Link / Pointing 两种命名同时覆盖）。
        targets = [macos] if isinstance(macos, str) else list(macos)
        for target in targets:
            if target in cape_cursors:
                raise ValueError(f"重复分配的光标槽位：{target}")
            cape_cursors[target] = {
                "FrameCount": 1,
                "FrameDuration": float(theme.get("frame_duration", 1.0)),
                "HotSpotX": float(hotspot[0]),
                "HotSpotY": float(hotspot[1]),
                "PointsHigh": float(canvas),
                "PointsWide": float(canvas),
                # Mousecape 用 pixelsWide / PointsWide 反推倍率，这里直接存原始 PNG。
                "Representations": [png_bytes(images[scale]) for scale in scales],
            }
            print(f"  [ok]   {source:<28} → {target:<34} hotspot={hotspot}")

    if not cape_cursors:
        raise SystemExit("没有任何光标被映射，请检查 theme.json 的 macos 字段")

    cape = {
        "Author": theme["author"],
        "CapeName": theme["cape_name"],
        "CapeVersion": float(CAPE_VERSION),
        "Cloud": False,
        "HiDPI": True,
        "Identifier": theme["identifier"],
        "MinimumVersion": float(CURSOR_MINIMUM_VERSION),
        "Version": float(CURSOR_VERSION),
        "Cursors": cape_cursors,
    }

    cape_name = theme.get("cape_file") or "Naiwa-macOS.cape"
    cape_path = dist_dir / cape_name
    cape_path.write_bytes(plistlib.dumps(cape, fmt=plistlib.FMT_XML, sort_keys=True))

    render_preview(theme, report_cursors, ROOT / "assets" / "preview.png")

    report = {
        "theme": theme["cape_name"],
        "cape": str(cape_path.relative_to(ROOT)),
        "identifier": theme["identifier"],
        "canvas_points": canvas,
        "scales": scales,
        "slots": len(cape_cursors),
        "mapped": sum(bool(row["macos"]) for row in report_cursors),
        "skipped": sum(not row["macos"] for row in report_cursors),
        "cape_sha256": hashlib.sha256(cape_path.read_bytes()).hexdigest(),
        "cursors": report_cursors,
    }
    (build_dir / "report.json").write_text(
        json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    return report


def render_preview(theme: dict, cursors: list[dict], dest: Path) -> None:
    """README 用总览图：深色底 + 每格光标 + 中文状态名 + 热点小点。"""
    cols, cell_w, cell_h = 5, 218, 236
    pad_x, pad_y = 28, 96
    rows = (len(cursors) + cols - 1) // cols
    width = pad_x * 2 + cols * cell_w
    height = pad_y + rows * cell_h + 56

    sheet = Image.new("RGBA", (width, height), (19, 21, 27, 255))
    draw = ImageDraw.Draw(sheet)
    title_font = load_font(30)
    label_font = load_font(21)
    small_font = load_font(14)

    draw.text(
        (pad_x, 26),
        f"{theme['cape_name']} Cursors · macOS",
        font=title_font,
        fill=(238, 240, 245, 255),
    )
    draw.text(
        (pad_x, 66),
        "Mousecape 主题 · 素材来自 github.com/65636/naiwa-cursor",
        font=small_font,
        fill=(138, 146, 162, 255),
    )

    for index, cursor in enumerate(cursors):
        col, row = index % cols, index // cols
        x = pad_x + col * cell_w
        y = pad_y + row * cell_h

        tile = (x, y, x + cell_w - 14, y + cell_h - 52)
        draw.rounded_rectangle(tile, radius=14, fill=(28, 31, 39, 255), outline=(48, 53, 66, 255))

        icon_path = ROOT / "assets" / "cursors" / f"{cursor['source']}@2x.png"
        icon = Image.open(icon_path).convert("RGBA")
        target = 108
        icon = icon.resize((target, target), Image.LANCZOS)
        cx = (tile[0] + tile[2] - target) // 2
        cy = (tile[1] + tile[3] - target) // 2
        sheet.alpha_composite(icon, (cx, cy))

        # 热点用 6 px 品红点标出，便于核对定位。
        hx, hy = cursor["hotspot_points"]
        canvas = cursor["canvas"]
        dot_x = cx + hx * target / canvas
        dot_y = cy + hy * target / canvas
        draw.ellipse((dot_x - 3, dot_y - 3, dot_x + 3, dot_y + 3), fill=(255, 92, 190, 235))

        label_y = tile[3] + 10
        draw.text((x + 2, label_y), cursor["name_zh"], font=label_font, fill=(232, 235, 242, 255))
        mapped = cursor["macos"] is not None
        draw.text(
            (x + 2, label_y + 26),
            cursor["macos_name"] if mapped else "未映射 · macOS 无此角色",
            font=small_font,
            fill=(124, 200, 255, 255) if mapped else (170, 128, 128, 255),
        )

    draw.text(
        (pad_x, height - 38),
        f"画布 {theme['canvas']} pt · 位图 {', '.join(str(s) + 'x' for s in theme['scales'])} · 品红点为热点",
        font=small_font,
        fill=(110, 117, 132, 255),
    )

    sheet.convert("RGB").save(dest, format="PNG", optimize=True)


def main() -> int:
    parser = argparse.ArgumentParser(description="构建奶蛙 macOS 光标主题")
    parser.add_argument("--theme", default=str(ROOT / "theme.json"))
    parser.add_argument("--canvas", type=int, default=None, help="覆盖画布边长（point）")
    args = parser.parse_args()

    print(f"构建主题：{args.theme}")
    report = build(Path(args.theme), args.canvas)
    print(
        f"\n完成：{report['mapped']} 款素材映射至 {report['slots']} 个槽位，{report['skipped']} 个跳过\n"
        f"  {ROOT / report['cape']}\n  assets/preview.png\n  build/report.json"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
