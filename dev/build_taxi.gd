extends RefCounted
## Constructor de la escena Taxi (lo llama dev/build_scenes.gd; `b` es ese constructor con los helpers).
##
## El jugador maneja a Wilmer de la salida a la garita de Cráter, sin cinemáticas en medio: una ruta de ~370 m con
## curvas cerradas y abiertas, subidas y bajadas (scripts/route_builder.gd), tráfico en bucle, el Castillo de Lourdes sobre
## el cerro y, al final, la garita donde el taxi frena solo. La calzada, las laderas y las casas se generan al arrancar
## (route_scenery.gd); aquí solo se arma lo que tiene que estar guardado en la escena.

const SCRIPT_DIR := "res://scripts/"
const RouteBuilder := preload("res://scripts/route_builder.gd")
## Carriles del tráfico: a +-LANE m del centro (queda un pasillo central para el auto del jugador).
const LANE := 2.6
const TRAFFIC_SPEED := 12.0
## Cuánto antes del final de la ruta (m) se detiene el taxi, y desde cuánto antes empieza a frenar solo.
const STOP_MARGIN := 7.0
const BRAKE_DISTANCE := 55.0


static func build(b: Node) -> void:
	var root := Node3D.new()
	root.name = "Taxi"
	root.set_script(load(SCRIPT_DIR + "taxi_level.gd"))
	root.set("default_state", 2)  # TAXI
	b._world(root)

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

	# Suelo de fondo (lejos, bajo la niebla) para que no se vea el vacío entre las laderas
	b._box(root, "Ground", Vector3(1600, 1, 1600), Vector3(-90, min_h - 26.0, -140), Color(0.03, 0.035, 0.04), false)

	# Calle detrás de la salida (por ahí pasa el tráfico antes de dar la vuelta)
	b._box(root, "RoadBehind", Vector3(8.4, 0.3, 110), Vector3(0, -0.15, 55), Color(0.15, 0.16, 0.19), false, 0.0, 0.4)
	b._box(root, "RailBehindL", Vector3(0.3, 0.9, 110), Vector3(-4.2, 0.45, 55), Color(0.55, 0.57, 0.62), false, 0.1)
	b._box(root, "RailBehindR", Vector3(0.3, 0.9, 110), Vector3(4.2, 0.45, 55), Color(0.55, 0.57, 0.62), false, 0.1)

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

	# Rieles y rayas centrales: los MultiMesh se rellenan al arrancar (route_dressing.gd)
	var dressing := Node3D.new()
	dressing.name = "RouteDressing"
	dressing.set_script(load(SCRIPT_DIR + "route_dressing.gd"))
	root.add_child(dressing)
	dressing.set("path", path)
	var route_box := AABB(Vector3(-260, -30, -420), Vector3(300, 100, 520))
	var parts := [
		["Rails", Vector3(0.3, 0.9, 3.25), b._mat(Color(0.55, 0.57, 0.62), 0.25)],
		["CenterDashes", Vector3(0.18, 0.02, 3.2), b._mat(Color(1.0, 0.85, 0.3), 0.9)],
	]
	for part: Array in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var part_mesh := BoxMesh.new()
		part_mesh.size = part[1]
		mm.mesh = part_mesh
		mm.custom_aabb = route_box
		var mmi := MultiMeshInstance3D.new()
		mmi.name = part[0]
		mmi.multimesh = mm
		mmi.material_override = part[2]
		dressing.add_child(mmi)

	_build_castle(b, root, castle_xz, castle_base_y, mesa_radius, points[0])
	_build_garita(b, root, end_pos, end_fwd, end_yaw, length)

	# Auto arcade que maneja el jugador (Wilmer)
	var car := Node3D.new()
	car.name = "DriveTaxi"
	car.set_script(load(SCRIPT_DIR + "arcade_car.gd"))
	car.visible = false
	root.add_child(car)
	b._taxi_visual(car, "Visual")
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

	# Farolas a lo largo de la calle (junto a los rieles, alternando de lado; sin sombra)
	var lamp_s := 24.0
	var lamp_i := 0
	while lamp_s < length - 10.0:
		var here: Vector3 = _point_at(points, lamp_s)
		var yaw_here: float = _yaw_at(yaws, lamp_s)
		var side := 1.0 if lamp_i % 2 == 0 else -1.0
		var base: Vector3 = here + RouteBuilder.right_of(yaw_here) * side * 5.6
		var post := CylinderMesh.new()
		post.top_radius = 0.08
		post.bottom_radius = 0.1
		post.height = 6.0
		var post_mi: MeshInstance3D = b._mesh_node(post, Color(0.12, 0.12, 0.13))
		post_mi.name = "LampPost%d" % lamp_i
		post_mi.position = base + Vector3(0, 3.0, 0)
		root.add_child(post_mi)
		var light := OmniLight3D.new()
		light.name = "Lamp%d" % lamp_i
		light.position = base + Vector3(-side * 1.2, 6.2, 0)
		light.light_color = Color(1.0, 0.62, 0.25)
		light.light_energy = 2.5
		light.omni_range = 28.0
		light.shadow_enabled = false
		root.add_child(light)
		lamp_s += 46.0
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


## Castillo sobre una meseta (cono truncado); las ventanas miran hacia donde se acerca el taxi y brillan aunque haya niebla.
static func _build_castle(b: Node, root: Node3D, center_xz: Vector3, base_y: float, mesa_radius: float, _start: Vector3) -> void:
	var mesa := CylinderMesh.new()
	mesa.top_radius = mesa_radius
	mesa.bottom_radius = mesa_radius + 30.0
	mesa.height = 70.0
	var mesa_mi := MeshInstance3D.new()
	mesa_mi.mesh = mesa
	mesa_mi.material_override = _silhouette_material(Color(0.05, 0.055, 0.06))
	mesa_mi.name = "CastleMesa"
	mesa_mi.position = Vector3(center_xz.x, base_y - 35.0, center_xz.z)
	root.add_child(mesa_mi)
	var castle := Node3D.new()
	castle.name = "CastilloDeLourdes"
	var toward := Vector3(-25.0 - center_xz.x, 0.0, -70.0 - center_xz.z).normalized()  # hacia la primera horquilla
	castle.transform = Transform3D(Basis.looking_at(-toward, Vector3.UP), Vector3(center_xz.x, base_y, center_xz.z))
	root.add_child(castle)
	var stone := _silhouette_material(Color(0.13, 0.12, 0.12))
	for spec: Array in [["Keep", Vector3(14, 22, 14), Vector3(0, 11, 0)], ["TowerA", Vector3(6, 29, 6), Vector3(-9.5, 14.5, -5)],
			["TowerB", Vector3(6, 25, 6), Vector3(9.5, 12.5, 4)]]:
		var block := BoxMesh.new()
		block.size = spec[1]
		var block_mi := MeshInstance3D.new()
		block_mi.name = spec[0]
		block_mi.mesh = block
		block_mi.material_override = stone
		block_mi.position = spec[2]
		castle.add_child(block_mi)
	var glow := StandardMaterial3D.new()  # ventanas encendidas que atraviesan la niebla (el castillo es un faro de referencia)
	glow.albedo_color = Color(1.0, 0.72, 0.32)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.68, 0.28)
	glow.emission_energy_multiplier = 2.2
	glow.disable_fog = true
	for spec: Array in [["Windows", Vector3(9, 2.6, 0.2), Vector3(0, 12, 7.1)], ["WindowsTowerA", Vector3(1.4, 2.4, 0.2), Vector3(-9.5, 22, -1.9)],
			["WindowsTowerB", Vector3(1.4, 2.4, 0.2), Vector3(9.5, 20, 7.1)], ["WindowsHigh", Vector3(5, 1.6, 0.2), Vector3(0, 18, 7.1)]]:
		var quad := BoxMesh.new()
		quad.size = spec[1]
		var mi := MeshInstance3D.new()
		mi.name = spec[0]
		mi.mesh = quad
		mi.material_override = glow
		mi.position = spec[2]
		castle.add_child(mi)
	b._label3d(castle, "CastleLabel", "CASTILLO DE LOURDES", Vector3(0, 33, 0), 80, Color(1, 0.8, 0.4))
	var lamp := OmniLight3D.new()  # luz cálida sobre la fachada
	lamp.name = "CastleGlow"
	lamp.position = Vector3(0, 14, 12)
	lamp.light_color = Color(1.0, 0.7, 0.4)
	lamp.light_energy = 3.0
	lamp.omni_range = 40.0
	lamp.shadow_enabled = false
	castle.add_child(lamp)


## Material oscuro que no se apaga con la niebla: de lejos el castillo se ve como una silueta con ventanas encendidas.
static func _silhouette_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	m.disable_fog = true
	return m


## La garita de Cráter al final de la ruta: edificio, pluma baja y línea de parada.
static func _build_garita(b: Node, root: Node3D, end_pos: Vector3, fwd: Vector3, yaw: float, length: float) -> void:
	var gate := Node3D.new()
	gate.name = "Garita"
	gate.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), end_pos + fwd * 12.0)
	root.add_child(gate)
	b._box(gate, "Building", Vector3(16, 5, 8), Vector3(0, 2.5, 0), Color(0.25, 0.3, 0.32), false, 0.05)
	b._box(gate, "SignBoard", Vector3(12, 1.4, 0.3), Vector3(0, 5.8, 4.2), Color(0.1, 0.1, 0.12), false)
	b._label3d(gate, "GaritaSign", "CÍA. MINERA CRÁTER S.A.A.", Vector3(0, 5.8, 4.5), 60, Color(1, 0.85, 0.3))
	b._box(gate, "Booth", Vector3(2.4, 2.6, 2.4), Vector3(-5.5, 1.3, 5.6), Color(0.3, 0.34, 0.36), false, 0.15)
	# pluma baja y línea de parada (el taxi frena antes de la pluma)
	var barrier := Node3D.new()
	barrier.name = "Barrier"
	barrier.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), end_pos + fwd * 1.6 + Vector3(0, 1.1, 0))
	root.add_child(barrier)
	b._box(barrier, "Arm", Vector3(8.4, 0.16, 0.16), Vector3(0, 0, 0), Color(0.9, 0.9, 0.92), false, 0.3)
	for i in 6:
		b._box(barrier, "Stripe%d" % i, Vector3(0.6, 0.18, 0.18), Vector3(-3.5 + i * 1.4, 0, 0), Color(0.85, 0.12, 0.1), false, 0.3)
	b._box(barrier, "PostL", Vector3(0.3, 1.3, 0.3), Vector3(-4.4, -0.55, 0), Color(0.2, 0.2, 0.22), false)
	b._box(barrier, "PostR", Vector3(0.3, 1.3, 0.3), Vector3(4.4, -0.55, 0), Color(0.2, 0.2, 0.22), false)
	var stop_pos := end_pos - fwd * STOP_MARGIN
	var stop_line := Node3D.new()
	stop_line.name = "StopLine"
	stop_line.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), stop_pos + fwd * 2.4 + Vector3(0, 0.04, 0))
	root.add_child(stop_line)
	b._box(stop_line, "Line", Vector3(8.0, 0.02, 0.35), Vector3.ZERO, Color(0.9, 0.9, 0.92), false, 0.5)
	var gate_light := OmniLight3D.new()
	gate_light.name = "GaritaLight"
	gate_light.position = end_pos + fwd * 4.0 + Vector3(0, 5.0, 0)
	gate_light.light_color = Color(1.0, 0.85, 0.55)
	gate_light.light_energy = 2.2
	gate_light.omni_range = 24.0
	gate_light.shadow_enabled = false
	root.add_child(gate_light)


## Tráfico de combis y taxis en un bucle cerrado que recorre la ruta por dos carriles: el de ida (a la derecha, mismo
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

	var combi_colors := [Color(0.9, 0.9, 0.92), Color(0.2, 0.45, 0.8), Color(0.8, 0.2, 0.2), Color(0.2, 0.6, 0.35)]
	var taxi_colors := [Color(0.95, 0.8, 0.15), Color(0.92, 0.92, 0.94)]
	# [inicio del carril (progress), posiciones respecto al inicio de la calle]. El primer auto de cada carril queda lejos
	# de la salida para que el jugador arranque con la calle libre.
	var specs := [
		[o_a0, [95.0, 180.0, 262.0, 335.0]],
		[o_b1, [25.0, 100.0, 170.0, 238.0]],
	]
	var n_cars := 0
	for spec: Array in specs:
		var lane_start: float = spec[0]
		var offsets: Array = spec[1]
		for idx in offsets.size():
			var is_combi := (idx + n_cars) % 2 == 0
			var color: Color = combi_colors[(idx + n_cars) % combi_colors.size()] if is_combi else taxi_colors[idx % taxi_colors.size()]
			b._add_traffic_car(traffic, "Traffic%02d" % n_cars, is_combi, color, lane_start + float(offsets[idx]), TRAFFIC_SPEED)
			n_cars += 1
	for traffic_car in traffic.get_children():
		traffic_car.set("visible_ranges", ranges)


## Tiempo restante y velocímetro del tramo manejable (sin carteles de controles).
static func _build_hud(b: Node, root: Node3D) -> void:
	var hud := CanvasLayer.new()
	hud.name = "DriveHud"
	hud.layer = 14
	var hctl := Control.new()
	hctl.name = "Root"
	b._ctl_full(hctl)
	hctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hctl)
	var bar := ProgressBar.new()
	bar.name = "DriveProgressBar"
	b._unique(bar)
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = 0.0
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.offset_left = -180.0
	bar.offset_right = 180.0
	bar.offset_top = 40.0
	bar.offset_bottom = 58.0
	hctl.add_child(bar)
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
