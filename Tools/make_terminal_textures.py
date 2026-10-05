#!/usr/bin/env python3
"""Recorta de las fotos de referencia del Terminal Terrestre (reference/terminal/) las fachadas, el arco y el piso, y deja
texturas para los edificios del terminal en assets/terminal/ (Pillow).

    python Tools/make_terminal_textures.py
    Godot --headless --path . --import          # después, para que Godot las importe

Cada recorte se repite en espejo (derecha-izquierda) para que la textura se pueda repetir en una pared larga sin costura.
Solo se recortan fachadas, piso y el arco; los letreros de comercios reales NO se usan (los rótulos del juego son ficticios).
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
REF = ROOT / "reference" / "terminal"
OUT = ROOT / "assets" / "terminal"

# nombre -> (foto, (x0, y0, x1, y1), repetir en espejo, factor de escala, brillo)
CROPS = {
    # Edificio de dos pisos crema con barandas rojas y alero de calamina roja (foto del patio)
    "facade_cream": ("3.png", (520, 226, 735, 300), True, 3, 1.0),
    # Ladrillo de varios pisos con fierros al aire (foto del patio)
    "facade_brick": ("3.png", (240, 150, 385, 235), True, 4, 1.05),
    # Torre de concreto con ventanas de rombo (foto del patio)
    "facade_tall": ("3.png", (385, 95, 462, 232), True, 4, 1.1),
    # Pared blanca con franja azul junto al arco (foto del arco)
    "facade_arch_wall": ("7.png", (0, 30, 545, 200), False, 1, 1.0),
    # Fachada de ladrillo con vidrio del hotel de la avenida
    "facade_hotel": ("10.png", (25, 0, 170, 90), True, 4, 1.15),
    # Concreto mojado del patio
    "concrete_wet": ("3.png", (380, 430, 640, 525), True, 4, 0.9),
    # Letrero y escudo del arco
    "arch_banner": ("5.png", (215, 74, 430, 114), False, 4, 0.9),
    "arch_shield": ("5.png", (292, 3, 346, 76), False, 6, 0.9),
}


def mirror_tile(im: Image.Image) -> Image.Image:
    out = Image.new("RGB", (im.width * 2, im.height))
    out.paste(im, (0, 0))
    out.paste(im.transpose(Image.FLIP_LEFT_RIGHT), (im.width, 0))
    return out


def stretch_ground(im: Image.Image, extra: int) -> Image.Image:
    """Alarga hacia abajo la planta baja repitiendo (estirando) las últimas filas: la foto la tapan buses y gente."""
    strip = im.crop((0, im.height - 14, im.width, im.height)).resize((im.width, extra), Image.BICUBIC)
    out = Image.new("RGB", (im.width, im.height + extra))
    out.paste(im, (0, 0))
    out.paste(strip, (0, im.height))
    return out


def make(name: str, spec) -> Path:
    src, box, tile, scale, bright = spec
    im = Image.open(REF / src).convert("RGB").crop(box)
    if name == "facade_cream":
        im = stretch_ground(im, 26)
    if tile:
        im = mirror_tile(im)
        if name == "concrete_wet":  # el piso se repite en los dos sentidos: espejo también hacia abajo (sin costuras)
            im = mirror_tile(im.transpose(Image.TRANSPOSE)).transpose(Image.TRANSPOSE)
            g = im.convert('L')  # gris azulado de concreto mojado (la foto es rosada)
            im = Image.merge('RGB', [g.point(lambda v, k=k: min(255, int(v * k))) for k in (0.82, 0.92, 1.0)])
    if scale > 1:
        im = im.resize((im.width * scale, im.height * scale), Image.LANCZOS).filter(ImageFilter.UnsharpMask(2, 60, 3))
    im.thumbnail((1024, 1024), Image.LANCZOS)
    im = ImageEnhance.Brightness(im).enhance(bright)
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}.png"
    im.save(path, optimize=True)
    return path


def main() -> int:
    for name, spec in CROPS.items():
        path = make(name, spec)
        print(f"  {path.relative_to(ROOT)}  {Image.open(path).size}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
