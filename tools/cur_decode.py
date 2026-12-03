#!/usr/bin/env python3
"""Windows .cur 解析器（纯 Python，无第三方依赖）。

奶蛙上游仓库只提供 .cur（32bpp BMP + AND mask）与 1024 px 母版 PNG。
本模块负责：

1. 读取 .cur 目录表（每个尺寸的热点坐标）；
2. 解码内嵌位图（支持 32bpp BMP 与 PNG 压缩两种存法）；
3. 导出 PNG，便于与母版做像素级对照。

用法::

    python3 tools/cur_decode.py source/cur/normal_select.cur
    python3 tools/cur_decode.py source/cur --export build/cur-png
    python3 tools/cur_decode.py source/cur --check source/manifest.json
"""

from __future__ import annotations

import argparse
import io
import json
import struct
from dataclasses import dataclass
from pathlib import Path

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


@dataclass(frozen=True)
class CurImage:
    """一个 .cur 目录项：某个尺寸的光标位图及其热点。"""

    width: int
    height: int
    hotspot: tuple[int, int]
    rgba: bytes  # RGBA, row-major, top-down
    bit_count: int
    encoded_size: int

    def as_png(self) -> bytes:
        from PIL import Image

        img = Image.frombytes("RGBA", (self.width, self.height), self.rgba)
        buf = io.BytesIO()
        img.save(buf, format="PNG")
        return buf.getvalue()


def _decode_bmp_member(data: bytes, width: int, height: int) -> tuple[bytes, int]:
    """解码 ICO/CUR 里的 DIB：BITMAPINFOHEADER + XOR 位图 + AND 掩码。"""
    if len(data) < 40:
        raise ValueError("DIB 头部不完整")
    (bi_size, bi_width, bi_height, bi_planes, bi_bit_count, bi_compression) = struct.unpack_from(
        "<IiiHHI", data, 0
    )
    if bi_compression != 0:
        raise ValueError(f"不支持的 DIB 压缩方式: {bi_compression}")

    # biHeight 是 XOR + AND 两张位图的总高（各占一半）。
    xor_height = abs(bi_height) // 2
    pixel_offset = bi_size if bi_size >= 40 else 40
    clr_used = struct.unpack_from("<I", data, 32)[0]
    if bi_bit_count <= 8:
        palette_entries = clr_used or (1 << bi_bit_count)
        pixel_offset += palette_entries * 4

    if bi_bit_count == 32:
        row_bytes = bi_width * 4
        expected = row_bytes * xor_height
        raw = data[pixel_offset : pixel_offset + expected]
        if len(raw) < expected:
            raise ValueError("32bpp 像素数据被截断")
        out = bytearray(width * height * 4)
        for y in range(xor_height):
            src = raw[(xor_height - 1 - y) * row_bytes : (xor_height - y) * row_bytes]
            dst_row = y * width * 4
            for x in range(width):
                b, g, r, a = src[x * 4 : x * 4 + 4]
                out[dst_row + x * 4 : dst_row + x * 4 + 4] = bytes((r, g, b, a))
    elif bi_bit_count == 24:
        row_bytes = (bi_width * 3 + 3) & ~3
        expected = row_bytes * xor_height
        raw = data[pixel_offset : pixel_offset + expected]
        if len(raw) < expected:
            raise ValueError("24bpp 像素数据被截断")
        out = bytearray(width * height * 4)
        for y in range(xor_height):
            src = raw[(xor_height - 1 - y) * row_bytes : (xor_height - y) * row_bytes]
            dst_row = y * width * 4
            for x in range(width):
                b, g, r = src[x * 3 : x * 3 + 3]
                out[dst_row + x * 4 : dst_row + x * 4 + 4] = bytes((r, g, b, 255))
    else:
        raise ValueError(f"暂不支持的位深: {bi_bit_count}")

    # AND 掩码：1bit，行按 4 字节对齐；仅在 alpha 全 0（旧式无 alpha 图）时兜底使用。
    mask_offset = pixel_offset + xor_height * (((bi_width * bi_bit_count) + 31) // 32) * 4
    has_alpha = any(out[i] for i in range(3, len(out), 4))
    if not has_alpha and mask_offset + xor_height * (((bi_width + 31) // 32) * 4) <= len(data):
        mask_row_bytes = ((bi_width + 31) // 32) * 4
        for y in range(xor_height):
            row = data[mask_offset + (xor_height - 1 - y) * mask_row_bytes :][:mask_row_bytes]
            for x in range(width):
                bit = (row[x // 8] >> (7 - (x % 8))) & 1
                out[(y * width + x) * 4 + 3] = 0 if bit else 255

    return bytes(out), bi_bit_count


def read_cur(path: str | Path) -> list[CurImage]:
    """解析 .cur，返回按目录表顺序排列的全部尺寸。"""
    from PIL import Image

    blob = Path(path).read_bytes()
    reserved, image_type, count = struct.unpack_from("<HHH", blob, 0)
    if reserved != 0 or image_type != 2:
        raise ValueError(f"{path}: 不是合法的 .cur（type={image_type}）")

    images: list[CurImage] = []
    for index in range(count):
        b_width, b_height, _colors, _reserved, hot_x, hot_y, size, offset = struct.unpack_from(
            "<BBBBHHII", blob, 6 + 16 * index
        )
        width = b_width or 256
        height = b_height or 256
        member = blob[offset : offset + size]
        if len(member) < size:
            raise ValueError(f"{path}: 第 {index} 项数据被截断")

        if member.startswith(PNG_SIGNATURE):
            img = Image.open(io.BytesIO(member)).convert("RGBA")
            if img.size != (width, height):
                width, height = img.size
            rgba, bit_count = img.tobytes(), 32
        else:
            rgba, bit_count = _decode_bmp_member(member, width, height)

        images.append(
            CurImage(
                width=width,
                height=height,
                hotspot=(hot_x, hot_y),
                rgba=rgba,
                bit_count=bit_count,
                encoded_size=size,
            )
        )
    return images


def describe(path: str | Path) -> list[str]:
    lines = []
    for image in read_cur(path):
        lines.append(
            f"{Path(path).name}: {image.width}x{image.height} "
            f"hotspot=({image.hotspot[0]},{image.hotspot[1]}) "
            f"bpp={image.bit_count} bytes={image.encoded_size}"
        )
    return lines


def hotspot_at_256(images: list[CurImage]) -> tuple[int, int]:
    """取最大尺寸项的热点；上游 manifest 的 hotspot_256 即此值。"""
    largest = max(images, key=lambda i: i.width * i.height)
    return largest.hotspot


def check_manifest(cur_dir: str | Path, manifest_path: str | Path) -> int:
    """核对 .cur 内热点与上游 manifest 的 hotspot_256 是否一致。"""
    manifest = json.loads(Path(manifest_path).read_text(encoding="utf-8"))
    failures = 0
    for state in manifest["states"]:
        cur_path = Path(cur_dir) / state["file"]
        images = read_cur(cur_path)
        hotspot = hotspot_at_256(images)
        expected = tuple(state["hotspot_256"])
        sizes = "/".join(str(i.width) for i in images)
        status = "OK " if hotspot == expected else "BAD"
        if hotspot != expected:
            failures += 1
        print(
            f"[{status}] {state['file']:<32} sizes={sizes:<20} "
            f"hotspot={hotspot} manifest={expected}"
        )
    print(f"\n{len(manifest['states'])} 项检查完成，异常 {failures} 项")
    return failures


def main() -> int:
    parser = argparse.ArgumentParser(description="解析 Windows .cur 光标文件")
    parser.add_argument("target", help=".cur 文件或包含 .cur 的目录")
    parser.add_argument("--export", help="导出 PNG 的目录")
    parser.add_argument("--check", help="与上游 manifest.json 比对热点")
    args = parser.parse_args()

    target = Path(args.target)
    if args.check:
        cur_dir = target if target.is_dir() else target.parent
        return 1 if check_manifest(cur_dir, args.check) else 0

    files = sorted(target.glob("*.cur")) if target.is_dir() else [target]
    for path in files:
        for line in describe(path):
            print(line)
        if args.export:
            out_dir = Path(args.export)
            out_dir.mkdir(parents=True, exist_ok=True)
            for image in read_cur(path):
                dest = out_dir / f"{path.stem}_{image.width}px.png"
                dest.write_bytes(image.as_png())
            print(f"  已导出到 {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
