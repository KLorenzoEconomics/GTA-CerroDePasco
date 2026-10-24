#!/usr/bin/env python3
"""Genera los efectos de sonido REALISTAS del juego con la API de ElevenLabs (sound-generation y text-to-speech).

Lee Tools/sfx_prompts.json y escribe assets/audio/sfx/<nombre>.wav (mono, 44.1 kHz, 16 bits), que REEMPLAZA al sintético de
Tools/make_sfx.py con el mismo nombre. Solo usa la librería estándar + ffmpeg (para convertir el mp3 y recortar el silencio inicial).

    set ELEVENLABS_API_KEY=...            (PowerShell: $env:ELEVENLABS_API_KEY="...")
    python Tools/generate_sfx.py --dry-run          # lista qué generaría y cuántos créditos gastaría (sin llamar a la API)
    python Tools/generate_sfx.py                    # genera lo que falte o lo que cambió de prompt
    python Tools/generate_sfx.py --only crash       # solo los que empiezan con "crash"
    python Tools/generate_sfx.py --force            # regenera todo
    python Tools/generate_sfx.py --silence          # borra los efectos de la lista "silenced" (los que quedaron fuera por agudos / de videojuego)

Costo aproximado: sound-generation 20 créditos por segundo de audio; text-to-speech, 1 por carácter. La API key NUNCA se guarda en el repo.
Después: Godot --headless --path . --import
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROMPTS = ROOT / "Tools" / "sfx_prompts.json"
VOICES = ROOT / "Tools" / "voices.json"
OUT = ROOT / "assets" / "audio" / "sfx"
MANIFEST = OUT / "_ai.json"
SFX_API = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"
TTS_API = "https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=mp3_44100_128"
CREDITS_PER_SECOND = 20
SR = 44100


def find_ffmpeg() -> str:
    path = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if path:
        return path
    local = ROOT / "Tools" / "ffmpeg" / "ffmpeg.exe"
    if local.exists():
        return str(local)
    sys.exit("No encuentro ffmpeg (winget install Gyan.FFmpeg, o la variable FFMPEG).")


def signature(entry: dict) -> str:
    return hashlib.sha1(json.dumps(entry, sort_keys=True, ensure_ascii=False).encode("utf-8")).hexdigest()[:12]


def post(url: str, body: dict, key: str) -> bytes:
    request = urllib.request.Request(url, data=json.dumps(body).encode("utf-8"), method="POST",
                                     headers={"xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/mpeg"})
    with urllib.request.urlopen(request, timeout=180) as response:
        return response.read()


def to_wav(mp3: bytes, trim_start: bool) -> "list[float]":
    """mp3 -> muestras float (mono, 44.1 kHz); con trim_start quita el silencio del principio."""
    filters = ["aresample=%d" % SR]
    if trim_start:
        filters.insert(0, "silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.02")
    cmd = [find_ffmpeg(), "-v", "error", "-i", "pipe:0", "-af", ",".join(filters), "-ac", "1", "-f", "s16le", "-"]
    raw = subprocess.run(cmd, input=mp3, capture_output=True, check=True).stdout
    import array
    samples = array.array("h")
    samples.frombytes(raw)
    return [s / 32768.0 for s in samples]


def crossfade_loop(samples: "list[float]", seconds: float = 0.5) -> "list[float]":
    """Cierra un bucle: el final se mezcla con el principio."""
    n = int(SR * seconds)
    if len(samples) <= n * 3:
        return samples
    body = samples[:-n]
    for i in range(n):
        t = i / n
        body[i] = body[i] * t + samples[len(samples) - n + i] * (1.0 - t)
    return body


def save(name: str, samples: "list[float]", peak: float = 0.9) -> float:
    top = max((abs(s) for s in samples), default=0.0)
    gain = peak / top if top > 1e-6 else 1.0
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SR)
        handle.writeframes(b"".join(int(max(-1.0, min(1.0, s * gain)) * 32767).to_bytes(2, "little", signed=True) for s in samples))
    return len(samples) / SR


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", help="solo los efectos cuyo nombre empiece con esto")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--silence", action="store_true", help="borra los efectos de la lista 'silenced'")
    args = parser.parse_args()

    data = json.loads(PROMPTS.read_text(encoding="utf-8"))
    if args.silence:
        for name in data.get("silenced", []):
            for ext in ("wav", "wav.import"):
                target = OUT / f"{name}.{ext}"
                if target.exists():
                    target.unlink()
                    print("borrado", target.name)
        return

    manifest = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
    jobs = []
    for name, entry in data["effects"].items():
        jobs.append(("sfx", name, entry))
    for name, entry in data.get("voice", {}).items():
        jobs.append(("voice", name, entry))
    jobs = [j for j in jobs if (not args.only or j[1].startswith(args.only))]
    todo = [j for j in jobs if args.force or manifest.get(j[1]) != signature(j[2]) or not (OUT / f"{j[1]}.wav").exists()]
    credits = sum(int(j[2]["duration"] * CREDITS_PER_SECOND) if j[0] == "sfx" else len(j[2]["text"]) for j in todo)
    print(f"{len(todo)} de {len(jobs)} efectos por generar (~{credits} créditos de ElevenLabs)")
    if args.dry_run:
        for kind, name, entry in todo:
            print(f"  {kind:5s} {name}")
        return
    key = os.environ.get("ELEVENLABS_API_KEY", "")
    if not key:
        sys.exit("Falta la variable de entorno ELEVENLABS_API_KEY.")
    voices = json.loads(VOICES.read_text(encoding="utf-8"))
    for kind, name, entry in todo:
        try:
            if kind == "sfx":
                body = {"text": entry["prompt"], "duration_seconds": entry["duration"], "prompt_influence": entry.get("influence", 0.4)}
                if entry.get("loop"):
                    body["loop"] = True
                try:
                    mp3 = post(SFX_API, body, key)
                except urllib.error.HTTPError as error:
                    if error.code in (400, 422) and "loop" in body:  # el modelo no admite 'loop': se cierra con fundido cruzado
                        del body["loop"]
                        mp3 = post(SFX_API, body, key)
                    else:
                        raise
                samples = to_wav(mp3, trim_start=not entry.get("loop"))
                if len(samples) < SR // 5:  # el recorte del silencio se comió todo (efecto muy bajito): sin recortar
                    samples = to_wav(mp3, trim_start=False)
                if entry.get("loop"):
                    samples = crossfade_loop(samples)
            else:
                speaker = voices["voices"][entry["speaker"]]
                settings = dict(voices["default_settings"])
                settings.update({"stability": 0.45, "style": 0.5})
                body = {"text": entry["text"], "model_id": voices["model_id"], "voice_settings": settings}
                mp3 = post(TTS_API.format(voice=speaker["voice_id"]), body, key)
                samples = to_wav(mp3, trim_start=True)
                if len(samples) < SR // 5:
                    samples = to_wav(mp3, trim_start=False)
                samples = samples[: int(SR * 1.2)]  # un esfuerzo es corto: nunca más de 1.2 s
            seconds = save(name, samples)
            manifest[name] = signature(entry)
            MANIFEST.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
            print(f"  ok  {name:18s} {seconds:5.2f} s")
        except urllib.error.HTTPError as error:
            print(f"  ERROR {name}: HTTP {error.code} {error.read()[:200]!r}")
        except Exception as error:  # noqa: BLE001
            print(f"  ERROR {name}: {error}")


if __name__ == "__main__":
    main()
