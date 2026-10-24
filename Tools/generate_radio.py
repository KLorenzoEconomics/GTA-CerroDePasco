#!/usr/bin/env python3
"""Arma las estaciones de radio (taxi) y la radio del terminal desde Tools/radio_stations.json.

La música es instrumental y la genera la API de efectos de ElevenLabs (sin derechos de autor, como music_taxi_* de
sfx_prompts.json); las frases y noticias las dice el LOCUTOR (texto a voz, Tools/voices.json). Cada pedazo se guarda en
Tools/out/radio/<huella>.wav y no se vuelve a pedir si el texto no cambió. Cada estación sale como
assets/audio/music/radio_<id>.ogg (y la del terminal, radio_terminal.ogg). Necesita ffmpeg y ELEVENLABS_API_KEY.

    python Tools/generate_radio.py --dry-run     # cuánto cuesta
    python Tools/generate_radio.py               # genera lo que falta y arma los .ogg
    python Tools/generate_radio.py --only rock   # una estación

Después: Godot --headless --path . --import
"""
import argparse
import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_sfx import CREDITS_PER_SECOND, SFX_API, TTS_API, find_ffmpeg, post  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "Tools" / "radio_stations.json"
VOICES = ROOT / "Tools" / "voices.json"
CACHE = ROOT / "Tools" / "out" / "radio"
OUT = ROOT / "assets" / "audio" / "music"
MUSIC_SECONDS = 22
GAP = 0.3  # silencio entre pedazos (s)


MUSIC_API = "https://api.elevenlabs.io/v1/music?output_format=mp3_44100_128"


def key(kind: str, text) -> str:
    if isinstance(text, dict):  # tema de la API de música
        text = json.dumps(text, sort_keys=True, ensure_ascii=False)
    return kind + "_" + hashlib.sha1(text.encode("utf-8")).hexdigest()[:12]


def label(text) -> str:
    return (text["prompt"] if isinstance(text, dict) else text)[:60]


def cost(kind: str, text) -> int:
    if kind == "music":
        return int(text["seconds"] * 50) if isinstance(text, dict) else MUSIC_SECONDS * CREDITS_PER_SECOND
    return len(text)


def piece_text(token: str, station: dict, data: dict) -> "tuple[str, str] | None":
    """('voice'|'music'|'file', texto o ruta) de un pedazo del programa."""
    kind, _, rest = token.partition(":")
    if kind == "id":
        if ":" in rest:  # id:<estación>:<n> (la radio del terminal usa la frase de otra estación)
            other, _, n = rest.partition(":")
            station = next(s for s in data["stations"] if s["id"] == other)
            rest = n
        return "voice", station["ids"][int(rest)]
    if kind == "news":
        return "voice", data["news"][int(rest)]
    if kind == "music":
        return "music", station["music"][int(rest)]
    if kind == "file":
        return "file", rest
    raise ValueError(f"pedazo desconocido: {token}")


def decode(ffmpeg: str, src: Path, dst: Path, music: bool) -> None:
    filters = "afade=t=in:d=0.4,areverse,afade=t=in:d=1.2,areverse" if music else "silenceremove=start_periods=1:start_threshold=-45dB"
    subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-i", str(src), "-ac", "1", "-ar", "44100", "-af", filters, str(dst)], check=True)


def fetch(ffmpeg: str, kind: str, text: str, api_key: str, voices: dict) -> Path:
    out = CACHE / f"{key(kind, text)}.wav"
    if out.exists():
        return out
    if kind == "music" and isinstance(text, dict):  # tema completo (API de música): instrumental
        mp3 = post(MUSIC_API, {"prompt": text["prompt"], "music_length_ms": int(text["seconds"] * 1000), "model_id": "music_v1",
                               "force_instrumental": True}, api_key)
    elif kind == "music":
        mp3 = post(SFX_API, {"text": text, "duration_seconds": MUSIC_SECONDS, "prompt_influence": 0.7}, api_key)
    else:
        speaker = voices["voices"]["LOCUTOR"]
        settings = dict(voices["default_settings"])
        settings.update({"stability": 0.4, "style": 0.45})
        mp3 = post(TTS_API.format(voice=speaker["voice_id"]), {"text": text, "model_id": voices["model_id"], "voice_settings": settings}, api_key)
    tmp = out.with_suffix(".mp3")
    tmp.write_bytes(mp3)
    decode(ffmpeg, tmp, out, kind == "music")
    tmp.unlink()
    print(f"  ok  {kind:5s} {label(text)}")
    return out


def assemble(ffmpeg: str, parts: "list[Path]", dst: Path) -> None:
    args = [ffmpeg, "-y", "-loglevel", "error"]
    for part in parts:
        args += ["-i", str(part)]
    chain = "".join(f"[{i}:a]aformat=sample_rates=44100:channel_layouts=mono,apad=pad_dur={GAP}[p{i}];" for i in range(len(parts)))
    chain += "".join(f"[p{i}]" for i in range(len(parts))) + f"concat=n={len(parts)}:v=0:a=1,"
    chain += "highpass=f=90,lowpass=f=9500,loudnorm=I=-16:TP=-1.5[out]"  # suena a radio, todas al mismo volumen
    args += ["-filter_complex", chain, "-map", "[out]", "-c:a", "libvorbis", "-q:a", "4", str(dst)]
    subprocess.run(args, check=True)
    print(f"  {dst.relative_to(ROOT)}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", help="solo esta estación (id) o 'terminal'")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    data = json.loads(DATA.read_text(encoding="utf-8"))
    programs = [(s, s["program"]) for s in data["stations"]] + [({"id": "terminal", "ids": [], "music": []}, data["terminal"]["program"])]
    if args.only:
        programs = [p for p in programs if p[0]["id"] == args.only]
    todo = {}
    for station, program in programs:
        for token in program:
            kind, text = piece_text(token, station, data)
            if kind != "file" and not (CACHE / f"{key(kind, text)}.wav").exists():
                todo[key(kind, text)] = (kind, text)
    credits = sum(cost(k, t) for k, t in todo.values())
    print(f"{len(todo)} pedazos por generar (~{credits} créditos de ElevenLabs)")
    if args.dry_run:
        for kind, text in todo.values():
            print(f"  {kind:5s} {label(text)}")
        return
    ffmpeg = find_ffmpeg()
    api_key = os.environ.get("ELEVENLABS_API_KEY", "")
    if todo and not api_key:
        sys.exit("Falta la variable de entorno ELEVENLABS_API_KEY.")
    voices = json.loads(VOICES.read_text(encoding="utf-8"))
    CACHE.mkdir(parents=True, exist_ok=True)
    for station, program in programs:
        parts = []
        for token in program:
            kind, text = piece_text(token, station, data)
            parts.append(ROOT / text if kind == "file" else fetch(ffmpeg, kind, text, api_key, voices))
        assemble(ffmpeg, parts, OUT / f"radio_{station['id']}.ogg")


if __name__ == "__main__":
    main()
