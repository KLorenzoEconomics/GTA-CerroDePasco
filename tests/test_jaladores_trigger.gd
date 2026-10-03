extends Node
## Prueba de integración: carga Terminal.tscn, mete al jugador en el volumen de TERM_JALADORES
## y comprueba que el trigger automático arranca el nodo y se consume una sola vez.
## Ejecutar:  Godot --headless --path . res://tests/TestJaladoresTrigger.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const NODE_ID := "TERM_JALADORES"

var _started := false


func _ready() -> void:
	var terminal: Node = (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	add_child(terminal)
	await get_tree().process_frame
	await get_tree().process_frame

	# Terminal arranca en INTRO (texto de apertura): se corta para probar el trigger limpio.
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	DialogueManager.speed_scale = 50.0
	DialogueManager.node_started.connect(func(id: String) -> void: _started = _started or id == NODE_ID)

	var trigger: Area3D = terminal.get_node("TriggerJaladores")
	var player: CharacterBody3D = terminal.get_node("Player")
	if trigger.get("dialogue_node") != NODE_ID or not trigger.get("auto_trigger"):
		_fail("TriggerJaladores mal configurado")
		return

	# Lejos del trigger no debe disparar.
	await get_tree().create_timer(0.3).timeout
	if _started:
		_fail("el nodo arrancó sin que el jugador entrara al volumen")
		return

	player.global_position = trigger.global_position
	for i in 30:  # hasta ~0.5 s de física para el body_entered
		await get_tree().physics_frame
		if _started:
			break
	if not _started:
		_fail("el jugador entró al volumen y el nodo %s no arrancó" % NODE_ID)
		return

	# Una sola vez: salir y volver a entrar no repite.
	await get_tree().create_timer(2.0).timeout
	_started = false
	player.global_position = trigger.global_position + Vector3(0, 0, 25)
	await get_tree().create_timer(0.3).timeout
	player.global_position = trigger.global_position
	await get_tree().create_timer(0.8).timeout
	if _started:
		_fail("el trigger automático se disparó dos veces")
		return

	print("PASS  trigger automático de %s: dispara al entrar y solo una vez" % NODE_ID)
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("FAIL  trigger %s: %s" % [NODE_ID, reason])
	print("FAIL  trigger %s: %s" % [NODE_ID, reason])
	get_tree().quit(1)
