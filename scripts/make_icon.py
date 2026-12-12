#!/usr/bin/env python3
"""Generate TolaSIGN app icons and a README hero image.

The artwork is intentionally simple: a geometric T with a signature stroke
over a deep teal-black gradient. Everything is drawn at 3x and downsampled so
the edges stay clean at small sizes.
"""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "TolaSIGN" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset"
DOCS = ROOT / "docs"
FONT_BOLD = Path("C:/Windows/Fonts/segoeuib.ttf")
FONT_REGULAR = Path("C:/Windows/Fonts/segoeui.ttf")

SCALE = 3
SIZE = 1024


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def radial_background(
    width: int,
    height: int,
    inner: tuple[int, int, int],
    outer: tuple[int, int, int],
) -> Image.Image:
    y, x = np.mgrid[0:height, 0:width].astype(np.float32)
    cx, cy = width * 0.36, height * 0.28
    dx = (x - cx) / (width * 0.78)
    dy = (y - cy) / (height * 0.78)
    distance = np.sqrt(dx * dx + dy * dy)
    t = np.clip(distance, 0.0, 1.0) ** 1.25
    arr = np.zeros((height, width, 3), dtype=np.float32)
    for channel in range(3):
        arr[..., channel] = lerp(inner[channel], outer[channel], t)
    return Image.fromarray(arr.astype(np.uint8), "RGB")


def add_glow(base: Image.Image, center: tuple[int, int], radius: int, color: tuple[int, int, int], opacity: int) -> None:
    glow = Image.new("RGBA", base.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(glow)
    x, y = center
    draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=(*color, opacity))
    glow = glow.filter(ImageFilter.GaussianBlur(radius * 0.55))
    base.alpha_composite(glow)


def text_mask(size: int, text: str, font_path: Path, font_size: int, offset_y: int = 0) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(mask)
    font = ImageFont.truetype(str(font_path), font_size)
    bbox = draw.textbbox((0, 0), text, font=font)
    w = bbox[2] - bbox[0]
    h = bbox[3] - bbox[1]
    draw.text(((size - w) / 2 - bbox[0], (size - h) / 2 - bbox[1] + offset_y), text, font=font, fill=255)
    return mask


def gradient_layer(size: int, top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    grad = Image.new("RGB", (1, size))
    for y in range(size):
        t = y / max(1, size - 1)
        grad.putpixel((0, y), tuple(int(lerp(top[i], bottom[i], t)) for i in range(3)))
    return grad.resize((size, size), Image.Resampling.BILINEAR).convert("RGBA")


def draw_signature(layer: Image.Image, scale: int, color: tuple[int, int, int, int], width: int) -> None:
    draw = ImageDraw.Draw(layer)
    points = []
    # Cubic-ish swoop across the mark, sampled and smoothed.
    for i in range(121):
        t = i / 120
        x = lerp(238, 792, t) * scale
        y = (
            742
            - 218 * t
            + 74 * math.sin(t * math.pi)
            - 46 * t * t
        ) * scale
        points.append((x, y))
    draw.line(points, fill=color, width=width * scale, joint="curve")
    for point in (points[0], points[-1]):
        r = width * scale * 0.52
        draw.ellipse((point[0] - r, point[1] - r, point[0] + r, point[1] + r), fill=color)


def make_icon(mode: str = "light") -> Image.Image:
    size = SIZE * SCALE
    if mode == "light":
        base = radial_background(size, size, (18, 42, 47), (4, 7, 9)).convert("RGBA")
        add_glow(base, (int(size * 0.30), int(size * 0.24)), int(size * 0.38), (44, 236, 190), 44)
        add_glow(base, (int(size * 0.80), int(size * 0.82)), int(size * 0.34), (38, 110, 255), 28)
        glyph_top, glyph_bottom = (122, 255, 214), (40, 208, 176)
        stroke = (236, 255, 250, 235)
    elif mode == "dark":
        base = radial_background(size, size, (9, 20, 24), (2, 3, 5)).convert("RGBA")
        add_glow(base, (int(size * 0.30), int(size * 0.24)), int(size * 0.35), (35, 190, 156), 30)
        add_glow(base, (int(size * 0.80), int(size * 0.82)), int(size * 0.32), (28, 80, 200), 20)
        glyph_top, glyph_bottom = (96, 226, 190), (28, 156, 134)
        stroke = (220, 255, 245, 220)
    elif mode == "tinted":
        base = Image.new("RGBA", (size, size), (10, 12, 13, 255))
        glyph_top, glyph_bottom = (245, 245, 245), (185, 185, 185)
        stroke = (255, 255, 255, 235)
    else:
        raise ValueError(mode)

    # Soft vignette and a hairline frame.
    vignette = Image.new("L", (size, size), 0)
    vdraw = ImageDraw.Draw(vignette)
    vdraw.ellipse(
        (-size * 0.22, -size * 0.22, size * 1.22, size * 1.22),
        fill=255,
    )
    vignette = vignette.filter(ImageFilter.GaussianBlur(size * 0.12))
    dark = Image.new("RGBA", (size, size), (0, 0, 0, 72))
    base = Image.composite(base, Image.alpha_composite(base, dark), vignette)

    frame = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    fdraw = ImageDraw.Draw(frame)
    inset = 44 * SCALE
    fdraw.rounded_rectangle(
        (inset, inset, size - inset, size - inset),
        radius=210 * SCALE,
        outline=(255, 255, 255, 20),
        width=max(1, 2 * SCALE),
    )
    base.alpha_composite(frame)

    # The T.
    mask = text_mask(size, "T", FONT_BOLD, int(610 * SCALE), offset_y=-10 * SCALE)
    glyph = gradient_layer(size, glyph_top, glyph_bottom)
    glyph.putalpha(mask)
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    shadow.putalpha(mask.filter(ImageFilter.GaussianBlur(26 * SCALE)))
    shadow = Image.composite(Image.new("RGBA", (size, size), (0, 30, 25, 150)), Image.new("RGBA", (size, size), (0, 0, 0, 0)), shadow.getchannel("A"))
    base.alpha_composite(shadow)
    base.alpha_composite(glyph)

    # Signature stroke and an accent dot.
    signature = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw_signature(signature, SCALE, stroke, 20)
    base.alpha_composite(signature.filter(ImageFilter.GaussianBlur(0.6 * SCALE)))
    base.alpha_composite(signature)

    accent = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    adraw = ImageDraw.Draw(accent)
    cx, cy, r = int(size * 0.765), int(size * 0.275), int(23 * SCALE)
    adraw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(122, 255, 214, 230))
    adraw.ellipse((cx - r // 2, cy - r // 2, cx + r // 2, cy + r // 2), fill=(255, 255, 255, 245))
    base.alpha_composite(accent)

    return base.convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def make_hero(icon: Image.Image) -> Image.Image:
    width, height = 1600, 760
    bg = radial_background(width, height, (16, 36, 42), (3, 5, 7)).convert("RGBA")
    add_glow(bg, (int(width * 0.18), int(height * 0.22)), 520, (44, 236, 190), 36)
    add_glow(bg, (int(width * 0.78), int(height * 0.78)), 480, (40, 110, 255), 24)
    big = icon.resize((430, 430), Image.Resampling.LANCZOS).convert("RGBA")
    icon_mask = Image.new("L", big.size, 0)
    ImageDraw.Draw(icon_mask).rounded_rectangle((0, 0, big.size[0], big.size[1]), radius=96, fill=255)
    big.putalpha(icon_mask)
    shadow = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.rounded_rectangle((190, 190, 620, 620), radius=96, fill=(0, 0, 0, 130))
    shadow = shadow.filter(ImageFilter.GaussianBlur(42))
    bg.alpha_composite(shadow)
    bg.alpha_composite(big, (190, 190))

    draw = ImageDraw.Draw(bg)
    title_font = ImageFont.truetype(str(FONT_BOLD), 138)
    sub_font = ImageFont.truetype(str(FONT_REGULAR), 42)
    tag_font = ImageFont.truetype(str(FONT_BOLD), 24)
    draw.text((710, 250), "TolaSIGN", font=title_font, fill=(242, 255, 251, 255))
    draw.text((716, 410), "Sign IPAs on-device. Keep your keys close.", font=sub_font, fill=(188, 208, 204, 255))
    tag = "  iOS  •  LOCAL  •  PRIVATE  "
    bbox = draw.textbbox((0, 0), tag, font=tag_font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    draw.rounded_rectangle((716, 500, 716 + tw + 34, 500 + th + 26), radius=24, fill=(40, 95, 82, 140), outline=(110, 240, 200, 80), width=2)
    draw.text((733, 510), tag, font=tag_font, fill=(160, 255, 226, 255))
    draw.text((716, 624), "TolaSIGN  /  v0.1", font=ImageFont.truetype(str(FONT_REGULAR), 26), fill=(105, 130, 126, 255))
    return bg.convert("RGB")


def main() -> None:
    ASSETS.mkdir(parents=True, exist_ok=True)
    DOCS.mkdir(parents=True, exist_ok=True)
    light = make_icon("light")
    dark = make_icon("dark")
    tinted = make_icon("tinted")
    light.save(ASSETS / "AppIcon-1024.png", optimize=True)
    dark.save(ASSETS / "AppIcon-1024-dark.png", optimize=True)
    tinted.save(ASSETS / "AppIcon-1024-tinted.png", optimize=True)
    make_hero(light).save(DOCS / "hero.png", optimize=True)
    print(f"Wrote icons to {ASSETS}")
    print(f"Wrote hero to {DOCS / 'hero.png'}")


if __name__ == "__main__":
    main()
