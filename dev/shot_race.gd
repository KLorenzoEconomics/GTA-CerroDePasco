extends Node
## Capturas y medidas de VUELTA AL TAJO con ventana real (NO headless): selección de vehículo, cuenta regresiva, carrera, resultado, menú y
## una medición de fotogramas / llamadas de dibujo / triángulos en plena carrera.
## Ejecutar:  Godot --path . --resolution 1280x720 res://dev/ShotRace.tscn -- --out=<carpeta> [--vehicle=bus]

const TaxiBot := preload("res://tests/taxi_bot.gd")
const RaceSave := preload("res://scripts/race/race_save.gd")

var _out := "res://_shots"


func _ready() -> void:
	var vehicle := "taxi"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--vehicle="):
			vehicle = arg.get_slice("=", 1)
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
	level.begin_countdown()
	await _frames(70)
	_shot("2_countdown")
	while level.phase == level.Phase.COUNTDOWN:
		await get_tree().physics_frame
	var bot: RefCounted = TaxiBot.new()
	bot.cruise_speed = float(level.VEHICLES[vehicle]["max"]) - 0.5
	bot.lane_d = -1.8
	bot.cornering = 0.75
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


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _shot(name: String) -> void:
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/race_%s.png" % [_out, name])
