extends Node
## UI de diálogo: retratos de todos los hablantes, llamada estilo GTA (INTRO_LLAMADA_LUCIA),
## zoom del quiosco, panel "LO QUE ESTÁ EN JUEGO" y línea de traducción durante la Visión.
## Ejecutar:  Godot --headless --path . res://tests/TestUiFlow.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _log: Array = []


func _ready() -> void:
	DialogueManager.speed_scale = 50.0
	GameFlow.loading_seconds = 100.0

	# --- 1. Retratos: uno por hablante, desde res://assets/portraits/<SPEAKER>.png
	for speaker: String in DialogueManager.speakers:
		if DialogueManager.get_portrait(speaker) == null and DialogueManager.speakers[speaker].get("portrait", true) != false:
			return _fail("falta el retrato de %s" % speaker)
		if DialogueManager.get_speaker_role(speaker) == "":
			return _fail("%s no tiene cargo en Dialogues.json" % speaker)

	var subtitles: Node = GameFlow.get_node("Subtitles")
	var phone: Node = GameFlow.get_node("PhoneCall")
	var zoom: Node = GameFlow.get_node("ZoomView")
	var stakes: Node = GameFlow.get_node("Stakes")

	# --- 2. Llamada de Lucía: timbre -> conectada -> líneas (el retrato de Lucía va en la tarjeta, no en el subtítulo)
	var portrait_visible: Dictionary = {}
	var seen: Dictionary = {"status": ""}  # las lambdas capturan variables por valor: se usa un Dictionary
	DialogueManager.call_started.connect(func(caller: String, _id: String) -> void: _log.append("call:" + caller))
	DialogueManager.call_connected.connect(func(_id: String) -> void:
		seen["status"] = phone.get_node("%CallStatus").text
		_log.append("connected"))
	DialogueManager.line_started.connect(func(speaker: String, _t: String, _d: float, _th: bool) -> void:
		portrait_visible[speaker] = subtitles.get_node("%PortraitFrame").visible)
	DialogueManager.play_node("INTRO_LLAMADA_LUCIA")
	await get_tree().process_frame
	if not phone.get_node("%CallPanel").visible or phone.get_node("%CallStatus").text != "LLAMADA ENTRANTE…":
		return _fail("la tarjeta de llamada no apareció sonando")
	if phone.get_node("%CallName").text != "LUCÍA QUISPE" or phone.get_node("%CallRole").text != "Sec. General · Sindicato Cráter":
		return _fail("la tarjeta no muestra nombre y cargo de Lucía")
	if phone.get_node("%CallPortrait").texture == null:
		return _fail("la tarjeta no tiene retrato")
	await _until_finished("INTRO_LLAMADA_LUCIA")
	if _log != ["call:LUCIA", "connected"] or seen["status"] != "EN LLAMADA":
		return _fail("secuencia de llamada incorrecta: %s / '%s'" % [_log, seen["status"]])
	if portrait_visible.get("LUCIA", true) or not portrait_visible.get("NASH", false):
		return _fail("retratos en subtítulos de la llamada: %s" % [portrait_visible])
	if phone.get_node("%CallStatus").text != "LLAMADA FINALIZADA":
		return _fail("la llamada no cerró con LLAMADA FINALIZADA")

	# --- 3. Subtítulo normal: el retrato aparece junto al texto
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("TERM_ANTICUCHERA")
	await get_tree().process_frame
	if not subtitles.get_node("%PortraitFrame").visible or subtitles.get_node("%Portrait").texture == null:
		return _fail("el subtítulo no muestra el retrato de la anticuchera")
	await _until_finished("TERM_ANTICUCHERA")

	# --- 4. Zoom del quiosco mientras habla Nash
	DialogueManager.play_node("TERM_QUIOSCO")
	await get_tree().process_frame
	if not zoom.visible or zoom.get_node("%ZoomTexture").texture == null:
		return _fail("el quiosco no mostró la portada ampliada")
	await _until_finished("TERM_QUIOSCO")
	if zoom.visible:
		return _fail("la portada ampliada no se ocultó al terminar el nodo")

	# --- 5. Línea de traducción: solo se ve con la Visión activa
	var translation: Label = subtitles.get_node("%TranslationLabel")
	GameFlow.set_vision_active(false)
	DialogueManager.speed_scale = 5.0  # el nodo dura ~3.5 s: da tiempo a activar la Visión a mitad
	DialogueManager.play_node("SALA_VISION")
	await get_tree().create_timer(0.5).timeout
	if translation.visible:
		return _fail("la traducción se mostró sin Visión")
	GameFlow.set_vision_active(true)
	if not translation.visible or translation.text == "" or translation.text.begins_with("En simple") or not subtitles.get_node("%SubtitleBox/TextBox/TranslationRow/TranslationTag").is_visible_in_tree():
		return _fail("la traducción no apareció al activar la Visión: '%s'" % translation.text)
	await _until_finished("SALA_VISION")
	GameFlow.set_vision_active(false)
	DialogueManager.speed_scale = 50.0

	# --- 6. Panel "LO QUE ESTÁ EN JUEGO" antes de la decisión
	DialogueManager.play_node("SALA_D1")
	await get_tree().create_timer(0.1).timeout  # la pausa del plano del vidrio (lingerSeconds) pasa antes del panel
	var panel: Control = stakes.get_node("%StakesPanel")
	if not panel.visible or stakes.get_node("%StakesRows").get_child_count() != 3:
		return _fail("el panel de apuestas no mostró 3 barras")
	var shown_value: Dictionary = DialogueManager.get_ending("END_PAZFRIA")
	var company_row: Node = stakes.get_node("%StakesRows").get_child(0)
	if not str(company_row.get_child(0).get_child(1).text).begins_with("%d" % shown_value["company"]):
		return _fail("la barra Empresa no muestra %d" % shown_value["company"])
	await get_tree().create_timer(0.5).timeout
	DialogueManager.choose(1)
	if panel.visible:
		return _fail("el panel de apuestas no se ocultó al decidir")

	print("PASS  UI: retratos, llamada GTA, zoom del quiosco, traducción en la Visión y panel de apuestas")
	get_tree().quit(0)


func _until_finished(node_id: String) -> void:
	while true:
		var finished: String = await DialogueManager.node_finished
		if finished == node_id:
			return


func _fail(reason: String) -> void:
	print("FAIL  UI: ", reason)
	get_tree().quit(1)
