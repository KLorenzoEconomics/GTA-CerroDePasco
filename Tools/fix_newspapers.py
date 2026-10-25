#!/usr/bin/env python3
"""Corrige las portadas de periódico de assets/newspapers/ (Pillow):

* FRONT_END_VERDADERO.png: el titular decía "ACUERDO EN PARAGSHA"; se borra y se escribe el de Dialogues.json (La Cruz).
* FRONT_KIOSCO.png: se quita la etiqueta "PLACEHOLDER" pintada sobre la foto.
* FRONT_END_APAGADA.png y FRONT_END_ORGULLO.png (eran bocetos de cajas): se arman con la portada ilustrada del final verdadero
  como plantilla (cabecera, papel, foto de Lucía con los mineros), con su titular y su bajada, y la foto teñida según el final
  (apagada: noche fría y sin color; orgullo: cobre encapotado).

Los originales buenos quedan en assets/newspapers/_orig/ la primera vez. Después: Godot --headless --path . --import

    python Tools/fix_newspapers.py
"""
import json
import os
import shutil

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NEWS = os.path.join(ROOT, "assets", "newspapers")
ORIG = os.path.join(NEWS, "_orig")
FONT_BOLD = "C:/Windows/Fonts/georgiab.ttf"
FONT_REG = "C:/Windows/Fonts/georgia.ttf"
INK = (22, 20, 18)

# Zonas de la plantilla (FRONT_END_VERDADERO.png, 1086×1448)
HEADLINE_BOX = (20, 224, 1066, 421)
SUBLINE_BOX = (140, 424, 946, 480)
PHOTO_BOX = (45, 488, 1041, 1183)


def backup(name: str) -> str:
    os.makedirs(ORIG, exist_ok=True)
    src = os.path.join(NEWS, name)
    keep = os.path.join(ORIG, name)
    if not os.path.exists(keep):
        shutil.copy2(src, keep)
    return keep


def erase_text(img: Image.Image, box: tuple) -> None:
    """Borra la tinta de una zona dejando el papel: el máximo local quita los trazos oscuros, un desenfoque grande deja solo el tono
    del papel (sin sombras de las letras), se iguala al papel limpio de encima, se le devuelve el grano y se pega con borde suave."""
    import random
    region = img.crop(box)
    paper = region.filter(ImageFilter.MaxFilter(41)).filter(ImageFilter.GaussianBlur(28))
    light = [px for px in region.getdata() if sum(px) > 480]  # el papel de la zona (sin la tinta), para igualar el tono
    ref = tuple(sum(px[n] for px in light) / max(len(light), 1) for n in range(3))
    now = paper.resize((1, 1), Image.BOX).getpixel((0, 0))
    paper = Image.merge("RGB", [band.point(lambda v, k=ref[n] / max(now[n], 1): min(255, int(v * k))) for n, band in enumerate(paper.split())])
    rnd = random.Random(4338 + box[1])
    grain = Image.new("L", paper.size)
    grain.putdata([max(0, min(255, 128 + int(rnd.gauss(0, 40)))) for _ in range(paper.size[0] * paper.size[1])])
    grain = grain.filter(ImageFilter.GaussianBlur(0.7))
    paper = Image.composite(ImageEnhance.Brightness(paper).enhance(0.95), ImageEnhance.Brightness(paper).enhance(1.03), grain)
    mask = Image.new("L", paper.size, 0)
    ImageDraw.Draw(mask).rectangle((3, 2, paper.size[0] - 4, paper.size[1] - 3), fill=255)
    img.paste(paper, box[:2], mask.filter(ImageFilter.GaussianBlur(2)))


def fit_font(text: str, path: str, max_w: int, max_h: int, start: int) -> ImageFont.FreeTypeFont:
    size = start
    while size > 10:
        font = ImageFont.truetype(path, size)
        x0, y0, x1, y1 = font.getbbox(text)
        if x1 - x0 <= max_w and y1 - y0 <= max_h:
            return font
        size -= 2
    return ImageFont.truetype(path, size)


def draw_lines(img: Image.Image, box: tuple, lines: list, path: str, start: int) -> None:
    draw = ImageDraw.Draw(img)
    w = box[2] - box[0]
    h = (box[3] - box[1]) // len(lines)
    font = min((fit_font(t, path, w - 20, int(h * 0.92), start) for t in lines), key=lambda f: f.size)
    for i, text in enumerate(lines):
        x0, y0, x1, y1 = font.getbbox(text)
        x = box[0] + (w - (x1 - x0)) // 2 - x0
        y = box[1] + i * h + (h - (y1 - y0)) // 2 - y0
        draw.text((x, y), text, font=font, fill=INK)


def split_headline(text: str) -> list:
    if ":" in text:
        a, b = text.split(":", 1)
        return [a.strip() + ":", b.strip()]
    words = text.split()
    half = len(words) // 2
    return [" ".join(words[:half]), " ".join(words[half:])]


def tint_photo(img: Image.Image, mode: str) -> None:
    photo = img.crop(PHOTO_BOX).convert("RGB")
    gray = ImageOps.grayscale(photo)
    if mode == "apagada":  # noche fría, sin color y oscura: las luces del tajo apagadas
        toned = ImageOps.colorize(gray, black=(6, 9, 18), white=(150, 165, 190), mid=(45, 55, 80))
        toned = ImageEnhance.Brightness(toned).enhance(0.72)
    else:  # orgullo: cobre encapotado, la plaza llena
        toned = ImageOps.colorize(gray, black=(28, 14, 10), white=(245, 205, 160), mid=(150, 85, 55))
        toned = Image.blend(toned, photo, 0.25)
    img.paste(toned, PHOTO_BOX[:2])


def main() -> None:
    data = json.load(open(os.path.join(ROOT, "Content", "Data", "Dialogues.json"), encoding="utf-8"))
    endings = data["endings"]
    template_path = backup("FRONT_END_VERDADERO.png")
    template = Image.open(template_path).convert("RGB")

    # 1. Final verdadero: titular nuevo
    true_front = template.copy()
    erase_text(true_front, HEADLINE_BOX)
    draw_lines(true_front, HEADLINE_BOX, split_headline(endings["END_VERDADERO"]["headline"]), FONT_BOLD, 96)
    true_front.save(os.path.join(NEWS, "FRONT_END_VERDADERO.png"), optimize=True)
    print("  FRONT_END_VERDADERO.png:", endings["END_VERDADERO"]["headline"])

    # 2. Apagada y orgullo, sobre la misma plantilla
    for ending, mode in (("END_APAGADA", "apagada"), ("END_ORGULLO", "orgullo")):
        backup("FRONT_%s.png" % ending)
        front = template.copy()
        erase_text(front, HEADLINE_BOX)
        erase_text(front, SUBLINE_BOX)
        draw_lines(front, HEADLINE_BOX, split_headline(endings[ending]["headline"]), FONT_BOLD, 96)
        draw_lines(front, SUBLINE_BOX, [endings[ending]["offer"]], FONT_REG, 40)
        tint_photo(front, mode)
        front.save(os.path.join(NEWS, "FRONT_%s.png" % ending), optimize=True)
        print("  FRONT_%s.png:" % ending, endings[ending]["headline"])

    # 2b. Paz fría: se conserva su ilustración (Lucía con el puño en alto) y solo se reescribe el titular
    pazfria = Image.open(backup("FRONT_END_PAZFRIA.png")).convert("RGB")  # siempre desde el original guardado
    head, sub = (20, 222, 1066, 396), (140, 402, 946, 446)  # esta portada tiene la bajada más arriba que la del verdadero
    erase_text(pazfria, head)
    erase_text(pazfria, sub)
    draw_lines(pazfria, head, split_headline(endings["END_PAZFRIA"]["headline"]), FONT_BOLD, 96)
    draw_lines(pazfria, sub, [endings["END_PAZFRIA"]["offer"]], FONT_REG, 40)
    pazfria.save(os.path.join(NEWS, "FRONT_END_PAZFRIA.png"), optimize=True)
    print("  FRONT_END_PAZFRIA.png:", endings["END_PAZFRIA"]["headline"])

    # 3. Quiosco: sin la etiqueta PLACEHOLDER (se tapa con el cielo de al lado, con borde suave)
    kiosk_path = backup("FRONT_KIOSCO.png")
    kiosk = Image.open(kiosk_path).convert("RGB")  # siempre desde el original guardado
    label = (44, 396, 162, 421)
    patch = kiosk.crop((label[2] + 6, label[1], label[2] + 6 + (label[2] - label[0]), label[3]))
    mask = Image.new("L", patch.size, 0)
    ImageDraw.Draw(mask).rectangle((3, 3, patch.size[0] - 4, patch.size[1] - 4), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(2))
    kiosk.paste(patch, label[:2], mask)
    kiosk.save(os.path.join(NEWS, "FRONT_KIOSCO.png"), optimize=True)
    print("  FRONT_KIOSCO.png: sin PLACEHOLDER")


if __name__ == "__main__":
    main()
