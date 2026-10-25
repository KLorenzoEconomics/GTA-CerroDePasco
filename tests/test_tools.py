#!/usr/bin/env python3
"""Pruebas de las herramientas en Python: Tools/trim_audio.py, dev/estimate_runtime.py y el registro de voces de
Tools/generate_voices.py (manifest con la huella del texto).

No necesitan ffmpeg ni Godot: el ejecutor de ffmpeg se reemplaza por uno falso que anota el comando.
Ejecutar:  python -m unittest discover -s tests -p "test_*.py"
"""
import contextlib
import importlib.util
import io
import json
import struct
import sys
import tempfile
import unittest
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load_module(name: str, relative: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / relative)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module  # los dataclasses del módulo lo necesitan registrado
    spec.loader.exec_module(module)
    return module


trim = load_module("trim_audio", "Tools/trim_audio.py")
est = load_module("estimate_runtime", "dev/estimate_runtime.py")
voices = load_module("generate_voices", "Tools/generate_voices.py")
try:
    import PIL  # noqa: F401  (los carteles se generan con Pillow)
    signs_mod = load_module("make_signs", "Tools/make_signs.py")
except ImportError:  # sin Pillow se omiten las pruebas de los carteles
    signs_mod = None


def write_pcm_wav(path: Path, seconds: float, rate: int = 16000) -> None:
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(b"\x00\x00" * int(rate * seconds))


class FakeResult:
    def __init__(self, returncode=0, stdout="", stderr=""):
        self.returncode, self.stdout, self.stderr = returncode, stdout, stderr


class TrimAudioTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory(dir=ROOT)
        self.tmp = Path(self._tmp.name)
        self.source = self.tmp / "tema.mp3"
        self.source.write_bytes(b"audio")
        self.ffmpeg = self.tmp / "ffmpeg.exe"
        self.ffmpeg.write_bytes(b"")

    def tearDown(self):
        self._tmp.cleanup()

    # ---- tiempos
    def test_parse_time_formats(self):
        self.assertEqual(trim.parse_time("12.5"), 12.5)
        self.assertEqual(trim.parse_time("1:05.5"), 65.5)
        self.assertEqual(trim.parse_time("01:02:03"), 3723.0)
        for bad in ("", "abc", "1:xx"):
            with self.assertRaises(trim.TrimError):
                trim.parse_time(bad)

    def test_plan_validations(self):
        ok = trim.plan(10, 40, None, 2, 3, None)
        self.assertEqual((ok["start"], ok["end"], ok["length"]), (10, 40, 30))
        self.assertEqual(trim.plan(10, None, 25, 0, 0, None)["end"], 35)  # --duration
        self.assertEqual(trim.plan(5, None, None, 0, 0, 60)["end"], 60)    # hasta el final del archivo
        self.assertEqual(trim.plan(5, 90, None, 0, 0, 60)["end"], 60)      # pasarse del final se recorta
        for args in [(-1, 10, None, 0, 0, None), (10, 10, None, 0, 0, None), (10, 5, None, 0, 0, None),
                     (0, 10, None, 6, 6, None), (0, 10, 5, 0, 0, None), (0, None, None, 0, 0, None),
                     (70, None, None, 0, 0, 60), (0, 10, None, -1, 0, None)]:
            with self.assertRaises(trim.TrimError, msg=str(args)):
                trim.plan(*args)

    # ---- comando de ffmpeg
    def test_build_command_has_trim_fades_and_ogg(self):
        tramo = trim.plan(12.5, 48.0, None, 1.0, 3.0, None)
        cmd = trim.build_command("ffmpeg", Path("in.mp3"), Path("out.ogg"), tramo)
        joined = " ".join(cmd)
        self.assertIn("-ss 12.500 -t 35.500 -i in.mp3", joined)  # búsqueda rápida: -ss y -t antes de -i
        self.assertIn("afade=t=in:st=0:d=1.000", joined)
        self.assertIn("afade=t=out:st=32.500:d=3.000", joined)  # empieza 3 s antes del final del tramo
        self.assertIn("-c:a libvorbis -q:a 5", joined)
        self.assertEqual(cmd[-1], "out.ogg")
        self.assertIn("-vn", cmd)

    def test_build_command_options(self):
        tramo = trim.plan(0, 10, None, 0, 0, None)
        plain = trim.build_command("ffmpeg", Path("a.wav"), Path("b.ogg"), tramo)
        self.assertNotIn("-af", plain)
        tuned = trim.build_command("ffmpeg", Path("a.wav"), Path("b.ogg"), tramo, quality=7, gain_db=-3,
                                   sample_rate=44100, mono=True)
        self.assertIn("volume=-3dB", tuned[tuned.index("-af") + 1])
        self.assertEqual(tuned[tuned.index("-ar") + 1], "44100")
        self.assertEqual(tuned[tuned.index("-ac") + 1], "1")
        self.assertEqual(tuned[tuned.index("-q:a") + 1], "7")

    # ---- línea de comandos con un ffmpeg falso
    def run_main(self, args):
        calls = []

        def fake_run(cmd, **kwargs):
            calls.append(cmd)
            if Path(cmd[0]).name.startswith("ffprobe"):
                return FakeResult(stdout="30.0\n")
            Path(cmd[-1]).write_bytes(b"ogg")  # ffmpeg "crea" la salida
            return FakeResult()

        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = trim.main(args, run=fake_run)
        return code, calls, out.getvalue(), err.getvalue()

    def test_main_trims_to_ogg(self):
        dest = self.tmp / "salida" / "intro.ogg"
        code, calls, out, _ = self.run_main([str(self.source), "--start", "0:10", "--end", "0:20", "--fade-in", "1",
                                             "--fade-out", "2", "-o", str(dest), "--ffmpeg", str(self.ffmpeg)])
        self.assertEqual(code, 0)
        self.assertEqual(len(calls), 1)
        self.assertEqual(calls[0][calls[0].index("-t") + 1], "10.000")
        self.assertTrue(dest.exists())
        self.assertIn("listo", out)

    def test_main_refuses_to_overwrite_without_force(self):
        dest = self.tmp / "ya.ogg"
        dest.write_bytes(b"x")
        args = [str(self.source), "--end", "5", "-o", str(dest), "--ffmpeg", str(self.ffmpeg)]
        code, calls, _, err = self.run_main(args)
        self.assertEqual(code, 2)
        self.assertEqual(calls, [])
        self.assertIn("--force", err)
        self.assertEqual(self.run_main(args + ["--force"])[0], 0)

    def test_main_dry_run_runs_nothing(self):
        dest = self.tmp / "no_debe_existir.ogg"
        code, calls, out, _ = self.run_main([str(self.source), "--end", "5", "-o", str(dest), "--dry-run",
                                             "--ffmpeg", str(self.ffmpeg)])
        self.assertEqual(code, 0)
        self.assertEqual(calls, [])
        self.assertFalse(dest.exists())
        self.assertIn("libvorbis", out)

    def test_main_uses_ffprobe_when_no_end(self):
        probe = self.tmp / "ffprobe.exe"
        probe.write_bytes(b"")
        dest = self.tmp / "hasta_el_final.ogg"
        code, calls, _, _ = self.run_main([str(self.source), "--start", "10", "--fade-out", "4", "-o", str(dest),
                                           "--ffmpeg", str(self.ffmpeg)])
        self.assertEqual(code, 0)
        self.assertEqual(len(calls), 2)  # ffprobe para la duración y ffmpeg para recortar
        cmd = calls[1]
        self.assertEqual(cmd[cmd.index("-t") + 1], "20.000")  # 30 s de archivo - 10 s de inicio
        self.assertIn("afade=t=out:st=16.000:d=4.000", cmd[cmd.index("-af") + 1])

    def test_main_errors_are_reported_not_raised(self):
        base = ["--ffmpeg", str(self.ffmpeg)]
        cases = [
            [str(self.tmp / "no_existe.mp3"), "--end", "5"] + base,                       # entrada inexistente
            [str(self.source), "--end", "5", "-o", str(self.tmp / "x.mp3")] + base,       # la salida debe ser .ogg
            [str(self.source), "--end", "5", "--start", "9"] + base,                      # final antes del inicio
            [str(self.source), "--end", "5", "--ffmpeg", str(self.tmp / "no_hay_ffmpeg")],  # ffmpeg inexistente
            [str(self.source), "--end", "5", "--quality", "99"] + base,
        ]
        for args in cases:
            code, calls, _, err = self.run_main(args + ["-o", str(self.tmp / "s.ogg")] if "-o" not in args else args)
            self.assertEqual(code, 2, msg=str(args))
            self.assertEqual(calls, [], msg=str(args))
            self.assertIn("error", err)


AGARRESE_TEXT = json.loads((ROOT / "Content" / "Data" / "Dialogues.json").read_text(encoding="utf-8"))["nodes"]["TAXI_AGARRESE"]["lines"][0]["text"]


class EstimateRuntimeTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory(dir=ROOT)
        self.tmp = Path(self._tmp.name)

    def tearDown(self):
        self._tmp.cleanup()

    def scene(self, scenes, key):
        return next(s for s in scenes if s.key == key)

    # ---- duración de los .wav
    def test_wav_seconds_reads_pcm(self):
        path = self.tmp / "a.wav"
        write_pcm_wav(path, 2.5)
        self.assertAlmostEqual(est.wav_seconds(path), 2.5, places=3)

    def test_wav_seconds_reads_float_and_truncated_files(self):
        rate, frames = 24000, 24000 * 3
        data = b"\x00\x00\x00\x00" * frames
        header = b"RIFF" + struct.pack("<I", 36 + len(data)) + b"WAVE"
        fmt = b"fmt " + struct.pack("<IHHIIHH", 16, 3, 1, rate, rate * 4, 4, 32)  # float de 32 bits
        path = self.tmp / "f.wav"
        path.write_bytes(header + fmt + b"data" + struct.pack("<I", len(data)) + data)
        self.assertAlmostEqual(est.wav_seconds(path), 3.0, places=3)
        cut = self.tmp / "cut.wav"  # la cabecera dice más de lo que hay (descarga cortada)
        cut.write_bytes(header + fmt + b"data" + struct.pack("<I", len(data) * 2) + data)
        self.assertAlmostEqual(est.wav_seconds(cut), 3.0, places=3)

    def test_wav_seconds_rejects_garbage(self):
        bad = self.tmp / "bad.wav"
        bad.write_bytes(b"esto no es un wav")
        self.assertIsNone(est.wav_seconds(bad))
        self.assertIsNone(est.wav_seconds(self.tmp / "no_existe.wav"))

    def test_estimate_words_matches_the_game(self):
        self.assertEqual(est.estimate_words("uno dos tres"), 2.0)            # mínimo 2 s
        self.assertAlmostEqual(est.estimate_words("a b c d e f g h i j"), 3.8)  # 10 palabras x 0.38

    # ---- por escena
    def test_scenes_are_listed_in_play_order(self):
        scenes, _, _ = est.estimate(ROOT, vo_dirs=[])
        self.assertEqual([s.key for s in scenes], ["intro", "terminal", "taxi", "paragsha", "sala", "epilogo", "creditos"])
        for s in scenes:
            self.assertGreater(s.total, 0.0, msg=s.key)
            self.assertAlmostEqual(s.total, sum(s.by_kind(k) for k in est.KINDS))
        labels = " ".join(i.label for s in scenes for i in s.items)
        self.assertNotIn("TAXI_LLAMADA_WILMER", labels)   # ese nodo ya no existe
        self.assertNotIn("TAXI_VOLQUETE", labels)         # ni el paso elevado con el volquete
        self.assertIn("TAXI_AGARRESE", labels)

    def test_route_length_comes_from_route_builder(self):
        length = est.route_length(ROOT / "scripts" / "route_builder.gd")
        self.assertIsNotNone(length)
        self.assertTrue(300.0 < length < 420.0, msg=length)
        project = est.Project(ROOT, vo_dirs=[])
        self.assertAlmostEqual(project.route_length, length)
        # a velocidad normal la ruta no pasa de MAX_DRIVE_SECONDS (20 s)
        self.assertLessEqual(project.route_length / project.normal_speed, project.max_drive_seconds)

    def test_taxi_is_driven_start_to_finish_without_cinematics(self):
        scenes, project, _ = est.estimate(ROOT, vo_dirs=[])
        taxi = self.scene(scenes, "taxi")
        labels = [i.label for i in taxi.items]
        self.assertTrue(any(l.startswith("manejar la ruta") for l in labels), msg=labels)
        self.assertTrue(any("frena solo" in l for l in labels), msg=labels)
        self.assertFalse(any("reincorpora" in l or "paso elevado" in l or "volquete" in l.lower() for l in labels), msg=labels)
        driving = sum(i.seconds for i in taxi.items if i.kind == "juego")
        self.assertLessEqual(driving, project.max_drive_seconds + 1.0)  # manejar + el frenado final
        self.assertEqual(taxi.by_kind("cine") <= 1.0, True)  # solo la espera inicial: nada de cinemática en medio

    def test_stakes_panel_appears_before_the_decision_timer_starts(self):
        scenes, project, _ = est.estimate(ROOT, vo_dirs=[])
        sala = self.scene(scenes, "sala")
        panel = next(i for i in sala.items if i.label.startswith("SALA_D1: panel"))
        reading = est.Estimator(project).p.nodes["SALA_D1"]["stakes"]["seconds"]
        self.assertAlmostEqual(panel.seconds, project.panel_appear + reading)

    def test_true_ending_has_no_wilmer_lines(self):
        _, project, _ = est.estimate(ROOT, vo_dirs=[])
        speakers = [line["speaker"] for line in project.nodes["END_VERDADERO_ADIOS"]["lines"]]
        self.assertNotIn("WILMER", speakers)

    def test_real_wav_replaces_the_estimate(self):
        base, _, _ = est.estimate(ROOT, vo_dirs=[])
        write_pcm_wav(self.tmp / "TAXI_AGARRESE_01.wav", 9.0)
        real, _, _ = est.estimate(ROOT, vo_dirs=[self.tmp])
        taxi_base, taxi_real = self.scene(base, "taxi"), self.scene(real, "taxi")
        # la línea se estima por palabras (0.38 s cada una, mínimo 2 s) y el audio dura 9.0 s
        estimated = max(2.0, len(AGARRESE_TEXT.split()) * 0.38)
        self.assertAlmostEqual(taxi_real.by_kind("voz") - taxi_base.by_kind("voz"), 9.0 - estimated, places=2)
        self.assertEqual((taxi_base.lines_real, taxi_real.lines_real), (0, 1))
        self.assertAlmostEqual(taxi_real.total - taxi_base.total, 9.0 - estimated, places=2)
        for key in ("intro", "terminal", "sala"):  # las demás escenas no cambian
            self.assertAlmostEqual(self.scene(real, key).total, self.scene(base, key).total)

    def test_voice_of_another_text_is_ignored(self):
        """Si el guion cambió después de generar la voz (manifest con otra huella) el juego no la reproduce: tampoco se cuenta."""
        write_pcm_wav(self.tmp / "TAXI_AGARRESE_01.wav", 9.0)
        (self.tmp / "manifest.json").write_text('{"TAXI_AGARRESE_01": "000000000000"}', encoding="utf-8")
        stale, _, _ = est.estimate(ROOT, vo_dirs=[self.tmp])
        self.assertEqual(self.scene(stale, "taxi").lines_real, 0)
        text = AGARRESE_TEXT
        (self.tmp / "manifest.json").write_text('{"TAXI_AGARRESE_01": "%s"}' % voices.text_hash(text), encoding="utf-8")
        fresh, _, _ = est.estimate(ROOT, vo_dirs=[self.tmp])
        self.assertEqual(self.scene(fresh, "taxi").lines_real, 1)

    def test_mission_clock_arrival_is_reported(self):
        scenes, project, _ = est.estimate(ROOT, vo_dirs=[])
        text = est.render(scenes, project, "VERDADERO")
        self.assertIn("Reloj de la misión", text)
        clock = sum(s.clock_seconds() for s in scenes)
        self.assertGreater(clock, 60.0)
        arrival = est.CLOCK_START_MIN + clock * est.CLOCK_SCALE / 60.0
        self.assertTrue(est.CLOCK_START_MIN < arrival < est.CLOCK_DEADLINE_MIN, msg=arrival)  # la ruta dorada llega a tiempo
        self.assertEqual(est.format_clock(21 * 60 + 20), "9:20 p.m.")

    def test_intro_follows_intro_timings(self):
        project = est.Project(ROOT, vo_dirs=[])
        before = self.scene(est.Estimator(project).run(), "intro").total
        project.timings["black_hold"] = project.t("black_hold", 1.0) + 10.0
        after = self.scene(est.Estimator(project).run(), "intro").total
        self.assertAlmostEqual(after - before, 10.0, places=3)

    def test_overlapping_voice_in_the_drive_is_not_double_counted(self):
        scenes, _, _ = est.estimate(ROOT, vo_dirs=[])
        taxi = self.scene(scenes, "taxi")
        parallel = [i for i in taxi.items if not i.counted]
        self.assertGreaterEqual(len(parallel), 3)  # chicha, castillo, tráfico y QTE suenan mientras se maneja
        self.assertTrue(all(i.kind == "voz" for i in parallel))

    def test_cli_prints_every_scene(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(est.main(["--verbose"]), 0)
        text = out.getvalue()
        for name in ("Intro", "Terminal", "Taxi", "Paragsha", "Sala", "Amanecer", "Créditos", "acum."):
            self.assertIn(name, text)


class VoiceManifestTests(unittest.TestCase):
    """Tools/generate_voices.py: la voz de una línea se da por buena solo si se generó con su texto actual."""

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory(dir=ROOT)
        self.tmp = Path(self._tmp.name)

    def tearDown(self):
        self._tmp.cleanup()

    def test_hash_matches_what_the_game_computes(self):
        # DialogueManager.text_hash: sha1 del UTF-8, 12 caracteres (la prueba de Godot lo comprueba del otro lado)
        import hashlib
        self.assertEqual(voices.text_hash("¡Miércoles!"), hashlib.sha1("¡Miércoles!".encode("utf-8")).hexdigest()[:12])
        self.assertEqual(len(voices.text_hash("x")), 12)

    def test_line_status(self):
        manifest = {"A": voices.text_hash("hola"), "B": voices.text_hash("antes")}
        write_pcm_wav(self.tmp / "A.wav", 0.2)
        write_pcm_wav(self.tmp / "B.wav", 0.2)
        write_pcm_wav(self.tmp / "C.wav", 0.2)
        self.assertEqual(voices.line_status(self.tmp, manifest, "A", "hola"), "ok")
        self.assertEqual(voices.line_status(self.tmp, manifest, "B", "ahora dice otra cosa"), "stale")
        self.assertEqual(voices.line_status(self.tmp, manifest, "C", "sin registro"), "unknown")
        self.assertEqual(voices.line_status(self.tmp, manifest, "D", "sin archivo"), "missing")

    def test_manifest_round_trip(self):
        voices.save_manifest(self.tmp, {"Z": "abc", "A": "def"})
        self.assertEqual(voices.load_manifest(self.tmp), {"A": "def", "Z": "abc"})
        self.assertEqual(voices.load_manifest(self.tmp / "no_existe"), {})

    def test_audit_flags_changed_texts(self):
        dialogues = self.tmp / "d.json"
        dialogues.write_text('{"nodes": {"N": {"lines": [{"id": "L1", "speaker": "NASH", "text": "nuevo texto"}]}}}', encoding="utf-8")
        out_dir = self.tmp / "VO"
        out_dir.mkdir()
        write_pcm_wav(out_dir / "L1.wav", 0.2)
        voices.save_manifest(out_dir, {"L1": voices.text_hash("texto viejo")})
        buffer = io.StringIO()
        with contextlib.redirect_stdout(buffer), contextlib.suppress(SystemExit):
            code = voices.main_with_args(["--dialogues", str(dialogues), "--out", str(out_dir), "--audit"])
        self.assertEqual(code, 1)  # hay una voz vieja
        self.assertIn("stale", buffer.getvalue())
        # --adopt da por buenas las voces sin registro, pero no las viejas
        voices.save_manifest(out_dir, {})
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(voices.main_with_args(["--dialogues", str(dialogues), "--out", str(out_dir), "--adopt"]), 0)
        self.assertEqual(voices.load_manifest(out_dir), {"L1": voices.text_hash("nuevo texto")})


@unittest.skipIf(signs_mod is None, "falta Pillow")
class ProtestSignTests(unittest.TestCase):
    """Tools/make_signs.py: carteles de cartón con letra irregular, secos y mojados."""

    EXPECTED = ["8 % O PARAMOS", "SIN MINEROS NO HAY MINA", "NUESTROS PULMONES NO SON GRATIS", "RESPETO AL MINERO",
                "¡JUSTICIA SALARIAL!"]

    def luma(self, image):
        small = image.convert("RGBA").resize((64, 48))
        px = [p for p in small.getdata() if p[3] > 200]
        return sum(0.299 * r + 0.587 * g + 0.114 * b for r, g, b, _ in px) / len(px)

    def test_texts_come_from_the_json(self):
        import json
        data = json.loads((ROOT / "Content" / "Data" / "Dialogues.json").read_text(encoding="utf-8"))
        self.assertEqual([s["text"] for s in data["protestSigns"]], self.EXPECTED)
        self.assertEqual(len({s["id"] for s in data["protestSigns"]}), 5)

    def test_sign_is_cardboard_with_a_torn_edge(self):
        dry, wet = signs_mod.make_sign("PRUEBA", "RESPETO AL MINERO", 3)
        for image in (dry, wet):
            self.assertEqual(image.size, (512, 384))
            self.assertEqual(image.mode, "RGBA")
            alpha = image.getchannel("A")
            clear = sum(1 for a in alpha.getdata() if a < 40)
            self.assertTrue(0.01 < clear / (512 * 384) < 0.25, msg=clear)  # borde roto y esquina arrancada

    def test_wet_sign_is_darker_than_the_dry_one(self):
        dry, wet = signs_mod.make_sign("PRUEBA", "RESPETO AL MINERO", 3)
        self.assertLess(self.luma(wet), self.luma(dry) * 0.88)

    def test_letters_are_irregular_and_signs_are_reproducible(self):
        a1, _ = signs_mod.make_sign("A", "¡JUSTICIA SALARIAL!", 4)
        a2, _ = signs_mod.make_sign("A", "¡JUSTICIA SALARIAL!", 4)
        b, _ = signs_mod.make_sign("B", "¡JUSTICIA SALARIAL!", 4)  # mismo texto, otra "mano": distinto
        self.assertTrue(a1.tobytes() == a2.tobytes(), msg="el mismo cartel debe salir igual en cada corrida")
        self.assertFalse(a1.tobytes() == b.tobytes(), msg="otro cartel debe salir distinto")
        # cada letra tiene su propia inclinación y altura: los renglones no son una fila recta de píxeles
        rng = signs_mod.random.Random("cartel-A")
        layer = signs_mod.marker_text("¡JUSTICIA SALARIAL!", 4, rng)
        bbox = layer.getchannel("A").getbbox()
        self.assertIsNotNone(bbox)
        self.assertGreater(bbox[3] - bbox[1], 60)

    def test_all_signs_are_generated_and_committed(self):
        import json
        data = json.loads((ROOT / "Content" / "Data" / "Dialogues.json").read_text(encoding="utf-8"))
        for sign in data["protestSigns"]:
            for suffix in ("", "_WET"):
                self.assertTrue((ROOT / "assets" / "signs" / f"SIGN_{sign['id']}{suffix}.png").exists(), msg=sign["id"] + suffix)



class VoiceCoverageTests(unittest.TestCase):
    """Cada línea del guion tiene su .wav vigente (huella del texto) y no sobra ningún .wav ni entrada del manifest."""

    def test_every_line_has_a_current_voice_and_nothing_is_left_over(self):
        import hashlib
        data = json.loads((ROOT / "Content" / "Data" / "Dialogues.json").read_text(encoding="utf-8"))
        lines = {l["id"]: l["text"] for n in data["nodes"].values() for l in n.get("lines", [])}
        vo = ROOT / "Tools" / "out" / "VO"
        manifest = json.loads((vo / "manifest.json").read_text(encoding="utf-8"))
        wavs = {p.stem for p in vo.glob("*.wav")}
        self.assertEqual(sorted(set(lines) - wavs), [], "líneas sin .wav")
        self.assertEqual(sorted(wavs - set(lines)), [], ".wav sin línea")
        self.assertEqual(sorted(set(manifest) - set(lines)), [], "entradas del manifest sin línea")
        stale = [i for i, t in lines.items() if manifest.get(i) != hashlib.sha1(t.encode("utf-8")).hexdigest()[:12]]
        self.assertEqual(stale, [], "voces desactualizadas")

    def test_no_text_mentions_the_old_deadline_or_names(self):
        data = (ROOT / "Content" / "Data" / "Dialogues.json").read_text(encoding="utf-8")
        for banned in ("6:00 a.m. si", "Paragsha", "Altiplano", "_placeholder"):
            self.assertNotIn(banned, data)

if __name__ == "__main__":
    unittest.main()
