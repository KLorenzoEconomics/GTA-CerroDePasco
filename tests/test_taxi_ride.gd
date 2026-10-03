extends Node
## Recorrido completo del taxi (sin jugador): comprueba que se disparan los eventos por distancia,
## que el QTE sin input cae en TAXI_QTE_FAIL y que al llegar el flujo pide la transición a PARAGSHA.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestTaxiRide.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const EXPECTED := ["TAXI_COMBI", "TAXI_LOURDES", "TAXI_QTE_FAIL", "TAXI_VOLQUETE", "TAXI_LLEGADA"]
const MAX_FRAMES := 7200  # 2 minutos simulados

var _started: Array = []
var _frames := 0
var _done := false


func _ready() -> void:
	DialogueManager.node_started.connect(func(id: String) -> void: _started.append(id))
	GameFlow.transition_started.connect(_on_transition_started)
	add_child((load("res://scenes/Taxi.tscn") as PackedScene).instantiate())


func _process(_delta: float) -> void:
	_frames += 1
	if _frames > MAX_FRAMES and not _done:
		_fail("timeout; nodos vistos: %s" % [_started])


# El cambio de escena libera esta prueba, así que se evalúa justo cuando arranca la transición.
func _on_transition_started(_scene_path: String, target_state: int) -> void:
	if _done:
		return
	if target_state != GameFlow.State.PARAGSHA:
		_fail("transición a un estado inesperado: %d" % target_state)
		return
	for id in EXPECTED:
		if not _started.has(id):
			_fail("faltó el nodo %s; vistos: %s" % [id, _started])
			return
	_done = true
	print("PASS  recorrido del taxi: %s -> transición a PARAGSHA" % ", ".join(_started))
	get_tree().quit(0)


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  recorrido del taxi: ", reason)
	get_tree().quit(1)
