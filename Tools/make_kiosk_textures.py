#!/usr/bin/env python3
"""Texturas de los quioscos de periódicos (assets/terminal/kiosk_*.png): tablones verdes pintados, mostrador de madera y techo de
calamina roja. numpy + Pillow, sin costuras, semilla fija.

    python Tools/make_kiosk_textures.py
    Godot --headless --path . --import
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "terminal"
N = 256


def noise(rng, lo, hi):
    spec = np.fft.fft2(rng.standard_normal((N, N)))
    fx = np.fft.fftfreq(N) * N
    r = np.hypot(*np.meshgrid(fx, fx))
    spec *= ((r >= lo) & (r <= hi)) / np.maximum(r, 1.0) ** 0.5
    out = np.real(np.fft.ifft2(spec))
    return (out - out.mean()) / (out.std() + 1e-9)


def save(name, rgb):
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8), "RGB").save(OUT / name, optimize=True)


def planks(rng, base, planks_n, vertical, wear):
    yy, xx = np.mgrid[0:N, 0:N]
    axis = xx if vertical else yy
    cell = N / planks_n
    idx = np.floor(axis / cell).astype(int)
    d = np.minimum(axis % cell, cell - axis % cell)
    joint = np.clip(1.0 - d / 2.0, 0, 1)
    tone = rng.normal(0, 0.04, planks_n)[idx % planks_n]
    along = yy if vertical else xx
    grain = noise(rng, 8, 40) * 0.03 + np.sin(along * 0.05 + idx * 3.0) * 0.012
    shade = 1.0 + tone + grain + noise(rng, 1, 4) * 0.03 - joint * 0.35
    shade -= np.clip(noise(rng, 6, 30) - 1.2, 0, 1) * wear  # pintura descascarada / manchas
    return np.stack([base[0] * shade, base[1] * shade, base[2] * shade], axis=-1)


def main() -> int:
    rng = np.random.default_rng(907)
    save("kiosk_wood.png", planks(rng, (0.13, 0.34, 0.2), 8, True, 0.22))  # paredes: tablones verdes
    save("kiosk_counter.png", planks(rng, (0.42, 0.28, 0.16), 4, False, 0.1))  # mostrador de madera
    # techo de calamina roja: ondas finas y óxido
    yy, xx = np.mgrid[0:N, 0:N]
    wave = 0.5 + 0.5 * np.sin(xx * (2 * np.pi * 16 / N))
    shade = 0.8 + 0.25 * wave + noise(rng, 1, 5) * 0.04 - np.clip(noise(rng, 5, 25) - 1.0, 0, 1) * 0.25
    save("kiosk_roof.png", np.stack([0.62 * shade, 0.12 * shade, 0.1 * shade], axis=-1))
    print("ok")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
