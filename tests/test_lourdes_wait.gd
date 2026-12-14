extends Node
## Lourdes espera a Nash al pie de la escalera y ya no suben solos: si Nash no sube le insiste dos veces (PAR_LOURDES_ESPERA_1 y _2) y
## luego sube sola (PAR_LOURDES_SUBE_SOLA: llega tarde, flag LlegoTarde); al subir después, Lourdes lo recibe en la sala con
## SALA_LOURDES_REPROCHE y la reunión sigue con las ramas _TARDE. Si Nash sube a tiempo no hay recordatorios y arranca SALA_01.
## Ejecutar:  Godot --headless --path . res://tests/TestLourdesWait.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _seen: Array[String] = []


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	ConsequenceManager.reset()
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await get_tree().process_frame
	DialogueManager.line_started.connect(func(_s: String, _t: String, _d: float, _th: bool) -> void:
		var id := DialogueManager.current_node_id
		if _seen.is_empty() or _seen.back() != id:
			_seen.append(id))

	# 0. El recibimiento se filma: planos propios sin HUD, Nash llega a su marca y al terminar vuelve el juego
	var level := await _new_level()
	DialogueManager.play_node("PAR_LOURDES")
	if not await _until(func() -> bool: return DialogueCamera.active, 5.0):
		return _fail("el recibimiento de Lourdes debía tener sus planos")
	if DialogueCamera.last_kind != "scene" or (GameFlow.get_node("HUD") as CanvasLayer).visible:
		return _fail("el recibimiento debía ir con sus planos filmados y sin HUD (plano: %s)" % DialogueCamera.last_kind)
	if not await _until(func() -> bool: return level.lourdes_met, 40.0):
		return _fail("el recibimiento debía terminar")
	var nash: Node3D = level.get_node("Player")
	if Vector2(nash.global_position.x - level.LOURDES_TALK_MARK.x, nash.global_position.z - level.LOURDES_TALK_MARK.z).length() > 0.1:
		return _fail("Nash debía quedar en su marca frente a Lourdes (%s)" % nash.global_position)
	if not (GameFlow.get_node("HUD") as CanvasLayer).visible or not DialogueCamera.scene_shots.is_empty():
		return _fail("al terminar el recibimiento debía volver el HUD")
	if not await _until(func() -> bool: return not DialogueCamera.active and not GameFlow.focus_lock, 5.0):
		return _fail("al terminar el recibimiento la cámara debía volver al jugador")
	DialogueManager.stop_dialogue()
	await _free_level(level)

	# 1. Nash sube a tiempo: ni un recordatorio, y la sala arranca con SALA_01
	_seen.clear()
	level = await _new_level()
	level.lourdes_met = true
	level._lourdes_waits_for_nash()  # corre en segundo plano
	level._on_elevator_used(null)
	if not await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 30.0):
		return _fail("subiendo a tiempo debía arrancar SALA_01 (nodo: %s)" % DialogueManager.current_node_id)
	if _seen.any(func(id: String) -> bool: return id.begins_with("PAR_LOURDES_ESPERA") or id == "PAR_LOURDES_SUBE_SOLA"):
		return _fail("subiendo a tiempo Lourdes no debía insistir (%s)" % [_seen])
	DialogueManager.stop_dialogue()
	await _free_level(level)

	# 2. Nash no sube: dos recordatorios, Lourdes se va sola y llega tarde
	_seen.clear()
	Engine.time_scale = 8.0
	level = await _new_level()
	level.lourdes_met = true
	MissionClock.reset()  # tras hablar con Lourdes ya es NEGOTIATION: el reloj está quieto
	var clock_start := MissionClock.minutes
	level._lourdes_waits_for_nash()
	if not await _until(func() -> bool: return level.lourdes_left, 700.0):
		Engine.time_scale = 1.0
		return _fail("Lourdes debía subir sola si Nash no sube (nodos: %s, ahora: %s, left: %s)" % [_seen, DialogueManager.current_node_id, level.lourdes_left])
	Engine.time_scale = 1.0
	var order := _seen.filter(func(id: String) -> bool: return id.begins_with("PAR_LOURDES_"))
	if order != ["PAR_LOURDES_ESPERA_1", "PAR_LOURDES_ESPERA_2", "PAR_LOURDES_SUBE_SOLA"]:
		return _fail("el orden debía ser ESPERA_1, ESPERA_2, SUBE_SOLA (fue %s)" % [order])
	if not ConsequenceManager.has_flag("LlegoTarde"):
		return _fail("al irse sola Lourdes, Nash debía quedar con LlegoTarde")
	# sube la escalera a la vista (no se esfuma al pie): se la ve a media escalera y desaparece recién en la puerta de la sala
	var lobby_lourdes := level.get_node("Lobby/Lourdes") as Node3D
	var seen_mid := {"y": 0.0}
	if not await _until(func() -> bool:
			if lobby_lourdes.visible:
				seen_mid["y"] = maxf(seen_mid["y"], lobby_lourdes.global_position.y)
			return not lobby_lourdes.visible, 40.0):  # sube, abre la puerta, entra y la cierra: ~18 s
		return _fail("Lourdes debía subir hasta la sala y desaparecer por la puerta")
	if seen_mid["y"] < 3.5:
		return _fail("Lourdes debía subir la escalera a la vista (llegó a y=%.2f antes de desaparecer)" % seen_mid["y"])
	if MissionClock.minutes - clock_start < float(level.LOURDES_LEFT_MINUTES) - 0.5:
		return _fail("mientras Lourdes sube sola el reloj debía ganar %d min aunque esté detenido (ganó %.1f)" % [int(level.LOURDES_LEFT_MINUTES), MissionClock.minutes - clock_start])

	# 3. Nash sube después: la encuentra arriba y lo recibe con el reproche
	DialogueManager.stop_dialogue()
	level._on_elevator_used(null)
	if not await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_LOURDES_REPROCHE", 30.0):
		return _fail("subiendo tarde debía arrancar SALA_LOURDES_REPROCHE (nodo: %s)" % DialogueManager.current_node_id)
	if level._sala_node("SALA_01") != "SALA_01_TARDE":
		return _fail("tras llegar tarde la sala debía seguir con SALA_01_TARDE")
	if GameFlow.objective != GameFlow.OBJECTIVES[GameFlow.State.NEGOTIATION]:
		return _fail("ya en la sala el objetivo no debía seguir pidiendo subir (dice '%s')" % GameFlow.objective)
	DialogueManager.stop_dialogue()
	await _free_level(level)
	ConsequenceManager.reset()
	print("PASS  Lourdes en la escalera: no suben solos, insiste dos veces y se va sola (llega tarde); arriba lo recibe con el reproche; a tiempo no insiste")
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
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	return condition.call()


func _fail(msg: String) -> void:
	Engine.time_scale = 1.0
	push_error("FAIL  " + msg)
	print("FAIL  " + msg)
	get_tree().quit(1)
