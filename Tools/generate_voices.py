#!/usr/bin/env python3
"""Genera un .wav por línea de Content/Data/Dialogues.json con la API de ElevenLabs.

Uso:
    set ELEVENLABS_API_KEY=...           (PowerShell: $env:ELEVENLABS_API_KEY="...")
    python Tools/generate_voices.py                  # genera lo que falte
    python Tools/generate_voices.py --dry-run        # solo lista qué generaría
    python Tools/generate_voices.py --only TAXI_     # solo líneas cuyo ID empiece con TAXI_
    python Tools/generate_voices.py --force          # regenera aunque ya exista
    python Tools/generate_voices.py --audit          # compara las voces con el guion actual (sin API key)
    python Tools/generate_voices.py --adopt          # da por buenas las voces sin registro (usa el texto ACTUAL del guion)

Cada carpeta de salida lleva un manifest.json {LineId: sha1(texto)[:12]}. Si el texto de una línea cambia, su voz queda
"vieja": el juego deja de reproducirla (el subtítulo y el audio no se descuadran) y este script la regenera sola.

Salida: Tools/out/VO/<LineId>.wav  (importar a /Game/Audio/VO/ conservando el nombre).
Solo usa la librería estándar. La API key NUNCA se guarda en el repo.
"""
import argparse
import hashlib
import json
import re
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


MANIFEST = "manifest.json"


def text_hash(text: str) -> str:
    """Misma huella que DialogueManager.text_hash (sha1 del UTF-8, 12 caracteres)."""
    return hashlib.sha1(text.encode("utf-8")).hexdigest()[:12]


def load_manifest(out_dir: Path) -> dict:
    path = out_dir / MANIFEST
    if path.exists():
        return json.loads(path.read_text(encoding="utf-8"))
    return {}


def save_manifest(out_dir: Path, manifest: dict) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / MANIFEST).write_text(json.dumps(manifest, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def line_status(out_dir: Path, manifest: dict, line_id: str, text: str) -> str:
    """'missing' (no hay wav), 'ok' (el wav es de este texto), 'stale' (es de otro texto) o 'unknown' (sin registro)."""
    if not (out_dir / f"{line_id}.wav").exists():
        return "missing"
    recorded = manifest.get(line_id)
    if recorded is None:
        return "unknown"
    return "ok" if recorded == text_hash(text) else "stale"


def synthesize_short_safe(api_key, voice_id, text, model_id, settings, fmt, attempts=6):
    """Las frases muy cortas ("¡Ay, mi carro!") a veces salen con palabras de más o con silencios largos: se sube la estabilidad y,
    si el audio dura mucho más de lo que dura el texto, se vuelve a pedir (hasta `attempts` veces) y se queda con el más corto."""
    words = len(re.findall(r"\w+", text))
    if words > 6:
        return synthesize(api_key, voice_id, text, model_id, settings, fmt)
    settings = dict(settings)
    settings["stability"] = max(float(settings.get("stability", 0.5)), 0.8)
    settings["style"] = 0.0
    # el "¡" / "¿" de apertura hace que el modelo invente palabras en frases de dos o tres palabras: se pide sin ellos
    text = text.replace("¡", "").replace("¿", "")
    limit = 0.5 * words + 1.2  # segundos: lo normal para un grito corto es 0.4 s por palabra
    best = None
    for n in range(attempts):
        pcm = synthesize(api_key, voice_id, text, model_id, settings, fmt)
        seconds = len(pcm) / (PCM_RATES[fmt] * 2.0)
        if best is None or len(pcm) < len(best):
            best = pcm
        if seconds <= limit:
            return pcm
        print(f"[{seconds:.1f} s > {limit:.1f} s, reintento {n + 1}]", end=" ", flush=True)
    return best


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
    return main_with_args(None)


def main_with_args(argv) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dialogues", type=Path, default=ROOT / "Content" / "Data" / "Dialogues.json")
    ap.add_argument("--voices", type=Path, default=ROOT / "Tools" / "voices.json")
    ap.add_argument("--out", type=Path, default=ROOT / "Tools" / "out" / "VO")
    ap.add_argument("--format", default="pcm_24000", choices=sorted(PCM_RATES),
                    help="pcm_44100 requiere plan Pro de ElevenLabs; el default funciona en todos")
    ap.add_argument("--only", default="", help="prefijo de LineId a generar")
    ap.add_argument("--force", action="store_true", help="regenerar aunque el archivo exista")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--legacy", action="store_true", help="ignora Tools/voice_direction.json (ajustes base de antes de la dirección de actuación)")
    ap.add_argument("--speaker", default="", help="solo las líneas de estos hablantes (separados por coma)")
    ap.add_argument("--audit", action="store_true", help="lista voces ok / viejas / sin registro / faltantes y sale")
    ap.add_argument("--adopt", action="store_true", help="registra como buenas las voces sin registro (texto actual) y sale")
    args = ap.parse_args(argv)

    cfg = json.loads(args.voices.read_text(encoding="utf-8"))
    voices = cfg["voices"]
    model_id = cfg.get("model_id", "eleven_multilingual_v2")
    default_settings = cfg.get("default_settings", {})
    thought_settings = cfg.get("thought_settings", default_settings)
    shout_settings = cfg.get("shout_settings", default_settings)

    direction_path = ROOT / "Tools" / "voice_direction.json"
    direction = json.loads(direction_path.read_text(encoding="utf-8")) if direction_path.exists() and not args.legacy else {}

    manifest = load_manifest(args.out)
    if args.audit or args.adopt:
        counts = {"ok": 0, "stale": 0, "unknown": 0, "missing": 0}
        for line in load_lines(args.dialogues):
            status = line_status(args.out, manifest, line["id"], line["text"])
            counts[status] += 1
            if args.adopt and status == "unknown":
                manifest[line["id"]] = text_hash(line["text"])
                status = "ok (adoptada)"
            if status in ("stale", "unknown") or status.startswith("ok (") or (args.audit and status == "missing" and args.only):
                print(f"{status:14s} {line['id']}: {line['text'][:70]}")
        if args.adopt:
            save_manifest(args.out, manifest)
        print(f"\nok: {counts['ok']} · viejas (texto cambiado): {counts['stale']} · sin registro: {counts['unknown']} · sin voz: {counts['missing']}")
        return 1 if args.audit and counts["stale"] else 0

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
        if args.speaker and speaker not in args.speaker.split(","):
            continue

        target = args.out / f"{line_id}.wav"
        status = line_status(args.out, manifest, line_id, text)
        if status in ("ok", "unknown") and not args.force:  # 'unknown' = voz sin registro: se respeta (ver --adopt)
            skipped += 1
            continue
        if status == "stale" and not args.force:
            print(f"{line_id}: el texto cambió, se regenera")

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
            settings = dict(shout_settings)
            kind = "shout"
        elif line.get("thought"):
            settings = dict(thought_settings)
            kind = "dry" if line.get("dry") else "thought"
        else:
            settings = dict(default_settings)
            kind = "normal"
            if "stability" in voices[speaker]:
                settings["stability"] = voices[speaker]["stability"]
        # Dirección de actuación (Tools/voice_direction.json): por hablante y tipo, y por línea (ajustes y texto de entrada)
        line_dir = direction.get("lines", {}).get(line_id, {})
        speaker_dir = {} if line_dir.get("legacy") else direction.get("speakers", {}).get(speaker, {})  # "legacy": ajustes base de antes de la dirección
        if kind == "dry" and "dry" not in speaker_dir:
            kind = "thought"
        settings.update(speaker_dir.get(kind, {}))
        settings.update(line_dir.get("settings", {}))
        api_text = line_dir.get("input", text)
        for word, spoken in direction.get("pronounce", {}).items():  # cómo se envía a la API una palabra que la voz lee mal (el subtítulo no cambia)
            api_text = re.sub(r"%s" % re.escape(word), spoken, api_text)
        # un "…" al final hace que la voz deje un sonido raro de cola (o invente sílabas: "…ya no tenemos tiempo. Nina Smith da"): se
        # cierra con punto, para todos (antes solo para los de "plain_ending")
        api_text = re.sub(r"(…|\.\.\.)\s*$", ".", api_text)
        # el "¡" / "¿" de apertura hace que el modelo invente palabras al empezar ("Oye, epa, pana", "Bona dien es" por "¿Tienes"): se
        # pide sin ellos; los signos de cierre se quedan y dan la entonación
        api_text = api_text.replace("¡", "").replace("¿", "")
        print(f"{line_id} ({speaker}) ...", end=" ", flush=True)
        try:
            if line_dir.get("long_take"):  # pregones lentos: sin el filtro de frases cortas (que se queda con la toma más breve)
                pcm = synthesize(api_key, voice_id, api_text, model_id, settings, args.format)
            else:
                pcm = synthesize_short_safe(api_key, voice_id, api_text, model_id, settings, args.format)
            write_wav(target, pcm, PCM_RATES[args.format])
            manifest[line_id] = text_hash(text)
            save_manifest(args.out, manifest)  # tras cada línea: un corte a la mitad no pierde el registro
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
