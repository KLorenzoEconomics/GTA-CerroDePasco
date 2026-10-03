extends Node
## Capturas de pantalla para revisar el aspecto sin abrir el editor (requiere ventana, NO headless).
## Ejecutar:  Godot --path . res://dev/Shots.tscn -- --shot=<nombre> --out=<carpeta>
## Nombres: terminal, subtitles, call, stakes, zoom, drive, dawn_<VERDADERO|PAZFRIA|APAGADA|ORGULLO>, worth

var _out := "res://_shots"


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
		"paragsha": await _shot_paragsha(shot)
		"stakes": await _shot_stakes(shot)
		"zoom": await _shot_zoom(shot)
		"drive": await _shot_drive(shot)
		"taxidebug": await _shot_taxidebug(shot)
		"taxitop": await _shot_taxitop(shot)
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


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _load_level(path: String) -> Node:
	var level: Node = (load(path) as PackedScene).instantiate()
	add_child(level)
	await _wait(0.6)
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	GameFlow.set_hud_visible(true)
	return level


func _place_player(level: Node, pos: Vector3, yaw := 0.0) -> void:
	var player: Node3D = level.get_node("Player")
	player.global_position = pos
	player.get_node("CameraYaw").rotation.y = yaw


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
	DialogueManager.play_node("TERM_JALADORES")  # activa la Visión sola y muestra la traducción
	await _wait(2.5)
	await _snap("vision_traduccion")
	DialogueManager.play_node("TERM_TAXI")
	await _wait(5.5)
	await _snap("subtitulo_pensamiento")


func _shot_call(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(0, 0.1, 33))
	DialogueManager.play_node("INTRO_LLAMADA_LUCIA")
	await _wait(1.0)
	await _snap("llamada_timbre")
	await _wait(4.5)
	await _snap("llamada_conectada")


func _shot_stakes(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 12.2, -28))
	DialogueManager.play_node("SALA_D1")
	await _wait(1.6)
	await _snap("apuestas_panel")
	await _wait(2.4)
	await _snap("apuestas_con_opciones")
	DialogueManager.choose(2)
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_D2")
	await _wait(3.4)
	await _snap("apuestas_d2")


func _shot_zoom(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-3, 0.1, 27))
	DialogueManager.play_node("TERM_QUIOSCO")
	await _wait(1.2)
	await _snap("zoom_quiosco")


func _shot_drive(_shot: String) -> void:
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(taxi)
	await _wait(2.5)
	await _snap("taxi_automatico")
	DialogueManager.stop_dialogue()
	DialogueManager.node_event.emit("give_control", "TAXI_LLAMADA_WILMER")
	Input.action_press("move_forward")
	await _wait(4.0)
	await _snap("taxi_manejando")
	Input.action_press("move_left")
	await _wait(1.2)
	Input.action_release("move_left")
	await _wait(2.0)
	await _snap("taxi_trafico")
	Input.action_release("move_forward")


func _shot_dawn(shot: String) -> void:
	ConsequenceManager.ending = "END_" + shot.get_slice("_", 1)
	var dawn: Node = (load("res://scenes/Dawn.tscn") as PackedScene).instantiate()
	add_child(dawn)
	await _wait(2.5)
	await _snap(shot + "_a")
	await _wait(6.0)
	await _snap(shot + "_b")
	await _wait(7.0)
	await _snap(shot + "_c")


func _shot_worth(_shot: String) -> void:
	ConsequenceManager.ending = "END_PAZFRIA"
	var dawn: Node = (load("res://scenes/Dawn.tscn") as PackedScene).instantiate()
	add_child(dawn)
	await _wait(0.5)
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("PASCO_PAZFRIA")
	await _wait(10.0)  # lee las dos líneas del locutor y llega a la portada del periódico
	await _snap("portada_periodico")
	await _wait(6.0)
	await _snap("valio_la_pena")


func _shot_taxitop(_shot: String) -> void:
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(taxi)
	await _wait(1.0)
	var cam := Camera3D.new()
	cam.position = Vector3(6, 14, 24)
	cam.rotation_degrees = Vector3(-35, 8, 0)
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	await _wait(0.5)
	await _snap("taxi_cenital")
	cam.position = Vector3(-30, 6, -120)
	cam.rotation_degrees = Vector3(-12, -60, 0)
	await _wait(0.3)
	await _snap("taxi_lateral")


func _shot_taxidebug(_shot: String) -> void:
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(taxi)
	await _wait(2.5)
	DialogueManager.stop_dialogue()
	DialogueManager.node_event.emit("give_control", "TAXI_LLAMADA_WILMER")
	Input.action_press("move_forward")
	await _wait(3.0)
	var car: Node3D = taxi.get_node("DriveTaxi")
	var chase: Camera3D = taxi.get_node("ChaseCamera")
	print("car ", car.global_position, " visible=", car.visible, " cam ", chase.global_position, " fov ", chase.fov)
	var dbg := Camera3D.new()
	add_child(dbg)
	dbg.current = true
	dbg.global_position = car.global_position + Vector3(5, 4, 10)
	dbg.look_at(car.global_position + Vector3(0, 1, -5))
	await _wait(0.2)
	await _snap("taxi_debug_atras")
	Input.action_release("move_forward")


func _shot_paragsha(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 0.1, 38))
	await _wait(0.8)
	await _snap("paragsha_inicio")
	_place_player(level, Vector3(0, 0.1, 21))
	await _wait(0.8)
	await _snap("paragsha_multitud")
