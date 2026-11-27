#!/usr/bin/env python3
"""アプリアイコン（1024x1024・RGB・透過なし）をつくる。

深夜の藍に、細い月と、ふたりを結ぶ弧。文字は入れない。
App Store の要件どおり、角は付けない（端末側で丸められる）。
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png"

SIZE = 1024
SCALE = 3  # 大きく描いて縮め、輪郭をなめらかにする

TOP = (10, 14, 22)
BOTTOM = (21, 29, 45)
MOON = (237, 230, 214)
ARC = (102, 124, 160)
DOT = (222, 216, 202)


def vertical_gradient(width: int, height: int, top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    base = Image.new("RGB", (1, height))
    for y in range(height):
        ratio = y / max(1, height - 1)
        base.putpixel(
            (0, y),
            (
                round(top[0] + (bottom[0] - top[0]) * ratio),
                round(top[1] + (bottom[1] - top[1]) * ratio),
                round(top[2] + (bottom[2] - top[2]) * ratio),
            ),
        )
    return base.resize((width, height), Image.Resampling.BILINEAR)


def glow(width: int, height: int, center: tuple[float, float], radius: float, strength: int) -> Image.Image:
    """月のまわりの、ごく弱い光。"""
    layer = Image.new("L", (width, height), 0)
    draw = ImageDraw.Draw(layer)
    steps = 18
    for index in range(steps, 0, -1):
        ratio = index / steps
        r = radius * ratio
        value = round(strength * (1 - ratio) ** 2)
        draw.ellipse(
            [center[0] - r, center[1] - r, center[0] + r, center[1] + r],
            fill=value,
        )
    layer = layer.filter(ImageFilter.GaussianBlur(radius * 0.12))
    tint = Image.new("RGB", (width, height), (58, 74, 104))
    return tint, layer


def main() -> int:
    width = height = SIZE * SCALE
    image = vertical_gradient(width, height, TOP, BOTTOM).convert("RGB")

    center = (width * 0.5, height * 0.42)
    moon_radius = width * 0.215

    # 背景の光
    tint, mask = glow(width, height, center, moon_radius * 2.6, strength=46)
    image = Image.composite(tint, image, mask)

    # 月（三日月）
    moon_layer = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(moon_layer)
    draw.ellipse(
        [
            center[0] - moon_radius,
            center[1] - moon_radius,
            center[0] + moon_radius,
            center[1] + moon_radius,
        ],
        fill=MOON + (255,),
    )
    cut_radius = moon_radius * 1.02
    cut_center = (center[0] + moon_radius * 0.30, center[1] - moon_radius * 0.16)
    draw.ellipse(
        [
            cut_center[0] - cut_radius,
            cut_center[1] - cut_radius,
            cut_center[0] + cut_radius,
            cut_center[1] + cut_radius,
        ],
        fill=(0, 0, 0, 0),
    )
    image = Image.alpha_composite(image.convert("RGBA"), moon_layer).convert("RGB")

    # 月をかすめて通る、細い軌道。バトンを渡す線。
    arc_layer = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(arc_layer)
    orbit_center = (width * 0.5, height * 0.575)
    ax = width * 0.415
    by = height * 0.150
    ring = [
        orbit_center[0] - ax,
        orbit_center[1] - by,
        orbit_center[0] + ax,
        orbit_center[1] + by,
    ]
    draw.ellipse(ring, outline=ARC + (105,), width=max(2, round(width * 0.0075)))

    dot_radius = width * 0.0175
    radians = math.radians(38)
    dot_center = (orbit_center[0] + ax * math.cos(radians), orbit_center[1] + abs(by) * math.sin(radians))
    draw.ellipse(
        [
            dot_center[0] - dot_radius,
            dot_center[1] - dot_radius,
            dot_center[0] + dot_radius,
            dot_center[1] + dot_radius,
        ],
        fill=DOT + (235,),
    )
    arc_layer = arc_layer.rotate(-11, resample=Image.Resampling.BICUBIC, center=(width * 0.5, height * 0.5))
    image = Image.alpha_composite(image.convert("RGBA"), arc_layer).convert("RGB")

    # 仕上げ
    image = image.resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    image = image.convert("RGB")  # 透過なし
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    image.save(OUTPUT, format="PNG", optimize=True)

    with Image.open(OUTPUT) as check:
        print(f"{OUTPUT.relative_to(ROOT)}  {check.size[0]}x{check.size[1]}  mode={check.mode}")
        if check.mode != "RGB" or check.size != (SIZE, SIZE):
            raise SystemExit("アイコンの形式が条件と違います")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
