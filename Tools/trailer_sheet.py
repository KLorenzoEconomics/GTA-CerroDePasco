"""Hoja de contacto de un set del tráiler: tres fotogramas por plano (inicio, medio, fin) para revisar encuadres.

    python Tools/trailer_sheet.py build/trailer/preview/terminal.avi salida.jpg
"""
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

avi = Path(sys.argv[1])
out = Path(sys.argv[2])
marks = json.loads(avi.with_suffix(".json").read_text(encoding="utf-8").replace("_retake", ""))
THUMB = (426, 240)
shots = marks["shots"]
sheet = Image.new("RGB", (THUMB[0] * 3, (THUMB[1] + 18) * len(shots)), (20, 20, 24))
draw = ImageDraw.Draw(sheet)
for row, shot in enumerate(shots):
    span = shot.get("out", shot["in"] + 30) - shot["in"]
    for col, f in enumerate((0.06, 0.5, 0.94)):
        at = (shot["in"] + span * f) / marks["fps"]
        raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{at:.3f}", "-i", str(avi), "-frames:v", "1", "-vf", f"scale={THUMB[0]}:{THUMB[1]}",
                              "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
        if len(raw) == THUMB[0] * THUMB[1] * 3:
            sheet.paste(Image.frombytes("RGB", THUMB, raw), (col * THUMB[0], row * (THUMB[1] + 18) + 18))
    draw.text((6, row * (THUMB[1] + 18) + 3), f"{shot['name']}  {span / marks['fps']:.1f}s", fill=(255, 220, 90))
sheet.save(out, quality=88)
print(out, len(shots), "planos")
