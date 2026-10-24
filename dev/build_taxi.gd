extends RefCounted
## Constructor de la escena Taxi (lo llama dev/build_scenes.gd; `b` es ese constructor con los helpers).
##
## El jugador maneja a Wilmer de la salida a la garita de Cráter, sin cinemáticas en medio: una ruta de ~380 m con
## curvas cerradas y abiertas, subidas y bajadas (scripts/route_builder.gd), tráfico en bucle (buses y autos chicos como el
## de Wilmer), el Castillo de Lourdes (una torre blanca iluminada) sobre el cerro y, al final, la entrada de Cráter S.A.A. a la
## DERECHA de la calle, donde el taxi frena solo y se queda con la torre de fondo (plano fijo ArrivalCam; el castillo se reubica
## adelante mientras el jugador no lo ve: ver taxi_level.gd). Tres tramos, según las fotos de reference/ruta/: urbano (edificios
## de ladrillo y comercios), el tajo abierto a la derecha (pit_site.gd) y la avenida El Minero (route_landmarks.gd); la garita
## es dev/build_taxi_garita.gd. La calzada, las laderas, las casas, el tajo y los postes se generan al arrancar
## (route_scenery.gd, pit_site.gd, route_landmarks.gd); aquí solo se arma lo que tiene que estar guardado en la escena.

const SCRIPT_DIR := "res://scripts/"
const RouteBuilder := preload("res://scripts/route_builder.gd")
const Garita := preload("res://dev/build_taxi_garita.gd")
## Carriles del tráfico: a +-LANE m del centro (queda un pasillo central para el auto del jugador).
const LANE := 2.6
const TRAFFIC_SPEED := 12.0
## Cuánto antes del final de la ruta (m) se detiene el taxi, y desde cuánto antes empieza a frenar solo.
const STOP_MARGIN := 7.0
const BRAKE_DISTANCE := 55.0
## Plano de llegada (ArrivalCam), respecto al taxi detenido: metros atrás, a la izquierda y arriba; hacia dónde apunta y el campo de visión.
const ARRIVAL_CAM_BACK := 14.0
const ARRIVAL_CAM_LEFT := 5.2
const ARRIVAL_CAM_HEIGHT := 2.3
const ARRIVAL_CAM_AIM_RIGHT := 4.0
const ARRIVAL_CAM_AIM_UP := 5.0
const ARRIVAL_CAM_FOV := 58.0
## Donde reaparece el Castillo de Lourdes para la llegada, respecto al taxi detenido: adelante, a la izquierda y cuánto más
## alto que la calle queda su meseta.
const CASTLE_ARRIVAL_AHEAD := 112.0
const CASTLE_ARRIVAL_LEFT := 12.0
const CASTLE_ARRIVAL_RISE := 14.0


## Peatones en las veredas del tramo urbano (la calle sale recta del origen hacia -Z; las veredas están a x = +-5.75 y a 0.18 m):
## el joven y la señorita (ropa de distintos colores) caminan por rutas fijas y a veces se detienen a mirar el celular o alrededor.
## Sin colisión y fuera de la calzada y de los carriles del tráfico: no estorban la conducción.
## La calle detrás de la salida (no se puede volver ni mirar hacia allá, pero la cámara de persecución la ve al arrancar): dos
## hileras de edificios con las fachadas pintadas del terminal (street_shops_N) a cada lado.
static func _street_behind(b: Node, root: Node3D) -> void:
	var rows := Node3D.new()
	rows.name = "StreetBehind"
	root.add_child(rows)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 77
	var n := 0
	for side in [-1.0, 1.0]:  # -1 = izquierda del taxi (x < 0), 1 = derecha
		var z := 2.0
		while z < 100.0:
			var w := 9.0
			var h: float = [9.5, 11.0, 12.5, 14.0][rnd.randi() % 4]
			var depth := 9.0
			var cx: float = side * (4.45 + 2.6 + depth / 2.0)
			b._box(rows, "BehindBuilding%d" % n, Vector3(depth, h, w), Vector3(cx, h / 2.0, z + w / 2.0), Color(0.3, 0.2, 0.17), false, 0.0, 0.9)
			var tex := load("res://assets/terminal/street_shops_%d.png" % (n % 3 + 1)) as Texture2D
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = tex
			mat.roughness = 0.85
			mat.emission_enabled = true
			mat.emission_texture = tex
			mat.emission_energy_multiplier = 0.5
			mat.uv1_scale = Vector3(w / 16.0, h / 12.0, 1.0)
			mat.uv1_offset = Vector3(float(rnd.randi() % 4) * 0.25, 1.0 - h / 12.0, 0.0)
			var quad := QuadMesh.new()
			quad.size = Vector2(w, h)
			var mi := MeshInstance3D.new()
			mi.name = "BehindFacade%d" % n
			mi.mesh = quad
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# la fachada mira a la calle: a la izquierda (side < 0) su normal es +X; a la derecha, -X
			mi.transform = Transform3D(Basis.from_euler(Vector3(0.0, -side * PI / 2.0, 0.0)),
				Vector3(cx - side * (depth / 2.0 + 0.03), h / 2.0, z + w / 2.0))
			rows.add_child(mi)
			z += w
			n += 1


static func _pedestrians(b: Node, root: Node3D) -> void:
	var people := Node3D.new()
	people.name = "Pedestrians"
	root.add_child(people)
	var y := 0.18
	var phone := [&"phone", &"idle"]
	var look := [&"idle"]  # sin "look" (Nervously Look Around): cruzaba los brazos de forma rara
	b._walker(people, "SenoritaD", "npc_senorita", [Vector3(5.8, y, -6), Vector3(5.8, y, -62)], 1, 0.1, look)
	b._walker(people, "JovenI", "npc_joven", [Vector3(-5.7, y, -14), Vector3(-5.7, y, -66)], 2, 0.5, phone)
	b._walker(people, "JovenD", "npc_joven", [Vector3(5.7, y, -34), Vector3(5.7, y, -68)], 0, 0.3, phone)
	b._walker(people, "SenoritaI", "npc_senorita", [Vector3(-5.8, y, -4), Vector3(-5.8, y, -38)], 0, 0.7, look)


static func build(b: Node) -> void:
	var root := Node3D.new()
	root.name = "Taxi"
	root.set_script(load(SCRIPT_DIR + "taxi_level.gd"))
	root.set("default_state", 2)  # TAXI
	b._world(root)
	# Menos niebla que en el resto del juego: el tajo y sus focos tienen que verse a lo lejos
	((root.get_node("WorldEnvironment") as WorldEnvironment).environment as Environment).fog_density = 0.013

	var route: Dictionary = RouteBuilder.build()
	var points: Array[Vector3] = []
	points.assign(route["points"])
	var yaws: Array = route["yaws"]
	var curve := RouteBuilder.make_curve(points)
	var length := curve.get_baked_length()
	var arcs: Array = route["arcs"]
	var end_pos := points[points.size() - 1]
	var end_yaw: float = yaws[yaws.size() - 1]
	var end_fwd := RouteBuilder.forward_of(end_yaw)
	print("  taxi: ruta %.0f m (%.0f m en planta), %d curvas" % [length, route["length"], arcs.size()])

	# El Castillo de Lourdes: sobre un cerro delante de la salida (ver RouteBuilder.CASTLE_*)
	var castle_xz := Vector3(RouteBuilder.CASTLE_XZ.x, 0.0, RouteBuilder.CASTLE_XZ.y)
	var castle_base_y := RouteBuilder.CASTLE_BASE_Y
	var mesa_radius := 24.0
	var min_h := 0.0
	for p in points:
		min_h = minf(min_h, p.y)
	var pit_center: Vector3 = (arcs[RouteBuilder.PIT_ARC_INDEX] as Dictionary)["center"]

	# Suelo de fondo (lejos, bajo la niebla) para que no se vea el vacío entre las laderas: bajo el fondo del tajo
	b._box(root, "Ground", Vector3(1600, 1, 1600), Vector3(90, min_h - RouteBuilder.PIT_DEPTH - 12.0, -140), Color(0.03, 0.035, 0.04), false)
	# Terreno de la avenida El Minero y la explanada de la garita (a una altura cercana a la calle, no en el fondo del valle)
	b._box(root, "AvenueGround", Vector3(460, 1, 240), Vector3(130, min_h - 3.5, -300), Color(0.17, 0.12, 0.09), false, 0.0, 0.6)

	# Calle detrás de la salida (por ahí pasa el tráfico antes de dar la vuelta)
	var behind: Node3D = b._box(root, "RoadBehind", Vector3(8.4, 0.3, 110), Vector3(0, -0.15, 55), Color(0.15, 0.16, 0.19), false, 0.0, 0.4)
	var concrete := StandardMaterial3D.new()  # el mismo concreto agrietado de la calzada
	concrete.albedo_texture = load("res://assets/terminal/concrete_wet.png") as Texture2D
	concrete.albedo_color = Color(0.85, 0.87, 0.92)
	concrete.uv1_triplanar = true
	concrete.uv1_world_triplanar = true
	concrete.uv1_scale = Vector3(1.0 / 14.0, 1.0 / 14.0, 1.0 / 14.0)
	concrete.roughness = 0.45
	(behind.get_child(0) as MeshInstance3D).material_override = concrete
	b._box(root, "RailBehindL", Vector3(0.26, 0.6, 110), Vector3(-4.2, 0.3, 55), Color(0.8, 0.8, 0.77), false, 0.1)
	b._box(root, "RailBehindR", Vector3(0.26, 0.6, 110), Vector3(4.2, 0.3, 55), Color(0.5, 0.51, 0.54), false, 0.1)
	_street_behind(b, root)

	# Spline de la ruta
	var path := Path3D.new()
	path.name = "TaxiPath"
	path.curve = curve
	root.add_child(path)

	# Calzada, laderas y casas: route_scenery.gd las genera al arrancar
	var scenery := Node3D.new()
	scenery.name = "RouteScenery"
	scenery.set_script(load(SCRIPT_DIR + "route_scenery.gd"))
	root.add_child(scenery)
	scenery.set("path", path)
	scenery.set("keep_out_center", castle_xz)
	scenery.set("keep_out_radius", mesa_radius + 8.0)
	scenery.set("pit_center", pit_center)
	scenery.set("pit_clear_radius", 66.0)

	# El tajo abierto (a la derecha de la primera curva abierta) y los elementos de la avenida: se generan al arrancar
	var pit := Node3D.new()
	pit.name = "PitSite"
	pit.set_script(load(SCRIPT_DIR + "pit_site.gd"))
	root.add_child(pit)
	pit.set("path", path)
	var landmarks := Node3D.new()
	landmarks.name = "RouteLandmarks"
	landmarks.set_script(load(SCRIPT_DIR + "route_landmarks.gd"))
	root.add_child(landmarks)
	landmarks.set("path", path)

	# Rieles y rayas centrales: los MultiMesh se rellenan al arrancar (route_dressing.gd)
	var dressing := Node3D.new()
	dressing.name = "RouteDressing"
	dressing.set_script(load(SCRIPT_DIR + "route_dressing.gd"))
	root.add_child(dressing)
	dressing.set("path", path)
	var route_box := AABB(Vector3(-40, -30, -420), Vector3(300, 100, 520))
	var sidewalk_mat := StandardMaterial3D.new()  # el mismo concreto agrietado de la calzada, algo más claro, con una pizca de variación por tramo
	sidewalk_mat.albedo_texture = load("res://assets/terminal/concrete_wet.png") as Texture2D
	sidewalk_mat.uv1_triplanar = true
	sidewalk_mat.uv1_world_triplanar = true
	sidewalk_mat.uv1_scale = Vector3(1.0 / 6.0, 1.0 / 6.0, 1.0 / 6.0)
	sidewalk_mat.vertex_color_use_as_albedo = true
	sidewalk_mat.roughness = 0.6
	var parts := [
		["Rails", Vector3(1.7, 0.2, 3.25), sidewalk_mat, true],  # veredas de concreto (sin rieles blancos, sin rayas centrales)
		["FencePosts", Vector3(0.1, 1.7, 0.1), b._mat(Color(0.2, 0.15, 0.1), 0.05), false],
		["HillPosts", Vector3(0.12, 1.2, 0.12), b._mat(Color(0.22, 0.16, 0.1), 0.05), false],
	]
	for part: Array in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = bool(part[3])
		var part_mesh := BoxMesh.new()
		part_mesh.size = part[1]
		mm.mesh = part_mesh
		mm.custom_aabb = route_box
		var mmi := MultiMeshInstance3D.new()
		mmi.name = part[0]
		mmi.multimesh = mm
		mmi.material_override = part[2]
		if bool(part[3]):
			(part[2] as StandardMaterial3D).vertex_color_use_as_albedo = true
		dressing.add_child(mmi)

	# Muros de cerco del lado del cerro (revoque gris desgastado con humedad, grietas y pintura azul): dos texturas que se alternan
	for variant in 2:
		var wall_mm := MultiMesh.new()
		wall_mm.transform_format = MultiMesh.TRANSFORM_3D
		var wall_quad := QuadMesh.new()
		wall_quad.size = Vector2(4.0, 1.6)
		wall_mm.mesh = wall_quad
		wall_mm.custom_aabb = route_box
		var wall_mat := StandardMaterial3D.new()
		wall_mat.albedo_texture = load("res://assets/route/wall_stucco_%d.png" % variant) as Texture2D
		wall_mat.roughness = 0.9
		wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var wall_mmi := MultiMeshInstance3D.new()
		wall_mmi.name = "HillWall%s" % ("A" if variant == 0 else "B")
		wall_mmi.multimesh = wall_mm
		wall_mmi.material_override = wall_mat
		wall_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dressing.add_child(wall_mmi)

	# Paños del cerco de alambre (malla con transparencia): los coloca route_dressing.gd junto con los postes
	var fence_mm := MultiMesh.new()
	fence_mm.transform_format = MultiMesh.TRANSFORM_3D
	var fence_quad := QuadMesh.new()
	fence_quad.size = Vector2(4.0, 1.7)
	fence_mm.mesh = fence_quad
	fence_mm.custom_aabb = route_box
	var fence_mat := StandardMaterial3D.new()
	fence_mat.albedo_texture = load("res://assets/route/chainlink.png") as Texture2D
	fence_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fence_mat.alpha_scissor_threshold = 0.4
	fence_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fence_mat.roughness = 0.5
	fence_mat.metallic = 0.3
	var fence_mmi := MultiMeshInstance3D.new()
	fence_mmi.name = "FenceMesh"
	fence_mmi.multimesh = fence_mm
	fence_mmi.material_override = fence_mat
	fence_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dressing.add_child(fence_mmi)

	_pedestrians(b, root)
	_build_castle(b, root, castle_xz, castle_base_y, mesa_radius, points[0])
	Garita.build(b, root, end_pos, end_fwd, STOP_MARGIN)
	var stop_pos := end_pos - end_fwd * STOP_MARGIN
	var end_right := RouteBuilder.right_of(end_yaw)
	# Plano de llegada: detrás y a la izquierda del taxi detenido, mirando hacia adelante: Cráter a la derecha del cuadro y,
	# al fondo sobre su cerro, el Castillo de Lourdes (que se reubica allí mientras se maneja; ver taxi_level.gd)
	var arrival_cam := Camera3D.new()
	arrival_cam.name = "ArrivalCam"
	arrival_cam.position = stop_pos - end_fwd * ARRIVAL_CAM_BACK - end_right * ARRIVAL_CAM_LEFT + Vector3(0, ARRIVAL_CAM_HEIGHT, 0)
	var arrival_target := stop_pos + end_fwd * 40.0 + end_right * ARRIVAL_CAM_AIM_RIGHT + Vector3(0, ARRIVAL_CAM_AIM_UP, 0)
	arrival_cam.basis = Basis.looking_at((arrival_target - arrival_cam.position).normalized(), Vector3.UP)
	arrival_cam.fov = ARRIVAL_CAM_FOV
	root.add_child(arrival_cam)
	root.set("castle_arrival_position", stop_pos + end_fwd * CASTLE_ARRIVAL_AHEAD - end_right * CASTLE_ARRIVAL_LEFT
		+ Vector3(0, CASTLE_ARRIVAL_RISE, 0))

	# Auto arcade que maneja el jugador (Wilmer)
	var car := Node3D.new()
	car.name = "DriveTaxi"
	car.set_script(load(SCRIPT_DIR + "arcade_car.gd"))
	car.visible = false
	root.add_child(car)
	b._taxi_visual(car, "Visual", true, true)
	var hitbox := Area3D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = 0
	hitbox.collision_mask = 16  # detecta las zonas de choque del tráfico
	var hit_shape := CollisionShape3D.new()
	var hit_box := BoxShape3D.new()
	hit_box.size = Vector3(1.95, 1.6, 4.8)
	hit_shape.shape = hit_box
	hit_shape.position.y = 0.9
	hitbox.add_child(hit_shape)
	car.add_child(hitbox)

	_build_traffic(b, root, points, yaws, length, end_pos, end_fwd, end_yaw)

	# Cámara de persecución (la mueve taxi_level.gd) y lluvia que la acompaña
	var cam := Camera3D.new()
	cam.name = "ChaseCamera"
	cam.position = Vector3(0, 3.0, 9.0)
	cam.current = true
	root.add_child(cam)
	b._rain(root, Vector3(0, 12, 0))
	_build_moon(root, yaws, length)

	# Farolas a lo largo de la calle (junto a los rieles, alternando de lado; sin sombra)
	var lamp_s := 24.0
	var lamp_i := 0
	while lamp_s < length - 45.0:  # el final lo alumbra la garita (y el plano de llegada queda despejado)
		var here: Vector3 = _point_at(points, lamp_s)
		var yaw_here: float = _yaw_at(yaws, lamp_s)
		var side := -RouteBuilder.PIT_SIDE  # siempre del lado del cerro, lejos del cordón: ningún poste en la calzada
		var urban := lamp_s < RouteBuilder.URBAN_END + 6.0
		var base: Vector3 = here + RouteBuilder.right_of(yaw_here) * side * (7.3 if not urban else 6.2)
		var post := CylinderMesh.new()
		post.top_radius = 0.08
		post.bottom_radius = 0.1
		post.height = 6.0
		var post_mi: MeshInstance3D = b._mesh_node(post, Color(0.12, 0.12, 0.13))
		post_mi.name = "LampPost%d" % lamp_i
		post_mi.position = base + Vector3(0, 3.0, 0)
		if not urban:  # en el tramo urbano la luz cuelga del edificio: sin poste
			root.add_child(post_mi)
		else:
			post_mi.free()
		var light := OmniLight3D.new()
		light.name = "Lamp%d" % lamp_i
		light.position = base + RouteBuilder.right_of(yaw_here) * (-side * 1.6) + Vector3(0, 6.2, 0)
		light.light_color = Color(1.0, 0.62, 0.25)
		light.light_energy = 2.5
		light.omni_range = 28.0
		light.shadow_enabled = false
		root.add_child(light)
		lamp_s += 46.0 if lamp_s > RouteBuilder.URBAN_END else 22.0  # más seguidas en el tramo urbano
		lamp_i += 1

	_build_hud(b, root)
	_build_qte(b, root)

	# Disparadores por distancia de la calle (m): el comentario del castillo y el QTE
	root.set("castle_trigger_s", RouteBuilder.CASTLE_TRIGGER_S)
	root.set("qte_trigger_s", length * 0.62)
	root.set("stop_margin", STOP_MARGIN)
	root.set("brake_distance", BRAKE_DISTANCE)
	b._save(root, "res://scenes/Taxi.tscn")


## Punto de la ruta a la distancia `s` (en planta; la ruta tiene puntos cada RouteBuilder.STEP m).
static func _point_at(points: Array[Vector3], s: float) -> Vector3:
	var f := clampf(s / RouteBuilder.STEP, 0.0, points.size() - 1.001)
	var i := int(f)
	return points[i].lerp(points[i + 1], f - i)


static func _yaw_at(yaws: Array, s: float) -> float:
	var f := clampf(s / RouteBuilder.STEP, 0.0, yaws.size() - 1.001)
	var i := int(f)
	return lerp_angle(float(yaws[i]), float(yaws[i + 1]), f - i)


## El Castillo de Lourdes: una torre blanca alta con cuerpo bajo y torreones, sobre una meseta (cono truncado). Está iluminado por
## focos (el material blanco emite un poco y no se apaga con la niebla): de lejos es el faro blanco de las fotos y las ventanas
## encendidas miran hacia donde se acerca el taxi.
static func _build_castle(b: Node, root: Node3D, center_xz: Vector3, base_y: float, mesa_radius: float, _start: Vector3,
		with_mesa := true, face_xz := Vector2(-25.0, -70.0)) -> Node3D:
	if with_mesa:  # (Paragsha pone el castillo sobre su propio cerro: sin meseta)
		var mesa := CylinderMesh.new()
		mesa.top_radius = mesa_radius
		mesa.bottom_radius = mesa_radius + 30.0
		mesa.height = 70.0
		var mesa_mi := MeshInstance3D.new()
		mesa_mi.mesh = mesa
		mesa_mi.material_override = _silhouette_material(Color(0.07, 0.075, 0.07))
		mesa_mi.name = "CastleMesa"
		mesa_mi.position = Vector3(center_xz.x, base_y - 35.0, center_xz.z)
		root.add_child(mesa_mi)
	var castle := Node3D.new()
	castle.name = "CastilloDeLourdes"
	var toward := Vector3(face_xz.x - center_xz.x, 0.0, face_xz.y - center_xz.z).normalized()  # hacia la salida (o hacia donde mira)
	castle.transform = Transform3D(Basis.looking_at(-toward, Vector3.UP), Vector3(center_xz.x, base_y, center_xz.z))
	root.add_child(castle)
	# El Castillo de Lourdes tal como es en la foto (reference/): una torre alta de concreto gris-beige, con una caja blanca
	# más ancha en la cima (franja oscura debajo, ventanitas y el letrero amarillo), una antena, un galpón de calamina a la
	# izquierda y un edificio blanco a la derecha. Todo emite un poco y no se apaga con la niebla.
	# Como en la foto real: fuste de concreto BLANCO (con una cornisa), caja de arriba celeste-turquesa con el letrero rojo "LOURDES",
	# ventanitas oscuras, un galpón largo de techo gris detrás y el edificio de techo rojo con franja azul delante.
	var concrete := _white_material(Color(0.86, 0.87, 0.86))
	var white := _white_material(Color(0.36, 0.62, 0.7))
	var dark := _white_material(Color(0.10, 0.10, 0.11))
	var shed_mat := _tex_material("castle_shed", Color(1, 1, 1))
	var roof_mat := _tex_material("castle_roof", Color(1, 1, 1))
	var door_mat := _white_material(Color(0.20, 0.50, 0.50))
	var shaft := BoxMesh.new()
	shaft.size = Vector3(7.0, 34.0, 7.0)
	_castle_piece(castle, "Shaft", shaft, Vector3(0, 17.0, 0), concrete)
	var cabin := BoxMesh.new()
	cabin.size = Vector3(10.0, 9.0, 8.4)
	_castle_piece(castle, "Cabin", cabin, Vector3(0, 39.0, 0), white)
	var band := BoxMesh.new()
	band.size = Vector3(10.4, 1.0, 8.8)
	_castle_piece(castle, "CabinBand", band, Vector3(0, 34.5, 0), _white_material(Color(0.8, 0.8, 0.8)))  # cornisa blanca bajo la caja
	var base_wide := BoxMesh.new()
	base_wide.size = Vector3(9.0, 12.0, 9.0)  # el fuste se ensancha abajo
	_castle_piece(castle, "ShaftBase", base_wide, Vector3(0, 6.0, 0), concrete)
	var vent_mesh := BoxMesh.new()
	vent_mesh.size = Vector3(0.7, 1.1, 0.12)
	for vy in [26.0, 30.0]:
		_castle_piece(castle, "Vent%d" % int(vy), vent_mesh, Vector3(1.6, vy, 3.55), dark)
	var mast := CylinderMesh.new()
	mast.top_radius = 0.08
	mast.bottom_radius = 0.12
	mast.height = 9.0
	_castle_piece(castle, "Antenna", mast, Vector3(-3.0, 48.5, 0), dark)
	var shed := BoxMesh.new()
	shed.size = Vector3(17.0, 6.0, 9.0)
	_castle_piece(castle, "Shed", shed, Vector3(-14.0, 3.0, 3.0), _white_material(Color(0.8, 0.82, 0.8)))  # galpón blanco con techo gris (foto)
	var shed_roof := BoxMesh.new()
	shed_roof.size = Vector3(18.0, 0.5, 10.5)
	_castle_piece(castle, "ShedRoof", shed_roof, Vector3(-14.0, 6.6, 3.0), _white_material(Color(0.34, 0.36, 0.38))).rotation_degrees.z = 6.0
	var shed_door := BoxMesh.new()
	shed_door.size = Vector3(2.2, 3.6, 0.2)
	_castle_piece(castle, "ShedDoor", shed_door, Vector3(-9.0, 1.8, 7.6), door_mat)
	# (sin el edificio blanco a la derecha de la torre: estorbaba la vista al manejar)
	var glow := StandardMaterial3D.new()  # ventanas y letrero encendidos que atraviesan la niebla (la torre es un faro de referencia)
	glow.albedo_color = Color(1.0, 0.72, 0.32)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.68, 0.28)
	glow.emission_energy_multiplier = 2.2
	glow.disable_fog = true
	var windows: Array = [["Windows", Vector3(1.0, 1.0, 0.2), Vector3(-1.6, 40.0, 4.3)], ["WindowsB", Vector3(1.0, 1.0, 0.2), Vector3(1.6, 40.0, 4.3)],
		["WindowsShaft", Vector3(0.9, 2.0, 0.2), Vector3(0, 24.0, 3.6)]]
	for spec: Array in windows:
		var quad := BoxMesh.new()
		quad.size = spec[1]
		var mi := MeshInstance3D.new()
		mi.name = spec[0]
		mi.mesh = quad
		mi.material_override = glow
		mi.position = spec[2]
		castle.add_child(mi)
	var lourdes: Label3D = b._label3d(castle, "CastleLabel", "LOURDES", Vector3(0, 44.6, 4.5), 120, Color(0.95, 0.2, 0.3))
	lourdes.no_depth_test = false
	# focos que la alumbran: dos reflectores al pie (brillan) y luces cálidas sobre las fachadas
	var flood := StandardMaterial3D.new()
	flood.albedo_color = Color(1.0, 0.96, 0.85)
	flood.emission_enabled = true
	flood.emission = Color(1.0, 0.96, 0.85)
	flood.emission_energy_multiplier = 5.0
	flood.disable_fog = true
	for x in [-9.0, 6.0]:
		var lamp_mesh := BoxMesh.new()
		lamp_mesh.size = Vector3(2.0, 0.8, 0.5)
		var lamp_mi := MeshInstance3D.new()
		lamp_mi.name = "Flood"
		lamp_mi.mesh = lamp_mesh
		lamp_mi.material_override = flood
		lamp_mi.position = Vector3(x, 1.3, 11.0)
		castle.add_child(lamp_mi)
	for spec: Array in [["CastleGlow", Vector3(0, 14, 14), 4.0, 48.0], ["CastleGlowTop", Vector3(-4.5, 34, 7), 3.0, 40.0]]:
		var lamp := OmniLight3D.new()
		lamp.name = spec[0]
		lamp.position = spec[1]
		lamp.light_color = Color(1.0, 0.92, 0.78)
		lamp.light_energy = spec[2]
		lamp.omni_range = spec[3]
		lamp.shadow_enabled = false
		castle.add_child(lamp)
	return castle


static func _castle_piece(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Blanco iluminado: emite un poco y no se apaga con la niebla (la torre se ve blanca desde lejos, como en las fotos).
static func _tex_material(tex_name: String, tint: Color) -> StandardMaterial3D:
	var tex := load("res://assets/route/%s.png" % tex_name) as Texture2D
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = 0.85
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission_energy_multiplier = 0.6
	m.disable_fog = true
	return m


static func _white_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.5
	m.disable_fog = true
	return m


## Material oscuro de la meseta del castillo (se funde con la niebla; el castillo, en cambio, brilla y atraviesa la niebla).
static func _silhouette_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	return m


## Tráfico de buses y autos chicos (como el taxi de Wilmer) en un bucle cerrado que recorre la ruta por dos carriles: el de ida (a la derecha, mismo
## sentido que el jugador) y el de vuelta (a la izquierda, de frente), con retornos en U fuera de la vista.
static func _build_traffic(b: Node, root: Node3D, points: Array[Vector3], yaws: Array, length: float, end_pos: Vector3,
		end_fwd: Vector3, end_yaw: float) -> void:
	var pre := 70.0
	var post := 50.0
	var lane_a: Array[Vector3] = []
	var lane_b: Array[Vector3] = []
	var start_fwd := RouteBuilder.forward_of(float(yaws[0]))
	var start_right := RouteBuilder.right_of(float(yaws[0]))
	var end_right := RouteBuilder.right_of(end_yaw)
	# prolongación detrás de la salida (recta, plana)
	var k := pre
	while k > 0.0:
		lane_a.append(points[0] - start_fwd * k + start_right * LANE)
		lane_b.append(points[0] - start_fwd * k - start_right * LANE)
		k -= 4.0
	var a_start_index := lane_a.size()
	for i in range(0, points.size(), 2):
		var r := RouteBuilder.right_of(float(yaws[i]))
		lane_a.append(points[i] + r * LANE)
		lane_b.append(points[i] - r * LANE)
	lane_a.append(end_pos + end_right * LANE)
	lane_b.append(end_pos - end_right * LANE)
	var a_end_index := lane_a.size() - 1
	k = 4.0
	while k <= post:
		lane_a.append(end_pos + end_fwd * k + end_right * LANE)
		lane_b.append(end_pos + end_fwd * k - end_right * LANE)
		k += 4.0

	var loop: Array[Vector3] = []
	loop.append_array(lane_a)
	# retorno en U del final: de (derecha) a (izquierda) pasando por delante
	var c_end := end_pos + end_fwd * post
	for i in range(1, 8):
		var phi := PI * i / 8.0
		loop.append(c_end + end_right * LANE * cos(phi) + end_fwd * LANE * sin(phi))
	var lane_b_reversed: Array[Vector3] = lane_b.duplicate()
	lane_b_reversed.reverse()
	loop.append_array(lane_b_reversed)
	# retorno en U de la salida: de la izquierda a la derecha pasando por detrás
	var c_start := points[0] - start_fwd * pre
	for i in range(1, 8):
		var phi := PI - PI * i / 8.0
		loop.append(c_start + start_right * LANE * cos(phi) - start_fwd * LANE * sin(phi))

	# Curva cerrada y suave (Catmull-Rom con vecinos cíclicos); el último punto repite al primero para que el bucle cierre
	var curve := Curve3D.new()
	curve.bake_interval = 0.5
	var n := loop.size()
	var first_handle := Vector3.ZERO
	for i in n:
		var handle := (loop[(i + 1) % n] - loop[(i - 1 + n) % n]) / 6.0
		if i == 0:
			first_handle = handle
		curve.add_point(loop[i], -handle, handle)
	curve.add_point(loop[0], -first_handle, first_handle)

	var traffic := Path3D.new()
	traffic.name = "TrafficPath"
	traffic.curve = curve
	root.add_child(traffic)

	# Tramos del bucle donde los autos están sobre la calle de verdad (el resto se oculta)
	var o_a0 := curve.get_closest_offset(lane_a[a_start_index])
	var o_a1 := curve.get_closest_offset(lane_a[a_end_index])
	var o_b1 := curve.get_closest_offset(lane_b[a_end_index])
	var o_b0 := curve.get_closest_offset(lane_b[a_start_index])
	var ranges: Array[Vector2] = [Vector2(o_a0 + 2.0, o_a1 - 2.0), Vector2(o_b1 + 2.0, o_b0 - 2.0)]

	# tintes (se multiplican sobre la textura de cada modelo: los claros dejan ver el color original)
	var bus_colors := [Color(1.0, 1.0, 1.0), Color(1.0, 0.72, 0.72), Color(0.7, 1.0, 0.78), Color(1.0, 0.95, 0.65)]
	var car_colors := [Color(1.0, 1.0, 1.0), Color(0.95, 0.3, 0.28), Color(0.35, 0.5, 0.9), Color(1.0, 0.82, 0.2), Color(0.45, 0.85, 0.5)]
	# [inicio del carril (progress), [distancia desde el inicio de la calle, tipo]]. El primer auto de cada carril queda lejos
	# de la salida para que el jugador arranque con la calle libre. Hay buses (largos, que tapan la calle) y autos chicos
	# parecidos al de Wilmer (alguno con letrero de taxi).
	var specs := [
		[o_a0, [[95.0, "car"], [180.0, "bus"], [262.0, "car"], [335.0, "bus"]]],
		[o_b1, [[25.0, "bus"], [100.0, "car"], [170.0, "car"], [238.0, "bus"]]],
	]
	# Los autos chicos alternan entre el taxi de Wilmer, el sedán negro, la combi y la camioneta Toyota (auto_trafico: sale 2 de cada 5);
	# cada uno lleva su propia velocidad de crucero (los buses, más lentos) y el tráfico se guarda la distancia (ver traffic_car.gd).
	var car_models := ["auto_trafico", "taxi", "combi", "auto_negro", "auto_trafico"]
	var n_cars := 0
	var n_small := 0
	for spec: Array in specs:
		var lane_start: float = spec[0]
		for entry: Array in spec[1]:
			var kind: String = entry[1]
			var color: Color = bus_colors[n_cars % bus_colors.size()] if kind == "bus" else car_colors[n_cars % car_colors.size()]
			var cruise := TRAFFIC_SPEED * (0.8 if kind == "bus" else 0.9 + 0.08 * float(n_small % 4))
			var model: String = "" if kind == "bus" else car_models[n_small % car_models.size()]
			if kind == "car":
				n_small += 1
			b._add_traffic_car(traffic, "Traffic%02d" % n_cars, kind, color, lane_start + float(entry[0]), cruise, false, model)
			n_cars += 1
	for traffic_car in traffic.get_children():
		traffic_car.set("visible_ranges", ranges)


## La luna: un disco con halo sobre la ruta (a la derecha del rumbo de la primera mitad, ~24° sobre el horizonte), visible
## desde la cámara de persecución en el tajo y en la avenida; la luz "Moon" de la escena sale de ella (luz fría, sin pasarse).
const MOON_ELEVATION := 0.40
const MOON_YAW := -0.8  # rumbo del mundo (rad, como los giros de la ruta: negativo = hacia la derecha del norte)


static func _build_moon(root: Node3D, _yaws: Array, _length: float) -> void:
	# La luna es la del cielo nocturno de las otras escenas (night_sky.gdshader, con sus nubes y su halo): aquí solo se elige dónde
	# queda. El rumbo de la ruta va de 0 rad (salida, al norte) a -1.26 rad (el tajo) y -0.56 rad (la garita): con -0.8 entra
	# por la derecha del cuadro al arrancar, cruza el cielo en el tajo y queda arriba a la derecha de Cráter en la llegada.
	var ahead := Vector3(-sin(MOON_YAW), 0.0, -cos(MOON_YAW))
	var dir := (ahead * cos(MOON_ELEVATION) + Vector3.UP * sin(MOON_ELEVATION)).normalized()
	root.set_meta("moon_dir", dir)  # lo lee CinematicGrade (cielo y luz "Moon")
	var light := root.get_node_or_null("Moon") as DirectionalLight3D
	if light != null:
		light.basis = Basis.looking_at(-dir, Vector3.UP)


## Velocímetro del tramo manejable (sin barra de avance ni carteles de controles).
static func _build_hud(b: Node, root: Node3D) -> void:
	var hud := CanvasLayer.new()
	hud.name = "DriveHud"
	hud.layer = 14
	var hctl := Control.new()
	hctl.name = "Root"
	b._ctl_full(hctl)
	hctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hctl)
	var speed_label := Label.new()
	speed_label.name = "DriveSpeedLabel"
	b._unique(speed_label)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.anchor_left = 1.0
	speed_label.anchor_right = 1.0
	speed_label.anchor_top = 1.0
	speed_label.anchor_bottom = 1.0
	speed_label.offset_left = -260.0
	speed_label.offset_right = -30.0
	speed_label.offset_top = -100.0
	speed_label.offset_bottom = -40.0
	b._style_label(speed_label, 44, Color.WHITE, 8)
	hctl.add_child(speed_label)
	root.add_child(hud)


## QTE "¡MÁS RÁPIDO!" (machacar ESPACIO da un empujón de velocidad; sin carteles de controles).
static func _build_qte(b: Node, root: Node3D) -> void:
	var qte := CanvasLayer.new()
	qte.name = "Qte"
	qte.layer = 15
	qte.set_script(load(SCRIPT_DIR + "qte.gd"))
	var qctl := Control.new()
	qctl.name = "Root"
	b._ctl_full(qctl)
	qctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qte.add_child(qctl)
	var qlabel := Label.new()
	qlabel.name = "QteLabel"
	qlabel.text = "¡MÁS RÁPIDO!"
	qlabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b._ctl_full(qlabel)
	qlabel.offset_bottom = -80.0
	qlabel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b._style_label(qlabel, 56, Color(1.0, 0.85, 0.2), 10)
	qctl.add_child(qlabel)
	var qbar := ProgressBar.new()
	qbar.name = "QteBar"
	b._unique(qbar)
	qbar.show_percentage = false
	qbar.anchor_left = 0.5
	qbar.anchor_right = 0.5
	qbar.anchor_top = 0.5
	qbar.anchor_bottom = 0.5
	qbar.offset_left = -250.0
	qbar.offset_right = 250.0
	qbar.offset_top = 90.0
	qbar.offset_bottom = 120.0
	qctl.add_child(qbar)
	root.add_child(qte)
