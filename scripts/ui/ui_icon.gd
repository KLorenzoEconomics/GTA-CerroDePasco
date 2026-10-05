class_name UiIcon
extends Control
## Iconos de la interfaz dibujados a mano (cerebro, teléfono, advertencia), del color que se pida.

var kind := "brain":
	set(v):
		kind = v
		queue_redraw()
var color := UiStyle.AMBER:
	set(v):
		color = v
		queue_redraw()


func _init(icon_kind := "brain", icon_color := UiStyle.AMBER, icon_size := 18.0) -> void:
	kind = icon_kind
	color = icon_color
	custom_minimum_size = Vector2(icon_size, icon_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size / 2.0
	match kind:
		"brain":
			for offset in [Vector2(-0.24, -0.2), Vector2(0.24, -0.2), Vector2(-0.24, 0.2), Vector2(0.24, 0.2)]:
				draw_circle(c + offset * s, s * 0.27, color)
			draw_line(c + Vector2(0, -0.42) * s, c + Vector2(0, 0.42) * s, Color(0, 0, 0, 0.55), maxf(s * 0.07, 1.0))
		"warning":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -0.48) * s, c + Vector2(0.5, 0.4) * s, c + Vector2(-0.5, 0.4) * s]), color)
			draw_line(c + Vector2(0, -0.14) * s, c + Vector2(0, 0.12) * s, Color(0.05, 0.03, 0.05), maxf(s * 0.1, 1.5))
			draw_circle(c + Vector2(0, 0.26) * s, maxf(s * 0.06, 1.0), Color(0.05, 0.03, 0.05))
		"phone":
			draw_arc(c + Vector2(0.05, 0.05) * s, s * 0.34, PI * 0.95, PI * 1.55, 16, color, maxf(s * 0.26, 2.0), true)
			draw_circle(c + Vector2(-0.34, 0.3) * s, s * 0.14, color)
			draw_circle(c + Vector2(0.34, -0.3) * s, s * 0.14, color)
