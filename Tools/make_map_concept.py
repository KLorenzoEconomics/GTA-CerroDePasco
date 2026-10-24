"""Genera el concepto visual del mapa (docs/mapa/mapa_cerro_de_pasco.svg).

Esquema inspirado en la foto satelital de reference/ruta/1.png y reference/terminal/1.png: el tajo al centro, la Carretera
Central rodeándolo por el oeste, el centro histórico (Casco Viejo) con la Plaza Daniel Alcides Carrión y el Terminal al
sureste, Paragsha al noreste. No está a escala. Reproducible (semilla fija). Uso: python Tools/make_map_concept.py
"""
import math
import random
from pathlib import Path

W, H, MAPW = 1400, 900, 1100
rnd = random.Random(4338)
out: list[str] = []
add = out.append

PIT = (560.0, 330.0, 205.0, 150.0, -25.0)  # cx, cy, rx, ry, giro (grados)


def in_pit(x, y, pad=1.0):
    cx, cy, rx, ry, a = PIT
    t = math.radians(-a)
    dx, dy = x - cx, y - cy
    u = dx * math.cos(t) - dy * math.sin(t)
    v = dx * math.sin(t) + dy * math.cos(t)
    return (u / (rx * pad)) ** 2 + (v / (ry * pad)) ** 2 < 1.0


def dist_seg(px, py, a, b):
    ax, ay = a
    bx, by = b
    l2 = (bx - ax) ** 2 + (by - ay) ** 2
    t = 0.0 if l2 == 0 else max(0.0, min(1.0, ((px - ax) * (bx - ax) + (py - ay) * (by - ay)) / l2))
    return math.hypot(px - (ax + t * (bx - ax)), py - (ay + t * (by - ay)))


ROUTE = [(790, 692), (790, 730), (660, 736), (520, 728), (400, 700), (320, 650), (285, 570), (278, 470), (290, 360),
         (312, 260), (332, 190), (372, 160), (330, 128), (392, 100), (470, 78), (545, 62)]
CRATER = (560, 58)
CASTLE = (700, 78)
PLAZA = (722, 566)
TERMINAL = (792, 650)

add(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" font-family="Barlow Condensed, Arial Narrow, Arial, sans-serif">')
add('<defs><pattern id="lock" width="10" height="10" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><line x1="0" y1="0" x2="0" y2="10" stroke="#0a1015" stroke-width="5"/></pattern></defs>')
add(f'<rect width="{W}" height="{H}" fill="#0c141b"/>')
add(f'<clipPath id="mapclip"><rect width="{MAPW}" height="{H}"/></clipPath><g clip-path="url(#mapclip)">')
add(f'<rect width="{MAPW}" height="{H}" fill="#18242a"/>')

# curvas de nivel suaves (cerros)
for cx, cy, n, r0 in [(230, 650, 6, 36), (920, 170, 6, 40), (1010, 450, 5, 40), (130, 130, 5, 34), (700, 80, 4, 30), (620, 840, 4, 36)]:
    for i in range(n):
        r = r0 + i * 22
        add(f'<ellipse cx="{cx}" cy="{cy}" rx="{r*1.3:.0f}" ry="{r:.0f}" fill="none" stroke="#22323a" stroke-width="1.2" transform="rotate({rnd.randint(-30,30)} {cx} {cy})"/>')

# laguna de relaves
add('<ellipse cx="135" cy="380" rx="92" ry="56" fill="#26434f" stroke="#35606f" stroke-width="3" transform="rotate(-20 135 380)"/>')
add('<text x="135" y="383" fill="#8fb4c2" font-size="15" text-anchor="middle" letter-spacing="1.5">LAGUNA GRIS</text>')

# tajo
cx, cy, rx, ry, a = PIT
add(f'<g transform="rotate({a} {cx} {cy})">')
add(f'<ellipse cx="{cx}" cy="{cy}" rx="{rx+16}" ry="{ry+16}" fill="#2a2f2c"/>')
COLS = ["#6b625a", "#5d5650", "#544f4a", "#4b4742", "#423f3b", "#3a3835", "#312f2d", "#292827", "#211f1f", "#191818", "#121212", "#0b0b0c"]
for i in range(12):
    f = 1 - i * 0.075
    add(f'<ellipse cx="{cx+i*3.5:.1f}" cy="{cy+i*1.2:.1f}" rx="{rx*f:.1f}" ry="{ry*f:.1f}" fill="{COLS[i]}" stroke="#7b6f62" stroke-width="0.8" opacity="0.95"/>')
add('</g>')
add('<text x="560" y="332" fill="#d9c6a6" font-size="26" text-anchor="middle" letter-spacing="3" transform="rotate(-25 560 332)" opacity=".9">TAJO LA ESPERANZA</text>')
add('<text x="560" y="352" fill="#b9a98c" font-size="14" text-anchor="middle" letter-spacing="2" transform="rotate(-25 560 352)">ZONA DE VOLADURA · SIN ACCESO</text>')


# casas encendidas por barrios
def houses(cx_, cy_, rx_, ry_, n, lit=0.28):
    placed = 0
    tries = 0
    while placed < n and tries < n * 12:
        tries += 1
        ang, rr = rnd.uniform(0, 6.283), math.sqrt(rnd.random())
        x, y = cx_ + math.cos(ang) * rx_ * rr, cy_ + math.sin(ang) * ry_ * rr
        if in_pit(x, y, 1.12) or x > MAPW - 6 or x < 4 or y < 4 or y > H - 4:
            continue
        if any(dist_seg(x, y, ROUTE[i], ROUTE[i + 1]) < 10 for i in range(len(ROUTE) - 1)):
            continue
        if math.hypot(x - 135, (y - 380) * 1.6) < 95 or math.hypot(x - PLAZA[0], y - PLAZA[1]) < 26:
            continue
        col = "#f2b24a" if rnd.random() < lit else "#2d3a40"
        add(f'<rect x="{x:.0f}" y="{y:.0f}" width="4" height="3.4" fill="{col}"/>')
        placed += 1


houses(800, 575, 190, 130, 1100, 0.35)   # Casco Viejo
houses(160, 650, 150, 110, 520, 0.30)    # Pampa Roja
houses(620, 820, 230, 70, 600, 0.30)     # Villa Escoria
houses(910, 175, 150, 90, 420, 0.32)     # Paragsha
houses(1010, 440, 90, 120, 260, 0.30)


def road(d, w=5, col="#52626a", casing="#0f171c"):
    add(f'<path d="{d}" fill="none" stroke="{casing}" stroke-width="{w+3}" stroke-linecap="round" stroke-linejoin="round"/>')
    add(f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')


road("M300 740 L1060 735", 7, "#6b7c84")                                    # Av. La Veta
road("M690 470 C760 440 900 470 1000 520 S1060 640 1040 740", 5)            # Av. del Anillo Este
road("M720 566 L760 520 L840 505 L930 540", 4)
road("M660 600 L740 640 L820 690", 4)
road("M640 520 L700 600 L760 700", 3, "#47565d")
road("M600 700 L690 600 L760 560 L840 580", 3, "#47565d")
road("M860 560 L900 640 L930 735", 3, "#47565d")
road("M730 470 C790 380 880 330 940 250 S1000 180 1040 140", 5)             # hacia Paragsha
road("M850 150 L930 170 L1010 150", 3, "#47565d")

# Carretera del Cobre rodeando el tajo (oeste)
CC = "M0 800 C150 780 230 700 262 580 S 285 330 312 240 S 345 80 352 0"
add(f'<path d="{CC}" fill="none" stroke="#0f171c" stroke-width="17" stroke-linecap="round"/>')
add(f'<path d="{CC}" fill="none" stroke="#c8963a" stroke-width="11" stroke-linecap="round"/>')
add(f'<path d="{CC}" fill="none" stroke="#f0cf86" stroke-width="2" stroke-dasharray="14 12" stroke-linecap="round"/>')

# plaza y terminal
add(f'<rect x="{PLAZA[0]-22}" y="{PLAZA[1]-16}" width="44" height="32" rx="3" fill="#3c5b44" stroke="#6fa07a" stroke-width="2"/>')
add(f'<rect x="{TERMINAL[0]-26}" y="{TERMINAL[1]-20}" width="52" height="40" rx="3" fill="#403a35" stroke="#b3563a" stroke-width="3"/>')
add(f'<rect x="{TERMINAL[0]-18}" y="{TERMINAL[1]-12}" width="36" height="24" fill="#2b2824"/>')
add(f'<line x1="{TERMINAL[0]}" y1="{TERMINAL[1]+20}" x2="{TERMINAL[0]}" y2="{TERMINAL[1]+42}" stroke="#4c93d6" stroke-width="5"/>')

# Cráter S.A.A. y castillo
add(f'<rect x="{CRATER[0]-30}" y="{CRATER[1]-16}" width="60" height="32" rx="3" fill="#e8e6df" stroke="#2c6aa8" stroke-width="3"/>')
add(f'<rect x="{CRATER[0]-30}" y="{CRATER[1]-4}" width="60" height="6" fill="#2c6aa8"/>')
add(f'<path d="M{CASTLE[0]-7} {CASTLE[1]+16} L{CASTLE[0]-5} {CASTLE[1]-12} L{CASTLE[0]+5} {CASTLE[1]-12} L{CASTLE[0]+7} {CASTLE[1]+16} Z" fill="#f3f1e8" stroke="#99aaaa" stroke-width="1"/>')
add(f'<rect x="{CASTLE[0]-10}" y="{CASTLE[1]-22}" width="20" height="12" fill="#ffffff" stroke="#99aaaa"/>')
for _ in range(60):
    add(f'<circle cx="{CRATER[0]+rnd.uniform(-48,48):.0f}" cy="{CRATER[1]+24+rnd.uniform(0,34):.0f}" r="2" fill="#ff8a1c"/>')

# ruta de la misión (estilo GTA: línea roja con borde)
pts = " ".join(f"{x},{y}" for x, y in ROUTE)
add(f'<polyline points="{pts}" fill="none" stroke="#0a0a0a" stroke-width="10" stroke-linejoin="round" stroke-linecap="round"/>')
add(f'<polyline points="{pts}" fill="none" stroke="#e51b32" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"/>')
add(f'<polyline points="{pts}" fill="none" stroke="#ff7a8a" stroke-width="1.5" stroke-dasharray="3 14" stroke-linecap="round"/>')


def tag(x, y, t, anchor="start"):
    add(f'<text x="{x}" y="{y}" fill="#ffd9de" font-size="14" font-style="italic" text-anchor="{anchor}" stroke="#0a0a0a" stroke-width="3.5" paint-order="stroke">{t}</text>')


tag(640, 764, "A · URBANO (0–70 m)")
tag(228, 600, "B · EL TAJO: curva abierta y 2 horquillas", "end")
tag(232, 238, "C · bajada a la garita", "end")


def label(x, y, t, size=18, col="#cfd8dc", sp=3, anchor="middle", rot=0):
    r = f' transform="rotate({rot} {x} {y})"' if rot else ""
    add(f'<text x="{x}" y="{y}" fill="{col}" font-size="{size}" text-anchor="{anchor}" letter-spacing="{sp}" stroke="#0a1015" stroke-width="3.5" paint-order="stroke"{r}>{t}</text>')


label(850, 470, "CASCO VIEJO", 24, "#e6edf0", 5)
label(150, 640, "PAMPA ROJA", 22, "#c4cfd4", 5)
label(620, 800, "VILLA ESCORIA", 22, "#c4cfd4", 5)
label(920, 105, "LA CRUZ", 22, "#e6edf0", 4)
label(1010, 560, "SAN TELMO", 14, "#90a0a8", 3)
label(520, 724, "Av. La Veta", 15, "#aebcc3", 2, rot=-1)
label(240, 505, "Carretera del Cobre", 14, "#f0cf86", 2, rot=-83)
label(840, 506, "Av. del Anillo", 13, "#8fa0a8", 2, rot=14)
label(722, 540, "Plaza Los Mineros", 14, "#b7e3c2", 1)
label(792, 702, "TERMINAL ALTIPLANO", 13, "#ffd0a8", 1)
label(560, 24, "CRÁTER S.A.A. · GARITA", 15, "#cfe4f8", 2)
label(700, 40, "Castillo de Lourdes", 12, "#ffffff", 1)


def marker(x, y, n, col="#e51b32"):
    add(f'<circle cx="{x}" cy="{y}" r="14" fill="{col}" stroke="#fff" stroke-width="3"/>')
    add(f'<text x="{x}" y="{y+6}" fill="#fff" font-size="18" font-weight="700" text-anchor="middle">{n}</text>')


marker(TERMINAL[0] - 50, TERMINAL[1] - 28, 1)
marker(285, 410, 2)
marker(CRATER[0] + 52, CRATER[1] - 22, 3)
marker(PLAZA[0] + 44, PLAZA[1] - 30, 4, "#2c8f55")


# lugares de interés (estilo GTA): tipo -> (nombre del tipo, color)
POI_KINDS = {
    "barberia": ("Barbería", "#5fa8c9"),
    "tienda24": ("Tienda 24/7", "#3fae5b"),
    "club": ("Club nocturno", "#e0509a"),
    "comisaria": ("Comisaría", "#3b78d8"),
    "hospital": ("Hospital", "#d94a4a"),
    "ropa": ("Tienda de ropa", "#e0a030"),
    "armeria": ("Armería", "#8a9096"),
}
POIS = [
    {"id": "POI_COMISARIA", "kind": "comisaria", "name": "Comisaría Central de Cerro Plomo", "at": [900, 610]},
    {"id": "POI_HOSPITAL", "kind": "hospital", "name": "Hospital San Rafael", "at": [190, 722]},
    {"id": "POI_BARBERIA_1", "kind": "barberia", "name": "Barbería El Filo", "at": [770, 604]},
    {"id": "POI_BARBERIA_2", "kind": "barberia", "name": "Barbería Don Lucho", "at": [105, 548]},
    {"id": "POI_24_1", "kind": "tienda24", "name": "Minimarket Siempre 24/7", "at": [690, 646]},
    {"id": "POI_24_2", "kind": "tienda24", "name": "Minimarket La Veta 24/7", "at": [540, 770]},
    {"id": "POI_24_3", "kind": "tienda24", "name": "Minimarket La Cruz 24/7", "at": [880, 215]},
    {"id": "POI_ROPA_1", "kind": "ropa", "name": "Boutique Veta Fina", "at": [852, 606]},
    {"id": "POI_ROPA_2", "kind": "ropa", "name": "Modas El Altiplano", "at": [960, 470]},
    {"id": "POI_CLUB", "kind": "club", "name": "Club Terciopelo", "at": [950, 545]},
    {"id": "POI_CLUB_2", "kind": "club", "name": "Club Medianoche", "at": [70, 692]},
    {"id": "POI_ARMERIA", "kind": "armeria", "name": "Armería El Cóndor", "at": [612, 656]},
]


def glyph(kind, x, y):
    w = 'stroke="#fff" fill="none" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"'
    if kind == "barberia":   # tijeras
        return (f'<path d="M{x-5} {y-6} L{x+5} {y+6} M{x+5} {y-6} L{x-5} {y+6}" {w}/>'
                f'<circle cx="{x-5}" cy="{y+6}" r="2" {w}/><circle cx="{x+5}" cy="{y+6}" r="2" {w}/>')
    if kind == "tienda24":   # bolsa con $
        return (f'<path d="M{x-5} {y-3} H{x+5} L{x+6} {y+7} H{x-6} Z" {w}/><path d="M{x-2.5} {y-3} V{y-5.5} H{x+2.5} V{y-3}" {w}/>'
                f'<text x="{x}" y="{y+5.5}" fill="#fff" font-size="8" font-weight="700" text-anchor="middle">$</text>')
    if kind == "club":       # zapato de tacón
        return f'<path d="M{x-6} {y-6} L{x-3} {y-6} L{x-2} {y+1} L{x+6} {y+3} V{y+5} H{x-2} L{x-6} {y+6} Z" {w}/>'
    if kind == "comisaria":  # escudo
        return f'<path d="M{x} {y-7} L{x+6} {y-4} V{y+1} Q{x+6} {y+6} {x} {y+8} Q{x-6} {y+6} {x-6} {y+1} V{y-4} Z" {w}/><path d="M{x} {y-3} L{x+1.6} {y} L{x+3.5} {y+0.3} L{x+2} {y+2} L{x+2.4} {y+4} L{x} {y+3} L{x-2.4} {y+4} L{x-2} {y+2} L{x-3.5} {y+0.3} L{x-1.6} {y} Z" fill="#fff" stroke="none"/>'
    if kind == "hospital":   # cruz
        return f'<path d="M{x-2.5} {y-7} H{x+2.5} V{y-2.5} H{x+7} V{y+2.5} H{x+2.5} V{y+7} H{x-2.5} V{y+2.5} H{x-7} V{y-2.5} H{x-2.5} Z" fill="#fff" stroke="none"/>'
    if kind == "ropa":       # camiseta
        return f'<path d="M{x-3} {y-6} L{x-8} {y-3} L{x-6} {y+1} L{x-4} {y} V{y+6} H{x+4} V{y} L{x+6} {y+1} L{x+8} {y-3} L{x+3} {y-6} Q{x} {y-3} {x-3} {y-6} Z" {w}/>'
    # pistola
    return f'<path d="M{x-8} {y-4} H{x+7} V{y+0.5} H{x+1} L{x+1} {y+7} H{x-3} L{x-3} {y+0.5} H{x-8} Z" fill="#fff" stroke="none"/>'


for poi in POIS:
    px_, py_ = poi["at"]
    col = POI_KINDS[poi["kind"]][1]
    add(f'<circle cx="{px_}" cy="{py_}" r="12" fill="{col}" stroke="#0a0a0a" stroke-width="2.5"/>')
    add(glyph(poi["kind"], px_, py_))

px, py = TERMINAL[0] + 40, TERMINAL[1] - 6
add(f'<path d="M{px} {py-13} L{px+10} {py+10} L{px} {py+5} L{px-10} {py+10} Z" fill="#fff" stroke="#0a0a0a" stroke-width="2" transform="rotate(-35 {px} {py})"/>')

label(360, 14, "↑ A VILLA ARRIBA", 13, "#f0cf86", 2, anchor="start")
label(8, 826, "↓ A LA COSTA", 13, "#f0cf86", 2, anchor="start")
add(f'<rect x="1040" y="0" width="{MAPW-1040}" height="{H}" fill="url(#lock)" opacity=".55"/>')
add(f'<rect x="0" y="852" width="{MAPW}" height="48" fill="url(#lock)" opacity=".55"/>')
label(1070, 300, "ZONA BLOQUEADA", 15, "#8a9aa2", 3, rot=-90)
add('</g>')

# panel lateral (leyenda)
x0 = MAPW + 20
add(f'<rect x="{MAPW}" y="0" width="{W-MAPW}" height="{H}" fill="#0b1117"/>')
add(f'<rect x="{MAPW}" y="0" width="4" height="{H}" fill="#e51b32"/>')
add(f'<text x="{x0}" y="54" fill="#fff" font-size="34" font-weight="700" letter-spacing="2">MAPA</text>')
add(f'<text x="{x0}" y="82" fill="#e51b32" font-size="17" letter-spacing="4">CERRO PLOMO · 4,338 m</text>')
items = [("1", "Terminal Altiplano", "Llegada, jaladores, taxi de Wilmer"),
         ("2", "El tajo y la subida", "Tramo manejable (≈ 19 s)"),
         ("3", "Cráter S.A.A.", "Garita, lobby y sala de directorio"),
         ("4", "Plaza Los Mineros", "Epílogo: PASCO, 6:00 A.M.")]
y = 130
for n, t, s in items:
    cl = "#2c8f55" if n == "4" else "#e51b32"
    add(f'<circle cx="{x0+14}" cy="{y}" r="13" fill="{cl}" stroke="#fff" stroke-width="2.5"/><text x="{x0+14}" y="{y+6}" fill="#fff" font-size="17" font-weight="700" text-anchor="middle">{n}</text>')
    add(f'<text x="{x0+40}" y="{y-2}" fill="#fff" font-size="19" font-weight="600">{t}</text><text x="{x0+40}" y="{y+17}" fill="#8fa0a8" font-size="14">{s}</text>')
    y += 54
y += 6
add(f'<line x1="{x0}" y1="{y-26}" x2="{W-24}" y2="{y-26}" stroke="#25323a"/>')
leg = [("route", "Ruta de la misión"),
       ("road", "Carretera del Cobre"),
       ("player", "Nash / posición actual"),
       ("lock", "Zona bloqueada"),
       ("lit", "Casas encendidas (cerros)")]
for k, t in leg:
    if k == "route":
        add(f'<line x1="{x0}" y1="{y}" x2="{x0+28}" y2="{y}" stroke="#0a0a0a" stroke-width="9" stroke-linecap="round"/><line x1="{x0}" y1="{y}" x2="{x0+28}" y2="{y}" stroke="#e51b32" stroke-width="5" stroke-linecap="round"/>')
    elif k == "road":
        add(f'<line x1="{x0}" y1="{y}" x2="{x0+28}" y2="{y}" stroke="#c8963a" stroke-width="9" stroke-linecap="round"/>')
    elif k == "player":
        add(f'<path d="M{x0+14} {y-10} L{x0+24} {y+9} L{x0+14} {y+4} L{x0+4} {y+9} Z" fill="#fff" stroke="#0a0a0a" stroke-width="1.5"/>')
    elif k == "lock":
        add(f'<rect x="{x0}" y="{y-9}" width="28" height="18" fill="url(#lock)"/><rect x="{x0}" y="{y-9}" width="28" height="18" fill="none" stroke="#3a4850"/>')
    else:
        add(f'<rect x="{x0+8}" y="{y-3}" width="6" height="5" fill="#f2b24a"/><rect x="{x0+17}" y="{y-3}" width="6" height="5" fill="#2d3a40"/>')
    add(f'<text x="{x0+42}" y="{y+5}" fill="#c4cfd4" font-size="15">{t}</text>')
    y += 34
y += 8
add(f'<line x1="{x0}" y1="{y-14}" x2="{W-24}" y2="{y-14}" stroke="#25323a"/>')
for k, (tn, col) in POI_KINDS.items():
    add(f'<circle cx="{x0+12}" cy="{y}" r="10" fill="{col}" stroke="#0a0a0a" stroke-width="2"/>')
    add(glyph(k, x0 + 12, y).replace('stroke-width="1.8"', 'stroke-width="1.5"'))
    add(f'<text x="{x0+34}" y="{y+5}" fill="#c4cfd4" font-size="15">{tn}</text>')
    y += 26
y += 12
add(f'<text x="{x0}" y="{y}" fill="#e51b32" font-size="15" letter-spacing="3">NOTA</text>')
NOTES = ["Ciudad minera andina inspirada;", "nombres inventados. Esquemático:", "≈ 3–4 km comprimidos a 380 m."]
for i, t in enumerate(NOTES):
    add(f'<text x="{x0}" y="{y+22+i*20}" fill="#8fa0a8" font-size="14">{t}</text>')
add('</svg>')

dst = Path(__file__).resolve().parent.parent / "docs" / "mapa" / "mapa_cerro_de_pasco.svg"
dst.parent.mkdir(parents=True, exist_ok=True)
dst.write_text("\n".join(out), encoding="utf-8", newline="\n")
print(dst)

# --- Datos para el juego: Content/Data/map.json (fuente única del mapa; el HUD lo lee, no hardcodea nada) ---
import json

DATA = {
    "_nota": "Generado por Tools/make_map_concept.py. Coordenadas en unidades del lienzo del mapa (norte arriba, 1100x900).",
    "canvas": [MAPW, H],
    "pit": {"center": [PIT[0], PIT[1]], "radii": [PIT[2], PIT[3]], "rotation_deg": PIT[4], "blocked": True},
    "route": {"id": "MISION_EQUILIBRIO", "points": [list(p) for p in ROUTE],
              "segments": [
                  {"id": "URBANO", "from": 0, "to": 3, "game_scene": "Taxi", "s_range_m": [0, 70]},
                  {"id": "TAJO", "from": 3, "to": 10, "game_scene": "Taxi", "s_range_m": [70, 232]},
                  {"id": "BAJADA", "from": 10, "to": 15, "game_scene": "Taxi", "s_range_m": [232, 380]}]},
    "districts": [
        {"id": "CASCO VIEJO", "name": "Casco Viejo", "at": [850, 470]},
        {"id": "PAMPA ROJA", "name": "Pampa Roja", "at": [150, 640]},
        {"id": "VILLA ESCORIA", "name": "Villa Escoria", "at": [620, 800]},
        {"id": "PARAGSHA", "name": "La Cruz", "at": [920, 105]}],
    "markers": [
        {"id": "M1_TERMINAL", "n": 1, "name": "Terminal Altiplano", "at": [TERMINAL[0], TERMINAL[1]], "game_state": "TERMINAL", "scene": "Terminal.tscn"},
        {"id": "M2_TAJO", "n": 2, "name": "El tajo y la subida", "at": [285, 410], "game_state": "TAXI", "scene": "Taxi.tscn"},
        {"id": "M3_CRATER", "n": 3, "name": "Cráter S.A.A.", "at": [CRATER[0], CRATER[1]], "game_state": "PARAGSHA", "scene": "Paragsha.tscn"},
        {"id": "M4_PLAZA", "n": 4, "name": "Plaza Los Mineros", "at": [PLAZA[0], PLAZA[1]], "game_state": "EPILOGUE", "scene": "Dawn.tscn"}],
    "landmarks": [
        {"id": "CASTILLO", "name": "Castillo de Lourdes", "at": [CASTLE[0], CASTLE[1]], "fictional": True},
        {"id": "LAGUNA_GRIS", "name": "Laguna Gris", "at": [135, 380]},
        {"id": "CARRETERA_COBRE", "name": "Carretera del Cobre", "at": [262, 580]}],
    "poi_kinds": {k: {"name": v[0], "color": v[1]} for k, v in POI_KINDS.items()},
    "pois": POIS,
    "locked": [[1040, 0, 60, 900], [0, 852, 1100, 48]],
    "game_anchors": {
        "_nota": "Mapa -> mundo de cada escena para el radar. Terminal: patio x -30..45, z -17.5..35 (norte = -Z). Taxi: ruta en coordenadas de calle (s).",
        "Terminal": {"map_center": [TERMINAL[0], TERMINAL[1]], "world_center": [7.5, 8.75], "meters_per_unit": 0.9, "north_is": "-Z"},
        "Taxi": {"route_marker_ids": ["M1_TERMINAL", "M2_TAJO", "M3_CRATER"], "length_m": 380.0},
        "Paragsha": {"map_center": [CRATER[0], CRATER[1]], "world_center": [0.0, 25.0], "meters_per_unit": 0.9, "north_is": "-Z"}},
}
dst_json = Path(__file__).resolve().parent.parent / "Content" / "Data" / "map.json"
dst_json.write_text(json.dumps(DATA, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
print(dst_json)
