#!/usr/bin/env python3
"""Reduce las texturas de Meshy de los personajes y los vehículos a los tamaños del presupuesto gráfico (CLAUDE.md §0.1).

Personajes: assets/characters/<n>/Meshy_*_texture.png (2048) -> assets/characters/<n>/<n>_albedo.png (1024).
Vehículos:  assets/vehicles/<v>_Image_0.jpg (color), _Image_1.jpg (ORM: oclusión/rugosidad/metálico) y _Image_2.jpg
            (normales, no se usan) -> <v>_albedo.jpg (1024) y <v>_orm.jpg (512).
Los originales no se tocan. Después de correrlo: `Godot --headless --path . --import` y dev/build_models.gd.

    python Tools/make_model_textures.py
"""
import glob
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARACTERS = ["nash", "wilmer", "lucia", "valdivia", "lourdes"]
VEHICLES = ["taxi", "auto_negro", "bus", "combi", "auto_trafico"]
# NPC con esqueleto (assets/characters/npc/<n>/): textura a 512 px; los peatones además salen en variantes de color de ropa.
NPCS = ["cobrador_1", "cobrador_2", "cobrador_3", "joven", "señorita", "anticuchera", "mineros"]
NPC_TEXTURE_SIZE = {}
NPC_HEAD = ["joven", "señorita", "anticuchera", "cobrador_1", "cobrador_2", "cobrador_3", "mineros"]  # personajes con la cabeza en textura (cfg "head_texture" de dev/build_models.gd)  # la cara necesita más píxeles
NPC_VARIANTS = {"joven": [(0.50, 1.0), (0.15, 0.8)], "señorita": [(0.55, 1.9), (0.08, 2.3)]}  # (giro de tono 0-1, saturación x)


def shrink(src: str, dst: str, size: int, **save) -> None:
    img = Image.open(src).convert("RGB")
    if img.size[0] > size:
        img = img.resize((size, size), Image.LANCZOS)
    img.save(dst, **save)
    print(f"  {os.path.relpath(dst, ROOT)} {img.size}")


def recolor(img: Image.Image, hue_shift: float, sat_mul: float, head: bool = False) -> Image.Image:
    """Cambia el color de la ropa (giro de tono y más saturación) y deja intacta la piel (tonos salmón/anaranjados claros)."""
    hsv = img.convert("HSV")
    h, s_, v = hsv.split()
    hp, sp, vp = h.load(), s_.load(), v.load()
    w, hgt = img.size
    for y in range(hgt):
        for x in range(w):
            hue = hp[x, y] / 255.0
            sat = sp[x, y] / 255.0
            val = vp[x, y] / 255.0
            skin = (hue < 0.12 or hue > 0.96) and 0.2 < sat < 0.7 and val > 0.5
            if head:  # en la cabeza también se respetan las sombras de la piel y el pelo (tonos cálidos y oscuros)
                skin = (hue < 0.14 or hue > 0.94) and 0.1 < sat < 0.9
            if skin:
                continue
            hp[x, y] = int(((hue + hue_shift) % 1.0) * 255)
            sp[x, y] = min(255, int(sat * sat_mul * 255))
    return Image.merge("HSV", (h, s_, v)).convert("RGB")


def npc_textures() -> None:
    for name in NPCS:
        folder = os.path.join(ROOT, "assets", "characters", "npc", name)
        sources = sorted(glob.glob(os.path.join(folder, "Meshy_*texture.png")))
        if not sources:
            print(f"  (sin textura de Meshy para {name})")
            continue
        size = NPC_TEXTURE_SIZE.get(name, 512)
        base = Image.open(sources[-1]).convert("RGB").resize((size, size), Image.LANCZOS)
        base.save(os.path.join(folder, f"{name}_albedo.png"), optimize=True)
        print(f"  {name}_albedo.png")
        if name in NPC_HEAD:  # la cabeza va con la textura original de Meshy (2048 px, JPEG): la cara conserva su detalle
            head = Image.open(sources[-1]).convert("RGB")
            head.save(os.path.join(folder, f"{name}_head.jpg"), quality=92)
            print(f"  {name}_head.jpg")
            for i, (shift, sat) in enumerate(NPC_VARIANTS.get(name, []), start=1):
                recolor(head, shift, sat, True).save(os.path.join(folder, f"{name}_head_{i}.jpg"), quality=92)
                print(f"  {name}_head_{i}.jpg")
        for i, (shift, sat) in enumerate(NPC_VARIANTS.get(name, []), start=1):
            recolor(base, shift, sat).save(os.path.join(folder, f"{name}_albedo_{i}.png"), optimize=True)
            print(f"  {name}_albedo_{i}.png")


def main() -> None:
    npc_textures()
    for name in CHARACTERS:
        folder = os.path.join(ROOT, "assets", "characters", name)
        sources = sorted(glob.glob(os.path.join(folder, "Meshy_*_texture.png")))
        if not sources:
            print(f"  (sin textura de Meshy para {name})")
            continue
        shrink(sources[-1], os.path.join(folder, f"{name}_albedo.png"), 1024, optimize=True)
    for name in VEHICLES:
        folder = os.path.join(ROOT, "assets", "vehicles")
        color = os.path.join(folder, f"{name}_Image_0.jpg")
        orm = os.path.join(folder, f"{name}_Image_1.jpg")
        if os.path.exists(color):
            shrink(color, os.path.join(folder, f"{name}_albedo.jpg"), 1024, quality=90)
        if os.path.exists(orm):
            shrink(orm, os.path.join(folder, f"{name}_orm.jpg"), 512, quality=90)


if __name__ == "__main__":
    main()
