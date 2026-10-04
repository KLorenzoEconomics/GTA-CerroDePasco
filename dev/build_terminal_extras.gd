extends RefCounted
## Piezas del Terminal que arma dev/build_scenes.gd (`b` es ese constructor con los helpers): el auto negro de la llegada
## (estilo Resident Evil 4) y Don Wilmer apoyado en su taxi.


## El auto negro viejo de la llegada (blockout). Mira a -Z; `terminal_level.gd` lo mueve: entra por el sur, se detiene, abre la
## puerta trasera izquierda (RearDoor, gira sobre su bisagra) y se va en reversa. Empieza lejos, fuera de la vista.
static func build_black_car(b: Node, root: Node3D) -> void:
	var car := Node3D.new()
	car.name = "BlackCar"
	car.position = Vector3(4.5, 0.0, 118.0)
	root.add_child(car)
	var paint := Color(0.018, 0.019, 0.022)
	b._box(car, "Chassis", Vector3(1.9, 0.7, 4.7), Vector3(0, 0.62, 0), paint, false, 0.0, 0.22)
	b._box(car, "Cabin", Vector3(1.62, 0.62, 2.5), Vector3(0, 1.26, 0.25), paint, false, 0.0, 0.22)
	b._box(car, "WindowBand", Vector3(1.64, 0.4, 2.1), Vector3(0, 1.3, 0.25), Color(0.045, 0.055, 0.075), false, 0.0, 0.1)
	b._box(car, "BumperFront", Vector3(1.96, 0.12, 0.14), Vector3(0, 0.4, -2.38), Color(0.55, 0.56, 0.6), false, 0.0, 0.2)
	b._box(car, "BumperBack", Vector3(1.96, 0.12, 0.14), Vector3(0, 0.4, 2.38), Color(0.55, 0.56, 0.6), false, 0.0, 0.2)
	for corner: Vector3 in [Vector3(-0.98, 0.33, -1.5), Vector3(0.98, 0.33, -1.5), Vector3(-0.98, 0.33, 1.5), Vector3(0.98, 0.33, 1.5)]:
		var tire := CylinderMesh.new()
		tire.top_radius = 0.34
		tire.bottom_radius = 0.34
		tire.height = 0.24
		var wheel: MeshInstance3D = b._mesh_node(tire, Color(0.015, 0.015, 0.016))
		wheel.name = "Wheel_%d_%d" % [int(corner.x * 10), int(corner.z * 10)]
		wheel.position = corner
		wheel.rotation_degrees.z = 90.0
		car.add_child(wheel)
	for x in [-0.65, 0.65]:
		b._box(car, "Headlight%d" % int(x * 10), Vector3(0.3, 0.2, 0.06), Vector3(x, 0.72, -2.37), Color(1.0, 0.97, 0.88), false, 5.0)
		b._box(car, "Taillight%d" % int(x * 10), Vector3(0.3, 0.16, 0.06), Vector3(x, 0.74, 2.37), Color(1.0, 0.12, 0.08), false, 3.0)
	var headlights := SpotLight3D.new()
	headlights.name = "Headlights"
	headlights.position = Vector3(0, 0.8, -2.4)
	headlights.spot_range = 38.0
	headlights.spot_angle = 34.0
	headlights.light_energy = 3.5
	headlights.light_color = Color(1.0, 0.95, 0.8)
	headlights.shadow_enabled = false
	car.add_child(headlights)
	# Puerta trasera izquierda: bisagra en el borde delantero; abre hacia afuera (-X)
	var door := Node3D.new()
	door.name = "RearDoor"
	door.position = Vector3(-0.96, 0.95, 0.08)
	car.add_child(door)
	b._box(door, "Panel", Vector3(0.06, 0.78, 1.08), Vector3(0, 0, 0.54), paint, false, 0.0, 0.22)
	b._box(door, "Window", Vector3(0.07, 0.34, 0.9), Vector3(0, 0.3, 0.54), Color(0.045, 0.055, 0.075), false, 0.0, 0.1)
	# La calle por donde llega (al sur del terminal, fuera del área jugable)
	b._box(root, "AccessRoad", Vector3(9.0, 0.3, 110.0), Vector3(4.5, -0.15, 95.0), Color(0.07, 0.09, 0.11), false, 0.0, 0.25)
	b._lamp(root, "AccessLamp1", Vector3(-1.4, 5.0, 52.0))
	b._lamp(root, "AccessLamp2", Vector3(10.4, 5.0, 74.0))


## Don Wilmer, apoyado en su taxi esperando pasajeros (antes de que Nash suba): de espaldas a la puerta, mirando hacia el
## terminal, brazos cruzados, gorro de lana negro. Un pivote ("Lean") lo inclina contra el auto; su cara (Head) mira a +Z.
static func build_wilmer_leaning(b: Node, root: Node3D, car_pos: Vector3) -> void:
	var wilmer := StaticBody3D.new()
	wilmer.name = "Wilmer"
	wilmer.position = Vector3(car_pos.x + 1.42, 0.0, car_pos.z + 0.6)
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
	lean.rotation_degrees.z = 9.0  # la cabeza hacia el auto (-X)
	wilmer.add_child(lean)
	var torso := CapsuleMesh.new()
	torso.radius = 0.34
	torso.height = 1.7
	var body: MeshInstance3D = b._mesh_node(torso, Color(0.2, 0.26, 0.2))  # campera verde oscura
	body.name = "Body"
	body.position.y = 0.85
	lean.add_child(body)
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.2
	head_mesh.height = 0.4
	var head: MeshInstance3D = b._mesh_node(head_mesh, Color(0.72, 0.52, 0.4))
	head.name = "Head"
	head.position.y = 1.85
	head.rotation_degrees.y = 180.0  # la cara (-Z de la cabeza) mira a +Z, hacia el terminal
	lean.add_child(head)
	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.215
	cap_mesh.height = 0.43
	var cap: MeshInstance3D = b._mesh_node(cap_mesh, Color(0.02, 0.02, 0.025), 0.0, 0.95)  # gorro de lana negro
	cap.name = "Beanie"
	cap.position = Vector3(0, 0.07, 0.0)
	cap.scale = Vector3(1.0, 0.62, 1.0)
	head.add_child(cap)
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.62, 0.2, 0.2)
	var arms: MeshInstance3D = b._mesh_node(arm_mesh, Color(0.18, 0.23, 0.18))
	arms.name = "FoldedArms"
	arms.position = Vector3(0, 1.2, 0.3)
	lean.add_child(arms)
	# Habla con la cara hacia +Z: el frente del personaje es el -Z de su cabeza
	b._speaker_actor(wilmer, "WILMER", 1.85, "../Lean/Head")
