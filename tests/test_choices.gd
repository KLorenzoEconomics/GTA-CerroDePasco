extends Node
## Elecciones con tiempo: al agotarse el tiempo de SALA_D1 se toma la opción B (timeoutChoice = 1),
## que resta 4 al Termómetro Social (78 -> 74) y lleva a END_PAZFRIA; la opción C lleva a SALA_PROPUESTA.
## Ejecutar:  Godot --headless --path . res://tests/TestChoices.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _phase := 0


func _ready() -> void:
	DialogueManager.speed_scale = 50.0
	GameFlow.loading_seconds = 100.0  # elegir un final dispara el estado ENDING; no queremos cambiar de escena
	ConsequenceManager.reset()
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.choices_presented.connect(_on_choices_presented)
	DialogueManager.play_node("SALA_D1")
	await get_tree().create_timer(10.0).timeout
	_fail("timeout en fase %d" % _phase)


func _on_choices_presented(choices: Array, time_limit: float) -> void:
	if choices.size() != 3 or time_limit != 6.0:
		_fail("SALA_D1 debía tener 3 opciones y 6 s; llegó %d / %s" % [choices.size(), time_limit])
	elif _phase == 1:
		DialogueManager.choose(2)  # opción C


func _on_node_started(node_id: String) -> void:
	if _phase == 0 and node_id == "END_PAZFRIA":
		if not is_equal_approx(ConsequenceManager.thermometer, 74.0):
			_fail("termómetro %.1f, esperado 74" % ConsequenceManager.thermometer)
			return
		_phase = 1
		ConsequenceManager.reset()
		DialogueManager.stop_dialogue()
		DialogueManager.play_node("SALA_D1")
	elif _phase == 1 and node_id == "SALA_PROPUESTA":
		if not is_equal_approx(ConsequenceManager.thermometer, 68.0):
			_fail("termómetro %.1f, esperado 68" % ConsequenceManager.thermometer)
			return
		print("PASS  elecciones: timeout -> END_PAZFRIA (74); opción C -> SALA_PROPUESTA (68)")
		get_tree().quit(0)


func _fail(reason: String) -> void:
	print("FAIL  elecciones: ", reason)
	get_tree().quit(1)
