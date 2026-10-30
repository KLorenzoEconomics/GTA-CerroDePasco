#!/usr/bin/env python3
"""Texturas del lobby de Cráter S.A.A. (assets/lobby/TEX_*.png), 512 px y sin costuras.

Genera con numpy + Pillow (reproducible, semilla fija):
  TEX_FLOOR   mármol pulido en baldosas de 2 m (2×2 por imagen: 4 m) con vetas y juntas finas
  TEX_WALL    revoque crema con manchas suaves y grano
  TEX_WOOD    nogal con vetas y poros (zócalos, mostrador, bases)
  TEX_LEATHER cuero con arrugas y poros (sillones, sillas)
  TEX_CARPET  alfombra tejida (trama de hilos)
  TEX_CEILING techo acústico con juntas y poros
  TEX_STONE   piedra clara pulida (tapa del mostrador, mesa)
  TEX_PARQUET parquet de listones de roble oscuro (sala de directorio)
Después: Godot --headless --path . --import
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "lobby")
N = 512
RNG = np.random.default_rng(20261012)


def fbm(octaves=5, base=4, persistence=0.55, size=N):
    """Ruido de valores sin costuras: suma de capas interpoladas con envoltura."""
    total = np.zeros((size, size))
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        cells = base * (2 ** o)
        grid = RNG.random((cells, cells))
        # interpolación bicúbica sencilla (smoothstep) con envoltura
        xs = np.linspace(0, cells, size, endpoint=False)
        x0 = np.floor(xs).astype(int)
        t = xs - x0
        t = t * t * (3 - 2 * t)
        x1 = (x0 + 1) % cells
        top = grid[:, x0] * (1 - t) + grid[:, x1] * t
        layer = top[x0, :] * (1 - t)[:, None] + top[x1, :] * t[:, None]
        total += layer * amp
        norm += amp
        amp *= persistence
    return total / norm


def save(name, rgb):
    arr = np.clip(rgb, 0.0, 1.0)
    img = Image.fromarray((arr * 255).astype(np.uint8), "RGB")
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".png"))
    print("  ok ", name)


def mix(a, b, t):
    return a[None, None, :] * (1 - t[..., None]) + b[None, None, :] * t[..., None]


def floor():
    v = fbm(5, 3)
    warp = fbm(4, 2)
    # vetas: crestas de ruido deformado
    ridge = 1.0 - np.abs(np.sin((v * 9.0 + warp * 5.0) * np.pi))
    veins = np.clip(ridge, 0, 1) ** 6
    base = mix(np.array([0.90, 0.87, 0.82]), np.array([0.78, 0.74, 0.68]), fbm(4, 2))
    img = base * (1 - 0.35 * veins[..., None]) + 0.0
    # cada baldosa (256 px) con su tono
    for ty in range(2):
        for tx in range(2):
            tone = 0.94 + RNG.random() * 0.1
            img[ty * 256:(ty + 1) * 256, tx * 256:(tx + 1) * 256] *= tone
    img *= (0.97 + 0.03 * RNG.random((N, N)))[..., None]
    # juntas finas
    for k in (0, 256):
        img[k:k + 2, :] *= 0.55
        img[:, k:k + 2] *= 0.55
    save("TEX_FLOOR", img)


def wall():
    """Revoque veneciano crema: nubes suaves de dos tonos, vetas de llana en diagonal y grano fino; más contraste y menos naranja que
    antes. Además del color sale TEX_WALL_N (normal) con el grano y las pasadas de llana, para que la luz rasante le dé relieve.
    Usa su propia semilla para no cambiar el resto de las texturas."""
    global RNG
    saved = RNG
    RNG = np.random.default_rng(777)
    try:
        cloud = fbm(5, 3)
        mid = fbm(4, 6)
        grain = RNG.random((N, N))
        yy, xx = np.mgrid[0:N, 0:N] / N
        strokes = np.sin((xx * 5.0 + yy * 3.0 + fbm(3, 3) * 2.2) * 2 * np.pi)  # pasadas de llana (periódicas: sin costura)
        stroke_h = fbm(4, 8) * (0.5 + 0.5 * strokes)
        t = np.clip(0.5 + (cloud - 0.5) * 1.7 + (mid - 0.5) * 0.5, 0.0, 1.0)
        img = mix(np.array([0.92, 0.88, 0.79]), np.array([0.76, 0.72, 0.63]), t)  # un poco más claro que antes (0.84/0.66); las manchas siguen
        img *= (0.93 + 0.14 * stroke_h)[..., None]
        img *= (0.95 + 0.07 * grain)[..., None]
        save("TEX_WALL", img)
        h = 0.55 * stroke_h + 0.35 * mid + 0.25 * grain
        dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
        dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
        k = 5.0
        nrm = np.stack([-dx * k, dy * k, np.ones_like(h)], axis=-1)
        nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
        save("TEX_WALL_N", nrm * 0.5 + 0.5)
    finally:
        RNG = saved


def wood():
    warp = fbm(4, 2)
    y = np.linspace(0, 1, N, endpoint=False)[:, None] * np.ones((1, N))
    rings = np.sin((y * 14.0 + warp * 6.0) * 2 * np.pi)
    fine = np.sin((y * 90.0 + fbm(5, 4) * 12.0) * 2 * np.pi)
    t = 0.5 + 0.25 * rings + 0.1 * fine
    img = mix(np.array([0.25, 0.14, 0.08]), np.array([0.45, 0.27, 0.15]), np.clip(t, 0, 1))
    pores = (RNG.random((N, N)) > 0.985)
    img[pores] *= 0.55
    img *= (0.95 + 0.05 * RNG.random((N, N)))[..., None]
    save("TEX_WOOD", img)


def leather():
    cells = fbm(6, 6, 0.6)
    cracks = np.clip(1.0 - np.abs(cells - 0.5) * 10.0, 0, 1) ** 2
    blotch = fbm(4, 2)
    base = mix(np.array([0.36, 0.17, 0.10]), np.array([0.52, 0.27, 0.16]), blotch)
    img = base * (1 - 0.42 * cracks[..., None])
    img *= (0.94 + 0.1 * RNG.random((N, N)))[..., None]
    save("TEX_LEATHER", img)


def carpet():
    thread = np.zeros((N, N))
    for k in range(0, N, 4):
        thread[k:k + 2, :] += 0.5
        thread[:, k:k + 2] += 0.5
    wear = fbm(5, 3)
    base = mix(np.array([0.10, 0.17, 0.32]), np.array([0.16, 0.25, 0.44]), wear)
    img = base * (0.82 + 0.22 * thread[..., None] + 0.08 * RNG.random((N, N))[..., None])
    save("TEX_CARPET", img)


def ceiling():
    base = mix(np.array([0.9, 0.87, 0.82]), np.array([0.84, 0.8, 0.74]), fbm(4, 2))
    pores = RNG.random((N, N)) > 0.97
    base[pores] *= 0.7
    for k in (0, 256):
        base[k:k + 3, :] *= 0.6
        base[:, k:k + 3] *= 0.6
    save("TEX_CEILING", base * (0.97 + 0.03 * RNG.random((N, N)))[..., None])


def stone():
    v = fbm(5, 3)
    warp = fbm(3, 2)
    veins = np.clip(1.0 - np.abs(np.sin((v * 6.0 + warp * 4.0) * np.pi)), 0, 1) ** 8
    base = mix(np.array([0.94, 0.92, 0.88]), np.array([0.86, 0.83, 0.78]), fbm(4, 2))
    save("TEX_STONE", base * (1 - 0.25 * veins[..., None]))


def parquet():
    img = np.zeros((N, N, 3))
    plank_h = 64  # 8 hileras; cada una con juntas a distinto largo
    for row in range(N // plank_h):
        y0 = row * plank_h
        offset = int(RNG.random() * 256)
        x = -offset
        while x < N:
            length = int(180 + RNG.random() * 150)
            tone = 0.82 + RNG.random() * 0.3
            grain = fbm(4, 3)[y0:y0 + plank_h, :]
            stripe = np.sin((np.arange(N)[None, :] * 0.02 + grain * 9.0) * 2 * np.pi)
            base = mix(np.array([0.22, 0.12, 0.07]), np.array([0.40, 0.23, 0.12]), np.clip(0.5 + 0.35 * stripe[:, :] * 0.5 + (grain[:, :] - 0.5), 0, 1))
            xa, xb = max(x, 0), min(x + length, N)
            if xb > xa:
                img[y0:y0 + plank_h, xa:xb] = base[:, xa:xb] * tone
                img[y0:y0 + plank_h, xa:xa + 2] *= 0.45  # junta de la cabeza del listón
            x += length
        img[y0:y0 + 2, :] *= 0.5
    img *= (0.95 + 0.06 * RNG.random((N, N)))[..., None]
    save("TEX_PARQUET", img)


if __name__ == "__main__":
    print("Texturas del lobby ->", OUT)
    for fn in (floor, wall, wood, leather, carpet, ceiling, stone, parquet):
        fn()
