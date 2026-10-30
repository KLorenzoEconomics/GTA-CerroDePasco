extends Node
## Al entrar a la oficina los mineros de la entrada (PAR_MINEROS) se cortan con un fundido (la voz baja y el subtítulo se desvanece, sin golpe) y
## Lourdes recibe a Nash de inmediato (PAR_LOURDES), sin esperar a que los mineros terminen. Un diálogo que no es de los mineros no se corta.
## Ejecutar:  Godot --headless --path . res://tests/TestOfficeEntry.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _fading := 0.0
var _seen: Array[String] = []


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	ConsequenceManager.reset()
	MissionClock.reset()
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await get_tree().process_frame
	DialogueManager.dialogue_fading.connect(func(seconds: float) -> void: _fading = seconds)
	DialogueManager.node_started.connect(func(id: String) -> void: _seen.append(id))

	# 1. Mineros hablando (a media conversación) y Nash entra a la oficina: fundido y Lourdes empieza ya
	var level := await _new_level()
	var trigger := level.get_node("Lobby/TriggerLourdes") as Area3D
	if not (trigger.get("interrupts") as PackedStringArray).has("PAR_MINEROS"):
		return _fail("el disparo de Lourdes debía poder cortar a los mineros")
	var player := level.get_node("Player") as Node3D
	_seen.clear()
	DialogueManager.play_node("PAR_MINEROS")
	await get_tree().create_timer(1.0).timeout
	if DialogueManager.current_node_id != "PAR_MINEROS":
		return _fail("PAR_MINEROS debía seguir hablando (nodo: %s)" % DialogueManager.current_node_id)
	var started := Time.get_ticks_msec()
	trigger.call("_on_body_entered", player)
	await get_tree().process_frame
	if _fading <= 0.0:
		return _fail("el corte debía ser con un fundido (dialogue_fading), no seco")
	if DialogueManager.current_node_id != "PAR_MINEROS":
		return _fail("durante el fundido los mineros siguen (la voz baja, no se corta de golpe)")
	if not await _until(func() -> bool: return DialogueManager.current_node_id == "PAR_LOURDES", 3.0):
		return _fail("tras el fundido debía empezar PAR_LOURDES (nodo: %s, vistos %s)" % [DialogueManager.current_node_id, _seen])
	var took := float(Time.get_ticks_msec() - started) / 1000.0
	if took > 1.2:
		return _fail("Lourdes debía empezar casi de inmediato, no esperar a los mineros (%.2f s)" % took)
	var subtitles := GameFlow.get_node_or_null("Subtitles")
	if subtitles != null and subtitles.get("_box") != null and float((subtitles._box as Control).modulate.a) < 0.99:
		return _fail("el subtítulo de Lourdes debía verse completo (alfa %.2f)" % (subtitles._box as Control).modulate.a)
	if _seen.has("PAR_MINEROS_03") or _seen.count("PAR_LOURDES") != 1:
		return _fail("los mineros no debían seguir ni Lourdes repetirse (%s)" % [_seen])
	DialogueManager.stop_dialogue()
	await _free_level(level)

	# 2. Si lo que suena no son los mineros, Lourdes espera su turno (no corta cualquier diálogo)
	_seen.clear()
	_fading = 0.0
	level = await _new_level()
	trigger = level.get_node("Lobby/TriggerLourdes") as Area3D
	player = level.get_node("Player") as Node3D
	DialogueManager.play_node("PAR_LOURDES_ESPERA_1")
	trigger.call("_on_body_entered", player)
	await get_tree().create_timer(0.3).timeout
	if _fading > 0.0 or DialogueManager.current_node_id != "PAR_LOURDES_ESPERA_1":
		return _fail("un diálogo ajeno a los mineros no debía cortarse")
	DialogueManager.stop_dialogue()
	await _free_level(level)

	# 3. Sin nadie hablando, Lourdes empieza en el acto y sin fundido
	_seen.clear()
	_fading = 0.0
	level = await _new_level()
	trigger = level.get_node("Lobby/TriggerLourdes") as Area3D
	player = level.get_node("Player") as Node3D
	trigger.call("_on_body_entered", player)
	await get_tree().process_frame
	if DialogueManager.current_node_id != "PAR_LOURDES" or _fading > 0.0:
		return _fail("sin nadie hablando Lourdes debía empezar en el acto (nodo: %s)" % DialogueManager.current_node_id)
	DialogueManager.stop_dialogue()
	await _free_level(level)

	print("PASS  al entrar a la oficina los mineros se cortan con un fundido y Lourdes empieza de inmediato")
	get_tree().quit(0)


func _new_level() -> Node:
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(level)
	await get_tree().process_frame
	get_tree().current_scene = level
	await get_tree().create_timer(0.5).timeout
	DialogueManager.stop_dialogue()
	return level


func _free_level(level: Node) -> void:
	level.queue_free()
	await get_tree().process_frame


func _until(condition: Callable, timeout: float) -> bool:
	var waited := 0.0
	while waited < timeout:
		if condition.call():
			return true
		await get_tree().create_timer(0.05).timeout
		waited += 0.05
	return condition.call()


func _fail(msg: String) -> void:
	push_error("FAIL  " + msg)
	print("FAIL  " + msg)
	get_tree().quit(1)
