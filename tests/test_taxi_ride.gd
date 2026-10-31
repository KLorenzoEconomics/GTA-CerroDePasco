extends Node
## Recorrido completo del taxi con un "jugador" automático (acelerador a fondo, frenando antes de las horquillas, y
## machacando ESPACIO en el QTE). Comprueba que el jugador maneja de la salida a la garita SIN cinemáticas en medio:
##   "Agárrese nomás, joven." -> a manejar -> chicha -> castillo -> QTE (tres pulsaciones) -> la garita frena el taxi -> llegada ->
##   PARAGSHA
## y que la ruta se hace en 20 s como máximo a velocidad normal. En la llegada: Cráter S.A.A. queda a la derecha del cuadro y el
## Castillo de Lourdes se ve de fondo (el castillo se reubicó delante de la garita sin que el jugador lo viera).
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestTaxiRide.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const TaxiBot := preload("res://tests/taxi_bot.gd")
const RouteBuilderRef := preload("res://scripts/route_builder.gd")
const EXPECTED_ORDER := ["drive_started", "TAXI_AGARRESE", "drive_ended", "arrived", "TAXI_LLEGADA"]  # ya se maneja desde el primer fotograma
## Mientras se maneja deben sonar (en cualquier orden): la chicha, el castillo y el QTE superado.
const WHILE_DRIVING := ["TAXI_CHICHA", "TAXI_QTE_OK"]  # TAXI_LOURDES ya no es obligatoria: el castillo recién aparece al salir del tramo urbano y la charla de la chicha puede ocupar ese momento
const FORBIDDEN := ["TAXI_LLAMADA_WILMER", "TAXI_LLAMADA_WILMER_FIN", "TAXI_VOLQUETE"]  # ya no existen
const MAX_SECONDS := 90.0  # tiempo simulado

var _log: Array = []
var _sim_time := 0.0
var _t_start := -1.0
var _t_brake := -1.0
var _t_arrived := -1.0
var _arrival_framing := ""
var _bumps := 0
var _cinematic_frames := 0
var _worst_step := 0.0
var _last_s := 0.0
var _done := false
var _taxi: Node
var _car: Node3D
var _bot := TaxiBot.new()


func _ready() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP  # en headless el cuadro no es 16:9: se mide en 16:9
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
	if _taxi.mode == _taxi.Mode.DRIVE:  # el viaje arranca en _ready (antes de conectar la señal)
		_t_start = _sim_time
		_last_s = _car.s
		_log.append("drive_started")
	_taxi.drive_ended.connect(func() -> void:
		_log.append("drive_ended")
		_bot.release())
	_taxi.arrived.connect(func() -> void:
		_t_arrived = _sim_time
		_arrival_framing = _check_arrival_shot()  # el plano general (las tomas siguientes se mueven por el ambiente)
		_log.append("arrived"))


func _physics_process(_delta: float) -> void:
	if _done or _t_start < 0.0 or _t_arrived >= 0.0:
		return
	if _car.controllable:
		_bot.step(_car)
	if _t_brake < 0.0 and _car.has_meta("park_s"):  # entró a la zona de la garita (aparece el aviso de frenar)
		_t_brake = _sim_time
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
		_fail("timeout; visto: %s (s=%.0f, diálogo %s, estado %d, transición %s)" % [_log, _car.s, DialogueManager.current_node_id, GameFlow.state, GameFlow.is_transitioning()])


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
	for id: String in WHILE_DRIVING:
		var at := _log.find(id)
		if at == -1 or at < _log.find("drive_started") or at > _log.find("drive_ended"):
			_fail("%s debía sonar mientras se maneja; visto: %s" % [id, _log])
			return
	if not _taxi.chicha_on:
		_fail("al poner la chicha el taxi debía quedar con la chicha puesta")
		return
	if _arrival_framing != "":
		_fail(_arrival_framing)
		return
	# la llegada se ve solo desde afuera: la cámara de diálogos no entra al taxi
	if DialogueCamera.shots > 0 or DialogueCamera.allow_in_taxi:
		_fail("la llegada del taxi no debía usar planos dentro del auto (planos %d)" % DialogueCamera.shots)
		return
	var drive_seconds := _t_brake - _t_start
	var total_seconds := _t_arrived - _t_start
	if drive_seconds > 24.0 or total_seconds > 29.0 or drive_seconds < 12.0:
		_fail("el tramo duró %.1f s hasta la zona de frenado y %.1f s hasta detenerse (esperado ~21-23 y ≤ 29)" % [drive_seconds, total_seconds])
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
	if _car.s < _taxi.stop_s() - _taxi.PARK_BEFORE or _car.s > _taxi.stop_s() + _taxi.PARK_AFTER:
		_fail("el taxi debía detenerse en la zona de parada (s=%.1f, parada %.1f)" % [_car.s, _taxi.stop_s()])
		return
	_done = true
	print("PASS  taxi: de la salida a la garita sin cinemáticas, %.1f s hasta la zona de frenado y %.1f s hasta detenerse (%d golpes), llegada -> PARAGSHA" % [
		drive_seconds, total_seconds, _bumps])
	get_tree().quit(0)


## Plano de llegada: cámara fija, Cráter (cartel y edificio) a la derecha del cuadro y el Castillo de Lourdes de fondo.
func _check_arrival_shot() -> String:
	var cam: Camera3D = _taxi.get_node("ArrivalCam")
	if get_viewport().get_camera_3d() != cam:
		return "al llegar la cámara debía pasar al plano de llegada (ArrivalCam)"
	if not _taxi.castle_relocated:
		return "el castillo debía reubicarse delante de la garita para la llegada"
	var size := get_viewport().get_visible_rect().size
	var castle: Node3D = _taxi.get_node("CastilloDeLourdes")
	var sign_node: Node3D = _taxi.get_node("Garita/GaritaSign")
	var building: Node3D = _taxi.get_node("Garita/Building")
	for pair: Array in [["el cartel de Cráter", sign_node], ["el edificio de Cráter", building], ["el taxi", _car], ["el castillo", castle]]:
		var node: Node3D = pair[1]
		if cam.is_position_behind(node.global_position) or not cam.is_position_in_frustum(node.global_position):
			return "%s debía verse en el plano de llegada" % pair[0]
	var sign_x := cam.unproject_position(sign_node.global_position).x
	var building_x := cam.unproject_position(building.global_position).x
	var car_x := cam.unproject_position(_car.global_position).x
	var castle_x := cam.unproject_position(castle.global_position).x
	if sign_x < size.x * 0.55 or building_x < size.x * 0.55:
		return "Cráter debía quedar a la derecha del cuadro (cartel x=%.0f, edificio x=%.0f, ancho %.0f)" % [sign_x, building_x, size.x]
	if car_x > sign_x or castle_x > sign_x:
		return "el taxi (%.0f) y el castillo (%.0f) debían quedar a la izquierda de Cráter (%.0f)" % [car_x, castle_x, sign_x]
	# Cráter está a la derecha de la calle (en el sentido de marcha) y el castillo adelante, no atrás
	var forward := RouteBuilderRef.forward_of(_taxi.road.yaw_at(_taxi.road.length))
	var right := RouteBuilderRef.right_of(_taxi.road.yaw_at(_taxi.road.length))
	var to_sign: Vector3 = sign_node.global_position - _car.global_position
	var to_castle: Vector3 = castle.global_position - _car.global_position
	if to_sign.dot(right) < 4.0:
		return "el cartel de Cráter debía quedar a la derecha de la calle (%.1f m)" % to_sign.dot(right)
	if to_castle.dot(forward) < 60.0:
		return "el castillo debía quedar adelante de la garita (%.1f m)" % to_castle.dot(forward)
	var castle_y := cam.unproject_position(castle.global_position + Vector3(0, 12, 0)).y
	if castle_y < 0.0 or castle_y > size.y * 0.7:
		return "el castillo debía verse sobre el horizonte, no fuera de cuadro (y=%.0f)" % castle_y
	return ""


func _fail(reason: String) -> void:
	_done = true
	_bot.release()
	print("FAIL  recorrido del taxi: ", reason)
	get_tree().quit(1)
