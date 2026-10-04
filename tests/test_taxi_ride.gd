extends Node
## Recorrido completo del taxi con un "jugador" automático (acelerador a fondo y machacando ESPACIO en el QTE):
##   Wilmer dice "Agárrese, causa." -> el jugador maneja -> combi -> castillo -> QTE -> fin del tramo -> volquete -> llegada
## y que al llegar el flujo pide la transición a PARAGSHA.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestTaxiRide.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const EXPECTED_ORDER := [
	"TAXI_AGARRESE", "drive_started", "TAXI_COMBI", "TAXI_LOURDES", "TAXI_QTE_OK", "drive_ended",
	"TAXI_VOLQUETE", "TAXI_LLEGADA",
]
const FORBIDDEN := ["TAXI_LLAMADA_WILMER", "TAXI_LLAMADA_WILMER_FIN"]  # ya no existen: Nash no maneja
const MAX_SECONDS := 150.0  # tiempo simulado

var _log: Array = []
var _sim_time := 0.0
var _drive_start_time := -1.0
var _drive_end_time := -1.0
var _done := false


func _ready() -> void:
	DialogueManager.node_started.connect(func(id: String) -> void: _log.append(id))
	GameFlow.transition_started.connect(_on_transition_started)
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(taxi)
	taxi.drive_started.connect(_on_drive_started)
	taxi.drive_ended.connect(_on_drive_ended)


func _process(delta: float) -> void:
	_sim_time += delta
	# ESPACIO machacado: una pulsación por fotograma mientras el QTE está activo
	if GameFlow.qte_active:
		var press := InputEventAction.new()
		press.action = "qte_press"
		press.pressed = true
		Input.parse_input_event(press)
	if _sim_time > MAX_SECONDS and not _done:
		_fail("timeout; visto: %s" % [_log])


func _on_drive_started() -> void:
	_drive_start_time = _sim_time
	_log.append("drive_started")
	Input.action_press("move_forward")


func _on_drive_ended() -> void:
	_drive_end_time = _sim_time
	_log.append("drive_ended")
	Input.action_release("move_forward")


# El cambio de escena libera esta prueba, así que se evalúa justo cuando arranca la transición.
func _on_transition_started(_scene_path: String, target_state: int) -> void:
	if _done:
		return
	if target_state != GameFlow.State.PARAGSHA:
		_fail("transición a un estado inesperado: %d" % target_state)
		return
	for id: String in FORBIDDEN:
		if _log.has(id) or DialogueManager.nodes.has(id):
			_fail("'%s' no debía existir" % id)
			return
	var last := -1
	for item in EXPECTED_ORDER:
		var idx := _log.find(item)
		if idx == -1:
			_fail("faltó '%s'; visto: %s" % [item, _log])
			return
		if idx <= last:
			_fail("'%s' llegó fuera de orden; visto: %s" % [item, _log])
			return
		last = idx
	var drive_seconds := _drive_end_time - _drive_start_time
	if drive_seconds < 8.0 or drive_seconds > 21.0:
		_fail("el tramo manejable duró %.2f s (esperado entre 8 y 21)" % drive_seconds)
		return
	_done = true
	print("PASS  taxi: Wilmer avisa, el jugador maneja %.1f s (castillo y QTE incluidos), volquete y llegada -> PARAGSHA" % drive_seconds)
	get_tree().quit(0)


func _fail(reason: String) -> void:
	_done = true
	Input.action_release("move_forward")
	print("FAIL  recorrido del taxi: ", reason)
	get_tree().quit(1)
