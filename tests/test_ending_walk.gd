extends Node
## El final verdadero: sin Wilmer; tras la firma Nash va hacia el ascensor, Lucía lo alcanza por detrás y tienen su última
## conversación (Lucía, Nash, Lucía); Nash baja en el ascensor, cruza el lobby y sale bajo la lluvia (llueve de nuevo sobre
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
	if speakers != ["LUCIA", "NASH", "LUCIA"]:
		return _fail("la última conversación debía ser Lucía, Nash, Lucía (hablantes: %s)" % [speakers])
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

	# --- El final verdadero
	_lines.clear()
	DialogueManager.play_node("END_VERDADERO")
	if not await _until(func() -> bool: return level.ending_phase == "chat", 30.0):
		return _fail("tras la firma Nash debía ir hacia el ascensor y Lucía alcanzarlo")
	if nash.global_position.distance_to(level.CHAT_NASH) > 0.3 or lucia.global_position.distance_to(level.CHAT_LUCIA) > 0.3:
		return _fail("Nash y Lucía debían quedar frente a frente (Nash %s, Lucía %s)" % [nash.global_position, lucia.global_position])
	var cam: Camera3D = level.get_node("EndingCam")
	if not cam.current:
		return _fail("la conversación debía verse con EndingCam")
	if not await _until(func() -> bool: return level.ending_phase == "elevator", 40.0):
		return _fail("tras la conversación Nash debía ir al ascensor")
	if _lines != ["LUCIA", "NASH", "LUCIA"]:
		return _fail("las líneas de la despedida eran %s" % [_lines])
	if not await _until(func() -> bool: return level.ending_phase == "lobby", 40.0):
		return _fail("Nash debía bajar en el ascensor al lobby")
	if nash.global_position.y > 1.0:
		return _fail("Nash debía estar en el lobby (y=%.2f)" % nash.global_position.y)
	if level.get("_player_rain").emitting:
		return _fail("no debía llover dentro del lobby")
	if not await _until(func() -> bool: return level.ending_outside, 40.0):
		return _fail("Nash debía salir del edificio")
	await _wait(0.4)
	if not level.get("_player_rain").emitting:
		return _fail("al salir debía llover sobre Nash")
	if tajo.ignited:
		return _fail("el tajo no debía estar encendido todavía")
	if not await _until(func() -> bool: return tajo.ignited, 20.0):
		return _fail("las luces del tajo debían encenderse")
	if not await _until(func() -> bool: return level.ending_reached_cover, 30.0):
		return _fail("tras el tajo debía salir la portada del periódico")
	if tajo.lit_rows() < 6:
		return _fail("las luces del tajo debían estar encendidas (filas: %d)" % tajo.lit_rows())
	if not await _until(func() -> bool: return _nodes_seen.has("END_VERDADERO_FIN"), 15.0):
		return _fail("tras la portada debía salir el cartel final")
	if not await _until(func() -> bool: return _nodes_seen.has("CREDITS"), 15.0):
		return _fail("tras el cartel final debían empezar los créditos")
	if _epilogue_requested:
		return _fail("el final verdadero no debía pedir la escena del amanecer")
	print("PASS  final verdadero: Lucía alcanza a Nash, última conversación, ascensor, lobby, plaza bajo la lluvia, tajo encendido, portada, cartel y créditos (sin amanecer)")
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
