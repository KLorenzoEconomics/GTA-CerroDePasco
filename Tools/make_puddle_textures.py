#!/usr/bin/env python3
"""Texturas de los charcos (assets/terminal/puddle_1..3.png), con Pillow y sin semilla aleatoria del sistema (salen siempre iguales).

Cada charco es una mancha de borde irregular y suave (alfa), de agua oscura azulada que refleja el cielo (más claro hacia un lado),
con vetas verticales cálidas (el reflejo de las farolas de sodio), algún foco brillante, ondas de gotas de lluvia y un borde húmedo
más oscuro. Se usa como un cuadrado de 2x2 m escalado (ver `TerminalTown.puddle` en dev/build_terminal_town.gd).

Uso:  python Tools/make_puddle_textures.py      (después: Godot --headless --path . --import)
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "terminal"
SIZE = 512


def blob_mask(rnd: random.Random) -> Image.Image:
    """Mancha orgánica: radio que varía con unos pocos armónicos y un poco de ruido; borde suavizado."""
    harmonics = [(k, rnd.uniform(0.035, 0.09) / (k * 0.55), rnd.uniform(0, math.tau)) for k in (2, 3, 4, 5, 7)]
    points = []
    steps = 180
    for i in range(steps):
        a = math.tau * i / steps
        r = 0.80 + sum(amp * math.cos(k * a + ph) for k, amp, ph in harmonics) + rnd.uniform(-0.006, 0.006)
        points.append((SIZE / 2 + math.cos(a) * r * SIZE / 2, SIZE / 2 + math.sin(a) * r * SIZE / 2))
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).polygon(points, fill=255)
    return mask.filter(ImageFilter.GaussianBlur(5.0))


def streak(layer: Image.Image, x: float, y0: float, y1: float, width: float, color, strength: int) -> None:
    """Reflejo de una farola: una veta vertical que se ensancha y se apaga hacia abajo."""
    d = ImageDraw.Draw(layer)
    steps = 40
    for i in range(steps):
        t = i / (steps - 1)
        y = y0 + (y1 - y0) * t
        w = width * (0.6 + 0.8 * t)
        a = int(strength * (1.0 - t) ** 1.4)
        d.ellipse([x - w, y - (y1 - y0) / steps * 1.6, x + w, y + (y1 - y0) / steps * 1.6], fill=(*color, a))


def make(seed: int) -> Image.Image:
    rnd = random.Random(seed)
    mask = blob_mask(rnd)

    # Agua: azul oscuro, más claro hacia arriba (reflejo del cielo nublado)
    water = Image.new("RGBA", (SIZE, SIZE))
    px = water.load()
    tilt = rnd.uniform(-0.4, 0.4)
    for y in range(SIZE):
        for x in range(SIZE):
            t = min(1.0, max(0.0, 0.5 + (y / SIZE - 0.5) * 0.9 + (x / SIZE - 0.5) * tilt))
            px[x, y] = (int(15 + 20 * (1 - t)), int(15 + 19 * (1 - t)), int(16 + 20 * (1 - t)), 255)  # casi negro, apenas verdoso: agua sucia de noche

    # Reflejos cálidos de las luces (vetas) y focos brillantes
    glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    for _ in range(rnd.randint(2, 4)):
        streak(glow, rnd.uniform(0.2, 0.8) * SIZE, rnd.uniform(0.08, 0.3) * SIZE, rnd.uniform(0.65, 0.95) * SIZE,
               rnd.uniform(14, 34), (235, 150, 70), rnd.randint(55, 105))
    spots = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(spots)
    for _ in range(rnd.randint(1, 3)):
        cx, cy, r = rnd.uniform(0.25, 0.75) * SIZE, rnd.uniform(0.2, 0.55) * SIZE, rnd.uniform(9, 20)
        sd.ellipse([cx - r, cy - r * 0.7, cx + r, cy + r * 0.7], fill=(255, 205, 140, 70))
    glow = Image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(9)), spots.filter(ImageFilter.GaussianBlur(9)))
    water = Image.alpha_composite(water, glow)

    # Ondas de gotas de lluvia: anillos finos que se abren
    rings = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rings)
    for _ in range(rnd.randint(3, 6)):
        cx, cy = rnd.uniform(0.25, 0.75) * SIZE, rnd.uniform(0.25, 0.75) * SIZE
        for k in range(rnd.randint(2, 3)):
            r = rnd.uniform(14, 26) + k * rnd.uniform(11, 16)
            rd.ellipse([cx - r, cy - r * 0.72, cx + r, cy + r * 0.72], outline=(150, 140, 120, max(10, 38 - k * 12)), width=2)
    water = Image.alpha_composite(water, rings.filter(ImageFilter.GaussianBlur(1.1)))

    # Borde húmedo: el concreto mojado alrededor del charco es más oscuro (se funde con el suelo por el alfa)
    inner = mask.filter(ImageFilter.GaussianBlur(26))
    rim = ImageChops.subtract(mask, inner).point(lambda v: min(255, v * 3))
    dark = Image.new("RGBA", (SIZE, SIZE), (14, 17, 22, 255))
    water = Image.composite(dark, water, rim.point(lambda v: v // 6))

    # Un poco de grano para que no sea un degradado liso
    noise = Image.frombytes("L", (SIZE, SIZE), bytes(rnd.getrandbits(8) for _ in range(SIZE * SIZE)))  # ruido propio: reproducible
    grain = noise.point(lambda v: 118 + (v - 128) // 6)
    grain_rgba = Image.merge("RGBA", (grain, grain, grain, Image.new("L", (SIZE, SIZE), 22)))
    water = Image.alpha_composite(water, grain_rgba)

    # Alfa: opaco en el centro, se aclara hacia la orilla para fundirse con el piso
    feather = mask.filter(ImageFilter.GaussianBlur(34))
    alpha = ImageChops.multiply(mask, feather.point(lambda v: min(255, int(255 * (v / 255.0) ** 1.6 * 1.5)))).point(lambda v: int(v * 0.88))
    water.putalpha(alpha)
    return water


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for i in (1, 2, 3):
        make(100 + i * 17).save(OUT / f"puddle_{i}.png")
        print("  assets/terminal/puddle_%d.png" % i)


if __name__ == "__main__":
    main()
