extends RefCounted
## Constructor de la escena Paragsha (lo llama dev/build_scenes.gd; `b` es ese constructor con los helpers).
##
## Exterior con la garita y los mineros (sur), LOBBY de la sede corporativa (mármol, recepción con vigilante, pared con el
## logo de Cráter, maqueta del tajo en una vitrina, sillones, plantas, cuadros, ventanal hacia la protesta y ascensores de
## puertas metálicas) y la SALA DE NEGOCIACIÓN: una sala en el primer piso alto (SALA_Y) con un ventanal al norte y la mesa
## larga al centro. Abajo, frente al ventanal, la protesta: mineros NPC de Meshy (casco y chaleco naranja) con linternas
## frontales, la banderola "8 % O PARAMOS" y movimiento (balanceo, puños arriba durante las decisiones).
## La cámara de la sala (sala_camera.gd) tiene un plano abierto y un plano junto al ventanal para las decisiones.
##
## Orientación: norte = -Z. Yaw de un personaje: 0 mira a -Z, 180 a +Z, -90 a +X, 90 a -X.

const SCRIPT_DIR := "res://scripts/"
const SALA_Y := 4.5  # altura del piso de la sala
const NPC_DIR := "res://assets/characters/npc/mineros/"
const LOBBY_ART_DIR := "res://assets/lobby/"
const CRATER_BLUE := Color(0.08, 0.22, 0.5)
const ORANGE := Color(0.95, 0.5, 0.1)
const WALNUT := Color(0.22, 0.12, 0.07)

## Puesta en escena de la sala (el script paragsha_level.gd lee las mismas posiciones).
const TABLE_CENTER := Vector3(0.0, SALA_Y, -31.8)
const TABLE_SIZE := Vector3(1.8, 0.1, 6.4)  # larga, a lo largo de Z
const ELEV_Z := -28.0  # el ascensor de la sala, en la pared oeste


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

	# Multitud de mineros (los de Meshy): crowd_fill.gd reparte las instancias al arrancar (ver nota en el script)
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = _miner_mesh("relaxed")
	crowd.custom_aabb = AABB(Vector3(-40, -1, 0), Vector3(80, 4, 60))
	var crowd_node := MultiMeshInstance3D.new()
	crowd_node.name = "MinersCrowd"
	crowd_node.set_script(load(SCRIPT_DIR + "crowd_fill.gd"))
	crowd_node.multimesh = crowd
	crowd_node.set("count", 48)
	crowd_node.set("x_range", Vector2(-15, 15))
	crowd_node.set("z_range", Vector2(15, 30))
	crowd_node.set("seed_value", 4338)
	ext.add_child(crowd_node)
	b._interactable(ext, "TriggerMineros", "PAR_MINEROS", Vector3(0, 1.5, 24), Vector3(16, 3, 6), "", true, true)

	_lobby(b, root)
	_sala(b, root)

	# --- La protesta, abajo frente al ventanal ---
	_build_protest(b, root)

	b._lamp(root, "Lamp1", Vector3(-8, 5, 22))
	b._lamp(root, "Lamp2", Vector3(8, 5, 14))

	b._spawn_player(root, Vector3(0, 0.1, 36))
	b._save(root, "res://scenes/Paragsha.tscn")


# ======================================================================
# Helpers de materiales y piezas
# ======================================================================

static func _pbr(color: Color, rough: float, metallic := 0.0, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emission
	return m


## Una caja con material propio (brillo / metal / vidrio). `solid` = con colisión.
static func _piece(b: Node, parent: Node, node_name: String, size: Vector3, pos: Vector3, mat: Material, solid := false) -> Node3D:
	var body: Node3D = b._box(parent, node_name, size, pos, Color.WHITE, solid)
	(body.get_node("Mesh") as MeshInstance3D).material_override = mat
	return body


static func _cylinder(parent: Node, node_name: String, radius: float, height: float, pos: Vector3, mat: Material, rot_x := 0.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 28
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.x = rot_x
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node, node_name: String, radius: float, pos: Vector3, mat: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 7
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _light(parent: Node, node_name: String, pos: Vector3, energy: float, range_m: float, color := Color(1.0, 0.88, 0.68)) -> void:
	var light := OmniLight3D.new()  # sin sombras: presupuesto para GPU integrada
	light.name = node_name
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_m
	light.shadow_enabled = false
	parent.add_child(light)


## Logo ficticio de Cráter (anillos concéntricos azul / blanco / azul / naranja / blanco) de frente a `facing` (+Z, +X o -X).
static func _emblem(b: Node, parent: Node, node_name: String, pos: Vector3, radius: float, facing := "+Z") -> void:
	var rings := [[1.0, CRATER_BLUE], [0.78, Color(0.95, 0.95, 0.95)], [0.58, CRATER_BLUE], [0.34, ORANGE], [0.16, Color(0.95, 0.95, 0.95)]]
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	parent.add_child(holder)
	for i in rings.size():
		var disc := CylinderMesh.new()
		disc.top_radius = radius * float(rings[i][0])
		disc.bottom_radius = disc.top_radius
		disc.height = 0.04
		disc.radial_segments = 40
		var mi: MeshInstance3D = b._mesh_node(disc, rings[i][1], 0.35, 0.4)
		mi.name = "Ring%d" % i
		mi.position = Vector3(0.0, 0.0, 0.02 * i)  # cada anillo un poco más adelante
		mi.rotation_degrees.x = 90.0
		holder.add_child(mi)
	match facing:
		"+X": holder.rotation_degrees.y = 90.0
		"-X": holder.rotation_degrees.y = -90.0


## Cuadro enmarcado con una de las imágenes de assets/lobby/ (si falta, solo el marco con un fondo liso). `facing` = hacia dónde mira.
static func _picture(b: Node, parent: Node, node_name: String, art: String, pos: Vector3, facing: String, size := Vector2(1.7, 1.15)) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation_degrees.y = {"+Z": 0.0, "+X": 90.0, "-X": -90.0, "-Z": 180.0}[facing]
	parent.add_child(holder)
	b._box(holder, "Frame", Vector3(size.x + 0.16, size.y + 0.16, 0.07), Vector3.ZERO, Color(0.05, 0.04, 0.04), false, 0.0, 0.3)
	var quad := QuadMesh.new()
	quad.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 0.45, 0.55)
	var tex := load(LOBBY_ART_DIR + art + ".png") as Texture2D
	if tex != null:
		mat.albedo_color = Color.WHITE
		mat.albedo_texture = tex
		mat.emission_enabled = true  # se lee con la luz cálida del lobby
		mat.emission_texture = tex
		mat.emission_energy_multiplier = 0.35
	var mi := MeshInstance3D.new()
	mi.name = "Art"
	mi.mesh = quad
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.0, 0.04)
	holder.add_child(mi)


static func _plant(b: Node, parent: Node, node_name: String, pos: Vector3, tall := 1.0) -> void:
	var plant := Node3D.new()
	plant.name = node_name
	plant.position = pos
	parent.add_child(plant)
	var pot := _cylinder(plant, "Pot", 0.34, 0.55, Vector3(0, 0.28, 0), _pbr(Color(0.16, 0.14, 0.13), 0.35, 0.1))
	pot.mesh.set("top_radius", 0.38)
	_cylinder(plant, "Soil", 0.33, 0.03, Vector3(0, 0.55, 0), _pbr(Color(0.08, 0.05, 0.03), 0.9))
	var leaf := _pbr(Color(0.1, 0.34, 0.14), 0.7)
	var leaf_light := _pbr(Color(0.16, 0.44, 0.18), 0.7)
	_cylinder(plant, "Trunk", 0.04, 0.9 * tall, Vector3(0, 0.55 + 0.45 * tall, 0), _pbr(Color(0.25, 0.18, 0.1), 0.9))
	var base_y := 0.55 + 0.9 * tall
	for i in 6:  # hojas de palma: elipsoides aplastados abiertos en abanico
		var angle := i * TAU / 6.0
		var l := _sphere(plant, "Leaf%d" % i, 0.5, Vector3(cos(angle) * 0.38, base_y - 0.1 + 0.08 * (i % 2), sin(angle) * 0.38),
			leaf if i % 2 == 0 else leaf_light, Vector3(1.0, 0.16, 0.34))
		l.rotation = Vector3(0.0, -angle, -0.35)
	_sphere(plant, "Crown", 0.3, Vector3(0, base_y + 0.12, 0), leaf_light, Vector3(1.0, 0.8, 1.0))


static func _sofa(b: Node, parent: Node, node_name: String, pos: Vector3, yaw_degrees: float, length := 2.3) -> void:
	var sofa := Node3D.new()
	sofa.name = node_name
	sofa.position = pos
	sofa.rotation_degrees.y = yaw_degrees  # 0: el asiento mira a +Z (el respaldo queda hacia -Z)
	parent.add_child(sofa)
	var leather := _pbr(Color(0.42, 0.2, 0.11), 0.4, 0.0)
	_piece(b, sofa, "Seat", Vector3(length, 0.34, 0.9), Vector3(0, 0.32, 0), leather)
	_piece(b, sofa, "Back", Vector3(length, 0.62, 0.22), Vector3(0, 0.74, -0.34), leather)
	for side in [-1.0, 1.0]:
		_piece(b, sofa, "Arm%d" % int(side), Vector3(0.22, 0.58, 0.9), Vector3(side * (length / 2.0 - 0.11), 0.46, 0), leather)
		_piece(b, sofa, "Foot%d" % int(side), Vector3(0.08, 0.15, 0.7), Vector3(side * (length / 2.0 - 0.2), 0.075, 0), _pbr(Color(0.7, 0.58, 0.3), 0.3, 0.8))


# ======================================================================
# Lobby
# ======================================================================

## Pozo de maqueta: malla de revolución con 7 bancos en terraza y un lago al fondo (flat shading, color por vértice).
static func _pit_relief(radius: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var segments := 56
	var rings := 56
	var banks := 7.0
	var grid: Array = []
	for r in rings + 1:
		var u := float(r) / rings  # 0 centro, 1 borde
		var v := (1.0 - u) * banks
		var t := floorf(v)
		var f := v - t
		var h := -depth * (t + smoothstep(0.0, 0.3, f)) / banks
		h = depth * 0.0 + h + depth  # el borde sube a +depth, el fondo a 0
		var color := Color(0.09, 0.22, 0.34) if t >= banks - 1.0 else (Color(0.58, 0.42, 0.26) if int(t) % 2 == 0 else Color(0.42, 0.3, 0.2))
		var row: Array = []
		for s in segments + 1:
			var a := float(s) / segments * TAU
			var wob := 1.0 + 0.05 * sin(a * 3.0 + t) + 0.03 * sin(a * 7.0)
			row.append([Vector3(cos(a) * radius * u * wob, h, sin(a) * radius * u * wob), color])
		grid.append(row)
	for r in rings:
		for s in segments:
			var p00: Array = grid[r][s]
			var p01: Array = grid[r][s + 1]
			var p10: Array = grid[r + 1][s]
			var p11: Array = grid[r + 1][s + 1]
			for tri: Array in [[p00, p10, p01], [p01, p10, p11]]:
				for p: Array in tri:
					st.set_color(p[1])
					st.add_vertex(p[0])
	st.generate_normals()
	return st.commit()


static func _lobby(b: Node, root: Node3D) -> void:
	var lobby := Node3D.new()
	lobby.name = "Lobby"
	root.add_child(lobby)
	var marble := _pbr(Color(0.95, 0.93, 0.9), 0.05)
	var marble_tex := load(LOBBY_ART_DIR + "MARBLE.png") as Texture2D
	if marble_tex != null:  # baldosas de 4 m con vetas
		marble.albedo_texture = marble_tex
		marble.uv1_scale = Vector3(5.5, 6.0, 1.0)
	marble.metallic_specular = 0.9
	var inlay := _pbr(Color(0.16, 0.14, 0.13), 0.1)
	var wall_mat := _pbr(Color(0.8, 0.72, 0.6), 0.8)
	var wood := _pbr(WALNUT, 0.32)
	var gold := _pbr(Color(0.85, 0.68, 0.3), 0.28, 0.85)
	var steel := _pbr(Color(0.86, 0.88, 0.92), 0.3, 0.7, 0.18)
	var glass := _pbr(Color(0.55, 0.75, 0.9, 0.14), 0.05)

	# Piso de mármol brillante con greca oscura y el medallón del logo en el centro
	_piece(b, lobby, "Floor", Vector3(22, 0.1, 24), Vector3(0, 0.05, -4), marble, true)
	for strip: Array in [[Vector3(20.4, 0.012, 0.35), Vector3(0, 0.106, 6.4)], [Vector3(20.4, 0.012, 0.35), Vector3(0, 0.106, -14.4)],
			[Vector3(0.35, 0.012, 20.8), Vector3(-10.2, 0.106, -4)], [Vector3(0.35, 0.012, 20.8), Vector3(10.2, 0.106, -4)]]:
		_piece(b, lobby, "Inlay%d" % lobby.get_child_count(), strip[0], strip[1], inlay)
	for i in 3:
		_cylinder(lobby, "Medallion%d" % i, 2.6 - i * 0.7, 0.012, Vector3(0, 0.108 + i * 0.002, -3.0), [inlay, gold, inlay][i])

	# Paredes (crema con zócalo de madera), ventanal frontal con la puerta, techo con luces
	_piece(b, lobby, "WallL", Vector3(0.5, 6, 24), Vector3(-11, 3, -4), wall_mat, true)
	_piece(b, lobby, "WallR", Vector3(0.5, 6, 24), Vector3(11, 3, -4), wall_mat, true)
	# muro del fondo con dos huecos (los ascensores: cada uno con su cabina detrás del muro)
	_piece(b, lobby, "WallBackL", Vector3(14.35, 6, 0.5), Vector3(-3.825, 3, -16), wall_mat, true)
	_piece(b, lobby, "WallBackM", Vector3(0.9, 6, 0.5), Vector3(6.3, 3, -16), wall_mat, true)
	_piece(b, lobby, "WallBackR", Vector3(1.75, 6, 0.5), Vector3(10.125, 3, -16), wall_mat, true)
	_piece(b, lobby, "WallBackTop", Vector3(5.9, 2.7, 0.5), Vector3(6.3, 4.65, -16), wall_mat)
	for side in [-1.0, 1.0]:
		_piece(b, lobby, "Wainscot%d" % int(side), Vector3(0.12, 1.2, 23.4), Vector3(side * 10.7, 0.7, -4), wood)
		_piece(b, lobby, "Trim%d" % int(side), Vector3(0.14, 0.06, 23.4), Vector3(side * 10.7, 1.33, -4), gold)
	_piece(b, lobby, "WainscotBackL", Vector3(14.05, 1.2, 0.12), Vector3(-3.675, 0.7, -15.7), wood)
	_piece(b, lobby, "WainscotBackR", Vector3(1.45, 1.2, 0.12), Vector3(9.975, 0.7, -15.7), wood)
	_piece(b, lobby, "Ceiling", Vector3(22, 0.3, 24), Vector3(0, 6.15, -4), _pbr(Color(0.88, 0.84, 0.78), 0.9))
	for x in [-6.0, 0.0, 6.0]:  # tiras de luz cálida empotradas
		_piece(b, lobby, "CeilingStrip%d" % int(x), Vector3(0.3, 0.05, 20.0), Vector3(x, 5.97, -4), _pbr(Color(1.0, 0.86, 0.6), 0.5, 0.0, 1.5))
	# Fachada de vidrio hacia la protesta (puerta de 4.4 m en el centro)
	for side in [-1.0, 1.0]:
		var cx: float = side * 6.6
		b._wall(lobby, "FrontGlassWall%d" % int(side), Vector3(8.8, 6, 0.3), Vector3(cx, 3, 8.0))
		_piece(b, lobby, "FrontGlass%d" % int(side), Vector3(8.8, 5.6, 0.06), Vector3(cx, 2.9, 8.0), glass)
		for i in 5:
			_piece(b, lobby, "FrontMullion%d_%d" % [int(side), i], Vector3(0.12, 5.8, 0.2), Vector3(side * (2.2 + i * 2.2), 2.9, 8.0), _pbr(Color(0.08, 0.08, 0.1), 0.4, 0.8))
		_piece(b, lobby, "FrontTransom%d" % int(side), Vector3(8.8, 0.14, 0.2), Vector3(cx, 3.3, 8.0), _pbr(Color(0.08, 0.08, 0.1), 0.4, 0.8))
	_piece(b, lobby, "DoorHeader", Vector3(4.6, 2.6, 0.4), Vector3(0, 4.7, 8.0), wall_mat)
	b._label3d(lobby, "DoorSign", "BIENVENIDOS", Vector3(0, 4.7, 8.25), 50, Color(0.95, 0.8, 0.4))

	# Pared del logo (fondo, sobre la recepción): panel azul iluminado con el emblema grande y el nombre
	_piece(b, lobby, "LogoPanel", Vector3(8.4, 4.0, 0.12), Vector3(-6.0, 3.3, -15.68), _pbr(Color(0.05, 0.11, 0.24), 0.3, 0.2, 0.25))
	_piece(b, lobby, "LogoPanelFrame", Vector3(8.7, 4.3, 0.08), Vector3(-6.0, 3.3, -15.72), gold)
	_emblem(b, lobby, "LogoEmblem", Vector3(-8.6, 3.4, -15.58), 1.45)
	b._label3d(lobby, "LobbyLogo", "CRÁTER", Vector3(-4.7, 3.95, -15.55), 150, Color(0.96, 0.96, 0.96))
	b._label3d(lobby, "LobbyLogoSub", "COMPAÑÍA MINERA · S.A.A.", Vector3(-4.7, 2.85, -15.55), 44, Color(0.95, 0.75, 0.3))
	_light(lobby, "LogoLight", Vector3(-6.0, 4.6, -12.5), 2.2, 8.0)

	# Recepción: mostrador de nogal con tapa de piedra, monitor, lámpara y el vigilante detrás
	_piece(b, lobby, "ReceptionDesk", Vector3(5.0, 1.1, 0.9), Vector3(-6.0, 0.55, -11.2), wood, true)
	_piece(b, lobby, "ReceptionTop", Vector3(5.2, 0.07, 1.15), Vector3(-6.0, 1.14, -11.3), _pbr(Color(0.92, 0.9, 0.86), 0.12))
	_piece(b, lobby, "ReceptionBack", Vector3(5.0, 0.9, 0.5), Vector3(-6.0, 0.45, -12.5), wood, true)
	_piece(b, lobby, "ReceptionStrip", Vector3(4.6, 0.05, 0.03), Vector3(-6.0, 0.95, -10.73), _pbr(Color(1.0, 0.82, 0.5), 0.5, 0.0, 2.4))
	_emblem(b, lobby, "DeskEmblem", Vector3(-6.0, 0.55, -10.72), 0.32)
	_piece(b, lobby, "Monitor", Vector3(0.56, 0.36, 0.04), Vector3(-7.4, 1.5, -11.45), _pbr(Color(0.1, 0.25, 0.4), 0.3, 0.0, 1.0))
	_piece(b, lobby, "MonitorStand", Vector3(0.08, 0.2, 0.08), Vector3(-7.4, 1.28, -11.5), _pbr(Color(0.05, 0.05, 0.06), 0.4))
	_piece(b, lobby, "DeskLamp", Vector3(0.18, 0.4, 0.18), Vector3(-4.5, 1.37, -11.4), _pbr(Color(1.0, 0.86, 0.55), 0.4, 0.0, 1.6))
	b._label3d(lobby, "ReceptionSign", "RECEPCIÓN", Vector3(-7.9, 0.62, -10.72), 26, Color(0.95, 0.8, 0.4))
	var guard := Node3D.new()
	guard.name = "Guard"
	guard.position = Vector3(-6.0, 0.0, -12.55)
	lobby.add_child(guard)
	var guard_mi := MeshInstance3D.new()
	guard_mi.name = "Mesh"
	guard_mi.mesh = load(NPC_DIR + "vigilante_mesh.res") as Mesh
	guard_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guard.add_child(guard_mi)  # la malla mira a +Z: de cara a quien entra

	# Ascensores de puertas metálicas (pared del fondo, a la derecha)
	for x in [4.6, 8.0]:
		var tag := "A" if x < 6.0 else "B"
		_elevator_cabin(b, lobby, "Cabin" + tag, Transform3D(Basis(), Vector3(x, 0.1, -15.58)), 2.7)
		_piece(b, lobby, "ElevatorDoorL" + tag, Vector3(1.05, 2.7, 0.06), Vector3(x - 0.55, 1.4, -15.53), steel)
		_piece(b, lobby, "ElevatorDoorR" + tag, Vector3(1.05, 2.7, 0.06), Vector3(x + 0.55, 1.4, -15.53), steel)
		_piece(b, lobby, "ElevatorSeam" + tag, Vector3(0.025, 2.7, 0.02), Vector3(x, 1.4, -15.49), _pbr(Color(0.04, 0.04, 0.05), 0.5))
		_piece(b, lobby, "ElevatorIndicator" + tag, Vector3(0.6, 0.2, 0.04), Vector3(x, 3.15, -15.6), _pbr(Color(0.05, 0.05, 0.06), 0.4))
		b._label3d(lobby, "ElevatorFloor" + tag, "▲ 1" if tag == "A" else "▼ 2", Vector3(x, 3.15, -15.56), 34, Color(1.0, 0.55, 0.12), 0.0)
		_piece(b, lobby, "ElevatorButton" + tag, Vector3(0.12, 0.2, 0.04), Vector3(x + 1.5, 1.3, -15.6), _pbr(Color(1.0, 0.7, 0.2), 0.4, 0.0, 2.2))
	b._interactable(lobby, "ElevatorTrigger", "", Vector3(6.3, 1.5, -13.6), Vector3(7.0, 3, 3), "Subir", false, true)
	_light(lobby, "ElevatorLight", Vector3(6.3, 4.5, -13.5), 1.6, 7.0)

	# Maqueta del tajo en una vitrina (pared oeste)
	_piece(b, lobby, "ModelBase", Vector3(3.4, 0.9, 3.4), Vector3(-8.4, 0.45, -3.0), wood, true)
	_piece(b, lobby, "ModelBaseTrim", Vector3(3.5, 0.05, 3.5), Vector3(-8.4, 0.92, -3.0), gold)
	var relief := MeshInstance3D.new()
	relief.name = "ModelPit"
	relief.mesh = _pit_relief(1.45, 0.38)
	var relief_mat := StandardMaterial3D.new()
	relief_mat.vertex_color_use_as_albedo = true
	relief_mat.roughness = 0.85
	relief.material_override = relief_mat
	relief.position = Vector3(-8.4, 0.95, -3.0)
	lobby.add_child(relief)
	_piece(b, lobby, "ModelCase", Vector3(3.2, 1.3, 3.2), Vector3(-8.4, 1.6, -3.0), glass)
	for cx in [-1.6, 1.6]:
		for cz in [-1.6, 1.6]:
			_piece(b, lobby, "CasePost%d%d" % [int(cx), int(cz)], Vector3(0.06, 1.3, 0.06), Vector3(-8.4 + cx, 1.6, -3.0 + cz), steel)
	_piece(b, lobby, "CaseTop", Vector3(3.3, 0.05, 3.3), Vector3(-8.4, 2.26, -3.0), steel)
	_piece(b, lobby, "ModelLight", Vector3(2.8, 0.03, 2.8), Vector3(-8.4, 2.22, -3.0), _pbr(Color(1.0, 0.92, 0.75), 0.5, 0.0, 2.0))
	_light(lobby, "ModelSpot", Vector3(-8.4, 2.1, -3.0), 1.4, 4.5)
	b._label3d(lobby, "ModelPlaque", "MAQUETA · TAJO ABIERTO", Vector3(-6.68, 0.62, -3.0), 30, Color(0.95, 0.8, 0.4), PI / 2.0)

	# Sala de espera (pared este): dos sillones de cuero frente a frente, mesa baja y alfombra
	_piece(b, lobby, "Rug", Vector3(5.6, 0.02, 3.4), Vector3(7.6, 0.11, -3.0), _pbr(Color(0.1, 0.16, 0.3), 0.95))
	_piece(b, lobby, "RugBorder", Vector3(5.8, 0.015, 3.6), Vector3(7.6, 0.108, -3.0), _pbr(Color(0.75, 0.6, 0.25), 0.9))
	_sofa(b, lobby, "SofaE", Vector3(9.7, 0.0, -3.0), -90.0, 2.6)  # respaldo contra el muro, mira a -X
	_sofa(b, lobby, "SofaW", Vector3(5.4, 0.0, -3.0), 90.0, 2.6)  # mira a +X
	_piece(b, lobby, "CoffeeTable", Vector3(1.3, 0.05, 0.8), Vector3(7.6, 0.45, -3.0), _pbr(Color(0.85, 0.88, 0.9, 0.5), 0.05, 0.1))
	for lx in [-0.5, 0.5]:
		_piece(b, lobby, "CoffeeLeg%d" % int(lx * 10), Vector3(0.06, 0.4, 0.06), Vector3(7.6 + lx, 0.22, -3.0), gold)
	_piece(b, lobby, "Magazine", Vector3(0.3, 0.02, 0.22), Vector3(7.5, 0.49, -3.1), _pbr(Color(0.8, 0.2, 0.1), 0.6))
	_light(lobby, "WaitLight", Vector3(7.6, 3.4, -3.0), 1.4, 7.0)
	var lamp_post := _cylinder(lobby, "FloorLampPost", 0.04, 1.7, Vector3(10.2, 0.85, 1.2), gold)
	lamp_post.name = "FloorLampPost"
	_piece(b, lobby, "FloorLampShade", Vector3(0.5, 0.4, 0.5), Vector3(10.2, 1.8, 1.2), _pbr(Color(1.0, 0.88, 0.62), 0.6, 0.0, 1.8))
	_light(lobby, "FloorLamp", Vector3(10.0, 1.8, 1.2), 1.1, 5.5)

	# Plantas (palmeras en macetas) y cuadros de operaciones mineras
	_plant(b, lobby, "PlantFrontL", Vector3(-9.6, 0.1, 6.4), 1.2)
	_plant(b, lobby, "PlantFrontR", Vector3(9.6, 0.1, 6.4), 1.2)
	_plant(b, lobby, "PlantDesk", Vector3(-9.8, 0.1, -13.8), 1.0)
	_plant(b, lobby, "PlantElevator", Vector3(1.8, 0.1, -14.4), 0.9)
	_plant(b, lobby, "PlantSofa", Vector3(10.0, 0.1, -6.8), 1.0)
	_picture(b, lobby, "PictureTajo", "ART_TAJO", Vector3(-10.68, 3.1, -8.6), "+X")
	_picture(b, lobby, "PicturePlano", "ART_PLANO", Vector3(-10.68, 3.1, 2.4), "+X")
	_picture(b, lobby, "PictureCamion", "ART_CAMION", Vector3(10.68, 3.1, -6.8), "-X")
	_picture(b, lobby, "PictureNoche", "ART_NOCHE", Vector3(10.68, 3.1, -0.4), "-X")

	# Luz cálida y elegante, en contraste con la lluvia de afuera
	for pos: Vector3 in [Vector3(-5, 5.2, 3), Vector3(5, 5.2, 3), Vector3(-5, 5.2, -7), Vector3(5, 5.2, -7), Vector3(0, 5.2, -12)]:
		_light(lobby, "LobbyLight%d" % lobby.get_child_count(), pos, 1.5, 12.0)

	# Lourdes recibe a Nash en el lobby (disparo automático al entrar) y sube con él en el ascensor
	b._npc(lobby, "Lourdes", Vector3(1.9, 0.0, -2.2), Color(0.5, 0.52, 0.56), "", "LOURDES", 180.0, "lourdes")
	b._interactable(lobby, "TriggerLourdes", "PAR_LOURDES", Vector3(0, 1.5, 3.2), Vector3(7.0, 3, 4.0), "", true, true)


# ======================================================================
# Sala de directorio
# ======================================================================

## Cabina de ascensor para que, al abrirse las puertas, se vea un interior iluminado y no un hueco negro. `origin` es el centro
## del plano de las puertas, a ras de piso; +Z local mira hacia la sala y la cabina se extiende 2.2 m hacia -Z. Lleva marco
## (dos pilares y un dintel), paredes de nogal y acero, piso oscuro, techo con panel de luz, pasamanos y una luz cálida.
static func _elevator_cabin(b: Node, parent: Node, node_name: String, origin: Transform3D, door_h: float) -> void:
	var cabin := Node3D.new()
	cabin.name = node_name
	cabin.transform = origin
	parent.add_child(cabin)
	var steel := _pbr(Color(0.78, 0.8, 0.84), 0.25, 0.7, 0.12)
	var walnut := _pbr(WALNUT, 0.35)
	var frame := _pbr(Color(0.3, 0.3, 0.34), 0.3, 0.8)
	var panel := _pbr(Color(1.0, 0.9, 0.7), 0.5, 0.0, 2.2)
	var h := door_h
	for side in [-1.0, 1.0]:
		_piece(b, cabin, "Pillar%d" % int(side), Vector3(0.3, h + 0.1, 0.2), Vector3(side * 1.25, h * 0.5, -0.1), frame)
		_piece(b, cabin, "SideWall%d" % int(side), Vector3(0.1, h + 0.1, 2.1), Vector3(side * 1.25, h * 0.5, -1.1), walnut)
	_piece(b, cabin, "Header", Vector3(2.8, 0.55, 0.2), Vector3(0, h + 0.22, -0.1), frame)
	_piece(b, cabin, "Indicator", Vector3(0.6, 0.2, 0.04), Vector3(0, h + 0.22, 0.02), _pbr(Color(1.0, 0.55, 0.12), 0.4, 0.0, 2.2))
	_piece(b, cabin, "BackWall", Vector3(2.4, h + 0.1, 0.1), Vector3(0, h * 0.5, -2.15), steel)
	_piece(b, cabin, "Floor", Vector3(2.4, 0.1, 2.1), Vector3(0, -0.04, -1.1), _pbr(Color(0.2, 0.19, 0.18), 0.1), true)  # con colisión: Nash se para dentro
	_piece(b, cabin, "Ceiling", Vector3(2.6, 0.1, 2.3), Vector3(0, h + 0.05, -1.1), steel)
	_piece(b, cabin, "CeilingLight", Vector3(1.4, 0.03, 1.3), Vector3(0, h - 0.01, -1.1), panel)
	_piece(b, cabin, "Handrail", Vector3(2.0, 0.05, 0.05), Vector3(0, 0.95, -2.05), _pbr(Color(0.85, 0.7, 0.35), 0.3, 0.85))
	_light(cabin, "CabinLight", Vector3(0, h - 0.4, -0.9), 1.6, 4.5)


static func _chair(b: Node, parent: Node, node_name: String, pos: Vector3, yaw_degrees: float) -> void:
	var chair := Node3D.new()
	chair.name = node_name
	chair.position = pos
	chair.rotation_degrees.y = yaw_degrees  # 0: el asiento mira a -Z
	parent.add_child(chair)
	var leather := _pbr(Color(0.07, 0.07, 0.09), 0.45)
	_piece(b, chair, "Seat", Vector3(0.55, 0.1, 0.55), Vector3(0, 0.46, 0), leather)
	_piece(b, chair, "Back", Vector3(0.55, 0.62, 0.08), Vector3(0, 0.82, 0.26), leather)
	_piece(b, chair, "Post", Vector3(0.07, 0.4, 0.07), Vector3(0, 0.22, 0), _pbr(Color(0.6, 0.62, 0.66), 0.3, 0.9))
	_piece(b, chair, "Base", Vector3(0.5, 0.04, 0.5), Vector3(0, 0.02, 0), _pbr(Color(0.6, 0.62, 0.66), 0.3, 0.9))


static func _sala(b: Node, root: Node3D) -> void:
	var sala := Node3D.new()
	sala.name = "Sala"
	root.add_child(sala)
	b._box(sala, "Base", Vector3(18.8, SALA_Y - 0.4, 12.8), Vector3(0, (SALA_Y - 0.4) / 2.0, -32.2), Color(0.16, 0.16, 0.19))
	b._box(sala, "Floor", Vector3(18, 0.4, 12), Vector3(0, SALA_Y - 0.2, -32), Color(0.3, 0.22, 0.16))
	var plaster := Color(0.66, 0.58, 0.48)  # paredes cálidas: la sala se ve acogedora frente a la noche de afuera
	b._box(sala, "WallL", Vector3(0.4, 5, 12), Vector3(-9, SALA_Y + 2.5, -32), plaster)
	b._box(sala, "WallR", Vector3(0.4, 5, 12), Vector3(9, SALA_Y + 2.5, -32), plaster)
	b._box(sala, "WallEntry", Vector3(18, 5, 0.4), Vector3(0, SALA_Y + 2.5, -26), plaster)
	_picture(b, sala, "PictureEast1", "ART_TAJO", Vector3(8.76, SALA_Y + 2.6, -33.5), "-X")
	_picture(b, sala, "PictureEast2", "ART_NOCHE", Vector3(8.76, SALA_Y + 2.6, -30.0), "-X")
	_picture(b, sala, "PictureWest1", "ART_PLANO", Vector3(-8.76, SALA_Y + 2.6, -33.5), "+X")
	_picture(b, sala, "PictureWest2", "ART_CAMION", Vector3(-8.76, SALA_Y + 2.6, -31.7), "+X")
	b._box(sala, "WindowGlass", Vector3(18, 5, 0.1), Vector3(0, SALA_Y + 2.5, -38), Color(0.4, 0.6, 0.8, 0.10), false)
	for i in 5:  # parteluces del ventanal
		b._box(sala, "Mullion%d" % i, Vector3(0.15, 5, 0.25), Vector3(-6.0 + i * 3.0, SALA_Y + 2.5, -38), Color(0.06, 0.06, 0.08), false)
	b._box(sala, "Sill", Vector3(18.4, 0.15, 0.5), Vector3(0, SALA_Y + 0.07, -38.1), Color(0.06, 0.06, 0.08), false)
	b._wall(sala, "WindowCollision", Vector3(18, 5, 0.4), Vector3(0, SALA_Y + 2.5, -38.3))
	b._box(sala, "Ceiling", Vector3(18, 0.3, 12), Vector3(0, SALA_Y + 5.15, -32), Color(0.3, 0.3, 0.34), false)

	# Mesa larga al centro (a lo largo de Z), con sus sillas
	var wood := _pbr(Color(0.33, 0.19, 0.09), 0.3)
	_piece(b, sala, "Table", Vector3(TABLE_SIZE.x, 0.1, TABLE_SIZE.z), TABLE_CENTER + Vector3(0, 0.78, 0), wood, true)
	for z in [-1.9, 1.9]:
		_piece(b, sala, "TableLeg%d" % int(z), Vector3(1.2, 0.75, 0.4), TABLE_CENTER + Vector3(0, 0.38, z), _pbr(Color(0.2, 0.11, 0.06), 0.4))
	# Papeles, un vaso de café de Valdivia y el casco de Lucía (aparece cuando ella entra)
	for i in 3:
		_piece(b, sala, "Papers%d" % i, Vector3(0.3, 0.012, 0.22), TABLE_CENTER + Vector3(-0.3 + i * 0.3, 0.835, 2.0 - i * 0.7), _pbr(Color(0.92, 0.92, 0.9), 0.8))
	_piece(b, sala, "CoffeeCup", Vector3(0.09, 0.11, 0.09), TABLE_CENTER + Vector3(0.25, 0.89, -2.6), _pbr(Color(0.95, 0.95, 0.95), 0.5))
	var helmet := Node3D.new()
	helmet.name = "TableHelmet"
	helmet.position = TABLE_CENTER + Vector3(0.0, 0.83, 2.7)
	helmet.visible = false
	sala.add_child(helmet)
	_sphere(helmet, "Shell", 0.15, Vector3(0, 0.05, 0), _pbr(Color(0.98, 0.78, 0.08), 0.2, 0.1), Vector3(1.0, 0.8, 1.15))
	_cylinder(helmet, "Brim", 0.19, 0.015, Vector3(0, 0.0, 0.02), _pbr(Color(0.98, 0.78, 0.08), 0.2, 0.1))
	for i in 3:
		_sphere(helmet, "Drop%d" % i, 0.012, Vector3(-0.1 + i * 0.1, -0.01, 0.14), _pbr(Color(0.6, 0.75, 0.9, 0.6), 0.05), Vector3(1.0, 1.4, 1.0))
	# Sillas: la de Lourdes (centro, lado este) y cuatro vacías, sin tapar el lugar de Nash (centro, lado oeste)
	_chair(b, sala, "ChairLourdes", Vector3(1.78, SALA_Y, -31.8), 90.0)
	for x in [-1.5, 1.5]:
		for z in [-34.1, -29.5]:
			if x > 0.0 and absf(z + 31.8) < 0.5:
				continue
			_chair(b, sala, "ChairEmpty%d_%d" % [int(x * 10), int(-z)], Vector3(x * 1.1, SALA_Y, z), 90.0 if x < 0.0 else -90.0)
	# La puerta de entrada (sur): Lucía la abre de golpe (paragsha_level.gd gira DoorPivot)
	b._box(sala, "DoorFrame", Vector3(1.4, 2.5, 0.5), Vector3(5.0, SALA_Y + 1.25, -26.0), Color(0.12, 0.08, 0.05), false)
	var pivot := Node3D.new()
	pivot.name = "DoorPivot"
	pivot.position = Vector3(4.4, SALA_Y, -26.05)
	sala.add_child(pivot)
	_piece(b, pivot, "Door", Vector3(1.15, 2.3, 0.08), Vector3(0.6, 1.15, 0.0), _pbr(Color(0.3, 0.17, 0.09), 0.35))

	# Los cuatro de la negociación (nadie más en la sala). Valdivia de pie en la cabecera norte, junto al ventanal;
	# Lucía al otro extremo (entra por la puerta, empieza oculta); Lourdes sentada en el centro del lado este, de mediadora;
	# Nash (el jugador) de pie en el centro del lado oeste: paragsha_level.gd lo coloca en SALA_POSITION.
	b._npc(sala, "Valdivia", Vector3(0, SALA_Y, -35.9), Color(0.08, 0.08, 0.1), "4 % = 120 · 8 % = 100", "VALDIVIA", 180.0, "valdivia")
	var lucia: Node3D = b._npc(sala, "Lucia", Vector3(5.0, SALA_Y, -26.7), Color(0.95, 0.5, 0.1), "Huelga = 55 · Negociar = 70", "LUCIA", 0.0, "lucia")
	lucia.visible = false
	var lourdes: Node3D = b._npc(sala, "LourdesSala", Vector3(1.89, SALA_Y + 0.225, -31.8), Color(0.5, 0.52, 0.56), "", "LOURDES", 90.0, "lourdes")
	var lourdes_model := lourdes.get_node("Model")
	lourdes_model.set("rest_anim", &"sit")
	lourdes_model.set("talk_anim", &"sit")  # sentada: habla sin levantarse (la boca la mueve SpeakerActor)
	lourdes.get_node("SpeakerActor").set("focus_height", 1.08)  # la cabeza va a ~1.3 m del piso (sentada, subida a la silla)

	# Ascensor de la sala (pared oeste, al sur de los cuadros): Nash se va por aquí en el final verdadero. Las puertas
	# (SalaElevDoorL/R) se deslizan en Z desde paragsha_level.gd.
	# La cabina sale de la pared (2.2 m hacia la sala); las puertas (SalaElevDoorL/R) se deslizan en Z desde paragsha_level.gd.
	var steel := _pbr(Color(0.86, 0.88, 0.92), 0.3, 0.7, 0.18)
	_elevator_cabin(b, sala, "SalaCabin", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-6.5, SALA_Y, ELEV_Z)), 2.7)
	_piece(b, sala, "SalaElevDoorL", Vector3(0.06, 2.6, 1.05), Vector3(-6.42, SALA_Y + 1.35, ELEV_Z + 0.53), steel)
	_piece(b, sala, "SalaElevDoorR", Vector3(0.06, 2.6, 1.05), Vector3(-6.42, SALA_Y + 1.35, ELEV_Z - 0.53), steel)
	# El tajo a lo lejos, al norte de la protesta (se enciende en cascada al final del final verdadero)
	var tajo := Node3D.new()
	tajo.name = "TajoLights"
	tajo.set_script(load(SCRIPT_DIR + "tajo_lights.gd"))
	tajo.position = Vector3(0, 50, -112)  # una loma alta: asoma por encima del edificio visto desde la plaza
	tajo.set("base_height", 50.0)
	root.add_child(tajo)

	# Lluvia corriendo por el cristal (por dentro) y el reflejo de Nash al otro lado (plano del vidrio; paragsha_level.gd lo muestra)
	var glass_rain := MeshInstance3D.new()
	glass_rain.name = "GlassRain"
	glass_rain.set_script(load(SCRIPT_DIR + "glass_rain.gd"))
	glass_rain.position = Vector3(0, SALA_Y + 2.5, -37.93)
	sala.add_child(glass_rain)
	var reflection: Node3D = b._model(sala, "nash", "NashReflection")
	reflection.position = Vector3(-1.75, SALA_Y, -44.2)

	var board := Node3D.new()
	board.name = "MatrixBoard"
	board.set_script(load(SCRIPT_DIR + "matrix_board.gd"))
	board.position = Vector3(0, SALA_Y + 3.1, -37.7)
	sala.add_child(board)
	_light(sala, "SalaLight", Vector3(0, SALA_Y + 4.4, -32), 2.2, 22.0, Color(1.0, 0.85, 0.6))
	_light(sala, "SalaLightNorth", Vector3(0, SALA_Y + 3.6, -35.0), 1.6, 9.0, Color(1.0, 0.9, 0.72))
	_light(sala, "SalaLightSouth", Vector3(0, SALA_Y + 3.6, -28.5), 1.6, 9.0, Color(1.0, 0.9, 0.72))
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


# ======================================================================
# Protesta
# ======================================================================

static func _miner_mesh(pose: String) -> Mesh:
	return load(NPC_DIR + "minero_%s_mesh.res" % pose) as Mesh


## Mineros NPC (los de Meshy, con casco y chaleco naranja), linternas frontales y la banderola "8 % O PARAMOS", al norte del edificio.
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
		["Bodies", _miner_mesh("relaxed"), null],
		["BodiesFist", _miner_mesh("fist"), null],
		["BodiesCheer", _miner_mesh("cheer"), null],
		["Lamps", _glow_quad(0.42), b._glow_material(Color(1.0, 0.93, 0.75, 1.0))],
	]
	for part: Array in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[1]
		mm.custom_aabb = aabb
		var mmi := MultiMeshInstance3D.new()
		mmi.name = part[0]
		mmi.multimesh = mm
		if part[2] != null:
			mmi.material_override = part[2]  # los mineros llevan sus materiales en la malla
		crowd.add_child(mmi)

	# Banderola entre dos postes, mirando hacia el edificio (+Z)
	b._box(protest, "BannerCloth", Vector3(14, 2.4, 0.15), Vector3(0, 3.7, -51), Color(0.75, 0.12, 0.1), false, 0.35)
	b._box(protest, "BannerPoleL", Vector3(0.2, 5.4, 0.2), Vector3(-7.2, 2.7, -51), Color(0.2, 0.2, 0.22), false)
	b._box(protest, "BannerPoleR", Vector3(0.2, 5.4, 0.2), Vector3(7.2, 2.7, -51), Color(0.2, 0.2, 0.22), false)
	b._label3d(protest, "BannerText", "8 % O PARAMOS", Vector3(0, 3.7, -50.9), 110, Color.WHITE)
	# Lluvia sobre la protesta (la que sigue al jugador no cae dentro del edificio; esta se ve por el ventanal)
	var rain: GPUParticles3D = b._rain(protest, Vector3(0, 12, -64))
	rain.name = "ProtestRain"
	rain.amount = 700
	(rain.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(26, 0.5, 26)
	rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 34, 60))
	# Luz cálida sobre la multitud (sin sombras)
	for side in [-1.0, 1.0]:
		var light := OmniLight3D.new()
		light.name = "ProtestLight%s" % ("L" if side < 0.0 else "R")
		light.position = Vector3(side * 14.0, 7.0, -62.0)
		light.light_color = Color(1.0, 0.72, 0.4)
		light.light_energy = 2.2
		light.omni_range = 30.0
		protest.add_child(light)


static func _glow_quad(size: float) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	return mesh
