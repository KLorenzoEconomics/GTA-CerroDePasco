class_name MapView
extends Control
## Mapa de Cerro de Pasco del HUD de Nash (reference/ui/Mapa Cerro de Pasco.dc.html y HUD NASH.html).
## Todo se dibuja en el lienzo de diseño de la hoja (1400×1080 de mapa + 520 de panel lateral) y se escala al control:
##  - MINI: el radar de abajo a la izquierda (mapa a media escala centrado en Nash, sin rótulos).
##  - FULL: el mapa a pantalla completa con rótulos, leyenda y los cuatro pasos de la misión (tecla M).
## La ruta de la misión y la posición de Nash se calculan con `route_point()`: el HUD solo pasa la fracción (0–1) o un punto del plano.

enum Mode { MINI, FULL }

const MAP_SIZE := Vector2(1400, 1080)
const WINDOW := Vector2(1400, 1130)  # el mapa y, debajo, la franja de la leyenda
const DESIGN := Vector2(1920, 1080)
const BG := Color("0b1220")
const INK := Color("080d17")
const RED := Color("e51b32")
const RED_LIGHT := Color("ff4d5e")
const WHITE := Color("f5f5f5")
const GREY := Color("d5d7da")
const TAJO_CENTER := Vector2(712, 414)
const TAJO_ROT := deg_to_rad(-25.0)
const TERMINAL_MARK := Vector2(1013, 868)
const ROUTE_START := Vector2(1013, 939)

@export var mode := Mode.MINI

## Posición de Nash en el plano (lienzo del mapa) y hacia dónde mira (rad, 0 = norte, horario).
var nash := Vector2(1067, 863)
var nash_angle := 0.0

var _route: PackedVector2Array
var _cum: PackedFloat32Array
var _rings: Array = []
var _lit := PackedVector2Array()  # casas encendidas: segmentos de 3 px de grosor (un solo draw_multiline)
var _dim := PackedVector2Array()
var _elapsed := 0.0
var _scale := 1.0
var _hover := -1  # índice en _targets bajo el ratón
var _selected := -1  # ubicación elegida con clic: se marca y se traza una línea desde Nash
var _mouse := Vector2.ZERO
var _pois := [
	{"p": Vector2(134, 730), "c": Color("2e86c1"), "i": "scissors"}, {"p": Vector2(984, 807), "c": Color("2e86c1"), "i": "scissors"},
	{"p": Vector2(1128, 284), "c": Color("2f9e63"), "i": "store"}, {"p": Vector2(882, 862), "c": Color("2f9e63"), "i": "store"},
	{"p": Vector2(900, 1042), "c": Color("2f9e63"), "i": "store"},
	{"p": Vector2(1214, 728), "c": Color("c2338f"), "i": "music"}, {"p": Vector2(91, 922), "c": Color("c2338f"), "i": "music"},
	{"p": Vector2(1229, 628), "c": Color("d98b2b"), "i": "shirt"}, {"p": Vector2(1091, 808), "c": Color("d98b2b"), "i": "shirt"},
	{"p": Vector2(1150, 815), "c": Color("2e5fb8"), "i": "shield"}, {"p": Vector2(242, 963), "c": RED, "i": "aid"},
	{"p": Vector2(782, 873), "c": Color("737d83"), "i": "cross"},
]
## Ubicaciones con las que se puede interactuar (pasar el ratón: nombre y descripción; clic: marcar y trazar el camino desde Nash).
var _targets: Array = []
var _steps := [
	{"n": "1", "c": RED, "t": "Terminal Altiplano", "d": "Llegada, jaladores, taxis"},
	{"n": "2", "c": RED, "t": "El tajo y la subida", "d": "Tramo manejable en taxi"},
	{"n": "3", "c": RED, "t": "Cráter S.A.A.", "d": "Garita, lobby y sala de negociación"},
	{"n": "4", "c": Color("2f9e63"), "t": "Plaza Los Mineros", "d": "Epílogo: PASCO, 6:00 a.m."},
]
var _legend := [
	{"c": Color("2e86c1"), "i": "scissors", "t": "Barbería"}, {"c": Color("2f9e63"), "i": "store", "t": "Tienda 24/7"},
	{"c": Color("c2338f"), "i": "music", "t": "Club nocturno"}, {"c": Color("2e5fb8"), "i": "shield", "t": "Comisaría"},
	{"c": RED, "i": "aid", "t": "Hospital"}, {"c": Color("d98b2b"), "i": "shirt", "t": "Tienda de ropa"},
	{"c": Color("737d83"), "i": "cross", "t": "Armería"},
]



var _fonts := {}


## Fuentes de la hoja en caché (crear una FontVariation por fotograma sería un desperdicio).
func _font(kind: String, spacing := 0.0) -> Font:
	var key := "%s|%s" % [kind, spacing]
	if not _fonts.has(key):
		match kind:
			"cond_bold":
				_fonts[key] = UiStyle.cond_bold(spacing)
			"body":
				_fonts[key] = UiStyle.body(spacing)
			_:
				_fonts[key] = UiStyle.cond_semi(spacing)
	return _fonts[key]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_targets()
	clip_contents = true  # el radar recorta el mapa a su ventana (el mapa completo lo apaga en _ready: sus apuntes van al costado)
	_build_route()
	_build_rings()
	_build_houses()


func _ready() -> void:
	if mode == Mode.FULL:
		clip_contents = false  # el mapa completo ya dibuja su propio fondo y borde; los apuntes de Nash salen a su derecha


func _exit_tree() -> void:
	_fonts.clear()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_elapsed += delta
	queue_redraw()


## Punto de la ruta de la misión (0 = salida del terminal, 1 = garita de Cráter) y su rumbo (rad, 0 = norte, horario).
func route_point(fraction: float) -> Dictionary:
	var total := _cum[_cum.size() - 1]
	var d := clampf(fraction, 0.0, 1.0) * total
	var i := 1
	while i < _cum.size() - 1 and _cum[i] < d:
		i += 1
	var a := _route[i - 1]
	var b := _route[i]
	var span := maxf(_cum[i] - _cum[i - 1], 0.001)
	var dir := b - a
	return {"pos": a.lerp(b, clampf((d - _cum[i - 1]) / span, 0.0, 1.0)), "angle": atan2(dir.x, -dir.y)}


# ---------- ubicaciones interactivas ----------

func _build_targets() -> void:
	var names := {"scissors": ["Barbería", "Corte y afeitado, abierto hasta tarde."], "store": ["Tienda 24/7", "Abarrotes, agua y coca a cualquier hora."],
			"music": ["Club nocturno", "Música y ruido hasta el amanecer."], "shield": ["Comisaría", "Policía de La Cruz."],
			"aid": ["Hospital", "Atención de emergencias de la ciudad."], "shirt": ["Tienda de ropa", "Abrigos y cascos para la altura."],
			"cross": ["Armería", "Cerrada por la huelga."]}
	for poi: Dictionary in _pois:
		var info: Array = names[poi["i"]]
		_targets.append({"p": poi["p"], "r": 20.0, "name": info[0], "info": info[1]})
	for step_index in 4:
		var points := [Vector2(960, 900), Vector2(372, 560), Vector2(781, 50), Vector2(978, 718)]
		var step: Dictionary = _steps[step_index]
		_targets.append({"p": points[step_index], "r": 24.0, "name": "%s · %s" % [step["n"], step["t"]], "info": step["d"]})
	_targets.append({"p": TERMINAL_MARK, "r": 38.0, "name": "Terminal Altiplano", "info": "Aquí llegaste. De aquí salen los taxis a La Cruz."})
	_targets.append({"p": Vector2(715, 80), "r": 46.0, "name": "Cráter S.A.A. · Garita", "info": "La empresa. La negociación es arriba, en la sala."})
	_targets.append({"p": Vector2(896, 100), "r": 28.0, "name": "Castillo de Lourdes", "info": "La torre blanca iluminada sobre su cerro."})
	_targets.append({"p": Vector2(923, 755), "r": 36.0, "name": "Plaza Los Mineros", "info": "Donde termina todo, pase lo que pase."})
	_targets.append({"p": Vector2(173, 506), "r": 80.0, "name": "Laguna Gris", "info": "Agua oscura bajo el cerro."})


func _target_at(design_point: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in _targets.size():
		var d: float = (_targets[i]["p"] as Vector2).distance_to(design_point)
		if d <= float(_targets[i]["r"]) and d < best_d:
			best = i
			best_d = d
	return best


func _gui_input(event: InputEvent) -> void:
	if mode != Mode.FULL:
		return
	if event is InputEventMouseMotion:
		_mouse = event.position
		_hover = _target_at(_mouse / maxf(_scale, 0.001))
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover >= 0 else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _target_at(event.position / maxf(_scale, 0.001))
		_selected = -1 if hit == _selected else hit
		accept_event()


func _draw_selection() -> void:
	if _hover >= 0 and _hover != _selected:
		draw_arc(_targets[_hover]["p"], float(_targets[_hover]["r"]) * 0.8 + 6.0, 0.0, TAU, 32, Color(WHITE, 0.9), 3.0, true)
	if _selected < 0:
		return
	var to: Vector2 = _targets[_selected]["p"]
	var length := nash.distance_to(to)
	var d := fposmod(_elapsed * 40.0, 24.0)
	while d < length:
		var a := nash.lerp(to, d / length)
		var b := nash.lerp(to, minf(d + 10.0, length) / length)
		draw_line(a, b, Color("f0a94a"), 3.0)
		d += 24.0
	var pulse := fposmod(_elapsed, 1.5) / 1.5
	draw_arc(to, float(_targets[_selected]["r"]) * 0.8 + 6.0 + pulse * 14.0, 0.0, TAU, 32, Color("f0a94a", 1.0 - pulse), 3.0, true)


## Cuadro con el nombre y la descripción de la ubicación bajo el ratón (o de la elegida), en pantalla (no en el lienzo del mapa).
func _draw_tooltip() -> void:
	var index := _hover if _hover >= 0 else _selected
	if index < 0:
		return
	var t: Dictionary = _targets[index]
	var title_font := _font("cond_bold", 1.0)
	var body_font := _font("body")
	var title_size := 22
	var body_size := 15
	var w := maxf(title_font.get_string_size(t["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x,
			body_font.get_string_size(t["info"], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size).x) + 24.0
	var h := 80.0
	var at: Vector2 = (t["p"] as Vector2) * _scale + Vector2(18, 18)
	at.x = minf(at.x, size.x - w - 8.0)
	at.y = minf(at.y, size.y - h - 8.0)
	draw_rect(Rect2(at, Vector2(w, h)), Color(0.03, 0.05, 0.09, 0.96))
	draw_rect(Rect2(at, Vector2(3, h)), RED)
	draw_string(title_font, at + Vector2(14, 25), t["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, WHITE)
	draw_string(body_font, at + Vector2(14, 48), t["info"], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, Color(GREY, 0.9))
	var hint := "clic: " + ("quitar marca" if index == _selected else "marcar camino")
	draw_string(_font("cond_semi", 1.0), at + Vector2(14, 70), hint.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("f0a94a"))


## Franja de la leyenda bajo el mapa: los iconos con su nombre, en una fila.
## Apuntes de Nash (a la derecha del mapa, fuera de él: no tapa rótulos): los factos ya pensados con Q, para llegar a la negociación
## sabiendo qué buscar.
func _draw_notes() -> void:
	var ids: Array[String] = ConsequenceManager.all_facts()
	if ids.is_empty():
		return
	var heard: Array[String] = ConsequenceManager.facts_heard
	var at := Vector2(MAP_SIZE.x + 24, 0)
	var w := 470.0
	var h := 96.0 + 30.0 * ids.size()
	draw_rect(Rect2(at, Vector2(w, h)), Color(INK, 0.97))
	draw_rect(Rect2(at, Vector2(w, h)), Color(RED, 0.9), false, 2.0)
	draw_rect(Rect2(at, Vector2(4, h)), RED)
	var count := 0
	for id in ids:
		if heard.has(id):
			count += 1
	draw_string(_font("cond_bold", 2.0), at + Vector2(20, 34), "APUNTES DE NASH", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, WHITE)
	draw_string(_font("cond_semi", 1.0), at + Vector2(w - 20, 34), "%d / %d" % [count, ids.size()], HORIZONTAL_ALIGNMENT_RIGHT, -1, 22, RED_LIGHT)
	draw_string(_font("cond_semi", 1.0), at + Vector2(20, 62), "Q · PENSAR COMO NASH: PREPARA LA NEGOCIACIÓN", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("f0a94a"))
	var y := at.y + 96.0
	for id in ids:
		var known := heard.has(id)
		var title := str(DialogueManager.nodes.get(id, {}).get("factTitle", id)) if known else "· · ·"
		draw_circle(Vector2(at.x + 28, y - 7), 6.0, RED if known else Color(GREY, 0.25))
		draw_string(_font("cond_semi", 1.0), Vector2(at.x + 44, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, GREY if known else Color(GREY, 0.4))
		y += 30.0


func _draw_legend_strip() -> void:
	draw_rect(Rect2(0, 1080, 1400, 50), Color(INK, 0.97))
	draw_line(Vector2(0, 1080), Vector2(1400, 1080), Color(RED, 0.8), 2.0)
	var x := 24.0
	for entry: Dictionary in _legend:
		_draw_poi(Vector2(x + 15, 1105), entry["c"], entry["i"], 30.0)
		draw_string(_font("cond_semi", 1.0), Vector2(x + 38, 1112), entry["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, GREY)
		x += 48.0 + _font("cond_semi", 1.0).get_string_size(entry["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 14.0


# ---------- geometría ----------

static func _bez(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, n := 24) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(1, n + 1):
		var t := float(k) / n
		var u := 1.0 - t
		out.append(u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3)
	return out


static func _ellipse(c: Vector2, rx: float, ry: float, n := 56) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n + 1:
		var a := TAU * float(k) / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _build_route() -> void:
	_route = PackedVector2Array([Vector2(1013, 939), Vector2(1013, 982), Vector2(830, 982)])
	_route.append_array(_bez(Vector2(830, 982), Vector2(640, 982), Vector2(450, 930), Vector2(340, 740)))
	_route.append_array(_bez(Vector2(340, 740), Vector2(352, 640), Vector2(372, 540), Vector2(395, 420)))
	_route.append_array(_bez(Vector2(395, 420), Vector2(412, 340), Vector2(423, 265), Vector2(432, 195)))
	_route.append(Vector2(700, 96))
	_route.append(Vector2(760, 70))
	_cum = PackedFloat32Array([0.0])
	for i in range(1, _route.size()):
		_cum.append(_cum[i - 1] + _route[i].distance_to(_route[i - 1]))


func _build_rings() -> void:
	for ring in [[Vector2(896, 100), [70, 100, 135, 175]], [Vector2(173, 506), [160, 200, 250]],
			[Vector2(100, 120), [120, 170, 230, 300]], [Vector2(1176, 209), [190, 240]]]:
		var radii: Array = ring[1]
		for i in radii.size():
			_rings.append({"pts": _ellipse(ring[0], radii[i], radii[i] * 0.78), "op": 0.9 - i * 0.12})
	for i in 4:
		var r := 380.0 + i * 60.0
		_rings.append({"pts": _ellipse(TAJO_CENTER, r * 1.1, r * 0.72), "op": 0.5 - i * 0.08})


## Casas encendidas (semilla fija: siempre el mismo reparto), en dos mallas de cuadritos de 3×3.
func _build_houses() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var clusters := [[1176, 209, 150, 100, 300], [1024, 800, 200, 120, 560], [150, 835, 125, 110, 230], [752, 1052, 240, 55, 170],
			[1255, 745, 95, 75, 120], [1250, 560, 125, 100, 170], [715, 116, 48, 22, 44]]
	var seen := {}
	var lit := PackedVector2Array()
	var dim := PackedVector2Array()
	for c: Array in clusters:
		for _i in int(c[4]):
			var a := rng.randf() * TAU
			var r := pow(rng.randf(), 0.65)
			var x := roundf((c[0] + cos(a) * c[2] * r) / 6.0) * 6.0
			var y := roundf((c[1] + sin(a) * c[3] * r) / 6.0) * 6.0
			var key := Vector2(x, y)
			if seen.has(key):
				continue
			seen[key] = true
			(lit if rng.randf() < 0.7 else dim).append(key)
	_lit = _dots(lit)
	_dim = _dots(dim)


static func _dots(points: PackedVector2Array) -> PackedVector2Array:
	var lines := PackedVector2Array()
	for p in points:
		lines.append(p + Vector2(0, 1.5))
		lines.append(p + Vector2(3, 1.5))
	return lines


# ---------- dibujo ----------

func _draw() -> void:
	if mode == Mode.MINI:
		var k := minf(size.x / 360.0, size.y / 230.0) * 0.5  # la ventana del radar es 360×230 de la hoja y el mapa va a media escala
		draw_rect(Rect2(Vector2.ZERO, size), BG)
		_base = Transform2D(Vector2(k, 0), Vector2(0, k), size / 2.0 - nash * k)
		draw_set_transform_matrix(_base)
		_draw_map(false)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		_draw_vignette(0.7)
		return
	var s := minf(size.x / WINDOW.x, size.y / WINDOW.y)
	_scale = s
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.94))
	_base = Transform2D(Vector2(s, 0), Vector2(0, s), Vector2.ZERO)
	draw_set_transform_matrix(_base)
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color(BG, 0.96))
	_draw_map(true)
	_draw_selection()
	_draw_notes()
	_draw_legend_strip()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(Vector2.ZERO, size), Color(RED, 0.9), false, 2.0)
	_draw_tooltip()


func _draw_vignette(strength: float) -> void:
	var edge := Color(0.03, 0.05, 0.09, strength)
	var w := size.x
	var h := size.y
	var band := minf(w, h) * 0.22
	for i in 6:
		var a := strength * pow(1.0 - float(i) / 6.0, 2.0) * 0.55
		var c := Color(edge.r, edge.g, edge.b, a)
		var t := band / 6.0
		draw_rect(Rect2(0, i * t, w, t), c)
		draw_rect(Rect2(0, h - (i + 1) * t, w, t), c)
		draw_rect(Rect2(i * t, 0, t, h), c)
		draw_rect(Rect2(w - (i + 1) * t, 0, t, h), c)


func _draw_map(full: bool) -> void:
	for ring: Dictionary in _rings:
		draw_polyline(ring["pts"], Color(0.149, 0.22, 0.29, ring["op"]), 1.2)
	# Laguna Gris
	draw_colored_polygon(_ellipse(Vector2(173, 506), 132, 98), Color("142231"))
	draw_polyline(_ellipse(Vector2(173, 506), 132, 98), Color("2f4a5e"), 1.5)
	draw_colored_polygon(_ellipse(Vector2(173, 506), 115, 84), Color("1e3a4d"))
	draw_polyline(_ellipse(Vector2(173, 506), 115, 84), Color("3f6c86"), 2.0)
	_draw_tajo()
	_draw_roads()
	if _dim.size() > 0:
		draw_multiline(_dim, Color("9a7236", 0.55), 3.0)
	if _lit.size() > 0:
		draw_multiline(_lit, Color("f0a94a", 0.92), 3.0)
	_draw_route()
	# zona bloqueada (franja de rayas rojas al este)
	draw_rect(Rect2(1366, 0, 34, 1080), Color(RED, 0.16))
	for y in range(-40, 1100, 10):
		draw_line(Vector2(1366, y + 34), Vector2(1400, y), Color(RED, 0.4), 3.0)
	draw_line(Vector2(1367, 0), Vector2(1367, 1080), RED, 2.0)
	_draw_landmarks()
	for poi: Dictionary in _pois:
		_draw_poi(poi["p"], poi["c"], poi["i"], 30.0)
	if full:
		_draw_labels()
	_draw_markers(full)
	_draw_nash()


func _draw_tajo() -> void:
	var fills := ["2a2e36", "7a6a5e", "6e5f54", "826f61", "65564c", "756254", "594b42", "6b5a4d", "4b3e37", "5c4c42", "3e332e", "4a3c35"]
	draw_set_transform_matrix(get_canvas_transform_for_draw() * Transform2D(TAJO_ROT, TAJO_CENTER))
	draw_colored_polygon(_ellipse(Vector2.ZERO, 360, 230), Color(0.72, 0.47, 0.24, 0.12))  # resplandor
	for i in fills.size():
		var k := 1.0 - i * 0.082
		var pts := _ellipse(Vector2.ZERO, 345.0 * k + 4.0, 215.0 * k + 4.0, 72)
		draw_colored_polygon(pts, Color(fills[i]))
		draw_polyline(pts, Color(0.03, 0.05, 0.09, 0.55), 1.0)
	draw_set_transform_matrix(get_canvas_transform_for_draw())


## Transformación base del dibujo actual (la del radar o la del mapa), para volver a ella tras girar un trozo.
var _base := Transform2D.IDENTITY


func get_canvas_transform_for_draw() -> Transform2D:
	return _base


func _draw_roads() -> void:
	var grey := Color("5a6978")
	draw_polyline(PackedVector2Array([Vector2(384, 989), Vector2(1368, 989)]), grey, 7.0)
	var ring_road := PackedVector2Array([Vector2(890, 622)])
	ring_road.append_array(_bez(Vector2(890, 622), Vector2(1080, 585), Vector2(1290, 640), Vector2(1360, 760)))
	ring_road.append(Vector2(1368, 980))
	draw_polyline(ring_road, Color("4a5968"), 5.0)
	draw_polyline(PackedVector2Array([Vector2(1336, 187), Vector2(896, 668)]), Color("4a5968"), 5.0)
	var side := Color("3d4c5b")
	for seg in [[1090, 195, 1190, 228], [1190, 228, 1272, 214], [1190, 228, 1204, 266], [850, 775, 1030, 885], [790, 870, 975, 792],
			[1184, 850, 1192, 955], [1140, 745, 1176, 842], [1060, 700, 1110, 640], [1240, 820, 1330, 880]]:
		draw_line(Vector2(seg[0], seg[1]), Vector2(seg[2], seg[3]), side, 4.0)
	# Carretera del Cobre
	var cobre := PackedVector2Array([Vector2(456, 0)])
	cobre.append_array(_bez(Vector2(456, 0), Vector2(448, 60), Vector2(441, 125), Vector2(432, 195)))
	cobre.append_array(_bez(Vector2(432, 195), Vector2(423, 265), Vector2(412, 340), Vector2(395, 420)))
	cobre.append_array(_bez(Vector2(395, 420), Vector2(372, 540), Vector2(352, 640), Vector2(340, 740)))
	cobre.append_array(_bez(Vector2(340, 740), Vector2(325, 880), Vector2(250, 990), Vector2(120, 1040)))
	cobre.append_array(_bez(Vector2(120, 1040), Vector2(70, 1058), Vector2(30, 1066), Vector2(0, 1070)))
	draw_polyline(cobre, Color("7a5a22"), 17.0, true)
	draw_polyline(cobre, Color("d2a044"), 11.0, true)


func _draw_route() -> void:
	draw_polyline(_route, Color(RED, 0.22), 18.0, true)
	draw_polyline(_route, RED, 7.0, true)
	# puntos blancos que corren a lo largo de la ruta (3 de largo, cada 20)
	var total := _cum[_cum.size() - 1]
	var d := fposmod(_elapsed * 14.0, 20.0)
	while d < total:
		var a: Dictionary = route_point(d / total)
		var b: Dictionary = route_point(minf(d + 3.0, total) / total)
		draw_line(a["pos"], b["pos"], Color(WHITE, 0.9), 2.0)
		d += 20.0


func _draw_landmarks() -> void:
	# garita de Cráter S.A.A.: cartel blanco con franja azul
	draw_rect(Rect2(715 - 42, 80 - 14, 84, 28), WHITE)
	draw_rect(Rect2(715 - 42, 80 - 14, 84, 28), Color("2e5fb8"), false, 3.0)
	draw_rect(Rect2(715 - 30, 78.5, 60, 3), Color("2e5fb8"))
	# castillo de Lourdes
	draw_circle(Vector2(896, 100), 22.0, Color(1, 1, 1, 0.1))
	_draw_tower(Vector2(896, 100), 30.0)
	# terminal
	draw_rect(Rect2(TERMINAL_MARK - Vector2(32, 24), Vector2(64, 48)), Color("3a2a20"))
	draw_rect(Rect2(TERMINAL_MARK - Vector2(32, 24), Vector2(64, 48)), Color("c86f3a"), false, 3.0)
	_draw_bus(TERMINAL_MARK, 26.0)
	# plaza Los Mineros
	draw_rect(Rect2(Vector2(923, 755) - Vector2(30, 22), Vector2(60, 44)), Color("2f5a41"))
	draw_rect(Rect2(Vector2(923, 755) - Vector2(30, 22), Vector2(60, 44)), Color("4e8a66"), false, 2.0)
	_draw_tree(Vector2(923, 755), 24.0)


func _draw_markers(_full: bool) -> void:
	var pulse := fposmod(_elapsed, 2.0) / 2.0
	var m1 := Vector2(960, 900)
	draw_arc(m1, 20.0 * (1.0 + pulse * 0.9), 0.0, TAU, 32, Color(RED, 0.8 * (1.0 - pulse)), 2.0, true)
	for m in [[m1, RED, "1"], [Vector2(372, 560), RED, "2"], [Vector2(781, 50), RED, "3"], [Vector2(978, 718), Color("2f9e63"), "4"]]:
		_draw_number(m[0], m[1], m[2], 38.0)


func _draw_number(center: Vector2, color: Color, text: String, diameter: float) -> void:
	draw_circle(center, diameter / 2.0, WHITE)
	draw_circle(center, diameter / 2.0 - 3.0, color)
	var font := _font("cond_bold")
	draw_string(font, center + Vector2(-diameter / 2.0, 7.5), text, HORIZONTAL_ALIGNMENT_CENTER, diameter, 22, WHITE)


func _draw_nash() -> void:
	var pulse := fposmod(_elapsed, 2.0) / 2.0
	draw_arc(nash, 23.0 * (1.0 + pulse * 0.9), 0.0, TAU, 32, Color(WHITE, 0.8 * (1.0 - pulse)), 2.0, true)
	draw_arc(nash, 23.0, 0.0, TAU, 32, Color(WHITE, 0.55), 2.0, true)
	# flecha de navegación: triángulo con muesca, girado hacia donde mira
	var local := PackedVector2Array([Vector2(0, -15), Vector2(11, 12), Vector2(0, 6), Vector2(-11, 12)])
	var pts := PackedVector2Array()
	for p in local:
		pts.append(nash + p.rotated(nash_angle))
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0, 2))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.55))
	draw_colored_polygon(pts, WHITE)


func _draw_labels() -> void:
	var f34 := _font("cond_semi", 11.0)
	_text(f34, Vector2(1176, 104 + 26), "LA CRUZ", 34, GREY, true)
	_text(_font("cond_semi", 12.0), Vector2(1064, 604 + 28), "CASCO VIEJO", 36, GREY, true)
	_text(_font("cond_semi", 5.0), Vector2(1296, 700 + 18), "SAN TELMO", 24, Color("c4cbd2"), true)
	_text(_font("cond_semi", 10.0), Vector2(150, 802 + 26), "PAMPA ROJA", 34, GREY, true)
	_text(_font("cond_semi", 10.0), Vector2(700, 1040 + 26), "VILLA ESCORIA", 34, GREY, true)
	_text(_font("cond_semi", 5.0), Vector2(173, 506 + 8), "LAGUNA GRIS", 24, Color("9cc3d9"), true)
	_text(_font("cond_semi", 2.0), Vector2(700, 22 + 12), "CRÁTER S.A.A. · GARITA", 16, GREY, true)
	_text(_font("cond_semi", 2.0), Vector2(500, 44 + 12), "↑ A VILLA ARRIBA", 16, Color("f0a94a"), false)
	_text(_font("cond_semi", 1.0), Vector2(896, 140 + 12), "Castillo de Lourdes", 16, Color("c4cbd2"), true)
	_text(_font("cond_semi", 4.0), Vector2(1013, 962 + 14), "TERMINAL ALTIPLANO", 17, WHITE, true)
	_text(_font("cond_semi", 2.0), Vector2(1030, 640 + 12), "AV. DEL ANILLO", 16, Color("aeb7c0"), false)
	_text(_font("cond_semi", 4.0), Vector2(600, 996 + 14), "AV. LA VETA", 17, Color("c4cbd2"), false)
	_text(_font("cond_semi", 2.0), Vector2(962, 742 + 14), "PLAZA LOS MINEROS", 17, Color("9ad9b4"), false)
	_rotated_text(_font("cond_semi", 4.0), Vector2(300, 700), "CARRETERA DEL COBRE", 17, Color("ebc174"), deg_to_rad(-80.0))
	_rotated_text(_font("cond_bold", 10.0), Vector2(1383, 540), "ZONA BLOQUEADA", 20, RED_LIGHT, deg_to_rad(-90.0))
	# tajo
	var m := _base * Transform2D(TAJO_ROT, TAJO_CENTER)
	draw_set_transform_matrix(m)
	_text(_font("cond_bold", 5.0), Vector2(0, -2), "TAJO LA ESPERANZA", 54, Color("eadbcb"), true)
	_text(_font("cond_semi", 6.0), Vector2(0, 30), "ZONA DE VOLADURA · SIN ACCESO", 22, Color("e3a15a"), true)
	draw_set_transform_matrix(_base)
	# etapas de la ruta
	_callout(Vector2(24, 690), "B", ["EL TAJO: curva abierta y", "2 horquillas"])
	_callout(Vector2(36, 300), "C", ["bajada a la garita"])
	_callout(Vector2(1090, 944), "A", ["URBANO (0–70 m)"])


func _callout(at: Vector2, letter: String, lines: Array) -> void:
	draw_circle(at + Vector2(12, 12), 12.0, RED)
	draw_string(_font("cond_bold"), at + Vector2(0, 18), letter, HORIZONTAL_ALIGNMENT_CENTER, 24.0, 15, WHITE)
	for i in lines.size():
		_text(_font("cond_semi", 1.0), at + Vector2(36, 18 + i * 19), lines[i], 17, Color("e7eaee"), false)


func _text(font: Font, pos: Vector2, text: String, font_size: int, color: Color, centered: bool) -> void:
	var offset := Vector2.ZERO
	if centered:
		offset.x = -font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0
	var p := pos + offset
	var shade := Color(0.043, 0.07, 0.125, 0.9)
	for d in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5), Vector2(0, 2.5)]:
		draw_string(font, p + d, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, shade)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _rotated_text(font: Font, pos: Vector2, text: String, font_size: int, color: Color, angle: float) -> void:
	draw_set_transform_matrix(_base * Transform2D(angle, pos))
	_text(font, Vector2(0, 6), text, font_size, color, true)
	draw_set_transform_matrix(_base)


## Panel lateral del mapa completo (x 1400–1920): título, los cuatro pasos, la leyenda de trazos y los iconos.
func _draw_side_panel() -> void:
	draw_rect(Rect2(1400, 0, 520, 1080), INK)
	draw_line(Vector2(1401.5, 0), Vector2(1401.5, 1080), RED, 3.0)
	var x := 1444.0
	draw_string(_font("cond_bold", 3.0), Vector2(x, 112), "MAPA", HORIZONTAL_ALIGNMENT_LEFT, -1, 80, WHITE)
	draw_string(_font("cond_semi", 8.0), Vector2(x, 154), "CERRO DE PASCO", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, RED_LIGHT)
	var y := 216.0
	for step: Dictionary in _steps:
		_draw_number(Vector2(x + 19, y + 19), step["c"], step["n"], 38.0)
		draw_string(_font("cond_bold", 1.0), Vector2(x + 54, y + 20), step["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, WHITE)
		draw_string(_font("body"), Vector2(x + 54, y + 44), step["d"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(GREY, 0.85))
		y += 76.0
	for i in 60:
		draw_line(Vector2(x + i * 5.5, y), Vector2(x + i * 5.5 + 5.5, y), Color(0.84, 0.84, 0.85, 0.35 * (1.0 - i / 60.0)), 1.0)
	y += 44.0
	var f22 := _font("cond_semi", 1.5)
	draw_rect(Rect2(x, y - 14, 44, 6), RED)
	draw_string(f22, Vector2(x + 60, y), "Ruta de la misión", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GREY)
	y += 40.0
	draw_rect(Rect2(x, y - 14, 44, 8), Color("d2a044"))
	draw_string(f22, Vector2(x + 60, y), "Carretera del Cobre", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GREY)
	y += 40.0
	var arrow := PackedVector2Array([Vector2(x + 22, y - 24), Vector2(x + 31, y - 2), Vector2(x + 22, y - 8), Vector2(x + 13, y - 2)])
	draw_colored_polygon(arrow, WHITE)
	draw_string(f22, Vector2(x + 60, y), "Nash / posición actual", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GREY)
	y += 40.0
	draw_rect(Rect2(x, y - 22, 44, 22), Color(RED, 0.2))
	draw_rect(Rect2(x, y - 22, 44, 22), RED, false, 2.0)
	draw_string(f22, Vector2(x + 60, y), "Zona bloqueada", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GREY)
	y += 40.0
	draw_rect(Rect2(x + 10, y - 20, 6, 6), Color("f0a94a"))
	draw_rect(Rect2(x + 20, y - 14, 6, 6), Color("f0a94a"))
	draw_rect(Rect2(x + 30, y - 20, 6, 6), Color("9a7236"))
	draw_string(f22, Vector2(x + 60, y), "Casas encendidas", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GREY)
	y += 50.0
	for i in _legend.size():
		var col := i % 2
		var row := i / 2
		var at := Vector2(x + col * 220.0, y + row * 42.0)
		_draw_poi(at + Vector2(15, -8), _legend[i]["c"], _legend[i]["i"], 30.0)
		draw_string(f22, at + Vector2(42, 0), _legend[i]["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, GREY)
	draw_string(_font("cond_bold", 5.0), Vector2(x, 944), "NOTA", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, RED_LIGHT)
	var note := "Ciudad minera andina inspirada en Cerro de Pasco; nombres inventados. Esquema comprimido, no a escala."
	draw_multiline_string(_font("body"), Vector2(x, 970), note, HORIZONTAL_ALIGNMENT_LEFT, 432.0, 14, -1, Color(GREY, 0.8))
	# cerrar
	draw_rect(Rect2(24, 24, 34, 34), Color(WHITE, 0.0))
	draw_rect(Rect2(24, 24, 34, 34), WHITE, false, 2.0)
	draw_string(_font("cond_bold"), Vector2(24, 50), "M", HORIZONTAL_ALIGNMENT_CENTER, 34.0, 22, WHITE)
	draw_string(_font("cond_semi", 3.0), Vector2(70, 49), "CERRAR MAPA", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GREY)


# ---------- iconos de los puntos de interés ----------

func _draw_poi(center: Vector2, color: Color, kind: String, diameter: float) -> void:
	draw_circle(center + Vector2(0, 1.5), diameter / 2.0, Color(0, 0, 0, 0.45))
	draw_circle(center, diameter / 2.0, WHITE)
	draw_circle(center, diameter / 2.0 - 2.0, color)
	var u := diameter / 30.0
	match kind:
		"scissors":
			draw_line(center + Vector2(-5, -6) * u, center + Vector2(5, 6) * u, WHITE, 2.0 * u)
			draw_line(center + Vector2(5, -6) * u, center + Vector2(-5, 6) * u, WHITE, 2.0 * u)
			draw_arc(center + Vector2(-5, 6) * u, 2.4 * u, 0, TAU, 10, WHITE, 1.5 * u)
			draw_arc(center + Vector2(5, 6) * u, 2.4 * u, 0, TAU, 10, WHITE, 1.5 * u)
		"store":
			draw_rect(Rect2(center + Vector2(-6, -1) * u, Vector2(12, 8) * u), WHITE)
			draw_colored_polygon(PackedVector2Array([center + Vector2(-8, -1) * u, center + Vector2(-5, -7) * u, center + Vector2(5, -7) * u, center + Vector2(8, -1) * u]), WHITE)
			draw_rect(Rect2(center + Vector2(-1.5, 2) * u, Vector2(3, 5) * u), color)
		"music":
			draw_circle(center + Vector2(-2.5, 5) * u, 3.0 * u, WHITE)
			draw_line(center + Vector2(0, 5) * u, center + Vector2(0, -7) * u, WHITE, 2.0 * u)
			draw_line(center + Vector2(0, -7) * u, center + Vector2(6, -4) * u, WHITE, 2.4 * u)
		"shirt":
			draw_colored_polygon(PackedVector2Array([center + Vector2(-4, -7) * u, center + Vector2(4, -7) * u, center + Vector2(9, -3) * u,
					center + Vector2(6, 0) * u, center + Vector2(5, -1) * u, center + Vector2(5, 7) * u, center + Vector2(-5, 7) * u,
					center + Vector2(-5, -1) * u, center + Vector2(-6, 0) * u, center + Vector2(-9, -3) * u]), WHITE)
		"shield":
			draw_colored_polygon(PackedVector2Array([center + Vector2(-6, -6) * u, center + Vector2(6, -6) * u, center + Vector2(6, 1) * u,
					center + Vector2(0, 8) * u, center + Vector2(-6, 1) * u]), WHITE)
			draw_line(center + Vector2(-3, 0) * u, center + Vector2(-0.5, 3) * u, color, 1.8 * u)
			draw_line(center + Vector2(-0.5, 3) * u, center + Vector2(3.5, -3) * u, color, 1.8 * u)
		"aid":
			draw_rect(Rect2(center + Vector2(-2.5, -7) * u, Vector2(5, 14) * u), WHITE)
			draw_rect(Rect2(center + Vector2(-7, -2.5) * u, Vector2(14, 5) * u), WHITE)
		"cross":
			draw_arc(center, 6.0 * u, 0, TAU, 16, WHITE, 1.6 * u)
			for d in [Vector2(0, -9), Vector2(0, 9), Vector2(-9, 0), Vector2(9, 0)]:
				draw_line(center + d * 0.55 * u, center + d * u, WHITE, 1.6 * u)


func _draw_bus(center: Vector2, h: float) -> void:
	var u := h / 26.0
	draw_rect(Rect2(center + Vector2(-11, -9) * u, Vector2(22, 17) * u), WHITE)
	draw_rect(Rect2(center + Vector2(-8, -6) * u, Vector2(16, 6) * u), Color("3a2a20"))
	draw_circle(center + Vector2(-6, 9) * u, 2.2 * u, WHITE)
	draw_circle(center + Vector2(6, 9) * u, 2.2 * u, WHITE)


func _draw_tree(center: Vector2, h: float) -> void:
	var u := h / 24.0
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -11) * u, center + Vector2(8, 3) * u, center + Vector2(-8, 3) * u]), Color("bfe3cc"))
	draw_rect(Rect2(center + Vector2(-1.5, 3) * u, Vector2(3, 7) * u), Color("bfe3cc"))


func _draw_tower(center: Vector2, h: float) -> void:
	var u := h / 30.0
	draw_rect(Rect2(center + Vector2(-7, -4) * u, Vector2(14, 14) * u), WHITE)
	for dx in [-8.0, -2.0, 4.0]:
		draw_rect(Rect2(center + Vector2(dx, -10) * u, Vector2(4, 6) * u), WHITE)
	draw_rect(Rect2(center + Vector2(-1.8, 3) * u, Vector2(3.6, 7) * u), Color("2a2e36"))
