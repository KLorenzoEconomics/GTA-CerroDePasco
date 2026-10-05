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


def shrink(src: str, dst: str, size: int, **save) -> None:
    img = Image.open(src).convert("RGB")
    if img.size[0] > size:
        img = img.resize((size, size), Image.LANCZOS)
    img.save(dst, **save)
    print(f"  {os.path.relpath(dst, ROOT)} {img.size}")


def main() -> None:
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
