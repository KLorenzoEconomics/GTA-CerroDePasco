#!/usr/bin/env python3
"""Texturas de la ruta del taxi (Av. El Minero, borde del tajo) pintadas con Pillow, sin copiar fotos:
malla ciclónica (cerco de alambre) con transparencia.

    python Tools/make_route_textures.py
    Godot --headless --path . --import
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "route"


def chainlink() -> Image.Image:
    """4 m x 1.7 m: rombos de alambre galvanizado (celda de ~0.25 m), con borde de alambre arriba y abajo."""
    W, H = 1024, 435
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cell = 64
    wire = (190, 196, 200, 255)
    shade = (110, 116, 122, 255)
    for y in range(-cell, H + cell, cell):
        for x in range(-cell, W + cell, cell):
            cx, cy = x + cell // 2, y + cell // 2
            d.line((x, cy, cx, y), fill=wire, width=4)
            d.line((cx, y, x + cell, cy), fill=shade, width=4)
            d.line((x, cy, cx, y + cell), fill=shade, width=4)
            d.line((cx, y + cell, x + cell, cy), fill=wire, width=4)
    d.rectangle((0, 0, W, 8), fill=wire)
    d.rectangle((0, H - 8, W, H), fill=wire)
    return im


def _weather(im: Image.Image, seed: int, streaks=60, amount=36, dirt_bottom=0.35) -> Image.Image:
    """Manchas de lluvia verticales, suciedad hacia abajo y grano (reproducible)."""
    rng = random.Random(seed)
    im = im.convert("RGBA")
    over = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    for _ in range(streaks):
        x = rng.randrange(im.width)
        y = rng.randrange(int(im.height * 0.7))
        d.rectangle((x, y, x + rng.randint(1, 5), y + rng.randint(im.height // 8, im.height // 2)), fill=(40, 34, 28, rng.randint(14, amount)))
    for y in range(int(im.height * (1 - dirt_bottom)), im.height):
        a = int(70 * (y - im.height * (1 - dirt_bottom)) / (im.height * dirt_bottom))
        d.line((0, y, im.width, y), fill=(30, 26, 22, a))
    over = over.filter(ImageFilter.GaussianBlur(1.2))
    im = Image.alpha_composite(im, over).convert("RGB")
    noise = Image.frombytes("L", im.size, rng.randbytes(im.width * im.height)).filter(ImageFilter.GaussianBlur(0.7))
    grain = Image.merge("RGB", [noise] * 3)
    return Image.blend(im, grain, 0.06)


def wall_stucco(variant: int) -> Image.Image:
    """4 m x 1.6 m: muro de cerco de la Av. El Minero (como en las fotos): revoque gris desgastado con manchas de humedad, grietas, parches de
    ladrillo al descubierto y un borde superior desportillado. La variante 1 lleva letras azules pintadas a brocha (palabras ficticias, sin nombres)."""
    W, H = 1024, 410
    rng = random.Random(900 + variant)
    base = (186, 182, 170) if variant == 0 else (196, 193, 184)
    im = Image.new("RGB", (W, H), base)
    d = ImageDraw.Draw(im, "RGBA")
    for _ in range(70):  # manchas anchas de revoque más claro y más oscuro
        x, y = rng.randrange(W), rng.randrange(H)
        w, h = rng.randint(60, 260), rng.randint(30, 120)
        shade = rng.choice([(255, 255, 250, 26), (60, 56, 48, 26), (120, 112, 96, 22)])
        d.ellipse((x, y, x + w, y + h), fill=shade)
    for _ in range(5):  # parches donde cayó el revoque y se ve el ladrillo
        x, y = rng.randrange(40, W - 160), rng.randrange(120, H - 120)
        w, h = rng.randint(60, 150), rng.randint(40, 90)
        d.polygon([(x + rng.randint(-10, 10), y + rng.randint(-8, 8)), (x + w, y + rng.randint(-14, 8)), (x + w + rng.randint(-8, 12), y + h),
                   (x + rng.randint(-6, 14), y + h + rng.randint(-8, 10))], fill=(150, 98, 76, 255))
        for ry in range(y, y + h, 16):
            d.line((x, ry, x + w + 10, ry), fill=(98, 62, 50, 200), width=2)
    if variant == 1:  # letras azules a brocha: PASCO / EL MINERO
        font = ImageFont.truetype(str(ROOT / "assets" / "fonts" / "BarlowCondensed-Bold.ttf"), 150)
        text = "PASCO"
        x = 90
        for ch in text:
            dy = rng.randint(-8, 8)
            d.text((x + 2, 100 + dy + 3), ch, font=font, fill=(24, 60, 120, 120))
            d.text((x, 100 + dy), ch, font=font, fill=(34, 86, 176, 235))
            x += int(font.getlength(ch)) + rng.randint(2, 12)
        font2 = ImageFont.truetype(str(ROOT / "assets" / "fonts" / "BarlowCondensed-Bold.ttf"), 78)
        x = 520
        for ch in "EL MINERO":
            dy = rng.randint(-6, 6)
            d.text((x, 190 + dy), ch, font=font2, fill=(34, 86, 176, 225))
            x += int(font2.getlength(ch)) + rng.randint(1, 8)
    else:  # franja azul baja, como los zócalos pintados
        d.rectangle((0, H - 120, W, H - 76), fill=(46, 96, 170, 150))
    for y in range(int(H * 0.62), H):  # humedad que sube desde el suelo y mugre abajo
        a = int(90 * (y - H * 0.62) / (H * 0.38))
        d.line((0, y, W, y), fill=(52, 46, 36, a))
    for _ in range(9):  # grietas
        x, y = rng.randrange(W), rng.randrange(H // 2)
        pts = [(x, y)]
        for _ in range(rng.randint(5, 9)):
            x += rng.randint(-14, 14)
            y += rng.randint(10, 34)
            pts.append((x, y))
        d.line(pts, fill=(50, 46, 40, 190), width=2)
    for _ in range(36):  # chorreaduras de lluvia
        x = rng.randrange(W)
        d.rectangle((x, 0, x + rng.randint(1, 4), rng.randint(H // 5, H // 2)), fill=(50, 44, 36, rng.randint(14, 40)))
    d.rectangle((0, 0, W, 26), fill=(86, 80, 70, 255))  # coronación
    for x in range(0, W, 14):  # borde superior desportillado
        d.rectangle((x, 0, x + 14, rng.randint(2, 22)), fill=(0, 0, 0, 0))
    im = im.filter(ImageFilter.GaussianBlur(0.6))
    noise = Image.frombytes("L", im.size, rng.randbytes(W * H)).filter(ImageFilter.GaussianBlur(0.8))
    return Image.blend(im, Image.merge("RGB", [noise] * 3), 0.07)


def castle_shaft() -> Image.Image:
    """7 m x 34 m: fuste de concreto gris-beige con juntas de encofrado, manchas de lluvia y una tubería delgada (foto del castillo)."""
    W, H = 224, 1088
    im = Image.new("RGB", (W, H), (150, 146, 132))
    d = ImageDraw.Draw(im)
    for y in range(0, H, 96):  # juntas horizontales cada ~3 m
        d.line((0, y, W, y), fill=(120, 116, 104), width=2)
    for x in (56, 112, 168):  # juntas verticales muy tenues
        d.line((x, 0, x, H), fill=(138, 134, 122), width=1)
    d.rectangle((W - 36, 0, W - 30, H), fill=(112, 108, 100))  # tubería / cable vertical
    return _weather(im, 201, streaks=90)


def castle_cabin() -> Image.Image:
    """10 m x 9 m: caja blanca de la cima, con una franja oscura bajo el alero, hilera de ventanitas y el panel del letrero (sin texto)."""
    W, H = 512, 460
    im = Image.new("RGB", (W, H), (224, 225, 222))
    d = ImageDraw.Draw(im)
    d.rectangle((0, H - 46, W, H), fill=(88, 82, 74))  # base más oscura (sombra del alero)
    d.rectangle((0, H - 52, W, H - 46), fill=(170, 168, 160))
    for i in range(5):  # ventanitas de la hilera superior
        x = 40 + i * 54
        d.rectangle((x, 70, x + 22, 98), fill=(34, 40, 52), outline=(120, 120, 116))
    d.rectangle((W - 120, 36, W - 30, 150), fill=(190, 160, 70), outline=(70, 60, 30), width=3)  # panel del letrero
    for k in range(4):
        d.rectangle((W - 108, 52 + k * 24, W - 48 - (k % 2) * 16, 60 + k * 24), fill=(80, 64, 24))
    return _weather(im, 202, streaks=40, amount=26, dirt_bottom=0.25)


def castle_shed() -> Image.Image:
    """17 m x 6 m: galpón de calamina gris con acanaladuras verticales, mugre abajo y una franja de óxido."""
    W, H = 512, 180
    im = Image.new("RGB", (W, H), (150, 152, 148))
    d = ImageDraw.Draw(im)
    for x in range(0, W, 12):
        d.rectangle((x, 0, x + 5, H), fill=(166, 168, 164))
        d.rectangle((x + 6, 0, x + 11, H), fill=(128, 130, 128))
    d.rectangle((0, H - 22, W, H), fill=(98, 92, 82))
    return _weather(im, 203, streaks=70, amount=44, dirt_bottom=0.4)


def castle_roof() -> Image.Image:
    """18 m x 10 m: techo de calamina oxidada."""
    W, H = 512, 288
    im = Image.new("RGB", (W, H), (120, 82, 60))
    d = ImageDraw.Draw(im)
    rng = random.Random(204)
    for x in range(0, W, 14):
        d.rectangle((x, 0, x + 6, H), fill=(138, 94, 68))
        d.rectangle((x + 7, 0, x + 13, H), fill=(96, 64, 46))
    for _ in range(40):
        x, y = rng.randrange(W), rng.randrange(H)
        d.ellipse((x, y, x + rng.randint(10, 50), y + rng.randint(6, 30)), fill=(92, 60, 40))
    return _weather(im, 205, streaks=30)


def castle_annex() -> Image.Image:
    """10 m x 9 m: edificio blanco con una puerta y una ventana, manchado de lluvia."""
    W, H = 460, 414
    im = Image.new("RGB", (W, H), (226, 227, 224))
    d = ImageDraw.Draw(im)
    d.rectangle((60, 250, 120, H), fill=(44, 108, 108), outline=(70, 70, 66), width=3)  # puerta verde azulada
    d.rectangle((250, 220, 380, 310), fill=(40, 48, 58), outline=(150, 150, 146), width=4)  # ventana
    d.rectangle((0, H - 30, W, H), fill=(150, 146, 136))  # zócalo
    return _weather(im, 206, streaks=50, amount=30, dirt_bottom=0.3)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    chainlink().save(OUT / "chainlink.png", optimize=True)
    print("  assets/route/chainlink.png")
    for name, make in (("castle_shaft", castle_shaft), ("castle_cabin", castle_cabin), ("castle_shed", castle_shed),
            ("castle_roof", castle_roof), ("castle_annex", castle_annex)):
        make().save(OUT / f"{name}.png", optimize=True)
        print(f"  assets/route/{name}.png")
    for variant in (0, 1):
        wall_stucco(variant).save(OUT / f"wall_stucco_{variant}.png", optimize=True)
        print(f"  assets/route/wall_stucco_{variant}.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
