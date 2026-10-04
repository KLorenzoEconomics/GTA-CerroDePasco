extends Node
## Elecciones con tiempo y panel "LO QUE ESTÁ EN JUEGO" antes de cada decisión.
##  - SALA_D1: el panel de apuestas llega ANTES de las opciones; al agotarse el tiempo se toma la opción B
##    (timeoutChoice = 1): resta 4 al Termómetro Social (78 -> 74) y lleva a END_PAZFRIA.
##  - La opción C lleva a SALA_PROPUESTA (68) y de ahí a SALA_D2, que también muestra el panel; si se agota
##    el tiempo se toma "Esperar" -> END_ORGULLO.
## Ejecutar:  Godot --headless --path . res://tests/TestChoices.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _phase := 0
var _stakes_before_choices := false
var _stakes_nodes: Array = []


func _ready() -> void:
	DialogueManager.speed_scale = 50.0
	GameFlow.loading_seconds = 100.0
	# Elegir un final dispara el estado ENDING, que en el juego vive en la escena de Paragsha. La prueba finge ser
	# esa escena para que GameFlow no la cambie (y la libere) a mitad de la prueba.
	var stage := Node.new()
	stage.scene_file_path = "res://scenes/Paragsha.tscn"
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	ConsequenceManager.reset()
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.stakes_presented.connect(_on_stakes_presented)
	DialogueManager.choices_presented.connect(_on_choices_presented)
	DialogueManager.play_node("SALA_D1")
	await get_tree().create_timer(10.0).timeout
	_fail("timeout en fase %d" % _phase)


func _on_stakes_presented(stakes: Dictionary, node_id: String) -> void:
	_stakes_before_choices = true
	_stakes_nodes.append(node_id)
	for key in ["value", "marker"]:
		if not DialogueManager.endings.has(str(stakes.get(key, ""))):
			_fail("%s: stakes.%s apunta a un final que no existe" % [node_id, key])


func _on_choices_presented(choices: Array, time_limit: float) -> void:
	if not _stakes_before_choices:
		_fail("las opciones llegaron sin mostrar antes el panel de apuestas")
		return
	_stakes_before_choices = false  # cada decisión debe traer su propio panel
	var current := DialogueManager.current_node_id
	if current == "SALA_D1" and (choices.size() != 3 or time_limit != 6.0):
		_fail("SALA_D1 debía tener 3 opciones y 6 s; llegó %d / %s" % [choices.size(), time_limit])
	elif current == "SALA_D1" and _phase == 1:
		DialogueManager.choose(2)  # opción C: el acuerdo donde los dos ganan más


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
		_phase = 2  # SALA_PROPUESTA encadena SALA_D2; sin elegir, se agota el tiempo
	elif _phase == 2 and node_id == "END_ORGULLO":
		if _stakes_nodes != ["SALA_D1", "SALA_D1", "SALA_D2"]:
			_fail("el panel de apuestas debía salir antes de D1, D1 y D2; salió en %s" % [_stakes_nodes])
			return
		print("PASS  elecciones: apuestas antes de cada decisión; timeout -> END_PAZFRIA (74); C -> SALA_PROPUESTA (68); D2 sin elegir -> END_ORGULLO")
		get_tree().quit(0)


func _fail(reason: String) -> void:
	print("FAIL  elecciones: ", reason)
	get_tree().quit(1)
