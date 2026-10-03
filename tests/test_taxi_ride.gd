extends Node
## Recorrido completo del taxi (sin input del jugador): comprueba el orden
##   llamada de Wilmer -> el jugador recibe el volante 20 s -> Wilmer lo recupera -> castillo -> QTE -> volquete -> llegada
## y que al llegar el flujo pide la transición a PARAGSHA.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestTaxiRide.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const EXPECTED_ORDER := [
	"TAXI_COMBI", "TAXI_LLAMADA_WILMER", "drive_started", "TAXI_LLAMADA_WILMER_FIN", "drive_ended",
	"TAXI_LOURDES", "TAXI_QTE_FAIL", "TAXI_VOLQUETE", "TAXI_LLEGADA",
]
const MAX_SECONDS := 150.0  # tiempo simulado

var _log: Array = []
var _sim_time := 0.0
var _drive_start_time := -1.0
var _take_control_time := -1.0
var _done := false


func _ready() -> void:
	DialogueManager.node_started.connect(func(id: String) -> void: _log.append(id))
	DialogueManager.node_event.connect(_on_node_event)
	GameFlow.transition_started.connect(_on_transition_started)
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(taxi)
	taxi.drive_started.connect(_on_drive_started)
	taxi.drive_ended.connect(func() -> void: _log.append("drive_ended"))


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > MAX_SECONDS and not _done:
		_fail("timeout; visto: %s" % [_log])


func _on_drive_started() -> void:
	_drive_start_time = _sim_time
	_log.append("drive_started")


func _on_node_event(event_name: String, _node_id: String) -> void:
	if event_name == "take_control":
		_take_control_time = _sim_time


# El cambio de escena libera esta prueba, así que se evalúa justo cuando arranca la transición.
func _on_transition_started(_scene_path: String, target_state: int) -> void:
	if _done:
		return
	if target_state != GameFlow.State.PARAGSHA:
		_fail("transición a un estado inesperado: %d" % target_state)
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
	var drive_seconds := _take_control_time - _drive_start_time
	if drive_seconds < 19.5 or drive_seconds > 21.0:
		_fail("el tramo manejable duró %.2f s (esperado ~20)" % drive_seconds)
		return
	_done = true
	print("PASS  taxi: volante %.1f s y recuperado antes del volquete -> transición a PARAGSHA" % drive_seconds)
	get_tree().quit(0)


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  recorrido del taxi: ", reason)
	get_tree().quit(1)
