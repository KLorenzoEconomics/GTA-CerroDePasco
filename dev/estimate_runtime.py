#!/usr/bin/env python3
"""Estima cuánto dura la partida, escena por escena, leyendo los mismos datos que usa el juego.

Para cada escena suma cuatro cosas:
  voz    líneas habladas. Si existe el .wav de la línea (Audio/VO/<id>.wav o Tools/out/VO/<id>.wav, o --vo-dir)
         se usa su duración REAL; si no, la misma estimación que DialogueManager: max(2.0, palabras x 0.38) s.
  cine   tarjetas de la intro, timbre de la llamada, pausas ("duration"), panel de apuestas, fundidos, créditos...
         (los tiempos de la intro salen de Content/Data/intro_timings.tres).
  juego  lo que el jugador tarda caminando, manejando o decidiendo (supuestos al inicio de este archivo).
  carga  fundidos a negro y pantallas de carga entre escenas (GameFlow.fade_seconds y loading_seconds).

Uso:
    python dev/estimate_runtime.py                  # tabla por escena y detalle de cada una
    python dev/estimate_runtime.py --verbose        # además, cada línea con su duración y su origen (wav / est.)
    python dev/estimate_runtime.py --vo-dir D:\\VO   # buscar también .wav en otra carpeta
    python dev/estimate_runtime.py --ending PAZFRIA # epílogo de otro final (VERDADERO, PAZFRIA, APAGADA, ORGULLO)

La ruta es la "dorada": END_VERDADERO. Solo usa la librería estándar.
"""
from __future__ import annotations

import argparse
import json
import math
import hashlib
import re
import struct
import sys
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# --- supuestos de juego (segundos): ajústalos aquí ---
WALK_TERMINAL = 20.0       # caminar del punto de partida a los cobradores y de ahí al taxi (~45 m a 3.4 m/s, más el tiempo de mirar)
WALK_PARAGSHA = 20.0       # exterior -> lobby -> ascensor
ELEVATOR = 2.2             # fundido a negro, subida y fundido de vuelta (paragsha_level.gd)
DECISION_AVG = 3.0         # lo que tarda un jugador en decidir (el máximo es el timeLimit del JSON)
LOADING_FADE_IN = 0.5      # fundidos de la pantalla de carga (GameFlow._show_loading)
LOADING_FADE_OUT = 0.4
PARALLEL_NODES_TAXI = ["TAXI_CHICHA", "TAXI_LOURDES", "TAXI_TRAFICO_1", "TAXI_QTE_OK"]  # suenan mientras se maneja

VO_DIRS = [ROOT / "Audio" / "VO", ROOT / "Tools" / "out" / "VO"]  # mismas rutas que DialogueManager.VO_DIRS
MANIFEST = "manifest.json"  # {LineId: sha1(texto)[:12]}; una voz de otro texto no se reproduce ni se cuenta
# Reloj de la misión (scripts/autoload/mission_clock.gd): empieza a las 9:20 p.m., límite 10:30 p.m.
CLOCK_START_MIN = 21 * 60 + 20
CLOCK_DEADLINE_MIN = 22 * 60 + 30
CLOCK_SCALE = 160.0 * 60.0 / 1320.0  # (22 min reales hasta las 12:00 a.m.)  # segundos de juego por segundo real (MissionClock.DEFAULT_TIME_SCALE)
IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}  # como AssetFolder.IMAGE_EXTS
GOLDEN_ENDING = "VERDADERO"
KINDS = ("voz", "cine", "juego", "carga")


# ---------------------------------------------------------------- lectura de datos

def wav_seconds(path: Path) -> float | None:
    """Duración de un .wav leyendo su cabecera RIFF (vale para PCM, float y otros formatos). None si no se puede."""
    try:
        data = path.read_bytes()
    except OSError:
        return None
    if len(data) < 12 or data[:4] != b"RIFF" or data[8:12] != b"WAVE":
        return None
    byte_rate = None
    pos = 12
    while pos + 8 <= len(data):
        chunk_id = data[pos:pos + 4]
        size = struct.unpack("<I", data[pos + 4:pos + 8])[0]
        body = pos + 8
        if chunk_id == b"fmt " and size >= 12:
            byte_rate = struct.unpack("<I", data[body + 8:body + 12])[0]
        elif chunk_id == b"data":
            if not byte_rate:
                return None
            available = len(data) - body
            if size == 0xFFFFFFFF or size > available:  # cabecera de un WAV cortado o en streaming
                size = available
            return size / byte_rate
        pos = body + size + (size & 1)
    return None


def estimate_words(text: str) -> float:
    """Igual que DialogueManager.compute_line_duration cuando no hay audio."""
    words = len([w for w in text.split(" ") if w])
    return max(2.0, words * 0.38)


def read_tres(path: Path) -> dict[str, float]:
    """Valores numéricos de la sección [resource] de un .tres."""
    values: dict[str, float] = {}
    if not path.exists():
        return values
    in_resource = False
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line == "[resource]":
            in_resource = True
        elif in_resource and " = " in line:
            key, value = line.split(" = ", 1)
            try:
                values[key.strip()] = float(value)
            except ValueError:
                pass
    return values


def route_length(path: Path) -> float | None:
    """Largo en planta (m) de la ruta del taxi: suma de los tramos de SEGMENTS en scripts/route_builder.gd."""
    if not path.exists():
        return None
    text = path.read_text(encoding="utf-8")
    total = 0.0
    found = False
    for m in re.finditer(r'\["straight",\s*([0-9.]+)\]', text):
        total += float(m.group(1))
        found = True
    for m in re.finditer(r'\["arc",\s*([0-9.]+),\s*(-?[0-9.]+)\]', text):
        total += float(m.group(1)) * math.radians(abs(float(m.group(2))))
        found = True
    return total if found else None


def read_gd_number(path: Path, name: str, default: float) -> float:
    """Valor de `var name := 1.5` / `@export var name := 1.5` / `const NAME := 1.5` en un .gd."""
    if not path.exists():
        return default
    match = re.search(rf"^(?:@export\s+)?(?:var|const)\s+{re.escape(name)}\s*:?=\s*(-?[0-9.]+)", path.read_text(encoding="utf-8"), re.M)
    return float(match.group(1)) if match else default


# ---------------------------------------------------------------- modelo

@dataclass
class Item:
    label: str
    seconds: float
    kind: str
    counted: bool = True   # False: ocurre en paralelo a otra cosa y no suma
    note: str = ""
    clock: bool = False    # True: el reloj de la misión corre mientras pasa (el jugador tiene control)


@dataclass
class SceneEstimate:
    key: str
    title: str
    scene_file: str
    items: list[Item] = field(default_factory=list)
    lines_total: int = 0
    lines_real: int = 0
    clock_default: bool = False  # los ítems que se agreguen corren (o no) con el reloj de la misión

    def add(self, label: str, seconds: float, kind: str, counted: bool = True, note: str = "", clock: bool | None = None) -> None:
        self.items.append(Item(label, seconds, kind, counted, note, self.clock_default if clock is None else clock))

    def clock_seconds(self) -> float:
        return sum(i.seconds for i in self.items if i.counted and i.clock)

    def by_kind(self, kind: str) -> float:
        return sum(i.seconds for i in self.items if i.counted and i.kind == kind)

    @property
    def total(self) -> float:
        return sum(self.by_kind(k) for k in KINDS)


class Project:
    """Datos del proyecto que intervienen en el cálculo (se pueden apuntar a otra carpeta para las pruebas)."""

    def __init__(self, root: Path = ROOT, vo_dirs: list[Path] | None = None):
        self.root = root
        self._manifests: dict = {}
        data = json.loads((root / "Content" / "Data" / "Dialogues.json").read_text(encoding="utf-8"))
        self.nodes: dict = data["nodes"]
        self.vo_dirs = list(vo_dirs) if vo_dirs is not None else [root / "Audio" / "VO", root / "Tools" / "out" / "VO"]
        self.timings = read_tres(root / "Content" / "Data" / "intro_timings.tres")
        flow = root / "scripts" / "autoload" / "game_flow.gd"
        self.loading_seconds = read_gd_number(flow, "loading_seconds", 3.0)
        self.fade_seconds = read_gd_number(flow, "fade_seconds", 0.8)
        taxi = root / "scripts" / "taxi_level.gd"
        self.intro_wait = read_gd_number(taxi, "intro_wait", 0.8)
        self.stop_margin = read_gd_number(taxi, "stop_margin", 7.0)
        route = root / "scripts" / "route_builder.gd"
        self.route_length = route_length(route) or 370.0
        self.normal_speed = read_gd_number(route, "NORMAL_SPEED", 20.0)
        self.max_drive_seconds = read_gd_number(route, "MAX_DRIVE_SECONDS", 20.0)
        self.stop_comfort = read_gd_number(root / "scripts" / "arcade_car.gd", "stop_comfort", 8.0)
        self.panel_appear = read_gd_number(root / "scripts" / "ui" / "stakes.gd", "BARS_FILL", 0.7)
        self.credit_images = self._count_images(root / "assets" / "ui" / "credits")

    @staticmethod
    def _count_images(folder: Path) -> int:
        if not folder.is_dir():
            return 0
        names = {f.name.removesuffix(".import") for f in folder.iterdir() if f.is_file()}
        return len([n for n in names if Path(n).suffix.lower() in IMAGE_EXTS])

    def t(self, key: str, default: float = 0.0) -> float:
        return float(self.timings.get(key, default))

    def find_wav(self, line_id: str, text: str | None = None) -> Path | None:
        """El .wav de una línea. Si su carpeta tiene manifest y la voz es de otro texto (cambió el guion), no cuenta:
        el juego tampoco la reproduce (DialogueManager.voice_matches_text)."""
        for folder in self.vo_dirs:
            candidate = folder / f"{line_id}.wav"
            if not candidate.is_file():
                continue
            if text is not None and not self._voice_matches(folder, line_id, text):
                continue
            return candidate
        return None

    def _voice_matches(self, folder: Path, line_id: str, text: str) -> bool:
        manifest = self._manifests.get(folder)
        if manifest is None:
            path = folder / MANIFEST
            manifest = json.loads(path.read_text(encoding="utf-8")) if path.is_file() else {}
            self._manifests[folder] = manifest
        recorded = manifest.get(line_id)
        return recorded is None or recorded == hashlib.sha1(text.encode("utf-8")).hexdigest()[:12]

    def line_seconds(self, line: dict) -> tuple[float, str]:
        """(segundos, origen) de una línea: 'wav' con el audio real o 'est.' con la estimación por palabras."""
        wav = self.find_wav(str(line.get("id", "")), str(line.get("text", "")))
        if wav is not None:
            real = wav_seconds(wav)
            if real is not None and real > 0.0:
                return real, "wav"
        return estimate_words(str(line.get("text", ""))), "est."


class Estimator:
    def __init__(self, project: Project, ending: str = GOLDEN_ENDING, verbose: bool = False):
        self.p = project
        self.ending = ending
        self.verbose = verbose
        self.scene: SceneEstimate | None = None
        self.detail: list[str] = []

    # ---- piezas
    def lines(self, node_id: str, counted: bool = True, note: str = "") -> float:
        """Voz de un nodo (y su cobertura de .wav)."""
        node = self.p.nodes[node_id]
        total = 0.0
        real = 0
        count = 0
        for line in node.get("lines", []):
            seconds, source = self.p.line_seconds(line)
            total += seconds
            count += 1
            real += source == "wav"
            self.detail.append(f"      {line.get('id', '?'):<28} {seconds:5.2f} s  {source}")
        if self.scene is not None:  # la cobertura cuenta todo lo que se oye, también lo que suena en paralelo
            self.scene.lines_total += count
            self.scene.lines_real += real
        if count and self.scene is not None:
            tag = f"{count} línea{'s' if count != 1 else ''}, {real} con .wav"
            self.scene.add(f"{node_id} ({tag})", total, "voz", counted, note)
        return total

    def node(self, node_id: str, counted: bool = True, note: str = "") -> float:
        """Un nodo completo: timbre de la llamada, voz y pausa final. Devuelve los segundos."""
        spec = self.p.nodes[node_id]
        total = 0.0
        ring = float(spec.get("call", {}).get("ring", 0.0))
        if ring:
            self.scene.add(f"{node_id}: timbre de la llamada", ring, "cine", counted)
            total += ring
        total += self.lines(node_id, counted, note)
        hold = float(spec.get("duration", 0.0))
        if hold:
            self.scene.add(f"{node_id}: pausa final", hold, "cine", counted)
            total += hold
        return total

    def decision(self, node_id: str) -> None:
        """Nodo de decisión: voz, panel 'LO QUE ESTÁ EN JUEGO' y lo que el jugador tarda en elegir.
        El panel termina de aparecer y recién entonces corre la pausa de lectura y, después, el tiempo de la decisión.
        El panel se queda al menos `minSeconds`, pero eso corre en paralelo a lo que sigue: no alarga la partida."""
        spec = self.p.nodes[node_id]
        self.node(node_id)
        linger = float(spec.get("lingerSeconds", 0.0))
        if linger:
            self.scene.add(f"{node_id}: la cámara se toma su tiempo en el vidrio", linger, "cine")
        stakes = spec.get("stakes", {})
        if stakes:
            self.scene.add(f"{node_id}: panel de apuestas aparece y se lee", self.p.panel_appear + float(stakes.get("seconds", 0.0)), "cine")
        limit = float(spec.get("timeLimit", 0.0))
        self.scene.add(f"{node_id}: decidir (tope {limit:.0f} s)", min(DECISION_AVG, limit) if limit else DECISION_AVG, "juego")

    def transition(self, with_loading: bool, fade_in: float | None = None) -> float:
        """Fundido a negro, pantalla de carga (si la hay) y fundido de vuelta. Devuelve los segundos."""
        fade_in = self.p.fade_seconds if fade_in is None else fade_in
        seconds = self.p.fade_seconds + fade_in
        label = "fundido a negro"
        if with_loading:
            seconds += LOADING_FADE_IN + self.p.loading_seconds + LOADING_FADE_OUT
            label = "pantalla de carga con fundidos"
        self.scene.add(label, seconds, "carga")
        return seconds

    # ---- escenas
    def intro(self) -> SceneEstimate:
        self.scene = SceneEstimate("intro", "Intro (auto negro bajo la lluvia)", "Intro.tscn")
        s = self.scene
        t = self.p.t
        s.add("negro inicial", t("black_hold", 0.3), "cine")
        cards = self.p.nodes["INTRO_00"].get("cards", [])
        card_total = 0.0
        for card in cards:
            hold = t("long_card_hold", 2.8) if card.get("style") == "body" else t("card_hold", 0.7)
            card_total += t("card_fade_in", 0.35) + hold + t("card_fade_out", 0.35) + t("card_gap", 0.1)
        s.add(f"tarjetas de texto ({len(cards)})", card_total, "cine")
        s.add("negro tras las tarjetas", t("after_cards_black", 0.2), "cine")
        # la radio entra a mitad del fundido al interior del auto: solo cuenta lo que pasa antes de que hable
        s.add("fundido al interior del auto (la radio entra a mitad)", max(t("interior_settle", 0.5), 0.0), "cine")
        self.node("INTRO_01")
        self.node("INTRO_LLAMADA_LUCIA")
        s.add("el auto frena y llega", t("arrival_brake", 1.6) + t("arrival_hold", 0.2) + t("arrival_fade_out", 0.6), "cine")
        return s

    def terminal(self) -> SceneEstimate:
        self.scene = SceneEstimate("terminal", "Terminal (andén y jaladores)", "Terminal.tscn")
        s = self.scene
        t = self.p.t
        self.transition(False, t("terminal_fade_in", 0.7))
        s.add("llega el auto negro, Nash baja, el auto se va y aparece el título",
              t("car_arrive_seconds", 2.8) + t("door_pause", 0.35) + t("door_open_seconds", 0.4) + t("nash_exit_seconds", 2.2)
              + t("title_delay", 0.2) + t("title_fade_in", 0.8) + t("title_hold", 1.7) + t("title_fade_out", 0.8), "cine")
        s.clock_default = True  # desde aquí el jugador tiene control y corre el reloj de la misión
        s.add("caminar del andén a los jaladores y al taxi", WALK_TERMINAL, "juego")
        self.node("TERM_JALADORES")
        self.node("TERM_TAXI")
        return s

    def taxi(self) -> SceneEstimate:
        """El jugador maneja la ruta entera, sin cinemáticas: a velocidad normal dura como máximo 20 s y, al llegar a la
        garita, el taxi frena solo (con desaceleración cómoda) hasta la línea de parada."""
        self.scene = SceneEstimate("taxi", "Taxi (Wilmer al volante, de la salida a la garita)", "Taxi.tscn")
        s = self.scene
        p = self.p
        self.transition(True)
        s.clock_default = True
        s.add("espera inicial", p.intro_wait, "cine")
        self.node("TAXI_AGARRESE")
        for node_id in PARALLEL_NODES_TAXI:
            self.lines(node_id, counted=False, note="suena mientras se maneja")
        v = p.normal_speed
        brake_distance = v * v / (2.0 * p.stop_comfort)
        brake_time = v / p.stop_comfort
        free_distance = max(p.route_length - p.stop_margin - brake_distance, 0.0)
        s.add(f"manejar la ruta ({p.route_length:.0f} m a {v:.0f} m/s)", free_distance / v, "juego")
        s.add("el taxi frena solo en la garita", brake_time, "juego")
        self.node("TAXI_LLEGADA")
        return s

    def paragsha(self) -> SceneEstimate:
        self.scene = SceneEstimate("paragsha", "Paragsha (exterior, lobby y ascensor)", "Paragsha.tscn")
        s = self.scene
        self.transition(True)
        s.clock_default = True
        self.node("PAR_MINEROS")
        s.clock_default = False  # Lourdes se junta con el jugador: ahí se mira el reloj (a tiempo o tarde) y se sienta a negociar
        self.node("PAR_LOURDES")
        s.add("caminar de los mineros al lobby y al ascensor", WALK_PARAGSHA, "juego")
        s.add("el ascensor sube", ELEVATOR, "cine")
        return s

    def sala(self) -> SceneEstimate:
        self.scene = SceneEstimate("sala", "Sala de negociación (hasta la decisión final)", "Paragsha.tscn")
        for node_id in ("SALA_01", "SALA_LUCIA", "SALA_VISION", "SALA_VISION_B"):
            self.node(node_id)
        self.decision("SALA_D1")
        self.node("SALA_PROPUESTA")
        self.decision("SALA_D2")
        if GOLDEN_ENDING == "VERDADERO":
            # firma, Nash camina al ascensor y Lucía lo alcanza, última conversación, ascensor, lobby, plaza, tajo, portada y cartel
            self.node("END_VERDADERO")
            self.scene.add("Nash camina al ascensor y Lucía lo alcanza", 1.5, "cine")
            self.node("END_VERDADERO_ADIOS")
            self.scene.add("ascensor, lobby y salida bajo la lluvia (el tajo se enciende)", 17.0, "cine")  # Nash a 3.4-4.2 m/s
        else:
            self.node("END_" + GOLDEN_ENDING)
        return self.scene

    def epilogue(self) -> SceneEstimate:
        self.scene = SceneEstimate("epilogo", f"Amanecer en Pasco (final {self.ending})", "Dawn.tscn")
        if self.ending == "VERDADERO":
            # el final verdadero no tiene amanecer ni '¿VALIÓ LA PENA?': termina en la escena de la empresa y pasa a los créditos
            self.scene.title = "Amanecer en Pasco (final VERDADERO: sin amanecer, solo portada y cartel final)"
            self.node("END_VERDADERO_PORTADA")
            self.node("END_VERDADERO_FIN")
            return self.scene
        self.transition(True)
        self.node("PASCO_" + self.ending)
        self.node("VALIO_LA_PENA")
        return self.scene

    def credits(self) -> SceneEstimate:
        self.scene = SceneEstimate("creditos", "Créditos", "Dawn.tscn")
        spec = self.p.nodes["CREDITS"].get("credits", {})
        per_image = float(spec.get("secondsPerImage", 4.0))
        fade = float(spec.get("fade", 1.0))
        images = self.p.credit_images
        if images:
            self.scene.add(f"{images} imágenes de assets/ui/credits", images * (per_image + 2.0 * fade), "cine")
        self.scene.add("tarjeta final con los créditos", float(spec.get("endCard", 6.0)) + 2.0 * fade, "cine",
                       note="" if images else "sin imágenes en assets/ui/credits")
        return self.scene

    def run(self) -> list[SceneEstimate]:
        scenes = []
        for build in (self.intro, self.terminal, self.taxi, self.paragsha, self.sala, self.epilogue, self.credits):
            self.detail.append(f"  -- {build.__name__}")
            scenes.append(build())
        return scenes


# ---------------------------------------------------------------- salida

def format_clock(total_minutes: float) -> str:
    """Hora de juego como la muestra el HUD ("10:05 p.m.")."""
    whole = int(total_minutes) % (24 * 60)
    hour24, minute = divmod(whole, 60)
    return f"{hour24 % 12 or 12}:{minute:02d} {'p.m.' if hour24 >= 12 else 'a.m.'}"


def mmss(seconds: float) -> str:
    return f"{int(seconds) // 60}:{int(seconds) % 60:02d}"


def render(scenes: list[SceneEstimate], project: Project, ending: str, verbose_detail: list[str] | None = None) -> str:
    out: list[str] = []
    head = f"{'ESCENA':<46}{'voz':>7}{'cine':>7}{'juego':>7}{'carga':>7}{'total':>8}{'acum.':>8}   voces .wav"
    out.append(head)
    out.append("-" * len(head))
    acc = 0.0
    golden = 0.0
    lines_total = lines_real = 0
    for i, s in enumerate(scenes, 1):
        acc += s.total
        if s.key not in ("epilogo", "creditos"):
            golden = acc
        lines_total += s.lines_total
        lines_real += s.lines_real
        cover = f"{s.lines_real}/{s.lines_total}" if s.lines_total else "-"
        out.append(f"{i} {s.title:<44}{s.by_kind('voz'):7.1f}{s.by_kind('cine'):7.1f}{s.by_kind('juego'):7.1f}"
                   f"{s.by_kind('carga'):7.1f}{s.total:8.1f}{mmss(acc):>8}   {cover}")
        if s.key == "sala":
            out.append(f"{'':2}{'= HASTA LA DECISIÓN FINAL':<44}{'':28}{golden:8.1f}{mmss(golden):>8}")
    out.append("-" * len(head))
    out.append(f"Partida completa (con epílogo y créditos): {mmss(acc)}   |   hasta la decisión final: {mmss(golden)} "
               f"(referencia del diseño original: 3:00)")
    if lines_total:
        if lines_real == lines_total:
            out.append(f"Voces: las {lines_total} líneas usan la duración real de su .wav.")
        else:
            out.append(f"Voces: {lines_real} de {lines_total} líneas con .wav real; el resto estimado (palabras x 0.38 s, mínimo 2 s).")
    clock_seconds = sum(sc.clock_seconds() for sc in scenes)
    arrival = CLOCK_START_MIN + clock_seconds * CLOCK_SCALE / 60.0
    out.append(f"Reloj de la misión: el jugador llega con Lourdes a las {format_clock(arrival)} (empieza 9:20 p.m., límite "
               f"10:30 p.m.; {CLOCK_SCALE:.0f} s de juego por segundo real, {clock_seconds:.0f} s con el reloj corriendo).")
    out.append("Cada .wav va en Audio/VO/<id>.wav o Tools/out/VO/<id>.wav (lo que deja Tools/generate_voices.py).")
    out.append("")
    for i, s in enumerate(scenes, 1):
        out.append(f"{i} {s.title}  [{s.scene_file}]  {s.total:.1f} s")
        for item in s.items:
            mark = "  " if item.counted else "~ "
            note = f"  ({item.note})" if item.note else ""
            out.append(f"   {mark}{item.label:<66}{item.seconds:7.1f} s  {item.kind}{note}")
        out.append("")
    out.append("Supuestos de juego (editables al inicio de dev/estimate_runtime.py): "
               f"caminar terminal {WALK_TERMINAL:.0f} s, Paragsha {WALK_PARAGSHA:.0f} s, decidir {DECISION_AVG:.0f} s, "
               f"ruta del taxi {project.route_length:.0f} m a {project.normal_speed:.0f} m/s, carga {project.loading_seconds:.1f} s.")
    out.append("Las líneas marcadas con ~ suenan en paralelo a otra cosa y no suman. El menú principal no cuenta.")
    if verbose_detail:
        out.append("")
        out.append("Detalle de líneas (id, segundos, origen):")
        out.extend(verbose_detail)
    return "\n".join(out)


def estimate(root: Path = ROOT, vo_dirs: list[Path] | None = None, ending: str = GOLDEN_ENDING,
             verbose: bool = False) -> tuple[list[SceneEstimate], Project, Estimator]:
    project = Project(root, vo_dirs)
    estimator = Estimator(project, ending, verbose)
    return estimator.run(), project, estimator


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Duración estimada de la partida, escena por escena.")
    parser.add_argument("--verbose", action="store_true", help="lista cada línea con su duración y su origen")
    parser.add_argument("--vo-dir", action="append", default=[], help="carpeta extra con .wav de voces (se puede repetir)")
    parser.add_argument("--ending", default=GOLDEN_ENDING, choices=["VERDADERO", "PAZFRIA", "APAGADA", "ORGULLO"],
                        help="epílogo que se cuenta (la decisión final sigue siendo la dorada)")
    args = parser.parse_args(argv)
    vo_dirs = [Path(d) for d in args.vo_dir] + [ROOT / "Audio" / "VO", ROOT / "Tools" / "out" / "VO"]
    scenes, project, estimator = estimate(ROOT, vo_dirs, args.ending, args.verbose)
    text = render(scenes, project, args.ending, estimator.detail if args.verbose else None)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="replace")  # una consola sin esos caracteres no debe tumbar el informe
    print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
