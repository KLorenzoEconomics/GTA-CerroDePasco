#!/usr/bin/env python3
"""Control de calidad de las voces (Tools/out/VO): encuentra las tomas con cortes, palabras inventadas, sílabas sueltas o saturación.

Cada voz se transcribe con el speech-to-text de ElevenLabs (scribe_v1, con tiempos por palabra) y se compara con su texto del guion:
  * palabras de más o de menos, o que se oyen como otra cosa (el modelo inventa "Oye", "Nina Smith da"... sobre todo con "¡", "¿" o
    "…" en los bordes de la frase);
  * la frase se corta: la última palabra termina pegada al final del archivo o el audio acaba fuerte, a media sílaba;
  * sonido suelto después de la última palabra (gemidos, respiraciones);
  * clic al empezar o al terminar, saturación.
Las transcripciones se guardan en Tools/out/VO/_qa_cache.json (por huella del archivo: solo se vuelve a pedir lo que cambió).

    python Tools/voice_qa.py                    # revisa todas y lista las que fallan (código 1 si alguna falla)
    python Tools/voice_qa.py --ids A,B          # solo esas
    python Tools/voice_qa.py --fix              # regenera las que fallan (hasta --tries tomas cada una; se queda con la mejor) y las pule
    python Tools/voice_qa.py --fix --ids A,B    # regenera esas aunque pasen

Necesita ELEVENLABS_API_KEY (el speech-to-text cuesta muy poco; cada toma regenerada, ~1 crédito por carácter) y numpy.
"""
import argparse, difflib, hashlib, json, os, re, subprocess, sys, unicodedata, urllib.error, urllib.request, uuid, wave, time
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
VO = ROOT / "Tools" / "out" / "VO"
CACHE = VO / "_qa_cache.json"
NUMBERS = {"4": "cuatro", "8": "ocho", "20": "veinte", "30": "treinta", "10": "diez", "3": "tres", "2": "dos", "100": "cien"}


def norm(word: str) -> str:
    word = unicodedata.normalize("NFD", word.lower())
    word = "".join(c for c in word if unicodedata.category(c) != "Mn")
    word = re.sub(r"[^a-z0-9n]", "", word)
    return NUMBERS.get(word, word)


def tokens(text: str) -> list:
    text = text.replace("%", " por ciento")
    return [t for t in (norm(w) for w in re.findall(r"[\wáéíóúñü%]+", text, re.I)) if t]


def transcribe(path: Path, key: str) -> dict:
    boundary = uuid.uuid4().hex
    fields = {"model_id": "scribe_v1", "language_code": "spa", "tag_audio_events": "true", "timestamps_granularity": "word"}
    body = b"".join(f"--{boundary}\r\nContent-Disposition: form-data; name=\"{k}\"\r\n\r\n{v}\r\n".encode() for k, v in fields.items())
    body += (f"--{boundary}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"{path.name}\"\r\nContent-Type: audio/wav\r\n\r\n"
             ).encode() + path.read_bytes() + f"\r\n--{boundary}--\r\n".encode()
    req = urllib.request.Request("https://api.elevenlabs.io/v1/speech-to-text", data=body, method="POST",
                                 headers={"xi-api-key": key, "Content-Type": f"multipart/form-data; boundary={boundary}"})
    for attempt in range(5):
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                return json.loads(resp.read())
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503) and attempt < 4:
                time.sleep(2 ** attempt)
                continue
            raise RuntimeError(f"speech-to-text HTTP {e.code}: {e.read()[:200]!r}") from None
    raise RuntimeError("speech-to-text sin respuesta")


def read_wav(path: Path):
    with wave.open(str(path), "rb") as w:
        rate = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64) / 32768.0
        if w.getnchannels() > 1:
            x = x.reshape(-1, w.getnchannels()).mean(axis=1)
    return rate, x


def check(path: Path, text: str, stt: dict) -> list:
    """Problemas de una toma (lista vacía = pasa). Cada uno: (gravedad 1-3, descripción)."""
    problems = []
    rate, x = read_wav(path)
    dur = len(x) / rate
    hop = int(rate * 0.01)
    n = len(x) // hop
    db = 20 * np.log10(np.sqrt(np.mean(x[: n * hop].reshape(n, hop) ** 2, axis=1)) + 1e-9)
    peak = float(np.percentile(db, 99))
    if np.sum(np.abs(x) > 0.985) > 3:
        problems.append((2, "saturada"))
    if np.abs(x[: int(rate * 0.003)]).max() > 0.03 or np.abs(x[-int(rate * 0.003):]).max() > 0.03:
        problems.append((1, "clic en un borde"))
    if db[-4:].max() > peak - 16:
        problems.append((3, f"se corta a media sílaba (termina a {db[-4:].max() - peak:.0f} dB del pico)"))
    words = [w for w in stt.get("words", []) if w["type"] == "word"]
    for e in (w for w in stt.get("words", []) if w["type"] == "audio_event"):
        problems.append((3, f"sonido {e['text']} en {e['start']:.2f} s"))
    if words and dur - words[-1]["end"] < 0.05:
        problems.append((2, "la última palabra toca el final del archivo"))
    if words:  # sonido fuerte después de la última palabra: gemidos, respiraciones, sílabas sueltas
        after = db[min(int((words[-1]["end"] + 0.12) * 100), n):]
        loud = int(np.sum(after > peak - 22))
        if loud >= 12:
            problems.append((3, f"sonido suelto tras la última palabra ({loud * 0.01:.2f} s)"))
    script = tokens(text)
    heard = [t for w in words for t in tokens(w["text"])]
    for op, a0, a1, b0, b1 in difflib.SequenceMatcher(a=script, b=heard, autojunk=False).get_opcodes():
        said, got = " ".join(script[a0:a1]), " ".join(heard[b0:b1])
        if op == "insert":
            problems.append((3, f"palabra inventada '{got}'"))
        elif op == "delete":
            problems.append((2, f"falta '{said}'"))
        elif op == "replace" and difflib.SequenceMatcher(a=said, b=got).ratio() < 0.7:
            problems.append((2, f"'{said}' se oye '{got}'"))
    return problems


def score(problems: list) -> int:
    return sum(p[0] for p in problems)


def file_hash(path: Path) -> str:
    return hashlib.sha1(path.read_bytes()).hexdigest()[:16]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ids", default="")
    ap.add_argument("--fix", action="store_true")
    ap.add_argument("--tries", type=int, default=5)
    a = ap.parse_args()
    key = os.environ.get("ELEVENLABS_API_KEY", "")
    if not key:
        print("Falta la variable de entorno ELEVENLABS_API_KEY.", file=sys.stderr)
        return 1
    want = set(filter(None, a.ids.split(",")))
    data = json.loads((ROOT / "Content" / "Data" / "Dialogues.json").read_text(encoding="utf-8"))
    lines = {l["id"]: l for node in data["nodes"].values() for l in node.get("lines", [])}
    cache = json.loads(CACHE.read_text(encoding="utf-8")) if CACHE.exists() else {}

    def review(line_id: str, path: Path) -> list:
        h = file_hash(path)
        if cache.get(line_id, {}).get("hash") != h:
            cache[line_id] = {"hash": h, "stt": transcribe(path, key)}
            CACHE.write_text(json.dumps(cache, ensure_ascii=False), encoding="utf-8")
        return check(path, lines[line_id]["text"], cache[line_id]["stt"])

    failing = {}
    for line_id in lines:
        path = VO / f"{line_id}.wav"
        if (want and line_id not in want) or not path.exists():
            continue
        problems = review(line_id, path)
        if problems or (a.fix and line_id in want):
            failing[line_id] = problems
            print(f"{line_id} [{lines[line_id]['speaker']}]: " + ("; ".join(p[1] for p in problems) or "(se regenera a pedido)"))
    print(f"\n{len(failing)} voces con problemas")
    if not a.fix or not failing:
        return 1 if failing else 0

    sys.path.insert(0, str(ROOT / "Tools"))
    import generate_voices  # noqa: E402  (mismo pipeline: dirección de actuación, ajustes, texto que se envía)
    fixed = []
    for line_id, problems in failing.items():
        path = VO / f"{line_id}.wav"
        best = (score(problems) if problems else 99, path.read_bytes())
        for attempt in range(a.tries):
            generate_voices.main_with_args(["--only", line_id, "--force"])
            subprocess.run([sys.executable, str(ROOT / "Tools" / "polish_voices.py"), "--ids", line_id], check=True, capture_output=True)
            if not path.exists():
                break
            take = review(line_id, path)
            print(f"  {line_id} toma {attempt + 1}: " + ("OK" if not take else "; ".join(p[1] for p in take)))
            if score(take) < best[0]:
                best = (score(take), path.read_bytes())
            if not take:
                break
        path.write_bytes(best[1])  # la mejor toma (o la original, si ninguna la superó)
        fixed.append(line_id if best[0] == 0 else f"{line_id} (mejor toma: {best[0]} puntos de problemas)")
    print("\nRegeneradas:\n  " + "\n  ".join(fixed))
    return 0


if __name__ == "__main__":
    sys.exit(main())
