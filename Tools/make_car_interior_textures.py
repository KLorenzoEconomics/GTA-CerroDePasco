"""Texturas del interior del auto de la intro (un Toyota Corolla AE92 viejo, de noche): tapiz de terciopelo de los asientos, vinilo de
las puertas con costura, techo de tela, tablero de plástico con poro, alfombra y rejilla de parlante. Cada una con su mapa de
normales. Todo con Pillow y semillas fijas (regenerar no cambia los archivos); salen sin costuras (se repiten en cajas con mapeo
triplanar, ver dev/build_intro.gd).

    python Tools/make_car_interior_textures.py          # escribe assets/intro/*.png
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SIZE = 512
OUT = Path(__file__).resolve().parent.parent / "assets" / "intro"


def noise(seed: int, amount: float = 1.0, scale: int = 1) -> list:
    """Ruido por píxel en [-amount, amount] (con `scale` > 1, en bloques de ese tamaño)."""
    rng = random.Random(seed)
    cells = SIZE // scale
    grid = [[rng.uniform(-amount, amount) for _ in range(cells)] for _ in range(cells)]
    return [[grid[y // scale][x // scale] for x in range(SIZE)] for y in range(SIZE)]


def smooth_noise(seed: int, amount: float, cells: int) -> list:
    """Ruido de baja frecuencia sin costuras (interpolación bilineal sobre una rejilla que da la vuelta)."""
    rng = random.Random(seed)
    grid = [[rng.uniform(-1, 1) for _ in range(cells)] for _ in range(cells)]
    out = [[0.0] * SIZE for _ in range(SIZE)]
    step = SIZE / cells
    for y in range(SIZE):
        gy = y / step
        y0 = int(gy) % cells
        y1 = (y0 + 1) % cells
        fy = gy - int(gy)
        for x in range(SIZE):
            gx = x / step
            x0 = int(gx) % cells
            x1 = (x0 + 1) % cells
            fx = gx - int(gx)
            top = grid[y0][x0] * (1 - fx) + grid[y0][x1] * fx
            bottom = grid[y1][x0] * (1 - fx) + grid[y1][x1] * fx
            out[y][x] = (top * (1 - fy) + bottom * fy) * amount
    return out


def clamp(v: float) -> int:
    return max(0, min(255, int(v)))


def to_image(rgb_rows: list) -> Image.Image:
    image = Image.new("RGB", (SIZE, SIZE))
    image.putdata([tuple(clamp(c) for c in px) for row in rgb_rows for px in row])
    return image


def normal_from_height(height: list, strength: float) -> Image.Image:
    image = Image.new("RGB", (SIZE, SIZE))
    pixels = []
    for y in range(SIZE):
        ym, yp = height[(y - 1) % SIZE], height[(y + 1) % SIZE]
        row = height[y]
        for x in range(SIZE):
            dx = (row[(x + 1) % SIZE] - row[(x - 1) % SIZE]) * strength
            dy = (yp[x] - ym[x]) * strength
            length = math.sqrt(dx * dx + dy * dy + 1.0)
            pixels.append((clamp((-dx / length * 0.5 + 0.5) * 255), clamp((dy / length * 0.5 + 0.5) * 255), clamp((1.0 / length * 0.5 + 0.5) * 255)))
    image.putdata(pixels)
    return image


def save(name: str, color: Image.Image, height: list | None = None, strength: float = 0.05) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    color.save(OUT / f"{name}.png")
    if height is not None:
        normal_from_height(height, strength).save(OUT / f"{name}_n.png")
    print("guardado", name)


def velour() -> None:
    """Terciopelo de asiento: rombos tejidos, pelo a favor y en contra, mugre y desgaste."""
    fine = noise(11, 1.0)
    nap = smooth_noise(12, 1.0, 16)
    wear = smooth_noise(13, 1.0, 6)
    rows, height = [], []
    base = (44, 45, 50)  # negro carbón con un dejo azulado: tapiz oscuro
    for y in range(SIZE):
        row, hrow = [], []
        for x in range(SIZE):
            weave = math.sin((x + y) * math.tau / 8.0) * math.sin((x - y) * math.tau / 8.0)  # tejido en diagonal
            line_a = abs(((x + y) % 64) - 32) / 32.0
            line_b = abs(((x - y) % 64) - 32) / 32.0
            seam = 1.0 if max(line_a, line_b) > 0.97 else 0.0  # rombos de 64 px (costura hundida)
            tone = 1.0 + 0.12 * weave + 0.08 * fine[y][x] + 0.08 * nap[y][x] - 0.10 * max(wear[y][x], 0.0)
            if seam:  # hilo gris plateado de la costura: el dibujo se lee sobre el negro
                row.append((84, 86, 92))
            else:
                row.append((base[0] * tone, base[1] * tone, base[2] * tone))
            hrow.append(weave * 0.5 + fine[y][x] * 0.4 - seam * 1.2)
        rows.append(row)
        height.append(hrow)
    save("ae92_velour", to_image(rows), height, 0.25)


def vinyl() -> None:
    """Vinilo de panel de puerta: grano de cuero, costura de hilo a lo largo y un rayón."""
    rng = random.Random(21)
    grain = Image.new("L", (SIZE, SIZE), 128)
    draw = ImageDraw.Draw(grain)
    for _ in range(9000):  # poros del grano
        x, y = rng.randrange(SIZE), rng.randrange(SIZE)
        r = rng.choice([1, 1, 2])
        draw.ellipse((x - r, y - r, x + r, y + r), fill=rng.choice([70, 90, 190, 210]))
    grain = grain.filter(ImageFilter.GaussianBlur(0.9))
    g = list(grain.getdata())
    low = smooth_noise(22, 1.0, 8)
    rows, height = [], []
    base = (40, 38, 38)  # vinilo negro
    for y in range(SIZE):
        row, hrow = [], []
        for x in range(SIZE):
            v = (g[y * SIZE + x] - 128) / 128.0
            tone = 1.0 + 0.30 * v + 0.10 * low[y][x]
            r_, g_, b_ = base[0] * tone, base[1] * tone, base[2] * tone
            stitch = 0.0
            if abs(y - 128) <= 1 and (x % 14) < 9:  # costura: hilo plateado con puntadas
                stitch = 1.0
                r_, g_, b_ = 138, 138, 142
            if abs(y - 384) <= 1 and (x % 14) < 9:
                stitch = 1.0
                r_, g_, b_ = 138, 138, 142
            row.append((r_, g_, b_))
            hrow.append(v * 0.6 + stitch * 1.4)
        rows.append(row)
        height.append(hrow)
    save("ae92_vinyl", to_image(rows), height, 0.12)


def headliner() -> None:
    """Techo de tela color crema sucia, con manchas de humo y poro."""
    fine = noise(31, 1.0)
    stain = smooth_noise(32, 1.0, 5)
    rng = random.Random(33)
    rows = []
    for y in range(SIZE):
        row = []
        for x in range(SIZE):
            tone = 1.0 + 0.06 * fine[y][x] - 0.13 * max(stain[y][x], 0.0) + (0.04 if (x // 2 + y // 2) % 2 else 0.0)
            row.append((104 * tone, 104 * tone, 108 * tone))  # tela gris carbón (techo oscuro)
        rows.append(row)
    image = to_image(rows)
    d = ImageDraw.Draw(image)
    for _ in range(260):  # perforaciones
        x, y = rng.randrange(SIZE), rng.randrange(SIZE)
        d.point((x, y), fill=(120, 108, 88))
    save("ae92_headliner", image)


def dash() -> None:
    """Plástico del tablero: poro fino, suave brillo gastado y un tono gris pardo."""
    rng = random.Random(41)
    pores = Image.new("L", (SIZE, SIZE), 150)
    d = ImageDraw.Draw(pores)
    for _ in range(20000):
        x, y = rng.randrange(SIZE), rng.randrange(SIZE)
        d.point((x, y), fill=rng.choice([60, 80, 200]))
    pores = pores.filter(ImageFilter.GaussianBlur(0.7))
    p = list(pores.getdata())
    low = smooth_noise(42, 1.0, 7)
    rows, height = [], []
    for y in range(SIZE):
        row, hrow = [], []
        for x in range(SIZE):
            v = (p[y * SIZE + x] - 150) / 150.0
            tone = 1.0 + 0.30 * v + 0.12 * low[y][x]
            row.append((40 * tone, 40 * tone, 43 * tone))
            hrow.append(v)
        rows.append(row)
        height.append(hrow)
    save("ae92_dash", to_image(rows), height, 0.15)


def carpet() -> None:
    """Alfombra gris oscura: fibras cortas, barro seco y pisadas."""
    fine = noise(51, 1.0)
    streak = smooth_noise(52, 1.0, 24)
    mud = smooth_noise(53, 1.0, 5)
    rows, height = [], []
    for y in range(SIZE):
        row, hrow = [], []
        for x in range(SIZE):
            tone = 1.0 + 0.22 * fine[y][x] + 0.10 * streak[y][x] + 0.15 * max(mud[y][x], 0.0)
            row.append((36 * tone, 36 * tone, 39 * tone))
            hrow.append(fine[y][x])
        rows.append(row)
        height.append(hrow)
    save("ae92_carpet", to_image(rows), height, 0.2)


def grille() -> None:
    """Rejilla de parlante (repisa de la luneta): perforaciones en cuadrícula sobre cartón negro."""
    image = Image.new("RGB", (SIZE, SIZE), (24, 24, 26))
    d = ImageDraw.Draw(image)
    for gy in range(0, SIZE, 12):
        for gx in range(0, SIZE, 12):
            off = 6 if (gy // 12) % 2 else 0
            d.ellipse((gx + off, gy, gx + off + 5, gy + 5), fill=(4, 4, 5))
    height = [[0.0] * SIZE for _ in range(SIZE)]
    save("ae92_grille", image, None)


def main() -> None:
    velour()
    vinyl()
    headliner()
    dash()
    carpet()
    grille()


if __name__ == "__main__":
    main()
