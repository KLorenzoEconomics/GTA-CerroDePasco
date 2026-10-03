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


func _ready() -> void:
	for key: String in PAYOFFS:
		cells[key] = _make_label(PAYOFFS[key], CELL_POS[key], 72)
	_headers.append(_make_label("Negocia", Vector3(-1.3, 1.7, 0), 48))
	_headers.append(_make_label("Huelga", Vector3(1.3, 1.7, 0), 48))
	_headers.append(_make_label("Oferta 8 %", Vector3(-3.3, 0.7, 0), 48))
	_headers.append(_make_label("Oferta 4 %", Vector3(-3.3, -0.7, 0), 48))
	_pareto = _make_label("Antes 120 / 70  →  Ahora 122 / 73", Vector3(0, -2.0, 0), 56)
	reset()


func _process(_delta: float) -> void:
	# El contorno de un Label3D no sigue a `modulate`: se iguala su transparencia para que no queden contornos sueltos.
	for label: Label3D in cells.values() + _headers + [_pareto]:
		label.outline_modulate.a = label.modulate.a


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
		tween.tween_property(cells[key], "modulate", DIM, 0.6)
	tween.tween_property(cells["4-negocia"], "modulate", COLOR_EQUILIBRIUM, 0.6)
	await tween.finished


func show_pareto_deal() -> void:
	for key: String in cells:
		cells[key].modulate = DIM
	cells["4-negocia"].modulate = COLOR_EQUILIBRIUM
	var tween := create_tween()
	tween.tween_property(_pareto, "modulate", COLOR_PARETO, 0.8)
	await tween.finished


func _make_label(text: String, pos: Vector3, size: int) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = size
	label.pixel_size = 0.004
	label.outline_size = 12
	label.shaded = false
	add_child(label)
	return label
