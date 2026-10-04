extends Node3D
## Mueve hacia atrás todo lo que el bus ve por las ventanas (postes, edificios, rayas de la calle, faros que vienen
## de frente) y lo recicla al salir de cuadro: el bus "avanza" sin moverse. `speed` en m/s; un hijo puede traer
## la meta "extra_speed" (los autos que vienen en sentido contrario).

@export var speed := 11.0
## Longitud del tramo que se repite.
@export var span := 168.0
## Z a partir de la cual un objeto se recicla hacia el fondo.
@export var wrap_z := 20.0


func _process(delta: float) -> void:
	if is_zero_approx(speed):
		return
	for child in get_children():
		var node := child as Node3D
		node.position.z += (speed + float(node.get_meta("extra_speed", 0.0))) * delta
		if node.position.z > wrap_z:
			node.position.z -= span
