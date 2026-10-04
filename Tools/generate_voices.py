#!/usr/bin/env python3
"""Genera un .wav por línea de Content/Data/Dialogues.json con la API de ElevenLabs.

Uso:
    set ELEVENLABS_API_KEY=...           (PowerShell: $env:ELEVENLABS_API_KEY="...")
    python Tools/generate_voices.py                  # genera lo que falte
    python Tools/generate_voices.py --dry-run        # solo lista qué generaría
    python Tools/generate_voices.py --only TAXI_     # solo líneas cuyo ID empiece con TAXI_
    python Tools/generate_voices.py --force          # regenera aunque ya exista

Salida: Tools/out/VO/<LineId>.wav  (importar a /Game/Audio/VO/ conservando el nombre).
Solo usa la librería estándar. La API key NUNCA se guarda en el repo.
"""
import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
API = "https://api.elevenlabs.io/v1/text-to-speech/{voice_id}?output_format={fmt}"
PCM_RATES = {"pcm_16000": 16000, "pcm_22050": 22050, "pcm_24000": 24000, "pcm_44100": 44100}


def load_lines(dialogues_path: Path):
    data = json.loads(dialogues_path.read_text(encoding="utf-8"))
    for node in data["nodes"].values():
        for line in node.get("lines", []):
            yield line


def synthesize(api_key, voice_id, text, model_id, settings, fmt, retries=4):
    body = json.dumps({"text": text, "model_id": model_id, "voice_settings": settings}).encode("utf-8")
    req = urllib.request.Request(
        API.format(voice_id=voice_id, fmt=fmt),
        data=body,
        headers={"xi-api-key": api_key, "Content-Type": "application/json", "Accept": "application/octet-stream"},
        method="POST",
    )
    for attempt in range(1, retries + 1):
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                return resp.read()
        except urllib.error.HTTPError as e:
            detail = e.read().decode("utf-8", "replace")[:300]
            if e.code in (429, 500, 502, 503) and attempt < retries:
                wait = 2 ** attempt
                print(f"    HTTP {e.code}, reintento en {wait}s...")
                time.sleep(wait)
                continue
            raise RuntimeError(f"HTTP {e.code}: {detail}") from None
    raise RuntimeError("sin respuesta")


def write_wav(path: Path, pcm: bytes, rate: int):
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)  # PCM 16-bit little endian
        w.setframerate(rate)
        w.writeframes(pcm)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dialogues", type=Path, default=ROOT / "Content" / "Data" / "Dialogues.json")
    ap.add_argument("--voices", type=Path, default=ROOT / "Tools" / "voices.json")
    ap.add_argument("--out", type=Path, default=ROOT / "Tools" / "out" / "VO")
    ap.add_argument("--format", default="pcm_24000", choices=sorted(PCM_RATES),
                    help="pcm_44100 requiere plan Pro de ElevenLabs; el default funciona en todos")
    ap.add_argument("--only", default="", help="prefijo de LineId a generar")
    ap.add_argument("--force", action="store_true", help="regenerar aunque el archivo exista")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    cfg = json.loads(args.voices.read_text(encoding="utf-8"))
    voices = cfg["voices"]
    model_id = cfg.get("model_id", "eleven_multilingual_v2")
    default_settings = cfg.get("default_settings", {})
    thought_settings = cfg.get("thought_settings", default_settings)
    shout_settings = cfg.get("shout_settings", default_settings)

    api_key = os.environ.get("ELEVENLABS_API_KEY", "")
    if not api_key and not args.dry_run:
        print("Falta la variable de entorno ELEVENLABS_API_KEY.", file=sys.stderr)
        return 1

    if not args.dry_run:
        args.out.mkdir(parents=True, exist_ok=True)
    done = skipped = missing = failed = 0
    missing_speakers = set()

    for line in load_lines(args.dialogues):
        line_id, speaker, text = line["id"], line["speaker"], line["text"]
        if args.only and not line_id.startswith(args.only):
            continue

        target = args.out / f"{line_id}.wav"
        if target.exists() and not args.force:
            skipped += 1
            continue

        voice_id = voices.get(speaker, {}).get("voice_id", "")
        if not voice_id:
            missing += 1
            missing_speakers.add(speaker)
            continue

        if args.dry_run:
            print(f"[dry-run] {line_id} ({speaker}): {text[:60]}")
            done += 1
            continue

        # Gritos y pensamientos tienen su propio perfil; el resto usa el base con la estabilidad propia del hablante.
        if line.get("shout"):
            settings = shout_settings
        elif line.get("thought"):
            settings = thought_settings
        else:
            settings = dict(default_settings)
            if "stability" in voices[speaker]:
                settings["stability"] = voices[speaker]["stability"]
        print(f"{line_id} ({speaker}) ...", end=" ", flush=True)
        try:
            pcm = synthesize(api_key, voice_id, text, model_id, settings, args.format)
            write_wav(target, pcm, PCM_RATES[args.format])
            print("ok")
            done += 1
        except Exception as e:  # una línea fallida no debe tumbar el lote
            print(f"ERROR: {e}")
            failed += 1

    print(f"\nGeneradas: {done} · Ya existían: {skipped} · Sin voice_id: {missing} · Fallidas: {failed}")
    if missing_speakers:
        print("Speakers sin voice_id en voices.json: " + ", ".join(sorted(missing_speakers)))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
