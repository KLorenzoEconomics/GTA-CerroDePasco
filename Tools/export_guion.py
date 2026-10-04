#!/usr/bin/env python3
"""Exporta el guion de Dialogues.json para grabar las voces.

Genera en Tools/out/:
  guion_voces.md   guion agrupado por hablante (orden de aparición), con totales
  guion_voces.csv  LineId, Speaker, Text, Thought, Shout (para hoja de cálculo)
  guion_elevenlabs.txt  una sección por hablante lista para pegar en Text to Speech
                        (voice_id y ajustes de Tools/voices.json; solo el texto hablado)

Cada línea puede llevar, además de id/speaker/text: "thought": true (pensamiento) y "shout": true (grito).

Solo usa la librería estándar.
"""
import csv
import json
import sys
from collections import OrderedDict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "Content" / "Data" / "Dialogues.json"
OUT = ROOT / "Tools" / "out"


def collect(data):
    """Devuelve la lista de filas en orden de aparición (orden de los nodos del JSON)."""
    rows = []
    for node_id, node in data.get("nodes", {}).items():
        for line in node.get("lines", []):
            rows.append({
                "node": node_id,
                "speaker": line.get("speaker", ""),
                "thought": bool(line.get("thought")),
                "shout": bool(line.get("shout")),
                "id": line["id"],
                "text": line.get("text", ""),
            })
    return rows


def tags(r):
    t = []
    if r["thought"]:
        t.append("pensamiento")
    if r["shout"]:
        t.append("grito")
    return t


def main():
    data = json.loads(SRC.read_text(encoding="utf-8"))
    speakers = data.get("speakers", {})
    rows = collect(data)

    by_speaker = OrderedDict()
    for r in rows:
        by_speaker.setdefault(r["speaker"], []).append(r)

    OUT.mkdir(parents=True, exist_ok=True)

    # --- Markdown ---
    md = ["# Guion para voces — " + data.get("gameTitle", ""), ""]
    md.append("Agrupado por hablante, en orden de aparición.")
    md.append("")
    total_lines = total_chars = 0
    summary = []
    for spk, lines in by_speaker.items():
        info = speakers.get(spk, {})
        chars = sum(len(r["text"]) for r in lines)
        total_lines += len(lines)
        total_chars += chars
        summary.append((spk, info.get("name", spk), len(lines), chars))
        md.append(f"## {info.get('name', spk)} ({spk}) — {info.get('role', '')}")
        md.append(f"**{len(lines)} líneas · {chars} caracteres**")
        md.append("")
        for r in lines:
            t = tags(r)
            suffix = f" _[{', '.join(t)}]_" if t else ""
            md.append(f"- `{r['id']}`{suffix}")
            md.append(f"  > {r['text']}")
        md.append("")
    md.append("---")
    md.append(f"## Total general: {total_lines} líneas · {total_chars} caracteres")
    md.append("")
    (OUT / "guion_voces.md").write_text("\n".join(md), encoding="utf-8")

    # --- CSV (utf-8 con BOM para que Excel respete las tildes) ---
    with open(OUT / "guion_voces.csv", "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(["LineId", "Speaker", "Text", "Thought", "Shout"])
        for r in rows:
            w.writerow([r["id"], r["speaker"], r["text"], int(r["thought"]), int(r["shout"])])

    # --- ElevenLabs (una sección por hablante) ---
    voices_cfg = json.loads((ROOT / "Tools" / "voices.json").read_text(encoding="utf-8"))
    dflt = voices_cfg.get("default_settings", {})
    thought = voices_cfg.get("thought_settings", {})
    shout = voices_cfg.get("shout_settings", {})

    def fmt(st):
        return (f"Stability {st.get('stability')} · Similarity {st.get('similarity_boost')} · "
                f"Style {st.get('style')} · Speaker boost {'ON' if st.get('use_speaker_boost') else 'OFF'}")

    sep = "-" * 60
    parts = []
    for spk, lines in by_speaker.items():
        info = speakers.get(spk, {})
        v = voices_cfg.get("voices", {}).get(spk, {})
        head = [f"{info.get('name', spk)} ({spk})",
                f"voice_id: {v.get('voice_id') or '(vacío: pégalo en Tools/voices.json)'}",
                f"Modelo: {voices_cfg.get('model_id', '')}",
                f"Ajustes: {fmt({**dflt, **({'stability': v['stability']} if 'stability' in v else {})})}"]
        if any(r["shout"] for r in lines):
            head.append(f"Ajustes para las líneas marcadas 'grito': {fmt(shout)}")
        if any(r["thought"] for r in lines):
            head.append(f"Ajustes para las líneas marcadas 'pensamiento': {fmt(thought)}")
        if v.get("note"):
            head.append(f"Nota de voz: {v['note']}")
        body = []
        for r in lines:
            tag = " grito" if r["shout"] else " pensamiento" if r["thought"] else ""
            body.append(f"[{r['id']}{tag}] {' '.join(r['text'].split())}")
        parts.append("\n".join(head) + "\n\n" + "\n".join(body))
    sep_block = "\n" + sep + "\n"
    (OUT / "guion_elevenlabs.txt").write_text(sep_block.join(parts) + "\n", encoding="utf-8")

    # --- Resumen ---
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    print(f"{'Hablante':<14}{'Líneas':>8}{'Caracteres':>12}")
    for spk, name, n, c in summary:
        print(f"{spk:<14}{n:>8}{c:>12}")
    print(f"{'TOTAL':<14}{total_lines:>8}{total_chars:>12}")
    print(f"Archivos: {OUT / 'guion_voces.md'}, {OUT / 'guion_voces.csv'}, {OUT / 'guion_elevenlabs.txt'}")


if __name__ == "__main__":
    main()
