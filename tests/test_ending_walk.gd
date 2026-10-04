extends Node
## El final verdadero: ya no sale Wilmer (ni el taxi esperando ni su diálogo) y termina con Nash alejándose bajo la
## lluvia entre los mineros que festejan: tras las líneas se corta a un plano exterior, Nash camina hacia el norte y la
## cámara va detrás de él, sin cruzar la banderola.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestEndingWalk.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _sim_time := 0.0
var _done := false
var _epilogue_requested := false
var _screen_text_nodes: Array = []
var _lines: Array = []


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	ConsequenceManager.reset()
	DialogueManager.line_started.connect(func(speaker: String, _t: String, _d: float, _th: bool) -> void: _lines.append(speaker))
	DialogueManager.screen_text.connect(func(_l: Array, id: String) -> void: _screen_text_nodes.append(id))
	GameFlow.transition_started.connect(func(_p: String, state: int) -> void:
		_epilogue_requested = _epilogue_requested or state == GameFlow.State.EPILOGUE)

	# --- Los datos: sin Wilmer en ningún final
	for ending_id in ["END_VERDADERO", "END_PAZFRIA", "END_APAGADA", "END_ORGULLO"]:
		for line: Dictionary in DialogueManager.nodes[ending_id]["lines"]:
			if line["speaker"] == "WILMER":
				return _fail("%s no debía tener a Wilmer (%s)" % [ending_id, line["id"]])
	var true_lines: Array = DialogueManager.nodes["END_VERDADERO"]["lines"]
	var speakers: Array = []
	for line: Dictionary in true_lines:
		speakers.append(line["speaker"])
	if speakers != ["LUCIA", "NASH", "LUCIA"]:
		return _fail("el final verdadero debía terminar con Lucía y Nash (hablantes: %s)" % [speakers])
	if float(DialogueManager.nodes["END_VERDADERO"].get("duration", 0.0)) < 8.0:
		return _fail("la pausa del final verdadero debe alcanzar para ver a Nash alejarse")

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
			return _fail("no debía haber un taxi ni a Wilmer en Paragsha (%s)" % node.name)

	var nash: Node3D = level.get_node("Player")
	var cam: Camera3D = level.get_node("EndingCam")
	var crowd: Node3D = level.get_node("Protest/ProtestCrowd")
	level._on_elevator_used(null)
	var waited := 0.0
	while DialogueManager.current_node_id != "SALA_01" and waited < 10.0:
		await _wait(0.25)
		waited += 0.25
	DialogueManager.stop_dialogue()

	# --- El final verdadero
	_lines.clear()
	DialogueManager.play_node("END_VERDADERO")
	waited = 0.0
	while not level.walking_away and waited < 40.0:
		await _wait(0.25)
		waited += 0.25
	if not level.walking_away or not _screen_text_nodes.has("END_VERDADERO"):
		return _fail("tras las líneas debía salir la tarjeta del final y empezar el plano de Nash alejándose")
	if _lines != ["LUCIA", "NASH", "LUCIA"]:
		return _fail("las líneas del final verdadero eran %s" % [_lines])
	await _wait(1.6)  # fundido de entrada
	if not cam.current:
		return _fail("el plano final debía usar EndingCam")
	var start_z := nash.global_position.z
	var min_cam_height := 99.0
	var max_cam_height := 0.0
	var behind_ok := true
	var steps := 0
	while steps < 60 * 6:
		await get_tree().process_frame
		steps += 1
		min_cam_height = minf(min_cam_height, cam.global_position.y)
		max_cam_height = maxf(max_cam_height, cam.global_position.y)
		var gap := cam.global_position.z - nash.global_position.z
		if gap < 4.0 or gap > 9.0:
			behind_ok = false
	if nash.global_position.z > start_z - 12.0:
		return _fail("Nash debía alejarse hacia el norte (de z=%.1f a z=%.1f)" % [start_z, nash.global_position.z])
	if not behind_ok:
		return _fail("la cámara debía ir 4-9 m detrás de Nash")
	if max_cam_height > 2.45:
		return _fail("la cámara debía pasar por debajo de la banderola (altura máx %.2f)" % max_cam_height)
	if crowd.intensity < 0.95:
		return _fail("los mineros debían estar festejando (intensidad %.2f)" % crowd.intensity)
	if absf(nash.get_node("Visual").rotation.y) > 0.01:
		return _fail("Nash debía mirar hacia donde camina (el norte)")
	if absf(nash.global_position.x) > 0.2:
		return _fail("Nash debía caminar por el pasillo libre del centro (x=%.2f)" % nash.global_position.x)

	# al terminar la pausa del nodo empieza el epílogo
	waited = 0.0
	while not _epilogue_requested and waited < 12.0:
		await _wait(0.25)
		waited += 0.25
	if not _epilogue_requested:
		return _fail("tras el plano final debía empezar el epílogo")
	print("PASS  final verdadero: sin Wilmer ni taxi, tarjeta del final y Nash se aleja %.0f m bajo la lluvia (cámara a %.1f m de altura como mínimo, bajo la banderola) -> epílogo" % [
		start_z - nash.global_position.z, min_cam_height])
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 150.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  final verdadero: ", reason)
	get_tree().quit(1)
