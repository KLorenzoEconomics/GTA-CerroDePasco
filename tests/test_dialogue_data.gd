extends Node
## Integridad de Content/Data/Dialogues.json (la única fuente de los textos del juego) tras la iteración 3:
## la intro (9:20 p.m., sin "CERRO DE PASCO"), el taxi con las frases de Wilmer (lenguaje de la zona; Nash sin groserías),
## los pensamientos de Wilmer marcados como pensamiento, la llegada tarde a Lourdes y que todo lo que se enlaza exista.
## Ejecutar:  Godot --headless --path . res://tests/TestDialogueData.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const KNOWN_EVENTS := ["start_drive", "chicha_on"]
## Groserías de la zona: las dice Wilmer; Nash no.
const COARSE := ["cojudo", "gil", "carajo", "miércoles", "huevón", "mierda", "concha"]
const GAME_TITLE := "GRAND THEORY AUTO: CERRO DE PASCO"


func _ready() -> void:
	var nodes: Dictionary = DialogueManager.nodes
	var speakers: Dictionary = DialogueManager.speakers

	# --- Título
	if DialogueManager.game_title != GAME_TITLE:
		return _fail("el título del juego debía ser '%s' (es '%s')" % [GAME_TITLE, DialogueManager.game_title])

	# --- La intro: tres tarjetas (sin el texto "CERRO DE PASCO"; la hora es 9:20 p.m. y la negociación cierra a las 10:30 p.m.)
	var cards := DialogueManager.get_cards("INTRO_00")
	var wanted := ["4,338 m.s.n.m.", "9:20 p.m.",
		"A las 10:30 p.m. se cierra la negociación. A las 6:00 a.m., si no hay acuerdo, empieza la huelga minera."]
	if cards.size() != wanted.size():
		return _fail("INTRO_00 debía tener %d tarjetas (tiene %d)" % [wanted.size(), cards.size()])
	for i in wanted.size():
		if str(cards[i]["text"]).replace("\n", " ") != wanted[i]:
			return _fail("tarjeta %d: '%s' (esperada '%s')" % [i, cards[i]["text"], wanted[i]])
	if nodes["INTRO_01"].get("next", "") != "INTRO_LLAMADA_LUCIA":
		return _fail("el locutor debía encadenar la llamada de Lucía")
	if str(nodes["INTRO_LLAMADA_LUCIA"].get("call", {}).get("caller", "")) != "LUCIA":
		return _fail("INTRO_LLAMADA_LUCIA debía ser una llamada de LUCIA")

	# --- El taxi: Wilmer dice "Agárrese nomás, joven." y el jugador maneja; ya no hay llamadas de Wilmer
	for gone in ["TAXI_LLAMADA_WILMER", "TAXI_LLAMADA_WILMER_FIN"]:
		if nodes.has(gone):
			return _fail("'%s' debía eliminarse (Nash ya no maneja)" % gone)
	var agarrese: Dictionary = nodes.get("TAXI_AGARRESE", {})
	var lines: Array = agarrese.get("lines", [])
	if lines.size() != 1 or lines[0]["speaker"] != "WILMER" or lines[0]["text"] != "Agárrese nomás, joven.":
		return _fail("TAXI_AGARRESE debía ser una sola línea de WILMER: 'Agárrese nomás, joven.'")
	if agarrese.get("onFinish", "") != "start_drive":
		return _fail("al terminar 'Agárrese nomás, joven.' debía empezar el tramo manejable (onFinish: start_drive)")
	# Frases de Wilmer con el lenguaje de la zona; Nash responde sin groserías al choque
	var wanted_lines := {
		"TAXI_CHICHA": [["WILMER", "¿Qué lo trae a La Cruz a esta hora, joven?"],
			["NASH", "Una negociación. Si fracasa, los mineros paran a las seis."]],
		"TAXI_TRAFICO_1": [["WILMER", "Están ensanchando esta pista para los camiones nuevos de la minera. Por eso está hecha un colador."]],
		"TAXI_TRAFICO_2": [["WILMER", "Cada bus de estos lleva mineros al turno. Si hay huelga mañana, esta pista queda vacía."]],
		"TAXI_FRENO": [["WILMER", "¡Uy, esta bajada engaña! Aguante, joven."]],
		"TAXI_CHOQUE_1": [["WILMER", "¡Ay, mi carro! Es lo único que tengo, joven."], ["NASH", "Tranquilo, don Wilmer. Lo importante es llegar."]],
		"TAXI_CHOQUE_2": [["WILMER", "Perdone, joven. Estas pistas en obra están hechas un colador."], ["NASH", "No se preocupe. Siga con calma, don Wilmer."]],
	}
	for node_id: String in wanted_lines:
		var node_lines: Array = nodes.get(node_id, {}).get("lines", [])
		var want: Array = wanted_lines[node_id]
		if node_lines.size() != want.size():
			return _fail("%s debía tener %d líneas" % [node_id, want.size()])
		for i in want.size():
			if node_lines[i]["speaker"] != want[i][0] or node_lines[i]["text"] != want[i][1]:
				return _fail("%s línea %d: '%s' (esperaba %s: '%s')" % [node_id, i + 1, node_lines[i]["text"], want[i][0], want[i][1]])
	if nodes["TAXI_CHICHA"].get("onStart", "") != "chicha_on":
		return _fail("TAXI_CHICHA debía avisar que se puso la chicha (onStart: chicha_on)")
	if nodes.has("TAXI_COMBI"):
		return _fail("TAXI_COMBI se reemplazó por TAXI_TRAFICO_1/2")
	for node_id: String in nodes:
		for line: Dictionary in nodes[node_id].get("lines", []):
			if line["speaker"] == "NASH":
				for word: String in COARSE:
					if word in str(line["text"]).to_lower():
						return _fail("Nash nunca dice groserías de la zona: %s '%s'" % [line["id"], line["text"]])
	# Los pensamientos prejuiciosos de Wilmer son pensamientos (cursiva, otro color, sin boca y con voz interior)
	for line_id in ["TERM_TAXI_02", "TAXI_LLEGADA_04"]:
		var found := false
		for node_id: String in nodes:
			for line: Dictionary in nodes[node_id].get("lines", []):
				if line["id"] == line_id:
					found = true
					if line["speaker"] != "WILMER" or not bool(line.get("thought", false)) or bool(line.get("shout", false)):
						return _fail("%s debía ser un pensamiento de WILMER (thought: true, sin shout)" % line_id)
		if not found:
			return _fail("falta la línea %s" % line_id)
	# Llegar tarde a Lourdes: otro recibimiento y el termómetro social empieza 15 puntos más alto
	var late: Dictionary = nodes.get("PAR_LOURDES_TARDE", {})
	if late.is_empty() or float(late.get("effects", {}).get("thermometer", 0.0)) != 15.0:
		return _fail("PAR_LOURDES_TARDE debía existir y subir el termómetro social 15 puntos")
	if late["lines"][0]["speaker"] != "LOURDES" or not "tarde" in str(late["lines"][0]["text"]).to_lower():
		return _fail("Lourdes debía comentar la demora en PAR_LOURDES_TARDE")
	if not GameFlow.NODE_TRANSITIONS.has("PAR_LOURDES_TARDE"):
		return _fail("PAR_LOURDES_TARDE debía llevar a la sala igual que PAR_LOURDES")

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

	print("PASS  Dialogues.json: título, intro de 3 tarjetas (9:20 p.m.), frases de Wilmer, pensamientos, llegada tarde y %d nodos con enlaces, hablantes e ids coherentes" % nodes.size())
	get_tree().quit(0)


func _fail(reason: String) -> void:
	print("FAIL  Dialogues.json: ", reason)
	get_tree().quit(1)
