extends Control
## Barra de "LO QUE ESTÁ EN JUEGO": relleno animado + marca roja (el valor si las cosas salen mal).
## Se dibuja a mano para poder poner la marca sin trucos de layout.

var max_value := 100.0
var fill_color := Color(0.3, 0.6, 1.0)
## Valor mostrado (se anima con un Tween desde fuera).
var value := 0.0:
	set(v):
		value = v
		queue_redraw()
## Posición de la marca roja; negativo = sin marca.
var marker := -1.0:
	set(v):
		marker = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(0, 30)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.10, 0.11, 0.14))
	var width := size.x * clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
	draw_rect(Rect2(0, 0, width, size.y), fill_color)
	draw_rect(rect, Color(0.55, 0.57, 0.62), false, 2.0)
	if marker >= 0.0:
		var x := size.x * clampf(marker / maxf(max_value, 0.001), 0.0, 1.0)
		draw_rect(Rect2(x - 2.0, -5.0, 4.0, size.y + 10.0), Color(0.95, 0.2, 0.2))
