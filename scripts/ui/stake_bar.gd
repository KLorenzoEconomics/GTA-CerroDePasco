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
	custom_minimum_size = Vector2(0, 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _draw() -> void:
	# barra fina de la hoja (5 px) centrada en la caja, sobre un riel tenue
	var thickness := 5.0
	var y := (size.y - thickness) / 2.0
	draw_rect(Rect2(0, y, size.x, thickness), UiStyle.TRACK)
	var width := size.x * clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
	draw_rect(Rect2(0, y, width, thickness), fill_color)
	if marker >= 0.0:
		var x := size.x * clampf(marker / maxf(max_value, 0.001), 0.0, 1.0)
		draw_rect(Rect2(x - 2.5, y - 5.0, 5.0, thickness + 10.0), Color(0.03, 0.03, 0.05, 0.9))  # marca blanca con borde oscuro: se ve sobre barra roja y blanca
		draw_rect(Rect2(x - 1.5, y - 4.0, 3.0, thickness + 8.0), Color(1, 1, 1))
