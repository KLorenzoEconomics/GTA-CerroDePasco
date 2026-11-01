extends Node
## El final verdadero: sin Wilmer; tras la firma Nash va hacia la puerta, Lucía lo alcanza por detrás y tienen su última
## conversación (Lucía, Nash, Lucía); Nash baja la escalera, cruza el lobby y sale bajo la lluvia (llueve de nuevo sobre
## él), los mineros festejan y las luces del tajo se encienden en cascada; después la portada del periódico, el cartel final
## y los créditos. No hay amanecer (no se pide la escena del epílogo).
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestEndingWalk.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _sim_time := 0.0
var _done := false
var _epilogue_requested := false
var _nodes_seen: Array = []
var _lines: Array = []


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	ConsequenceManager.reset()
	DialogueManager.speed_scale = 1.0
	DialogueManager.line_started.connect(func(speaker: String, _t: String, _d: float, _th: bool) -> void: _lines.append(speaker))
	DialogueManager.node_started.connect(func(id: String) -> void: _nodes_seen.append(id))
	GameFlow.transition_started.connect(func(_p: String, state: int) -> void:
		_epilogue_requested = _epilogue_requested or state == GameFlow.State.EPILOGUE)

	# --- Los datos: sin Wilmer en ningún final; la cadena del final verdadero
	for ending_id in ["END_VERDADERO_ADIOS", "END_PAZFRIA", "END_APAGADA", "END_ORGULLO"]:
		for line: Dictionary in DialogueManager.nodes[ending_id].get("lines", []):
			if line["speaker"] == "WILMER":
				return _fail("%s no debía tener a Wilmer (%s)" % [ending_id, line["id"]])
	var speakers: Array = []
	for line: Dictionary in DialogueManager.nodes["END_VERDADERO_ADIOS"]["lines"]:
		speakers.append(line["speaker"])
	if speakers != ["LUCIA", "NASH", "LUCIA", "NASH"]:
		return _fail("la última conversación debía ser Lucía, Nash, Lucía, Nash (hablantes: %s)" % [speakers])
	if str(DialogueManager.nodes["END_VERDADERO_PORTADA"].get("next", "")) != "END_VERDADERO_FIN" \
			or str(DialogueManager.nodes["END_VERDADERO_FIN"].get("next", "")) != "CREDITS":
		return _fail("portada -> cartel final -> créditos")
	if GameFlow.NODE_TRANSITIONS.has("END_VERDADERO"):
		return _fail("el final verdadero no debe pasar al epílogo (no hay amanecer)")

	# --- La escena: sin taxi esperando
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(level)
	await get_tree().process_frame
	get_tree().current_scene = level
	await _wait(0.5)
	DialogueManager.stop_dialogue()
	for node in level.find_children("*", "Node", true, false):
		var lowered := str(node.name).to_lower()
		if "taxi" in lowered or "wilmer" in lowered:
			return _fail("no debía haber un taxi ni a Wilmer en la escena (%s)" % node.name)

	var nash: Node3D = level.get_node("Player")
	var lucia: Node3D = level.get_node("Sala/Lucia")
	var tajo: Node3D = level.get_node("TajoLights")
	level._on_elevator_used(null)
	var waited := 0.0
	while DialogueManager.current_node_id != "SALA_01" and waited < 10.0:
		await _wait(0.25)
		waited += 0.25
	DialogueManager.stop_dialogue()
	level._lucia_present()

	# --- El final verdadero (los tiempos: la escena entera va a la mitad de lo que tardaba)
	_lines.clear()
	var t_start := _sim_time
	DialogueManager.play_node("END_VERDADERO")
	if not await _until(func() -> bool: return level.ending_phase == "chat", 30.0):
		return _fail("tras la firma Nash debía ir a la esquina de la puerta y Lucía alcanzarlo")
	var t_chat := _sim_time
	if nash.global_position.distance_to(level.CHAT_NASH) > 0.3 or lucia.global_position.distance_to(level.CHAT_LUCIA) > 0.3:
		return _fail("Nash y Lucía debían quedar frente a frente (Nash %s, Lucía %s)" % [nash.global_position, lucia.global_position])
	var cam: Camera3D = level.get_node("EndingCam")
	if not cam.current:
		return _fail("la conversación debía verse con EndingCam")
	if not await _until(func() -> bool: return level.ending_phase == "stairs", 40.0):
		return _fail("tras la conversación Nash debía salir por la puerta hacia la escalera")
	var t_stairs := _sim_time
	if _lines != ["LOURDES", "LUCIA", "NASH", "LUCIA", "NASH"]:  # Lourdes sella el acta y luego la despedida
		return _fail("las líneas de la despedida eran %s" % [_lines])
	# Tras la despedida el jugador recupera el control y baja la escalera él mismo (la prueba lo pone ante la puerta y camina hacia el sur)
	if GameFlow.cinematic_lock or nash.scripted_motion:
		return _fail("tras la despedida el jugador debía recuperar el control")
	nash.global_position = Vector3(5.0, 4.7, -25.2)
	nash.velocity = Vector3.ZERO
	Input.action_press("move_forward")
	var stairs_y := {"lo": 99.0, "hi": -99.0}  # un Dictionary: la lambda no puede cambiar variables sueltas
	if not await _until(func() -> bool:
			if level.ending_phase == "stairs":
				stairs_y["lo"] = minf(stairs_y["lo"], nash.global_position.y)
				stairs_y["hi"] = maxf(stairs_y["hi"], nash.global_position.y)
			return level.ending_phase == "lobby", 40.0):
		return _fail("Nash debía bajar la escalera hasta el lobby")
	if stairs_y["hi"] < 4.0 or stairs_y["lo"] > 3.0:
		return _fail("Nash debía bajar caminando por la escalera (y de %.1f a %.1f)" % [stairs_y["hi"], stairs_y["lo"]])
	if nash.global_position.y > 1.0:
		return _fail("Nash debía estar en el lobby (y=%.2f)" % nash.global_position.y)
	level.get_node("Lobby/TriggerLourdes").set_deferred("monitoring", false)  # en la partida real Lourdes ya recibió a Nash (disparo único)
	nash.global_position = Vector3(0.0, 0.2, -4.0)  # el jugador enfila hacia la puerta de vidrio (la escalera sale a un lado)
	if not await _until(func() -> bool: return nash.global_position.z > level.LOBBY_EXIT_Z, 30.0):
		return _fail("el jugador debía poder cruzar el lobby caminando (z=%.1f)" % nash.global_position.z)
	if level.get("_player_rain").emitting:
		return _fail("no debía llover dentro del lobby")
	if not await _until(func() -> bool: return level.ending_outside, 40.0):
		return _fail("Nash debía salir del edificio")
	Input.action_release("move_forward")  # afuera sigue el control del jugador: aquí solo se detiene la prueba
	if nash.scripted_motion or GameFlow.cinematic_lock:
		return _fail("afuera Nash debía seguir bajo el control del jugador hasta que carguen los créditos")
	await _wait(0.4)
	if not level.get("_player_rain").emitting:
		return _fail("al salir debía llover sobre Nash")
	if tajo.ignited:
		return _fail("el tajo no debía estar encendido todavía")
	# CAFECONLUCIA: Lucía llama a decir que dejó de llover, así que primero escampa de verdad y recién entonces suena el teléfono
	var t_clear := _sim_time
	GameFlow.state = GameFlow.State.ENDING  # en la partida se llega eligiendo el acuerdo (la prueba arrancó el final con play_node)
	Cheats.cafe_unlocked = true
	Cheats._ring_lucia()
	if not Cheats.clearing or DialogueManager.current_node_id == Cheats.CALL_NODE:
		return _fail("con CAFECONLUCIA primero debía escampar, sin llamada todavía")
	await _wait(3.0)
	if not (Sfx.rain_strength < 0.6 and Sfx.rain_strength > 0.0):
		return _fail("a los 3 s la lluvia debía estar aflojando (fuerza %.2f)" % Sfx.rain_strength)
	if tajo.ignited:
		return _fail("mientras escampa el paseo no debía correr (el tajo se encendió)")
	if not await _until(func() -> bool: return DialogueManager.current_node_id == Cheats.CALL_NODE, 15.0):
		return _fail("al escampar debía sonar la llamada de Lucía")
	if level.get("_player_rain").amount_ratio > 0.0 or Sfx.rain_strength > 0.0 or not level.rain_cleared:
		return _fail("cuando Lucía dice que dejó de llover ya no debía caer ni sonar la lluvia")
	DialogueManager.stop_dialogue()  # la llamada entera no hace falta: el resto del final sigue sin lluvia
	t_clear = _sim_time - t_clear
	Cheats.reset()
	Cheats.cafe_unlocked = false
	if not await _until(func() -> bool: return tajo.ignited, 20.0):
		return _fail("las luces del tajo debían encenderse")
	# El plano final: su propia cámara, Nash fuera de cuadro, la lluvia sigue a la vista y ninguna llamada puede cortar lo que viene
	var finale_cam := get_viewport().get_camera_3d()
	if finale_cam == null or finale_cam.name != "FinaleCam":
		return _fail("el tajo debía encenderse en el plano final (cámara: %s)" % finale_cam)
	if (nash.get_node("Visual") as Node3D).visible:
		return _fail("Nash no debía verse en el plano final")
	if (GameFlow.get_node("HUD") as CanvasLayer).visible:
		return _fail("el plano final debía ir sin HUD")
	if not (level.get("_player_rain") as Node3D).is_visible_in_tree():
		return _fail("ocultar a Nash no debía apagar su lluvia en el plano final")
	if nash.global_position.distance_to(finale_cam.global_position) > 3.0:
		return _fail("la lluvia del plano final debía caer donde está la cámara (Nash a %.1f m)" % nash.global_position.distance_to(finale_cam.global_position))
	Cheats.cafe_unlocked = true
	var call_blocked := not Cheats.call_available()
	Cheats.cafe_unlocked = false
	if not call_blocked:
		return _fail("durante el plano final la llamada de Lucía no debía estar disponible (cortaría la portada)")
	if not await _until(func() -> bool: return level.ending_reached_cover, 30.0):
		return _fail("tras el tajo debía salir la portada del periódico")
	var t_cover := _sim_time
	if tajo.lit_rows() < 6:
		return _fail("las luces del tajo debían estar encendidas (filas: %d)" % tajo.lit_rows())
	if not await _until(func() -> bool: return _nodes_seen.has("END_VERDADERO_FIN"), 15.0):
		return _fail("tras la portada debía salir el cartel final")
	if not await _until(func() -> bool: return _nodes_seen.has("CREDITS"), 15.0):
		return _fail("tras el cartel final debían empezar los créditos")
	if _epilogue_requested:
		return _fail("el final verdadero no debía pedir la escena del amanecer")
	var t_credits := _sim_time
	# Sin la despedida de Lucía (voz, que dura lo que dure su audio) todo el final debe correr a la mitad: antes ~75 s, ahora < 40 s
	# (sin contar lo que tardó en escampar con el truco, que es opcional)
	t_cover -= t_clear
	t_credits -= t_clear
	var farewell := t_stairs - t_chat
	var walking := (t_chat - t_start) + (t_cover - t_stairs) + (t_credits - t_cover)
	if t_chat - t_start > 15.0:
		return _fail("la firma y la caminata hasta Lucía duraron %.1f s (máximo 15: incluye la frase de Lourdes al sellar)" % (t_chat - t_start))
	if t_cover - t_stairs > 36.0:
		return _fail("dla escalera a la portada pasaron %.1f s (máximo 36; antes eran ~43)" % (t_cover - t_stairs))
	if walking > 50.0:
		return _fail("el final (sin la despedida) duró %.1f s (máximo 50; antes ~75)" % walking)
	print("PASS  final verdadero: Lucía alcanza a Nash, última conversación (%.0f s), escalera, lobby, plaza bajo la lluvia (con CAFECONLUCIA escampa en %.0f s antes de la llamada), tajo encendido, portada, cartel y créditos (sin amanecer); el resto dura %.0f s" % [farewell, t_clear, walking])
	get_tree().quit(0)


func _until(condition: Callable, timeout: float) -> bool:
	var waited := 0.0
	while not condition.call() and waited < timeout:
		await _wait(0.25)
		waited += 0.25
	return condition.call()


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 400.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  final verdadero: ", reason)
	get_tree().quit(1)
