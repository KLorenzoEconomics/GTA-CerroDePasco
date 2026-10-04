#!/usr/bin/env python3
"""Recorta un audio con ffmpeg (inicio, fin, fundido de entrada y de salida) y lo guarda como .ogg para el juego.

Uso:
    python Tools/trim_audio.py CANCION.mp3 --start 0:30 --end 1:20 --fade-in 1 --fade-out 3 -o assets/audio/intro.ogg
    python Tools/trim_audio.py CANCION.wav --start 12.5 --duration 45 --fade-out 4 -o assets/audio/music/terminal.ogg
    python Tools/trim_audio.py CANCION.mp3 --end 2:00 --dry-run            # solo muestra el comando de ffmpeg

Tiempos: segundos (12.5), mm:ss (1:05.5) o hh:mm:ss. Sin --end ni --duration se usa hasta el final del archivo
(para eso hace falta ffprobe, que viene con ffmpeg). Sin -o la salida es assets/audio/<nombre>.ogg.

Dónde busca ffmpeg: --ffmpeg RUTA, la variable FFMPEG, el PATH y, por último, Tools/ffmpeg(.exe) o
Tools/ffmpeg/bin/ffmpeg(.exe). Descarga: https://ffmpeg.org/download.html (en Windows basta descomprimirlo en
Tools/ffmpeg/). Solo usa la librería estándar. El juego lee el resultado igual que cualquier .ogg de assets/audio/.
"""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUT_DIR = ROOT / "assets" / "audio"
LOCAL_FFMPEG = [
    ROOT / "Tools" / "ffmpeg.exe",
    ROOT / "Tools" / "ffmpeg",
    ROOT / "Tools" / "ffmpeg" / "bin" / "ffmpeg.exe",
    ROOT / "Tools" / "ffmpeg" / "bin" / "ffmpeg",
]


class TrimError(Exception):
    """Error de uso (datos inválidos o falta ffmpeg); se muestra sin traza."""


def parse_time(text: str) -> float:
    """'12.5' | '1:05.5' | '01:02:03' -> segundos."""
    text = str(text).strip()
    if not text:
        raise TrimError("tiempo vacío")
    try:
        total = 0.0
        for part in text.split(":"):
            total = total * 60.0 + float(part)
        return total
    except ValueError:
        raise TrimError(f"tiempo inválido: '{text}' (usa segundos, mm:ss o hh:mm:ss)") from None


def resolve_tool(name: str, explicit: str | None = None) -> str:
    """Ruta de ffmpeg/ffprobe: --ffmpeg, variable de entorno, PATH o Tools/. Lanza TrimError si no está."""
    if explicit:
        candidate = Path(explicit)
        if candidate.is_dir():  # se permitió pasar la carpeta bin
            candidate = next((candidate / (name + ext) for ext in (".exe", "") if (candidate / (name + ext)).exists()), candidate)
        if not candidate.exists():
            raise TrimError(f"no existe {explicit}")
        return str(candidate)
    from_env = os.environ.get(name.upper())
    if from_env and Path(from_env).exists():
        return from_env
    found = shutil.which(name)
    if found:
        return found
    for path in LOCAL_FFMPEG:
        local = path.with_name(name + path.suffix)
        if local.is_file():  # Tools/ffmpeg puede ser una carpeta
            return str(local)
    raise TrimError(
        f"no encuentro {name}. Instálalo (https://ffmpeg.org/download.html), agrégalo al PATH o pasa --ffmpeg RUTA "
        f"(también sirve descomprimirlo en Tools/ffmpeg/)."
    )


def probe_duration(ffprobe: str, source: Path, run=subprocess.run) -> float:
    """Duración total del archivo en segundos, con ffprobe."""
    cmd = [ffprobe, "-v", "error", "-show_entries", "format=duration", "-of", "default=noprint_wrappers=1:nokey=1", str(source)]
    result = run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        raise TrimError(f"ffprobe no pudo leer {source}: {result.stderr.strip()[:200]}")
    try:
        return float(result.stdout.strip())
    except ValueError:
        raise TrimError(f"ffprobe no devolvió una duración para {source}") from None


def plan(start: float, end: float | None, duration: float | None, fade_in: float, fade_out: float, total: float | None) -> dict:
    """Valida los tiempos y calcula el tramo final. `total` = duración del archivo (si se conoce)."""
    if start < 0:
        raise TrimError("--start no puede ser negativo")
    if fade_in < 0 or fade_out < 0:
        raise TrimError("los fundidos no pueden ser negativos")
    if end is not None and duration is not None:
        raise TrimError("usa --end o --duration, no los dos")
    if duration is not None:
        end = start + duration
    if end is None:
        if total is None:
            raise TrimError("falta el final del tramo: pasa --end/--duration o instala ffprobe para usar todo el archivo")
        end = total
    if total is not None and start >= total:
        raise TrimError(f"--start ({start:.2f} s) está después del final del archivo ({total:.2f} s)")
    if total is not None and end > total:
        end = total  # pasarse del final no es un error: se corta donde acaba el archivo
    length = end - start
    if length <= 0:
        raise TrimError("el final debe ser mayor que el inicio")
    if fade_in + fade_out > length:
        raise TrimError(f"los fundidos ({fade_in + fade_out:.2f} s) no caben en el tramo ({length:.2f} s)")
    return {"start": start, "end": end, "length": length, "fade_in": fade_in, "fade_out": fade_out}


def build_command(ffmpeg: str, source: Path, out: Path, tramo: dict, quality: float = 5.0, gain_db: float = 0.0,
                  sample_rate: int | None = None, mono: bool = False) -> list[str]:
    """Comando de ffmpeg. -ss/-t van antes de -i (búsqueda rápida): los tiempos de los filtros cuentan desde el inicio del tramo."""
    filters = []
    if gain_db:
        filters.append(f"volume={gain_db:g}dB")
    if tramo["fade_in"] > 0:
        filters.append(f"afade=t=in:st=0:d={tramo['fade_in']:.3f}")
    if tramo["fade_out"] > 0:
        filters.append(f"afade=t=out:st={tramo['length'] - tramo['fade_out']:.3f}:d={tramo['fade_out']:.3f}")
    cmd = [ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
           "-ss", f"{tramo['start']:.3f}", "-t", f"{tramo['length']:.3f}", "-i", str(source), "-vn"]
    if filters:
        cmd += ["-af", ",".join(filters)]
    if sample_rate:
        cmd += ["-ar", str(sample_rate)]
    if mono:
        cmd += ["-ac", "1"]
    cmd += ["-c:a", "libvorbis", "-q:a", f"{quality:g}", str(out)]
    return cmd


def default_output(source: Path) -> Path:
    return DEFAULT_OUT_DIR / (source.stem + ".ogg")


def make_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="Recorta un audio con fundidos y lo guarda como .ogg (usa ffmpeg).")
    p.add_argument("input", help="archivo de audio de entrada (mp3, wav, ogg, flac, m4a...)")
    p.add_argument("-o", "--output", help="archivo .ogg de salida (por defecto assets/audio/<nombre>.ogg)")
    p.add_argument("--start", default="0", help="inicio del tramo (por defecto 0)")
    p.add_argument("--end", help="final del tramo (por defecto, el final del archivo)")
    p.add_argument("--duration", help="duración del tramo (alternativa a --end)")
    p.add_argument("--fade-in", default="0", help="segundos de fundido de entrada (por defecto 0)")
    p.add_argument("--fade-out", default="0", help="segundos de fundido de salida (por defecto 0)")
    p.add_argument("--quality", type=float, default=5.0, help="calidad Vorbis de -1 a 10 (por defecto 5, unos 160 kbps)")
    p.add_argument("--gain-db", type=float, default=0.0, help="subir o bajar el volumen en dB (por ejemplo -3)")
    p.add_argument("--sample-rate", type=int, help="remuestrear (por ejemplo 44100)")
    p.add_argument("--mono", action="store_true", help="convertir a mono")
    p.add_argument("--ffmpeg", help="ruta de ffmpeg (o de su carpeta bin)")
    p.add_argument("--dry-run", action="store_true", help="solo muestra el comando, no ejecuta nada")
    p.add_argument("--force", action="store_true", help="sobrescribir la salida si ya existe")
    return p


def main(argv: list[str] | None = None, run=subprocess.run) -> int:
    args = make_parser().parse_args(argv)
    try:
        source = Path(args.input)
        if not source.is_file():
            raise TrimError(f"no existe el archivo de entrada: {source}")
        out = Path(args.output) if args.output else default_output(source)
        if out.suffix.lower() != ".ogg":
            raise TrimError(f"la salida debe ser .ogg (recibí '{out.name}')")
        if not -1.0 <= args.quality <= 10.0:
            raise TrimError("--quality va de -1 a 10")
        if out.exists() and not args.force and not args.dry_run:
            raise TrimError(f"{out} ya existe (usa --force para sobrescribirlo)")

        start = parse_time(args.start)
        end = parse_time(args.end) if args.end else None
        duration = parse_time(args.duration) if args.duration else None
        fade_in = parse_time(args.fade_in)
        fade_out = parse_time(args.fade_out)

        ffmpeg = resolve_tool("ffmpeg", args.ffmpeg) if not args.dry_run else _try_tool("ffmpeg", args.ffmpeg)
        total = None
        if end is None and duration is None:  # hace falta la duración del archivo
            ffprobe = _sibling_probe(ffmpeg)
            if ffprobe is None:
                raise TrimError("sin --end/--duration necesito ffprobe (viene con ffmpeg) para saber dónde termina el archivo")
            total = probe_duration(ffprobe, source, run)
        tramo = plan(start, end, duration, fade_in, fade_out, total)
        cmd = build_command(ffmpeg, source, out, tramo, args.quality, args.gain_db, args.sample_rate, args.mono)
    except TrimError as error:
        print(f"error: {error}", file=sys.stderr)
        return 2

    print("tramo: %.2f s -> %.2f s (%.2f s), fundido de entrada %.2f s, de salida %.2f s"
          % (tramo["start"], tramo["end"], tramo["length"], tramo["fade_in"], tramo["fade_out"]))
    print("comando:", " ".join(f'"{c}"' if " " in c else c for c in cmd))
    if args.dry_run:
        return 0
    out.parent.mkdir(parents=True, exist_ok=True)
    result = run(cmd)
    if result.returncode != 0:
        print(f"error: ffmpeg terminó con código {result.returncode}", file=sys.stderr)
        return result.returncode or 1
    print(f"listo: {out}")
    return 0


def _try_tool(name: str, explicit: str | None) -> str:
    """Para --dry-run: si no hay ffmpeg se muestra el comando con el nombre pelado en vez de fallar."""
    try:
        return resolve_tool(name, explicit)
    except TrimError:
        return name


def _sibling_probe(ffmpeg: str) -> str | None:
    """ffprobe suele estar junto a ffmpeg; si no, se busca igual que ffmpeg."""
    folder = Path(ffmpeg).parent
    for name in ("ffprobe.exe", "ffprobe"):
        if (folder / name).is_file():
            return str(folder / name)
    try:
        return resolve_tool("ffprobe")
    except TrimError:
        return None


if __name__ == "__main__":
    sys.exit(main())
