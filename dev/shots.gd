extends Node
## Capturas de pantalla para revisar el aspecto sin abrir el editor (requiere ventana, NO headless).
## Ejecutar:  Godot --path . [--fixed-fps 60 --disable-vsync] res://dev/Shots.tscn -- --shot=<nombre> --out=<carpeta>
## Nombres: perf (fotogramas por segundo y triángulos de las escenas con los modelos), terminal, subtitles, call, stakes, zoom, paragsha, intro, arrival, drive, route, sala, loading, credits,
##          dawn_<VERDADERO|PAZFRIA|APAGADA|ORGULLO>, worth, walk, signs, wilmer (planos de los diálogos), thought
##          (pensamiento de Wilmer), late (reloj en rojo), chars (los cinco personajes animados en escena: Nash caminando y
##          corriendo, Wilmer apoyado y al volante, Lourdes, Valdivia y Lucía hablando), npcs (los tres cobradores y la
##          persecución en TERM_JALADORES, y los peatones del patio, de la avenida y del tramo urbano del taxi)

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
		"hud": await _shot_hud(shot)
		"stakes": await _shot_stakes(shot)
		"zoom": await _shot_zoom(shot)
		"paragsha": await _shot_paragsha(shot)
		"intro": await _shot_intro(shot)
		"arrival": await _shot_arrival(shot)
		"drive": await _shot_drive(shot)
		"route": await _shot_route(shot)
		"pit": await _shot_pit(shot)
		"lobby": await _shot_lobby(shot)
		"sala": await _shot_sala(shot)
		"walk": await _shot_walk(shot)
		"signs": await _shot_signs(shot)
		"loading": await _shot_loading(shot)
		"cartel": await _shot_loading_title(shot)
		"credits": await _shot_credits(shot)
		"boot": await _shot_boot(shot)
		"menu": await _shot_menu(shot)
		"dawn": await _shot_dawn(shot)
		"worth": await _shot_worth(shot)
		"wilmer": await _shot_wilmer(shot)
		"thought": await _shot_thought(shot)
		"late": await _shot_late(shot)
		"chars": await _shot_chars(shot)
		"npcs": await _shot_npcs(shot)
		"perf": await _shot_perf(shot)
		"salafocus": await _shot_salafocus(shot)
		"feet": await _shot_feet(shot)
		"glass": await _shot_glass(shot)
		"tajo": await _shot_tajo(shot)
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
	# Vistas desde el jugador (cámara de juego)
	for view: Array in [
		["terminal_inicio", Vector3(-3.5, 0.1, 12.5), 0.0],  # centro-sur, mirando al norte
		["terminal_arco", Vector3(-20, 0.1, 26), PI],  # hacia el arco azul y la avenida
				["terminal_quiosco", Vector3(-12, 0.1, 10), PI / 2.0],
		["terminal_anticuchera", Vector3(-22, 0.1, -10), 0.0],
		["terminal_este", Vector3(10, 0.1, 5), -PI / 2.0],
	]:
		_place_player(level, view[1], view[2])
		await _wait(0.8)
		await _snap(view[0])
	# Vistas de cámara libre: de pájaro, la avenida desde enfrente y el pasaje de carpas
	for view: Array in [
		["terminal_aereo", Vector3(0, 95, 70), Vector3(0, 0, 8), 60.0],
		["terminal_croquis", Vector3(0, 150, 18), Vector3(0, 0, 14), 52.0],
		["terminal_arco_de_frente", Vector3(-20, 3.0, 68), Vector3(-20, 4.5, 39), 60.0],
		["terminal_wilmer", Vector3(-29.5, 1.6, 43.8), Vector3(-33.5, 1.4, 47.0), 62.0],
		["terminal_taxi", Vector3(-20, 2.0, 56), Vector3(-33.5, 1.4, 48), 58.0],
		["terminal_avenida", Vector3(-45, 4.0, 62), Vector3(-8, 2.5, 50), 70.0],
		["terminal_pasaje", Vector3(-1, 2.2, -30), Vector3(-1, 3.0, -70), 62.0],
	]:
		var cam := Camera3D.new()
		level.add_child(cam)
		cam.global_position = view[1]
		cam.look_at(view[2], Vector3.UP)
		cam.fov = view[3]
		cam.make_current()
		await _wait(0.4)
		await _snap(view[0])
		cam.queue_free()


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


## HUD de la hoja de estilo: aviso de memoria, termómetro alto y el indicador de saltar con el anillo a medias.
func _shot_hud(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(0, 0.1, 33))
	ConsequenceManager.memory_notice.emit("Lucía recordará esto.")
	GameFlow.skip_progress.emit(0.6)
	await _wait(0.8)
	await _snap("hud_memoria_saltar")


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
	var schedule := [[2.0, "intro_a_texto1"], [9.0, "intro_c_texto3"], [15.5, "intro_d_rostro"], [19.6, "intro_e_frontal"],
		[23.4, "intro_f_ventana"], [27.2, "intro_g_perfil"], [31.5, "intro_h_rostro2"], [44.0, "intro_i_llegada"]]
	var elapsed := 0.0
	for item: Array in schedule:
		await _wait(float(item[0]) - elapsed)
		elapsed = float(item[0])
		await _snap(str(item[1]))
	level.skip()


## La llegada al terminal (estilo Resident Evil 4): el auto negro entra, Nash baja, el auto se va y aparece el título.
func _shot_arrival(_shot: String) -> void:
	GameFlow.arrival_pending = true
	await _load_scene("res://scenes/Terminal.tscn")
	var schedule := [[0.6, "llegada_a_auto_entra"], [3.4, "llegada_b_frena"], [5.8, "llegada_c_puerta"], [7.4, "llegada_d_nash_baja"],
		[10.0, "llegada_e_auto_se_va"], [13.0, "llegada_f_titulo"], [17.0, "llegada_g_control"]]
	var elapsed := 0.0
	for item: Array in schedule:
		await _wait(float(item[0]) - elapsed)
		elapsed = float(item[0])
		await _snap(str(item[1]))


## Wilmer apoyado en su taxi y los planos cerrados de la conversación (TERM_TAXI): Nash, el pensamiento de Wilmer, Wilmer.
func _shot_wilmer(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(0.0, 0.1, -26.0), 0.0)
	await _wait(1.0)
	await _snap("wilmer_a_apoyado")
	DialogueManager.play_node("TERM_TAXI")
	for item: Array in [[1.2, "wilmer_b_nash"], [3.6, "wilmer_c_pensamiento"], [8.5, "wilmer_d_habla"], [13.5, "wilmer_e_nash"]]:
		await _wait(float(item[0]) - (0.0 if item[1] == "wilmer_b_nash" else _last_t))
		_last_t = float(item[0])
		await _snap(str(item[1]))


## El pensamiento de Wilmer (cursiva, otro color, "piensa") frente a una frase dicha.
func _shot_thought(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(0.0, 0.1, -26.0), 0.0)
	DialogueManager.play_node("TERM_TAXI")
	await _wait(3.4)
	await _snap("pensamiento")
	DialogueManager.skip_line()
	await _wait(1.0)
	await _snap("habla")


## El reloj en rojo y Wilmer apurando (se arranca a las 10:22 p.m.).
func _shot_late(_shot: String) -> void:
	MissionClock.set_minutes(22.0 * 60.0 + 22.0)
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	Input.action_press("move_forward")
	await _wait(4.5)
	await _snap("reloj_rojo_apura")
	Input.action_release("move_forward")


var _last_t := 0.0


## Maneja la ruta entera con el piloto automático de las pruebas y saca fotos en puntos clave.
func _shot_drive(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _wait(1.0)
	await _snap("taxi_a_agarrese")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	_bot = TaxiBot.new()
	_bot_car = taxi.get_node("DriveTaxi")
	var marks := [[22.0, "taxi_b_urbano"], [50.0, "taxi_c_urbano_comercios"], [92.0, "taxi_d_tajo_borde"], [118.0, "taxi_e_tajo_arco"],
		[158.0, "taxi_f_horquilla"], [205.0, "taxi_g_cresta"], [258.0, "taxi_h_avenida"], [304.0, "taxi_i_semaforo"],
		[taxi.brake_start_s() + 10.0, "taxi_j_frenando"]]
	for mark: Array in marks:
		await _until(func() -> bool: return _bot_car.s >= float(mark[0]) or taxi.mode == taxi.Mode.ARRIVED, 40.0)
		await _snap(str(mark[1]))
	await _until(func() -> bool: return taxi.mode == taxi.Mode.ARRIVED, 20.0)
	_bot.release()
	_bot = null
	await _wait(1.5)
	await _snap("taxi_k_garita")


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


## El tajo visto desde la calle (cámara a la altura de los ojos del conductor, mirando hacia el pozo) y desde lo alto.
func _shot_pit(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	DialogueManager.stop_dialogue()
	var pit: Node3D = taxi.get_node("PitSite")
	var cam := Camera3D.new()
	taxi.add_child(cam)
	cam.fov = 80.0
	cam.make_current()
	var views := [[84.0, 0.0, "pit_a_borde"], [104.0, 35.0, "pit_b_arco"], [126.0, 55.0, "pit_c_pozo"], [160.0, 75.0, "pit_d_desde_arriba"],
		[196.0, 95.0, "pit_e_horquilla_alta"]]
	for view: Array in views:
		var p: Vector3 = taxi.road.position_at(float(view[0])) + Vector3(0, 2.4, 0)
		var yaw: float = taxi.road.yaw_at(float(view[0])) + deg_to_rad(float(view[1]))
		var look := p + Vector3(-sin(yaw), 0.0, -cos(yaw)) * 60.0 + Vector3(0, -12.0, 0)
		cam.position = p
		cam.look_at(look)
		await _wait(0.5)
		await _snap(str(view[2]))
	cam.position = pit.center + Vector3(0, 140, 90)
	cam.look_at(pit.center + Vector3(0, -20, 0))
	cam.fov = 70.0
	await _wait(0.4)
	await _snap("pit_f_cenital")


## El lobby de Cráter con una cámara libre: entrada, recepción y logo, maqueta, sala de espera, ascensores y Lourdes.
func _shot_lobby(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 0.1, 30), 0.0)
	var cam := Camera3D.new()
	level.add_child(cam)
	cam.fov = 70.0
	cam.make_current()
	var views := [
		[Vector3(0, 2.0, 12.0), Vector3(0, 1.8, -14.0), "lobby_a_entrada"],
		[Vector3(3.0, 1.8, 3.0), Vector3(-6.0, 1.7, -13.0), "lobby_b_recepcion_logo"],
		[Vector3(-1.0, 1.7, 4.5), Vector3(-8.4, 1.2, -3.0), "lobby_c_maqueta"],
		[Vector3(2.0, 1.8, -8.0), Vector3(8.5, 1.0, -2.5), "lobby_d_sillones"],
		[Vector3(1.0, 1.7, -3.5), Vector3(6.3, 1.7, -15.0), "lobby_e_ascensores"],
		[Vector3(-3.0, 1.8, -12.0), Vector3(2.0, 1.4, 4.0), "lobby_f_hacia_ventanal"],
		[Vector3(1.0, 1.8, 5.5), Vector3(1.9, 1.5, -2.2), "lobby_g_lourdes"],
	]
	for view: Array in views:
		cam.position = view[0]
		cam.look_at(view[1])
		await _wait(0.5)
		await _snap(str(view[2]))


## La sala: plano abierto y plano del ventanal con la protesta.
func _shot_sala(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	await _wait(1.2)
	await _snap("sala_a_abierto")  # plano abierto: Valdivia, Lourdes sentada y Nash; Lucía aún no entró
	DialogueManager.play_node("SALA_LUCIA")
	await _wait(0.6)
	DialogueManager.stop_dialogue()
	level._lucia_present()
	await _wait(1.2)
	await _snap("sala_a2_abierto_lucia")
	DialogueManager.play_node("SALA_D1")
	await _wait(3.0)
	await _snap("sala_b_ventanal_apuestas")
	await _wait(2.5)
	await _snap("sala_c_ventanal_opciones")


## El final verdadero completo: firma, Nash camina al ascensor, Lucía lo alcanza, última conversación, ascensor, lobby, plaza
## con el tajo encendiéndose, portada y cartel final.
func _shot_walk(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	level._lucia_present()
	DialogueManager.play_node("END_VERDADERO")
	await _wait(3.5)
	await _snap("final_a0_firma_camina")
	await _wait(3.0)
	await _snap("final_a_firma")
	await _until(func() -> bool: return level.ending_phase == "walk", 10.0)
	await _wait(2.2)
	await _snap("final_b_camina_lucia_alcanza")
	await _until(func() -> bool: return level.ending_phase == "chat", 15.0)
	await _wait(1.6)
	await _snap("final_c_lucia_habla")
	await _until(func() -> bool: return DialogueManager.current_node_id == "END_VERDADERO_ADIOS", 3.0)
	DialogueManager.skip_line()
	await _wait(1.2)
	await _snap("final_d_nash_habla")
	await _until(func() -> bool: return level.ending_phase == "elevator", 25.0)
	await _wait(2.0)
	await _snap("final_e_ascensor")
	await _until(func() -> bool: return level.ending_phase == "lobby", 25.0)
	await _wait(3.0)
	await _snap("final_f_lobby")
	await _wait(3.5)
	await _snap("final_g_lobby_puerta")
	await _until(func() -> bool: return level.ending_outside, 25.0)
	await _wait(3.0)
	await _snap("final_h_plaza")
	await _wait(5.5)
	await _snap("final_i_tajo_enciende")
	await _wait(3.5)
	await _snap("final_j_tajo_luces")
	await _until(func() -> bool: return level.ending_reached_cover, 25.0)
	await _wait(1.5)
	await _snap("final_k_portada")
	await _until(func() -> bool: return DialogueManager.current_node_id == "END_VERDADERO_FIN", 15.0)
	await _wait(1.5)
	await _snap("final_l_cartel")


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
	await _load_scene("res://scenes/Dawn.tscn")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("CREDITS")
	await _wait(4.0)
	await _snap("creditos_a")
	await _wait(8.0)
	await _snap("creditos_b")
	await _wait(10.0)
	await _snap("creditos_c")
	await _wait(10.0)
	await _snap("creditos_d")
	await _wait(12.0)
	await _snap("creditos_e_cartela")


func _shot_boot(_shot: String) -> void:
	await _load_scene("res://scenes/Boot.tscn")
	await _wait(1.2)
	await _snap("boot")


func _shot_menu(_shot: String) -> void:
	await _load_scene("res://scenes/MainMenu.tscn")
	await _wait(1.5)
	await _snap("menu_a")
	Input.action_press("ui_down")
	await _wait(0.1)
	Input.action_release("ui_down")
	await _wait(5.0)
	await _snap("menu_b_credits")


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


## Los planos cerrados de la sala: Valdivia, Lucía, Lourdes y Nash al hablar.
func _shot_salafocus(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	await _wait(1.8)
	await _snap("salafocus_a_valdivia")
	DialogueManager.skip_line()
	await _wait(1.5)
	await _snap("salafocus_b_nash")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_LUCIA")
	await _wait(2.0)
	await _snap("salafocus_c_lucia")
	DialogueManager.skip_line()
	await _wait(1.5)
	await _snap("salafocus_d_valdivia")
	DialogueManager.skip_line()
	await _wait(1.5)
	await _snap("salafocus_e_lucia")
	DialogueManager.skip_line()
	await _wait(1.5)
	await _snap("salafocus_f_lourdes")


var _spoken := ""


func _track_speaker() -> void:
	DialogueManager.line_started.connect(func(speaker: String, _t: String, _d: float, _th: bool) -> void: _spoken = speaker)
	DialogueManager.line_ended.connect(func(_s: String) -> void: _spoken = "")


## Los cinco personajes animados dentro de sus escenas (capturas chars_*): Nash caminando y corriendo y Wilmer apoyado en su
## taxi (terminal), Wilmer al volante (taxi), Lourdes afuera y Valdivia, Lucía y Lourdes discutiendo en la sala.
## Cámara libre en el nivel actual: `from` mirando a `to`.
func _free_cam(level: Node, from: Vector3, to: Vector3, fov := 60.0) -> Camera3D:
	var cam := Camera3D.new()
	level.add_child(cam)
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
	cam.fov = fov
	cam.make_current()
	return cam


func _shot_npcs(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-3.5, 0.1, 12.5), PI)
	# 1. Los cobradores de pie llamando a los pasajeros
	var cam := _free_cam(level, Vector3(-11, 1.7, 16), Vector3(-11, 1.3, 27), 55.0)
	await _wait(3.0)
	await _snap("npcs_cobradores_calma")
	# 2. La persecución (TERM_JALADORES): el pasajero se les escapa
	cam.global_position = Vector3(-3, 3.2, 17)
	cam.look_at(Vector3(-2, 1.0, 25), Vector3.UP)
	DialogueManager.play_node("TERM_JALADORES")
	for t in 4:
		await _wait(1.6)
		await _snap("npcs_persecucion_%d" % t)
	DialogueManager.stop_dialogue()
	await _wait(1.0)
	# 3. Peatones: patio, avenida
	for view: Array in [
		["npcs_patio_este", Vector3(10, 2.2, 6), Vector3(26, 1.2, 8), 60.0],
		["npcs_patio_oeste", Vector3(-4, 2.2, -2), Vector3(-14, 1.2, -10), 60.0],
		["npcs_avenida_norte", Vector3(-4, 1.8, 48), Vector3(26, 1.2, 44.4), 62.0],
		["npcs_avenida_sur", Vector3(-20, 2.4, 60), Vector3(-34, 1.2, 74.4), 62.0],
	]:
		_free_cam(level, view[1], view[2], view[3])
		await _wait(1.5)
		await _snap(view[0])
	level.queue_free()
	await get_tree().process_frame
	# 4. Taxi: veredas del tramo urbano, vistas desde la cámara de persecución
	var taxi := await _load_level("res://scenes/Taxi.tscn")
	_free_cam(taxi, Vector3(0, 3.0, 6.0), Vector3(0, 1.3, -40), 62.0)
	await _wait(1.5)
	await _snap("npcs_taxi_urbano")
	_free_cam(taxi, Vector3(0.0, 2.2, -10.0), Vector3(6, 1.3, -40), 55.0)
	await _wait(1.0)
	await _snap("npcs_taxi_vereda")


func _shot_chars(_shot: String) -> void:
	_track_speaker()
	# 1. Terminal: Nash camina, corre y se detiene
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(4.0, 0.1, 6.0), 0.0)
	await _wait(0.6)
	Input.action_press("move_forward")
	await _wait(0.9)
	await _snap("chars_nash_camina")
	Input.action_press("run")
	await _wait(1.0)
	await _snap("chars_nash_corre")
	Input.action_release("run")
	Input.action_release("move_forward")
	await _wait(0.8)
	# Wilmer apoyado en su taxi (plano de diálogo) y hablando
	_place_player(level, Vector3(-33.5, 0.1, 40.0), 0.0)
	await _wait(0.8)
	DialogueManager.play_node("TERM_TAXI")
	await _until(func() -> bool: return _spoken == "WILMER", 12.0)
	await _wait(0.9)
	await _snap("chars_wilmer_apoyado")
	DialogueManager.stop_dialogue()
	# 2. Taxi: Wilmer al volante, visto por la ventanilla
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	var cam := Camera3D.new()
	cam.fov = 45.0
	taxi.add_child(cam)
	var car: Node3D = taxi.get_node("DriveTaxi")
	Input.action_press("move_forward")
	await _wait(1.2)
	cam.reparent(car, false)  # la cámara viaja con el auto y mira al conductor por la ventanilla izquierda
	cam.position = Vector3(-2.5, 1.45, 0.4)
	cam.look_at(car.global_position + car.global_transform.basis * Vector3(-0.42, 1.0, 0.0), Vector3.UP)
	cam.make_current()
	await _wait(0.2)
	await _snap("chars_wilmer_volante")
	Input.action_release("move_forward")
	taxi.queue_free()
	await get_tree().process_frame
	# 3. Paragsha: Lourdes en la garita
	level = await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0.0, 0.1, 12.0), 0.0)
	await _wait(0.6)
	DialogueManager.play_node("PAR_LOURDES")
	await _until(func() -> bool: return _spoken == "LOURDES", 12.0)
	await _wait(1.0)
	await _snap("chars_lourdes")
	DialogueManager.stop_dialogue()
	# 4. Sala: Lucía, Valdivia discutiendo, Lourdes y Nash
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_LUCIA")
	for who: Array in [["LUCIA", "chars_lucia"], ["VALDIVIA", "chars_valdivia_discute"], ["LUCIA", "chars_lucia_discute"], ["LOURDES", "chars_lourdes_sala"]]:
		await _until(func() -> bool: return _spoken == who[0], 40.0)
		await _wait(1.2)
		await _snap(who[1])
		await _until(func() -> bool: return _spoken != who[0], 40.0)
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_01")
	await _until(func() -> bool: return _spoken == "VALDIVIA", 12.0)
	await _wait(1.0)
	await _snap("chars_valdivia_telefono")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("END_VERDADERO")
	await _until(func() -> bool: return _spoken == "LUCIA", 12.0)
	await _wait(0.8)
	await _snap("chars_valdivia_apreton")
	DialogueManager.stop_dialogue()


## Rendimiento con ventana real (correr con --disable-vsync, SIN --fixed-fps): fps medio y mínimo, triángulos y llamadas de dibujo.
func _shot_perf(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-3.5, 0.1, 12.5), 0.0)
	await _measure("terminal (inicio)")
	_place_player(level, Vector3(-30.0, 0.1, 40.0), PI)
	await _measure("terminal (avenida con taxis, buses y combis)")
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	Input.action_press("move_forward")
	await _measure("taxi manejando (tráfico con modelos)")
	Input.action_release("move_forward")
	taxi.queue_free()
	await get_tree().process_frame
	level = await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	await _measure("sala (Valdivia, Lucía, Lourdes y Nash)")


func _measure(label: String) -> void:
	await _wait(1.5)
	var frames := 0
	var min_fps := 9999.0
	var total_fps := 0.0
	var elapsed := 0.0
	while elapsed < 5.0:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var fps := Engine.get_frames_per_second()
		frames += 1
		total_fps += fps
		min_fps = minf(min_fps, fps)
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("PERF %s: %.0f fps medio, %.0f mínimo, %d triángulos, %d llamadas de dibujo" % [label, total_fps / frames, min_fps, tris, calls])


## Los pies de Nash a ras de suelo (en reposo y caminando) en el patio del terminal y en el lobby, y los de Lourdes sentada.
func _shot_feet(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-3.5, 0.0, 12.5), PI)
	var player: Node3D = level.get_node("Player")
	var cam := _free_cam(level, Vector3(-1.6, 0.12, 12.5), Vector3(-3.5, 0.12, 12.5), 40.0)
	await _wait(1.0)
	await _snap("feet_a_terminal_idle")
	player.model.locomote(true, false)
	player.scripted_motion = true
	await _wait(0.45)
	await _snap("feet_b_terminal_walk")
	player.model.locomote(true, true)
	await _wait(0.4)
	await _snap("feet_c_terminal_run")
	level.queue_free()
	await _wait(0.3)
	level = await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0.0, 0.1, 0.0), PI)
	player = level.get_node("Player")
	cam = _free_cam(level, Vector3(2.0, 0.12, 0.0), Vector3(0.0, 0.12, 0.0), 40.0)
	await _wait(1.0)
	await _snap("feet_d_lobby_idle")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	await _wait(0.5)
	cam = _free_cam(level, Vector3(3.9, 5.1, -29.4), Vector3(1.7, 4.9, -31.8), 38.0)
	await _wait(0.6)
	await _snap("feet_e_lourdes_sentada")
	cam = _free_cam(level, Vector3(-4.0, 5.0, -33.0), Vector3(-1.75, 4.8, -31.8), 36.0)
	await _wait(0.4)
	await _snap("feet_f_nash_sala")
	cam = _free_cam(level, Vector3(-0.3, 5.4, -33.2), Vector3(1.8, 5.0, -31.8), 34.0)
	await _wait(0.4)
	await _snap("feet_g_lourdes_de_frente")
	cam = _free_cam(level, Vector3(1.8, 5.1, -34.6), Vector3(1.8, 4.9, -31.8), 40.0)
	await _wait(0.4)
	await _snap("feet_h_lourdes_perfil")


## El plano del vidrio: Nash escribe la matriz (SALA_VISION), la cámara se toma su tiempo y recién después salen apuestas y opciones.
func _shot_glass(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	level._lucia_present()
	await _wait(0.5)
	DialogueManager.play_node("SALA_VISION")
	await _wait(3.2)
	await _snap("glass_a_escribe")
	await _wait(3.0)
	await _snap("glass_b_poda")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_D1")
	await _wait(1.5)
	await _snap("glass_c_linger")
	await _wait(2.9)
	await _snap("glass_d_apuestas")
	await _wait(3.0)
	await _snap("glass_e_opciones")


## El tajo apagado y encendido, visto desde la plaza sur con una cámara libre.
func _shot_tajo(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	var cam := _free_cam(level, Vector3(0, 3.0, 40.0), Vector3(0, 24.0, -110.0), 60.0)
	await _wait(0.8)
	await _snap("tajo_a_apagado")
	level.get_node("TajoLights").ignite(0.5)
	await _wait(1.5)
	await _snap("tajo_b_encendido")
	level.get_node("WorldEnvironment").environment.fog_density = 0.006
	await _wait(0.4)
	await _snap("tajo_c_sin_niebla")
	cam.global_position = Vector3(-0.5, 1.5, 26.0)
	cam.look_at(Vector3(0.0, 18.6, -30.0), Vector3.UP)
	cam.fov = 54.0
	level.get_node("WorldEnvironment").environment.fog_density = 0.004
	await _wait(0.4)
	await _snap("tajo_d_camara_plaza")
	print("filas encendidas: ", level.get_node("TajoLights").lit_rows())
