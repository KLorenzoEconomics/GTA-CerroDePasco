extends Node
## Integridad de Content/Data/Dialogues.json (la única fuente de los textos del juego) tras la iteración 3:
## la intro, "Agárrese, causa." sin llamada de Wilmer, y que todo lo que se enlaza exista.
## Ejecutar:  Godot --headless --path . res://tests/TestDialogueData.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const KNOWN_EVENTS := ["start_drive"]
const GAME_TITLE := "GRAND THEORY AUTO: CERRO DE PASCO"


func _ready() -> void:
	var nodes: Dictionary = DialogueManager.nodes
	var speakers: Dictionary = DialogueManager.speakers

	# --- Título
	if DialogueManager.game_title != GAME_TITLE:
		return _fail("el título del juego debía ser '%s' (es '%s')" % [GAME_TITLE, DialogueManager.game_title])

	# --- La intro: cuatro tarjetas con los textos pedidos
	var cards := DialogueManager.get_cards("INTRO_00")
	var wanted := ["CERRO DE PASCO", "4,338 m.s.n.m.", "23:47",
		"A las 6:00 a.m. empieza la huelga minera. A menos que alguien logre un acuerdo esta noche."]
	if cards.size() != wanted.size():
		return _fail("INTRO_00 debía tener %d tarjetas (tiene %d)" % [wanted.size(), cards.size()])
	for i in wanted.size():
		if str(cards[i]["text"]).replace("\n", " ") != wanted[i]:
			return _fail("tarjeta %d: '%s' (esperada '%s')" % [i, cards[i]["text"], wanted[i]])
	if nodes["INTRO_01"].get("next", "") != "INTRO_LLAMADA_LUCIA":
		return _fail("el locutor debía encadenar la llamada de Lucía")
	if str(nodes["INTRO_LLAMADA_LUCIA"].get("call", {}).get("caller", "")) != "LUCIA":
		return _fail("INTRO_LLAMADA_LUCIA debía ser una llamada de LUCIA")

	# --- El taxi: Wilmer dice "Agárrese, causa." y el jugador maneja; ya no hay llamadas de Wilmer
	for gone in ["TAXI_LLAMADA_WILMER", "TAXI_LLAMADA_WILMER_FIN"]:
		if nodes.has(gone):
			return _fail("'%s' debía eliminarse (Nash ya no maneja)" % gone)
	var agarrese: Dictionary = nodes.get("TAXI_AGARRESE", {})
	var lines: Array = agarrese.get("lines", [])
	if lines.size() != 1 or lines[0]["speaker"] != "WILMER" or lines[0]["text"] != "Agárrese, causa.":
		return _fail("TAXI_AGARRESE debía ser una sola línea de WILMER: 'Agárrese, causa.'")
	if agarrese.get("onFinish", "") != "start_drive":
		return _fail("al terminar 'Agárrese, causa.' debía empezar el tramo manejable (onFinish: start_drive)")

	# --- Todo lo enlazado existe y es coherente
	var ids := {}
	for node_id: String in nodes:
		var node: Dictionary = nodes[node_id]
		for key in ["next"]:
			if node.has(key) and not nodes.has(str(node[key])):
				return _fail("%s.%s apunta a '%s', que no existe" % [node_id, key, node[key]])
		for key in ["onStart", "onFinish"]:
			if node.has(key) and not KNOWN_EVENTS.has(str(node[key])):
				return _fail("%s.%s = '%s' no lo atiende nadie" % [node_id, key, node[key]])
		var choices: Array = node.get("choices", [])
		for choice: Dictionary in choices:
			if not nodes.has(str(choice.get("next", ""))):
				return _fail("%s: una opción apunta a '%s', que no existe" % [node_id, choice.get("next", "")])
		if not choices.is_empty():
			var timeout := int(node.get("timeoutChoice", -1))
			if float(node.get("timeLimit", 0.0)) > 0.0 and (timeout < 0 or timeout >= choices.size()):
				return _fail("%s: timeoutChoice %d fuera de rango" % [node_id, timeout])
		for line: Dictionary in node.get("lines", []):
			var line_id := str(line.get("id", ""))
			if line_id == "" or ids.has(line_id):
				return _fail("%s: id de línea vacío o repetido ('%s')" % [node_id, line_id])
			ids[line_id] = true
			if not speakers.has(str(line.get("speaker", ""))):
				return _fail("%s: el hablante '%s' no está en 'speakers'" % [line_id, line.get("speaker", "")])
			if str(line.get("text", "")).strip_edges() == "":
				return _fail("%s: línea sin texto" % line_id)
		if node.has("call") and not speakers.has(str(node["call"].get("caller", ""))):
			return _fail("%s: el que llama no está en 'speakers'" % node_id)

	# --- Las transiciones de GameFlow apuntan a nodos reales
	for node_id: String in GameFlow.NODE_TRANSITIONS:
		if not nodes.has(node_id):
			return _fail("GameFlow.NODE_TRANSITIONS menciona '%s', que no existe" % node_id)

	# --- Los cuatro finales: decisión, epílogo y apuestas
	for ending: String in DialogueManager.endings:
		var suffix := ending.trim_prefix("END_")
		if not nodes.has(ending) or not nodes.has("PASCO_" + suffix):
			return _fail("el final %s debía tener su nodo END_ y su epílogo PASCO_" % ending)
	for node_id in ["SALA_D1", "SALA_D2"]:
		var stakes: Dictionary = nodes[node_id].get("stakes", {})
		for key in ["value", "marker"]:
			if not DialogueManager.endings.has(str(stakes.get(key, ""))):
				return _fail("%s.stakes.%s no es un final existente" % [node_id, key])

	print("PASS  Dialogues.json: título, intro de 4 tarjetas, 'Agárrese, causa.' y %d nodos con enlaces, hablantes e ids coherentes" % nodes.size())
	get_tree().quit(0)


func _fail(reason: String) -> void:
	print("FAIL  Dialogues.json: ", reason)
	get_tree().quit(1)
