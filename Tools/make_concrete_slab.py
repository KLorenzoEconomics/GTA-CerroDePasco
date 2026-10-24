#!/usr/bin/env python3
"""Genera assets/terminal/concrete_slab.png: concreto empistado (losas con juntas) agrietado y mojado, sin costuras (numpy + Pillow).

    python Tools/make_concrete_slab.py
    Godot --headless --path . --import

1024x1024 px = 12 x 12 m (1.2 cm/px): 4 x 4 losas de 3 m, juntas oscuras, grietas finas que cruzan las losas, grano de agregado,
manchas de humedad (más oscuras y frías) y charquitos de brillo bajo. Todo periódico: se repite sin costura. Semilla fija (reproducible).
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "terminal" / "concrete_slab.png"
N = 1024
SLABS = 4
SLAB = N // SLABS


def fnoise(rng: np.random.Generator, lo: float, hi: float) -> np.ndarray:
    """Ruido periódico filtrado por banda en frecuencia (ciclos por textura), normalizado a media 0 y desviación 1."""
    spec = np.fft.fft2(rng.standard_normal((N, N)))
    fx = np.fft.fftfreq(N) * N
    r = np.hypot(*np.meshgrid(fx, fx))
    spec *= ((r >= lo) & (r <= hi)) / np.maximum(r, 1.0) ** 0.5
    out = np.real(np.fft.ifft2(spec))
    return (out - out.mean()) / (out.std() + 1e-9)


def stamp(arr: np.ndarray, x: int, y: int, value: float, radius: int) -> None:
    for dy in range(-radius, radius + 1):
        for dx in range(-radius, radius + 1):
            if dx * dx + dy * dy <= radius * radius + 1:
                arr[(y + dy) % N, (x + dx) % N] = max(arr[(y + dy) % N, (x + dx) % N], value)


def crack(rng: np.random.Generator, mask: np.ndarray, x: float, y: float, ang: float, length: int, width: int, branch: int) -> None:
    """Camino aleatorio con rumbo que cambia poco: una grieta; a veces se ramifica."""
    for i in range(length):
        ang += rng.normal(0, 0.016)
        x += np.cos(ang) * 1.6
        y += np.sin(ang) * 1.6
        stamp(mask, int(x), int(y), 1.0, width)
        if branch > 0 and rng.random() < 0.012:
            crack(rng, mask, x, y, ang + rng.choice([-1, 1]) * rng.uniform(0.5, 1.1), length // 3, max(width - 1, 0), branch - 1)


def build() -> Image.Image:
    rng = np.random.default_rng(4338)
    yy, xx = np.mgrid[0:N, 0:N]

    # tono por losa: cada una sale un poco más clara u oscura
    tone = np.zeros((N, N))
    offs = rng.normal(0, 0.035, (SLABS, SLABS))
    sx, sy = xx // SLAB, yy // SLAB
    tone += fnoise(rng, 1, 3) * 0.03  # sin losas cuadradas: solo variación suave de tono

    # juntas: líneas oscuras con borde torcido (la losa se despostilla) y una junta de dilatación más ancha en una dirección
    wob_x = fnoise(rng, 2, 14) * 2.2
    wob_y = fnoise(rng, 2, 14) * 2.2
    dist_x = np.abs(((xx + wob_x + SLAB // 2) % SLAB) - SLAB // 2)
    dist_y = np.abs(((yy + wob_y + SLAB // 2) % SLAB) - SLAB // 2)
    joint = np.zeros((N, N))  # sin juntas en cuadrícula: las grietas largas e irregulares hacen de juntas
    chip = np.zeros((N, N))
    # sombra suave a ambos lados de la junta (el agua se junta ahí y se ve más oscuro)
    joint_soft = np.zeros((N, N))

    # grietas: finas y largas (cruzan losas), algunas de pelo y otras abiertas; en 8 hay más
    cracks = np.zeros((N, N))
    for k in range(6):  # grietas largas casi horizontales y diagonales que cortan el piso en paños irregulares
        base_ang = rng.choice([0.0, np.pi, 0.35, np.pi - 0.35, -1.3]) + rng.normal(0, 0.1)
        crack(rng, cracks, rng.uniform(0, N), rng.uniform(0, N), base_ang, int(rng.integers(560, 800)), 1, 0)
    # un par de grietas cortas de pelo
    for _ in range(4):
        crack(rng, cracks, rng.uniform(0, N), rng.uniform(0, N), rng.uniform(0, 2 * np.pi), int(rng.integers(120, 240)), 0, 0)
    # borde de la grieta un poco más oscuro (se ve la profundidad) y halo claro por humedad: se suaviza con la FFT
    fx = np.fft.fftfreq(N) * N
    rr = np.hypot(*np.meshgrid(fx, fx))
    blur = lambda a, s: np.real(np.fft.ifft2(np.fft.fft2(a) * np.exp(-(rr * s * np.pi / N) ** 2 * 2)))
    crack_soft = blur(cracks, 2.0)
    crack_halo = np.clip(blur(cracks, 7.0) * 3.0, 0, 1)

    # agregado y poros: grano fino + piedrecitas
    grain = fnoise(rng, 120, 480)
    pores = (fnoise(rng, 90, 400) > 2.0).astype(float)
    mottle_low = fnoise(rng, 1, 5)
    mottle_mid = fnoise(rng, 5, 24)
    # manchas de humedad: grandes zonas oscuras y frías (el concreto mojado se oscurece), con borde irregular
    wet = np.clip(fnoise(rng, 1, 4) * 0.45 + fnoise(rng, 4, 14) * 0.12 + 0.5, 0, 1)
    # manchas de aceite / hollín
    stain = np.clip(fnoise(rng, 3, 20) - 1.3, 0, 1)

    base = 0.43 + tone + mottle_low * 0.025 + mottle_mid * 0.014 + grain * 0.03
    base *= 1.0 - wet * 0.2  # mojado: más oscuro
    base -= stain * 0.07
    base -= joint_soft * 0.06
    base -= joint * 0.2
    base -= chip * 0.05
    base -= crack_soft * 0.22
    base -= crack_halo * 0.025
    base -= pores * 0.05
    base = np.clip(base, 0.04, 0.95)

    # color: gris neutro; lo mojado vira a azul frío y lo seco a gris cálido
    r = base * (1.03 - 0.07 * wet)
    g = base * (1.0 - 0.01 * wet)
    b = base * (0.97 + 0.07 * wet)
    img = np.stack([r, g, b], axis=-1)
    return Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGB")


def main() -> int:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    im = build()
    im.save(OUT, optimize=True)
    print(f"  {OUT.relative_to(ROOT)}  {im.size}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
