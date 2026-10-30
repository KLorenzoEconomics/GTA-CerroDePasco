#!/usr/bin/env python3
"""Genera los efectos de sonido sintéticos del juego en assets/audio/sfx/*.wav (mono, 44.1 kHz, 16 bits).

Solo usa numpy. Todo es reproducible (semillas fijas): regenerar no cambia los archivos.

Cómo se usan: `SfxManager` (scripts/autoload/sfx_manager.gd) busca cada efecto por nombre, primero en
assets/audio/efectos/ (los archivos de Kevin: WALK, RUN, lluvia_recortada, protesta y cualquiera que ponga con el nombre de
un efecto de esta lista, que **reemplaza** al sintético) y después en assets/audio/sfx/ (estos).

    python Tools/make_sfx.py                # todos
    python Tools/make_sfx.py --only engine  # los que empiecen con "engine"
    python Tools/make_sfx.py --list

Después: Godot --headless --path . --import
"""
from __future__ import annotations

import argparse
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "sfx"
EFFECTS: dict[str, callable] = {}


def sfx(fn):
    EFFECTS[fn.__name__] = fn
    return fn


# ---------- herramientas ----------

def rng(name: str) -> np.random.Generator:
    return np.random.default_rng(abs(hash_str(name)) % (2 ** 32))


def hash_str(text: str) -> int:
    value = 2166136261
    for ch in text.encode():
        value = ((value ^ ch) * 16777619) & 0xFFFFFFFF
    return value


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(SR * seconds)) / SR


def noise(seconds: float, r: np.random.Generator) -> np.ndarray:
    return r.standard_normal(int(SR * seconds))


def _filter(x: np.ndarray, fc: float, kind: str, order: int = 2) -> np.ndarray:
    """Filtro Butterworth en frecuencia (circular: una pista que se repite no tiene costura)."""
    spectrum = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1.0 / SR)
    freqs[0] = 1e-6
    if kind == "lp":
        gain = 1.0 / np.sqrt(1.0 + (freqs / fc) ** (2 * order))
    else:
        gain = 1.0 / np.sqrt(1.0 + (fc / freqs) ** (2 * order))
    return np.fft.irfft(spectrum * gain, n=len(x))


def lp(x, fc, order=2):
    return _filter(x, fc, "lp", order)


def hp(x, fc, order=2):
    return _filter(x, fc, "hp", order)


def bp(x, lo, hi, order=2):
    return hp(lp(x, hi, order), lo, order)


def norm(x: np.ndarray, peak: float = 0.9) -> np.ndarray:
    top = float(np.max(np.abs(x)))
    return x * (peak / top) if top > 1e-9 else x


def env_ad(n: int, attack: float, decay_power: float = 2.0) -> np.ndarray:
    """Ataque lineal corto y caída (1 - t)^p."""
    t = np.arange(n) / max(n - 1, 1)
    a = np.minimum(np.arange(n) / max(SR * attack, 1.0), 1.0)
    return a * (1.0 - t) ** decay_power


def exp_decay(seconds: float, tau: float) -> np.ndarray:
    return np.exp(-t_axis(seconds) / tau)


def sine(freq, seconds: float, phase=0.0) -> np.ndarray:
    t = t_axis(seconds)
    if np.isscalar(freq):
        return np.sin(TAU * freq * t + phase)
    return np.sin(TAU * np.cumsum(freq) / SR + phase)


TAU = 2 * np.pi


def fade_edges(x: np.ndarray, fade_in=0.004, fade_out=0.01) -> np.ndarray:
    x = x.copy()
    a = int(SR * fade_in)
    b = int(SR * fade_out)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def place(buf: np.ndarray, snippet: np.ndarray, at: float, gain=1.0) -> None:
    start = int(SR * at)
    end = min(start + len(snippet), len(buf))
    if start < len(buf):
        buf[start:end] += snippet[: end - start] * gain


def reverb(x: np.ndarray, r: np.random.Generator, seconds=0.9, wet=0.3) -> np.ndarray:
    """Reverberación barata: convolución con ruido que decae."""
    n = int(SR * seconds)
    ir = r.standard_normal(n) * np.exp(-np.arange(n) / (SR * seconds / 5.0))
    ir = lp(ir, 5000)
    tail = np.fft.irfft(np.fft.rfft(x, len(x) + n) * np.fft.rfft(ir, len(x) + n), len(x) + n)
    tail = tail / max(np.max(np.abs(tail)), 1e-9) * np.max(np.abs(x))
    out = np.zeros(len(x) + n)
    out[: len(x)] += x * (1.0 - wet)
    out += tail * wet
    return out


def bell(freq: float, seconds: float, tau: float, partials=(1.0, 2.76, 5.4, 8.9), amps=(1.0, 0.6, 0.35, 0.2)) -> np.ndarray:
    t = t_axis(seconds)
    out = np.zeros_like(t)
    for ratio, amp in zip(partials, amps):
        out += amp * np.sin(TAU * freq * ratio * t) * np.exp(-t / (tau / (0.6 + 0.4 * ratio)))
    return out


def harmonic_loop(f0: float, seconds: float, amps: list[float], r: np.random.Generator) -> np.ndarray:
    """Suma de armónicos con un número entero de ciclos en la duración: sin costura al repetir."""
    cycles = max(round(f0 * seconds), 1)
    f0 = cycles / seconds
    t = t_axis(seconds)
    out = np.zeros_like(t)
    for k, amp in enumerate(amps, start=1):
        out += amp * np.sin(TAU * f0 * k * t + r.uniform(0, TAU))
    return out


def am_loop(x: np.ndarray, seconds: float, mod_hz: float, depth: float, r: np.random.Generator) -> np.ndarray:
    cycles = max(round(mod_hz * seconds), 1)
    t = t_axis(seconds)
    return x * (1.0 - depth + depth * 0.5 * (1 + np.sin(TAU * cycles / seconds * t + r.uniform(0, TAU))))


def crossfade_loop(x: np.ndarray, overlap: float = 0.5) -> np.ndarray:
    """Hace circular una pista larga: mezcla el final con el principio."""
    n = int(SR * overlap)
    out = x[:-n].copy()
    ramp = np.linspace(0, 1, n)
    out[:n] = out[:n] * ramp + x[-n:] * (1 - ramp)
    return out


def save(name: str, x: np.ndarray, peak: float = 0.9) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    data = np.clip(norm(x, peak), -1.0, 1.0)
    pcm = (data * 32767.0).astype("<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SR)
        handle.writeframes(pcm.tobytes())


# ---------- interfaz ----------

@sfx
def ui_click():
    r = rng("ui_click")
    t = t_axis(0.09)
    tone = np.sin(TAU * 1900 * t) * np.exp(-t / 0.012)
    tick = hp(noise(0.09, r), 3000) * np.exp(-t / 0.004)
    return fade_edges(tone * 0.7 + tick * 0.5)


@sfx
def ui_advance():
    t = t_axis(0.05)
    return fade_edges(np.sin(TAU * 1250 * t) * np.exp(-t / 0.008) * 0.8)


@sfx
def ui_choices_in():
    r = rng("ui_choices_in")
    n = int(SR * 0.45)
    sweep = bp(noise(0.45, r), 600, 3500) * np.sin(np.linspace(0, np.pi, n)) ** 2
    t = t_axis(0.45)
    pop = np.sin(TAU * 520 * t) * np.exp(-t / 0.07) * 0.6
    pop[: int(SR * 0.06)] *= 0.0
    out = sweep * 0.5
    place(out, pop[: int(SR * 0.3)], 0.07)
    return fade_edges(out)


@sfx
def ui_select():
    t = t_axis(0.3)
    a = np.sin(TAU * 660 * t) * np.exp(-t / 0.09)
    b = np.sin(TAU * 990 * t) * np.exp(-t / 0.11)
    out = a.copy()
    place(out, b, 0.07)
    return fade_edges(out * 0.8)


@sfx
def ui_tick():
    r = rng("ui_tick")
    t = t_axis(0.12)
    wood = np.sin(TAU * 2300 * t) * np.exp(-t / 0.006)
    thump = np.sin(TAU * 140 * t) * np.exp(-t / 0.03)
    return fade_edges(wood * 0.7 + thump * 0.6 + hp(noise(0.12, r), 4000) * np.exp(-t / 0.002) * 0.3)


@sfx
def prompt_show():
    t = t_axis(0.12)
    return fade_edges(np.sin(TAU * 880 * t) * np.exp(-t / 0.03) * 0.6 + np.sin(TAU * 1320 * t) * np.exp(-t / 0.02) * 0.3)


@sfx
def interact():
    t = t_axis(0.24)
    out = np.sin(TAU * 520 * t) * np.exp(-t / 0.05)
    place(out, np.sin(TAU * 780 * t)[: int(SR * 0.14)] * np.exp(-t[: int(SR * 0.14)] / 0.05), 0.07)
    return fade_edges(out * 0.8)


@sfx
def memory_sting():
    r = rng("memory_sting")
    t = t_axis(1.8)
    pluck = sum(np.sin(TAU * 110 * k * t) / k ** 1.3 for k in range(1, 9)) * np.exp(-t / 0.5)
    shimmer = bell(1760, 1.8, 0.8, amps=(0.4, 0.3, 0.2, 0.1)) * 0.25
    return fade_edges(reverb(pluck * 0.8 + shimmer, r, 1.2, 0.3)[: len(t)], 0.003, 0.2)


@sfx
def vision_on():
    r = rng("vision_on")
    n = int(SR * 1.0)
    t = t_axis(1.0)
    sweep = bp(noise(1.0, r), 300, 6000) * (np.linspace(0, 1, n) ** 2) * np.exp(-((t - 0.7) ** 2) / 0.05)
    freq = np.linspace(180, 900, n)
    tone = np.sin(TAU * np.cumsum(freq) / SR) * np.sin(np.pi * np.linspace(0, 1, n)) * 0.35
    hum = np.sin(TAU * 110 * t) * np.linspace(0, 1, n) * 0.35 * np.exp(-(t - 0.75) / 0.6).clip(0, 1)
    thump = np.sin(TAU * 60 * t) * np.exp(-np.abs(t - 0.75) / 0.05) * 0.8
    return fade_edges(sweep * 0.7 + tone + hum + thump, 0.01, 0.15)


@sfx
def vision_off():
    r = rng("vision_off")
    n = int(SR * 0.8)
    t = t_axis(0.8)
    sweep = bp(noise(0.8, r), 300, 4500) * (np.linspace(1, 0, n) ** 2) * 0.6
    freq = np.linspace(800, 160, n)
    tone = np.sin(TAU * np.cumsum(freq) / SR) * np.linspace(1, 0, n) ** 1.5 * 0.35
    return fade_edges(sweep + tone, 0.005, 0.1)


@sfx
def stakes_in():
    r = rng("stakes_in")
    n = int(SR * 0.7)
    t = t_axis(0.7)
    whoosh = bp(noise(0.7, r), 200, 2500) * np.sin(np.linspace(0, np.pi, n)) ** 1.5 * 0.5
    thud = np.sin(TAU * 65 * t) * np.exp(-t / 0.12)
    out = whoosh
    place(out, thud[: int(SR * 0.4)], 0.18, 0.8)
    return fade_edges(out, 0.01, 0.1)


@sfx
def inner_voice():
    """El pensamiento de Wilmer (`"inner": true` en Dialogues.json): la idea nace dentro de su cabeza. Sin golpes ni clics: un soplo de aire
    oscuro que se abre despacio, un colchón tonal cálido (dos voces desafinadas apenas) que sube y se disuelve en eco, y un brillo agudo
    muy suave al final. Entra con una rampa larga para que no se oiga ningún borde."""
    r = rng("inner_voice")
    seconds = 1.8
    n = int(SR * seconds)
    t = t_axis(seconds)
    swell = np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 2.2  # sube y baja sin aristas
    air = lp(bp(noise(seconds, r), 120, 1800), 1500) * swell * 0.55
    pad = np.zeros(n)
    for f0, amp in ((196.0, 0.5), (196.0 * 1.003, 0.4), (294.0, 0.28), (392.0 * 0.998, 0.16)):
        pad += np.sin(TAU * f0 * t + 0.4 * np.sin(TAU * 0.35 * t)) * amp
    pad *= swell * 0.5
    glint = bell(1318, seconds, 0.9, amps=(0.3, 0.18, 0.1, 0.05)) * 0.12
    glint = np.concatenate([np.zeros(int(SR * 0.35)), glint])[:n] * np.clip((t - 0.35) / 0.4, 0, 1)
    out = reverb(air + pad + glint, r, 1.1, 0.4)[:n]
    return fade_edges(lp(out, 5200), 0.18, 0.5)


@sfx
def whoosh_soft():
    r = rng("whoosh_soft")
    n = int(SR * 1.1)
    x = bp(noise(1.1, r), 150, 1800) * np.sin(np.linspace(0, np.pi, n)) ** 2
    return fade_edges(x, 0.01, 0.1)


@sfx
def qte_start():
    out = np.zeros(int(SR * 0.7))
    for i, f in enumerate((780, 980, 1240)):
        t = t_axis(0.12)
        place(out, np.sign(np.sin(TAU * f * t)) * 0.4 * np.exp(-t / 0.07), 0.15 * i)
        place(out, np.sin(TAU * f * t) * np.exp(-t / 0.07), 0.15 * i)
    return fade_edges(lp(out, 5000))


@sfx
def qte_press():
    r = rng("qte_press")
    t = t_axis(0.16)
    return fade_edges(np.sin(TAU * 1500 * t) * np.exp(-t / 0.03) * 0.8 + np.sin(TAU * 3000 * t) * np.exp(-t / 0.02) * 0.3
                      + hp(noise(0.16, r), 3000) * np.exp(-t / 0.003) * 0.3)


@sfx
def qte_ok():
    out = np.zeros(int(SR * 0.9))
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        place(out, bell(f, 0.7, 0.35, amps=(1.0, 0.25, 0.1, 0.05)), 0.07 * i, 0.8)
    return fade_edges(out, 0.002, 0.15)


@sfx
def qte_fail():
    n = int(SR * 0.5)
    freq = np.linspace(190, 70, n)
    saw = ((np.cumsum(freq) / SR) % 1.0) * 2 - 1
    return fade_edges(lp(saw, 900) * np.linspace(1, 0, n) ** 0.7, 0.003, 0.08)


@sfx
def boost():
    r = rng("boost")
    n = int(SR * 1.2)
    t = t_axis(1.2)
    whoosh = bp(noise(1.2, r), 250, 4000) * (np.sin(np.linspace(0, np.pi, n)) ** 1.5)
    rev = np.sin(TAU * np.cumsum(np.linspace(70, 190, n)) / SR) * 0.25 * np.sin(np.linspace(0, np.pi, n))
    return fade_edges(whoosh * 0.7 + rev, 0.01, 0.2)


@sfx
def title_hit():
    r = rng("title_hit")
    t = t_axis(3.5)
    pitch = 40 + 40 * np.exp(-t / 0.15)
    boom = np.sin(TAU * np.cumsum(pitch) / SR) * np.exp(-t / 1.0)
    burst = lp(noise(3.5, r), 700) * np.exp(-t / 0.35)
    ring = bell(220, 3.5, 2.2, partials=(1.0, 1.5, 2.01), amps=(0.3, 0.2, 0.15)) * 0.4
    x = boom + burst * 0.7 + ring
    return fade_edges(reverb(x, r, 1.6, 0.35)[: len(t)], 0.002, 0.4)


@sfx
def card_in():
    r = rng("card_in")
    n = int(SR * 1.2)
    t = t_axis(1.2)
    swell = lp(noise(1.2, r), 500) * np.sin(np.linspace(0, np.pi, n)) ** 2
    tone = np.sin(TAU * 82 * t) * np.sin(np.linspace(0, np.pi, n)) * 0.5
    return fade_edges(swell * 0.5 + tone, 0.05, 0.2)


@sfx
def phone_ring():
    t = t_axis(0.42)
    ring = (np.sin(TAU * 440 * t) + np.sin(TAU * 480 * t)) * (0.55 + 0.45 * np.sign(np.sin(TAU * 20 * t)))
    ring *= np.minimum(np.arange(len(t)) / (SR * 0.01), 1.0)
    out = np.zeros(int(SR * 2.4))
    place(out, ring, 0.0)
    place(out, ring, 0.55)
    return lp(out, 3500)


@sfx
def phone_connect():
    r = rng("phone_connect")
    t = t_axis(0.12)
    click = hp(noise(0.12, r), 1200) * np.exp(-t / 0.01) + np.sin(TAU * 300 * t) * np.exp(-t / 0.02) * 0.5
    return fade_edges(click)


@sfx
def phone_hangup():
    out = np.zeros(int(SR * 0.9))
    t = t_axis(0.14)
    for i in range(3):
        place(out, np.sin(TAU * 480 * t) * np.minimum(np.arange(len(t)) / 200, 1.0) * np.minimum((len(t) - np.arange(len(t))) / 200, 1.0), 0.22 * i)
    return fade_edges(out * 0.8)


@sfx
def radio_tune():
    r = rng("radio_tune")
    n = int(SR * 1.5)
    t = t_axis(1.5)
    center = 1500 + 1200 * np.sin(TAU * 1.3 * t) * np.exp(-t / 0.8)
    x = noise(1.5, r)
    whistle = np.sin(TAU * np.cumsum(500 + 2200 * np.exp(-t / 0.4) * (0.5 + 0.5 * np.sin(TAU * 3 * t))) / SR) * 0.3 * np.exp(-t / 0.5)
    hiss = bp(x, 800, 4500) * (0.5 + 0.5 * np.sin(TAU * 7 * t) * np.exp(-t / 0.9))
    crackle = (r.random(n) > 0.9992) * r.standard_normal(n) * 4
    out = hiss * (0.8 * np.exp(-t / 1.4) + 0.25) + whistle + lp(crackle, 6000) * 0.3
    return fade_edges(out * (0.4 + 0.6 * (1 - np.clip((t - 1.1) / 0.4, 0, 1))), 0.01, 0.3)


@sfx
def radio_hiss():
    r = rng("radio_hiss")
    x = bp(noise(4.0, r), 900, 4800) * 0.5 + lp(noise(4.0, r), 300) * 0.1
    x = am_loop(x, 4.0, 0.5, 0.25, r)
    return x


@sfx
def car_brake_squeal():
    r = rng("car_brake_squeal")
    n = int(SR * 1.4)
    t = t_axis(1.4)
    wobble = 1 + 0.03 * np.sin(TAU * 11 * t)
    freq = np.linspace(2300, 1500, n) * wobble
    squeal = np.sin(TAU * np.cumsum(freq) / SR) * 0.5 + np.sin(TAU * np.cumsum(freq * 1.5) / SR) * 0.2
    grit = bp(noise(1.4, r), 2500, 6500) * 0.5
    rumble = lp(noise(1.4, r), 180) * 1.2
    envelope = np.sin(np.pi * np.clip(t / 1.4, 0, 1)) ** 0.6
    envelope = envelope * np.clip((1.4 - t) / 0.35, 0, 1)
    return fade_edges((squeal * 0.55 + grit * 0.35) * envelope + rumble * 0.3 * envelope, 0.02, 0.1)


@sfx
def car_stop_thud():
    r = rng("car_stop_thud")
    t = t_axis(0.7)
    body = np.sin(TAU * 55 * t) * np.exp(-t / 0.12)
    creak = bp(noise(0.7, r), 300, 900) * np.exp(-t / 0.25) * 0.3
    return fade_edges(body + creak, 0.002, 0.1)


@sfx
def car_door_open():
    r = rng("car_door_open")
    t = t_axis(0.7)
    latch = hp(noise(0.7, r), 1500) * np.exp(-t / 0.01)
    clack = np.sin(TAU * 180 * t) * np.exp(-t / 0.03) * 0.6
    freq = 260 + 260 * np.clip((t - 0.1) / 0.5, 0, 1)
    creak = np.sin(TAU * np.cumsum(freq) / SR) * 0.35 * np.sin(np.pi * np.clip((t - 0.1) / 0.55, 0, 1)) * (0.7 + 0.3 * np.sin(TAU * 35 * t))
    return fade_edges(latch * 0.7 + clack + creak, 0.001, 0.1)


@sfx
def car_door_close():
    r = rng("car_door_close")
    t = t_axis(0.6)
    slam = np.sin(TAU * 95 * t) * np.exp(-t / 0.07) + lp(noise(0.6, r), 900) * np.exp(-t / 0.05) * 0.7
    latch = hp(noise(0.6, r), 2000) * np.exp(-(t - 0.035).clip(0) / 0.012) * (t > 0.03) * 0.6
    return fade_edges(slam + latch, 0.001, 0.1)


def _engine(seconds: float, f0: float, amps: list[float], rough: float, name: str, cutoff: float) -> np.ndarray:
    r = rng(name)
    base = harmonic_loop(f0, seconds, amps, r)
    cycles = round(f0 * seconds)
    t = t_axis(seconds)
    # cada "explosión" del motor es algo distinta: modulación lenta con ciclos enteros
    jitter = 1 + rough * (np.sin(TAU * 3 * t / seconds * (cycles // 3 or 1)) * 0.5 + np.sin(TAU * 5 * t / seconds + 1.3) * 0.5)
    rumble = lp(noise(seconds, r), 260) * 0.6
    rumble = am_loop(rumble, seconds, f0, 0.6, r)
    return lp(base * jitter + rumble, cutoff)


@sfx
def engine_idle():
    return _engine(2.0, 26.0, [1.0, 0.8, 0.6, 0.5, 0.35, 0.25, 0.18, 0.12, 0.08, 0.05], 0.18, "engine_idle", 1400)


@sfx
def engine_taxi():
    # motor de un wagon viejo: más ronco y con algo de traqueteo
    x = _engine(2.0, 34.0, [1.0, 0.9, 0.75, 0.6, 0.5, 0.4, 0.3, 0.24, 0.18, 0.12, 0.08, 0.05], 0.25, "engine_taxi", 2200)
    r = rng("engine_taxi_rattle")
    rattle = bp(noise(2.0, r), 900, 2600) * 0.12
    rattle = am_loop(rattle, 2.0, 34.0, 0.9, r)
    return x + rattle


@sfx
def engine_diesel():
    r = rng("engine_diesel")
    seconds = 2.0
    x = _engine(seconds, 20.0, [1.0, 0.7, 0.9, 0.5, 0.6, 0.3, 0.35, 0.2, 0.15, 0.1], 0.3, "engine_diesel", 1100)
    knock = bp(noise(seconds, r), 600, 2400) * 0.3
    knock = am_loop(knock, seconds, 20.0, 0.95, r)
    return x + knock


@sfx
def tire_hiss():
    r = rng("tire_hiss")
    x = bp(noise(3.0, r), 1200, 7000) + lp(noise(3.0, r), 400) * 0.5
    return am_loop(x, 3.0, 0.7, 0.3, r)


@sfx
def tire_skid():
    r = rng("tire_skid")
    seconds = 1.6
    t = t_axis(seconds)
    wob = 1 + 0.06 * np.sin(TAU * 5 * t) + 0.03 * np.sin(TAU * 13 * t)
    freq = 1750 * wob
    sq = np.sin(TAU * np.cumsum(freq) / SR) + 0.5 * np.sin(TAU * np.cumsum(freq * 2.01) / SR)
    grit = bp(noise(seconds, r), 1500, 5500)
    return am_loop(sq * 0.5 + grit * 0.7, seconds, 4.0, 0.3, r)


@sfx
def rail_scrape():
    r = rng("rail_scrape")
    seconds = 1.2
    t = t_axis(seconds)
    screech = hp(noise(seconds, r), 1800) * (0.6 + 0.4 * np.sin(TAU * 8 * t))
    metal = np.sin(TAU * np.cumsum(900 + 250 * np.sin(TAU * 3 * t)) / SR) * 0.3
    crackle = lp((r.random(len(t)) > 0.996) * r.standard_normal(len(t)) * 5, 8000) * 0.5
    return screech * 0.6 + metal + crackle + lp(noise(seconds, r), 500) * 0.3


@sfx
def crash_light():
    r = rng("crash_light")
    t = t_axis(0.7)
    thud = np.sin(TAU * 80 * t) * np.exp(-t / 0.07)
    rattle = bp(noise(0.7, r), 500, 4000) * np.exp(-t / 0.12) * 0.7
    ring = bell(520, 0.7, 0.15, partials=(1.0, 2.3, 3.7), amps=(0.3, 0.2, 0.15)) * 0.5
    return fade_edges(thud + rattle + ring, 0.001, 0.1)


@sfx
def crash_heavy():
    r = rng("crash_heavy")
    seconds = 1.8
    t = t_axis(seconds)
    thud = np.sin(TAU * np.cumsum(70 + 60 * np.exp(-t / 0.05)) / SR) * np.exp(-t / 0.18)
    crunch = bp(noise(seconds, r), 400, 5000) * (np.exp(-t / 0.14) + 0.6 * np.exp(-(t - 0.18).clip(0) / 0.2) * (t > 0.15))
    ring = bell(430, seconds, 0.5, partials=(1.0, 2.4, 3.9, 5.6), amps=(0.35, 0.25, 0.2, 0.12)) * 0.5
    glass = np.zeros(len(t))
    for _ in range(36):
        at = r.uniform(0.04, 1.2) ** 1.3
        f = r.uniform(3500, 8500)
        tt = t_axis(0.09)
        place(glass, np.sin(TAU * f * tt) * np.exp(-tt / 0.02), at, r.uniform(0.15, 0.5))
    return fade_edges(thud * 1.2 + crunch * 0.7 + ring + glass * 0.8, 0.001, 0.2)


@sfx
def crash_rail():
    r = rng("crash_rail")
    t = t_axis(1.0)
    clang = bell(310, 1.0, 0.4, partials=(1.0, 1.59, 2.14, 2.65, 3.3), amps=(0.5, 0.4, 0.3, 0.25, 0.2))
    scrape = hp(noise(1.0, r), 1500) * np.exp(-t / 0.3) * 0.5
    thud = np.sin(TAU * 75 * t) * np.exp(-t / 0.06) * 0.8
    return fade_edges(clang + scrape + thud, 0.001, 0.15)


@sfx
def horn():
    t = t_axis(0.55)
    x = np.sign(np.sin(TAU * 420 * t)) * 0.5 + np.sign(np.sin(TAU * 530 * t)) * 0.5
    x = lp(x, 2500) * np.minimum(np.arange(len(t)) / (SR * 0.02), 1.0) * np.clip((0.55 - t) / 0.05, 0, 1)
    return x


@sfx
def horn_long():
    t = t_axis(1.3)
    x = np.sign(np.sin(TAU * 400 * t)) * 0.5 + np.sign(np.sin(TAU * 500 * t)) * 0.5
    return lp(x, 2300) * np.minimum(np.arange(len(t)) / (SR * 0.02), 1.0) * np.clip((1.3 - t) / 0.08, 0, 1)


@sfx
def handbrake():
    r = rng("handbrake")
    out = np.zeros(int(SR * 0.6))
    at = 0.0
    gap = 0.07
    for _ in range(6):
        tt = t_axis(0.03)
        place(out, (hp(noise(0.03, r), 800) * 0.8 + np.sin(TAU * 1100 * tt) * 0.4) * np.exp(-tt / 0.006), at)
        at += gap
        gap *= 0.85
    thud = np.sin(TAU * 90 * t_axis(0.2)) * np.exp(-t_axis(0.2) / 0.04)
    place(out, thud, at, 0.6)
    return fade_edges(out)


@sfx
def splash_land():
    r = rng("splash_land")
    t = t_axis(0.35)
    thud = lp(noise(0.35, r), 500) * np.exp(-t / 0.05)
    splash = bp(noise(0.35, r), 1500, 6500) * np.exp(-t / 0.09) * 0.5
    return fade_edges(thud + splash, 0.001, 0.05)


@sfx
def sizzle():
    r = rng("sizzle")
    seconds = 3.0
    n = int(SR * seconds)
    hiss = hp(noise(seconds, r), 2500) * 0.18
    pops = np.zeros(n)
    for _ in range(140):
        at = r.integers(0, n - 800)
        size = r.integers(120, 700)
        pops[at:at + size] += (r.standard_normal(size) * np.exp(-np.arange(size) / (size / 5)) * r.uniform(0.3, 1.2))
    return hiss + hp(pops, 1500) * 0.6


@sfx
def drips():
    """Lo que queda cuando escampa (truco CAFECONLUCIA): gotas sueltas de techos y toldos cayendo en charcos y en lata, y un hilo de
    agua lejano por una canaleta. Bucle sin costura: cada gota se coloca de forma circular."""
    r = rng("drips")
    seconds = 12.0
    n = int(SR * seconds)
    out = np.zeros(n)

    def drop(freq: float, dur: float) -> np.ndarray:
        # la gota en el agua: un "plic" que sube de tono (la burbuja que se cierra) y se apaga rápido
        t = t_axis(dur)
        sweep = freq * (1.0 + 0.9 * (1.0 - np.exp(-t / 0.012)))
        body = np.sin(TAU * np.cumsum(sweep) / SR) * np.exp(-t / (dur * 0.22))
        click = hp(r.standard_normal(len(t)), 3000) * np.exp(-t / 0.0015) * 0.25
        return fade_edges(body + click, 0.0005, 0.01)

    for _ in range(46):
        at = int(r.uniform(0, seconds) * SR)
        if r.random() < 0.8:  # en charco
            snip = drop(r.uniform(700, 1700), r.uniform(0.05, 0.11)) * r.uniform(0.2, 1.0)
        else:  # en lata o en el toldo: más seco y más agudo
            snip = bp(r.standard_normal(int(SR * 0.03)), 2500, 7000) * np.exp(-t_axis(0.03) / 0.004) * r.uniform(0.2, 0.6)
        idx = (at + np.arange(len(snip))) % n
        out[idx] += snip
    trickle = am_loop(bp(noise(seconds, r), 900, 3200), seconds, 0.5, 0.5, r) * 0.035  # canaleta a lo lejos
    return lp(out, 9000) + trickle


@sfx
def industrial_hum():
    r = rng("industrial_hum")
    seconds = 4.0
    base = harmonic_loop(50.0, seconds, [1.0, 0.7, 0.3, 0.25, 0.1], r)
    beat = np.sin(TAU * 51.5 * t_axis(seconds) * 1.0)  # batido lento
    beat = np.sin(TAU * round(51.5 * seconds) / seconds * t_axis(seconds)) * 0.4
    air = am_loop(bp(noise(seconds, r), 300, 1200), seconds, 0.5, 0.4, r) * 0.3
    return lp(base + beat, 700) + air


@sfx
def city_night():
    r = rng("city_night")
    seconds = 14.0
    n = int(SR * seconds)
    low = lp(noise(seconds, r), 160) * 1.2
    wind = am_loop(bp(noise(seconds, r), 250, 900), seconds, 0.3, 0.6, r) * 0.5
    out = low + wind
    for _ in range(5):  # autos lejanos que pasan
        dur = r.uniform(1.8, 3.2)
        at = r.uniform(0, seconds - dur - 0.2)
        k = int(SR * dur)
        pas = bp(noise(dur, r), 200, 1100) * np.sin(np.linspace(0, np.pi, k)) ** 2
        place(out, pas, at, 0.35)
    # costura: mezcla circular
    return crossfade_loop(np.concatenate([out, out[: int(SR * 0.5)]]), 0.5)[:n]


@sfx
def room_tone():
    r = rng("room_tone")
    seconds = 8.0
    hum = harmonic_loop(60.0, seconds, [0.5, 0.2, 0.1], r)
    air = lp(noise(seconds, r), 300) * 0.9
    hiss = am_loop(bp(noise(seconds, r), 2000, 5000), seconds, 0.25, 0.4, r) * 0.08
    return hum * 0.25 + air + hiss


@sfx
def elevator_ding():
    return fade_edges(bell(1568, 1.6, 0.9, partials=(1.0, 2.0, 3.0), amps=(1.0, 0.25, 0.1)), 0.002, 0.2)


@sfx
def elevator_doors():
    r = rng("elevator_doors")
    seconds = 1.6
    t = t_axis(seconds)
    motor = np.sin(TAU * np.cumsum(150 + 120 * np.sin(np.pi * t / seconds)) / SR) * 0.3 * np.sin(np.pi * t / seconds)
    slide = bp(noise(seconds, r), 400, 3000) * np.sin(np.pi * t / seconds) * 0.3
    clunk = np.sin(TAU * 110 * t) * np.exp(-(t - 1.35).clip(0) / 0.04) * (t > 1.35)
    return fade_edges(motor + slide + clunk * 0.9, 0.01, 0.1)


@sfx
def elevator_ride():
    r = rng("elevator_ride")
    seconds = 2.6
    t = t_axis(seconds)
    env = np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 0.6
    hum = (np.sin(TAU * 62 * t) + 0.5 * np.sin(TAU * 124 * t)) * 0.5
    air = lp(noise(seconds, r), 400) * 0.8
    return fade_edges((hum + air) * env, 0.05, 0.3)


@sfx
def glass_door():
    r = rng("glass_door")
    seconds = 0.9
    t = t_axis(seconds)
    swish = bp(noise(seconds, r), 500, 2500) * np.sin(np.pi * np.clip(t / 0.5, 0, 1)) * (t < 0.5) * 0.4
    latch = hp(noise(seconds, r), 1500) * np.exp(-(t - 0.55).clip(0) / 0.015) * (t > 0.55)
    thunk = np.sin(TAU * 130 * t) * np.exp(-(t - 0.55).clip(0) / 0.05) * (t > 0.55)
    return fade_edges(swish + latch * 0.6 + thunk * 0.8, 0.005, 0.1)


@sfx
def door_slam():
    r = rng("door_slam")
    seconds = 1.2
    t = t_axis(seconds)
    bang = np.sin(TAU * np.cumsum(60 + 80 * np.exp(-t / 0.03)) / SR) * np.exp(-t / 0.12)
    wood = bp(noise(seconds, r), 200, 2200) * np.exp(-t / 0.06)
    rattle = bp(noise(seconds, r), 800, 3000) * np.exp(-(t - 0.1).clip(0) / 0.2) * (t > 0.05) * 0.3
    return fade_edges(reverb(bang * 1.2 + wood * 0.8 + rattle, r, 0.6, 0.2)[: len(t)], 0.001, 0.2)


@sfx
def helmet_thud():
    r = rng("helmet_thud")
    t = t_axis(0.5)
    body = np.sin(TAU * 130 * t) * np.exp(-t / 0.05)
    plastic = bp(noise(0.5, r), 600, 2500) * np.exp(-t / 0.04)
    rattle = bp(noise(0.5, r), 1200, 3500) * np.exp(-(t - 0.07).clip(0) / 0.08) * (t > 0.06) * 0.4
    return fade_edges(body + plastic * 0.6 + rattle, 0.001, 0.08)


@sfx
def marker_squeak():
    r = rng("marker_squeak")
    seconds = 0.5
    t = t_axis(seconds)
    freq = 2600 + 500 * np.sin(TAU * 7 * t) + 400 * np.sin(TAU * 2 * t)
    squeak = np.sin(TAU * np.cumsum(freq) / SR)
    scratch = bp(noise(seconds, r), 1200, 5000) * 0.5
    env = np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 0.7
    return fade_edges((squeak * 0.25 + scratch * 0.55) * env, 0.01, 0.05)


@sfx
def ping_ok():
    return fade_edges(bell(1175, 1.3, 0.6, partials=(1.0, 2.0, 3.0, 4.2), amps=(1.0, 0.3, 0.15, 0.08)), 0.002, 0.15)


@sfx
def swipe_off():
    r = rng("swipe_off")
    n = int(SR * 0.45)
    x = bp(noise(0.45, r), 400, 3500) * np.linspace(1, 0, n) ** 1.5
    return fade_edges(x, 0.003, 0.05)


@sfx
def chime_pareto():
    out = np.zeros(int(SR * 3.0))
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        place(out, bell(f, 2.4, 1.1, amps=(1.0, 0.2, 0.1, 0.05)), 0.12 * i, 0.7)
    return fade_edges(out, 0.003, 0.4)


@sfx
def cloth_rustle():
    r = rng("cloth_rustle")
    seconds = 0.7
    n = int(SR * seconds)
    x = bp(noise(seconds, r), 1500, 6000)
    env = np.abs(lp(noise(seconds, r), 25)) * np.sin(np.pi * np.linspace(0, 1, n)) ** 0.8
    return fade_edges(x * norm(env), 0.01, 0.08)


@sfx
def stamp_thud():
    r = rng("stamp_thud")
    t = t_axis(0.45)
    thud = np.sin(TAU * 95 * t) * np.exp(-t / 0.06)
    paper = bp(noise(0.45, r), 800, 3500) * np.exp(-t / 0.03) * 0.6
    return fade_edges(thud + paper, 0.001, 0.08)


@sfx
def paper_rustle():
    r = rng("paper_rustle")
    seconds = 0.9
    n = int(SR * seconds)
    x = bp(noise(seconds, r), 2000, 7000)
    gate = (np.abs(lp(noise(seconds, r), 40)) > 0.5 * np.std(lp(noise(seconds, r), 40))).astype(float)
    gate = lp(gate, 60)
    return fade_edges(x * gate * np.sin(np.pi * np.linspace(0, 1, n)) ** 0.5, 0.01, 0.1)


@sfx
def lights_on():
    r = rng("lights_on")
    seconds = 3.6
    t = t_axis(seconds)
    out = np.zeros(len(t))
    at = 0.0
    gap = 0.38
    while at < seconds - 0.6:
        tt = t_axis(0.25)
        thunk = np.sin(TAU * 105 * tt) * np.exp(-tt / 0.05) + hp(noise(0.25, r), 1500) * np.exp(-tt / 0.01) * 0.7
        place(out, thunk, at, 0.8)
        at += gap
        gap = max(gap * 0.86, 0.1)
    rise = np.linspace(0, 1, len(t)) ** 1.5
    hum = (np.sin(TAU * 100 * t) + 0.4 * np.sin(TAU * 200 * t)) * rise * 0.25
    buzz = am_loop(bp(noise(seconds, r), 800, 3500), seconds, 60.0, 0.9, r) * rise * 0.15
    return fade_edges(out + hum + buzz, 0.01, 0.4)


@sfx
def lights_off():
    r = rng("lights_off")
    seconds = 3.6
    t = t_axis(seconds)
    out = np.zeros(len(t))
    at = 0.05
    gap = 0.1
    while at < seconds - 0.6:
        tt = t_axis(0.25)
        thunk = np.sin(TAU * 100 * tt) * np.exp(-tt / 0.05) + hp(noise(0.25, r), 1500) * np.exp(-tt / 0.01) * 0.7
        place(out, thunk, at, 0.8)
        at += gap
        gap = min(gap * 1.16, 0.55)
    fall = np.linspace(1, 0, len(t)) ** 1.5
    hum = (np.sin(TAU * 100 * t) + 0.4 * np.sin(TAU * 200 * t)) * fall * 0.25
    return fade_edges(out + hum, 0.01, 0.4)


@sfx
def bird_1():
    t = t_axis(0.5)
    out = np.zeros(len(t))
    for i in range(3):
        tt = t_axis(0.1)
        f = 3200 + 900 * np.sin(TAU * 18 * tt) - 1500 * tt / 0.1
        chirp = np.sin(TAU * np.cumsum(f) / SR) * np.sin(np.pi * tt / 0.1) ** 2
        place(out, chirp, 0.14 * i, 0.7 - 0.15 * i)
    return fade_edges(out * 0.6, 0.002, 0.05)


@sfx
def bird_2():
    t = t_axis(0.7)
    out = np.zeros(len(t))
    for i in range(5):
        tt = t_axis(0.07)
        f = 2400 + 2200 * tt / 0.07 * (1 if i % 2 == 0 else -0.6)
        place(out, np.sin(TAU * np.cumsum(f) / SR) * np.sin(np.pi * tt / 0.07), 0.1 * i, 0.6)
    return fade_edges(out * 0.6, 0.002, 0.05)


@sfx
def wind_dawn():
    r = rng("wind_dawn")
    seconds = 10.0
    x = bp(noise(seconds, r), 200, 1200)
    x = am_loop(x, seconds, 0.2, 0.7, r)
    return x + lp(noise(seconds, r), 120) * 0.8


@sfx
def wiper():
    r = rng("wiper")
    seconds = 0.75
    t = t_axis(seconds)
    n = len(t)
    swish = bp(noise(seconds, r), 700, 3200) * np.sin(np.pi * np.linspace(0, 1, n)) ** 1.2
    motor = np.sin(TAU * np.cumsum(120 + 40 * np.sin(np.pi * np.linspace(0, 1, n))) / SR) * 0.12
    squeak = np.sin(TAU * np.cumsum(1900 + 500 * np.sin(TAU * 9 * t)) / SR) * 0.07 * np.sin(np.pi * np.linspace(0, 1, n)) ** 3
    return fade_edges(swish * 0.5 + motor + squeak, 0.02, 0.05)


@sfx
def skip_charge():
    r = rng("skip_charge")
    seconds = 0.8
    n = int(SR * seconds)
    freq = np.linspace(180, 1100, n)
    tone = np.sin(TAU * np.cumsum(freq) / SR) * np.linspace(0.1, 0.7, n)
    air = bp(noise(seconds, r), 600, 4000) * np.linspace(0.0, 0.4, n)
    return fade_edges(tone * 0.4 + air, 0.02, 0.02)


@sfx
def skip_done():
    t = t_axis(0.2)
    return fade_edges(np.sin(TAU * 1100 * t) * np.exp(-t / 0.05) + np.sin(TAU * 1650 * t) * np.exp(-t / 0.05) * 0.5, 0.002, 0.04)


@sfx
def bell_toll():
    r = rng("bell_toll")
    x = bell(196, 3.5, 2.4, partials=(1.0, 2.0, 2.4, 3.0, 4.07, 5.4), amps=(1.0, 0.7, 0.5, 0.4, 0.25, 0.15))
    return fade_edges(reverb(x, r, 1.2, 0.2)[: len(x)], 0.003, 0.4)


@sfx
def alarm_warn():
    out = np.zeros(int(SR * 0.8))
    t = t_axis(0.1)
    beep = np.sign(np.sin(TAU * 1760 * t)) * 0.6 * np.minimum(np.arange(len(t)) / 80, 1) * np.minimum((len(t) - np.arange(len(t))) / 80, 1)
    for at in (0.0, 0.16, 0.5, 0.66):
        place(out, lp(beep, 6000), at)
    return out


@sfx
def thermo_up():
    t = t_axis(0.35)
    return fade_edges(np.sin(TAU * np.cumsum(np.linspace(400, 800, len(t))) / SR) * np.exp(-t / 0.15) * 0.8, 0.003, 0.05)


@sfx
def thermo_down():
    t = t_axis(0.35)
    return fade_edges(np.sin(TAU * np.cumsum(np.linspace(700, 330, len(t))) / SR) * np.exp(-t / 0.15) * 0.8, 0.003, 0.05)


@sfx
def reveal_whoosh():
    r = rng("reveal_whoosh")
    n = int(SR * 0.8)
    t = t_axis(0.8)
    x = bp(noise(0.8, r), 300, 5000) * (np.linspace(0, 1, n) ** 2) * np.exp(-(t - 0.7).clip(0) / 0.08)
    ping = bell(880, 0.8, 0.3, amps=(1.0, 0.2, 0.1, 0.05)) * 0.25
    out = x * 0.6
    place(out, ping[: int(SR * 0.55)], 0.25)
    return fade_edges(out, 0.005, 0.1)


# ---------- principal ----------

def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", help="solo los efectos cuyo nombre empiece con esto")
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--force", action="store_true", help="también los que ya salen de ElevenLabs o están silenciados")
    args = parser.parse_args()
    if args.list:
        print("\n".join(sorted(EFFECTS)))
        return
    # los que ya salen de ElevenLabs (Tools/generate_sfx.py, lista en assets/audio/sfx/_ai.json) o quedaron silenciados no se tocan
    protected = set()
    manifest = OUT / "_ai.json"
    if manifest.exists():
        import json
        protected |= set(json.loads(manifest.read_text(encoding="utf-8")))
    prompts = OUT.parent.parent.parent / "Tools" / "sfx_prompts.json"
    if prompts.exists():
        import json
        protected |= set(json.loads(prompts.read_text(encoding="utf-8")).get("silenced", []))
    names = [n for n in EFFECTS if (not args.only or n.startswith(args.only)) and (n not in protected or args.force)]
    total = 0
    for name in names:
        x = EFFECTS[name]()
        save(name, x)
        size = (OUT / f"{name}.wav").stat().st_size
        total += size
        print(f"{name:20s} {len(x) / SR:5.2f} s  {size / 1024:7.0f} KB")
    print(f"{len(names)} efectos, {total / 1024 / 1024:.1f} MB en {OUT}")


if __name__ == "__main__":
    main()
