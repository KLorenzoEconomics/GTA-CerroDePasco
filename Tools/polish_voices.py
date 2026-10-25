#!/usr/bin/env python3
"""Pule las voces de Tools/out/VO/ con ffmpeg: recorta el silencio del inicio y del final y nivela el volumen por tipo de línea.

Objetivos de sonoridad (LUFS integrados): normal -17.5, grito -14.5 (suena cercano y fuerte), pensamiento -21.5 (suave). Así ninguna voz
destaca por sí sola pero los gritos siguen siendo gritos y los pensamientos susurros. Tope de pico: -1 dBFS.
Solo mueve la ganancia y los bordes: las palabras y el manifest.json (huellas del texto) no cambian.

    python Tools/polish_voices.py --measure          # tabla de niveles actuales por hablante y tipo
    python Tools/polish_voices.py --ids A,B,C        # pule esas líneas
    python Tools/polish_voices.py --all              # pule todas
"""
import argparse, json, re, shutil, subprocess, sys, tempfile
from pathlib import Path
from collections import defaultdict

ROOT = Path(__file__).resolve().parent.parent
VO = ROOT / "Tools" / "out" / "VO"
TARGET = {"normal": -17.5, "shout": -14.5, "thought": -21.5}
# solo se recorta el silencio del INICIO: el final se deja completo (recortar la cola cortaba el final de algunas frases)
TRIM = "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.04,afade=t=in:d=0.01,areverse,afade=t=in:d=0.06,areverse"  # el final se cierra con un fundido de 60 ms: sin clics ni colas bruscas


def ffmpeg_exe():
    return shutil.which("ffmpeg") or "ffmpeg"


def loudness(path: Path) -> float:
    r = subprocess.run([ffmpeg_exe(), "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"],
                       capture_output=True, text=True)
    m = re.findall(r"I:\s+(-?[\d.]+) LUFS", r.stderr)
    return float(m[-1]) if m else float("nan")


def lines():
    d = json.loads((ROOT / "Content" / "Data" / "Dialogues.json").read_text(encoding="utf-8"))
    for n in d["nodes"].values():
        for l in n.get("lines", []):
            kind = "shout" if l.get("shout") else "thought" if l.get("thought") else "normal"
            yield l["id"], l["speaker"], kind


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--measure", action="store_true")
    ap.add_argument("--ids", default="")
    ap.add_argument("--all", action="store_true")
    a = ap.parse_args()
    want = set(a.ids.split(",")) if a.ids else set()
    rows = [(i, s, k) for i, s, k in lines() if (VO / f"{i}.wav").exists()]
    if a.measure:
        by = defaultdict(list)
        for i, s, k in rows:
            by[(s, k)].append(loudness(VO / f"{i}.wav"))
        for (s, k), v in sorted(by.items()):
            print(f"{s:13s} {k:8s} n={len(v):2d}  LUFS medio {sum(v)/len(v):6.1f}  min {min(v):6.1f}  max {max(v):6.1f}")
        return
    for i, s, k in rows:
        if not (a.all or i in want):
            continue
        src = VO / f"{i}.wav"
        with tempfile.TemporaryDirectory() as tmp:
            trimmed = Path(tmp) / "t.wav"
            subprocess.run([ffmpeg_exe(), "-y", "-loglevel", "error", "-i", str(src), "-af", TRIM, "-ar", "24000", "-ac", "1", str(trimmed)], check=True)
            cur = loudness(trimmed)
            gain = TARGET[k] - cur if cur == cur else 0.0
            out = Path(tmp) / "o.wav"
            subprocess.run([ffmpeg_exe(), "-y", "-loglevel", "error", "-i", str(trimmed), "-af", f"volume={gain:.2f}dB,alimiter=limit=0.89:level=disabled",
                            "-ar", "24000", "-ac", "1", "-c:a", "pcm_s16le", str(out)], check=True)
            shutil.copyfile(out, src)
        print(f"{i:28s} {s:12s} {k:8s} {cur:6.1f} -> {TARGET[k]:5.1f} LUFS (ganancia {gain:+.1f} dB)")


if __name__ == "__main__":
    sys.exit(main())
