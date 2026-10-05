extends CanvasLayer
## Indicador de saltar (reference/ui/ "12 · Saltar"): un anillo naranja que se llena mientras se mantiene ESPACIO durante una
## cinemática, con el texto "Mantén [ESPACIO] para saltar". Solo aparece al empezar a mantener la tecla (a los 0.2 s).
## GameFlow emite skip_progress(0-1); a 1 la cinemática se salta.

const RING_SIZE := 33.0
const LEFT := 54.0
const BOTTOM := 40.0

@onready var _ring: Control = %Ring

var _progress := 0.0
var _row: HBoxContainer


func _ready() -> void:
	_build_row()
	_row.visible = false
	_ring.draw.connect(_draw_ring)
	GameFlow.skip_progress.connect(_on_progress)


## Fila abajo a la izquierda: anillo + "Mantén" + tecla enmarcada + "para saltar", en Barlow Condensed Bold.
func _build_row() -> void:
	_row = HBoxContainer.new()
	_row.name = "SkipRow"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.anchor_top = 1.0
	_row.anchor_bottom = 1.0
	_row.offset_left = LEFT
	_row.offset_top = -(BOTTOM + RING_SIZE)
	_row.offset_bottom = -BOTTOM
	_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_row.add_theme_constant_override("separation", 12)
	_ring.get_parent().add_child(_row)
	_ring.anchor_left = 0.0
	_ring.anchor_top = 0.0
	_ring.anchor_right = 0.0
	_ring.anchor_bottom = 0.0
	_ring.reparent(_row)
	_ring.custom_minimum_size = Vector2(RING_SIZE, RING_SIZE)
	_ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	_row.add_child(_text("Mantén"))
	var key := PanelContainer.new()
	key.name = "KeyBox"
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frame := UiStyle.box(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 0, Vector4(8, 1, 8, 1))
	frame.set_border_width_all(1)
	frame.border_color = Color(1, 1, 1, 0.75)
	frame.set_corner_radius_all(3)
	key.add_theme_stylebox_override("panel", frame)
	var key_label := _text("ESPACIO")
	UiStyle.style(key_label, UiStyle.cond_bold(1.5), UiStyle.px(20), UiStyle.WHITE, 0)
	key.add_child(key_label)
	_row.add_child(key)
	_row.add_child(_text("para saltar"))


func _text(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style(label, UiStyle.cond_bold(), UiStyle.px(24), UiStyle.WHITE, 0)
	label.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label


func _on_progress(progress: float) -> void:
	_progress = progress
	_row.visible = progress > 0.0
	_ring.queue_redraw()


func _draw_ring() -> void:
	var center := _ring.size / 2.0
	var radius := minf(center.x, center.y) - 2.0
	_ring.draw_arc(center, radius, 0.0, TAU, 48, Color(UiStyle.ORANGE, 0.3), 2.5, true)
	if _progress > 0.0:
		_ring.draw_arc(center, radius, -PI / 2.0, -PI / 2.0 + TAU * _progress, 48, UiStyle.ORANGE, 2.5, true)
