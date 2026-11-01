#!/usr/bin/env python3
"""Lonas de plástico de los toldos de los mineros (assets/paragsha/tarp_*.png y tarp_normal.png), pintadas con Pillow + numpy:
polietileno tejido (trama fina de cintas), costuras soldadas a los lados con su dobladillo reforzado y ojales metálicos, arrugas
y pliegues, goteras y mugre de la lluvia y de las manos. Cada archivo es UNA lona de 3 m (ancho) × 3.2 m (largo, hacia el sur): el
toldo repite ese cuadro a lo largo (varias lonas amarradas una junto a otra). Se reproduce igual cada vez (semilla propia).

    python Tools/make_tarp_textures.py
    Godot --headless --path . --import
"""
from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "paragsha"
W, H = 768, 819  # 3 m x 3.2 m (256 px por metro)
TILE_W_M = 3.0
HEM = 34  # dobladillo reforzado a los lados (px)

COLORS = {"blue": (36, 84, 160), "yellow": (222, 176, 40), "teal": (30, 98, 140)}


def _noise(rng: np.random.Generator, scale: int, amount: float) -> np.ndarray:
    """Ruido suave (0-1) de manchas de ~`scale` px."""
    small = rng.random((max(H // scale, 2), max(W // scale, 2)))
    img = Image.fromarray((small * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0 * amount


def height_map(seed: int) -> np.ndarray:
    """Relieve de la lona (0-1): trama tejida, pliegues grandes y arrugas finas."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    weave = 0.5 + 0.25 * np.sin(x * 2 * math.pi / 5.0) * np.sin(y * 2 * math.pi / 5.0)  # cintas cruzadas cada 5 px
    folds = np.zeros((H, W), dtype=np.float32)
    for _ in range(7):  # pliegues largos que cruzan la lona (donde se tensó o se aflojó)
        a = rng.uniform(0.0, math.pi)
        c = rng.uniform(-0.2, 1.2)
        d = (x / W - 0.5) * math.cos(a) + (y / H - 0.5) * math.sin(a) + 0.5 - c
        folds += np.exp(-(d * 40.0) ** 2) * rng.uniform(0.25, 0.6) * rng.choice([-1.0, 1.0])
    wrinkles = _noise(rng, 24, 0.5) + _noise(rng, 9, 0.25)
    return np.clip(weave * 0.35 + 0.5 + folds * 0.3 + (wrinkles - 0.37) * 0.5, 0.0, 1.0)


def make(name: str, color: tuple[int, int, int], seed: int) -> None:
    rng = np.random.default_rng(seed)
    h = height_map(seed)
    base = np.zeros((H, W, 3), dtype=np.float32)
    base[:] = color
    # luz y sombra de los pliegues: el relieve aclara u oscurece el color
    shade = 0.62 + 0.75 * (h - 0.3)
    img = base * shade[..., None]
    # trama: cintas con un brillo fino
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    ribbon = 0.5 + 0.5 * np.sin(x * 2 * math.pi / 5.0) * np.sin(y * 2 * math.pi / 5.0)
    img *= (0.93 + 0.12 * ribbon)[..., None]
    # mugre: sube desde un lado y manchas, goteras en vetas verticales
    dirt = _noise(rng, 60, 1.0) * 0.5 + _noise(rng, 14, 0.5) * 0.35
    img *= (1.0 - 0.38 * dirt)[..., None]
    streaks = np.zeros((H, W), dtype=np.float32)
    for _ in range(26):
        sx = int(rng.integers(HEM, W - HEM))
        sy = int(rng.integers(0, H // 2))
        length = int(rng.integers(120, 520))
        width = int(rng.integers(2, 7))
        streaks[sy:sy + length, max(sx - width // 2, 0):sx + width // 2 + 1] += float(rng.uniform(0.25, 0.7))
    streaks = np.asarray(Image.fromarray((np.clip(streaks, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)), dtype=np.float32) / 255.0
    img *= (1.0 - 0.28 * streaks)[..., None]
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).convert("RGBA")
    d = ImageDraw.Draw(im, "RGBA")
    light = tuple(min(int(c * 1.35 + 22), 255) for c in color)
    dark = tuple(int(c * 0.42) for c in color)
    # dobladillo reforzado y costuras soldadas a los lados (la lona sigue en la lona vecina)
    for x0, x1 in ((0, HEM), (W - HEM, W)):
        d.rectangle((x0, 0, x1, H), fill=(*tuple(int(c * 0.82) for c in color), 120))
    for sx in (HEM, W - HEM):
        d.line((sx, 0, sx, H), fill=(*dark, 200), width=3)
        d.line((sx + (3 if sx < W // 2 else -3), 0, sx + (3 if sx < W // 2 else -3), H), fill=(*light, 150), width=2)
    for sx in (HEM // 2, W - HEM // 2):  # puntada
        for sy in range(8, H, 18):
            d.line((sx, sy, sx, sy + 9), fill=(*dark, 150), width=2)
    # ojales de metal con su soguilla a la altura de los palos (cada ~0.6 m) y una soga cruzada
    for sy in list(range(40, H - 20, 154)):
        for sx in (HEM // 2, W - HEM // 2):
            d.ellipse((sx - 9, sy - 9, sx + 9, sy + 9), fill=(34, 34, 38, 255), outline=(172, 176, 182, 255), width=3)
            d.ellipse((sx - 4, sy - 4, sx + 4, sy + 4), fill=(8, 8, 10, 255))
            d.line((sx, sy, sx + (36 if sx < W // 2 else -36), sy + 12), fill=(196, 168, 112, 255), width=4)
    # pliegues marcados: un trazo claro (arista) y otro oscuro (valle) junto a cada uno, suaves
    out = Image.fromarray(np.asarray(im.convert("RGB"), dtype=np.uint8))
    out = out.filter(ImageFilter.GaussianBlur(0.6))
    OUT.mkdir(parents=True, exist_ok=True)
    out.save(OUT / f"tarp_{name}.png")
    print(OUT / f"tarp_{name}.png")
    if name == "blue":  # el relieve sirve para todas (mismo tejido)
        gy, gx = np.gradient(h * 9.0)
        nrm = np.dstack((-gx, -gy, np.ones_like(h)))
        nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
        Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(OUT / "tarp_normal.png")
        print(OUT / "tarp_normal.png")


def main() -> None:
    for i, (name, color) in enumerate(COLORS.items()):
        make(name, color, 4338 + i * 7)


if __name__ == "__main__":
    main()
