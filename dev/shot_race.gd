extends Node
## Capturas y medidas de VUELTA AL TAJO con ventana real (NO headless): selección de vehículo, cuenta regresiva, carrera, resultado, menú y
## una medición de fotogramas / llamadas de dibujo / triángulos en plena carrera.
## Ejecutar:  Godot --path . --resolution 1280x720 res://dev/ShotRace.tscn -- --out=<carpeta> [--vehicle=bus] [--early]
## --seats: cada piloto en cada vehículo, de costado y bien iluminado (para ver que quepa: pies dentro, cabeza bajo el techo).
## --early: solo los primeros segundos tras la largada (una captura cada 0.7 s, con el desgaste y los emisores de humo en la consola).

const TaxiBot := preload("res://tests/taxi_bot.gd")
const RaceSave := preload("res://scripts/race/race_save.gd")

var _out := "res://_shots"


func _ready() -> void:
	var vehicle := "taxi"
	var early := false
	var seats := false
	var billboard := false
	var posters := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--vehicle="):
			vehicle = arg.get_slice("=", 1)
		elif arg == "--early":
			early = true
		elif arg == "--seats":
			seats = true
		elif arg == "--billboard":
			billboard = true
		elif arg == "--posters":
			posters = true
	DirAccess.make_dir_recursive_absolute(_out)
	RaceSave.path = "user://shot_race_progress.cfg"
	RaceSave.dev_unlocked = true
	GameFlow.loading_seconds = 0.1
	var level: Node = (load("res://scenes/Race.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(level)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().current_scene = level
	level.apply_vehicle(vehicle)
	level._reset_race()
	await _frames(40)
	_shot("1_select")
	if posters:
		await _poster_shots(level)
		get_tree().quit()
		return
	if billboard:
		await _billboard_shots(level)
		get_tree().quit()
		return
	if seats:
		await _seat_shots(level)
		get_tree().quit()
		return
	level.begin_countdown()
	await _frames(70)
	_shot("2_countdown")
	while level.phase == level.Phase.COUNTDOWN:
		await get_tree().physics_frame
	var bot: RefCounted = TaxiBot.new()
	bot.cruise_speed = float(level.VEHICLES[vehicle]["max"]) - 0.5
	bot.lane_d = -1.8
	bot.cornering = 0.75
	if early:
		await _early_start(level, bot)
		get_tree().quit()
		return
	var shots := 0
	var fps_samples: Array[float] = []
	var elapsed := 0.0
	while level.phase != level.Phase.FINISHED and elapsed < 150.0:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		bot.step(level.car)
		if level.phase == level.Phase.RACING and int(elapsed * 60.0) % 600 == 0:
			var f := Engine.get_frames_per_second()
			fps_samples.append(f)
		if shots < 4 and elapsed > 6.0 + shots * 11.0:
			_shot("3_race_%d" % shots)
			shots += 1
	bot.release()
	var info := "draw calls %d, primitivas %d, objetos %d" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)]
	print("RACE fps (muestras) ", fps_samples, " · ", info)
	await _frames(90)
	_shot("4_result")
	print("RACE resultado: ", level.result)
	get_tree().quit()


## Los afiches chicha del muro: el primero de cada diseño, de cerca (3 m) y como se ve al pasar (10 m, algo de lado).
func _poster_shots(level: Node) -> void:
	level.ui.visible = false
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	cam.fov = 62.0
	cam.make_current()
	for design in range(1, 6):
		var node := level.get_node_or_null("Dressing/Poster%d" % design) as MultiMeshInstance3D
		if node == null:
			continue
		var t: Transform3D = node.multimesh.get_instance_transform(0)
		var normal := t.basis.z.normalized()
		for dist in [3.0, 10.0]:
			cam.global_position = t.origin + normal * dist + t.basis.x.normalized() * dist * 0.35 + Vector3(0, 0.3, 0)
			cam.look_at(t.origin, Vector3.UP)
			await _frames(6)
			_shot("poster_%d_%d" % [design, int(dist)])
	print("AFICHES ", level.get_node("Dressing").counts.get("Posters", 0))


## Los carteles del circuito vistos desde la calle, como los ve el piloto (80, 45 y 20 m antes), y de cerca.
func _billboard_shots(level: Node) -> void:
	level.ui.visible = false
	var track: RefCounted = level.track
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	cam.fov = 62.0
	cam.make_current()
	for index in level.get_node("Scenery").billboards_built:
		var dist: float = float(level.get_node("Scenery").BILLBOARD_AT[index]) * track.loop_length
		for back in [80.0, 45.0, 20.0]:
			var p: Vector3 = track.position_at_loop(dist - back)
			var ahead: Vector3 = track.position_at_loop(dist - back + 12.0)
			cam.global_position = p + Vector3(0, 1.6, 0)
			cam.look_at(ahead + Vector3(0, 2.2, 0), Vector3.UP)
			await _frames(6)
			_shot("billboard_%d_%d" % [index, int(back)])
		var board := level.get_node("Scenery/Billboard%d" % index) as Node3D
		cam.global_position = board.global_position + board.global_transform.basis.z * 13.0 + Vector3(0, -2.0, 0)
		cam.look_at(board.global_position, Vector3.UP)
		await _frames(6)
		_shot("billboard_%d_cerca" % index)


func _seat_shots(level: Node) -> void:
	level.ui.visible = false
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, -90, 0)
	light.light_energy = 2.5
	get_tree().root.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-60, 40, 0)
	get_tree().root.add_child(fill)
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	cam.fov = 30.0
	cam.make_current()
	for vehicle_id: String in level.ORDER:
		for who: String in level.DRIVER_ORDER:
			level.driver = who
			level.apply_vehicle(vehicle_id)
			level._driver.visible = true  # en la selección el piloto va oculto
			level._reset_race()
			await _frames(12)
			var seat: Vector3 = level.car.to_global(level.VEHICLES[vehicle_id]["seat"])
			level.get_node("Rival").visible = false
			var side: Vector3 = level.car.global_transform.basis.x  # del lado de la pista (a la izquierda está el muro)
			cam.global_position = seat + side * (6.0 + 2.0 * float(level.VEHICLES[vehicle_id]["cam"])) + Vector3(0, 0.15, 0)
			cam.look_at(seat + Vector3(0, 0.15, 0), Vector3.UP)
			await _frames(4)
			_shot("seat_%s_%s" % [vehicle_id, who])


## Los primeros segundos de la carrera con el acelerador a fondo: capturas y estado del humo (para ver si algo echa humo al arrancar).
func _early_start(level: Node, bot: RefCounted) -> void:
	var elapsed := 0.0
	var shots := 0
	while elapsed < 5.0:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		bot.step(level.car)
		if elapsed > 0.7 * (shots + 1) and shots < 7:
			var wear: float = level.car.damage.wear if level.car.damage != null else -1.0
			var emitters: Array[String] = []
			for node in level.car.find_children("*", "GPUParticles3D", true, false):
				if (node as GPUParticles3D).emitting:
					emitters.append(String(node.name))
			print("EARLY t=%.1f speed=%.1f wear=%.2f emitiendo=%s" % [elapsed, level.car.speed, wear, emitters])
			_shot("early_%d" % shots)
			shots += 1
	bot.release()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _shot(name: String) -> void:
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/race_%s.png" % [_out, name])
