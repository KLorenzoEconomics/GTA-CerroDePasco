extends Node
## Recorrido completo del taxi con un "jugador" automático (acelerador a fondo, frenando antes de las horquillas, y
## machacando ESPACIO en el QTE). Comprueba que el jugador maneja de la salida a la garita SIN cinemáticas en medio:
##   "Agárrese, causa." -> a manejar -> castillo -> combi -> QTE -> la garita frena el taxi -> llegada -> PARAGSHA
## y que la ruta se hace en 20 s como máximo a velocidad normal.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestTaxiRide.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const TaxiBot := preload("res://tests/taxi_bot.gd")
const EXPECTED_ORDER := ["TAXI_AGARRESE", "drive_started", "TAXI_LOURDES", "TAXI_QTE_OK", "drive_ended", "arrived", "TAXI_LLEGADA"]
const FORBIDDEN := ["TAXI_LLAMADA_WILMER", "TAXI_LLAMADA_WILMER_FIN", "TAXI_VOLQUETE"]  # ya no existen
const MAX_SECONDS := 90.0  # tiempo simulado

var _log: Array = []
var _sim_time := 0.0
var _t_start := -1.0
var _t_brake := -1.0
var _t_arrived := -1.0
var _bumps := 0
var _cinematic_frames := 0
var _worst_step := 0.0
var _last_s := 0.0
var _done := false
var _taxi: Node
var _car: Node3D
var _bot := TaxiBot.new()


func _ready() -> void:
	DialogueManager.node_started.connect(func(id: String) -> void: _log.append(id))
	GameFlow.transition_started.connect(_on_transition_started)
	_taxi = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(_taxi)
	_car = _taxi.get_node("DriveTaxi")
	_car.get_node("Hitbox").collision_mask = 0  # el tráfico se prueba en TestDrive; aquí solo el recorrido
	_car.bumped.connect(func() -> void: _bumps += 1)
	_taxi.drive_started.connect(func() -> void:
		_t_start = _sim_time
		_last_s = _car.s
		_log.append("drive_started"))
	_taxi.drive_ended.connect(func() -> void:
		_t_brake = _sim_time
		_log.append("drive_ended")
		_bot.release())
	_taxi.arrived.connect(func() -> void:
		_t_arrived = _sim_time
		_log.append("arrived"))


func _physics_process(_delta: float) -> void:
	if _done or _t_start < 0.0 or _t_arrived >= 0.0:
		return
	if _car.controllable:
		_bot.step(_car)
	# la ruta se hace de corrido: sin saltos de posición ni cinemáticas
	_worst_step = maxf(_worst_step, absf(_car.s - _last_s))
	_last_s = _car.s
	if GameFlow.is_cinematic():
		_cinematic_frames += 1


func _process(delta: float) -> void:
	_sim_time += delta
	# ESPACIO machacado: una pulsación por fotograma mientras el QTE está activo
	if GameFlow.qte_active:
		var press := InputEventAction.new()
		press.action = "qte_press"
		press.pressed = true
		Input.parse_input_event(press)
	if _sim_time > MAX_SECONDS and not _done:
		_fail("timeout; visto: %s (s=%.0f)" % [_log, _car.s])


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
	var combi := _log.find("TAXI_COMBI")
	if combi == -1 or combi < _log.find("drive_started") or combi > _log.find("drive_ended"):
		_fail("TAXI_COMBI debía sonar mientras se maneja; visto: %s" % [_log])
		return
	var drive_seconds := _t_brake - _t_start
	var total_seconds := _t_arrived - _t_start
	if drive_seconds > 19.0 or total_seconds > 23.0 or drive_seconds < 12.0:
		_fail("el tramo duró %.1f s hasta la zona de frenado y %.1f s hasta detenerse (esperado ~17-19 y ≤ 23)" % [drive_seconds, total_seconds])
		return
	if _cinematic_frames > 0:
		_fail("hubo %d fotogramas de cinemática mientras se manejaba" % _cinematic_frames)
		return
	if _worst_step > 0.7:
		_fail("el auto dio un salto de %.2f m en un fotograma (la ruta debe ser continua)" % _worst_step)
		return
	if _bumps > 2:
		_fail("el piloto automático chocó %d veces con los rieles: la ruta debía poder manejarse" % _bumps)
		return
	if absf(_car.s - _taxi.stop_s()) > 1.6:
		_fail("el taxi debía detenerse en la línea de parada (s=%.1f, parada %.1f)" % [_car.s, _taxi.stop_s()])
		return
	_done = true
	print("PASS  taxi: de la salida a la garita sin cinemáticas, %.1f s hasta la zona de frenado y %.1f s hasta detenerse (%d golpes), llegada -> PARAGSHA" % [
		drive_seconds, total_seconds, _bumps])
	get_tree().quit(0)


func _fail(reason: String) -> void:
	_done = true
	_bot.release()
	print("FAIL  recorrido del taxi: ", reason)
	get_tree().quit(1)
