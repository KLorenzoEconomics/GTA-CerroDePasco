#!/usr/bin/env python3
"""Carteles hechos a mano de la protesta (texturas PLACEHOLDER generadas con Pillow).

    assets/signs/SIGN_<ID>.png        cartel de cartón seco   (512x384, con transparencia en el borde roto)
    assets/signs/SIGN_<ID>_WET.png    el mismo cartel, mojado por la lluvia

Los textos salen de "protestSigns" en Content/Data/Dialogues.json (id + text). Cada cartel se dibuja letra por letra con
tamaño, inclinación y altura irregulares, plumón grueso que sangra un poco y subrayado torcido, sobre un cartón
corrugado con manchas, bordes rotos, una esquina arrancada y cinta. La versión mojada es más oscura y fría, con
manchas de agua, tinta que chorrea y brillo. Para poner arte real basta reemplazar el PNG con el mismo nombre.
Lo usa Tools/make_placeholders.py; también se puede correr solo:

    python Tools/make_signs.py [--dialogues RUTA] [--out CARPETA]
"""
import argparse
import json
import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SIGN_W, SIGN_H = 512, 384
# Letras de mano: un tipo distinto por cartel (si falta en el equipo se usa Arial Black o la fuente por defecto)
HAND_FONTS = [
    ["C:/Windows/Fonts/comicbd.ttf", "comicbd.ttf"],
    ["C:/Windows/Fonts/segoeprb.ttf", "segoeprb.ttf"],
    ["C:/Windows/Fonts/Inkfree.ttf", "Inkfree.ttf"],
    ["C:/Windows/Fonts/comicbd.ttf", "comicbd.ttf"],
    ["C:/Windows/Fonts/segoeprb.ttf", "segoeprb.ttf"],
]
FALLBACK_FONTS = ["C:/Windows/Fonts/ariblk.ttf", "C:/Windows/Fonts/arialbd.ttf", "arialbd.ttf", "DejaVuSans-Bold.ttf"]
# plumón negro (casi todos), rojo y azul
INKS = [(24, 20, 20), (158, 26, 24), (26, 40, 108), (24, 20, 20), (24, 20, 20)]
CARDBOARD = [(184, 142, 94), (170, 128, 84), (192, 152, 104), (176, 136, 90), (166, 124, 80)]


def hand_font(index, size):
    for name in HAND_FONTS[index % len(HAND_FONTS)] + FALLBACK_FONTS:
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default(size)


def sign_layout(text, index, max_w, max_h):
    """La letra más grande con la que el texto cabe en el cartón, repartido en hasta 3 renglones."""
    words = text.split()
    for size in range(190, 26, -3):
        fnt = hand_font(index, size)
        lines, current = [], ""
        for word in words:
            trial = (current + " " + word).strip()
            if fnt.getlength(trial) <= max_w or not current:
                current = trial
            else:
                lines.append(current)
                current = word
        lines.append(current)
        if len(lines) <= 3 and max(fnt.getlength(line) for line in lines) <= max_w and len(lines) * size * 1.06 <= max_h:
            return size, lines
    return 26, [text]


def marker_text(text, index, rng):
    """Capa RGBA con el texto escrito a mano: cada letra con su tamaño, inclinación y altura, y trazo grueso de plumón."""
    ink = INKS[index % len(INKS)]
    size, lines = sign_layout(text, index, SIGN_W * 0.76, SIGN_H * 0.84)
    fnt = hand_font(index, size)
    layer = Image.new("RGBA", (SIGN_W, SIGN_H), (0, 0, 0, 0))
    line_h = size * 1.06
    y0 = (SIGN_H - line_h * len(lines)) / 2 + rng.uniform(-8, 8)
    stroke = max(3, size // 13)  # plumón grueso: letras anchas y legibles
    for li, line in enumerate(lines):
        x = (SIGN_W - fnt.getlength(line)) / 2 + rng.uniform(-10, 10)
        slope = rng.uniform(-0.045, 0.045)  # el renglón se va torciendo
        for ch in line:
            advance = fnt.getlength(ch)
            if ch != " ":
                gsize = max(12, int(size * rng.uniform(0.93, 1.07)))
                glyph = Image.new("RGBA", (gsize * 3, gsize * 3), (0, 0, 0, 0))
                ImageDraw.Draw(glyph).text((gsize * 1.5, gsize * 1.5), ch, font=hand_font(index, gsize), fill=ink + (255,),
                                           anchor="mm", stroke_width=stroke, stroke_fill=ink + (255,))
                glyph = glyph.rotate(rng.uniform(-10, 10), resample=Image.BICUBIC)
                cx = x + advance / 2
                cy = y0 + li * line_h + line_h / 2 + (cx - SIGN_W / 2) * slope + rng.uniform(-5, 5)
                layer.paste(glyph, (int(cx - gsize * 1.5), int(cy - gsize * 1.5)), glyph)
            x += advance * rng.uniform(0.95, 1.0) * (1.2 if ch == " " else 1.0)
    if rng.random() < 0.35 and y0 + line_h * len(lines) < SIGN_H - 52:  # subrayado torcido en algunos carteles
        d = ImageDraw.Draw(layer)
        yy = min(SIGN_H - 40, y0 + line_h * len(lines) + rng.uniform(-6, 8))
        pts = [(SIGN_W * 0.14 + i * (SIGN_W * 0.72 / 12), yy + math.sin(i * 0.9) * 3 + rng.uniform(-2, 2)) for i in range(13)]
        d.line(pts, fill=ink + (255,), width=max(3, stroke), joint="curve")
    soft = layer.filter(ImageFilter.GaussianBlur(1.3))  # el plumón sangra un poco
    out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    out.alpha_composite(soft)
    out.alpha_composite(layer)
    return out


def torn_mask(rng):
    """Forma del cartón: borde muy irregular (ondulado y mordido), esquinas arrancadas y un lado más corto que el otro."""
    mask = Image.new("L", (SIGN_W, SIGN_H), 0)
    m = 14
    corners = [(m + rng.uniform(0, 18), m + rng.uniform(0, 16)), (SIGN_W - m - rng.uniform(0, 14), m + rng.uniform(0, 22)),
               (SIGN_W - m - rng.uniform(0, 20), SIGN_H - m - rng.uniform(0, 12)), (m + rng.uniform(0, 22), SIGN_H - m - rng.uniform(0, 16))]
    pts = []
    for a, b, steps in ((0, 1, 34), (1, 2, 26), (2, 3, 34), (3, 0, 26)):
        wave = rng.uniform(5, 11)  # ondulación lenta del borde
        phase = rng.uniform(0, math.tau)
        for i in range(steps):
            t = i / steps
            bump = math.sin(t * math.pi * rng.uniform(2.0, 3.2) + phase) * wave
            nx = corners[b][1] - corners[a][1]
            ny = corners[a][0] - corners[b][0]
            length = math.hypot(nx, ny) or 1.0
            pts.append((corners[a][0] + (corners[b][0] - corners[a][0]) * t + nx / length * bump + rng.uniform(-4.5, 4.5),
                        corners[a][1] + (corners[b][1] - corners[a][1]) * t + ny / length * bump + rng.uniform(-4.5, 4.5)))
    d = ImageDraw.Draw(mask)
    d.polygon(pts, fill=255)
    # esquinas arrancadas (dos o tres) y mordidas en los lados
    for cx, cy in rng.sample([(0, 0), (SIGN_W, 0), (SIGN_W, SIGN_H), (0, SIGN_H)], rng.choice([2, 3])):
        cut = rng.uniform(30, 64)
        sx, sy = (1 if cx == 0 else -1), (1 if cy == 0 else -1)
        d.polygon([(cx, cy), (cx + sx * cut * 1.7, cy), (cx + sx * cut * rng.uniform(0.6, 1.1), cy + sy * cut * rng.uniform(0.5, 0.9)),
                   (cx, cy + sy * cut * 1.5)], fill=0)
    for _ in range(rng.randint(3, 6)):
        side = rng.choice("tblr")
        r = rng.uniform(7, 17)
        if side in "tb":
            x, y = rng.uniform(60, SIGN_W - 60), (m + 2 if side == "t" else SIGN_H - m - 2)
        else:
            x, y = (m + 2 if side == "l" else SIGN_W - m - 2), rng.uniform(50, SIGN_H - 50)
        d.polygon([(x + math.cos(a_) * r * rng.uniform(0.6, 1.2), y + math.sin(a_) * r * rng.uniform(0.6, 1.2))
                   for a_ in [k * math.tau / 7 for k in range(7)]], fill=0)
    return mask.filter(ImageFilter.GaussianBlur(0.7))


def cardboard_base(tone, rng):
    img = Image.new("RGB", (SIGN_W, SIGN_H), tone)
    # grano del cartón: ruido de la semilla del cartel (reproducible, a diferencia de Image.effect_noise)
    grain = Image.frombytes("L", (SIGN_W // 2, SIGN_H // 2), rng.randbytes((SIGN_W // 2) * (SIGN_H // 2)))
    noise = grain.resize((SIGN_W, SIGN_H), Image.BILINEAR).point(lambda v: int((v - 128) * 0.12 + 128))
    img = ImageChops.add(img, Image.merge("RGB", (noise, noise, noise)), 1.0, -128)
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    for y in range(rng.randint(0, 6), SIGN_H, 7):  # ondas del cartón corrugado
        d.line([(0, y), (SIGN_W, y)], fill=(70, 40, 10, 22), width=2)
    for _ in range(rng.randint(3, 6)):  # manchas y dobleces
        x, y = rng.uniform(0, SIGN_W), rng.uniform(0, SIGN_H)
        r = rng.uniform(20, 70)
        d.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=(80, 50, 20, rng.randint(14, 34)))
    over = over.filter(ImageFilter.GaussianBlur(5))
    img = img.convert("RGBA")
    img.alpha_composite(over)
    return img.convert("RGB")


def _finish(rgb, mask):
    """Oscurece el borde del cartón y le pone la forma rota (canal alfa)."""
    edge = ImageChops.subtract(mask, mask.filter(ImageFilter.MinFilter(9))).filter(ImageFilter.GaussianBlur(2.0))
    dark = ImageChops.multiply(rgb, Image.new("RGB", rgb.size, (118, 100, 84)))
    rgb = Image.composite(dark, rgb, edge.point(lambda v: int(v * 0.8)))
    out = rgb.convert("RGBA")
    out.putalpha(mask)
    return out


def make_sign(sign_id, text, index):
    """Devuelve (cartel seco, cartel mojado) como imágenes RGBA de 512x384."""
    rng = random.Random(f"cartel-{sign_id}")
    base = cardboard_base(CARDBOARD[index % len(CARDBOARD)], rng)
    mask = torn_mask(rng)
    text_layer = marker_text(text, index, rng)
    tape = Image.new("RGBA", base.size, (0, 0, 0, 0))
    td = ImageDraw.Draw(tape)
    for x0 in (SIGN_W * 0.12, SIGN_W * 0.78):  # cintas que sujetan el cartón al palo
        td.polygon([(x0, 8), (x0 + 58, 14), (x0 + 54, 40), (x0 - 4, 34)], fill=(222, 206, 160, 150))

    dry_canvas = base.convert("RGBA")
    dry_canvas.alpha_composite(text_layer)
    dry_canvas.alpha_composite(tape)
    dry = _finish(dry_canvas.convert("RGB"), mask)

    # ---- mojado: más oscuro y frío, manchas de agua, tinta que chorrea y brillo
    wet_rgb = ImageChops.multiply(base, Image.new("RGB", base.size, (168, 176, 188)))
    blot = Image.new("L", base.size, 0)
    bd = ImageDraw.Draw(blot)
    for _ in range(11):
        x, y = rng.uniform(0, SIGN_W), rng.uniform(0, SIGN_H)
        r = rng.uniform(30, 90)
        bd.ellipse([x - r, y - r * 0.7, x + r, y + r * 0.7], fill=rng.randint(70, 150))
    bd.rectangle([0, SIGN_H * 0.62, SIGN_W, SIGN_H], fill=60)  # el agua se junta abajo
    blot = blot.filter(ImageFilter.GaussianBlur(24))
    soaked = ImageChops.multiply(wet_rgb, Image.new("RGB", base.size, (138, 140, 150)))
    wet_rgb = Image.composite(soaked, wet_rgb, blot)

    ink = INKS[index % len(INKS)]
    ink_alpha = text_layer.split()[3].load()
    spots = [(x, y) for y in range(0, SIGN_H, 2) for x in range(0, SIGN_W, 2) if ink_alpha[x, y] > 200]
    drips = Image.new("RGBA", base.size, (0, 0, 0, 0))
    dd = ImageDraw.Draw(drips)
    for _ in range(14 if spots else 0):
        x, y = spots[rng.randrange(len(spots))]
        length = rng.randint(18, 70)
        width = rng.randint(2, 4)
        for step in range(length):
            alpha = int(190 * (1 - step / length) ** 1.4)
            wobble = math.sin(step * 0.2) * 0.8
            dd.line([(x + wobble, y + step), (x + wobble, y + step + 1)], fill=ink + (alpha,), width=width)
    drips = drips.filter(ImageFilter.GaussianBlur(1.1))

    sheen = Image.new("RGBA", base.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(sheen)
    for _ in range(5):  # brillo del agua
        x = rng.uniform(-40, SIGN_W)
        sd.line([(x, 0), (x + 120, SIGN_H)], fill=(235, 242, 255, rng.randint(26, 52)), width=rng.randint(8, 22))

    wet_canvas = wet_rgb.convert("RGBA")
    wet_canvas.alpha_composite(text_layer.filter(ImageFilter.GaussianBlur(1.0)))
    wet_canvas.alpha_composite(drips)
    wet_canvas.alpha_composite(sheen.filter(ImageFilter.GaussianBlur(7)))
    wet_canvas.alpha_composite(tape.point(lambda v: int(v * 0.7)))
    wet = _finish(wet_canvas.convert("RGB"), mask)
    return dry, wet


def make_signs(signs, out_dir):
    """Genera SIGN_<ID>.png y SIGN_<ID>_WET.png de cada cartel de `signs` ([{id, text}]). Devuelve las rutas."""
    made = []
    out_dir.mkdir(parents=True, exist_ok=True)
    for index, sign in enumerate(signs):
        dry, wet = make_sign(sign["id"], sign["text"], index)
        for suffix, image in (("", dry), ("_WET", wet)):
            path = out_dir / f"SIGN_{sign['id']}{suffix}.png"
            image.save(path)
            made.append(path)
    return made


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dialogues", type=Path, default=ROOT / "Content" / "Data" / "Dialogues.json")
    ap.add_argument("--out", type=Path, default=ROOT / "assets" / "signs")
    args = ap.parse_args()
    data = json.loads(args.dialogues.read_text(encoding="utf-8"))
    made = make_signs(data.get("protestSigns", []), args.out)
    for p in made:
        print("  ", p.relative_to(ROOT) if ROOT in p.parents else p)
    print(f"{len(made)} carteles generados")


if __name__ == "__main__":
    main()
