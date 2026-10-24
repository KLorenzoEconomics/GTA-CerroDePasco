"""Texturas del exterior de Paragsha (la explanada de tierra frente a Cráter S.A.A.).

Genera, con numpy y Pillow, en assets/paragsha/:
  mud.png          Tierra mojada, 1024 px, que se repite sin costuras: barro pardo con guijarros, charquitos oscuros y surcos.
  mud_tracks.png   Huellas de llantas de camión sobre el barro (RGBA con transparencia): se pegan como calcomanías.
  grass.png        Pasto húmedo oscuro para los taludes que rodean la explanada.
  hill.png         Ladera de cerro (pasto seco y tierra) para el fondo.

Todo sale con semillas fijas: regenerar no cambia los archivos.
Uso:  python Tools/make_paragsha_textures.py   y luego   Godot --headless --path . --import
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "paragsha"


def tileable_noise(size: int, cells: int, rng: np.random.Generator) -> np.ndarray:
    """Ruido de valores suavizado que se repite en los bordes (cells celdas por lado), valores 0..1."""
    grid = rng.random((cells, cells))
    x = np.linspace(0, cells, size, endpoint=False)
    i = np.floor(x).astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    i1 = (i + 1) % cells
    # interpolación bilineal separable
    top = grid[i][:, i] * (1 - f)[None, :] + grid[i][:, i1] * f[None, :]
    bottom = grid[i1][:, i] * (1 - f)[None, :] + grid[i1][:, i1] * f[None, :]
    return top * (1 - f)[:, None] + bottom * f[:, None]


def fbm(size: int, base_cells: int, octaves: int, rng: np.random.Generator, gain: float = 0.5) -> np.ndarray:
    out = np.zeros((size, size))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        out += amp * tileable_noise(size, base_cells * 2**o, rng)
        total += amp
        amp *= gain
    return out / total


def to_image(rgb: np.ndarray) -> Image.Image:
    return Image.fromarray(np.clip(rgb * 255.0, 0, 255).astype(np.uint8), "RGB")


def make_mud(size: int = 1024) -> Image.Image:
    rng = np.random.default_rng(4338)
    large = fbm(size, 3, 4, rng)
    mid = fbm(size, 12, 4, rng)
    fine = fbm(size, 64, 2, rng)
    # base parda: más oscura y húmeda donde el ruido grande es bajo
    dark = np.array([0.105, 0.075, 0.05])
    light = np.array([0.30, 0.215, 0.14])
    t = np.clip(0.25 + 0.75 * large * 1.1 + (mid - 0.5) * 0.35, 0, 1)[..., None]
    img = dark + (light - dark) * t
    img *= (0.85 + 0.3 * fine)[..., None]
    # charquitos: zonas bajas del ruido grande, oscuras y casi sin textura (agua turbia)
    wet = np.clip((0.40 - large) * 7.0, 0, 1)[..., None]
    img = img * (1 - wet) + np.array([0.045, 0.05, 0.055]) * wet
    # guijarros claros dispersos
    stones = (rng.random((size, size)) > 0.9986).astype(np.float32)
    stone_img = Image.fromarray((stones * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.1))
    stone = np.asarray(stone_img, dtype=np.float32)[..., None] / 255.0
    img = img * (1 - stone * 0.8) + np.array([0.42, 0.37, 0.31]) * stone * 0.8
    # surcos largos y suaves (ruido estirado en una dirección que se repite)
    ruts = np.abs(np.sin((np.arange(size)[None, :] / size) * np.pi * 6 + large * 5.0))
    img *= (0.9 + 0.12 * ruts)[..., None]
    return to_image(img)


def make_tracks(w: int = 1024, h: int = 512) -> Image.Image:
    """Dos huellas paralelas de llantas con tacos, curvándose, más oscuras que el barro y con borde levantado."""
    rng = np.random.default_rng(77)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    alpha = np.zeros((h, w), dtype=np.float32)
    shade = np.zeros((h, w), dtype=np.float32)
    for offset in (0.30, 0.62):
        center = h * offset + np.sin(xx / w * np.pi * 1.6 + offset * 6.0) * h * 0.16
        d = np.abs(yy - center)
        groove = np.clip(1.0 - d / (h * 0.06), 0, 1)
        lug = 0.55 + 0.45 * np.sign(np.sin(xx / 7.0 + offset * 40.0))  # tacos de la llanta
        edge = np.clip(1.0 - np.abs(d - h * 0.075) / (h * 0.02), 0, 1)
        alpha = np.maximum(alpha, groove * 0.85)
        shade += groove * (0.35 * lug) - edge * 0.25
    noise = fbm(max(w, h), 16, 3, rng)[:h, :w]
    alpha *= np.clip(0.65 + noise * 0.7, 0, 1)
    fade = np.clip(np.minimum(xx, w - 1 - xx) / (w * 0.12), 0, 1)  # los extremos se funden
    alpha *= fade
    rgb = np.clip(0.07 + shade * 0.05, 0.02, 0.2)
    out = np.dstack([rgb * 1.1, rgb * 0.85, rgb * 0.65, alpha])
    return Image.fromarray(np.clip(out * 255.0, 0, 255).astype(np.uint8), "RGBA")


def make_grass(size: int = 512) -> Image.Image:
    rng = np.random.default_rng(1212)
    large = fbm(size, 4, 3, rng)
    fine = fbm(size, 96, 2, rng)
    streak = (rng.random((size, size)) > 0.5).astype(np.float32)
    blades = np.asarray(Image.fromarray((streak * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8)), dtype=np.float32) / 255.0
    base = np.array([0.075, 0.12, 0.045]) + (np.array([0.17, 0.19, 0.07]) - np.array([0.075, 0.12, 0.045])) * large[..., None]
    base *= (0.75 + 0.5 * fine)[..., None] * (0.85 + 0.3 * blades)[..., None]
    dirt = np.clip((0.35 - large) * 6.0, 0, 1)[..., None]
    base = base * (1 - dirt * 0.6) + np.array([0.14, 0.10, 0.06]) * dirt * 0.6
    return to_image(base)


def make_hill(size: int = 512) -> Image.Image:
    rng = np.random.default_rng(909)
    large = fbm(size, 5, 4, rng)
    fine = fbm(size, 48, 2, rng)
    grass = np.array([0.13, 0.15, 0.07])
    soil = np.array([0.24, 0.17, 0.11])
    t = np.clip((large - 0.35) * 3.0, 0, 1)[..., None]
    img = grass + (soil - grass) * t
    img *= (0.8 + 0.4 * fine)[..., None]
    return to_image(img)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    make_mud().save(OUT / "mud.png", optimize=True)
    make_tracks().save(OUT / "mud_tracks.png", optimize=True)
    make_grass().save(OUT / "grass.png", optimize=True)
    make_hill().save(OUT / "hill.png", optimize=True)
    print("texturas de Paragsha escritas en", OUT)


if __name__ == "__main__":
    main()
