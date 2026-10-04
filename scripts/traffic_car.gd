extends PathFollow3D
## Combi o taxi del tráfico: recorre un Path3D cerrado en bucle a velocidad constante. Los autos del carril de ida y
## de vuelta comparten el mismo bucle (con un retorno en U fuera de la vista, escondido por la niebla).
## Solo se ven mientras están sobre la calle de verdad: `visible_ranges` son los tramos (en `progress`) donde se ven.

@export var speed := 12.0
@export var visible_ranges: Array[Vector2] = []


func _ready() -> void:
	loop = true
	rotation_mode = PathFollow3D.ROTATION_ORIENTED


func _process(delta: float) -> void:
	progress += speed * delta
	_update_visibility()


func _update_visibility() -> void:
	if visible_ranges.is_empty():
		visible = true
		return
	var shown := false
	for range_: Vector2 in visible_ranges:
		if progress >= range_.x and progress <= range_.y:
			shown = true
			break
	visible = shown
