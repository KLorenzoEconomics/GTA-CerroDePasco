#!/usr/bin/env python3
"""Afiches "chicha" (assets/race/chicha_1..5.png) para las paredes de VUELTA AL TAJO, pintados con Pillow: colores fosforescentes,
letras gordas con contorno grueso y sombra, tipografías de cartel populares, estrellas y un borde blanco de papel pegado con
engrudo. Todo es inventado (sin nombres, teléfonos ni correos reales). Se reproducen iguales cada vez (semilla propia).

    python Tools/make_chicha_posters.py
    Godot --headless --path . --import
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "race"
W, H = 640, 480
FONTS = Path("C:/Windows/Fonts")


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    for candidate in (FONTS / name, ROOT / "assets" / "fonts" / "BarlowCondensed-Bold.ttf"):
        if candidate.exists():
            return ImageFont.truetype(str(candidate), size)
    return ImageFont.load_default()


def text_line(im: Image.Image, text: str, face: str, size: int, center: tuple[int, int], fill, outline, outline_w=6,
              shadow=None, angle=0.0, max_w=None) -> None:
    """Una línea con contorno grueso y sombra desplazada, un poco girada; se encoge si no cabe en `max_w`."""
    f = font(face, size)
    while max_w is not None and size > 14 and ImageDraw.Draw(im).textlength(text, font=f) + 2 * outline_w > max_w:
        size -= 2
        f = font(face, size)
    layer = Image.new("RGBA", (W + 200, int(size * 2.2) + 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = layer.width // 2, layer.height // 2
    if shadow is not None:
        d.text((cx + 7, cy + 7), text, font=f, fill=shadow, anchor="mm", stroke_width=outline_w, stroke_fill=shadow)
    d.text((cx, cy), text, font=f, fill=fill, anchor="mm", stroke_width=outline_w, stroke_fill=outline)
    layer = layer.rotate(angle, resample=Image.BICUBIC, expand=True)
    im.alpha_composite(layer, (center[0] - layer.width // 2, center[1] - layer.height // 2))


def star(d: ImageDraw.ImageDraw, cx: float, cy: float, r: float, fill, outline=None) -> None:
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        rr = r if k % 2 == 0 else r * 0.42
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=fill, outline=outline)


def paper(bg, seed: int) -> Image.Image:
    """Papel fosforescente con un borde blanco, algo de grano y esquinas ajadas."""
    rng = random.Random(seed)
    im = Image.new("RGBA", (W, H), (240, 238, 228, 255))
    ImageDraw.Draw(im).rectangle((14, 14, W - 15, H - 15), fill=bg)
    grain = Image.effect_noise((W, H), 38).convert("L").point(lambda v: 90 + v // 3)
    shade = Image.merge("RGBA", (grain, grain, grain, Image.new("L", (W, H), 26)))
    im.alpha_composite(shade)
    d = ImageDraw.Draw(im)
    for _ in range(40):  # arrugas finas
        x, y = rng.randint(0, W), rng.randint(0, H)
        d.line((x, y, x + rng.randint(-60, 60), y + rng.randint(-40, 40)), fill=(255, 255, 255, 28), width=2)
    return im


def age(im: Image.Image, seed: int) -> Image.Image:
    """Papel viejo pegado en la calle: colores desteñidos por el sol y la lluvia, mugre abajo, chorreras, manchas de engrudo,
    arrugas y esquinas rotas (con transparencia)."""
    rng = random.Random(seed)
    im = im.convert("RGBA")
    # desteñido: hacia un gris cálido y más oscuro (los fosforescentes dejan de gritar)
    faded = Image.new("RGBA", im.size, (150, 140, 122, 255))
    im = Image.blend(im, faded, 0.38)
    px = im.load()
    # mugre que sube desde abajo y manchas amplias
    grime = Image.new("L", im.size, 0)
    gd = ImageDraw.Draw(grime)
    for y in range(H):
        gd.line((0, y, W, y), fill=int(max(0.0, (y / H - 0.45)) * 150))
    for _ in range(14):
        x, y, r = rng.randint(0, W), rng.randint(0, H), rng.randint(30, 110)
        gd.ellipse((x - r, y - r, x + r, y + r), fill=rng.randint(20, 60))
    grime = grime.filter(ImageFilter.GaussianBlur(22))
    dark = Image.new("RGBA", im.size, (38, 32, 28, 255))
    im = Image.composite(dark, im, grime.point(lambda v: min(v, 150)))
    # chorreras de lluvia
    streaks = Image.new("L", im.size, 0)
    sd = ImageDraw.Draw(streaks)
    for _ in range(36):
        x, y = rng.randint(0, W), rng.randint(0, H // 2)
        sd.line((x, y, x + rng.randint(-5, 5), y + rng.randint(80, 330)), fill=rng.randint(40, 95), width=rng.randint(2, 6))
    streaks = streaks.filter(ImageFilter.GaussianBlur(2))
    im = Image.composite(Image.new("RGBA", im.size, (52, 44, 38, 255)), im, streaks)
    # borde de papel que se levanta y esquinas arrancadas
    alpha = Image.new("L", im.size, 255)
    ad = ImageDraw.Draw(alpha)
    for corner in rng.sample([(0, 0), (W, 0), (0, H), (W, H)], 2):
        size = rng.randint(55, 120)
        sx = 1 if corner[0] == 0 else -1
        sy = 1 if corner[1] == 0 else -1
        ad.polygon([corner, (corner[0] + sx * size, corner[1]), (corner[0], corner[1] + sy * int(size * rng.uniform(0.6, 1.1)))], fill=0)
    for _ in range(26):  # mordiscos del borde
        side = rng.randint(0, 3)
        r = rng.randint(3, 11)
        x = rng.randint(0, W) if side < 2 else (0 if side == 2 else W)
        y = (0 if side == 0 else H) if side < 2 else rng.randint(0, H)
        ad.ellipse((x - r, y - r, x + r, y + r), fill=0)
    im.putalpha(alpha)
    return im


def finish(im: Image.Image, name: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    age(im, sum(ord(c) for c in name)).save(OUT / name)
    print(OUT / name)


def poster_chichada() -> None:
    im = paper((255, 46, 154), 1)
    d = ImageDraw.Draw(im)
    d.rectangle((34, 34, W - 35, 130), fill=(250, 255, 40))
    text_line(im, "GRAN", "BAUHS93.TTF", 70, (150, 82), (250, 255, 40), (20, 20, 30), 0)
    text_line(im, "¡¡GRAN CHICHADA!!", "SHOWG.TTF", 62, (W // 2, 88), (20, 20, 30), (20, 20, 30), 0, max_w=W - 90)
    text_line(im, "CHICHADA", "impact.ttf", 150, (W // 2, 225), (255, 250, 40), (20, 20, 30), 9, (30, 220, 70), -4, W - 70)
    text_line(im, "SÁBADO EN LA CRUZ", "ariblk.ttf", 44, (W // 2, 352), (255, 255, 255), (20, 20, 30), 6, None, 2, W - 70)
    text_line(im, "¡PASE NOMÁS!", "HARNGTON.TTF", 70, (W // 2, 420), (40, 235, 80), (20, 20, 30), 7, (20, 20, 30), -3, W - 80)
    for cx, cy, r in ((604, 432, 20), (40, 432, 18), (604, 70, 22)):
        star(d, cx, cy, r, (255, 250, 40), (20, 20, 30))
    finish(im, "chicha_1.png")


def poster_pollada() -> None:
    im = paper((42, 226, 70), 2)
    d = ImageDraw.Draw(im)
    d.rectangle((30, 30, W - 31, 118), fill=(255, 122, 26))
    text_line(im, "POLLADA", "BAUHS93.TTF", 92, (W // 2, 78), (255, 255, 255), (20, 20, 30), 7, None, 0, W - 80)
    text_line(im, "BAILABLE", "impact.ttf", 135, (W // 2, 205), (255, 46, 154), (20, 20, 30), 9, (255, 250, 40), 3, W - 70)
    d.rectangle((34, 292, W - 35, 372), fill=(20, 20, 30))
    text_line(im, "PRO-FONDOS CLUB DE MADRES", "ariblk.ttf", 33, (W // 2, 332), (255, 250, 40), (20, 20, 30), 0, None, 0, W - 70)
    text_line(im, "DOMINGO 1 P.M.", "SHOWG.TTF", 58, (W // 2, 424), (255, 255, 255), (20, 20, 30), 7, (255, 46, 154), -2, W - 80)
    for cx, cy, r in ((70, 74, 24), (570, 74, 24)):
        star(d, cx, cy, r, (255, 250, 40), (20, 20, 30))
    finish(im, "chicha_2.png")


def poster_cuy() -> None:
    im = paper((250, 255, 40), 3)
    d = ImageDraw.Draw(im)
    text_line(im, "Doña Carmen", "HARNGTON.TTF", 68, (W // 2, 74), (255, 46, 154), (20, 20, 30), 7, None, -2, W - 80)
    d.polygon([(28, 128), (W - 28, 118), (W - 28, 330), (28, 340)], fill=(30, 100, 220))
    text_line(im, "CUY", "impact.ttf", 170, (150, 236), (255, 122, 26), (20, 20, 30), 10, (255, 255, 255), -5)
    text_line(im, "CHACTADO", "BAUHS93.TTF", 62, (455, 215), (255, 250, 40), (20, 20, 30), 7, None, -5, 310)
    text_line(im, "Y PICANTES", "BAUHS93.TTF", 56, (455, 290), (255, 255, 255), (20, 20, 30), 7, None, -5, 310)
    text_line(im, "¡PA' LOS MINEROS!", "SHOWG.TTF", 56, (W // 2, 410), (42, 226, 70), (20, 20, 30), 7, (20, 20, 30), 2, W - 70)
    star(d, 70, 400, 24, (255, 46, 154), (20, 20, 30))
    star(d, 575, 420, 20, (255, 46, 154), (20, 20, 30))
    finish(im, "chicha_3.png")


def poster_orquesta() -> None:
    im = paper((255, 122, 26), 4)
    d = ImageDraw.Draw(im)
    d.rectangle((34, 34, W - 35, 146), fill=(20, 20, 30))
    text_line(im, "ORQUESTA", "ariblk.ttf", 40, (W // 2, 62), (255, 250, 40), (20, 20, 30), 0, None, 0, W - 80)
    text_line(im, "LOS MINERITOS", "BAUHS93.TTF", 70, (W // 2, 112), (42, 226, 70), (20, 20, 30), 0, None, 0, W - 60)
    text_line(im, "DEL ANDE", "impact.ttf", 150, (W // 2, 250), (255, 255, 255), (20, 20, 30), 10, (255, 46, 154), -3, W - 70)
    text_line(im, "CUMBIA Y CHICHA", "SHOWG.TTF", 56, (W // 2, 360), (250, 255, 40), (20, 20, 30), 7, None, 2, W - 70)
    text_line(im, "¡¡HOY!!", "impact.ttf", 78, (W // 2, 430), (255, 46, 154), (255, 255, 255), 6, (20, 20, 30), -2)
    for cx, cy, r in ((70, 440, 24), (575, 330, 22), (590, 440, 16)):
        star(d, cx, cy, r, (255, 255, 255), (20, 20, 30))
    finish(im, "chicha_4.png")


def poster_wilmer() -> None:
    im = paper((30, 100, 220), 5)
    d = ImageDraw.Draw(im)
    text_line(im, "¡FELIZ DÍA!", "SHOWG.TTF", 96, (W // 2, 92), (255, 250, 40), (20, 20, 30), 8, (255, 46, 154), -3, W - 70)
    d.rectangle((34, 168, W - 35, 340), fill=(42, 226, 70))
    text_line(im, "DON WILMER", "impact.ttf", 128, (W // 2, 254), (255, 46, 154), (20, 20, 30), 9, (255, 255, 255), 2, W - 70)
    text_line(im, "DE TODOS LOS TAXISTAS", "ariblk.ttf", 38, (W // 2, 388), (255, 255, 255), (20, 20, 30), 6, None, -1, W - 60)
    text_line(im, "DE PASCO", "HARNGTON.TTF", 56, (W // 2, 442), (255, 250, 40), (20, 20, 30), 6, (20, 20, 30), 0)
    for cx, cy, r in ((66, 120, 26), (580, 134, 22), (74, 438, 20), (572, 436, 24)):
        star(d, cx, cy, r, (255, 122, 26), (20, 20, 30))
    finish(im, "chicha_5.png")


def main() -> None:
    for build in (poster_chichada, poster_pollada, poster_cuy, poster_orquesta, poster_wilmer):
        build()


if __name__ == "__main__":
    main()
