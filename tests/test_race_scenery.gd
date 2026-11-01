extends Node
## El escenario de "VUELTA AL TAJO": el tajo del viaje en taxi (PitSite en modo independiente) en el centro del circuito, el pueblo en los cerros con
## sus luces y calles, el Castillo de Lourdes sobre su loma, los postes de alumbrado, y el tráfico que da vueltas por la derecha sin estorbar la línea
## de carrera (que va por la izquierda) ni alcanzar al rival.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestRaceScenery.tscn -- --no-voice      Código de salida: 0 = PASS, 1 = FAIL.

const RaceTrack := preload("res://scripts/race/race_track.gd")


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	await get_tree().process_frame  # (la raíz aún está armando sus hijos)
	var level: Node = (load("res://scenes/Race.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. El tajo: el de la ruta del taxi, en el centro, con su roca, sus luces y la rampa de acarreo
	var pit := level.get_node_or_null("Pit")
	if pit == null or not bool(pit.get("standalone")):
		return _fail("faltaba el tajo (PitSite en modo independiente)")
	if pit.get_node_or_null("PitMesh") == null or pit.get_node_or_null("HaulRoad") == null or pit.get_node_or_null("BenchLights") == null:
		return _fail("al tajo le falta su pozo, su rampa o las luces de los bancos")
	if int(pit.floodlight_count) < 4 or int(pit.bench_light_count) < 30:
		return _fail("el tajo debía tener torres de focos y luces en los bancos (%d / %d)" % [pit.floodlight_count, pit.bench_light_count])
	var pit_aabb := (pit.get_node("PitMesh") as MeshInstance3D).get_aabb()
	if pit_aabb.size.y < 60.0:
		return _fail("el tajo debía ser un pozo hondo (%.0f m)" % pit_aabb.size.y)
	# el pozo no se come la calle (ni el cerco, a 4.7 m del eje), pero la calle lo BORDEA: el cerco queda a menos de 14 m del borde en todo el anillo
	for i in 360:
		var t := TAU * float(i) / 360.0
		var road := RaceTrack.road_radius(t)
		var rim := RaceTrack.rim_radius(t) * 1.03  # el borde del pozo ondula un 3 %
		if rim > road - 4.7 - 2.0:
			return _fail("el borde del tajo (%.0f m) tocaba la pista a %d° (calle a %.0f m)" % [rim, i, road])
		if road - 4.7 - rim > 14.0:
			return _fail("la calle debía bordear el tajo, pero a %d° el cerco queda a %.0f m de su borde" % [i, road - 4.7 - rim])

	# 2. El pueblo, el castillo y el alumbrado
	var town := level.get_node_or_null("Backdrop/DistantTown")
	if town == null or int(town.houses_built) < 800 or int(town.windows_built) < 800 or int(town.lamps_built) < 150:
		return _fail("el pueblo de los cerros debía tener casas, ventanas y faroles (%s)" % [[town.houses_built, town.windows_built, town.lamps_built] if town != null else "sin pueblo"])
	var castle := level.get_node_or_null("Backdrop/CastilloDeLourdes") as Node3D
	if castle == null:
		return _fail("faltaba el Castillo de Lourdes")
	var ground := RaceTrack.terrain_height(RaceTrack.CASTLE_XZ.x, RaceTrack.CASTLE_XZ.y)
	if absf(castle.global_position.y - ground) > 0.5 or castle.global_position.y < 20.0:
		return _fail("el castillo debía apoyar sobre su loma (y=%.1f, terreno %.1f)" % [castle.global_position.y, ground])
	var scenery := level.get_node_or_null("Scenery")
	if scenery == null or int(scenery.lamps_built) < 12:
		return _fail("faltaban los postes de alumbrado de la pista")
	if int(scenery.billboards_built) != 2:
		return _fail("debía haber dos carteles de Cuida tu mundo (%d)" % int(scenery.billboards_built))
	for index in 2:
		var board := scenery.get_node_or_null("Billboard%d" % index) as Node3D
		if board == null or board.get_child_count() != 4:
			return _fail("al cartel %d le faltaba la valla, la imagen o los postes" % index)
		var boundary: Vector3 = board.global_position - level.track.position_at_loop(float(scenery.BILLBOARD_AT[index]) * level.track.loop_length)
		if boundary.length() < 8.0 or boundary.length() > 20.0:
			return _fail("el cartel %d debía estar a unos 13 m de la calle (%.1f)" % [index, boundary.length()])
	# el terreno: llano entre el tajo y la calle, la ladera pegada a la calle del lado del cerro y los cerros al fondo
	var road_r := RaceTrack.road_radius(0.0)
	var road_y := RaceTrack.road_height(0.0)
	if absf(RaceTrack.terrain_height(road_r - 6.0, 0.0) - (road_y - 0.45)) > 0.1:
		return _fail("el terreno entre el tajo y la calle debía ser llano, 45 cm bajo la calzada")
	if RaceTrack.terrain_height(road_r + 30.0, 0.0) - road_y < 7.0 or RaceTrack.terrain_height(0.0, 200.0) < 2.0:
		return _fail("el terreno debía subir del lado del cerro (la ladera de la avenida) y hacia los cerros del fondo")
	# lo que rodea la calle es el del viaje en taxi: veredas, cerco de malla, muros de revoque, postes con cables, árboles, casas y torres de alta tensión
	var dressing := level.get_node_or_null("Dressing")
	if dressing == null:
		return _fail("faltaba el entorno de la calle (Dressing)")
	for piece: String in ["Sidewalks", "FencePosts", "FenceMesh", "HillWallA", "HillWallB", "HillPosts", "Poles", "TreeTrunks", "TreeCrowns", "Houses", "Windows"]:
		if int(dressing.counts.get(piece, 0)) < 8:
			return _fail("al entorno de la calle le falta %s (%d)" % [piece, int(dressing.counts.get(piece, 0))])
	if int(dressing.counts.get("Posters", 0)) < 6 or int(dressing.counts.get("Posters", 0)) > 24:
		return _fail("debía haber uno que otro afiche chicha en el muro del cerro, no una pared tapizada (%d)" % int(dressing.counts.get("Posters", 0)))
	if int(dressing.counts.get("Pylons", 0)) < 2:
		return _fail("faltaban las torres de alta tensión del fondo")

	# 3. El tráfico: quince vehículos por la derecha, a la velocidad del rival, lejos unos de otros y del rival
	var traffic := get_tree().get_nodes_in_group("race_traffic")
	if traffic.size() < 12:
		return _fail("debía haber al menos 12 vehículos de tráfico (%d)" % traffic.size())
	level.apply_vehicle("taxi")
	level._reset_race()
	await get_tree().physics_frame
	for vehicle: Node3D in traffic:
		if vehicle.visible:
			return _fail("%s no debía verse en la selección (el auto se ve solo)" % vehicle.name)
	level.set_phase(level.Phase.COUNTDOWN)
	var starts: Array[float] = []
	for vehicle: Node3D in traffic:
		if not vehicle.visible:
			return _fail("%s debía verse al volver a la parrilla" % vehicle.name)
		if vehicle.get_node_or_null("Body") == null or str(vehicle.get_meta("kind", "")) == "":
			return _fail("%s necesita su Body y su `kind` para chocar con el auto del jugador" % vehicle.name)
		if float(vehicle.d) < 1.5:
			return _fail("%s iba por el carril de la línea de carrera (d=%.1f)" % [vehicle.name, vehicle.d])
		starts.append(float(vehicle.lap_s))
	starts.sort()
	for i in starts.size():
		var gap := fposmod(starts[(i + 1) % starts.size()] - starts[i], level.track.loop_length)
		if gap < 30.0:
			return _fail("dos vehículos de tráfico quedaron a %.0f m uno del otro" % gap)
	var rival_loop := fposmod(float(level.RIVAL_S) - RaceTrack.START_OFFSET, level.track.loop_length)
	for lap_s in starts:
		var apart := absf(fposmod(lap_s - rival_loop + level.track.loop_length * 0.5, level.track.loop_length) - level.track.loop_length * 0.5)
		if apart < 45.0:
			return _fail("un vehículo de tráfico arranca a %.0f m del rival" % apart)
	level.begin_countdown()
	while level.phase != level.Phase.RACING:
		await get_tree().physics_frame
	var before: float = traffic[0].lap_s
	for i in 120:
		await get_tree().physics_frame
	var moved := fposmod(float(traffic[0].lap_s) - before, level.track.loop_length)
	if absf(moved - 19.0 * 2.0) > 3.0:
		return _fail("el tráfico debía recorrer ~38 m en 2 s a 19 m/s (%.1f)" % moved)
	if absf(float(traffic[0].current_speed) - 19.0) > 0.01:
		return _fail("el tráfico debía llevar la velocidad del rival (%s)" % traffic[0].current_speed)
	# si un vehículo del tráfico lo embiste por detrás, el choque suena y abolla UNA vez (no cada 0.45 s mientras lo empuja)
	var rammer: Node3D = traffic[1]
	level.car.s = float(rammer.lap_s) + RaceTrack.START_OFFSET + 4.5
	level.car.d = float(rammer.d)
	level.car.speed = 0.0
	level.car.controllable = false
	var crashes := [0]
	level.car.crashed.connect(func(_strength: float, _point: Vector3) -> void: crashes[0] += 1)
	for i in 240:  # (se lo vuelve a poner delante cada paso: así el vehículo lo "arrastra" y el contacto no se corta)
		level.car.s = float(rammer.lap_s) + RaceTrack.START_OFFSET + 4.2
		level.car.d = float(rammer.d)
		level.car.speed = 0.0
		await get_tree().physics_frame
	print("  embestida: %d choque(s), velocidad del auto %.1f, mascara %d" % [crashes[0], level.car.speed, level.car.get_node("Hitbox").collision_mask])
	if crashes[0] != 1:
		return _fail("el golpe por detrás debía sonar una sola vez, sonó %d veces" % crashes[0])
	# se ve sobre la calle (no flota ni se hunde) y en su carril
	for vehicle: Node3D in traffic:
		var on_road: Vector3 = level.track.position_at_loop(float(vehicle.lap_s))
		if absf(vehicle.global_position.y - on_road.y) > 1.2 or Vector2(vehicle.global_position.x - on_road.x, vehicle.global_position.z - on_road.z).length() > 3.2:
			return _fail("%s no está sobre la calle (%s vs %s)" % [vehicle.name, vehicle.global_position, on_road])
	print("PASS  escenario de VUELTA AL TAJO: tajo del taxi en el centro, %d casas y %d faroles en los cerros, castillo sobre su loma, %d postes y %d vehículos de tráfico por la derecha" % [
			town.houses_built, town.lamps_built, scenery.lamps_built, traffic.size()])
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("FAIL  " + reason)
	print("FAIL  " + reason)
	get_tree().quit(1)
