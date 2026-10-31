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

const BuildYard := preload("res://dev/build_paragsha_yard.gd")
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
## La escalera del lobby a la sala (el edificio tiene dos pisos): sube hacia el norte, de y = 0.1 en STAIRS_FOOT_Z a SALA_Y en
## STAIRS_TOP_Z, y desemboca en la puerta de la sala (muro en z = -26). paragsha_level.gd usa los mismos números.
const STAIRS_X := 5.0
const STAIRS_WIDTH := 2.8
const STAIRS_FOOT_Z := -15.2
const STAIRS_TOP_Z := -25.0
const STAIRS_STEPS := 28
const FLOOR_Y := 0.1  # el mármol del lobby


static func build(b: Node) -> void:
	var root := Node3D.new()
	root.name = "Paragsha"
	root.set_script(load(SCRIPT_DIR + "paragsha_level.gd"))
	root.set("default_state", 3)  # PARAGSHA
	b._world(root)

	# Suelo: del portón de entrada (sur) hasta la plaza de la protesta, al norte de la sala. El material (tierra, concreto y charcos)
	# y el entorno los pone build_paragsha_yard.gd; el cerco del patio (z = 44) es el límite sur.
	b._box(root, "Ground", Vector3(100, 0.4, 176), Vector3(0, -0.2, -42), Color(0.07, 0.09, 0.11), true, 0.0, 0.25)
	b._wall(root, "WallE", Vector3(1, 6, 176), Vector3(50.5, 3, -42))
	b._wall(root, "WallW", Vector3(1, 6, 176), Vector3(-50.5, 3, -42))
	b._wall(root, "WallN", Vector3(100, 6, 1), Vector3(0, 3, -130.5))
	b._wall(root, "WallS", Vector3(100, 6, 1), Vector3(0, 3, 46.5))

	# --- Exterior: garita, banderola y decenas de mineros ---
	var ext := Node3D.new()
	ext.name = "Exterior"
	root.add_child(ext)
	b._box(ext, "GatePillarL", Vector3(1.5, 6, 1.5), Vector3(-7, 3, 10), Color(0.2, 0.22, 0.25))
	b._box(ext, "GatePillarR", Vector3(1.5, 6, 1.5), Vector3(7, 3, 10), Color(0.2, 0.22, 0.25))
	b._box(ext, "GateSign", Vector3(16, 1.4, 0.5), Vector3(0, 6.3, 10), Color(0.08, 0.08, 0.1), false)
	b._label3d(ext, "GateLabel", "CÍA. MINERA CRÁTER S.A.A.", Vector3(0, 6.3, 10.4), 64, Color(1.0, 0.85, 0.3))
	b._wall(ext, "GateBarrier", Vector3(6, 3, 0.5), Vector3(-4.5, 1.5, 9.5))
	b._wall(ext, "GateBarrier2", Vector3(6, 3, 0.5), Vector3(4.5, 1.5, 9.5))

	_entrance_maze(b, ext)

	_lobby(b, root)
	_sala(b, root)

	# --- La protesta, abajo frente al ventanal ---
	_build_protest(b, root)

	# --- La explanada: suelo de tierra y concreto, cerco, oficinas, galpones, postes y el fondo (castillo, cerros, carreteras) ---
	BuildYard.build(b, root)

	b._spawn_player(root, Vector3(0, 0.1, 36))
	b._save(root, "res://scenes/Paragsha.tscn")


## Los mineros cierran la entrada a las oficinas con TRES CORDONES de lado a lado del patio (el laberinto): filas de mineros de Meshy, hombro con hombro,
## con sus carteles hechos a mano y los puños en alto, cada una con UN hueco ancho y a la vista, del lado contrario al de la anterior, para que el jugador
## zigzaguee de un hueco al siguiente. Cada fila se arma en grupos cortos (`MAZE_CHUNK` m: así el juego solo dibuja los que se ven) a una distancia pareja
## y es sólida DONDE SE VE CADA MINERO (una cápsula por minero, ver `CrowdFill.solid`): ni paredes invisibles ni huecos escondidos; el hueco mide
## `2 * MAZE_GAP_HALF` entre los hombros de los mineros de sus dos lados. Junto a cada hueco la fila es doble (más espesa) y cuelga un farol cálido que
## marca el camino. Detrás de la última fila, la banderola. Filas: [z, x del centro del hueco].
const MAZE_ROWS := [[29.0, 8.0], [23.0, -6.0], [17.0, 4.0]]
## Separación (m) entre minero y minero de una fila, ancho de cada cápsula y a qué distancia (m) de cada hueco la fila es doble.
const MAZE_SPACING := 0.66
const MAZE_BODY_RADIUS := 0.3
const MAZE_DOUBLE_NEAR := 7.0
const MAZE_CHUNK := 9.0
## Toldo de plástico sobre un tramo de mineros (vigilia bajo la lluvia): lona azul o amarilla un poco caída hacia el sur, con palos
## de eucalipto a los costados y amarrada con soguillas; la lluvia de la explanada choca con él (GPUParticlesCollisionBox3D) y abajo
## no llueve.
const TARP_COLORS := [Color(0.13, 0.32, 0.62), Color(0.86, 0.66, 0.12), Color(0.13, 0.36, 0.56)]
const TARP_HEIGHT := 4.45  # sobre los carteles en alto (el más alto llega a ~4.0 m)
const TARP_DEPTH := 3.2


static func _tarp(ext: Node3D, node_name: String, x0: float, x1: float, z: float, variant: int) -> void:
	var tarp := Node3D.new()
	tarp.name = node_name
	tarp.position = Vector3((x0 + x1) * 0.5, TARP_HEIGHT, z)
	ext.add_child(tarp)
	var length := x1 - x0 - 0.3
	var cloth := MeshInstance3D.new()
	cloth.name = "Cloth"
	var plane := BoxMesh.new()
	plane.size = Vector3(length, 0.03, TARP_DEPTH)
	cloth.mesh = plane
	cloth.rotation.x = deg_to_rad(-7.0)  # cae hacia el sur (+Z): el agua escurre hacia la explanada
	var mat := StandardMaterial3D.new()
	mat.albedo_color = TARP_COLORS[variant % TARP_COLORS.size()]
	mat.roughness = 0.35
	mat.specular = 0.7
	mat.emission_enabled = true  # la lona deja pasar algo de luz: de noche se lee su color
	mat.emission = mat.albedo_color * 0.35
	mat.emission_energy_multiplier = 0.9
	cloth.material_override = mat
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tarp.add_child(cloth)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.36, 0.25, 0.15)
	pole_mat.roughness = 0.85
	var poles := maxi(2, int(length / 5.0) + 1)
	for i in poles:
		var x := -length * 0.5 + length * float(i) / float(poles - 1)
		for side in [-1.0, 1.0]:
			var stick := CylinderMesh.new()
			stick.top_radius = 0.035
			stick.bottom_radius = 0.04
			var top: float = TARP_HEIGHT - float(side) * 0.2  # el lado sur (+Z) del toldo queda más bajo
			stick.height = top
			var pole := MeshInstance3D.new()
			pole.mesh = stick
			pole.material_override = pole_mat
			pole.position = Vector3(x, top * 0.5 - TARP_HEIGHT, float(side) * TARP_DEPTH * 0.5 * 0.98)
			tarp.add_child(pole)
	var collider := GPUParticlesCollisionBox3D.new()
	collider.name = "RainStop"
	collider.size = Vector3(length, 0.4, TARP_DEPTH)
	collider.position = Vector3(0.0, 0.15, 0.0)
	tarp.add_child(collider)


## Banderola de los mineros: centro en x (lejos del hueco de la última fila), tamaño de la tela y altura de su borde de abajo (m).
const BANNER_X := -3.5
const BANNER_SIZE := Vector2(6.4, 1.15)
const BANNER_BOTTOM := 1.55
const BANNER_ART := "res://assets/signs/BANNER_PARAMOS.png"
const MAZE_GAP_HALF := 2.0
const MAZE_X := 34.0

static func _entrance_maze(b: Node, ext: Node3D) -> void:
	var seed_value := 4338
	for row_index in MAZE_ROWS.size():
		var z: float = MAZE_ROWS[row_index][0]
		var gap: float = MAZE_ROWS[row_index][1]
		var chunk_index := 0
		# dos tramos: del cerco oeste al hueco y del hueco al cerco este
		var segments := [[-MAZE_X, gap - MAZE_GAP_HALF], [gap + MAZE_GAP_HALF, MAZE_X]]
		for seg_index in 2:
			var x0: float = segments[seg_index][0]
			var x1: float = segments[seg_index][1]
			var chunks := maxi(int(ceil((x1 - x0) / MAZE_CHUNK)), 1)
			for k in chunks:
				var a: float = x0 + (x1 - x0) * float(k) / float(chunks)
				var c: float = x0 + (x1 - x0) * float(k + 1) / float(chunks)
				# los centros van de un hombro a otro: el primero y el último rozan el borde del grupo (los vecinos quedan pegados, 2 radios)
				var near_gap := absf((a + c) * 0.5 - gap) < MAZE_GAP_HALF + MAZE_DOUBLE_NEAR
				seed_value += 17
				var crowd := MultiMesh.new()
				crowd.transform_format = MultiMesh.TRANSFORM_3D
				crowd.mesh = _miner_mesh("relaxed")
				var node := MultiMeshInstance3D.new()
				node.name = "MazeRow%d_%d" % [row_index, chunk_index]
				chunk_index += 1
				node.set_script(load(SCRIPT_DIR + "crowd_fill.gd"))
				node.multimesh = crowd
				node.set("line_spacing", MAZE_SPACING)
				node.set("scatter", 0.45)  # fuera de línea: unos adelantan, otros se quedan atrás, cada uno mira para donde le da la gana
				node.set("yaw_range", 0.8)
				node.set("rank_gaps", 0.2 if near_gap else 0.5)
				node.set("sign_max_lift", 0.3)
				node.set("sign_min_gap", 1.75)
				node.set("emotes", true)
				node.set("chant", true)  # la consigna recorre el cordón en oleadas: gritan, saltan y suben el puño
				node.set("ranks", 2)  # fila de atrás: más espesa junto a los huecos y rala en el resto
				node.set("rank_depth", 0.55)
				node.set("solid", true)
				node.set("body_radius", MAZE_BODY_RADIUS)
				node.set("x_range", Vector2(a + MAZE_BODY_RADIUS, c - MAZE_BODY_RADIUS))
				node.set("z_range", Vector2(z, z))
				node.set("seed_value", seed_value)
				node.set("sign_share", 0.32 if near_gap else 0.2)
				node.set("raised_share", 0.3)
				node.set("face_yaw", 0.0)  # de cara al sur: a quien llega a la explanada
				node.set("sway", 0.04)
				node.set("animated_count", 3 if near_gap else 2)  # mineros con esqueleto: respiran y gritan la consigna con la ola
				ext.add_child(node)
				var fist := MultiMesh.new()
				fist.transform_format = MultiMesh.TRANSFORM_3D
				fist.mesh = _miner_mesh("fist")
				var fist_node := MultiMeshInstance3D.new()
				fist_node.name = "Raised"
				fist_node.multimesh = fist
				node.add_child(fist_node)
			_tarp(ext, "Tarp%d_%d" % [row_index, seg_index], x0, x1, z, row_index + seg_index)
		# un farol cálido sobre cada hueco, a la altura del toldo: se ve de lejos y marca por dónde se pasa
		b._lamp(ext, "MazeLamp%d" % row_index, Vector3(gap, 3.3, z + 1.2), 2.6, 11.0, Color(1.0, 0.78, 0.5), false)
	# Lluvia sobre la explanada que se ve desde dentro por los ventanales del lobby (la que sigue al jugador se apaga bajo techo)
	var facade_rain: GPUParticles3D = b._rain(ext, Vector3(0, 11, 24))
	facade_rain.name = "FacadeRain"
	facade_rain.amount = 900
	(facade_rain.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(26, 0.5, 17)
	(facade_rain.process_material as ParticleProcessMaterial).collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT  # no llueve bajo los toldos
	facade_rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 36, 60))
	# Banderola "8 % O PARAMOS" en manos de los mineros: tela entre dos palos que sostienen dos de ellos, justo detrás de la última fila
	# (la que queda frente a la puerta), a la altura de sus cabezas y de cara a quien llega (sur). Si existe
	# assets/signs/BANNER_PARAMOS.png se usa esa imagen en la tela; si no, tela roja con el texto.
	var banner_center := Vector3(BANNER_X, 0.0, MAZE_ROWS[2][0] - 1.5)
	var banner := Node3D.new()
	banner.name = "Banner"
	banner.position = banner_center
	ext.add_child(banner)
	var cloth := MeshInstance3D.new()
	cloth.name = "Cloth"
	var quad := QuadMesh.new()
	quad.size = Vector2(BANNER_SIZE.x, BANNER_SIZE.y)
	cloth.mesh = quad
	cloth.position = Vector3(0.0, BANNER_BOTTOM + BANNER_SIZE.y * 0.5, 0.0)
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth_mat.roughness = 0.75
	cloth_mat.emission_enabled = true  # se lee de noche, bajo la lluvia
	cloth_mat.emission_energy_multiplier = 0.35
	var art := BANNER_ART if ResourceLoader.exists(BANNER_ART) else ""
	if art != "":
		cloth_mat.albedo_texture = load(art)
		cloth_mat.emission_texture = cloth_mat.albedo_texture
	else:
		cloth_mat.albedo_color = Color(0.72, 0.1, 0.08)
		cloth_mat.emission = Color(0.72, 0.1, 0.08)
		b._label3d(banner, "BannerLabel", "8 % O PARAMOS", Vector3(0.0, BANNER_BOTTOM + BANNER_SIZE.y * 0.5, 0.03), 72, Color.WHITE)
	cloth.material_override = cloth_mat
	banner.add_child(cloth)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.36, 0.25, 0.15)
	pole_mat.roughness = 0.85
	for side in [-1.0, 1.0]:  # palos de eucalipto, de la mano del minero al borde de la tela
		var pole := MeshInstance3D.new()
		pole.name = "Pole%s" % ("L" if side < 0.0 else "R")
		var stick := CylinderMesh.new()
		stick.top_radius = 0.025
		stick.bottom_radius = 0.03
		stick.height = BANNER_BOTTOM + BANNER_SIZE.y + 0.25 - 1.0
		pole.mesh = stick
		pole.material_override = pole_mat
		pole.position = Vector3(side * (BANNER_SIZE.x * 0.5 + 0.03), 1.0 + stick.height * 0.5, -0.02)
		banner.add_child(pole)
	# Apenas se entra a la explanada los mineros avisan que no se mueven (PAR_MINEROS)
	b._interactable(ext, "TriggerMineros", "PAR_MINEROS", Vector3(0, 1.5, 33.5), Vector3(40, 3, 3), "", true, true)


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


## Material con textura (assets/lobby/TEX_*.png) repetida en el mundo cada 1 / `per_meter` m (triplanar: sin estirarse en ninguna cara).
## Si la textura no existe cae al color liso `fallback`.
static func _textured(tex_name: String, per_meter: float, rough: float, fallback: Color, metallic := 0.0, tint := Color.WHITE) -> StandardMaterial3D:
	var m := _pbr(fallback, rough, metallic)
	var tex := load(LOBBY_ART_DIR + tex_name + ".png") as Texture2D
	if tex != null:
		m.albedo_color = tint
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * per_meter
		var normal: Texture2D = load(LOBBY_ART_DIR + tex_name + "_N.png") as Texture2D if ResourceLoader.exists(LOBBY_ART_DIR + tex_name + "_N.png") else null  # relieve opcional (TEX_<nombre>_N.png)
		if normal != null:
			m.normal_enabled = true
			m.normal_texture = normal
			m.normal_scale = 0.45
	return m


## Un volumen sólido invisible: los muebles hechos de varias piezas (sillones, mesa, vitrina, plantas) no se atraviesan.
static func _blocker(parent: Node, node_name: String, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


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
	_blocker(plant, "Block", Vector3(0.72, 1.4, 0.72), Vector3(0, 0.7, 0))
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
	var leather := _textured("TEX_LEATHER", 1.4, 0.45, Color(0.42, 0.2, 0.11))
	_blocker(sofa, "Block", Vector3(length, 1.05, 0.95), Vector3(0, 0.52, -0.02))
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
	var marble_tex := load(LOBBY_ART_DIR + "TEX_FLOOR.png") as Texture2D
	if marble_tex != null:  # baldosas de 4 m con vetas
		marble.albedo_texture = marble_tex
		marble.uv1_scale = Vector3(5.5, 6.0, 1.0)
	marble.metallic_specular = 0.9
	var inlay := _pbr(Color(0.16, 0.14, 0.13), 0.1)
	var wall_mat := _textured("TEX_WALL", 0.25, 0.8, Color(0.8, 0.72, 0.6))
	var wood := _textured("TEX_WOOD", 0.8, 0.32, WALNUT)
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
	# muro del fondo con el hueco de la escalera a la sala (x de STAIRS_X - 1.4 a STAIRS_X + 1.4)
	_piece(b, lobby, "WallBackL", Vector3(14.6, 6, 0.5), Vector3(-3.7, 3, -16), wall_mat, true)
	_piece(b, lobby, "WallBackR", Vector3(4.6, 6, 0.5), Vector3(8.7, 3, -16), wall_mat, true)
	_piece(b, lobby, "WallBackTop", Vector3(2.8, 2.7, 0.5), Vector3(STAIRS_X, 4.65, -16), wall_mat, true)  # sólido: saltando en la escalera se atravesaba
	for side in [-1.0, 1.0]:
		_piece(b, lobby, "Wainscot%d" % int(side), Vector3(0.12, 1.2, 23.4), Vector3(side * 10.7, 0.7, -4), wood)
		_piece(b, lobby, "Trim%d" % int(side), Vector3(0.14, 0.06, 23.4), Vector3(side * 10.7, 1.33, -4), gold)
	_piece(b, lobby, "WainscotBackL", Vector3(14.3, 1.2, 0.12), Vector3(-3.55, 0.7, -15.7), wood)
	_piece(b, lobby, "WainscotBackR", Vector3(4.3, 1.2, 0.12), Vector3(8.55, 0.7, -15.7), wood)
	_piece(b, lobby, "Ceiling", Vector3(22, 0.3, 24), Vector3(0, 6.15, -4), _textured("TEX_CEILING", 0.5, 0.9, Color(0.88, 0.84, 0.78)))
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
	_piece(b, lobby, "ReceptionTop", Vector3(5.2, 0.07, 1.15), Vector3(-6.0, 1.14, -11.3), _textured("TEX_STONE", 0.6, 0.12, Color(0.92, 0.9, 0.86)))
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
	var guard_model: Node3D = b._model(guard, "npc_guardia")  # el vigilante animado (respira) de dev/build_models.gd
	guard_model.rotation.y = PI  # los modelos con esqueleto miran a -Z: de cara a quien entra

	_stairs(b, lobby)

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
	_piece(b, lobby, "ModelCase", Vector3(3.2, 1.3, 3.2), Vector3(-8.4, 1.6, -3.0), glass, true)  # el vidrio de la vitrina no se atraviesa
	for cx in [-1.6, 1.6]:
		for cz in [-1.6, 1.6]:
			_piece(b, lobby, "CasePost%d%d" % [int(cx), int(cz)], Vector3(0.06, 1.3, 0.06), Vector3(-8.4 + cx, 1.6, -3.0 + cz), steel)
	_piece(b, lobby, "CaseTop", Vector3(3.3, 0.05, 3.3), Vector3(-8.4, 2.26, -3.0), steel)
	_piece(b, lobby, "ModelLight", Vector3(2.8, 0.03, 2.8), Vector3(-8.4, 2.22, -3.0), _pbr(Color(1.0, 0.92, 0.75), 0.5, 0.0, 2.0))
	_light(lobby, "ModelSpot", Vector3(-8.4, 2.1, -3.0), 1.4, 4.5)
	b._label3d(lobby, "ModelPlaque", "MAQUETA · TAJO ABIERTO", Vector3(-6.68, 0.62, -3.0), 30, Color(0.95, 0.8, 0.4), PI / 2.0)

	# Sala de espera (pared este): dos sillones de cuero frente a frente, mesa baja y alfombra
	_piece(b, lobby, "Rug", Vector3(5.6, 0.02, 3.4), Vector3(7.6, 0.11, -3.0), _textured("TEX_CARPET", 1.0, 0.95, Color(0.1, 0.16, 0.3)))
	_piece(b, lobby, "RugBorder", Vector3(5.8, 0.015, 3.6), Vector3(7.6, 0.108, -3.0), _pbr(Color(0.75, 0.6, 0.25), 0.9))
	_sofa(b, lobby, "SofaE", Vector3(9.7, 0.0, -3.0), -90.0, 2.6)  # respaldo contra el muro, mira a -X
	_sofa(b, lobby, "SofaW", Vector3(5.4, 0.0, -3.0), 90.0, 2.6)  # mira a +X
	_piece(b, lobby, "CoffeeTable", Vector3(1.3, 0.05, 0.8), Vector3(7.6, 0.45, -3.0), _pbr(Color(0.85, 0.88, 0.9, 0.5), 0.05, 0.1))
	_blocker(lobby, "CoffeeTableBlock", Vector3(1.3, 0.5, 0.8), Vector3(7.6, 0.35, -3.0))
	for lx in [-0.5, 0.5]:
		_piece(b, lobby, "CoffeeLeg%d" % int(lx * 10), Vector3(0.06, 0.4, 0.06), Vector3(7.6 + lx, 0.22, -3.0), gold)
	_piece(b, lobby, "Magazine", Vector3(0.3, 0.02, 0.22), Vector3(7.5, 0.49, -3.1), _pbr(Color(0.8, 0.2, 0.1), 0.6))
	_light(lobby, "WaitLight", Vector3(7.6, 3.4, -3.0), 1.4, 7.0)
	var lamp_post := _cylinder(lobby, "FloorLampPost", 0.04, 1.7, Vector3(10.2, 0.85, 1.2), gold)
	lamp_post.name = "FloorLampPost"
	_piece(b, lobby, "FloorLampShade", Vector3(0.5, 0.4, 0.5), Vector3(10.2, 1.8, 1.2), _pbr(Color(1.0, 0.88, 0.62), 0.6, 0.0, 1.8))
	_light(lobby, "FloorLamp", Vector3(10.0, 1.8, 1.2), 1.1, 5.5)
	_blocker(lobby, "FloorLampBlock", Vector3(0.5, 2.0, 0.5), Vector3(10.2, 1.0, 1.2))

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
	b._npc(lobby, "Lourdes", Vector3(1.9, 0.1, -2.2), Color(0.5, 0.52, 0.56), "", "LOURDES", 180.0, "lourdes")
	b._interactable(lobby, "TriggerLourdes", "PAR_LOURDES", Vector3(0, 1.5, 3.2), Vector3(7.0, 3, 4.0), "", true, true)


# ======================================================================
# Sala de directorio
# ======================================================================

## Altura de la escalera en `z`: la línea que une las narices de los escalones. Por ella camina el jugador (rampa invisible bajo los
## escalones) y suben y bajan Lourdes y Nash en las cinemáticas.
static func stair_y(z: float) -> float:
	return lerpf(FLOOR_Y, SALA_Y, clampf((STAIRS_FOOT_Z - z) / (STAIRS_FOOT_Z - STAIRS_TOP_Z), 0.0, 1.0))


## La escalera del lobby a la sala de directorio (segundo piso): escalones de piedra con canto de latón, pasamanos, un descanso que
## desemboca en la puerta de la sala, paredes y techo propios (es interior: ahí no llueve) y luces cálidas.
static func _stairs(b: Node, lobby: Node3D) -> void:
	var stairs := Node3D.new()
	stairs.name = "Stairs"
	lobby.add_child(stairs)
	var run := STAIRS_FOOT_Z - STAIRS_TOP_Z
	var rise := SALA_Y - FLOOR_Y
	var dz := run / STAIRS_STEPS
	var dy := rise / STAIRS_STEPS
	var tread := _textured("TEX_STONE", 0.9, 0.3, Color(0.22, 0.2, 0.19), 0.0, Color(0.42, 0.39, 0.37))  # piedra oscura pulida
	var brass := _pbr(Color(0.85, 0.68, 0.3), 0.28, 0.85)
	var plaster := _textured("TEX_WALL", 0.25, 0.8, Color(0.8, 0.72, 0.6))  # el mismo revoque del lobby (antes color liso)
	var wood := _textured("TEX_WOOD", 0.8, 0.32, Color(0.3, 0.17, 0.09))
	for i in STAIRS_STEPS:
		var top_y := FLOOR_Y + dy * (i + 0.5)  # la cara superior pasa por el centro de la línea de la rampa: los pies quedan a ±8 cm
		var zc := STAIRS_FOOT_Z - dz * (i + 0.5)
		_piece(b, stairs, "Step%d" % i, Vector3(STAIRS_WIDTH, top_y, dz), Vector3(STAIRS_X, top_y * 0.5, zc), tread)
		_piece(b, stairs, "Nosing%d" % i, Vector3(STAIRS_WIDTH, 0.03, 0.06), Vector3(STAIRS_X, top_y + 0.012, zc + dz * 0.5 - 0.03), brass)
	# la rampa de colisión: un tablón inclinado por el que camina el jugador sin tropezar con cada escalón
	var angle := atan2(rise, run)
	var length := sqrt(run * run + rise * rise)
	var ramp := StaticBody3D.new()
	ramp.name = "Ramp"
	var mid := Vector3(STAIRS_X, (FLOOR_Y + SALA_Y) * 0.5, (STAIRS_FOOT_Z + STAIRS_TOP_Z) * 0.5)
	var normal := Vector3(0.0, cos(angle), sin(angle))  # sube hacia el norte (-Z): la normal mira arriba y al sur
	ramp.position = mid - normal * 0.1
	ramp.rotation.x = angle
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(STAIRS_WIDTH, 0.2, length + 0.4)
	cs.shape = shape
	ramp.add_child(cs)
	stairs.add_child(ramp)
	# descanso frente a la puerta de la sala (entra bajo el muro: el piso de la sala empieza en z = -26)
	_piece(b, stairs, "Landing", Vector3(STAIRS_WIDTH, 0.4, 1.3), Vector3(STAIRS_X, SALA_Y - 0.2, STAIRS_TOP_Z - 0.6), tread, true)
	# paredes, techo y pasamanos
	var half := STAIRS_WIDTH * 0.5 + 0.1
	for side in [-1.0, 1.0]:
		_piece(b, stairs, "Wall%d" % int(side), Vector3(0.2, 8.4, 10.7), Vector3(STAIRS_X + side * half, 4.2, -20.9), plaster, true)
		var rail := _piece(b, stairs, "Handrail%d" % int(side), Vector3(0.06, 0.06, length), mid + Vector3(side * (half - 0.16), 0.95, 0.0), brass)
		rail.rotation.x = angle
		for k in 5:  # soportes del pasamanos
			var post_z: float = STAIRS_FOOT_Z - run * (k + 0.5) / 5.0
			_piece(b, stairs, "RailPost%d_%d" % [int(side), k], Vector3(0.04, 0.95, 0.04), Vector3(STAIRS_X + side * (half - 0.16), stair_y(post_z) + 0.47, post_z), brass)
		# zócalo de nogal que baja con la escalera (como en el lobby y la sala)
		var skirting := _piece(b, stairs, "Skirting%d" % int(side), Vector3(0.04, 0.22, length), mid + Vector3(side * (half - 0.12), 0.08, 0.0), wood)
		skirting.rotation.x = angle
	_piece(b, stairs, "Roof", Vector3(STAIRS_WIDTH + 0.6, 0.3, 10.6), Vector3(STAIRS_X, 8.55, -21.05), _textured("TEX_CEILING", 0.5, 0.9, Color(0.88, 0.84, 0.78)))
	# Sobre la salida al lobby (entre el techo del lobby, a 6.3 m, y el de la escalera) había un hueco abierto al cielo: ahora es un
	# ventanal de vidrio con marco de nogal y parteluces de latón, con la noche detrás.
	var transom_z := STAIRS_FOOT_Z - 0.38
	var transom_w := STAIRS_WIDTH + 0.4
	var glass := _pbr(Color(0.42, 0.55, 0.62, 0.32), 0.05, 0.4)
	glass.specular = 0.9
	glass.rim_enabled = true
	glass.rim = 0.35
	_piece(b, stairs, "TransomGlass", Vector3(transom_w, 2.25, 0.03), Vector3(STAIRS_X, 7.42, transom_z), glass)
	_piece(b, stairs, "TransomSill", Vector3(transom_w, 0.16, 0.24), Vector3(STAIRS_X, 6.3, transom_z), wood, true)
	_piece(b, stairs, "TransomHead", Vector3(transom_w, 0.16, 0.24), Vector3(STAIRS_X, 8.47, transom_z), wood)
	for k in 4:  # parteluces verticales y un travesaño
		var x := STAIRS_X - transom_w * 0.5 + transom_w * float(k) / 3.0
		_piece(b, stairs, "TransomMullion%d" % k, Vector3(0.07, 2.25, 0.1), Vector3(clampf(x, STAIRS_X - transom_w * 0.5 + 0.035, STAIRS_X + transom_w * 0.5 - 0.035), 7.42, transom_z), brass)
	_piece(b, stairs, "TransomRail", Vector3(transom_w, 0.05, 0.08), Vector3(STAIRS_X, 7.1, transom_z), brass)
	_piece(b, stairs, "RoofStrip", Vector3(0.3, 0.05, 9.4), Vector3(STAIRS_X, 8.37, -21.0), _pbr(Color(1.0, 0.86, 0.6), 0.5, 0.0, 1.5))
	for lamp_z in [-18.0, -21.2, -24.2]:  # lámparas de pared y luz cálida a lo largo de la subida
		for side in [-1.0, 1.0]:
			_piece(b, stairs, "Sconce%d_%d" % [int(side), int(-lamp_z)], Vector3(0.12, 0.35, 0.2), Vector3(STAIRS_X + side * (half - 0.1), stair_y(lamp_z) + 2.3, lamp_z), _pbr(Color(1.0, 0.86, 0.55), 0.4, 0.0, 2.2))
		_light(stairs, "StairLight%d" % int(-lamp_z), Vector3(STAIRS_X, stair_y(lamp_z) + 3.0, lamp_z), 1.5, 7.0)
	# Rótulo colgado delante de las paredes de la escalera (que sobresalen del muro): sobre un tablero para que no lo corten
	_piece(b, stairs, "StairsSignBoard", Vector3(5.4, 0.8, 0.1), Vector3(STAIRS_X, 3.9, -15.3), _pbr(Color(0.07, 0.07, 0.09), 0.5))
	_piece(b, stairs, "StairsSignTrim", Vector3(5.5, 0.06, 0.12), Vector3(STAIRS_X, 4.33, -15.3), brass)
	_piece(b, stairs, "StairsSignTrim2", Vector3(5.5, 0.06, 0.12), Vector3(STAIRS_X, 3.47, -15.3), brass)
	b._label3d(stairs, "StairsSign", "SALA DE DIRECTORIO · PISO 2", Vector3(STAIRS_X, 3.9, -15.22), 32, Color(0.95, 0.8, 0.4))
	_light(stairs, "StairFoot", Vector3(STAIRS_X, 3.2, -13.4), 1.4, 7.0)
	# "Subir a la reunión" (E) en cualquier punto de la escalera, del pie al descanso (solo funciona después de hablar con Lourdes)
	b._interactable(lobby, "StairsTrigger", "", Vector3(STAIRS_X, 3.0, -18.8), Vector3(STAIRS_WIDTH, 6.0, 13.2), "Subir a la reunión", false, false)


static func _chair(b: Node, parent: Node, node_name: String, pos: Vector3, yaw_degrees: float) -> void:
	var chair := Node3D.new()
	chair.name = node_name
	chair.position = pos
	chair.rotation_degrees.y = yaw_degrees  # 0: el asiento mira a -Z
	parent.add_child(chair)
	var leather := _textured("TEX_LEATHER", 1.4, 0.4, Color(0.07, 0.07, 0.09), 0.0, Color(0.5, 0.46, 0.46))  # cuero oscuro
	_blocker(chair, "Block", Vector3(0.58, 1.1, 0.62), Vector3(0, 0.55, 0.03))
	_piece(b, chair, "Seat", Vector3(0.55, 0.1, 0.55), Vector3(0, 0.46, 0), leather)
	_piece(b, chair, "Back", Vector3(0.55, 0.62, 0.08), Vector3(0, 0.82, 0.26), leather)
	_piece(b, chair, "Post", Vector3(0.07, 0.4, 0.07), Vector3(0, 0.22, 0), _pbr(Color(0.6, 0.62, 0.66), 0.3, 0.9))
	_piece(b, chair, "Base", Vector3(0.5, 0.04, 0.5), Vector3(0, 0.02, 0), _pbr(Color(0.6, 0.62, 0.66), 0.3, 0.9))


## La taza de café de Valdivia: platito, taza de loza blanca un poco más ancha arriba, asa, el café adentro y un filo dorado.
static func _coffee_cup(parent: Node, base: Vector3) -> void:
	var cup := Node3D.new()
	cup.name = "CoffeeCup"
	cup.position = base
	cup.rotation.y = 0.6
	parent.add_child(cup)
	var porcelain := _pbr(Color(0.96, 0.95, 0.92), 0.12)
	porcelain.specular = 0.7
	porcelain.clearcoat_enabled = true
	porcelain.clearcoat = 0.6
	var parts := [  # [nombre, radio arriba, radio abajo, alto, y del centro, material]
		["Saucer", 0.075, 0.06, 0.012, 0.006, porcelain],
		["Body", 0.041, 0.031, 0.08, 0.052, porcelain],
		["Rim", 0.0415, 0.0415, 0.004, 0.091, _pbr(Color(0.85, 0.68, 0.3), 0.3, 0.8)],
		["Coffee", 0.038, 0.038, 0.004, 0.083, _pbr(Color(0.14, 0.07, 0.03), 0.08)],
	]
	for part: Array in parts:
		var mesh := CylinderMesh.new()
		mesh.top_radius = part[1]
		mesh.bottom_radius = part[2]
		mesh.height = part[3]
		mesh.radial_segments = 32
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		mi.mesh = mesh
		mi.material_override = part[5]
		mi.position = Vector3(0.0, part[4], 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cup.add_child(mi)
	var handle_mesh := TorusMesh.new()
	handle_mesh.inner_radius = 0.016
	handle_mesh.outer_radius = 0.024
	handle_mesh.rings = 24
	handle_mesh.ring_segments = 10
	var handle := MeshInstance3D.new()
	handle.name = "Handle"
	handle.mesh = handle_mesh
	handle.material_override = porcelain
	handle.position = Vector3(0.042, 0.055, 0.0)
	handle.rotation.x = PI / 2.0  # el aro queda de pie, al costado de la taza
	cup.add_child(handle)


static func _sala(b: Node, root: Node3D) -> void:
	var sala := Node3D.new()
	sala.name = "Sala"
	root.add_child(sala)
	b._box(sala, "Base", Vector3(18.8, SALA_Y - 0.4, 12.8), Vector3(0, (SALA_Y - 0.4) / 2.0, -32.2), Color(0.16, 0.16, 0.19))
	# Piso de parquet de roble oscuro, paredes de revoque cálido con zócalo de madera y moldura (texturas de assets/lobby/)
	_piece(b, sala, "Floor", Vector3(18, 0.4, 12), Vector3(0, SALA_Y - 0.2, -32), _textured("TEX_PARQUET", 0.45, 0.5, Color(0.3, 0.22, 0.16), 0.0, Color(0.72, 0.66, 0.6)), true)
	var plaster := _textured("TEX_WALL", 0.25, 0.85, Color(0.66, 0.58, 0.48), 0.0, Color(0.98, 0.94, 0.88))
	var panel := _textured("TEX_WOOD", 0.8, 0.3, Color(0.3, 0.17, 0.09), 0.0, Color(1.0, 0.94, 0.88))
	var brass := _pbr(Color(0.85, 0.68, 0.3), 0.28, 0.85)
	_piece(b, sala, "WallL", Vector3(0.4, 5, 12), Vector3(-9, SALA_Y + 2.5, -32), plaster, true)
	_piece(b, sala, "WallR", Vector3(0.4, 5, 12), Vector3(9, SALA_Y + 2.5, -32), plaster, true)
	# muro de entrada (sur) con el vano de la puerta de la escalera (x de 4.3 a 5.7)
	_piece(b, sala, "WallEntryW", Vector3(13.3, 5, 0.4), Vector3(-2.35, SALA_Y + 2.5, -26), plaster, true)
	_piece(b, sala, "WallEntryE", Vector3(3.3, 5, 0.4), Vector3(7.35, SALA_Y + 2.5, -26), plaster, true)
	_piece(b, sala, "WallEntryTop", Vector3(1.4, 2.5, 0.4), Vector3(STAIRS_X, SALA_Y + 3.75, -26), plaster)
	for side in [-1.0, 1.0]:  # zócalo de madera y moldura de latón en las paredes laterales
		_piece(b, sala, "Panel%d" % int(side), Vector3(0.1, 1.15, 11.8), Vector3(side * 8.75, SALA_Y + 0.58, -32), panel)
		_piece(b, sala, "PanelTrim%d" % int(side), Vector3(0.14, 0.05, 11.8), Vector3(side * 8.73, SALA_Y + 1.17, -32), brass)
		_piece(b, sala, "Crown%d" % int(side), Vector3(0.16, 0.12, 11.8), Vector3(side * 8.72, SALA_Y + 4.88, -32), panel)
	_piece(b, sala, "PanelEntry", Vector3(12.8, 1.15, 0.1), Vector3(-2.4, SALA_Y + 0.58, -26.25), panel)
	_picture(b, sala, "PictureEast1", "ART_TAJO", Vector3(8.76, SALA_Y + 2.6, -33.5), "-X")
	_picture(b, sala, "PictureEast2", "ART_NOCHE", Vector3(8.76, SALA_Y + 2.6, -30.0), "-X")
	_picture(b, sala, "PictureWest1", "ART_PLANO", Vector3(-8.76, SALA_Y + 2.6, -33.5), "+X")
	_picture(b, sala, "PictureWest2", "ART_CAMION", Vector3(-8.76, SALA_Y + 2.6, -31.7), "+X")
	b._box(sala, "WindowGlass", Vector3(18, 5, 0.1), Vector3(0, SALA_Y + 2.5, -38), Color(0.4, 0.6, 0.8, 0.10), false)
	for i in 5:  # parteluces del ventanal
		b._box(sala, "Mullion%d" % i, Vector3(0.15, 5, 0.25), Vector3(-6.0 + i * 3.0, SALA_Y + 2.5, -38), Color(0.06, 0.06, 0.08), false)
	b._box(sala, "Sill", Vector3(18.4, 0.15, 0.5), Vector3(0, SALA_Y + 0.07, -38.1), Color(0.06, 0.06, 0.08), false)
	b._wall(sala, "WindowCollision", Vector3(18, 5, 0.4), Vector3(0, SALA_Y + 2.5, -38.3))
	_piece(b, sala, "Ceiling", Vector3(18, 0.3, 12), Vector3(0, SALA_Y + 5.15, -32), _textured("TEX_CEILING", 0.5, 0.9, Color(0.6, 0.58, 0.55), 0.0, Color(0.8, 0.78, 0.74)))
	for lx in [-4.5, 0.0, 4.5]:  # tiras de luz empotradas a lo largo de la sala
		_piece(b, sala, "CeilingStrip%d" % int(lx), Vector3(0.35, 0.05, 10.0), Vector3(lx, SALA_Y + 4.98, -32), _pbr(Color(1.0, 0.9, 0.7), 0.5, 0.0, 1.8))

	# Mesa larga al centro (a lo largo de Z), con sus sillas
	var wood := _textured("TEX_WOOD", 0.7, 0.22, Color(0.33, 0.19, 0.09), 0.0, Color(1.0, 0.9, 0.82))
	_piece(b, sala, "Table", Vector3(TABLE_SIZE.x, 0.1, TABLE_SIZE.z), TABLE_CENTER + Vector3(0, 0.78, 0), wood, true)
	for z in [-1.9, 1.9]:
		_piece(b, sala, "TableLeg%d" % int(z), Vector3(1.2, 0.75, 0.4), TABLE_CENTER + Vector3(0, 0.38, z), _pbr(Color(0.2, 0.11, 0.06), 0.4))
	# Papeles, un vaso de café de Valdivia y el casco de Lucía (aparece cuando ella entra)
	for i in 3:
		_piece(b, sala, "Papers%d" % i, Vector3(0.3, 0.012, 0.22), TABLE_CENTER + Vector3(-0.3 + i * 0.3, 0.835, 2.0 - i * 0.7), _pbr(Color(0.92, 0.92, 0.9), 0.8))
	_coffee_cup(sala, TABLE_CENTER + Vector3(0.25, 0.835, -2.6))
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
	for side in [-1.0, 1.0]:  # jambas de la puerta
		b._box(sala, "DoorJamb%d" % int(side), Vector3(0.14, 2.56, 0.5), Vector3(STAIRS_X + side * 0.72, SALA_Y + 1.28, -26.0), Color(0.12, 0.08, 0.05), false)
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
	_light(sala, "SalaLightWest", Vector3(-6.0, SALA_Y + 3.2, -32), 1.2, 8.0, Color(1.0, 0.82, 0.6))  # relleno cálido a los lados de la mesa
	_light(sala, "SalaLightEast", Vector3(6.0, SALA_Y + 3.2, -32), 1.2, 8.0, Color(1.0, 0.82, 0.6))
	_light(sala, "SalaWallWest", Vector3(-7.4, SALA_Y + 1.6, -32), 0.9, 6.5, Color(1.0, 0.9, 0.74))  # relleno bajo: las paredes y el zócalo no se pierden en la sombra
	_light(sala, "SalaWallEast", Vector3(7.4, SALA_Y + 1.6, -32), 0.9, 6.5, Color(1.0, 0.9, 0.74))
	_light(sala, "SalaLightWindow", Vector3(0, SALA_Y + 2.4, -37.0), 0.7, 7.0, Color(0.6, 0.72, 0.95))  # luz fría de la noche junto al ventanal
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
	crowd.visible = false  # sin mineros a la vista (ni afuera ni por el ventanal): la lógica sigue, solo no se dibujan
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

	# (sin banderola roja afuera: bajo el ventanal solo se ven los mineros con sus linternas)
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
