"""Montaje del tráiler: corta los planos grabados por dev/trailer.gd, les pone desenfoque de movimiento y color, y mezcla voces, música y efectos.

    python Tools/trailer_edit.py                # todo: planos, video, audio y máster
    python Tools/trailer_edit.py --audio        # solo vuelve a mezclar y a unir (no recodifica los planos)
    python Tools/trailer_edit.py --draft        # 960x540 con build/trailer/preview, para revisar el corte
    python Tools/trailer_edit.py --stills       # rehace solo imágenes, tarjetas y negros; los planos ya cortados se quedan

Música: la chicha va a 120 pulsos por minuto (0.5 s) y el grupo entra a los 8.022 s de radio.ogg. Desde DROP cada corte cae en un pulso.
Salida: build/trailer/GrandTheoryAuto_CerroDePasco_Trailer.mp4 (1080p30, H.264 + AAC, -14 LUFS).
"""
import argparse
import json
import subprocess
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "build" / "trailer"
ART = BUILD / "art"
CLIPS = BUILD / "clips"
VO = ROOT / "Tools" / "out" / "VO"
SFX = ROOT / "assets" / "audio" / "sfx"
EFX = ROOT / "assets" / "audio" / "efectos"
MUSIC = ROOT / "assets" / "audio" / "music"
FINAL = BUILD / "GrandTheoryAuto_CerroDePasco_Trailer.mp4"
SR = 48000
FPS = 30
BEAT = 0.5
SONG_DROP = 8.022
CRASH_AT = 0.81  # segundo del plano del choque en el que el taxi pega contra el bus

# Los planos grabados salen en rango completo: todo lo demás va igual, porque mezclados en la unión lo que sigue sale con el negro lavado
FULL_RANGE = "scale=out_range=full,format=yuvj420p"
LOOK = ("curves=master='0/0.012 0.12/0.17 0.45/0.53 0.8/0.84 1/1',eq=saturation=1.26:contrast=1.04,"
        "colorbalance=rs=-0.02:bs=0.035:rh=0.02:bh=-0.02,vignette=PI/6.5,unsharp=5:5:0.45:5:5:0")

# Cada entrada: (duración en s, tipo, datos...). "p" = plano (set, nombre, desde qué segundo del plano, velocidad).
# La suma del acto 1 fija el segundo del golpe (DROP): desde ahí todas las duraciones son múltiplos de 0.5 s.
ACT1 = [
    (1.0, "black"),
    (2.5, "image", "lateralus.png", 0.5),
    (0.5, "black"),
    (2.5, "image", "card_altura.png", 0.3),
    (3.5, "p", "intro", "int_rostro", 0.3),
    (3.5, "p", "terminal", "term_avenida", 0.5),
    (3.0, "p", "mineros", "par_fila", 0.3),  # "Los mineros piden ocho por ciento..."
    (2.0, "p", "lobby", "lobby_logo", 0.3),  # "...la empresa ofrece cuatro."
    (2.0, "p", "mineros", "par_contrapicado", 0.5),  # "Si no hay firma..."
    (2.5, "p", "dawn_apagada", "dawn_lucia_cerca", 0.2),  # "...empieza la huelga": Lucía da las órdenes
    (3.5, "p", "intro", "int_perfil", 0.0),
    (0.5, "black"),
    (3.5, "p", "terminal", "term_portada", 0.2),  # la voz de Valdivia, de fuera de cuadro, sobre "CRÁTER NO SUELTA MÁS DEL 4 %"
    (4.5, "p", "taxi0", "taxi_arranque", 0.2),
]
ACT2 = [
    # La calle: 16 s
    (2.0, "p", "taxi2", "taxi_persecucion", 0.8),
    (1.5, "p", "terminal", "term_mercado", 1.0),
    (1.5, "p", "terminal", "term_cobrador", 0.6),
    (2.0, "p", "taxi2", "taxi_tajo_dron", 1.0),
    (1.5, "p", "mineros", "par_carteles", 0.8),
    (1.5, "p", "dawn_apagada", "dawn_mineros", 1.2),
    (2.0, "p", "taxi1", "taxi_horquilla", 1.2),
    (1.0, "p", "terminal", "term_anticuchera", 1.0),
    (1.0, "p", "terminal", "term_wilmer", 1.0),
    (1.0, "p", "taxi2", "taxi_capot", 1.0),
    (1.0, "p", "mineros", "par_festejo", 0.8),
    # Los protagonistas, con las ilustraciones: 6 s
    (1.0, "cast", "nash"),
    (1.0, "cast", "lucia"),
    (1.0, "cast", "wilmer"),
    (1.0, "cast", "valdivia"),
    (1.0, "cast", "lourdes"),
    (1.0, "cast", "maruja"),
    # VUELTA AL TAJO: 18 s
    (1.5, "image", "card_abre.png", 0.0),
    (2.0, "image", "card_tajo.png", 0.0),
    (2.0, "p", "race_hud", "race_cuenta", 1.6),
    (2.0, "p", "race_bus", "race_bus_frente", 0.6),
    (1.5, "p", "race_taxi", "race_taxi_frente", 0.6),
    (1.5, "p", "race_toyota", "race_toyota_bajo", 0.6),
    (1.5, "p", "race_combi", "race_combi_tras", 0.6),
    (1.5, "p", "race_negro", "race_negro_frente", 0.6),
    (1.0, "p", "race_bus", "race_bus_lado", 1.2),
    (2.5, "p", "crash", "race_choque", 1.1, 0.4),
    (1.0, "p", "race_hud", "race_resultado", 0.6),
    # La decisión y los finales: 13.5 s
    (2.0, "p", "sala", "sala_general", 0.5),
    (1.5, "p", "sala", "sala_nash", 0.5),
    (3.0, "p", "sala", "sala_decision", 5.5),
    (1.0, "image", "card_finales.png", 0.0),
    (1.5, "p", "finale", "par_tajo_enciende", 1.6),  # el acuerdo: el tajo se enciende sobre los mineros que festejan
    (1.5, "p", "dawn_pazfria", "dawn_pazfria", 0.3),
    (1.5, "p", "dawn_apagada", "dawn_lucia_ordenes", 0.8),
    (1.5, "p", "dawn_orgullo", "dawn_orgullo", 0.4),
    (0.5, "p", "mineros", "par_festejo", 1.9),
]
ACT3 = [
    (6.0, "grid"),  # ocho paneles a un pulso cada uno y el golpe del logo
    (1.0, "grid_hold"),
    (2.4, "black"),  # la cola: Wilmer y el vuelto, sobre negro
    (5.5, "image", "end_card.png", 0.4),
    (1.0, "black"),
]


def run(cmd):
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)


class Marks:
    def __init__(self, folder):
        self.folder = folder
        self.sets = {}

    def shot(self, set_name, shot):
        for name in (set_name + "_retake", set_name):  # una repetición manda sobre la toma original
            path = self.folder / f"{name}.json"
            if not path.exists():
                continue
            data = self.sets.setdefault(name, json.loads(path.read_text(encoding="utf-8")))
            for item in data["shots"]:
                if item["name"] == shot and "out" in item:
                    return self.folder / f"{name}.avi", item["in"] / data["fps"], (item["out"] - item["in"]) / data["fps"], data["fps"]
        raise KeyError(f"{set_name}/{shot}")


def clip(index, entry, folder, marks, size, force):
    out = CLIPS / f"{index:03d}.mp4"
    if out.exists() and not force:
        return out
    seconds, kind = entry[0], entry[1]
    encode = ["-t", f"{seconds:.3f}", "-r", str(FPS), "-an", "-c:v", "libx264", "-preset", "fast", "-crf", "13", "-pix_fmt", "yuv420p", str(out)]
    scale = f"scale={size[0]}:{size[1]}:flags=lanczos"
    if kind == "black":
        run(["ffmpeg", "-y", "-v", "error", "-f", "lavfi", "-i", f"color=black:s={size[0]}x{size[1]}:r={FPS}", "-vf", FULL_RANGE, *encode])
    elif kind == "image":
        fade = float(entry[3])
        fades = f",fade=in:st=0:d={fade},fade=out:st={seconds - fade}:d={fade}" if fade > 0 else ""
        run(["ffmpeg", "-y", "-v", "error", "-loop", "1", "-framerate", str(FPS), "-i", str(ART / entry[2]), "-vf", f"{scale}{fades},{FULL_RANGE}", *encode])
    elif kind == "cast":
        frames = round(seconds * FPS)
        zoom = f"zoompan=z='1.0+0.05*on/{frames}':x='iw/2-iw/zoom/2':y='ih/2-ih/zoom/2':d={frames}:s={size[0]}x{size[1]}:fps={FPS}"
        chain = f"[0]{zoom},{LOOK}[bg];[1]{scale}[text];[bg][text]overlay,fade=in:st=0:d=0.1:color=white,{FULL_RANGE}"
        run(["ffmpeg", "-y", "-v", "error", "-i", str(ART / f"cast_{entry[2]}.png"), "-loop", "1", "-framerate", str(FPS), "-i", str(ART / f"cast_{entry[2]}_text.png"),
             "-filter_complex", chain, *encode])
    elif kind == "grid":
        run(["ffmpeg", "-y", "-v", "error", "-framerate", str(FPS), "-i", str(ART / "cover_frames" / "%04d.jpg"), "-vf", f"{scale},{FULL_RANGE}", *encode])
    elif kind == "grid_hold":
        count = len(list((ART / "cover_frames").glob("*.jpg")))
        run(["ffmpeg", "-y", "-v", "error", "-loop", "1", "-framerate", str(FPS), "-i", str(ART / "cover_frames" / f"{count - 1:04d}.jpg"), "-vf", f"{scale},{FULL_RANGE}", *encode])
    else:
        set_name, shot, offset = entry[2], entry[3], float(entry[4])
        speed = float(entry[5]) if len(entry) > 5 else 1.0
        avi, start, length, source_fps = marks.shot(set_name, shot)
        if offset + seconds * speed > length + 0.02:
            print(f"  ojo: {shot} dura {length:.2f}s y se piden {offset + seconds * speed:.2f}s")
        step = max(1, round(source_fps / FPS * speed))
        blend = max(1, round(step * 0.75))  # obturador de 270°: tres de cuatro subcuadros
        chain = []
        if blend > 1:
            chain.append(f"tmix=frames={blend}:weights='{' '.join(['1'] * blend)}'")
        chain.append(f"select='not(mod(n\\,{step}))'")
        chain.append(f"setpts=N/{FPS}/TB")
        chain.append(scale)
        chain.append(LOOK)
        chain.append("tpad=stop_mode=clone:stop_duration=1.5")  # si la toma se queda corta, el corte no se corre
        run(["ffmpeg", "-y", "-v", "error", "-ss", f"{start + offset:.3f}", "-i", str(avi), "-vf", ",".join(chain), *encode])
    return out


# ---------------------------------------------------------------- audio

def load(path, start=0.0, seconds=None, filters=None):
    cmd = ["ffmpeg", "-v", "error", "-ss", str(start)]
    if seconds is not None:
        cmd += ["-t", str(seconds)]
    cmd += ["-i", str(path), "-ac", "2", "-ar", str(SR)]
    if filters:
        cmd += ["-af", filters]
    cmd += ["-f", "f32le", "-"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).copy()


RADIO = "highpass=f=420,lowpass=f=3400,acompressor=threshold=0.08:ratio=6:attack=5:release=80,volume=2.2"
ROOM = "aecho=0.8:0.55:38|71:0.22|0.13"
VO_BIG = "acompressor=threshold=0.1:ratio=3:attack=8:release=120,aecho=0.85:0.5:42:0.1"


class Mix:
    def __init__(self, seconds):
        self.bus = np.zeros((int(seconds * SR), 2), dtype=np.float32)
        self.music = np.zeros_like(self.bus)
        self.voice_env = np.zeros(self.bus.shape[0], dtype=np.float32)

    def add(self, at, audio, gain_db=0.0, fade_out=0.0, music=False, voice=False):
        gain = 10 ** (gain_db / 20)
        i = int(at * SR)
        n = min(len(audio), len(self.bus) - i)
        if n <= 0:
            return
        part = audio[:n] * gain
        if fade_out > 0:
            k = min(n, int(fade_out * SR))
            part[n - k:] *= np.linspace(1, 0, k)[:, None]
        (self.music if music else self.bus)[i:i + n] += part
        if voice:
            self.voice_env[max(0, i - int(0.08 * SR)):i + n + int(0.12 * SR)] = 1.0

    def duck(self, floor_db):
        """Baja la música donde hay voz (con rampas de 150 ms)."""
        k = int(0.15 * SR)
        smooth = np.convolve(self.voice_env, np.ones(k) / k, "same")
        gain = 1.0 - smooth * (1.0 - 10 ** (floor_db / 20))
        self.music *= gain[:, None]

    def render(self):
        return self.bus + self.music


def sfx(name, filters=None):
    for folder in (SFX, EFX):
        for ext in (".wav", ".mp3", ".ogg"):
            if (folder / (name + ext)).exists():
                return load(folder / (name + ext), filters=filters)
    raise FileNotFoundError(name)


def boom(seconds=2.6):
    """Golpe grave de tráiler: seno que cae de 58 a 30 Hz con un poco de ruido al inicio."""
    t = np.linspace(0, seconds, int(seconds * SR), endpoint=False)
    freq = 30 + 28 * np.exp(-t * 3.2)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    body = np.sin(phase) * np.exp(-t * 1.7)
    click = np.random.default_rng(4).normal(0, 1, len(t)) * np.exp(-t * 34) * 0.35
    mono = np.clip((body + click) * 1.1, -1, 1).astype(np.float32)
    return np.stack([mono, mono], axis=1)


def starts(edl):
    """Segundo en el que empieza cada plano (el primero con ese nombre)."""
    table, t = {}, 0.0
    for e in edl:
        name = e[3] if e[1] == "p" else (e[2] if e[1] in ("image", "cast") else e[1])
        table.setdefault(name, t)
        t += e[0]
    return table


def mix_audio(edl, drop, total):
    at = starts(edl)
    m = Mix(total + 0.5)
    # Colchón del acto 1: lluvia y la música de la sala muy por debajo; el golpe de la chicha lo barre
    m.add(0.0, load(EFX / "lluvia_recortada.mp3", 120.0, drop + 1.0, "afade=in:st=0:d=1.5"), -13.0, fade_out=0.8)
    m.add(5.5, load(MUSIC / "sala.wav", 4.0, drop - 6.6, "afade=in:st=0:d=4"), -10.0, fade_out=1.5, music=True)
    m.add(10.0, load(SFX / "industrial_hum.wav", 0.0, 12.0, "afade=in:st=0:d=3,afade=out:st=9:d=3"), -18.0)
    m.add(1.0, boom(), -9.0)  # Lateralus
    m.add(4.0, sfx("whoosh_soft"), -14.0)
    # El locutor por la radio sobre las primeras imágenes
    m.add(at["int_rostro"] + 0.1, load(VO / "INTRO_01_01.wav", 0.0, None, RADIO), -6.0, voice=True)
    # Los mineros se oyen desde su primer plano, y la huelga cae con un golpe grave
    m.add(at["par_fila"], load(EFX / "protesta.mp3", 40.0, 9.5, "afade=in:st=0:d=0.5"), -13.0, fade_out=1.0)
    m.add(at["dawn_lucia_cerca"] - 0.02, boom(), -12.0)
    # Nash
    t = at["int_perfil"] + 0.2
    m.add(t, load(VO / "TERM_QUIOSCO_01.wav", filters=VO_BIG), 1.0, voice=True)
    m.add(at["int_perfil"] - 0.05, boom(), -15.0)
    # Valdivia
    m.add(at["term_portada"], load(VO / "SALA_01_01.wav", 0.0, 3.4, ROOM), 0.0, fade_out=0.15, voice=True)
    # Wilmer manda: la radio se sintoniza, entra la guitarra y el grupo cae con el final de su frase
    agarrese = load(VO / "TAXI_AGARRESE_01.wav", filters="acompressor=threshold=0.15:ratio=3")
    t = drop - len(agarrese) / SR - 0.05
    m.add(t - 0.35, sfx("radio_tune"), -9.0)
    m.add(t, agarrese, 2.5, voice=True)
    m.add(at["taxi_arranque"], sfx("engine_taxi"), -13.0, fade_out=1.0)
    # La canción: entra su guitarra 4 s antes del golpe
    song = load(MUSIC / "radio.ogg", SONG_DROP - 4.0, total - drop + 4.0, "afade=in:st=0:d=0.25")
    end = at["grid"] + 6.0 + 1.0
    m.add(drop - 4.0, song[:int((end - drop + 4.0) * SR)], -2.5, fade_out=0.08, music=True)
    m.add(drop, boom(), -8.0)
    # Calle
    m.add(at["taxi_horquilla"] + 0.1, sfx("tire_skid"), -10.0)
    m.add(at["taxi_tajo_dron"], load(SFX / "industrial_hum.wav", 0.0, 2.0, "afade=out:st=1:d=1"), -14.0)
    # Los protagonistas: un golpe por cara
    for name in ("nash", "lucia", "wilmer", "valdivia", "lourdes", "maruja"):
        m.add(at[name], sfx("title_hit"), -15.0)
    # VUELTA AL TAJO
    m.add(at["card_tajo.png"], sfx("title_hit"), -5.0)
    m.add(at["card_tajo.png"], boom(), -8.0)
    m.add(at["race_bus_frente"], load(VO / "RACE_WILMER_START_1_01.wav"), 2.0, voice=True)
    m.add(at["race_choque"] + CRASH_AT, sfx("crash_heavy"), -4.0)
    m.add(at["race_choque"] + CRASH_AT + 0.4, load(VO / "RACE_WILMER_CRASH_1_01.wav"), 2.0, voice=True)
    # La decisión
    m.add(at["sala_decision"], sfx("heartbeat"), -5.0, fade_out=0.5)
    m.add(at["sala_decision"] + 2.4, load(VO / "END_APAGADA_01.wav", 0.0, None, ROOM), 1.0, voice=True)
    m.add(at["card_finales.png"], sfx("title_hit"), -8.0)
    # El logo
    logo_at = at["grid"] + 4.0
    m.add(logo_at, boom(3.4), -5.0)
    m.add(logo_at, sfx("title_hit"), -3.0)
    # La cola: el golpe, la lluvia que vuelve y Wilmer
    tail = end
    m.add(tail - 0.2, load(EFX / "lluvia_recortada.mp3", 300.0, total - tail + 0.2, "afade=in:st=0:d=0.6,afade=out:st=" + str(total - tail - 1.0) + ":d=1"), -14.0)
    m.add(tail + 0.3, load(VO / "TAXI_LLEGADA_02.wav"), 2.0)
    m.duck(-10.0)
    return m


def write_wav(path, audio):
    peak = float(np.max(np.abs(audio))) or 1.0
    data = (audio / max(peak, 1.0) * 0.98).astype(np.float32)
    proc = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "pcm_s24le", str(path)], stdin=subprocess.PIPE)
    proc.communicate(data.tobytes())


def duration(entries):
    return sum(e[0] for e in entries)


def write_cuts(edl):
    """Lo que usa el montaje de cada plano: dev/trailer.gd no graba de más."""
    cuts = {}
    for e in edl:
        if e[1] == "p":
            speed = float(e[5]) if len(e) > 5 else 1.0
            cuts[e[3]] = max(cuts.get(e[3], 0.0), float(e[4]) + e[0] * speed + 0.25)
    (BUILD / "cuts.json").write_text(json.dumps(cuts, indent=1), encoding="utf-8")
    print(f"{len(cuts)} planos, {sum(cuts.values()):.0f} s de grabacion")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--audio", action="store_true")
    parser.add_argument("--draft", action="store_true")
    parser.add_argument("--stills", action="store_true", help="rehace solo lo que no es un plano grabado")
    parser.add_argument("--cuts", action="store_true", help="solo escribe build/trailer/cuts.json")
    args = parser.parse_args()
    folder = BUILD / ("preview" if args.draft else "raw")
    size = (960, 540) if args.draft else (1920, 1080)
    CLIPS.mkdir(parents=True, exist_ok=True)
    edl = ACT1 + ACT2 + ACT3
    act1 = duration(ACT1)
    total = duration(edl)
    print(f"golpe a los {act1:.1f} s - duracion {total:.1f} s - {len(edl)} cortes")
    write_cuts(edl)
    if args.cuts:
        return
    if not args.audio:
        marks = Marks(folder)
        if not args.stills:
            for old in CLIPS.glob("*.mp4"):
                old.unlink()
        paths = []
        for i, entry in enumerate(edl):
            paths.append(clip(i, entry, folder, marks, size, not args.stills or entry[1] != "p"))
        (BUILD / "concat.txt").write_text("".join(f"file '{p.as_posix()}'\n" for p in paths), encoding="utf-8")
        run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", str(BUILD / "concat.txt"), "-c", "copy", str(BUILD / "video.mp4")])
    m = mix_audio(edl, act1, total)
    wav = BUILD / "mix.wav"
    write_wav(wav, m.render()[:int(total * SR)])
    out = BUILD / "draft.mp4" if args.draft else FINAL
    partial = out.with_name(out.stem + "_parcial.mp4")  # si se corta a la mitad, el video anterior sigue entero
    run(["ffmpeg", "-y", "-v", "error", "-i", str(BUILD / "video.mp4"), "-i", str(wav),
         "-af", "loudnorm=I=-14:TP=-1.0:LRA=11:linear=true", "-ar", "48000",
         "-vf", "noise=alls=3:allf=t,scale=in_range=full:out_range=limited,format=yuv420p", "-c:v", "libx264", "-preset", "slow", "-crf", "18", "-profile:v", "high", "-pix_fmt", "yuv420p",
         "-c:a", "aac", "-b:a", "320k", "-movflags", "+faststart", "-shortest", str(partial)])
    partial.replace(out)
    print("listo", out)


if __name__ == "__main__":
    main()
