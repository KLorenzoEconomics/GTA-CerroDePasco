extends CanvasLayer
## Anillo que se llena mientras se mantiene ESPACIO durante una cinemática. Sin texto: no hay carteles de controles.
## GameFlow emite skip_progress(0-1); a 1 la cinemática se salta.

@onready var _ring: Control = %Ring

var _progress := 0.0


func _ready() -> void:
	_ring.visible = false
	_ring.draw.connect(_draw_ring)
	GameFlow.skip_progress.connect(_on_progress)


func _on_progress(progress: float) -> void:
	_progress = progress
	_ring.visible = progress > 0.0
	_ring.queue_redraw()


func _draw_ring() -> void:
	var center := _ring.size / 2.0
	var radius := minf(center.x, center.y) - 8.0
	_ring.draw_circle(center, radius + 5.0, Color(0, 0, 0, 0.5))
	_ring.draw_arc(center, radius, 0.0, TAU, 64, Color(1, 1, 1, 0.25), 5.0, true)
	if _progress > 0.0:
		_ring.draw_arc(center, radius, -PI / 2.0, -PI / 2.0 + TAU * _progress, 64, Color(1, 1, 1, 0.95), 5.0, true)
	# Icono de avance rápido (dos triángulos)
	var s := radius * 0.36
	var color := Color(1, 1, 1, 0.9)
	_ring.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-1.25 * s, -s), center + Vector2(-1.25 * s, s), center + Vector2(0.05 * s, 0)]), color)
	_ring.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.05 * s, -s), center + Vector2(0.05 * s, s), center + Vector2(1.35 * s, 0)]), color)
