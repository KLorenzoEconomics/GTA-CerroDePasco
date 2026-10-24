#!/usr/bin/env python3
"""Corta los pasos sueltos de WALK y RUN (assets/audio/efectos/) para que el juego dispare un paso cada vez que un pie toca el suelo.

    python Tools/slice_steps.py            # WALK.mp3 -> assets/audio/sfx/step_walk_1..N.wav, RUN.mp3 -> step_run_1..N.wav
    python Tools/slice_steps.py --list     # solo muestra dónde detecta los pasos

Detecta cada golpe por su envolvente (umbral relativo al máximo y pausa mínima entre pasos), corta desde un poco antes del golpe hasta
que se apaga y deja fundidos cortos. Necesita numpy y ffmpeg. Si los archivos de origen cambian, vuelve a correrlo.
"""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "audio" / "efectos"
OUT = ROOT / "assets" / "audio" / "sfx"
SR = 44100
## nombre del archivo -> (prefijo de salida, largo del paso en s, pausa mínima entre pasos en s, umbral relativo)
SOURCES = {"WALK": ("step_walk", 0.34, 0.30, 0.05), "RUN": ("step_run", 0.26, 0.16, 0.30)}
MAX_STEPS = 10


def decode(path: Path) -> np.ndarray:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        sys.exit("No encuentro ffmpeg (winget install Gyan.FFmpeg).")
    raw = subprocess.run([ffmpeg, "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype="<f4").astype(np.float64)


def onsets(x: np.ndarray, gap: float, threshold: float) -> list[int]:
    window = int(SR * 0.006)
    env = np.convolve(np.abs(x), np.ones(window) / window, mode="same")
    limit = threshold * env.max()
    found: list[int] = []
    i = 0
    while i < len(env):
        if env[i] >= limit and (not found or i - found[-1] >= int(SR * gap)):
            # retrocede hasta donde empieza a subir (el inicio real del golpe)
            j = i
            while j > 0 and env[j - 1] < env[j] and env[j] > 0.35 * env[i]:
                j -= 1
            found.append(j)
            i += int(SR * gap)
        else:
            i += 1
    return found


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args()
    for name, (prefix, length, gap, threshold) in SOURCES.items():
        files = [p for p in SRC.glob("*") if p.stem.lower() == name.lower() and p.suffix.lower() in (".mp3", ".ogg", ".wav")]
        if not files:
            print(f"{name}: no hay archivo en {SRC}")
            continue
        x = decode(files[0])
        starts = onsets(x, gap, threshold)
        print(f"{name}: {len(starts)} pasos detectados en {len(x) / SR:.1f} s; separación media {np.mean(np.diff(starts)) / SR:.2f} s"
              if len(starts) > 1 else f"{name}: {len(starts)} pasos")
        if args.list:
            print("   ", [round(s / SR, 2) for s in starts])
            continue
        OUT.mkdir(parents=True, exist_ok=True)
        for old in OUT.glob(f"{prefix}_*.wav*"):
            old.unlink()
        count = 0
        for s in starts:
            a = max(s - int(SR * 0.012), 0)
            b = min(a + int(SR * length), len(x))
            if b - a < int(SR * 0.12):
                continue
            piece = x[a:b].copy()
            top = float(np.abs(piece).max())
            if top > 1e-6:
                piece *= 0.6 / top  # todos los pasos al mismo nivel: la variación la pone el juego (volumen y tono al azar)
            fade_in = int(SR * 0.004)
            fade_out = int(SR * 0.05)
            piece[:fade_in] *= np.linspace(0, 1, fade_in)
            piece[-fade_out:] *= np.linspace(1, 0, fade_out)
            count += 1
            with wave.open(str(OUT / f"{prefix}_{count}.wav"), "wb") as handle:
                handle.setnchannels(1)
                handle.setsampwidth(2)
                handle.setframerate(SR)
                handle.writeframes((np.clip(piece, -1, 1) * 32767).astype("<i2").tobytes())
            if count >= MAX_STEPS:
                break
        print(f"   -> {count} archivos {prefix}_N.wav")


if __name__ == "__main__":
    main()
