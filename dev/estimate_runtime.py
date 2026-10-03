#!/usr/bin/env python3
"""Estima cuánto dura la ruta dorada leyendo Content/Data/Dialogues.json.

Cuenta, por beat, el tiempo "fijo" que dura el guion: líneas habladas (max(2.0, palabras x 0.38) s, igual que
DialogueManager), timbre de la llamada, pausas ("duration"), panel de apuestas y tiempo máximo de cada decisión,
más los tiempos de juego que se asumen (caminar, tramo manejable, pantallas de carga). Las cifras de "supuestos"
están arriba para que las ajustes.  Uso:  python dev/estimate_runtime.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
nodes = json.loads((ROOT / "Content" / "Data" / "Dialogues.json").read_text(encoding="utf-8"))["nodes"]

# --- supuestos de juego (segundos) ---
WALK_TERMINAL = 20     # caminar del bus a los jaladores y al taxi
DRIVE = 20             # tramo manejable
QTE = 1.5
LOADING = 3            # pantalla de carga entre escenas
WALK_PARAGSHA = 10     # exterior -> lobby -> ascensor
ELEVATOR = 3
MATRIX = 0             # la animación de la matriz corre mientras habla Nash (SALA_VISION)
DECISION_AVG = 3       # lo que tarda en decidir un jugador (el máximo es el timeLimit del JSON)

# (nombre del beat, presupuesto de CLAUDE.md §2 en s, nodos, segundos extra de juego)
BEATS = [
    ("1  Intro + llamada de Lucía (bus)", 15, ["INTRO_00", "INTRO_01", "INTRO_LLAMADA_LUCIA"], 0),
    ("2  Terminal jugable", 35, ["TERM_JALADORES", "TERM_TAXI"], WALK_TERMINAL),
    ("3  Taxi: llamada de Wilmer", 10, ["TAXI_COMBI", "TAXI_LLAMADA_WILMER"], 0),
    ("4  Taxi: volante 20 s + castillo + QTE + volquete", 40,
     ["TAXI_LLAMADA_WILMER_FIN", "TAXI_LOURDES", "TAXI_QTE_OK", "TAXI_VOLQUETE", "TAXI_LLEGADA"], DRIVE + QTE),
    ("5  Pantalla de carga PARAGSHA", 5, [], LOADING),
    ("6  Exterior, Lourdes y ascensor", 15, ["PAR_MINEROS", "PAR_LOURDES"], WALK_PARAGSHA + ELEVATOR),
    ("7  Sala: Lucía, Visión de Equilibrio", 35, ["SALA_01", "SALA_LUCIA", "SALA_VISION", "SALA_VISION_B"], MATRIX),
    ("8  Decisiones y final de la sala", 25, ["SALA_D1", "SALA_PROPUESTA", "SALA_D2", "END_VERDADERO"], 2 * DECISION_AVG),
]
AFTER = [  # después de las 3:00 según el diseño original
    ("9  Epílogo PASCO, 6:00 A.M. + ¿VALIÓ LA PENA?", ["PASCO_VERDADERO", "VALIO_LA_PENA"], LOADING),
]


def line_seconds(text: str) -> float:
    return max(2.0, len(text.split()) * 0.38)


def node_seconds(node_id: str) -> float:
    n = nodes[node_id]
    total = float(n.get("call", {}).get("ring", 0))
    total += sum(line_seconds(line["text"]) for line in n.get("lines", []))
    total += float(n.get("duration", 0))
    if "choices" in n:
        total += float(n.get("stakes", {}).get("seconds", 0))  # el panel va antes y no gasta el tiempo de la decisión
    return total


def mmss(seconds: float) -> str:
    return f"{int(seconds) // 60}:{int(seconds) % 60:02d}"


print(f"{'beat':56} {'guion':>6} {'extra':>6} {'total':>6} {'presup.':>8}")
grand = 0.0
budget_total = 0
for name, budget, ids, extra in BEATS:
    script = sum(node_seconds(i) for i in ids)
    total = script + extra
    grand += total
    budget_total += budget
    flag = "  <-- excede" if total > budget * 1.15 else ""
    print(f"{name:56} {script:6.1f} {extra:6.1f} {total:6.1f} {budget:8d}{flag}")
print(f"{'RUTA DORADA (hasta la decisión final)':56} {'':>6} {'':>6} {grand:6.1f} {budget_total:8d}")
print(f"=> {mmss(grand)} frente a un objetivo de {mmss(budget_total)} (tope de 3:00)\n")
for name, ids, extra in AFTER:
    t = sum(node_seconds(i) for i in ids) + extra
    print(f"{name:56} {t:6.1f} s  (después de las 3:00)")
longest = max(nodes, key=lambda i: node_seconds(i))
print(f"\nNodo más largo: {longest} ({node_seconds(longest):.1f} s)")
