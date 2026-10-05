#!/usr/bin/env python3
"""Cuadros del lobby de Cráter (operaciones mineras), dibujados con Pillow. Texturas provisionales: para poner arte real
basta reemplazar el PNG con el mismo nombre.

    assets/lobby/ART_TAJO.png        el tajo al amanecer, bancos en terrazas
    assets/lobby/ART_CAMION.png      camión minero subiendo la rampa
    assets/lobby/ART_NOCHE.png       el tajo de noche con las torres de focos
    assets/lobby/ART_PLANO.png       plano topográfico del tajo (curvas de nivel)
    assets/lobby/MARBLE.png          losa de mármol con vetas y junta (una baldosa; se repite en el piso del lobby)

    python Tools/make_lobby_art.py
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "lobby"
W, H = 480, 320


def gradient(top, bottom):
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / (H - 1)
        d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    return img


def terraces(d, rng, base_y, steps, colors, width_start, shrink, jitter=6):
    """Bancos del tajo vistos de lado: trapecios que se angostan hacia abajo."""
    y = base_y
    left, right = (W - width_start) / 2, (W + width_start) / 2
    for i in range(steps):
        h = rng.randint(16, 24)
        col = colors[i % len(colors)]
        d.polygon([(left - 20, y), (right + 20, y), (right - shrink * 0.6, y + h), (left + shrink * 0.6, y + h)], fill=col)
        d.line([(left - 20, y), (right + 20, y)], fill=tuple(min(255, c + 28) for c in col), width=2)
        left += shrink + rng.randint(0, jitter)
        right -= shrink + rng.randint(0, jitter)
        y += h


def art_tajo():
    rng = random.Random(1)
    img = gradient((250, 170, 90), (120, 80, 90))
    d = ImageDraw.Draw(img)
    d.ellipse([W * 0.62, 40, W * 0.62 + 70, 110], fill=(255, 226, 150))  # sol bajo
    d.polygon([(0, 150), (90, 110), (200, 140), (330, 100), (W, 150), (W, H), (0, H)], fill=(92, 70, 74))  # cerros
    terraces(d, rng, 150, 9, [(150, 112, 84), (126, 94, 70), (170, 128, 92)], 480, 24)
    return img.filter(ImageFilter.GaussianBlur(0.6))


def art_camion():
    rng = random.Random(2)
    img = gradient((120, 150, 190), (196, 170, 140))
    d = ImageDraw.Draw(img)
    d.polygon([(0, 190), (W, 120), (W, H), (0, H)], fill=(150, 116, 86))  # rampa
    d.polygon([(0, 230), (W, 170), (W, H), (0, H)], fill=(120, 92, 70))
    x, y = 150, 150  # camión: tolva, cabina y ruedas
    d.polygon([(x, y), (x + 150, y - 24), (x + 190, y + 20), (x + 20, y + 54)], fill=(240, 178, 30))
    d.rectangle([x + 150, y - 4, x + 214, y + 56], fill=(230, 160, 20))
    d.rectangle([x + 176, y + 4, x + 208, y + 24], fill=(150, 200, 230))
    for cx in (x + 40, x + 150):
        d.ellipse([cx - 30, y + 28, cx + 30, y + 88], fill=(30, 30, 34))
        d.ellipse([cx - 12, y + 46, cx + 12, y + 70], fill=(120, 120, 128))
    for _ in range(40):  # polvo
        px, py = rng.randint(0, W), rng.randint(140, H)
        d.ellipse([px, py, px + rng.randint(3, 9), py + rng.randint(2, 5)], fill=(176, 140, 104))
    return img.filter(ImageFilter.GaussianBlur(0.6))


def art_noche():
    rng = random.Random(3)
    img = gradient((8, 14, 36), (20, 30, 56))
    d = ImageDraw.Draw(img)
    for _ in range(60):
        d.point((rng.randint(0, W), rng.randint(0, 120)), fill=(220, 230, 255))
    terraces(d, rng, 130, 10, [(46, 50, 64), (34, 38, 50), (58, 60, 74)], 470, 22)
    for tx in (70, 200, 330, 430):  # torres de focos
        d.rectangle([tx, 96, tx + 3, 150], fill=(20, 20, 24))
        d.rectangle([tx - 10, 90, tx + 14, 98], fill=(255, 238, 190))
        glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(glow).polygon([(tx - 8, 98), (tx + 12, 98), (tx + 70, 250), (tx - 70, 250)], fill=(255, 235, 180, 36))
        img.paste(glow, (0, 0), glow)
        d = ImageDraw.Draw(img)
    return img.filter(ImageFilter.GaussianBlur(0.6))


def art_plano():
    rng = random.Random(4)
    img = Image.new("RGB", (W, H), (18, 44, 86))
    d = ImageDraw.Draw(img)
    for gx in range(0, W, 24):
        d.line([(gx, 0), (gx, H)], fill=(30, 62, 110))
    for gy in range(0, H, 24):
        d.line([(0, gy), (W, gy)], fill=(30, 62, 110))
    cx, cy = W / 2 + 20, H / 2
    for ring in range(12, 0, -1):
        r = ring * 14
        pts = [(cx + math.cos(a / 40 * math.tau) * r * (1 + 0.1 * math.sin(a / 40 * math.tau * 3 + ring)),
                cy + math.sin(a / 40 * math.tau) * r * 0.62 * (1 + 0.08 * math.cos(a / 40 * math.tau * 2 + ring)))
               for a in range(41)]
        d.line(pts, fill=(220, 232, 255) if ring % 3 == 0 else (130, 170, 230), width=2 if ring % 3 == 0 else 1)
    d.rectangle([14, H - 38, 150, H - 14], outline=(220, 232, 255))
    d.text((22, H - 32), "TAJO ABIERTO  1:5000", fill=(220, 232, 255))
    return img


def make_marble(size=512):
    """Baldosa de mármol claro: ruido suave en dos octavas, vetas grises y una junta fina en el borde."""
    rng = random.Random(7)

    def octave(cells):
        small = Image.frombytes("L", (cells, cells), bytes(rng.randrange(256) for _ in range(cells * cells)))
        return small.resize((size, size), Image.BICUBIC)

    base, fine = octave(6), octave(18)
    bp, fp = base.load(), fine.load()
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            n = bp[x, y] / 255.0 * 0.75 + fp[x, y] / 255.0 * 0.25
            vein = abs(math.sin((x * 0.9 + y * 0.5) / size * 9.0 + n * 7.0))
            v = 1.0 - max(0.0, 0.07 - vein) / 0.07 * 0.2  # veta fina y suave donde sin() ~ 0
            tone = 0.97 + (n - 0.5) * 0.08
            r, g, b = 236 * tone * v, 232 * tone * v, 224 * tone * v
            if x < 4 or y < 4:
                r, g, b = r * 0.55, g * 0.55, b * 0.55  # junta
            px[x, y] = (int(min(255, r)), int(min(255, g)), int(min(255, b)))
    return img.filter(ImageFilter.GaussianBlur(0.5))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, fn in (("ART_TAJO", art_tajo), ("ART_CAMION", art_camion), ("ART_NOCHE", art_noche), ("ART_PLANO", art_plano)):
        fn().save(OUT / f"{name}.png")
        print("  ", (OUT / f"{name}.png").relative_to(ROOT))
    make_marble().save(OUT / "MARBLE.png")
    print("  ", (OUT / "MARBLE.png").relative_to(ROOT))


if __name__ == "__main__":
    main()
