extends RefCounted
## Piezas del Terminal que arma dev/build_scenes.gd (`b` es ese constructor con los helpers): el auto negro de la llegada
## (estilo Resident Evil 4) y Don Wilmer apoyado en su taxi.


## El auto negro viejo de la llegada (modelo de Meshy: auto_negro). Mira a -Z; `terminal_level.gd` lo mueve: entra por el sur, se
## detiene, Nash baja junto a la puerta trasera izquierda y se va en reversa. Empieza lejos, fuera de la vista. La malla es una
## sola pieza: la puerta ya no se abre (`RearDoor` queda como pivote vacío para el guion de la llegada).
static func build_black_car(b: Node, root: Node3D) -> void:
	var car := Node3D.new()
	car.name = "BlackCar"
	car.position = Vector3(-20.0, 0.0, 125.0)
	root.add_child(car)
	b._model(car, "auto_negro", "Model")
	b._lamp_pairs(car, 4.7, 0.72, 0.65)
	var headlights := SpotLight3D.new()
	headlights.name = "Headlights"
	headlights.position = Vector3(0, 0.8, -2.4)
	headlights.spot_range = 38.0
	headlights.spot_angle = 34.0
	headlights.light_energy = 3.5
	headlights.light_color = Color(1.0, 0.95, 0.8)
	headlights.shadow_enabled = false
	car.add_child(headlights)
	# Pivote de la puerta trasera izquierda (sin geometría propia)
	var door := Node3D.new()
	door.name = "RearDoor"
	door.position = Vector3(-1.02, 0.95, 0.08)
	car.add_child(door)


## Don Wilmer (modelo de Meshy/Mixamo, animación idle), apoyado en su taxi esperando pasajeros (antes de que Nash suba): de
## espaldas al auto, mirando hacia el terminal (el modelo mira a -Z, o sea al norte con `yaw_degrees` 0). Un pivote ("Lean") lo
## inclina hacia el auto (+Z, la espalda contra la puerta).
static func build_wilmer_leaning(b: Node, root: Node3D, car_pos: Vector3, offset := Vector3(1.42, 0.0, 0.6), yaw_degrees := 0.0,
		lean_degrees := 8.0) -> void:
	var wilmer := StaticBody3D.new()
	wilmer.name = "Wilmer"
	wilmer.position = car_pos + offset
	wilmer.rotation_degrees.y = yaw_degrees
	root.add_child(wilmer)
	var shape_node := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	shape_node.shape = shape
	shape_node.position.y = 0.85
	wilmer.add_child(shape_node)
	var lean := Node3D.new()
	lean.name = "Lean"
	lean.rotation_degrees.x = lean_degrees  # la cabeza hacia atrás (+Z local): la espalda contra el auto
	wilmer.add_child(lean)
	b._model(lean, "wilmer", "Model")
	b._speaker_actor(wilmer, "WILMER", b.FACE_HEIGHT["wilmer"])
