#!/usr/bin/env python3
"""Genera la música de suspenso de la sala de negociación (clave `sala`) con la API de música de ElevenLabs y la deja en
assets/audio/music/sala.wav como un bucle SIN costura.

El tema anterior (`sala.wav`, 21 s) se repetía a cada rato y se oía el corte. Este dura ~100 s y el final se funde con el principio
(el tramo final se mezcla con el inicial y el bucle arranca justo donde terminó el inicio), así el salto no se nota. Es música de fondo
de un diálogo: tensa y continua, sin melodía que tape las voces ni silencios. El prompt no puede nombrar compositores ni obras.
Necesita ffmpeg y ELEVENLABS_API_KEY.

    python Tools/generate_sala_music.py [--seconds 100] [--force]

Después: Godot --headless --path . --import
"""
import argparse
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_sfx import find_ffmpeg, post  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "Tools" / "out" / "sala_music.mp3"
OUT = ROOT / "assets" / "audio" / "music" / "sala.wav"  # WAV: bucle exacto y sin streams Ogg "en uso" al cerrar las pruebas
MUSIC_API = "https://api.elevenlabs.io/v1/music?output_format=mp3_44100_192"
CROSSFADE = 5.0
PROMPT = (
    "Dark, slow-burning suspense underscore for a tense high-stakes negotiation in a corporate boardroom while an angry crowd gathers "
    "outside. Continuous and steady with no silences and no sudden stops: a deep low cello and double bass drone that never breaks, "
    "a slow ominous pulse like a heartbeat, sparse low piano notes with long reverb, subtle tension strings that rise and fall in "
    "long waves, faint metallic textures and distant rumble, restrained and cinematic. Builds tension gradually without ever "
    "resolving, stays at a low-to-medium intensity so it works under spoken dialogue, no melody in the foreground, no drums hits, "
    "no vocals."
)


def run(args: list) -> str:
    result = subprocess.run(args, capture_output=True, text=True, check=True)
    return result.stdout


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--seconds", type=int, default=100)
    parser.add_argument("--force", action="store_true", help="vuelve a pedir el tema aunque ya esté descargado")
    args = parser.parse_args()
    key = os.environ.get("ELEVENLABS_API_KEY", "")
    if not key:
        sys.exit("Falta la variable de entorno ELEVENLABS_API_KEY.")
    RAW.parent.mkdir(parents=True, exist_ok=True)
    if args.force or not RAW.exists():
        print(f"Pidiendo {args.seconds} s de música (~{args.seconds * 50} créditos)...")
        RAW.write_bytes(post(MUSIC_API, {"prompt": PROMPT, "music_length_ms": args.seconds * 1000, "model_id": "music_v1",
                                         "force_instrumental": True}, key))
    ffmpeg = find_ffmpeg()
    ffprobe = str(Path(ffmpeg).with_name("ffprobe"))
    total = float(run([ffprobe, "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(RAW)]))
    x = CROSSFADE
    # head = 0..x, middle = x..total-x, tail = total-x..total. Bucle: middle + (tail fundido con head); termina donde head terminó.
    graph = (
        f"[0:a]asplit=3[a][b][c];"
        f"[a]atrim=0:{x},asetpts=PTS-STARTPTS[head];"
        f"[b]atrim={x}:{total - x},asetpts=PTS-STARTPTS[mid];"
        f"[c]atrim={total - x}:{total},asetpts=PTS-STARTPTS[tail];"
        f"[tail][head]acrossfade=d={x}:c1=tri:c2=tri[join];"
        f"[mid][join]concat=n=2:v=0:a=1,loudnorm=I=-20:TP=-1.5:LRA=9[out]"
    )
    subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-i", str(RAW), "-filter_complex", graph, "-map", "[out]",
                    "-c:a", "pcm_s16le", "-ar", "44100", str(OUT)], check=True)
    print("listo:", OUT)


if __name__ == "__main__":
    main()
