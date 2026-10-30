#!/usr/bin/env python3
"""Genera el tema épico de la intro con la API de música de ElevenLabs (instrumental) y lo deja en assets/audio/intro.ogg.

`intro_level.gd` busca primero `assets/audio/intro.ogg` y, si no está, `assets/audio/efectos/INICIO.mp3` (el tema anterior, que no se
toca: borrar intro.ogg lo devuelve). El tema nace de la oscuridad (la intro lo abre con un filtro paso-bajo), crece con el viaje del bus
y llega a su clímax cuando aparece el terminal. El prompt no puede nombrar compositores ni obras (la API lo rechaza como
material con derechos). Necesita ffmpeg y ELEVENLABS_API_KEY.

    python Tools/generate_intro_music.py                      # guitarras, charango, quena y zampoña (por defecto; ~6000 créditos)
    python Tools/generate_intro_music.py --style andino       # andino cinematográfico (con cuerdas orquestales)
    python Tools/generate_intro_music.py --style orquestal    # la versión orquestal
    python Tools/generate_intro_music.py --seconds 90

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
OUT = ROOT / "assets" / "audio" / "intro.ogg"
MUSIC_API = "https://api.elevenlabs.io/v1/music?output_format=mp3_44100_192"
PROMPTS = {
    # Folclore andino clásico de los grandes conjuntos bolivianos y peruanos: guitarras acústicas, charango, quena y zampoña (sierra peruana).
    "andino_guitarra": (
        "Instrumental Andean folk piece in the classic style of the great Bolivian and Peruvian Andean ensembles of the 1980s and 90s. "
        "Warm acoustic nylon-string guitars strumming and fingerpicking a melancholic yet hopeful minor-key progression, a bright "
        "charango with fast tremolo and rhythmic strumming, a soaring quena flute carrying a beautiful heartfelt melody answered by "
        "zampoña panpipes, and a deep bombo legüero drum with a gentle huayno rhythm. Nostalgic and emotional, it evokes the highlands "
        "of the Peruvian sierra at night under the rain, the mountains and the long road. It starts intimate with solo acoustic guitar "
        "and quena, builds gradually as the full ensemble joins to a powerful, moving climax, and ends softly with guitar and quena. "
        "Authentic, organic live-band feel with warm, polished production, no vocals."
    ),
    # La radio del bus: música andina que empieza pequeña y lejana y se va llenando hasta un clímax emotivo y majestuoso.
    "andino": (
        "Cinematic Andean instrumental for the opening of a dark, gritty drama set on a rainy night in the high Andes of Peru, as if "
        "heard from an old bus radio that slowly grows into a full, rich score. It begins with a lonely, haunting quena flute with long "
        "reverb over soft wind and a deep, slow bombo heartbeat, then a gentle charango arpeggio and warm zampoña panpipe chords enter "
        "under a melancholic huayno melody in a minor key. Warm cellos and violins swell underneath and the arrangement builds in clear "
        "waves to an emotional, powerful and majestic climax with the full ensemble: driving charango strumming, quena and panpipes "
        "leading the theme, thundering bombo legüero drums and sweeping strings, vast like the mountains. It resolves with a tender "
        "quena solo fading into the rain. Authentic Andean folk instruments, polished modern cinematic production, deep and warm, "
        "no vocals."
    ),
    "orquestal": (
        "Epic cinematic orchestral score for the opening of a dark gritty crime drama set in the high Andes of Peru. Starts from near "
        "silence with a deep sub-bass drone, wind and a lonely, haunting Andean quena flute with long reverb, then slowly builds: low "
        "cellos and double basses with a driving ostinato, pounding cinematic war drums and taiko, a charango tremolo hinting at the "
        "mountains, rising layered strings and a soaring French horn and brass melody, wordless powerful choir, huge braams and booming "
        "hits. Builds in clear waves of tension to a massive, triumphant and ominous climax with full orchestra, thundering percussion "
        "and a heroic brass theme, then a final big hit with a long cinematic tail. Wide, powerful, polished modern trailer mix, deep "
        "bass, no vocals with words."
    ),
}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--style", choices=sorted(PROMPTS), default="andino_guitarra")
    parser.add_argument("--seconds", type=int, default=120)
    parser.add_argument("--force", action="store_true", help="vuelve a pedir el tema aunque ya esté descargado")
    args = parser.parse_args()
    key = os.environ.get("ELEVENLABS_API_KEY", "")
    if not key:
        sys.exit("Falta la variable de entorno ELEVENLABS_API_KEY.")
    RAW = ROOT / "Tools" / "out" / f"intro_music_{args.style}.mp3"  # cada estilo queda guardado: cambiar de uno a otro no gasta créditos
    RAW.parent.mkdir(parents=True, exist_ok=True)
    if args.force or not RAW.exists():
        print(f"Pidiendo {args.seconds} s de música (~{args.seconds * 50} créditos)...")
        mp3 = post(MUSIC_API, {"prompt": PROMPTS[args.style], "music_length_ms": args.seconds * 1000, "model_id": "music_v1",
                               "force_instrumental": True}, key)
        RAW.write_bytes(mp3)
    # normaliza a un volumen parejo (el volumen en juego lo da intro_timings.tres) y deja fundidos de entrada y de salida
    fade_out = 4
    probe = subprocess.run([str(Path(find_ffmpeg()).with_name("ffprobe")), "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(RAW)],
                           capture_output=True, text=True, check=True)
    seconds = float(probe.stdout)  # la API no siempre entrega los segundos pedidos
    chain = f"loudnorm=I=-14:TP=-1.0:LRA=11,afade=t=in:d=0.5,afade=t=out:st={seconds - fade_out:.2f}:d={fade_out}"
    subprocess.run([find_ffmpeg(), "-y", "-loglevel", "error", "-i", str(RAW), "-af", chain, "-c:a", "libvorbis", "-q:a", "6", str(OUT)], check=True)
    print("listo:", OUT)


if __name__ == "__main__":
    main()
