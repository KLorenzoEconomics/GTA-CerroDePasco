extends RefCounted
## Constructor de la escena Paragsha (lo llama dev/build_scenes.gd; `b` es ese constructor con los helpers).
##
## Exterior con la garita y los mineros (sur), lobby de mármol con el ascensor y la SALA DE NEGOCIACIÓN: una sala en el
## primer piso alto (SALA_Y) con un ventanal al norte. Abajo, frente al ventanal, la protesta: mineros NPC con linternas
## frontales encendidas, la banderola "8 % O PARAMOS" y movimiento (balanceo, puños arriba durante las decisiones).
## La cámara de la sala (sala_camera.gd) tiene un plano abierto y un plano junto al ventanal para las decisiones.

const SCRIPT_DIR := "res://scripts/"
const SALA_Y := 4.5  # altura del piso de la sala


static func build(b: Node) -> void:
	var root := Node3D.new()
	root.name = "Paragsha"
	root.set_script(load(SCRIPT_DIR + "paragsha_level.gd"))
	root.set("default_state", 3)  # PARAGSHA
	b._world(root)

	# Suelo: del andén sur hasta la plaza de la protesta, al norte de la sala
	b._box(root, "Ground", Vector3(100, 0.4, 170), Vector3(0, -0.2, -45), Color(0.07, 0.09, 0.11), true, 0.0, 0.25)
	b._wall(root, "WallS", Vector3(100, 6, 1), Vector3(0, 3, 40.5))
	b._wall(root, "WallE", Vector3(1, 6, 170), Vector3(50.5, 3, -45))
	b._wall(root, "WallW", Vector3(1, 6, 170), Vector3(-50.5, 3, -45))
	b._wall(root, "WallN", Vector3(100, 6, 1), Vector3(0, 3, -130.5))

	# --- Exterior: garita, banderola y decenas de mineros ---
	var ext := Node3D.new()
	ext.name = "Exterior"
	root.add_child(ext)
	b._box(ext, "GatePillarL", Vector3(1.5, 6, 1.5), Vector3(-7, 3, 10), Color(0.2, 0.22, 0.25))
	b._box(ext, "GatePillarR", Vector3(1.5, 6, 1.5), Vector3(7, 3, 10), Color(0.2, 0.22, 0.25))
	b._box(ext, "GateSign", Vector3(16, 1.4, 0.5), Vector3(0, 6.3, 10), Color(0.08, 0.08, 0.1), false)
	b._label3d(ext, "GateLabel", "CÍA. MINERA CRÁTER S.A.A.", Vector3(0, 6.3, 10.4), 64, Color(1.0, 0.85, 0.3))
	b._box(ext, "Banner", Vector3(9, 1.8, 0.15), Vector3(0, 3.4, 27), Color(0.75, 0.12, 0.1), false, 0.2)
	b._label3d(ext, "BannerLabel", "8 % O PARAMOS", Vector3(0, 3.4, 27.15), 90, Color.WHITE)
	b._wall(ext, "GateBarrier", Vector3(6, 3, 0.5), Vector3(-4.5, 1.5, 9.5))
	b._wall(ext, "GateBarrier2", Vector3(6, 3, 0.5), Vector3(4.5, 1.5, 9.5))

	# Multitud de mineros: crowd_fill.gd reparte las instancias al arrancar (ver nota en el script)
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 1.7
	crowd.mesh = cap
	crowd.custom_aabb = AABB(Vector3(-40, -1, 0), Vector3(80, 4, 60))
	var crowd_node := MultiMeshInstance3D.new()
	crowd_node.name = "MinersCrowd"
	crowd_node.set_script(load(SCRIPT_DIR + "crowd_fill.gd"))
	crowd_node.multimesh = crowd
	crowd_node.material_override = b._mat(Color(0.95, 0.5, 0.1), 0.35)  # chalecos reflectivos
	crowd_node.set("count", 48)
	crowd_node.set("x_range", Vector2(-15, 15))
	crowd_node.set("z_range", Vector2(15, 30))
	crowd_node.set("seed_value", 4338)
	ext.add_child(crowd_node)
	b._interactable(ext, "TriggerMineros", "PAR_MINEROS", Vector3(0, 1.5, 24), Vector3(16, 3, 6), "", true, true)
	b._npc(ext, "Lourdes", Vector3(3, 0, 6), Color(0.5, 0.52, 0.56), "", "LOURDES", 180.0, "lourdes")
	b._interactable(ext, "InteractLourdes", "PAR_LOURDES", Vector3(3, 1.5, 6), Vector3(5, 3, 5), "Hablar", false, true)

	# --- Lobby de mármol ---
	var lobby := Node3D.new()
	lobby.name = "Lobby"
	root.add_child(lobby)
	b._box(lobby, "Floor", Vector3(22, 0.1, 24), Vector3(0, 0.05, -4), Color(0.85, 0.85, 0.88), true, 0.0, 0.15)
	b._box(lobby, "WallL", Vector3(0.5, 6, 24), Vector3(-11, 3, -4), Color(0.55, 0.55, 0.6))
	b._box(lobby, "WallR", Vector3(0.5, 6, 24), Vector3(11, 3, -4), Color(0.55, 0.55, 0.6))
	b._box(lobby, "WallBack", Vector3(22, 6, 0.5), Vector3(0, 3, -16), Color(0.55, 0.55, 0.6))
	b._label3d(lobby, "LobbyLogo", "COMPAÑÍA MINERA CRÁTER S.A.A.", Vector3(-6, 4.5, -15.6), 70, Color(1.0, 0.85, 0.3))
	b._box(lobby, "ModelBase", Vector3(5, 0.8, 5), Vector3(-6, 0.4, -2), Color(0.3, 0.25, 0.2))
	b._box(lobby, "ModelPitL1", Vector3(3.6, 0.3, 3.6), Vector3(-6, 0.9, -2), Color(0.4, 0.33, 0.27), false)
	b._box(lobby, "ModelPitL2", Vector3(2.2, 0.3, 2.2), Vector3(-6, 1.2, -2), Color(0.5, 0.42, 0.34), false)
	b._box(lobby, "ElevatorGlass", Vector3(3.2, 3.4, 3.2), Vector3(5, 1.7, -12), Color(0.5, 0.75, 0.9, 0.25), false, 0.1)
	b._interactable(lobby, "ElevatorTrigger", "", Vector3(5, 1.5, -9.5), Vector3(4, 3, 3), "Subir", false, true)
	b._box(lobby, "Ceiling", Vector3(22, 0.3, 24), Vector3(0, 6.15, -4), Color(0.3, 0.3, 0.34), false)
	var lobby_light := OmniLight3D.new()
	lobby_light.name = "LobbyLight"
	lobby_light.position = Vector3(0, 5, -4)
	lobby_light.light_color = Color(1.0, 0.9, 0.75)
	lobby_light.light_energy = 1.6
	lobby_light.omni_range = 22.0
	lobby.add_child(lobby_light)

	# --- Sala de directorio: primer piso alto, ventanal al norte ---
	var sala := Node3D.new()
	sala.name = "Sala"
	root.add_child(sala)
	b._box(sala, "Base", Vector3(18.8, SALA_Y - 0.4, 12.8), Vector3(0, (SALA_Y - 0.4) / 2.0, -32.2), Color(0.16, 0.16, 0.19))
	b._box(sala, "Floor", Vector3(18, 0.4, 12), Vector3(0, SALA_Y - 0.2, -32), Color(0.3, 0.22, 0.16))
	b._box(sala, "WallL", Vector3(0.4, 5, 12), Vector3(-9, SALA_Y + 2.5, -32), Color(0.5, 0.5, 0.55))
	b._box(sala, "WallR", Vector3(0.4, 5, 12), Vector3(9, SALA_Y + 2.5, -32), Color(0.5, 0.5, 0.55))
	b._box(sala, "WallEntry", Vector3(18, 5, 0.4), Vector3(0, SALA_Y + 2.5, -26), Color(0.5, 0.5, 0.55))
	b._box(sala, "WindowGlass", Vector3(18, 5, 0.1), Vector3(0, SALA_Y + 2.5, -38), Color(0.4, 0.6, 0.8, 0.10), false)
	for i in 5:  # parteluces del ventanal
		b._box(sala, "Mullion%d" % i, Vector3(0.15, 5, 0.25), Vector3(-6.0 + i * 3.0, SALA_Y + 2.5, -38), Color(0.06, 0.06, 0.08), false)
	b._box(sala, "Sill", Vector3(18.4, 0.15, 0.5), Vector3(0, SALA_Y + 0.07, -38.1), Color(0.06, 0.06, 0.08), false)
	b._wall(sala, "WindowCollision", Vector3(18, 5, 0.4), Vector3(0, SALA_Y + 2.5, -38.3))
	b._box(sala, "Ceiling", Vector3(18, 0.3, 12), Vector3(0, SALA_Y + 5.15, -32), Color(0.3, 0.3, 0.34), false)
	b._box(sala, "Table", Vector3(6, 0.8, 2.2), Vector3(0, SALA_Y + 0.4, -31.5), Color(0.35, 0.2, 0.1))
	b._npc(sala, "Valdivia", Vector3(-3.8, SALA_Y, -31.5), Color(0.08, 0.08, 0.1), "4 % = 120 · 8 % = 100", "VALDIVIA", -90.0, "valdivia")
	b._npc(sala, "Lucia", Vector3(3.8, SALA_Y, -31.5), Color(0.95, 0.5, 0.1), "Huelga = 55 · Negociar = 70", "LUCIA", 90.0, "lucia")
	b._npc(sala, "LourdesSala", Vector3(0, SALA_Y, -29.6), Color(0.5, 0.52, 0.56), "", "LOURDES", 180.0, "lourdes")
	var board := Node3D.new()
	board.name = "MatrixBoard"
	board.set_script(load(SCRIPT_DIR + "matrix_board.gd"))
	board.position = Vector3(0, SALA_Y + 3.1, -37.7)
	sala.add_child(board)
	var sala_light := OmniLight3D.new()
	sala_light.name = "SalaLight"
	sala_light.position = Vector3(0, SALA_Y + 4.4, -32)
	sala_light.light_color = Color(1.0, 0.85, 0.6)
	sala_light.light_energy = 1.5
	sala_light.omni_range = 20.0
	sala.add_child(sala_light)
	# Cámara de la sala: plano abierto y plano del ventanal (ver sala_camera.gd)
	var sala_cam := Camera3D.new()
	sala_cam.name = "SalaCam"
	sala_cam.set_script(load(SCRIPT_DIR + "sala_camera.gd"))
	sala.add_child(sala_cam)
	# Cámara del plano final (Nash se aleja entre los mineros); la mueve paragsha_level.gd
	var ending_cam := Camera3D.new()
	ending_cam.name = "EndingCam"
	ending_cam.position = Vector3(1.1, 1.7, -40.5)
	ending_cam.fov = 62.0
	root.add_child(ending_cam)

	# --- La protesta, abajo frente al ventanal ---
	_build_protest(b, root)

	b._lamp(root, "Lamp1", Vector3(-8, 5, 22))
	b._lamp(root, "Lamp2", Vector3(8, 5, 14))

	b._spawn_player(root, Vector3(0, 0.1, 36))
	b._save(root, "res://scenes/Paragsha.tscn")


## Mineros NPC con linternas frontales, puños y la banderola "8 % O PARAMOS", al norte del edificio.
static func _build_protest(b: Node, root: Node3D) -> void:
	var protest := Node3D.new()
	protest.name = "Protest"
	root.add_child(protest)

	var crowd := Node3D.new()
	crowd.name = "ProtestCrowd"
	crowd.set_script(load(SCRIPT_DIR + "protest_crowd.gd"))
	protest.add_child(crowd)
	var aabb := AABB(Vector3(-60, -1, -120), Vector3(120, 8, 90))
	var parts := [
		["Bodies", _capsule_mesh(), b._mat(Color(0.9, 0.45, 0.1), 0.25)],
		["Fists", _sphere_mesh(0.11), b._mat(Color(0.75, 0.55, 0.42), 0.0)],
		["Lamps", _glow_quad(0.8), b._glow_material(Color(1.0, 0.93, 0.75, 1.0))],
	]
	for part: Array in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[1]
		mm.custom_aabb = aabb
		var mmi := MultiMeshInstance3D.new()
		mmi.name = part[0]
		mmi.multimesh = mm
		mmi.material_override = part[2]
		crowd.add_child(mmi)

	# Banderola entre dos postes, mirando hacia el edificio (+Z)
	b._box(protest, "BannerCloth", Vector3(14, 2.4, 0.15), Vector3(0, 3.7, -51), Color(0.75, 0.12, 0.1), false, 0.35)
	b._box(protest, "BannerPoleL", Vector3(0.2, 5.4, 0.2), Vector3(-7.2, 2.7, -51), Color(0.2, 0.2, 0.22), false)
	b._box(protest, "BannerPoleR", Vector3(0.2, 5.4, 0.2), Vector3(7.2, 2.7, -51), Color(0.2, 0.2, 0.22), false)
	b._label3d(protest, "BannerText", "8 % O PARAMOS", Vector3(0, 3.7, -50.9), 110, Color.WHITE)
	# Luz cálida sobre la multitud (sin sombras)
	for side in [-1.0, 1.0]:
		var light := OmniLight3D.new()
		light.name = "ProtestLight%s" % ("L" if side < 0.0 else "R")
		light.position = Vector3(side * 14.0, 7.0, -62.0)
		light.light_color = Color(1.0, 0.72, 0.4)
		light.light_energy = 2.2
		light.omni_range = 30.0
		protest.add_child(light)


static func _capsule_mesh() -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.3
	mesh.height = 1.7
	return mesh


static func _sphere_mesh(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


static func _glow_quad(size: float) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	return mesh
