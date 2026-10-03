extends PathFollow3D
## Combi o taxi del tráfico: recorre un Path3D cerrado en bucle a velocidad constante.
## Los autos del carril de ida y de vuelta comparten el mismo bucle (con un retorno en U fuera
## de la vista, escondido por la niebla). Los que quedan fuera de la calle visible se ocultan.

@export var speed := 12.0
## Z global mínima/máxima donde el auto se ve (fuera de ese rango se oculta).
@export var visible_z_min := -735.0
@export var visible_z_max := 40.0


func _ready() -> void:
	loop = true
	rotation_mode = PathFollow3D.ROTATION_ORIENTED


func _process(delta: float) -> void:
	progress += speed * delta
	var z := global_position.z
	visible = z > visible_z_min and z < visible_z_max
