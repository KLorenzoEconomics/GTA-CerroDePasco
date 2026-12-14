#!/usr/bin/env python3
"""Genera web/assets/ (imagenes y fuentes optimizadas de la web de descarga) con el material propio del juego.

    python Tools/make_web_assets.py

Usa Pillow, fontTools y ffmpeg. Lee el arte de assets/ y reference/, las composiciones y tomas sin HUD de
build/trailer/ (las capturas salen del fotograma pedido de cada toma, no se usa el video) y el mapa de docs/mapa/.
Escribe WebP, WOFF y SVG para que la web pese poco; se puede correr de nuevo cuando cambie el arte.
"""
import base64
import re
import subprocess
import sys
import tempfile
from pathlib import Path

from fontTools.ttLib import TTFont
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Tools"))
from make_signs import make_sign  # noqa: E402

OUT = ROOT / "web" / "assets"
COVER = ROOT / "reference" / "ui" / "Portada Grand Theory Auto" / "assets"
ART = ROOT / "reference" / "ui" / "trailer_art"
CAST = ROOT / "build" / "trailer" / "art"
CLIPS = ROOT / "build" / "trailer" / "clips"
NEWS = ROOT / "assets" / "newspapers"
SIGNS = ROOT / "assets" / "signs"
FONTS = ROOT / "assets" / "fonts"

## (origen, nombre de salida, ancho maximo, calidad)
IMAGES = [
    (COVER / "fondo-ciudad.png", "hero", 1678, 82),
    (COVER / "fondo-crater.jpg", "trailer-poster", 1376, 80),
    (CAST / "cast_nash.jpg", "cast-nash", 1600, 78),
    (CAST / "cast_lucia.jpg", "cast-lucia", 1600, 78),
    (CAST / "cast_wilmer.jpg", "cast-wilmer", 1600, 78),
    (CAST / "cast_valdivia.jpg", "cast-valdivia", 1600, 78),
    (CAST / "cast_lourdes.jpg", "cast-lourdes", 1600, 78),
    (CAST / "cast_maruja.jpg", "cast-maruja", 1600, 78),
    (ART / "nash_cara.webp", "nash", 652, 82),
    (ART / "lucia_chaleco.webp", "lucia-retrato", 900, 80),
    (ART / "lucia_casco.jpg", "lucia", 1280, 80),
    (ART / "valdivia.webp", "valdivia", 800, 80),
    (ART / "lourdes_torre.webp", "lourdes", 800, 80),
    (ART / "lourdes_aeropuerto.webp", "lourdes-lobby", 900, 80),
    (NEWS / "FRONT_END_VERDADERO.png", "final-verdadero", 620, 80),
    (NEWS / "FRONT_END_PAZFRIA.png", "final-pazfria", 620, 80),
    (NEWS / "FRONT_END_APAGADA.png", "final-apagada", 620, 80),
    (NEWS / "FRONT_END_ORGULLO.png", "final-orgullo", 620, 80),
    (ROOT / "assets" / "terminal" / "concrete_slab.png", "concreto", 900, 62),
]
## Los logos conservan su transparencia.
LOGOS = [
    (ROOT / "assets" / "ui" / "icon.png", "logo", 512),
    (ROOT / "assets" / "ui" / "title_logo.png", "logo-horizontal", 660),
    (COVER / "logo-undac-v4.png", "logo-undac", 220),
    (COVER / "logo-economia.png", "logo-economia", 320),
    (COVER / "logo-lateralus.png", "logo-lateralus", 240),
    (SIGNS / "SIGN_PARAMOS_WET.png", "cartel-paramos", 512),
    (SIGNS / "SIGN_PULMONES_WET.png", "cartel-pulmones", 512),
]
## Capturas del juego: toma de build/trailer/clips -> (nombre, fraccion de la toma)
STILLS = {
    "005": ("mundo-avenida", 0.55),
    "006": ("mundo-carteles", 0.55),
    "007": ("mundo-crater", 0.55),
    "013": ("mundo-taxi-frente", 0.55),
    "014": ("mundo-taxi-calle", 0.55),
    "015": ("mundo-mercado", 0.55),
    "016": ("mundo-bus", 0.55),
    "017": ("mundo-tajo", 0.55),
    "021": ("mundo-anticuchera", 0.55),
    "022": ("mundo-wagon", 0.55),
    "023": ("mundo-luna", 0.55),
    "035": ("carrera-taxi", 0.55),
    "039": ("carrera-bus", 0.55),
    "040": ("carrera-choque", 0.55),
    "042": ("sala-general", 0.55),
    "043": ("sala-nash", 0.55),
    "044": ("sala-decision", 0.55),
    "046": ("mineros-cerca", 0.55),
    "048": ("nash-mineros", 0.55),
    "049": ("mineros-orgullo", 0.55),
}
## Carteles propios de la web, con el mismo generador de los carteles de la protesta.
WEB_SIGNS = [("WEB_BAJA", "BAJA EL JUEGO O PARAMOS", 0)]
WEB_FONTS = {
    "Barlow-Regular.ttf": "barlow-400",
    "Barlow-Italic.ttf": "barlow-400i",
    "Barlow-SemiBold.ttf": "barlow-600",
    "BarlowCondensed-SemiBold.ttf": "barlow-condensed-600",
    "BarlowCondensed-Bold.ttf": "barlow-condensed-700",
}
TRAILER = ROOT / "build" / "trailer" / "GrandTheoryAuto_CerroDePasco_Trailer.mp4"
## Rotulos viejos del mapa -> vigentes (el mapa es anterior a la iteracion 38).
MAP_RENAMES = {"Terminal Altiplano": "Terminal Terrestre", "TERMINAL ALTIPLANO": "TERMINAL TERRESTRE"}


def fit(image: Image.Image, width: int) -> Image.Image:
    if image.width <= width:
        return image
    return image.resize((width, round(image.height * width / image.width)), Image.LANCZOS)


def trim(image: Image.Image) -> Image.Image:
    box = image.getchannel("A").getbbox()
    return image.crop(box) if box else image


def clip_seconds(path: Path) -> float:
    run = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
        capture_output=True, text=True, check=True)
    return float(run.stdout.strip())


def make_stills() -> None:
    with tempfile.TemporaryDirectory() as folder:
        for clip, (name, fraction) in STILLS.items():
            source = CLIPS / f"{clip}.mp4"
            frame = Path(folder) / f"{clip}.png"
            subprocess.run(
                ["ffmpeg", "-v", "error", "-y", "-ss", str(clip_seconds(source) * fraction), "-i", str(source),
                 "-frames:v", "1", str(frame)], check=True)
            fit(Image.open(frame).convert("RGB"), 1280).save(OUT / f"{name}.webp", quality=76, method=6)


def make_masthead() -> None:
    """Cabecera del Diario de Pasco recortada de una portada: tinta negra sobre transparente."""
    cover = Image.open(NEWS / "FRONT_END_PAZFRIA.png").convert("L")
    head = cover.crop((176, 74, 904, 164))
    head = head.resize((head.width * 2, head.height * 2), Image.LANCZOS)
    ink = ImageOps.invert(head).point(lambda v: 0 if v < 135 else min(255, (v - 135) * 4))
    out = Image.new("RGBA", head.size, (18, 18, 20, 0))
    out.putalpha(ink)
    trim(out).save(OUT / "diario.webp", quality=90, method=6)


def make_trailer() -> None:
    """Version para web del trailer (el original pesa 145 MB): solo se codifica si falta, porque tarda minutos."""
    target = OUT / "trailer.mp4"
    if target.exists():
        return
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-i", str(TRAILER), "-c:v", "libx264", "-preset", "slow", "-crf", "26",
         "-maxrate", "3500k", "-bufsize", "7000k", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "128k",
         "-movflags", "+faststart", str(target)], check=True)


def make_map() -> None:
    svg = (ROOT / "docs" / "mapa" / "mapa_cerro_de_pasco.svg").read_text(encoding="utf-8")
    for old, new in MAP_RENAMES.items():
        svg = svg.replace(old, new)
    svg = re.sub(r"<text[^>]*>\s*[ABC] · [^<]*</text>", "", svg)  # notas de produccion de los tramos
    svg = svg.replace('viewBox="0 0 1400 900" width="1400" height="900"', 'viewBox="0 40 1100 860"')
    font = base64.b64encode((OUT / "barlow-condensed-600.woff").read_bytes()).decode("ascii")
    face = f'<style>@font-face{{font-family:"Barlow Condensed";src:url(data:font/woff;base64,{font}) format("woff")}}</style>'
    svg = svg.replace("<defs>", face + "<defs>", 1)
    (OUT / "mapa.svg").write_text(svg, encoding="utf-8", newline="\n")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.iterdir():
        if old.name != "trailer.mp4":
            old.unlink()

    for source, name in WEB_FONTS.items():
        font = TTFont(FONTS / source)
        font.flavor = "woff"
        font.save(OUT / f"{name}.woff")

    for source, name, width, quality in IMAGES:
        fit(Image.open(source).convert("RGB"), width).save(OUT / f"{name}.webp", quality=quality, method=6)
    for source, name, width in LOGOS:
        fit(trim(Image.open(source).convert("RGBA")), width).save(OUT / f"{name}.webp", quality=88, method=6)
    for sign_id, text, index in WEB_SIGNS:
        dry, _wet = make_sign(sign_id, text, index)
        dry.save(OUT / f"cartel-{sign_id.split('_')[1].lower()}.webp", quality=90, method=6)

    make_stills()
    make_masthead()
    make_map()
    make_trailer()

    social = Image.open(ROOT / "build" / "trailer" / "GrandTheoryAuto_CerroDePasco_Miniatura.png").convert("RGB")
    ImageOps.fit(social, (1200, 630), Image.LANCZOS).save(OUT / "og.jpg", quality=82)
    icon = trim(Image.open(ROOT / "assets" / "ui" / "icon.png").convert("RGBA"))
    ImageOps.contain(icon, (64, 64), Image.LANCZOS).save(OUT / "favicon.png")

    total = sum(path.stat().st_size for path in OUT.iterdir())
    print(f"{len(list(OUT.iterdir()))} archivos en {OUT} ({total / 1048576:.1f} MB)")


if __name__ == "__main__":
    main()
