extends Node3D
## Matriz 2x2 de pagos (Empresa, Sindicato) en 3D con Label3D.
## play_write_sequence(): "escribe" la matriz celda por celda.
## play_backward_induction(): poda las ramas que no son equilibrio y resalta (4 %, Negocia) en amarillo.
## show_pareto_deal(): muestra la mejora de Pareto 122 / 73 en verde.

const COLOR_NORMAL := Color(1, 1, 1)
const COLOR_EQUILIBRIUM := Color(1.0, 0.85, 0.1)
const COLOR_PARETO := Color(0.2, 1.0, 0.4)
const DIM := Color(1, 1, 1, 0.12)

## [oferta, respuesta] -> texto de pagos (Empresa / Sindicato), fuente: CLAUDE.md sección 1.
const PAYOFFS := {
	"8-negocia": "100 / 95",
	"8-huelga": "70 / 80",
	"4-negocia": "120 / 70",
	"4-huelga": "60 / 55",
}
const CELL_POS := {
	"8-negocia": Vector3(-1.3, 0.7, 0),
	"8-huelga": Vector3(1.3, 0.7, 0),
	"4-negocia": Vector3(-1.3, -0.7, 0),
	"4-huelga": Vector3(1.3, -0.7, 0),
}

var cells: Dictionary = {}
var _headers: Array[Label3D] = []
var _pareto: Label3D
## Halo luminoso detrás de cada texto (los números "brillan" sobre el vidrio); sigue el color y la transparencia del texto.
var _halos: Dictionary = {}
var _halo_material: StandardMaterial3D


func _ready() -> void:
	for key: String in PAYOFFS:
		cells[key] = _make_label(PAYOFFS[key], CELL_POS[key], 72, true)
	_headers.append(_make_label("Negocia", Vector3(-1.3, 1.7, 0), 48))
	_headers.append(_make_label("Huelga", Vector3(1.3, 1.7, 0), 48))
	_headers.append(_make_label("Oferta 8 %", Vector3(-3.3, 0.7, 0), 48))
	_headers.append(_make_label("Oferta 4 %", Vector3(-3.3, -0.7, 0), 48))
	_pareto = _make_label("Antes 120 / 70  →  Ahora 122 / 73", Vector3(0, -2.0, 0), 56, true)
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


func reset() -> void:
	for label: Label3D in cells.values() + _headers + [_pareto]:
		label.modulate = Color(1, 1, 1, 0)


func play_write_sequence() -> void:
	reset()
	var order: Array = _headers + [cells["8-negocia"], cells["8-huelga"], cells["4-negocia"], cells["4-huelga"]]
	var tween := create_tween()
	for label: Label3D in order:
		tween.tween_property(label, "modulate", COLOR_NORMAL, 0.5)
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


func show_pareto_deal() -> void:
	for key: String in cells:
		cells[key].modulate = DIM
	cells["4-negocia"].modulate = COLOR_EQUILIBRIUM
	Sfx.play("chime_pareto", -7.0)
	var tween := create_tween()
	tween.tween_property(_pareto, "modulate", COLOR_PARETO, 0.8)
	await tween.finished


func _make_label(text: String, pos: Vector3, size: int, with_halo := false) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = size
	label.pixel_size = 0.004
	label.outline_size = 12
	label.shaded = false
	label.render_priority = 5  # siempre después del cristal con lluvia (que difumina lo que tiene detrás)
	add_child(label)
	if with_halo:
		_add_halo(label, text)
	return label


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
	add_child(halo)
	_halos[label] = halo
