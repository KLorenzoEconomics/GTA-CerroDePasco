extends Node
## Tras el recibimiento de Lourdes (y su caminata a la escalera) Nash recupera el control: sin bloqueos y con las animaciones de caminar y correr.
## Ejecutar:  Godot --headless --path . res://tests/TestWalkAfterLourdes.tscn -- --no-voice
## Código de salida: 0 = PASS, 1 = FAIL.


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	ConsequenceManager.reset()
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await get_tree().process_frame
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(level)
	await get_tree().process_frame
	get_tree().current_scene = level
	await get_tree().create_timer(0.5).timeout
	DialogueManager.stop_dialogue()
	var trigger := level.get_node("Lobby/TriggerLourdes") as Area3D
	var nash0: Node3D = level.get_node("Player")
	DialogueManager.play_node("PAR_MINEROS")
	await get_tree().create_timer(0.3).timeout
	nash0.global_position = trigger.global_position  # entra al lobby mientras los mineros hablan: Lourdes los corta con un fundido
	await _until(func() -> bool: return level._lourdes_key != null, 5.0)
	Input.action_press("move_forward")  # el jugador sigue apretando las teclas durante toda la escena
	Input.action_press("run")
	if not await _until(func() -> bool: return level.lourdes_met, 40.0):
		return _fail("el recibimiento debía terminar")
	var nash: Node = level.get_node("Player")
	if not await _until(func() -> bool: return not GameFlow.is_player_locked() and not nash.scripted_motion, 25.0):
		return _fail("Nash debía recuperar el control (lock=%s scripted=%s)" % [GameFlow.is_player_locked(), nash.scripted_motion])
	Input.action_release("run")  # caminando: la animación de caminar; luego corriendo
	await get_tree().create_timer(0.6).timeout
	var ap: AnimationPlayer = nash.model.player
	var t0 := ap.current_animation_position
	await get_tree().create_timer(0.3).timeout
	print("anim ", ap.current_animation, " playing=", ap.is_playing(), " speed=", ap.speed_scale, " active=", ap.active, " dpos=", ap.current_animation_position - t0, " time_scale=", Engine.time_scale)
	var walk := String(nash.model.current())
	Input.action_press("run")
	await get_tree().create_timer(0.6).timeout
	var run := String(nash.model.current())
	Input.action_release("run")
	Input.action_release("move_forward")
	print("walk=", walk, " run=", run, " lock=", GameFlow.is_player_locked(), " dialog=", DialogueManager.current_node_id)
	if not walk.contains("walk") or not run.contains("run"):
		return _fail("Nash debía caminar y correr con animación (caminando: %s, corriendo: %s)" % [walk, run])
	print("PASS")
	get_tree().quit(0)


func _until(condition: Callable, timeout: float) -> bool:
	var waited := 0.0
	while waited < timeout:
		if condition.call():
			return true
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	return condition.call()


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	print("FAIL: ", message)
	get_tree().quit(1)
