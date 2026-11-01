extends Node3D
## Matriz 2x2 de pagos (Empresa, Sindicato) escrita con luz sobre el ventanal de la sala (Label3D).
## Se ve como una tabla de verdad: los jugadores (EMPRESA a la izquierda, SINDICATO arriba), sus estrategias, las cuatro celdas con los
## pagos y líneas finas que la enmarcan y la parten en cuatro. Todo el conjunto se centra en el nodo (que está en el centro del
## ventanal) midiendo el ancho real de cada texto: antes los rótulos de las filas quedaban colgando a la izquierda y la matriz se veía
## corrida (y cortada en el plano de las decisiones).
## play_write_sequence(): "escribe" la matriz: primero las líneas, después los rótulos y las celdas una por una.
## play_backward_induction(): poda las ramas que no son equilibrio y resalta (4 %, Negocia) en amarillo.
## show_pareto_deal(): la celda (8 %, Negocia) pasa a 122 / 73 en verde (la mejora de Pareto) y el equilibrio de antes queda tenue.

const COLOR_NORMAL := Color(1, 1, 1)
const COLOR_EQUILIBRIUM := Color(1.0, 0.85, 0.1)
const COLOR_PARETO := Color(0.2, 1.0, 0.4)
const DIM := Color(1, 1, 1, 0.12)
## Color de las líneas de la tabla y de los nombres de los jugadores (un celeste tenue: no compite con los números).
const LINE_COLOR := Color(0.62, 0.82, 1.0, 0.55)
const TITLE_COLOR := Color(0.7, 0.87, 1.0, 1.0)

## [oferta, respuesta] -> texto de pagos (Empresa / Sindicato), fuente: CLAUDE.md sección 1.
const PAYOFFS := {
	"8-negocia": "100 / 95",
	"8-huelga": "70 / 80",
	"4-negocia": "120 / 70",
	"4-huelga": "60 / 55",
}
## Pagos de la celda (8 %, Negocia) cuando el trato lleva cláusula de productividad y dos años de paz (CLAUDE.md §1).
const DEAL_PAYOFF := "122 / 73"
## Medidas de la tabla (m): centro de cada columna y fila de celdas, y cuánto mide cada celda.
const COL_X := {"negocia": -1.25, "huelga": 1.25}
const ROW_Y := {"8": 0.62, "4": -0.62}
const CELL_SIZE := Vector2(2.5, 1.24)
## Dónde queda el centro de todo el conjunto, en el marco del nodo (un poco abajo: el nodo está alto en el vidrio).
@export var content_center := Vector2(0.0, -0.45)

var cells: Dictionary = {}
var _headers: Array[Label3D] = []
var _pareto: Label3D
var _grid: Node3D
var _lines: Array[MeshInstance3D] = []
var _line_material: StandardMaterial3D
## Halo luminoso detrás de cada texto (los números "brillan" sobre el vidrio); sigue el color y la transparencia del texto.
var _halos: Dictionary = {}
var _halo_material: StandardMaterial3D
## Cuánto se ven las líneas (0-1).
var _lines_alpha := 0.0


func _ready() -> void:
	_grid = Node3D.new()
	_grid.name = "Grid"
	add_child(_grid)
	_build_lines()
	for key: String in PAYOFFS:
		var parts := key.split("-")
		cells[key] = _make_label(PAYOFFS[key], Vector3(COL_X[parts[1]], ROW_Y[parts[0]], 0), 72, true)
	var top := ROW_Y["8"] + CELL_SIZE.y * 0.5
	var left := COL_X["negocia"] - CELL_SIZE.x * 0.5
	_headers.append(_make_label("SINDICATO", Vector3(0.0, top + 0.82, 0), 46, false, TITLE_COLOR))
	_headers.append(_make_label("Negocia", Vector3(COL_X["negocia"], top + 0.32, 0), 48))
	_headers.append(_make_label("Huelga", Vector3(COL_X["huelga"], top + 0.32, 0), 48))
	var row_label_x := left - 0.95
	_headers.append(_make_label("EMPRESA", Vector3(row_label_x, top + 0.32, 0), 46, false, TITLE_COLOR))
	_headers.append(_make_label("Oferta 8 %", Vector3(row_label_x, ROW_Y["8"], 0), 48))
	_headers.append(_make_label("Oferta 4 %", Vector3(row_label_x, ROW_Y["4"], 0), 48))
	_pareto = _make_label("Antes 120 / 70  →  Ahora 122 / 73", Vector3(0, ROW_Y["4"] - CELL_SIZE.y * 0.5 - 0.62, 0), 56, true)
	_center_content()
	reset()


func _process(_delta: float) -> void:
	# El contorno de un Label3D no sigue a `modulate`: se iguala su transparencia para que no queden contornos sueltos.
	for label: Label3D in cells.values() + _headers + [_pareto]:
		label.outline_modulate.a = label.modulate.a
		var halo: MeshInstance3D = _halos.get(label)
		if halo != null:
			var glow := label.modulate
			glow.a = label.modulate.a * (0.32 if label.modulate.a > 0.5 else 0.12)
			halo.visible = glow.a > 0.01
			(halo.material_override as StandardMaterial3D).albedo_color = glow
	_line_material.albedo_color.a = LINE_COLOR.a * _lines_alpha
	for line in _lines:
		line.visible = _lines_alpha > 0.01


## ¿Hay algo escrito en el vidrio? (la sala esconde mientras tanto los pagos flotantes de la Visión, que se le montaban encima).
func is_showing() -> bool:
	return _lines_alpha > 0.01


func reset() -> void:
	for key: String in cells:
		(cells[key] as Label3D).text = PAYOFFS[key]  # por si la celda del 8 % quedó con los pagos del trato
	for label: Label3D in cells.values() + _headers + [_pareto]:
		label.modulate = Color(1, 1, 1, 0)
	_lines_alpha = 0.0


func play_write_sequence() -> void:
	reset()
	var tween := create_tween()
	tween.tween_property(self, "_lines_alpha", 1.0, 0.6)  # primero se traza la tabla
	for label: Label3D in _headers:
		tween.tween_property(label, "modulate", label.get_meta("tint", COLOR_NORMAL), 0.35)
	for key in ["8-negocia", "8-huelga", "4-negocia", "4-huelga"]:
		tween.tween_property(cells[key], "modulate", COLOR_NORMAL, 0.45)
	await tween.finished


func play_backward_induction() -> void:
	var tween := create_tween()
	# Se apagan las ramas dominadas, de abajo hacia arriba.
	for key in ["4-huelga", "8-huelga", "8-negocia"]:
		tween.tween_callback(Sfx.play.bind("swipe_off", -9.0))
		tween.tween_property(cells[key], "modulate", DIM, 0.6)
	tween.tween_callback(Sfx.play.bind("ping_ok", -7.0))
	tween.tween_property(cells["4-negocia"], "modulate", COLOR_EQUILIBRIUM, 0.6)
	await tween.finished


## La propuesta de Nash (SALA_PROPUESTA): el 8 % con cláusula de productividad y paz laboral. Es la fila del 8 % con "Negocia", pero con otros pagos
## (122 / 73 en vez de 100 / 95), así que esa celda se apaga, cambia de números y se enciende en verde (el óptimo de Pareto: la torta más grande).
## El equilibrio de antes (4 %, Negocia) queda tenue en amarillo: es lo que pasa si nadie se mueve.
func show_pareto_deal() -> void:
	for key: String in cells:
		cells[key].modulate = DIM
	cells["4-negocia"].modulate = Color(COLOR_EQUILIBRIUM.r, COLOR_EQUILIBRIUM.g, COLOR_EQUILIBRIUM.b, 0.5)
	_lines_alpha = maxf(_lines_alpha, 1.0)
	for label in _headers:
		if label.modulate.a < 0.5:
			label.modulate = label.get_meta("tint", COLOR_NORMAL)
	Sfx.play("chime_pareto", -7.0)
	var deal: Label3D = cells["8-negocia"]
	var tween := create_tween()
	tween.tween_property(deal, "modulate:a", 0.0, 0.3)
	tween.tween_callback(func() -> void: deal.text = DEAL_PAYOFF)
	tween.tween_property(deal, "modulate", COLOR_PARETO, 0.6)
	tween.tween_property(_pareto, "modulate", COLOR_PARETO, 0.8)
	await tween.finished


func _make_label(text: String, pos: Vector3, size: int, with_halo := false, tint := Color(1, 1, 1)) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = size
	label.pixel_size = 0.004
	label.outline_size = 12
	label.shaded = false
	label.render_priority = 5  # siempre después del cristal con lluvia (que difumina lo que tiene detrás)
	label.set_meta("tint", tint)  # el color con que aparece (los nombres de los jugadores, celestes)
	if tint != COLOR_NORMAL:
		label.outline_size = 8
	_grid.add_child(label)
	if with_halo:
		_add_halo(label, text)
	return label


## Las líneas de la tabla: el marco de las cuatro celdas y la cruz que las separa (quads finos, aditivos).
func _build_lines() -> void:
	_line_material = StandardMaterial3D.new()
	_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_line_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line_material.albedo_color = LINE_COLOR
	_line_material.render_priority = 4
	var w := CELL_SIZE.x * 2.0
	var h := CELL_SIZE.y * 2.0
	const THIN := 0.018
	for spec: Array in [
		[Vector3(0, h * 0.5, 0), Vector2(w, THIN)], [Vector3(0, -h * 0.5, 0), Vector2(w, THIN)], [Vector3(0, 0, 0), Vector2(w, THIN)],
		[Vector3(-w * 0.5, 0, 0), Vector2(THIN, h)], [Vector3(w * 0.5, 0, 0), Vector2(THIN, h)], [Vector3(0, 0, 0), Vector2(THIN, h)],
	]:
		var quad := QuadMesh.new()
		quad.size = spec[1]
		var line := MeshInstance3D.new()
		line.mesh = quad
		line.material_override = _line_material
		line.position = (spec[0] as Vector3) + Vector3(0, 0, -0.01)
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_grid.add_child(line)
		_lines.append(line)


## Mide el conjunto (cada texto con su fuente y su tamaño, más la tabla) y lo corre para que su centro caiga en `content_center`.
func _center_content() -> void:
	var box := Rect2(Vector2(-CELL_SIZE.x, -CELL_SIZE.y), CELL_SIZE * 2.0)
	for label: Label3D in cells.values() + _headers + [_pareto]:
		var font: Font = label.font if label.font != null else ThemeDB.fallback_font
		var size := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size) * label.pixel_size
		box = box.merge(Rect2(Vector2(label.position.x, label.position.y) - size * 0.5, size))
	_grid.position = Vector3(content_center.x - box.get_center().x, content_center.y - box.get_center().y, 0.0)


## Resplandor suave (quad aditivo con degradado radial) del tamaño del texto, un poco detrás.
func _add_halo(label: Label3D, text: String) -> void:
	if _halo_material == null:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
		gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])  # caída suave: sin borde visible
		var tex := GradientTexture2D.new()
		tex.gradient = gradient
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 128
		tex.height = 128
		_halo_material = StandardMaterial3D.new()
		_halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo_material.albedo_texture = tex
		_halo_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_halo_material.render_priority = 4
	var quad := QuadMesh.new()
	var width := float(text.length()) * label.font_size * label.pixel_size * 0.5
	quad.size = Vector2(maxf(width, 0.9) * 1.5, label.font_size * label.pixel_size * 2.4)
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	halo.mesh = quad
	halo.material_override = _halo_material.duplicate()
	halo.position = label.position + Vector3(0, 0, -0.02)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.visible = false
	_grid.add_child(halo)
	_halos[label] = halo
