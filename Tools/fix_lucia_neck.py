#!/usr/bin/env python3
"""Limpia el cuello de la Lucía nueva (lucia_hd): la textura de Meshy trae líneas oscuras (tendones dibujados), manchas y un
cambio brusco de tono en la piel del cuello. Sobre los texels de PIEL de las islas del cuello (assets/characters/lucia_hd/neck_mask.png,
que saca `dev/_lucia_neck_probe.gd ... mask`) el color pasa a un promedio suave de la misma piel (sin traer el color de la chaqueta ni del
pelo), con el borde fundido; lo que no es piel (cuello de la chaqueta) no se toca. Guarda lucia_hd_albedo_fixed.png, que usa
dev/build_models.gd si existe.

    python Tools/fix_lucia_neck.py
    Godot --headless --path . --import   (y volver a armar el modelo: --script res://dev/build_models.gd -- --only=lucia_hd)
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
FOLDER = ROOT / "assets" / "characters" / "lucia_hd"
SIGMA = 9.0  # px: borra las líneas finas y deja el degradado de luz del cuello
FEATHER = 2.5


def is_skin(rgb: np.ndarray) -> np.ndarray:
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    v = rgb.max(axis=2)
    s = (v - rgb.min(axis=2)) / np.maximum(v, 1e-3)
    return (r > g) & (g >= b * 0.9) & (v > 0.42) & (s > 0.12) & (s < 0.62)


def blur(arr: np.ndarray, sigma: float) -> np.ndarray:
    """Desenfoque gaussiano separable de un arreglo float (H, W) o (H, W, 3) (sin scipy: suma de copias desplazadas)."""
    radius = int(sigma * 3.0 + 0.5)
    kernel = np.exp(-0.5 * (np.arange(-radius, radius + 1) / sigma) ** 2)
    kernel /= kernel.sum()
    out = arr.astype(np.float32)
    for axis in (0, 1):
        pad = [(0, 0)] * out.ndim
        pad[axis] = (radius, radius)
        padded = np.pad(out, pad, mode="edge")
        acc = np.zeros_like(out)
        for i, k in enumerate(kernel):
            sl = [slice(None)] * out.ndim
            sl[axis] = slice(i, i + out.shape[axis])
            acc += k * padded[tuple(sl)]
        out = acc
    return out


def main() -> None:
    full = np.asarray(Image.open(FOLDER / "lucia_hd_albedo.png").convert("RGB"), dtype=np.float32) / 255.0
    full_mask = np.asarray(Image.open(FOLDER / "neck_mask.png").convert("L"), dtype=np.float32) / 255.0 > 0.5
    ys, xs = np.nonzero(full_mask)
    margin = int(SIGMA * 4)
    y0, y1 = max(ys.min() - margin, 0), min(ys.max() + margin + 1, full.shape[0])
    x0, x1 = max(xs.min() - margin, 0), min(xs.max() + margin + 1, full.shape[1])
    img = full[y0:y1, x0:x1]
    mask = full_mask[y0:y1, x0:x1]
    # el contorno de las islas se agranda 2 px: cubre el borde que el filtrado bilineal mezcla
    grown = np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)), dtype=np.float32) / 255.0 > 0.5
    skin = grown & is_skin(img)
    # no cuenta la piel oscurecida por una línea: el promedio sale de los texels de piel "normales" (sin el 12 % más oscuro)
    lum = img.mean(axis=2)
    ref = np.median(lum[skin]) if skin.any() else 0.6
    sample = skin & (lum > ref * 0.88)
    weight = blur(sample.astype(np.float32), SIGMA)
    field = blur(img * sample[..., None], SIGMA) / np.maximum(weight[..., None], 1e-4)
    cover = np.clip(weight * 3.0, 0.0, 1.0)  # donde casi no hay piel de dónde promediar no se toca
    amount = blur(skin.astype(np.float32), FEATHER) * cover
    out = img * (1.0 - amount[..., None]) + field * amount[..., None]
    changed = int((amount > 0.5).sum())
    result = full.copy()
    result[y0:y1, x0:x1] = out
    Image.fromarray(np.clip(result * 255.0, 0, 255).astype(np.uint8)).save(FOLDER / "lucia_hd_albedo_fixed.png")
    print("piel limpiada: %d texels (de %d en las islas del cuello)" % (changed, int(grown.sum())))


if __name__ == "__main__":
    main()
