#!/usr/bin/env python3
"""Genera assets/terminal/sidewalk.png: vereda de losetas de concreto (numpy + Pillow), sin costuras.

    python Tools/make_sidewalk_texture.py
    Godot --headless --path . --import

512 px = 3 m: 5 x 5 losetas de 60 cm con juntas oscuras, grano, desgaste y manchas de humedad. Semilla fija (reproducible).
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "terminal" / "sidewalk.png"
N = 512
TILES = 5


def fnoise(rng, lo, hi):
    spec = np.fft.fft2(rng.standard_normal((N, N)))
    fx = np.fft.fftfreq(N) * N
    r = np.hypot(*np.meshgrid(fx, fx))
    spec *= ((r >= lo) & (r <= hi)) / np.maximum(r, 1.0) ** 0.5
    out = np.real(np.fft.ifft2(spec))
    return (out - out.mean()) / (out.std() + 1e-9)


def main() -> int:
    rng = np.random.default_rng(6020)
    yy, xx = np.mgrid[0:N, 0:N]
    size = N // TILES  # 102 px (el resto se reparte: N no es múltiplo; se usa la fase continua)
    fx = (xx * TILES / N) % 1.0
    fy = (yy * TILES / N) % 1.0
    dx = np.minimum(fx, 1.0 - fx) * (N / TILES)
    dy = np.minimum(fy, 1.0 - fy) * (N / TILES)
    d = np.minimum(dx, dy)
    joint = np.clip(1.0 - d / 2.2, 0, 1) ** 1.5  # junta oscura de ~4 px con borde suave
    edge = np.clip(1.0 - np.abs(d - 3.5) / 2.0, 0, 1) * 0.04  # borde de la loseta un poco más claro
    tile_id = (np.floor(xx * TILES / N) + TILES * np.floor(yy * TILES / N)).astype(int)
    tone = rng.normal(0, 0.03, TILES * TILES)[tile_id]
    base = 0.50 + tone + fnoise(rng, 1, 4) * 0.025 + fnoise(rng, 4, 20) * 0.015 + fnoise(rng, 80, 250) * 0.03
    wet = np.clip(fnoise(rng, 1, 4) * 0.4 + 0.45, 0, 1)
    base *= 1.0 - wet * 0.16
    base -= joint * 0.30
    base += edge
    base -= np.clip(fnoise(rng, 3, 16) - 1.4, 0, 1) * 0.08  # manchas
    base = np.clip(base, 0.05, 0.95)
    img = np.stack([base * (1.03 - 0.06 * wet), base, base * (0.96 + 0.07 * wet)], axis=-1)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGB").save(OUT, optimize=True)
    print("ok", OUT)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
