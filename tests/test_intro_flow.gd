extends Node
## Arranque de la misión en el terminal: INTRO_00 (títulos) -> INTRO_01 (locutor) -> INTRO_LLAMADA_LUCIA (llamada)
## y luego el estado TERMINAL: el jugador recupera el control y el HUD pide "Toma un taxi a Paragsha".
## Ejecutar:  Godot --headless --path . res://tests/TestIntroFlow.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _started: Array = []
var _locked_during_call := false


func _ready() -> void:
	DialogueManager.speed_scale = 50.0
	GameFlow.loading_seconds = 100.0
	DialogueManager.node_started.connect(func(id: String) -> void: _started.append(id))
	DialogueManager.call_connected.connect(func(_id: String) -> void: _locked_during_call = GameFlow.is_player_locked())
	GameFlow.state_changed.connect(_on_state_changed)
	# El terminal debe ser la escena actual (como en el juego); si no, GameFlow haría una transición de escena.
	var terminal: Node = (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(terminal)
	await get_tree().process_frame
	get_tree().current_scene = terminal
	await get_tree().create_timer(15.0).timeout
	_fail("timeout; nodos: %s, estado %d" % [_started, GameFlow.state])


func _on_state_changed(new_state: int, _old_state: int) -> void:
	if new_state != GameFlow.State.TERMINAL:
		return
	if _started != ["INTRO_00", "INTRO_01", "INTRO_LLAMADA_LUCIA"]:
		return _fail("orden de la intro inesperado: %s" % [_started])
	if not _locked_during_call:
		return _fail("el jugador debía estar bloqueado durante la llamada del bus")
	if GameFlow.cinematic_lock:
		return _fail("al pasar a TERMINAL el jugador debía recuperar el control")
	if GameFlow.objective != "Toma un taxi a Paragsha":
		return _fail("objetivo incorrecto: '%s'" % GameFlow.objective)
	print("PASS  intro: títulos -> locutor -> llamada de Lucía -> el jugador recupera el control (objetivo: %s)" % GameFlow.objective)
	get_tree().quit(0)


func _fail(reason: String) -> void:
	print("FAIL  intro: ", reason)
	get_tree().quit(1)
