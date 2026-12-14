"""Arte del tráiler: la carátula en cuadrícula estilo GTA (paneles que entran al ritmo y el logo), las tarjetas de texto y el cierre.

    python Tools/make_trailer_art.py --still          # solo la carátula final (build/trailer/art/cover.png)
    python Tools/make_trailer_art.py                  # además, los fotogramas de la cuadrícula animada y las tarjetas

Salida en build/trailer/art/. Usa solo el arte del juego (assets/ui/menu, reference/ui/Portada Grand Theory Auto y reference/ui/trailer_art).
"""
import argparse
import math
import subprocess
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build" / "trailer" / "art"
REF = ROOT / "reference" / "ui" / "Portada Grand Theory Auto" / "assets"
MENU = ROOT / "assets" / "ui" / "menu"
TRAILER = ROOT / "reference" / "ui" / "trailer_art"
BOLD = str(ROOT / "assets" / "fonts" / "BarlowCondensed-Bold.ttf")
SEMI = str(ROOT / "assets" / "fonts" / "BarlowCondensed-SemiBold.ttf")
W, H = 1920, 1080
FPS = 30
GUTTER = 9

# (nombre, archivo, recorte de origen, rectángulo en pantalla x0 y0 x1 y1). El orden es el de entrada; el logo cae al final.
PANELS = [
    ("nash", MENU / "nash.png", (2560, 250, 3760, 1900), (0, 0, 520, 716)),
    ("wilmer", REF / "wilmer.jpg", (250, 150, 1290, 768), (529, 0, 1169, 379)),
    ("lucia", REF / "lucia-full.png", (250, 0, 730, 721), (1178, 0, 1640, 716)),
    ("valdivia", TRAILER / "valdivia.webp", (180, 230, 741, 1330), (1649, 0, 1920, 530)),
    ("lourdes", TRAILER / "lourdes_torre.webp", (230, 240, 730, 1240), (1649, 539, 1920, 1080)),
    ("castillo", REF / "fondo-crater.jpg", (40, 20, 860, 440), (529, 388, 1169, 716)),
    ("maruja", TRAILER / "anticuchera.webp", (60, 30, 1000, 660), (0, 725, 520, 1080)),
    ("colectivero", TRAILER / "colectivero.webp", (40, 120, 1000, 860), (1178, 725, 1640, 1080)),
]
LOGO_BOX = (529, 725, 1169, 1080)  # el panel negro de abajo, donde va el logo

# Los protagonistas, uno por pulso: (nombre del archivo, imagen, recorte 16:9 de origen, nombre, cargo).
CAST = [
    ("nash", MENU / "nash.png", (2300, 300, 3780, 1132), "JON NASH", "EL INVERSIONISTA"),
    ("lucia", TRAILER / "lucia_chaleco.webp", (0, 0, 1254, 705), "LUCÍA QUISPE", "SECRETARIA GENERAL DEL SINDICATO"),
    ("wilmer", TRAILER / "wilmer_taxi.jpg", (230, 130, 1230, 692), "DON WILMER", "TAXISTA"),
    ("valdivia", TRAILER / "valdivia.webp", (0, 250, 940, 779), "ING. VALDIVIA", "GERENTE DE OPERACIONES"),
    ("lourdes", TRAILER / "lourdes_torre.webp", (0, 200, 1024, 776), "LOURDES CCANTO", "CONCILIADORA DEL MINISTERIO DE TRABAJO"),
    ("maruja", TRAILER / "anticuchera.webp", (0, 30, 1024, 606), "DOÑA MARUJA", "ANTICUCHOS, CALIENTITOS"),
]
CAST_SCALE = 2  # el fondo se guarda al doble para que el acercamiento no tiemble


def load_rgb(path):
    return Image.open(path).convert("RGB")


def logo():
    """El logo recortado al contenido y agrandado con nitidez."""
    im = Image.open(REF / "logo-src.png").convert("RGBA")
    im = im.crop(im.getbbox())
    return im


def scaled_logo(height):
    base = logo()
    width = int(base.width * height / base.height)
    # Sube por pasos para que el borde no se empaste
    im = base.resize((base.width * 4, base.height * 4), Image.LANCZOS)
    alpha = im.getchannel("A").filter(ImageFilter.GaussianBlur(2.2)).point(lambda v: max(0, min(255, int((v - 96) * 255 / 64))))
    im.putalpha(alpha)
    im = im.resize((width, height), Image.LANCZOS)
    r, g, b, a = im.split()
    rgb = Image.merge("RGB", (r, g, b)).filter(ImageFilter.UnsharpMask(1.6, 90, 2))
    rgb.putalpha(a)
    return rgb


def panel_art(source, crop, size, zoom=1.0):
    """Recorta `crop` llenando `size` sin deformar; `zoom` > 1 acerca desde el centro."""
    x0, y0, x1, y1 = crop
    want = size[0] / size[1]
    cw, ch = x1 - x0, y1 - y0
    if cw / ch > want:
        nw = ch * want
        x0, x1 = (x0 + x1 - nw) / 2, (x0 + x1 + nw) / 2
    else:
        nh = cw / want
        y0, y1 = (y0 + y1 - nh) / 2, (y0 + y1 + nh) / 2
    cx, cy, hw, hh = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2 / zoom, (y1 - y0) / 2 / zoom
    return source.resize(size, Image.BICUBIC, box=(cx - hw, cy - hh, cx + hw, cy + hh))


def grade_panel(im):
    """Las ilustraciones son de tandas distintas: un contraste común las hace parecer de un mismo cartel."""
    return Image.eval(im, lambda v: int(255 * min(1.0, (v / 255) ** 1.04 * 1.05)))


def compose(sources, shown, zooms, logo_img=None, logo_scale=1.0, flash=0.0):
    frame = Image.new("RGB", (W, H), (0, 0, 0))
    for i, (name, _, crop, rect) in enumerate(PANELS):
        if shown[i] <= 0.0:
            continue
        size = (rect[2] - rect[0], rect[3] - rect[1])
        art = grade_panel(panel_art(sources[name], crop, size, zooms[i]))
        if shown[i] < 1.0:
            white = Image.new("RGB", size, (255, 255, 255))
            art = Image.blend(art, white, 1.0 - shown[i])
        frame.paste(art, rect[:2])
    if logo_img is not None:
        lw, lh = int(logo_img.width * logo_scale), int(logo_img.height * logo_scale)
        im = logo_img if logo_scale == 1.0 else logo_img.resize((lw, lh), Image.BICUBIC)
        cx = (LOGO_BOX[0] + LOGO_BOX[2]) // 2
        cy = (LOGO_BOX[1] + LOGO_BOX[3]) // 2
        frame.paste(im, (cx - lw // 2, cy - lh // 2), im)
    if flash > 0.0:
        frame = Image.blend(frame, Image.new("RGB", (W, H), (255, 255, 255)), min(flash, 1.0))
    return frame


def spaced_text(draw, xy, text, font, fill, tracking):
    x, y = xy
    for ch in text:
        draw.text((x, y), ch, font=font, fill=fill)
        x += draw.textlength(ch, font=font) + tracking
    return x


def text_width(draw, text, font, tracking):
    return sum(draw.textlength(ch, font=font) + tracking for ch in text) - tracking


def card(lines, name):
    """Tarjeta de texto blanca sobre negro, como las de un tráiler de Rockstar: grande, seca y centrada."""
    im = Image.new("RGB", (W, H), (0, 0, 0))
    draw = ImageDraw.Draw(im)
    fonts = [ImageFont.truetype(BOLD if bold else SEMI, size) for _, size, bold, _ in lines]
    total = sum(int(size * 1.22) for _, size, _, _ in lines)
    y = (H - total) // 2
    for (text, size, _, tracking), font in zip(lines, fonts):
        width = text_width(draw, text, font, tracking)
        spaced_text(draw, ((W - width) / 2, y), text, font, (255, 255, 255), tracking)
        y += int(size * 1.22)
    im.save(OUT / f"card_{name}.png")


def end_card():
    logo_img = scaled_logo(430)
    im = Image.new("RGB", (W, H), (0, 0, 0))
    im.paste(logo_img, ((W - logo_img.width) // 2, 215), logo_img)
    draw = ImageDraw.Draw(im)
    big = ImageFont.truetype(BOLD, 62)
    text = "YA DISPONIBLE EN PC"
    width = text_width(draw, text, big, 9)
    spaced_text(draw, ((W - width) / 2, 690), text, big, (255, 255, 255), 9)
    small = ImageFont.truetype(SEMI, 30)
    text = "UN JUEGO DE KEVIN ADOLFO LORENZO CONDOR"
    width = text_width(draw, text, small, 5)
    spaced_text(draw, ((W - width) / 2, 786), text, small, (170, 170, 176), 5)
    lat = Image.open(REF / "logo-lateralus.png").convert("RGB").resize((96, 96), Image.LANCZOS)
    im.paste(ImageChops.lighter(im.crop((W // 2 - 48, 880, W // 2 + 48, 976)), lat), (W // 2 - 48, 880))
    im.save(OUT / "end_card.png")
    # El logo solo, para el primer golpe del cierre
    alone = Image.new("RGB", (W, H), (0, 0, 0))
    bigger = scaled_logo(560)
    alone.paste(bigger, ((W - bigger.width) // 2, (H - bigger.height) // 2), bigger)
    alone.save(OUT / "logo_black.png")


def lateralus():
    im = Image.open(REF / "logo-lateralus.png").convert("RGB").resize((380, 380), Image.LANCZOS)
    frame = Image.new("RGB", (W, H), (0, 0, 0))
    frame.paste(im, ((W - 380) // 2, 300))
    draw = ImageDraw.Draw(frame)
    font = ImageFont.truetype(SEMI, 34)
    text = "LATERALUS PROJECT"
    width = text_width(draw, text, font, 12)
    spaced_text(draw, ((W - width) / 2, 700), text, font, (214, 214, 220), 12)
    frame.save(OUT / "lateralus.png")


def cast_cards():
    """Una imagen por protagonista (fondo que se acerca) y su rótulo aparte, para que el texto se quede quieto."""
    for name, path, crop, title, role in CAST:
        art = load_rgb(path).resize((W * CAST_SCALE, H * CAST_SCALE), Image.LANCZOS, box=crop)
        art = art.filter(ImageFilter.UnsharpMask(3, 60, 2))
        art.save(OUT / f"cast_{name}.png")
        text = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        fade = Image.linear_gradient("L").resize((W, 420))  # sombra abajo para que el rótulo se lea sobre cualquier ilustración
        text.paste((0, 0, 0, 215), (0, H - 420), fade)
        draw = ImageDraw.Draw(text)
        big = ImageFont.truetype(BOLD, 112)
        small = ImageFont.truetype(SEMI, 44)
        spaced_text(draw, (84, H - 232), title, big, (255, 255, 255, 255), 7)
        spaced_text(draw, (88, H - 106), role, small, (236, 236, 240, 255), 6)
        text.save(OUT / f"cast_{name}_text.png")


def animate(sources, beat_frames):
    """La cuadrícula: un panel por pulso con destello y un acercamiento que se asienta; al final, el golpe del logo."""
    logo_img = scaled_logo(310)
    frames = OUT / "cover_frames"
    frames.mkdir(parents=True, exist_ok=True)
    count = len(PANELS)
    logo_at = beat_frames * count
    total = logo_at + beat_frames * 4
    for f in range(total):
        shown, zooms = [], []
        for i in range(count):
            age = f - i * beat_frames
            shown.append(0.0 if age < 0 else min(1.0, 0.3 + age / 4.0))
            settle = math.exp(-max(age, 0) / 7.0)
            zooms.append(1.0 + 0.14 * settle + 0.0006 * max(age, 0))
        scale, flash = 1.0, 0.0
        show_logo = f >= logo_at
        if show_logo:
            age = f - logo_at
            scale = 1.0 + 0.5 * math.exp(-age / 2.5)
            flash = max(0.0, 0.9 - age * 0.15)
        compose(sources, shown, zooms, logo_img if show_logo else None, scale, flash).save(frames / f"{f:04d}.jpg", quality=96)
    return total


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--still", action="store_true")
    parser.add_argument("--beat-frames", type=int, default=15)  # 0.5 s a 30 fps: un pulso de la chicha
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    sources = {name: load_rgb(path) for name, path, _, _ in PANELS}
    compose(sources, [1.0] * len(PANELS), [1.0] * len(PANELS), scaled_logo(310)).save(OUT / "cover.png")
    print("carátula", OUT / "cover.png")
    if args.still:
        return
    end_card()
    lateralus()
    cast_cards()
    card([("4,338 METROS SOBRE EL NIVEL DEL MAR", 76, True, 8)], "altura")
    card([("UNA NOCHE", 118, True, 14), ("UNA FIRMA", 118, True, 14)], "noche")
    card([("CUATRO FINALES", 124, True, 14)], "finales")
    card([("TERMINA LOS CUATRO", 66, True, 9), ("Y SE ABRE LA PISTA", 66, True, 9)], "abre")
    card([("VUELTA AL TAJO", 150, True, 16)], "tajo")
    print("fotogramas de la cuadrícula:", animate(sources, args.beat_frames))


if __name__ == "__main__":
    main()
