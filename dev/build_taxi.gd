extends RefCounted
## Constructor de la escena Taxi (lo llama dev/build_scenes.gd; `b` es ese constructor con los helpers).
##
## Ruta: una recta de 560 m (el tramo que maneja el jugador, como Wilmer, con tráfico en bucle) y unas curvas cortas
## hasta la garita. El paso elevado con el volquete está sobre la recta, a 520 m: cuando termina el tramo manejable el
## taxi sigue solo y entra la cinemática del volquete.

const SCRIPT_DIR := "res://scripts/"
const STRAIGHT := 560.0
const OVERPASS_AT := 520.0
## Distancia (m) sobre el spline a la que arranca la cinemática del volquete.
const VOLQUETE_EVENT := 470.0


static func build(b: Node) -> void:
	var root := Node3D.new()
	root.name = "Taxi"
	root.set_script(load(SCRIPT_DIR + "taxi_level.gd"))
	root.set("default_state", 2)  # TAXI
	b._world(root)

	var pts: Array[Vector3] = [
		Vector3(0, 0, 0), Vector3(0, 0, -STRAIGHT), Vector3(-40, 3, -STRAIGHT - 70),
		Vector3(-100, 6, -STRAIGHT - 140), Vector3(-120, 8, -STRAIGHT - 230),
	]
	var curve := Curve3D.new()
	for i in pts.size():
		if i == 0:
			curve.add_point(pts[i], Vector3.ZERO, Vector3(0, 0, -60))  # la recta sale derecha
		elif i == 1:
			curve.add_point(pts[i], Vector3(0, 0, 60), Vector3(0, 0, -60))  # y llega derecha
		else:
			var tangent := (pts[mini(i + 1, pts.size() - 1)] - pts[i - 1]) * 0.25
			curve.add_point(pts[i], -tangent, tangent)
	var length := curve.get_baked_length()
	var events := {"volquete": VOLQUETE_EVENT}
	print("  taxi: ruta %.0f m, eventos %s" % [length, events])

	b._box(root, "Ground", Vector3(900, 1, 1500), Vector3(0, -14, -600), Color(0.04, 0.05, 0.06), false)
	b._box(root, "StraightGround", Vector3(90, 0.2, 720), Vector3(0, -0.4, -230), Color(0.08, 0.1, 0.11), false, 0.0, 0.3)

	# Calle detrás del inicio (por ahí pasa el tráfico antes de dar la vuelta)
	b._box(root, "RoadBehind", Vector3(8, 0.3, 110), Vector3(0, -0.15, 55), Color(0.17, 0.18, 0.21), false, 0.0, 0.4)
	b._box(root, "RailBehindL", Vector3(0.3, 0.9, 110), Vector3(-4.2, 0.45, 55), Color(0.8, 0.8, 0.82), false, 0.1)
	b._box(root, "RailBehindR", Vector3(0.3, 0.9, 110), Vector3(4.2, 0.45, 55), Color(0.8, 0.8, 0.82), false, 0.1)
	# Rieles sólidos de la recta: contienen al auto manejable (z de +105 a -STRAIGHT)
	var rail_length := 105.0 + STRAIGHT
	b._wall(root, "RailColliderL", Vector3(0.5, 1.4, rail_length), Vector3(-4.45, 0.7, (105.0 - STRAIGHT) / 2.0))
	b._wall(root, "RailColliderR", Vector3(0.5, 1.4, rail_length), Vector3(4.45, 0.7, (105.0 - STRAIGHT) / 2.0))

	# Castillo de Lourdes: a un lado de la recta (Nash lo comenta mientras Wilmer maneja)
	var castle := Node3D.new()
	castle.name = "CastilloDeLourdes"
	castle.position = Vector3(48, 0, -250)
	root.add_child(castle)
	b._box(castle, "Keep", Vector3(16, 26, 16), Vector3(0, 13, 0), Color(0.22, 0.2, 0.2), false, 0.0)
	b._box(castle, "TowerA", Vector3(7, 34, 7), Vector3(-11, 17, -6), Color(0.25, 0.22, 0.22), false)
	b._box(castle, "TowerB", Vector3(7, 30, 7), Vector3(11, 15, 5), Color(0.25, 0.22, 0.22), false)
	b._box(castle, "Windows", Vector3(10, 3, 0.2), Vector3(0, 14, 8.1), Color(1.0, 0.7, 0.3), false, 1.2)
	b._label3d(castle, "CastleLabel", "CASTILLO DE LOURDES", Vector3(0, 36, 0), 90, Color(1, 0.8, 0.4))

	# Paso elevado con el volquete, sobre la recta
	var over := Node3D.new()
	over.name = "VolquetePass"
	over.position = Vector3(0, 0, -OVERPASS_AT)
	root.add_child(over)
	b._box(over, "PillarL", Vector3(1.6, 9, 1.6), Vector3(-8, 4.5, 0), Color(0.3, 0.3, 0.32), false)
	b._box(over, "PillarR", Vector3(1.6, 9, 1.6), Vector3(8, 4.5, 0), Color(0.3, 0.3, 0.32), false)
	b._box(over, "Deck", Vector3(20, 0.8, 12), Vector3(0, 9.4, 0), Color(0.3, 0.3, 0.32), false)
	var truck: Node3D = b._box(over, "Volquete", Vector3(3.6, 3.4, 9), Vector3(0, 11.5, 0), Color(0.9, 0.5, 0.1), false, 0.3)
	truck.rotation.y = PI / 2.0
	# Cámara de la cinemática del volquete: a ras de calle y lejos, mirando hacia arriba. Desde ahí se ve el volquete
	# asomar sobre el tablero del paso elevado (más cerca lo taparía el propio tablero) mientras el taxi pasa por debajo
	var cutaway := Camera3D.new()
	cutaway.name = "VolqueteCam"
	cutaway.position = Vector3(4.2, 1.1, -OVERPASS_AT + 34.0)
	cutaway.basis = Basis.looking_at((Vector3(0, 8.6, -OVERPASS_AT) - cutaway.position).normalized(), Vector3.UP)
	cutaway.fov = 55.0
	root.add_child(cutaway)

	# Garita de Cráter (final del recorrido)
	var ep := curve.sample_baked(length)
	var edir := (ep - curve.sample_baked(length - 3.0)).normalized()
	var gate := Node3D.new()
	gate.name = "Garita"
	gate.transform = Transform3D(Basis.looking_at(edir, Vector3.UP), ep + edir * 14.0)
	root.add_child(gate)
	b._box(gate, "Building", Vector3(14, 5, 8), Vector3(0, 2.5, 0), Color(0.25, 0.3, 0.32), false, 0.05)
	b._box(gate, "SignBoard", Vector3(12, 1.4, 0.3), Vector3(0, 5.8, 4.2), Color(0.1, 0.1, 0.12), false)
	b._label3d(gate, "GaritaSign", "CÍA. MINERA CRÁTER S.A.A.", Vector3(0, 5.8, 4.5), 60, Color(1, 0.85, 0.3))

	# Spline del taxi y su versión automática (la que hace la cinemática después del tramo manejable)
	var path := Path3D.new()
	path.name = "TaxiPath"
	path.curve = curve
	root.add_child(path)

	# Calzada, rieles y rayas centrales: los MultiMesh se rellenan al arrancar (route_dressing.gd)
	var dressing := Node3D.new()
	dressing.name = "RouteDressing"
	dressing.set_script(load(SCRIPT_DIR + "route_dressing.gd"))
	root.add_child(dressing)
	dressing.set("path", path)
	var route_box := AABB(Vector3(-500, -30, -1600), Vector3(1000, 100, 1800))
	var parts := [
		["Road", Vector3(8, 0.3, 6.4), b._mat(Color(0.17, 0.18, 0.21), 0.0, 0.4)],
		["Rails", Vector3(0.3, 0.9, 6.0), b._mat(Color(0.55, 0.57, 0.62), 0.25)],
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

	var follow := PathFollow3D.new()
	follow.name = "TaxiFollow"
	follow.set_script(load(SCRIPT_DIR + "taxi_mover.gd"))
	follow.loop = false
	follow.set("events", events)
	follow.set("max_speed", 14.0)
	path.add_child(follow)
	b._taxi_visual(follow, "TaxiVisual")

	# Auto arcade que maneja el jugador (Wilmer)
	var car := CharacterBody3D.new()
	car.name = "DriveTaxi"
	car.set_script(load(SCRIPT_DIR + "arcade_car.gd"))
	car.collision_layer = 4
	car.collision_mask = 1
	car.visible = false
	root.add_child(car)
	var car_shape := CollisionShape3D.new()
	car_shape.name = "CollisionShape3D"
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.9, 1.4, 4.4)
	car_shape.shape = box_shape
	car_shape.position.y = 0.8
	car.add_child(car_shape)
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

	# Tráfico de combis y taxis en bucle cerrado sobre la recta (todos a la misma velocidad: no se atraviesan)
	var traffic: Path3D = b._traffic_loop(root, 0.0, 0.0, 100.0, -(STRAIGHT + 60.0))
	var combi_colors := [Color(0.9, 0.9, 0.92), Color(0.2, 0.45, 0.8), Color(0.8, 0.2, 0.2), Color(0.2, 0.6, 0.35)]
	var taxi_colors := [Color(0.95, 0.8, 0.15), Color(0.92, 0.92, 0.94)]
	var lane_a_length := 100.0 + STRAIGHT + 60.0
	var n := 0
	for lane_start in [30.0, lane_a_length + 20.0]:  # carril de ida y carril de vuelta
		for k in 8:
			var is_combi := (k + n) % 2 == 0
			var color: Color = combi_colors[(k + n) % combi_colors.size()] if is_combi else taxi_colors[k % taxi_colors.size()]
			b._add_traffic_car(traffic, "Traffic%02d" % n, is_combi, color, lane_start + k * 85.0, 12.0)
			n += 1
	for traffic_car in traffic.get_children():
		traffic_car.set("visible_z_min", -(STRAIGHT + 20.0))  # más allá de la recta no hay calle: se ocultan

	# Cámara de persecución única (la mueve taxi_level.gd) y lluvia que la acompaña
	var cam := Camera3D.new()
	cam.name = "ChaseCamera"
	cam.position = Vector3(0, 3.0, 9.0)
	cam.current = true
	root.add_child(cam)
	b._rain(root, Vector3(0, 12, 0))

	# Farolas a lo largo de la recta y de las curvas
	for i in 6:
		b._lamp(root, "StraightLamp%d" % (i + 1), Vector3(6.5, 6, -40.0 - i * 100.0), 2.5, 30.0)
	for i in 2:
		var lp := curve.sample_baked(STRAIGHT + 60.0 + i * 120.0)
		b._lamp(root, "CurveLamp%d" % (i + 1), lp + Vector3(5, 6, 0), 2.5, 28.0)

	# Tiempo restante y velocímetro del tramo manejable (sin carteles de controles)
	var hud := CanvasLayer.new()
	hud.name = "DriveHud"
	hud.layer = 14
	var hctl := Control.new()
	hctl.name = "Root"
	b._ctl_full(hctl)
	hctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hctl)
	var time_bar := ProgressBar.new()
	time_bar.name = "DriveTimeBar"
	b._unique(time_bar)
	time_bar.show_percentage = false
	time_bar.max_value = 20.0
	time_bar.value = 20.0
	time_bar.anchor_left = 0.5
	time_bar.anchor_right = 0.5
	time_bar.offset_left = -180.0
	time_bar.offset_right = 180.0
	time_bar.offset_top = 40.0
	time_bar.offset_bottom = 58.0
	hctl.add_child(time_bar)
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

	# QTE "¡MÁS RÁPIDO!" (machacar ESPACIO da un empujón de velocidad; sin carteles de controles)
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
	b._save(root, "res://scenes/Taxi.tscn")
