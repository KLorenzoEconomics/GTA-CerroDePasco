#!/usr/bin/env python3
"""Genera texturas PLACEHOLDER con Pillow (cubre lo que CLAUDE.md §7 llamaba make_headlines.py):

    assets/portraits/<SPEAKER>.png          retrato 2D de cada hablante de Dialogues.json  (256x256)
    assets/posters/POSTER_LUCIA.png         afiche de Lucía para la pared del terminal      (600x800)
    assets/newspapers/FRONT_KIOSCO.png      portada del quiosco, con la foto de Lucía        (600x800)
    assets/newspapers/FRONT_END_<X>.png     portada del periódico de cada uno de los 4 finales
    assets/signs/SIGN_<ID>.png              cartel hecho a mano de la protesta (cartón seco)  (512x384)
    assets/signs/SIGN_<ID>_WET.png          el mismo cartel, mojado por la lluvia (ver Tools/make_signs.py)

Todo (menos los carteles) lleva la marca "PLACEHOLDER". Para poner arte real basta reemplazar el PNG con el mismo
nombre (Godot lo reimporta solo). Los nombres/cargos, los titulares y los textos de los carteles ("protestSigns")
salen de Content/Data/Dialogues.json.

Uso:  python Tools/make_placeholders.py [--only portraits|posters|newspapers|signs]
"""
import argparse
import json
import textwrap
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

import make_signs

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
BOLD_FONTS = ["C:/Windows/Fonts/arialbd.ttf", "arialbd.ttf", "DejaVuSans-Bold.ttf"]
REG_FONTS = ["C:/Windows/Fonts/arial.ttf", "arial.ttf", "DejaVuSans.ttf"]
SERIF_FONTS = ["C:/Windows/Fonts/timesbd.ttf", "timesbd.ttf", "DejaVuSerif-Bold.ttf"]


def font(size, kind="bold"):
    for name in {"bold": BOLD_FONTS, "reg": REG_FONTS, "serif": SERIF_FONTS}[kind]:
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default(size)


def centered(draw, xy_center, text, fnt, fill):
    draw.text(xy_center, text, font=fnt, fill=fill, anchor="mm")


def watermark(img):
    draw = ImageDraw.Draw(img)
    # blanco con borde negro: se lee sobre fondos claros y oscuros
    draw.text((10, 24), "PLACEHOLDER", font=font(max(12, img.width // 24), "bold"), fill=(255, 255, 255, 235),
              stroke_width=2, stroke_fill=(0, 0, 0, 220), anchor="lm")


# ----------------------------------------------------------------------------- retratos

# fondo, piel, ropa, accesorio
LOOK = {
    "NASH":        ((92, 70, 50),   (222, 184, 152), (110, 84, 60),   "tie"),
    "WILMER":      ((50, 50, 56),   (196, 150, 118), (170, 170, 176), "beanie"),
    "LUCIA":       ((200, 98, 20),  (206, 160, 126), (240, 120, 20),  "longhair"),
    "VALDIVIA":    ((60, 60, 70),   (224, 178, 150), (22, 22, 26),    "redtie"),
    "LOURDES":     ((110, 114, 122), (214, 170, 140), (120, 124, 132), "bun"),
    "LOCUTOR":     ((88, 56, 128),  (204, 160, 128), (60, 40, 90),    "headset"),
    "ANTICUCHERA": ((150, 44, 44),  (190, 140, 110), (210, 200, 190), "bandana"),
    "JALADOR_1":   ((196, 120, 30), (200, 150, 118), (60, 60, 66),    "cap"),
    "JALADOR_2":   ((46, 130, 80),  (190, 142, 110), (60, 60, 66),    "cap"),
    "JALADOR_3":   ((60, 80, 170),  (206, 160, 126), (60, 60, 66),    "cap"),
    "MINERO_VE":   ((200, 170, 40), (190, 140, 106), (230, 120, 20),  "helmet"),
    "MINERO_PE":   ((190, 150, 30), (176, 128, 98),  (230, 120, 20),  "helmet"),
}
DEFAULT_LOOK = ((90, 90, 100), (200, 160, 130), (80, 80, 90), "none")


def make_portrait(speaker, name, role, path, size=256, mark=True):
    bg, skin, outfit, acc = LOOK.get(speaker, DEFAULT_LOOK)
    img = Image.new("RGBA", (size, size), bg + (255,))
    d = ImageDraw.Draw(img)
    s = size / 256.0
    cx = size / 2

    def ell(x0, y0, x1, y1, fill):
        d.ellipse([x0 * s, y0 * s, x1 * s, y1 * s], fill=fill)

    def rect(x0, y0, x1, y1, fill):
        d.rectangle([x0 * s, y0 * s, x1 * s, y1 * s], fill=fill)

    if acc in ("longhair", "bun"):
        hair = (28, 22, 24)
        if acc == "longhair":
            ell(70, 52, 186, 190, hair)  # pelo largo y suelto detrás
        else:
            ell(104, 30, 152, 66, hair)  # moño
    ell(28, 168, 228, 330, outfit)        # hombros
    rect(112, 146, 144, 180, skin)        # cuello
    ell(86, 66, 170, 162, skin)           # cabeza
    ell(110, 104, 120, 114, (30, 24, 24))   # ojos
    ell(136, 104, 146, 114, (30, 24, 24))
    rect(118, 132, 138, 136, (120, 60, 60))  # boca
    if acc == "tie":
        d.polygon([(124 * s, 180 * s), (132 * s, 180 * s), (134 * s, 236 * s), (128 * s, 246 * s), (122 * s, 236 * s)], fill=(30, 30, 30))
    elif acc == "redtie":
        d.polygon([(122 * s, 180 * s), (134 * s, 180 * s), (138 * s, 238 * s), (128 * s, 250 * s), (118 * s, 238 * s)], fill=(190, 24, 30))
    elif acc == "beanie":
        d.pieslice([82 * s, 52 * s, 174 * s, 140 * s], 180, 360, fill=(20, 20, 24))
        rect(82, 94, 174, 108, (30, 30, 36))
    elif acc == "helmet":
        d.pieslice([78 * s, 40 * s, 178 * s, 130 * s], 180, 360, fill=(250, 210, 30))
        rect(70, 84, 186, 96, (240, 196, 24))
        ell(118, 52, 138, 70, (255, 250, 200))  # linterna frontal
    elif acc == "cap":
        d.pieslice([82 * s, 54 * s, 174 * s, 136 * s], 180, 360, fill=(40, 40, 46))
        rect(120, 92, 196, 102, (40, 40, 46))
    elif acc == "headset":
        d.arc([78 * s, 56 * s, 178 * s, 150 * s], 180, 360, fill=(20, 20, 20), width=int(8 * s))
        rect(70, 100, 88, 130, (20, 20, 20))
        rect(88, 124, 116, 130, (20, 20, 20))
    elif acc == "bandana":
        d.pieslice([82 * s, 54 * s, 174 * s, 136 * s], 180, 360, fill=(230, 200, 60))

    # cartela con nombre y cargo
    rect(0, 206, 256, 256, (0, 0, 0, 170))
    centered(d, (cx, 224 * s), name, font(int(22 * s)), (255, 255, 255))
    centered(d, (cx, 244 * s), role[:34], font(int(13 * s), "reg"), (220, 220, 220))
    if mark:
        watermark(img)
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)


# ----------------------------------------------------------------------------- afiche y portadas

def paste_portrait(img, speaker, box, speakers):
    # el retrato sin la marca PLACEHOLDER: el afiche y la portada se ven como piezas reales
    info = speakers.get(speaker, {})
    tmp = ASSETS / "portraits" / f"_{speaker}_clean.png"
    make_portrait(speaker, info.get("name", speaker), info.get("role", ""), tmp, mark=False)
    photo = Image.open(tmp).convert("RGBA").resize((box[2] - box[0], box[3] - box[1]))
    tmp.unlink()
    img.paste(photo, (box[0], box[1]))


def make_poster_lucia(speakers, path):
    img = Image.new("RGBA", (600, 800), (24, 20, 20, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([20, 20, 580, 780], outline=(230, 60, 40), width=8)
    centered(d, (300, 110), "¡8 % O", font(110), (255, 214, 48))
    centered(d, (300, 215), "PARAMOS!", font(110), (255, 255, 255))
    paste_portrait(img, "LUCIA", (120, 280, 480, 640), speakers)
    d.rectangle([116, 276, 484, 644], outline=(255, 214, 48), width=6)
    centered(d, (300, 690), "LUCÍA QUISPE", font(54), (255, 255, 255))
    centered(d, (300, 738), "Secretaria general del sindicato", font(28, "reg"), (230, 230, 230))
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)


def newspaper_base(headline_lines, sub_lines):
    img = Image.new("RGBA", (600, 800), (232, 224, 204, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([14, 14, 586, 786], outline=(40, 36, 30), width=3)
    centered(d, (300, 62), "DIARIO DE PASCO", font(50, "serif"), (30, 26, 22))
    d.line([24, 96, 576, 96], fill=(30, 26, 22), width=3)
    centered(d, (300, 112), "Cerro de Pasco · 4,338 m s. n. m. · Edición de hoy", font(15, "reg"), (60, 56, 50))
    d.line([24, 126, 576, 126], fill=(30, 26, 22), width=1)
    y = 170
    for ln in headline_lines:
        centered(d, (300, y), ln, font(46, "serif"), (20, 16, 14))
        y += 54
    y += 8
    for ln in sub_lines:
        centered(d, (300, y), ln, font(22, "reg"), (50, 46, 40))
        y += 30
    return img, d, y + 10


def wrap(text, width):
    return textwrap.wrap(text, width=width)


def make_front_kiosco(speakers, path):
    img, d, y = newspaper_base(["¡PARAN", "A LAS 6!"],
                               ["CRÁTER NO SUELTA MÁS DEL 4 %", "MINEROS EN PIE DE LUCHA"])
    box = (110, y, 490, y + 320)
    paste_portrait(img, "LUCIA", box, speakers)
    d.rectangle(box, outline=(30, 26, 22), width=3)
    d.text((box[0], box[3] + 10), "Lucía Quispe, secretaria general del sindicato, anoche.",
           font=font(15, "reg"), fill=(50, 46, 40))
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)


def make_front_ending(end_id, data, path):
    head = wrap(data["headline"], 20)[:3]
    img, d, y = newspaper_base(head, [data["offer"].capitalize()])
    box = (100, y, 500, min(y + 300, 770))
    d.rectangle(box, fill=(30, 36, 52))
    # "foto": el tajo al amanecer; luces encendidas o apagadas según el final
    lit = {"END_VERDADERO": 1.0, "END_PAZFRIA": 0.5, "END_APAGADA": 0.0, "END_ORGULLO": 1.0}.get(end_id, 0.5)
    sky = {"END_VERDADERO": (232, 160, 70), "END_PAZFRIA": (130, 140, 150),
           "END_APAGADA": (40, 44, 58), "END_ORGULLO": (190, 130, 90)}.get(end_id, (90, 90, 100))
    d.rectangle([box[0], box[1], box[2], box[1] + 120], fill=sky)
    for row in range(5):
        for col in range(10):
            on = ((row * 10 + col) % 10) / 10.0 < lit
            x0 = box[0] + 22 + col * 36
            y0 = box[1] + 140 + row * 28
            d.ellipse([x0, y0, x0 + 10, y0 + 10], fill=(255, 214, 80) if on else (60, 62, 70))
    if end_id == "END_ORGULLO":
        d.rectangle([box[0] + 120, box[1] + 60, box[0] + 280, box[1] + 100], fill=(190, 30, 30))
        centered(d, (box[0] + 200, box[1] + 80), "8 % O PARAMOS", font(18), (255, 255, 255))
    d.text((box[0], box[3] + 8), data["title"], font=font(16, "reg"), fill=(50, 46, 40))
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dialogues", type=Path, default=ROOT / "Content" / "Data" / "Dialogues.json")
    ap.add_argument("--only", choices=["portraits", "posters", "newspapers", "signs"])
    args = ap.parse_args()

    data = json.loads(args.dialogues.read_text(encoding="utf-8"))
    speakers = data["speakers"]
    endings = data["endings"]
    made = []

    if args.only in (None, "portraits"):
        for sp, info in speakers.items():
            p = ASSETS / "portraits" / f"{sp}.png"
            make_portrait(sp, info["name"], info.get("role", ""), p)
            made.append(p)
    if args.only in (None, "posters"):
        p = ASSETS / "posters" / "POSTER_LUCIA.png"
        make_poster_lucia(speakers, p)
        made.append(p)
    if args.only in (None, "newspapers"):
        p = ASSETS / "newspapers" / "FRONT_KIOSCO.png"
        make_front_kiosco(speakers, p)
        made.append(p)
        for end_id, info in endings.items():
            p = ASSETS / "newspapers" / f"FRONT_{end_id}.png"
            make_front_ending(end_id, info, p)
            made.append(p)

    if args.only in (None, "signs"):
        made.extend(make_signs.make_signs(data.get("protestSigns", []), ASSETS / "signs"))

    for p in made:
        print("  ", p.relative_to(ROOT))
    print(f"{len(made)} texturas placeholder generadas")


if __name__ == "__main__":
    main()
