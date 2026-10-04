extends Node
## Capturas de pantalla para revisar el aspecto sin abrir el editor (requiere ventana, NO headless).
## Ejecutar:  Godot --path . [--fixed-fps 60 --disable-vsync] res://dev/Shots.tscn -- --shot=<nombre> --out=<carpeta>
## Nombres: terminal, subtitles, call, stakes, zoom, paragsha, intro, arrival, drive, route, sala, loading, credits,
##          dawn_<VERDADERO|PAZFRIA|APAGADA|ORGULLO>, worth, walk, signs

const TaxiBot := preload("res://tests/taxi_bot.gd")

var _out := "res://_shots"
var _bot: RefCounted
var _bot_car: Node3D


func _ready() -> void:
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	GameFlow.loading_seconds = 100.0
	match shot.split("_")[0]:
		"terminal": await _shot_terminal(shot)
		"subtitles": await _shot_subtitles(shot)
		"call": await _shot_call(shot)
		"stakes": await _shot_stakes(shot)
		"zoom": await _shot_zoom(shot)
		"paragsha": await _shot_paragsha(shot)
		"intro": await _shot_intro(shot)
		"arrival": await _shot_arrival(shot)
		"drive": await _shot_drive(shot)
		"route": await _shot_route(shot)
		"sala": await _shot_sala(shot)
		"walk": await _shot_walk(shot)
		"signs": await _shot_signs(shot)
		"loading": await _shot_loading(shot)
		"cartel": await _shot_loading_title(shot)
		"credits": await _shot_credits(shot)
		"dawn": await _shot_dawn(shot)
		"worth": await _shot_worth(shot)
		_: push_error("captura desconocida: " + shot)
	get_tree().quit()


func _snap(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [_out, name])
	print("captura ", name)


## Espera a que `condition` sea verdadera (o a que pasen `timeout` segundos).
func _until(condition: Callable, timeout: float) -> void:
	var waited := 0.0
	while not condition.call() and waited < timeout:
		await get_tree().process_frame
		waited += get_process_delta_time()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Pone el nivel como escena actual (así GameFlow se comporta como en el juego).
func _load_scene(path: String) -> Node:
	var level: Node = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(level)  # la raíz está ocupada preparando a sus hijos
	await get_tree().process_frame
	get_tree().current_scene = level
	await _wait(0.6)
	return level


func _load_level(path: String) -> Node:
	var level := await _load_scene(path)
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	GameFlow.set_hud_visible(true)
	return level


func _place_player(level: Node, pos: Vector3, yaw := 0.0) -> void:
	var player: Node3D = level.get_node("Player")
	player.global_position = pos
	player.get_node("CameraYaw").rotation.y = yaw


func _test_images(dir: String, names: Array) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var colors := [Color(0.8, 0.35, 0.1), Color(0.1, 0.45, 0.7), Color(0.3, 0.6, 0.25)]
	for i in names.size():
		var image := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
		for y in 720:
			var shade := 0.25 + 0.75 * (1.0 - y / 720.0)
			var color: Color = colors[i % colors.size()] * shade
			color.a = 1.0
			image.fill_rect(Rect2i(0, y, 1280, 1), color)
		image.save_png("%s/%s.png" % [dir, names[i]])


func _shot_terminal(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-3, 0.1, 30))
	await _wait(0.8)
	await _snap("terminal_quiosco")
	_place_player(level, Vector3(-8, 0.1, 25))
	await _wait(0.8)
	await _snap("terminal_afiche")
	_place_player(level, Vector3(0, 0.1, 33))
	await _wait(0.8)
	await _snap("terminal_inicio")


func _shot_subtitles(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(6, 0.1, 31))
	DialogueManager.play_node("TERM_ANTICUCHERA")
	await _wait(1.2)
	await _snap("subtitulo_retrato")
	DialogueManager.stop_dialogue()
	_place_player(level, Vector3(0, 0.1, 12))
	DialogueManager.play_node("TERM_JALADORES")
	await _wait(2.5)
	await _snap("vision_traduccion")


func _shot_call(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(0, 0.1, 33))
	DialogueManager.play_node("INTRO_LLAMADA_LUCIA")
	await _wait(1.0)
	await _snap("llamada_timbre")
	await _wait(4.5)
	await _snap("llamada_conectada")


func _shot_zoom(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-3, 0.1, 27))
	DialogueManager.play_node("TERM_QUIOSCO")
	await _wait(1.2)
	await _snap("zoom_quiosco")


func _shot_paragsha(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 0.1, 38))
	await _wait(0.8)
	await _snap("paragsha_inicio")
	_place_player(level, Vector3(0, 0.1, 21))
	await _wait(0.8)
	await _snap("paragsha_multitud")


## La intro completa: negro, textos, bus, radio, llamada, llegada.
func _shot_intro(_shot: String) -> void:
	var level := await _load_scene("res://scenes/Intro.tscn")
	# los instantes dependen de Content/Data/intro_timings.tres; estos valen para los tiempos por defecto
	var schedule := [[1.2, "intro_a_texto1"], [3.0, "intro_b_texto2"], [6.0, "intro_c_texto3"], [11.0, "intro_d_texto4"],
		[19.0, "intro_e_fundido_bus"], [24.0, "intro_f_radio"], [34.0, "intro_g_llamada"], [48.0, "intro_h_llegada"]]
	var elapsed := 0.0
	for item: Array in schedule:
		await _wait(float(item[0]) - elapsed)
		elapsed = float(item[0])
		await _snap(str(item[1]))
	level.skip()


## La llegada al terminal: Nash baja del bus y aparece el título.
func _shot_arrival(_shot: String) -> void:
	GameFlow.arrival_pending = true
	await _load_scene("res://scenes/Terminal.tscn")
	await _wait(0.3)
	await _snap("llegada_a_puerta")
	await _wait(2.0)
	await _snap("llegada_b_camina")
	await _wait(2.8)
	await _snap("llegada_c_titulo")
	await _wait(3.5)
	await _snap("llegada_d_control")


## Maneja la ruta entera con el piloto automático de las pruebas y saca fotos en puntos clave.
func _shot_drive(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _wait(1.0)
	await _snap("taxi_a_agarrese")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	_bot = TaxiBot.new()
	_bot_car = taxi.get_node("DriveTaxi")
	var marks := [[24.0, "taxi_b_salida"], [taxi.castle_trigger_s + 18.0, "taxi_c_castillo"], [140.0, "taxi_d_horquilla"],
		[200.0, "taxi_e_cresta"], [262.0, "taxi_f_bajada"], [taxi.brake_start_s() + 10.0, "taxi_g_frenando"]]
	for mark: Array in marks:
		await _until(func() -> bool: return _bot_car.s >= float(mark[0]) or taxi.mode == taxi.Mode.ARRIVED, 40.0)
		await _snap(str(mark[1]))
	await _until(func() -> bool: return taxi.mode == taxi.Mode.ARRIVED, 20.0)
	_bot.release()
	_bot = null
	await _wait(1.5)
	await _snap("taxi_h_garita")


func _physics_process(_delta: float) -> void:
	if _bot != null and _bot_car != null and _bot_car.controllable:
		_bot.step(_bot_car)


## Vista de pájaro de la ruta (sin niebla) para revisar el trazado, las laderas, las casas y el castillo.
func _shot_route(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	var env: Environment = taxi.get_node("WorldEnvironment").environment
	env.fog_enabled = false
	env.ambient_light_energy = 2.2
	taxi.get_node("Rain").visible = false
	var cam := Camera3D.new()
	taxi.add_child(cam)
	cam.fov = 60.0
	cam.position = Vector3(-86.0, 420.0, -120.0)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	cam.make_current()
	await _wait(1.0)
	await _snap("ruta_a_cenital")
	cam.position = Vector3(120.0, 90.0, 40.0)
	cam.look_at(Vector3(-90.0, 0.0, -150.0))
	cam.fov = 70.0
	await _wait(0.5)
	await _snap("ruta_b_lateral")


## La sala: plano abierto y plano del ventanal con la protesta.
func _shot_sala(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _wait(3.5)
	await _snap("sala_a_abierto")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_D1")
	await _wait(3.0)
	await _snap("sala_b_ventanal_apuestas")
	await _wait(2.5)
	await _snap("sala_c_ventanal_opciones")


## El final verdadero: tras las líneas, Nash se aleja bajo la lluvia entre los mineros.
func _shot_walk(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("END_VERDADERO")
	await _until(func() -> bool: return level.walking_away, 40.0)
	await _wait(1.6)
	await _snap("final_a_sale")
	await _wait(3.0)
	await _snap("final_b_camina")
	await _wait(3.2)
	await _snap("final_c_lejos")


## Los carteles hechos a mano: al llegar a la garita (de cerca) y por el ventanal de la sala.
func _shot_signs(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 0.1, 37), 0.0)
	await _wait(0.8)
	await _snap("carteles_a_garita")
	_place_player(level, Vector3(0, 0.1, 29), 0.0)
	await _wait(0.8)
	await _snap("carteles_b_cerca")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_D1")
	await _wait(6.5)
	await _snap("carteles_c_ventanal")


func _shot_loading(_shot: String) -> void:
	var dir := "user://shots_loading"
	_test_images(dir, ["taxi", "paragsha"])
	GameFlow.loading_dir = dir
	GameFlow.loading_seconds = 6.0
	GameFlow.fade_seconds = 0.3
	await _load_scene("res://scenes/Terminal.tscn")
	GameFlow.set_state(GameFlow.State.TAXI)
	await _wait(2.0)
	await _snap("carga_con_imagen")


## La pantalla de carga sin imágenes: el cartel de la llegada a la empresa.
func _shot_loading_title(_shot: String) -> void:
	DirAccess.make_dir_recursive_absolute("user://shots_no_loading")
	GameFlow.loading_dir = "user://shots_no_loading"
	GameFlow.loading_seconds = 6.0
	GameFlow.fade_seconds = 0.3
	await _load_scene("res://scenes/Taxi.tscn")
	DialogueManager.stop_dialogue()
	GameFlow.set_state(GameFlow.State.PARAGSHA)
	await _wait(2.0)
	await _snap("carga_cartel_empresa")


func _shot_credits(_shot: String) -> void:
	var dir := "user://shots_credits"
	_test_images(dir, ["01_a", "02_b", "03_c"])
	var credits: Node = GameFlow.get_node("Credits")
	credits.images_dir = dir
	await _load_scene("res://scenes/Dawn.tscn")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("CREDITS")
	await _wait(2.5)
	await _snap("creditos_a_imagen1")
	await _wait(4.5)
	await _snap("creditos_b_imagen2")
	await _wait(14.5)  # 3 imágenes de (4 + 2 × 1) s y luego la tarjeta
	await _snap("creditos_c_tarjeta")


func _shot_stakes(_shot: String) -> void:
	await _shot_sala(_shot)


func _shot_dawn(shot: String) -> void:
	ConsequenceManager.ending = "END_" + shot.get_slice("_", 1)
	await _load_scene("res://scenes/Dawn.tscn")
	await _wait(2.0)
	await _snap(shot + "_a")
	await _wait(6.0)
	await _snap(shot + "_b")
	await _wait(7.0)
	await _snap(shot + "_c")


func _shot_worth(_shot: String) -> void:
	ConsequenceManager.ending = "END_PAZFRIA"
	await _load_scene("res://scenes/Dawn.tscn")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("PASCO_PAZFRIA")
	await _wait(10.0)
	await _snap("portada_periodico")
	await _wait(6.0)
	await _snap("valio_la_pena")
