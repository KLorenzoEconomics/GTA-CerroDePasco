#!/usr/bin/env python3
"""Texturas del Terminal Terrestre a partir del video 360 (reference/terminal/video/), SIN copiar las fachadas: se pintan con Pillow
imitando solo los colores y las proporciones (amarillo y azul de los quioscos, arcos azules de dos pisos, ladrillo y bloque de los
edificios del fondo, calamina oxidada). Así no hay letreros ni marcas reales y la semilla fija deja los PNG reproducibles.
Solo el piso de concreto sale de un recorte del video (sin letreros).

    python Tools/make_terminal_video_textures.py
    Godot --headless --path . --import

Todas se repiten en horizontal sin costura (`building()` de dev/build_terminal_town.gd las estira por metros: el ancho de la
textura en metros es `tile_w`, el alto es el del edificio).
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
FRAMES = ROOT / "reference" / "terminal" / "video"
OUT = ROOT / "assets" / "terminal"

YELLOW = (236, 196, 38)
BLUE = (28, 84, 196)
BLUE_DARK = (18, 52, 128)
GLASS = (196, 222, 232)
WARM = (255, 214, 130)
RUST = (138, 66, 38)


def grain(im: Image.Image, seed: int, amount: float = 0.12) -> Image.Image:
    """Ruido de película y manchas verticales de lluvia (reproducible)."""
    rng = random.Random(seed)
    noise = Image.frombytes("L", im.size, rng.randbytes(im.width * im.height)).filter(ImageFilter.GaussianBlur(0.8))
    noise = noise.point(lambda v: 128 + int((v - 128) * 0.6))
    rgb = im.convert("RGB")
    over = Image.merge("RGB", [noise] * 3)
    out = Image.blend(rgb, Image.blend(rgb, over, 0.5), amount * 2)
    # chorreaduras verticales oscuras
    d = ImageDraw.Draw(out, "RGBA")
    for _ in range(im.width // 18):
        x = rng.randrange(im.width)
        y = rng.randrange(im.height)
        d.rectangle((x, y, x + rng.randint(1, 3), y + rng.randint(20, 90)), fill=(0, 0, 0, rng.randint(10, 28)))
    return out


MUTE_SATURATION = 0.55  # estilo GTA IV: colores sucios y mates, nada de amarillos y azules de caramelo
MUTE_CONTRAST = 0.93
MUTE_BRIGHTNESS = 0.95


def mute(im: Image.Image) -> Image.Image:
    """Apaga la saturación y aplana un poco el contraste (reproducible: no usa azar)."""
    im = ImageEnhance.Color(im).enhance(MUTE_SATURATION)
    im = ImageEnhance.Contrast(im).enhance(MUTE_CONTRAST)
    return ImageEnhance.Brightness(im).enhance(MUTE_BRIGHTNESS)


def save(im: Image.Image, name: str, muted: bool = True) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    im = im.convert("RGB")
    if muted:
        im = mute(im)
    im.save(OUT / f"{name}.png", optimize=True)
    print(f"  assets/terminal/{name}.png  {im.size}")


def shade(c, k: float):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def kiosk_row() -> Image.Image:
    """12 m x 3.6 m: cuatro quioscos amarillos de 3 m, persiana azul, ventanita, rótulo sin texto y alero de calamina."""
    W, H = 1024, 307
    px = W / 12.0
    im = Image.new("RGB", (W, H), YELLOW)
    d = ImageDraw.Draw(im)
    rng = random.Random(11)
    signs = [(40, 100, 190), (230, 230, 225), (30, 130, 80), (220, 190, 40)]
    for i in range(4):
        x0 = int(i * 3 * px)
        # pilastra azul entre quioscos
        d.rectangle((x0, 0, x0 + 14, H), fill=BLUE)
        # alero de calamina oxidada con su sombra
        d.rectangle((x0, 0, x0 + int(3 * px), 38), fill=shade(RUST, 0.7))
        for sx in range(x0, x0 + int(3 * px), 9):
            d.line((sx, 0, sx, 38), fill=shade(RUST, rng.uniform(0.5, 0.95)), width=3)
        d.rectangle((x0, 38, x0 + int(3 * px), 52), fill=shade(YELLOW, 0.55))
        # rótulo (sin texto) con franjas de color
        sc = signs[i]
        d.rectangle((x0 + 70, 62, x0 + 200, 100), fill=sc, outline=(20, 20, 20))
        d.rectangle((x0 + 76, 68, x0 + 194, 74), fill=shade(sc, 1.3))
        d.rectangle((x0 + 76, 84, x0 + 150, 90), fill=shade(sc, 0.6))
        # persiana azul (puerta)
        dx0, dx1 = x0 + 28, x0 + 28 + int(1.5 * px)
        d.rectangle((dx0, 108, dx1, H - 6), fill=BLUE)
        for y in range(112, H - 6, 12):
            d.line((dx0, y, dx1, y), fill=BLUE_DARK, width=2)
        d.rectangle((dx0 - 4, 104, dx1 + 4, 110), fill=BLUE_DARK)
        # ventanita iluminada
        wx0 = dx1 + 26
        d.rectangle((wx0, 130, wx0 + 64, 200), fill=WARM, outline=BLUE, width=4)
        d.line((wx0 + 32, 130, wx0 + 32, 200), fill=BLUE, width=3)
        # zócalo oscuro
        d.rectangle((x0, H - 8, x0 + int(3 * px), H), fill=(60, 52, 40))
    d.rectangle((W - 14, 0, W, H), fill=BLUE)
    return grain(im, 21)


def blue_hall() -> Image.Image:
    """16 m x 8.2 m: planta baja con cuatro arcos (persianas azules al fondo) y planta alta de vidrio con baranda y luz fría."""
    W, H = 1024, 525
    px = W / 16.0
    im = Image.new("RGB", (W, H), BLUE)
    d = ImageDraw.Draw(im)
    rng = random.Random(5)
    split = 270  # y donde acaba la planta alta
    # --- planta alta: ventanales entre columnas azules
    d.rectangle((0, 0, W, 34), fill=BLUE_DARK)  # parapeto
    for i in range(4):
        x0 = int(i * 4 * px)
        gx0, gx1 = x0 + 22, x0 + int(4 * px) - 2
        d.rectangle((gx0, 52, gx1, split - 62), fill=GLASS)
        # cielo raso con paneles de luz
        for lx in range(gx0 + 18, gx1 - 30, 70):
            d.rectangle((lx, 62, lx + 38, 70), fill=(255, 255, 245))
        # algunos cuadros / pantallas dentro
        if i % 2 == 0:
            d.rectangle((gx0 + 60, 96, gx0 + 120, 150), fill=(60, 90, 160), outline=(230, 230, 230))
        else:
            d.rectangle((gx0 + 40, 100, gx0 + 80, 170), fill=(190, 60, 70))
        # baranda de vidrio y pasamanos
        d.rectangle((gx0, split - 62, gx1, split - 56), fill=(210, 215, 220))
        for bx in range(gx0, gx1, 22):
            d.line((bx, split - 56, bx, split - 28), fill=(170, 178, 186), width=2)
        d.line((gx0, split - 28, gx1, split - 28), fill=(210, 215, 220), width=3)
        d.rectangle((x0, 0, x0 + 20, split), fill=BLUE)  # columna
    d.rectangle((0, split - 24, W, split), fill=BLUE_DARK)  # losa
    # --- planta baja: arcos
    d.rectangle((0, split, W, H), fill=BLUE)
    for i in range(4):
        cx = int((i * 4 + 2) * px)
        r = int(1.5 * px)
        top = split + 36
        d.rectangle((cx - r - 10, top - 10 + r, cx + r + 10, H), fill=shade(BLUE, 1.15))  # marco del arco
        d.ellipse((cx - r - 10, top - 10, cx + r + 10, top + 2 * r - 10), fill=shade(BLUE, 1.15))
        d.rectangle((cx - r, top + r, cx + r, H), fill=(26, 24, 34))
        d.ellipse((cx - r, top, cx + r, top + 2 * r), fill=(26, 24, 34))
        if i % 2 == 0:  # persiana cerrada
            d.rectangle((cx - r + 18, top + r + 10, cx + r - 18, H), fill=BLUE_DARK)
            for y in range(top + r + 14, H, 12):
                d.line((cx - r + 18, y, cx + r - 18, y), fill=(14, 38, 98), width=2)
        else:  # local abierto, luz cálida al fondo
            d.rectangle((cx - r + 14, top + r + 6, cx + r - 14, H), fill=(120, 84, 48))
            d.rectangle((cx - r + 30, top + r + 20, cx + r - 30, top + r + 80), fill=WARM)
        # cartelito amarillo sin texto sobre el arco
        d.rectangle((cx - 20, split + 8, cx + 20, split + 22), fill=(236, 190, 30), outline=(30, 30, 30))
    d.rectangle((0, H - 10, W, H), fill=(40, 40, 46))
    return grain(im, 31)


def yellow_corner() -> Image.Image:
    """10 m x 10 m: pared amarilla con una franja vertical de vidrio cuadriculado."""
    W = H = 512
    im = Image.new("RGB", (W, H), YELLOW)
    d = ImageDraw.Draw(im)
    gx0, gx1 = 60, 230
    d.rectangle((gx0 - 8, 40, gx1 + 8, H - 20), fill=(60, 60, 64))
    d.rectangle((gx0, 48, gx1, H - 28), fill=(170, 205, 222))
    for x in range(gx0, gx1, 34):
        d.line((x, 48, x, H - 28), fill=(70, 74, 80), width=3)
    for y in range(48, H - 28, 46):
        d.line((gx0, y, gx1, y), fill=(70, 74, 80), width=3)
    for y in range(80, H - 60, 92):  # luz del interior
        d.rectangle((gx0 + 6, y, gx1 - 6, y + 20), fill=(235, 245, 240))
    d.rectangle((300, 300, 420, H), fill=BLUE)  # persiana
    for y in range(306, H, 12):
        d.line((300, y, 420, y), fill=BLUE_DARK, width=2)
    return grain(im, 41)


def blue_wall_low() -> Image.Image:
    """10 m x 3.4 m: muro azul con franja amarilla abajo y tableros naranja (el muro del fondo de los buses)."""
    W, H = 1024, 348
    im = Image.new("RGB", (W, H), BLUE)
    d = ImageDraw.Draw(im)
    rng = random.Random(8)
    d.rectangle((0, 0, W, 30), fill=shade(RUST, 0.6))
    for sx in range(0, W, 9):
        d.line((sx, 0, sx, 30), fill=shade(RUST, rng.uniform(0.5, 1.0)), width=3)
    d.rectangle((0, 30, W, 44), fill=shade(BLUE, 0.6))
    d.rectangle((0, H - 90, W, H), fill=YELLOW)
    d.rectangle((0, H - 96, W, H - 90), fill=BLUE_DARK)
    for x0 in (120, 620):
        d.rectangle((x0, H - 200, x0 + 220, H - 100), fill=(230, 150, 30), outline=BLUE_DARK, width=4)
        d.line((x0 + 110, H - 200, x0 + 110, H - 100), fill=BLUE_DARK, width=4)
    for x in range(0, W, 256):
        d.rectangle((x, 44, x + 10, H), fill=shade(BLUE, 0.8))
    return grain(im, 51)


def _bricks(d: ImageDraw.ImageDraw, box, base, rng: random.Random, bw=30, bh=10) -> None:
    x0, y0, x1, y1 = box
    row = 0
    for y in range(y0, y1, bh):
        off = (bw // 2) if row % 2 else 0
        for x in range(x0 - off, x1, bw):
            k = rng.uniform(0.82, 1.12)
            c = shade(base, k)
            d.rectangle((max(x, x0), y, min(x + bw - 2, x1), min(y + bh - 2, y1)), fill=c)
        row += 1


def _blocks(d: ImageDraw.ImageDraw, box, base, rng: random.Random, bw=44, bh=22) -> None:
    x0, y0, x1, y1 = box
    row = 0
    for y in range(y0, y1, bh):
        off = (bw // 2) if row % 2 else 0
        for x in range(x0 - off, x1, bw):
            k = rng.uniform(0.9, 1.08)
            d.rectangle((max(x, x0), y, min(x + bw - 3, x1), min(y + bh - 3, y1)), fill=shade(base, k))
        row += 1


def block_building(seed: int, brick: bool) -> Image.Image:
    """12 m x 16 m: cinco pisos autoconstruidos; abajo bloque gris, arriba ladrillo (o todo bloque); ventanas con luz esporádica."""
    W, H = 768, 1024
    rng = random.Random(seed)
    im = Image.new("RGB", (W, H), (110, 108, 100))
    d = ImageDraw.Draw(im)
    floor_h = H // 5
    for f in range(5):  # f = 0 arriba
        y0, y1 = f * floor_h, (f + 1) * floor_h
        use_brick = brick and f < 4 and (f != 3 or rng.random() < 0.6)
        if use_brick:
            _bricks(d, (0, y0, W, y1), (172, 92, 62), rng)
        else:
            _blocks(d, (0, y0, W, y1), (142, 140, 130) if rng.random() < 0.7 else (152, 150, 134), rng)
        # tarrajeo (revoque) parcial pintado
        if rng.random() < 0.45:
            px0 = rng.randrange(0, W // 2)
            col = rng.choice([(206, 176, 170), (178, 202, 176), (214, 210, 196), (186, 198, 214)])
            d.rectangle((px0, y0, px0 + rng.randint(120, 320), y1), fill=col)
        d.rectangle((0, y1 - 8, W, y1 - 2), fill=(70, 68, 64))  # losa
        # ventanas
        cols = [90, 270, 450, 630]
        rng.shuffle(cols)
        for cx in cols[: rng.randint(2, 4)]:
            ww, wh = rng.randint(70, 96), rng.randint(70, 92)
            wy = y0 + 46 + rng.randint(-8, 10)
            lit = rng.random() < 0.28
            glass = rng.choice([(255, 206, 120), (190, 235, 200), (235, 235, 215)]) if lit else (22, 24, 30)
            d.rectangle((cx - ww // 2 - 4, wy - 4, cx + ww // 2 + 4, wy + wh + 4), fill=(60, 56, 50))
            d.rectangle((cx - ww // 2, wy, cx + ww // 2, wy + wh), fill=glass)
            if rng.random() < 0.5:
                d.line((cx, wy, cx, wy + wh), fill=(60, 56, 50), width=3)
    # fierros al aire en el borde superior
    for x in range(30, W, 90):
        if rng.random() < 0.6:
            d.rectangle((x, 0, x + 4, 22), fill=(92, 52, 32))
    return grain(im, seed + 100, 0.1)


def roof_rust() -> Image.Image:
    W = H = 512
    rng = random.Random(61)
    im = Image.new("RGB", (W, H), RUST)
    d = ImageDraw.Draw(im)
    for x in range(0, W, 16):
        k = rng.uniform(0.7, 1.1)
        d.rectangle((x, 0, x + 7, H), fill=shade(RUST, k * 1.1))
        d.rectangle((x + 8, 0, x + 15, H), fill=shade(RUST, k * 0.65))
    return grain(im, 62, 0.16)


def concrete_from_video() -> Image.Image | None:
    src = FRAMES / "f44.jpg"
    if not src.exists():
        return None
    im = Image.open(src).convert("RGB").crop((800, 500, 1180, 690))  # concreto con grietas, sin el rótulo del video
    im = im.resize((im.width * 2, im.height * 2), Image.LANCZOS).filter(ImageFilter.UnsharpMask(2, 50, 3))
    # espejo en los dos sentidos: se repite sin costura
    w, h = im.size
    big = Image.new("RGB", (w * 2, h * 2))
    big.paste(im, (0, 0))
    big.paste(im.transpose(Image.FLIP_LEFT_RIGHT), (w, 0))
    big.paste(im.transpose(Image.FLIP_TOP_BOTTOM), (0, h))
    big.paste(im.transpose(Image.ROTATE_180), (w, h))
    big.thumbnail((1024, 1024), Image.LANCZOS)
    g = big.convert("L")  # concreto gris cálido (la foto tira a verde por la luz de sodio)
    big = Image.merge("RGB", [g.point(lambda v, k=k: min(255, int(v * k))) for k in (1.0, 0.97, 0.9)])
    return ImageEnhance.Brightness(big).enhance(0.85)


def iron_gate() -> Image.Image:
    """Hoja de reja blanca con celosía de rombos (3.0 m x 2.4 m), con transparencia: marco, travesaño al medio y diagonales cruzadas."""
    W, H = 640, 512
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    bar = (232, 232, 226, 255)
    shade_bar = (170, 172, 170, 255)
    step = 64
    for k in range(-H, W + H, step):  # diagonales en los dos sentidos (rombos)
        d.line((k, 0, k + H, H), fill=shade_bar, width=7)
        d.line((k, H, k + H, 0), fill=shade_bar, width=7)
        d.line((k, 0, k + H, H), fill=bar, width=4)
        d.line((k, H, k + H, 0), fill=bar, width=4)
    d.rectangle((0, 0, W - 1, H - 1), outline=bar, width=18)  # marco
    d.rectangle((0, H // 2 - 7, W, H // 2 + 7), fill=bar)  # travesaño
    d.rectangle((0, 0, W - 1, H - 1), outline=shade_bar, width=3)
    return im


# ----------------------------------------------------------------------
# Pasaje del mercado (jirón Amazonas): calle angosta de comercio con edificios de cuatro pisos, vidrio espejado, ladrillo naranja y
# puestos al pie, como en las fotos de reference/terminal/mercado/. Se pintan de noche (colores apagados, ventanas con luz) y sin
# letreros con texto. 12 m x 14 m cada una; las llama `_north_passage` de dev/build_terminal_town.gd.
# ----------------------------------------------------------------------

GARMENTS = [(230, 120, 40), (200, 50, 52), (60, 150, 84), (232, 222, 190), (236, 196, 38), (214, 120, 170), (60, 110, 200)]


def _garments(d: ImageDraw.ImageDraw, rng: random.Random, x0: int, x1: int, y_top: int) -> None:
    """Ropa y telas colgadas en tiras verticales, de colores (el puesto de ropa de la foto)."""
    x = x0
    while x < x1:
        w = rng.randint(14, 30)
        h = rng.randint(70, 130)
        c = rng.choice(GARMENTS)
        d.rectangle((x, y_top, x + w, y_top + h), fill=shade(c, rng.uniform(0.55, 0.85)))
        d.rectangle((x, y_top, x + w, y_top + 6), fill=(40, 36, 32))
        if rng.random() < 0.5:
            d.line((x + w // 2, y_top, x + w // 2, y_top + h), fill=shade(c, 0.4), width=2)
        x += w + rng.randint(2, 8)


def _ground_floor(d: ImageDraw.ImageDraw, rng: random.Random, W: int, y0: int, y1: int, kind: int) -> None:
    """Planta baja comercial: boca oscura de los puestos, mercadería colgada, mostrador de madera y un rótulo sin texto."""
    d.rectangle((0, y0, W, y1), fill=(34, 28, 24))
    d.rectangle((0, y0, W, y0 + 10), fill=(60, 56, 52))  # dintel
    seg = W // 3
    for i in range(3):
        x0 = i * seg + 14
        x1 = (i + 1) * seg - 14
        if (i + kind) % 3 == 0:
            _garments(d, rng, x0, x1, y0 + 24)
        elif (i + kind) % 3 == 1:  # estantes con cajas de colores y luz cálida
            d.rectangle((x0, y0 + 30, x1, y0 + 150), fill=(70, 52, 38))
            for sy in (y0 + 62, y0 + 100, y0 + 138):
                d.rectangle((x0, sy, x1, sy + 6), fill=(110, 84, 56))
                for bx in range(x0 + 6, x1 - 24, 30):
                    d.rectangle((bx, sy - 22, bx + 22, sy), fill=rng.choice(GARMENTS))
            d.rectangle((x0 + 40, y0 + 34, x0 + 110, y0 + 42), fill=(255, 226, 150))
        else:  # persiana gris a medio subir
            d.rectangle((x0, y0 + 24, x1, y0 + 80), fill=(120, 124, 128))
            for sy in range(y0 + 26, y0 + 80, 8):
                d.line((x0, sy, x1, sy), fill=(84, 88, 92), width=2)
            d.rectangle((x0, y0 + 80, x1, y1), fill=(52, 40, 30))
        sc = rng.choice([(30, 90, 180), (236, 196, 38), (200, 50, 52), (230, 230, 225)])
        d.rectangle((x0 + 20, y0 + 12, x0 + 20 + 120, y0 + 30), fill=sc, outline=(20, 20, 20))
        d.rectangle((x0 + 26, y0 + 17, x0 + 26 + 70, y0 + 21), fill=shade(sc, 1.35))
    d.rectangle((0, y1 - 26, W, y1), fill=(96, 70, 44))  # mostrador
    d.rectangle((0, y1 - 28, W, y1 - 24), fill=(140, 104, 66))


def market_glass() -> Image.Image:
    """Edificio de vidrio espejado verde azulado con losas blancas y balcones (el de la foto), con el comercio abajo."""
    W, H = 768, 896
    rng = random.Random(71)
    im = Image.new("RGB", (W, H), (206, 204, 196))
    d = ImageDraw.Draw(im)
    floor_h = H // 4
    for f in range(3):
        y0, y1 = f * floor_h, (f + 1) * floor_h
        for i in range(3):
            gx0, gx1 = i * 256 + 14, (i + 1) * 256 - 14
            top = y0 + 22
            bot = y1 - 30
            base = shade((64, 128, 140), rng.uniform(0.8, 1.1))
            d.rectangle((gx0, top, gx1, bot), fill=base)
            # reflejo del cielo y de la calle: franjas diagonales claras
            for k in range(-4, 5):
                kx = gx0 + (gx1 - gx0) // 2 + k * 34
                d.polygon([(kx, top), (kx + 14, top), (kx + 14 - 60, bot), (kx - 60, bot)], fill=shade(base, 1.22))
            if rng.random() < 0.3:  # oficina con luz
                d.rectangle((gx0 + 20, top + 30, gx1 - 20, bot - 24), fill=(255, 224, 150))
                d.rectangle((gx0 + 20, top + 30, gx1 - 20, top + 40), fill=(255, 250, 230))
            for mx in range(gx0, gx1 + 1, 60):  # parteluces
                d.line((mx, top, mx, bot), fill=(214, 216, 214), width=3)
            d.rectangle((gx0 - 4, bot, gx1 + 4, bot + 8), fill=(228, 226, 220))  # losa blanca
            for bx in range(gx0, gx1, 14):  # baranda de balcón
                d.line((bx, bot + 8, bx, bot + 24), fill=(150, 154, 158), width=2)
            d.line((gx0, bot + 24, gx1, bot + 24), fill=(150, 154, 158), width=3)
        d.rectangle((0, y1 - 8, W, y1), fill=(176, 174, 166))
    _ground_floor(d, rng, W, 3 * floor_h, H, 0)
    return grain(im, 72, 0.1)


def market_brick() -> Image.Image:
    """Ladrillo naranja con marcos de ventana blancos y un cartel azul vertical (el edificio del centro de la foto)."""
    W, H = 768, 896
    rng = random.Random(81)
    im = Image.new("RGB", (W, H), (176, 98, 64))
    d = ImageDraw.Draw(im)
    _bricks(d, (0, 0, W, 3 * (H // 4)), (178, 100, 64), rng, bw=34, bh=11)
    floor_h = H // 4
    for f in range(3):
        y0, y1 = f * floor_h, (f + 1) * floor_h
        d.rectangle((0, y1 - 14, W, y1 - 4), fill=(224, 220, 208))  # cornisa blanca
        for i in range(3):
            cx = i * 256 + 128
            ww, wh = 150, 110
            wy = y0 + 54
            d.rectangle((cx - ww // 2 - 8, wy - 8, cx + ww // 2 + 8, wy + wh + 8), fill=(236, 232, 222))
            lit = rng.random() < 0.35
            d.rectangle((cx - ww // 2, wy, cx + ww // 2, wy + wh), fill=(255, 214, 140) if lit else (28, 34, 44))
            d.line((cx, wy, cx, wy + wh), fill=(236, 232, 222), width=5)
            d.line((cx - ww // 2, wy + wh // 2, cx + ww // 2, wy + wh // 2), fill=(236, 232, 222), width=4)
    d.rectangle((40, 150, 90, 470), fill=(30, 80, 170), outline=(236, 236, 236), width=3)  # cartel vertical azul (sin texto)
    for sy in range(180, 460, 46):
        d.rectangle((52, sy, 78, sy + 10), fill=(236, 236, 236))
    _ground_floor(d, rng, W, 3 * floor_h, H, 1)
    return grain(im, 82, 0.1)


def market_white() -> Image.Image:
    """Pared crema con ventanas de marco azul, balcones con baranda verde y ropa tendida; comercio abajo."""
    W, H = 768, 896
    rng = random.Random(91)
    im = Image.new("RGB", (W, H), (214, 206, 186))
    d = ImageDraw.Draw(im)
    floor_h = H // 4
    for f in range(3):
        y0, y1 = f * floor_h, (f + 1) * floor_h
        for i in range(3):
            cx = i * 256 + 128
            wy = y0 + 40
            d.rectangle((cx - 78, wy, cx + 78, wy + 124), fill=(30, 84, 170))
            lit = rng.random() < 0.4
            d.rectangle((cx - 68, wy + 10, cx + 68, wy + 114), fill=(255, 218, 150) if lit else (24, 30, 40))
            d.line((cx, wy + 10, cx, wy + 114), fill=(30, 84, 170), width=4)
            d.rectangle((cx - 90, wy + 130, cx + 90, wy + 138), fill=(196, 190, 172))
            for bx in range(cx - 88, cx + 90, 16):
                d.line((bx, wy + 138, bx, wy + 160), fill=(52, 120, 80), width=3)
            d.line((cx - 90, wy + 160, cx + 90, wy + 160), fill=(52, 120, 80), width=4)
            if rng.random() < 0.4:  # ropa tendida en el balcón
                _garments(d, rng, cx - 70, cx + 70, wy + 132)
        d.rectangle((0, y1 - 8, W, y1), fill=(170, 164, 148))
    _ground_floor(d, rng, W, 3 * floor_h, H, 2)
    return grain(im, 92, 0.1)


def corrugated_blue() -> Image.Image:
    """3 m x 1.4 m: calamina azul acanalada, descolorida a manchones y con chorreaduras de óxido (las rejas de la salida, como en la foto)."""
    W, H = 768, 358
    rng = random.Random(101)
    im = Image.new("RGB", (W, H), (40, 92, 170))
    d = ImageDraw.Draw(im)
    for x in range(0, W, 24):  # acanaladuras
        d.rectangle((x, 0, x + 11, H), fill=(52, 108, 190))
        d.rectangle((x + 12, 0, x + 23, H), fill=(30, 76, 148))
    for _ in range(26):  # pintura descolorida
        x, y = rng.randrange(W), rng.randrange(H)
        w, h = rng.randint(30, 140), rng.randint(20, 90)
        d.ellipse((x, y, x + w, y + h), fill=(104, 138, 196))
    over = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(over)
    for _ in range(22):  # óxido que chorrea
        x = rng.randrange(W)
        od.rectangle((x, rng.randint(0, H // 2), x + rng.randint(2, 6), H), fill=(122, 66, 34, rng.randint(40, 90)))
    im = Image.alpha_composite(im.convert("RGBA"), over).convert("RGB")
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, W, 10), fill=(22, 58, 130))  # canto
    d.rectangle((0, H - 8, W, H), fill=(22, 58, 130))
    return grain(im, 102, 0.12)


STREET_WALLS = [(226, 224, 214), (214, 150, 150), (126, 170, 200), (150, 196, 164), (222, 184, 96), (222, 148, 112), (170, 60, 52), (232, 214, 150), (190, 190, 200)]
STREET_ACCENTS = [(30, 90, 180), (200, 50, 52), (236, 196, 38), (40, 130, 80), (230, 230, 225), (240, 130, 30)]


def _shop_front(d: ImageDraw.ImageDraw, rng: random.Random, x0: int, x1: int, y0: int, y1: int) -> None:
    """Planta baja comercial: rótulo de color SIN texto, vitrina iluminada o persiana, y a veces un toldo."""
    d.rectangle((x0, y0, x1, y1), fill=(40, 34, 30))
    accent = rng.choice(STREET_ACCENTS)
    d.rectangle((x0 + 6, y0 + 8, x1 - 6, y0 + 44), fill=accent, outline=(20, 20, 20), width=2)  # rótulo
    for k in range(rng.randint(1, 3)):  # rayas de "letras" ilegibles
        yy = y0 + 16 + k * 9
        d.rectangle((x0 + 18, yy, x0 + 18 + rng.randint(60, 150), yy + 4), fill=shade(accent, 1.45) if sum(accent) < 560 else shade(accent, 0.45))
    kind = rng.randint(0, 2)
    if kind == 0:  # vitrina con luz cálida y mercadería
        d.rectangle((x0 + 12, y0 + 54, x1 - 12, y1 - 6), fill=(255, 214, 140), outline=(200, 200, 196), width=4)
        for bx in range(x0 + 20, x1 - 40, 34):
            d.rectangle((bx, y1 - 70, bx + 24, y1 - 8), fill=rng.choice(GARMENTS))
        d.line(((x0 + x1) // 2, y0 + 54, (x0 + x1) // 2, y1 - 6), fill=(200, 200, 196), width=4)
    elif kind == 1:  # persiana metálica baja
        d.rectangle((x0 + 12, y0 + 54, x1 - 12, y1 - 6), fill=(122, 126, 130))
        for yy in range(y0 + 56, y1 - 6, 7):
            d.line((x0 + 12, yy, x1 - 12, yy), fill=(86, 90, 94), width=2)
    else:  # puerta de vidrio y vitrina a un costado
        d.rectangle((x0 + 12, y0 + 54, x0 + 80, y1 - 6), fill=(255, 224, 160), outline=(210, 210, 206), width=4)
        d.rectangle((x0 + 92, y0 + 66, x1 - 12, y1 - 40), fill=(255, 206, 120), outline=(210, 210, 206), width=4)
        d.rectangle((x0 + 92, y1 - 40, x1 - 12, y1 - 6), fill=(70, 56, 44))
    if rng.random() < 0.45:  # toldo a rayas
        c2 = rng.choice(STREET_ACCENTS)
        for i, xx in enumerate(range(x0 + 4, x1 - 4, 22)):
            d.polygon([(xx, y0 + 46), (xx + 22, y0 + 46), (xx + 26, y0 + 64), (xx + 4, y0 + 64)], fill=c2 if i % 2 == 0 else (236, 234, 226))


def street_shops(seed: int) -> Image.Image:
    """16 m x 12 m: cuatro edificios angostos de cuatro pisos pegados, de colores distintos (blanco, rosa, celeste, ocre...), con
    vitrinas y rótulos sin texto abajo, ventanas con luz, balcones con baranda y cornisa (la cuadra de la avenida de salida)."""
    W, H = 1024, 768
    rng = random.Random(seed)
    im = Image.new("RGB", (W, H), (200, 200, 200))
    d = ImageDraw.Draw(im)
    ground = 224
    upper_h = (H - ground) // 3
    walls = rng.sample(STREET_WALLS, 4)
    for i in range(4):
        x0, x1 = i * 256, (i + 1) * 256
        wall = walls[i]
        d.rectangle((x0, 0, x1, H), fill=wall)
        # pilastras laterales algo más oscuras: separan un edificio del otro
        d.rectangle((x0, 0, x0 + 10, H), fill=shade(wall, 0.72))
        d.rectangle((x1 - 6, 0, x1, H), fill=shade(wall, 0.82))
        balcony_floor = rng.randint(0, 2)
        for f in range(3):
            y0 = f * upper_h
            wy = y0 + 34
            wh = upper_h - 74
            lit = rng.random() < 0.4
            glass = (255, 218, 150) if lit else (30, 38, 52)
            for wx in (x0 + 34, x0 + 140):
                d.rectangle((wx - 5, wy - 5, wx + 86 + 5, wy + wh + 5), fill=(236, 232, 222))
                d.rectangle((wx, wy, wx + 86, wy + wh), fill=glass if rng.random() < 0.8 else (255, 218, 150))
                d.line((wx + 43, wy, wx + 43, wy + wh), fill=(236, 232, 222), width=4)
            if f == balcony_floor:  # balcón corrido con baranda
                by = wy + wh + 6
                d.rectangle((x0 + 14, by, x1 - 14, by + 8), fill=shade(wall, 1.15))
                for bx in range(x0 + 16, x1 - 14, 14):
                    d.line((bx, by + 8, bx, by + 30), fill=(70, 74, 78), width=3)
                d.line((x0 + 16, by + 30, x1 - 16, by + 30), fill=(70, 74, 78), width=3)
            d.rectangle((x0, y0 + upper_h - 10, x1, y0 + upper_h - 4), fill=shade(wall, 1.12))  # cornisa
        _shop_front(d, rng, x0 + 8, x1 - 6, 3 * upper_h, H)
    d.rectangle((0, 0, W, 14), fill=(120, 116, 108))  # parapeto de la azotea
    return grain(im, seed + 1, 0.1)



def main() -> int:
    save(kiosk_row(), "kiosk_row")
    save(blue_hall(), "blue_hall")
    save(yellow_corner(), "yellow_corner")
    save(blue_wall_low(), "blue_wall_low")
    save(block_building(7, True), "block_brick")
    save(block_building(19, False), "block_gray")
    save(roof_rust(), "roof_rust")
    save(market_glass(), "market_glass")
    save(market_brick(), "market_brick")
    save(market_white(), "market_white")
    save(corrugated_blue(), "corrugated_blue")
    for n, sd in enumerate((301, 302, 303)):
        save(street_shops(sd), "street_shops_%d" % (n + 1))
    gate = iron_gate()
    OUT.mkdir(parents=True, exist_ok=True)
    gate.save(OUT / "iron_gate.png", optimize=True)  # con transparencia: sin mutear
    print(f"  assets/terminal/iron_gate.png  {gate.size}")
    concrete = concrete_from_video()
    if concrete is not None:
        save(concrete, "concrete_wet", muted=False)
    return 0


if __name__ == "__main__":
    sys.exit(main())
