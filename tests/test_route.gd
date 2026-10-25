extends Node
## La ruta del taxi: curvas cerradas y abiertas, subidas y bajadas, una duración de 20 s como máximo a velocidad normal,
## el Castillo de Lourdes (torre blanca) visible desde la salida, tráfico en dos carriles y la garita al final. Tres tramos
## (reference/ruta/): urbano con edificios de ladrillo, el tajo abierto a la derecha con sus focos y la avenida El Minero
## (árboles secos, postes, torres de alta tensión, semáforo, torre minera), y la garita con valla de banderolas con el logo
## ficticio de Cráter, casetas de techo rojo, paradero y motos. Y que ya no existe el paso elevado con el volquete.
## Ejecutar:  Godot --headless --path . res://tests/TestRoute.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const RouteBuilder := preload("res://scripts/route_builder.gd")
const RoadModel := preload("res://scripts/road_model.gd")


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	# --- Geometría de la ruta (sin cargar la escena)
	var route: Dictionary = RouteBuilder.build()
	var points: Array[Vector3] = []
	points.assign(route["points"])
	var curve := RouteBuilder.make_curve(points)
	var road := RoadModel.new(curve, 1.0)
	if absf(float(route["length"]) - RouteBuilder.plan_length()) > 0.05:
		return _fail("el largo en planta no coincide con la suma de tramos")
	var seconds := road.length / RouteBuilder.NORMAL_SPEED
	if seconds > RouteBuilder.MAX_DRIVE_SECONDS or seconds < 14.0:
		return _fail("a %.0f m/s la ruta de %.0f m dura %.1f s (debe ser 14-20 s)" % [RouteBuilder.NORMAL_SPEED, road.length, seconds])

	var tight := 0
	var open := 0
	var left_turns := 0
	var right_turns := 0
	for arc: Dictionary in route["arcs"]:
		if float(arc["radius"]) <= 20.0:
			tight += 1
		if float(arc["radius"]) >= 45.0:
			open += 1
		if float(arc["degrees"]) > 0.0:
			left_turns += 1
		else:
			right_turns += 1
	if tight < 2 or open < 2 or left_turns < 2 or right_turns < 2:
		return _fail("faltan curvas: %d cerradas, %d abiertas, %d a la izquierda, %d a la derecha" % [tight, open, left_turns, right_turns])

	var max_grade := -1.0
	var min_grade := 1.0
	var h_min := INF
	var h_max := -INF
	var climbed := 0.0
	var descended := 0.0
	var prev_h := road.position_at(0.0).y
	var s := 0.0
	while s <= road.length:
		var h: float = road.position_at(s).y
		max_grade = maxf(max_grade, road.grade_at(s))
		min_grade = minf(min_grade, road.grade_at(s))
		h_min = minf(h_min, h)
		h_max = maxf(h_max, h)
		climbed += maxf(h - prev_h, 0.0)
		descended += maxf(prev_h - h, 0.0)
		prev_h = h
		s += 1.0
	if max_grade < 0.10 or min_grade > -0.10 or max_grade > 0.20 or min_grade < -0.20:
		return _fail("pendientes de %.0f %% a %.0f %% (debían ser calles empinadas, entre 10 y 20 %%)" % [min_grade * 100.0, max_grade * 100.0])
	if climbed < 9.0 or descended < 9.0 or h_max - h_min < 10.0:
		return _fail("poco desnivel: sube %.1f m, baja %.1f m, rango %.1f m" % [climbed, descended, h_max - h_min])

	# El modelo de la calle es coherente: proyectar un punto devuelve su (s, d)
	for probe: Vector2 in [Vector2(30.0, 0.0), Vector2(120.0, 2.0), Vector2(180.0, -1.5), Vector2(300.0, 3.0)]:
		var back: Vector2 = road.project(road.world_position(probe.x, probe.y))
		if absf(back.x - probe.x) > 0.6 or absf(back.y - probe.y) > 0.1:
			return _fail("project(world_position%s) devolvió %s" % [probe, back])

	# El Castillo de Lourdes se ve desde la ruta: de frente al arrancar y otra vez más adelante
	var castle := Vector3(RouteBuilder.CASTLE_XZ.x, 0.0, RouteBuilder.CASTLE_XZ.y)
	var min_distance := INF
	var seen_meters := 0.0
	var first_seen := -1.0
	var seen_stretches := 0
	var was_seen := false
	s = 0.0
	while s <= road.length:
		var p: Vector3 = road.position_at(s)
		var to_castle := Vector2(castle.x - p.x, castle.z - p.z)
		min_distance = minf(min_distance, to_castle.length())
		var forward := Vector2(-sin(road.yaw_at(s)), -cos(road.yaw_at(s)))
		var in_view := to_castle.length() > 30.0 and to_castle.length() < 260.0 and absf(forward.angle_to(to_castle)) < deg_to_rad(40.0)
		if in_view:
			seen_meters += 1.0
			if first_seen < 0.0:
				first_seen = s
			if not was_seen:
				seen_stretches += 1
		was_seen = in_view
		s += 1.0
	if min_distance < 45.0:
		return _fail("el castillo queda a %.0f m de la calle: no cabe su meseta" % min_distance)
	if seen_meters < 60.0 or first_seen > 25.0 or seen_stretches < 1:
		return _fail("el castillo debía verse desde el comienzo (%.0f m, primera vez en s=%.0f, %d tramos)" % [seen_meters, first_seen, seen_stretches])
	if RouteBuilder.CASTLE_TRIGGER_S > 100.0:
		return _fail("el comentario del castillo debe sonar cuando ya se ve")

	# --- La escena
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(taxi)
	await get_tree().process_frame
	DialogueManager.stop_dialogue()

	# Sin paso elevado ni volquete ni taxi automático ni cinemática intermedia
	for banned in ["VolquetePass", "VolqueteCam", "Volquete", "Deck", "PillarL", "PillarR", "TaxiFollow", "TaxiVisual"]:
		if taxi.find_child(banned, true, false) != null:
			return _fail("no debía quedar '%s' (se eliminó el paso elevado y lo que cruza por arriba)" % banned)
	if DialogueManager.nodes.has("TAXI_VOLQUETE"):
		return _fail("el nodo TAXI_VOLQUETE debía desaparecer")

	# Calzada, laderas y casas
	var scenery: Node = taxi.get_node("RouteScenery")
	for part in ["RoadSurface", "BankLeft", "ValleyRight"]:
		var mi := scenery.get_node_or_null(part) as MeshInstance3D
		if mi == null or mi.mesh == null or mi.mesh.get_surface_count() < 1:
			return _fail("RouteScenery debía generar %s" % part)
	var surface_height := (scenery.get_node("RoadSurface") as MeshInstance3D).get_aabb().size.y
	if surface_height < 10.0:
		return _fail("la calzada debía subir y bajar (desnivel de %.1f m)" % surface_height)
	if scenery.urban_count < 6:
		return _fail("el tramo urbano debía tener edificios de ladrillo (%d)" % scenery.urban_count)
	var houses: MultiMesh = (scenery.get_node("Houses") as MultiMeshInstance3D).multimesh
	var windows: MultiMesh = (scenery.get_node("Windows") as MultiMeshInstance3D).multimesh
	if houses.instance_count < 12 or windows.instance_count < houses.instance_count:
		return _fail("pocas casas o ventanas: %d casas, %d ventanas" % [houses.instance_count, windows.instance_count])
	var dressing := taxi.get_node("RouteDressing")
	if (dressing.get_node("Rails") as MultiMeshInstance3D).multimesh.instance_count < 200:
		return _fail("faltan rieles a lo largo de la ruta")

	# El tajo: pozo en terrazas a la derecha de la primera curva abierta, con torres de focos y puntos de luz
	var pit := taxi.get_node_or_null("PitSite")
	if pit == null:
		return _fail("falta el tajo (PitSite)")
	var pit_mesh := pit.get_node_or_null("PitMesh") as MeshInstance3D
	if pit_mesh == null or pit_mesh.get_aabb().size.y < RouteBuilder.PIT_DEPTH * 0.9:
		return _fail("el tajo debía ser un pozo de %.0f m de profundidad" % RouteBuilder.PIT_DEPTH)
	var first_arc: Dictionary = (route["arcs"] as Array)[RouteBuilder.PIT_ARC_INDEX]
	if signf(float(first_arc["degrees"])) != -RouteBuilder.PIT_SIDE:
		return _fail("el tajo debía quedar a la derecha (curva a la derecha a su alrededor)")
	if Vector2(pit.center.x, pit.center.z).distance_to(Vector2((first_arc["center"] as Vector3).x, (first_arc["center"] as Vector3).z)) > 0.5:
		return _fail("el centro del tajo debía ser el de la curva que lo bordea")
	if pit.floodlight_count < 6 or pit.bench_light_count < 100:
		return _fail("el tajo debía estar iluminado por focos industriales (%d torres, %d luces)" % [pit.floodlight_count, pit.bench_light_count])
	var rim_gap := Vector2(pit.center.x, pit.center.z).distance_to(Vector2(live_start(taxi).x, live_start(taxi).z))
	if rim_gap < RouteBuilder.PIT_RIM_RADIUS:
		return _fail("la calle no debía entrar al tajo")

	# La avenida El Minero: árboles secos, postes con cables, torres de alta tensión, semáforo y torre minera
	var landmarks := taxi.get_node_or_null("RouteLandmarks")
	if landmarks == null or landmarks.tree_count < 8 or landmarks.pylon_count < 2:
		return _fail("faltan los elementos de la avenida (árboles, torres de alta tensión)")
	if landmarks.traffic_light == null or landmarks.mining_tower == null or landmarks.get_node_or_null("Wires") == null:
		return _fail("faltan el semáforo, la torre minera o los cables de la avenida")
	if landmarks.get_node_or_null("RoadText") == null:
		return _fail("falta el rótulo de la avenida pintado en la calzada")

	# Castillo (torre de la foto) con ventanas encendidas y garita al final
	var castle_node := taxi.get_node_or_null("CastilloDeLourdes") as Node3D
	if castle_node == null or castle_node.get_node_or_null("Windows") == null:
		return _fail("falta el Castillo de Lourdes con sus ventanas")
	if not taxi.castle_relocated and Vector2(castle_node.global_position.x, castle_node.global_position.z).distance_to(RouteBuilder.CASTLE_XZ) > 0.5:
		return _fail("el castillo debía estar en su sitio (delante de la garita, visible todo el viaje)")
	var end_pos: Vector3 = points[points.size() - 1]
	for gate_part in ["Garita", "Barrier", "StopLine"]:
		var node := taxi.get_node_or_null(gate_part) as Node3D
		if node == null or node.global_position.distance_to(end_pos) > 20.0:
			return _fail("falta %s junto al final de la ruta" % gate_part)

	# La garita: valla de banderolas con el logo ficticio, casetas de techo rojo, paradero techado y motos
	var gate := taxi.get_node("Garita")
	for part in ["Esplanade", "FencePanel0", "Emblem0", "BoothA", "BoothARoof", "OfficeRoofL", "ShelterRoof", "Moto0", "GaritaSign", "GaritaSignSmall"]:
		if gate.get_node_or_null(part) == null:
			return _fail("a la garita le falta '%s'" % part)
	if (gate.get_node("GaritaSign") as Label3D).text != "CRÁTER S.A.A.":
		return _fail("el cartel de la garita debía decir CRÁTER S.A.A.")
	var motos := 0
	for child in gate.get_children():
		if str(child.name).begins_with("Moto"):
			motos += 1
	if motos < 4:
		return _fail("debía haber motos estacionadas (%d)" % motos)

	# Tráfico: dos carriles, los de ida con el sentido de la calle y los de vuelta de frente
	var traffic := taxi.get_node("TrafficPath") as Path3D
	var cars := traffic.get_children()
	if cars.size() < 8:
		return _fail("poco tráfico: %d autos" % cars.size())
	var same := 0
	var oncoming := 0
	var live: RefCounted = taxi.road
	for car: PathFollow3D in cars:
		if car.visible_ranges.size() != 2:
			return _fail("%s debía tener dos tramos visibles" % car.name)
		car._update_visibility()
		if not car.visible:
			continue
		var sd: Vector2 = live.project(car.global_position)
		var heading := -car.global_transform.basis.z
		var along: float = heading.dot(RouteBuilder.forward_of(live.yaw_at(sd.x)))
		if absf(absf(sd.y) - 2.6) > 0.5:
			return _fail("%s no va por un carril (desplazamiento %.2f)" % [car.name, sd.y])
		if (sd.y > 0.0) != (along > 0.0):
			return _fail("%s va en sentido contrario al de su carril" % car.name)
		if sd.y > 0.0:
			same += 1
		else:
			oncoming += 1
	if same < 2 or oncoming < 2:
		return _fail("debía haber autos en los dos carriles (%d de ida, %d de vuelta)" % [same, oncoming])

	print("PASS  ruta: %.0f m (%.1f s a %.0f m/s), %d horquillas, %d curvas abiertas, pendientes %.0f %%..%.0f %%, castillo visible %.0f m, %d casas, sin paso elevado" % [
		road.length, seconds, RouteBuilder.NORMAL_SPEED, tight, open, min_grade * 100.0, max_grade * 100.0, seen_meters, houses.instance_count])
	taxi.queue_free()
	get_tree().quit(0)


func live_start(taxi: Node) -> Vector3:
	return taxi.road.position_at(RouteBuilder.PIT_START)


func _fail(reason: String) -> void:
	print("FAIL  ruta: ", reason)
	get_tree().quit(1)
