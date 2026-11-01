"""Revisión del corte: un fotograma por plano del EDL (con su segundo) y el volumen por segundo del tráiler.

    python Tools/trailer_review.py [archivo.mp4] [salida.jpg]
"""
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import trailer_edit as te

video = Path(sys.argv[1]) if len(sys.argv) > 1 else te.BUILD / "draft.mp4"
out = Path(sys.argv[2]) if len(sys.argv) > 2 else te.BUILD / "review.jpg"
edl = te.ACT1 + te.ACT2 + te.ACT3
TW, TH, COLS = 256, 144, 5
rows = (len(edl) + COLS - 1) // COLS
sheet = Image.new("RGB", (TW * COLS, (TH + 16) * rows), (24, 24, 28))
draw = ImageDraw.Draw(sheet)
t = 0.0
for i, e in enumerate(edl):
    at = t + e[0] * 0.55
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{at:.3f}", "-i", str(video), "-frames:v", "1", "-vf", f"scale={TW}:{TH}",
                          "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
    x, y = (i % COLS) * TW, (i // COLS) * (TH + 16)
    if len(raw) == TW * TH * 3:
        sheet.paste(Image.frombytes("RGB", (TW, TH), raw), (x, y + 16))
    name = e[3] if e[1] == "p" else (e[2] if e[1] == "image" else e[1])
    draw.text((x + 3, y + 2), f"{t:.1f}s {name}", fill=(255, 220, 90))
    t += e[0]
sheet.save(out, quality=88)
pcm = subprocess.run(["ffmpeg", "-v", "error", "-i", str(video), "-ac", "1", "-ar", "8000", "-f", "f32le", "-"], capture_output=True).stdout
x = np.frombuffer(pcm, dtype=np.float32)
levels = [20 * np.log10(np.sqrt(np.mean(x[s * 8000:(s + 1) * 8000] ** 2)) + 1e-6) for s in range(len(x) // 8000)]
print("dB/s:", " ".join(f"{v:.0f}" for v in levels))
print(subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(video), "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True, errors="replace").stderr[-420:])
