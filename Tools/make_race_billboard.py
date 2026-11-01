#!/usr/bin/env python3
"""Cartel "OYE · CUIDA TU MUNDO · CTM" de VUELTA AL TAJO (assets/race/ctm_billboard.png), pintado con Pillow:
fondo azul con manchas traslúcidas (plásticos flotando), "OYE" vertical a la izquierda, C-T-M grandes en blanco con
"uida", "u" y "undo" chicos pegados a cada letra y una franja blanca abajo. Sin direcciones web ni etiquetas.
Se reproduce igual cada vez (semilla propia).

    python Tools/make_race_billboard.py
    Godot --headless --path . --import
"""
from __future__ import annotations

import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "race"
W, H = 1024, 427  # el cartel mide 6 m x 2.5 m
STRIP = 38  # franja blanca de abajo

FONT_CANDIDATES = [Path("C:/Windows/Fonts/ariblk.ttf"), ROOT / "assets" / "fonts" / "Barlow-SemiBold.ttf"]


def font(size: int) -> ImageFont.FreeTypeFont:
    for path in FONT_CANDIDATES:
        if path.exists():
            return ImageFont.truetype(str(path), size)
    return ImageFont.load_default()


def background() -> Image.Image:
    rng = random.Random(4338)
    base = Image.new("RGB", (W, H - STRIP))
    px = base.load()
    for y in range(H - STRIP):
        t = y / (H - STRIP)
        for x in range(W):
            s = x / W
            px[x, y] = (int(22 + 18 * t - 6 * s), int(74 + 20 * (1 - t) - 18 * s), int(160 - 38 * t - 14 * s))
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(26):  # plásticos y bolsas flotando: manchas claras de borde suave
        cx, cy = rng.randint(-40, W + 40), rng.randint(-20, H)
        rx, ry = rng.randint(40, 150), rng.randint(25, 80)
        pts = []
        for k in range(14):
            a = k / 14 * 6.2832
            r = rng.uniform(0.7, 1.15)
            pts.append((cx + rx * r * __import__("math").cos(a), cy + ry * r * __import__("math").sin(a)))
        shade = rng.choice([(150, 205, 240), (190, 225, 250), (90, 160, 215)])
        d.polygon(pts, fill=shade + (rng.randint(28, 66),))
    layer = layer.filter(ImageFilter.GaussianBlur(9))
    out = base.convert("RGBA")
    out.alpha_composite(layer)
    return out.convert("RGB")


def draw_letters(im: Image.Image) -> None:
    shadow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ink = Image.new("RGBA", im.size, (0, 0, 0, 0))
    for layer, dx, color in ((shadow, 5, (4, 20, 60, 150)), (ink, 0, (255, 255, 255, 255))):
        d = ImageDraw.Draw(layer)
        big = font(250)
        small = font(46)
        base_y = 322  # línea de base de las letras grandes y de las chicas
        x = 112
        for letter, tail in (("C", "UIDA"), ("T", "U"), ("M", "UNDO")):
            width = d.textlength(letter, font=big)
            d.text((x + dx, base_y + dx), letter, font=big, fill=color, anchor="ls")
            tail_x = x + width * 0.93
            d.text((tail_x + dx, base_y + dx), tail, font=small, fill=color, anchor="ls")
            x = tail_x + d.textlength(tail, font=small) + 8
        # OYE vertical (se lee de abajo hacia arriba)
        tmp = Image.new("RGBA", (260, 90), (0, 0, 0, 0))
        ImageDraw.Draw(tmp).text((0, 0), "OYE", font=font(78), fill=color)
        tmp = tmp.crop(tmp.getbbox()).rotate(90, expand=True)
        layer.alpha_composite(tmp, (30 + dx, 120 + dx))
    shadow = shadow.filter(ImageFilter.GaussianBlur(4))
    im.alpha_composite(shadow)
    im.alpha_composite(ink)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    board = background().convert("RGBA")
    draw_letters(board)
    sheet = Image.new("RGB", (W, H), (244, 246, 248))
    sheet.paste(board.convert("RGB"), (0, 0))
    ImageDraw.Draw(sheet).rectangle((0, H - STRIP, W, H - STRIP + 3), fill=(20, 60, 130))
    path = OUT / "ctm_billboard.png"
    sheet.save(path)
    print(path)


if __name__ == "__main__":
    main()
