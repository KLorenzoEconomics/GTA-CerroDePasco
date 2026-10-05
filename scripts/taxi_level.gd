extends "res://scripts/level.gd"
## Viaje en taxi (L_Taxi). El jugador es WILMER, el taxista, y maneja de la salida a la garita SIN cinemáticas en medio:
##   1. Wilmer dice "Agárrese nomás, joven." (TAXI_AGARRESE; su "onFinish": "start_drive" suelta el volante).
##   2. El jugador maneja la ruta entera (route_builder.gd: curvas cerradas y abiertas, subidas y bajadas, tráfico en bucle:
##      buses y autos chicos como el de Wilmer). Por el camino Wilmer comenta con el lenguaje de la zona (todo sale del JSON):
##        * pone la chicha (TAXI_CHICHA), el Castillo de Lourdes lo comenta Nash (TAXI_LOURDES) y el QTE "¡MÁS RÁPIDO!"
##          (pulsar ESPACIO tres veces = empujón de velocidad) tiene prioridad sobre todo;
##        * tráfico en el camino -> TAXI_TRAFICO_1 / TAXI_TRAFICO_2 (se alternan);
##        * frenada fuerte -> TAXI_FRENO;
##        * choque (tráfico o riel) -> TAXI_CHOQUE_1 / TAXI_CHOQUE_2 (Wilmer protesta y Nash responde sin groserías);
##        * reloj en rojo (cerca de las 10:30 p.m.) -> TAXI_APURA.
##      A velocidad normal la ruta dura 20 s como máximo.
##   3. Al llegar a la entrada de Cráter S.A.A. (a la derecha de la calle) el taxi frena solo hasta la línea de parada y la
##      cámara pasa al plano de llegada (ArrivalCam): Cráter a la derecha y, al fondo, el Castillo de Lourdes. Sigue la escena
##      de llegada (TAXI_LLEGADA), que lleva a Paragsha.
##
## El Castillo de Lourdes está delante de la salida (se ve al arrancar y al salir de la primera horquilla). Cuando ya
## quedó atrás y fuera de cámara, se reubica en `castle_arrival_position`, delante de la garita: así queda de fondo en la
## llegada. El jugador nunca los ve a la vez.

signal drive_started
## El jugador pierde el control: el taxi entra en la zona de frenado de la garita.
signal drive_ended
## El taxi se detuvo en la línea de parada.
signal arrived

enum Mode { WAIT, DRIVE, STOPPING, ARRIVED }

@export_group("Tramo manejable")
## Velocidad "normal" de referencia (m/s, 72 km/h): la ruta está diseñada para durar 20 s como máximo a esa velocidad.
@export var normal_speed := 20.0
## Distancias de la calle (m) donde suenan el comentario del Castillo de Lourdes y el QTE (las fija dev/build_taxi.gd).
@export var castle_trigger_s := 12.0
@export var qte_trigger_s := 230.0
@export var qte_boost := 0.3
@export var qte_boost_seconds := 3.0
@export var intro_wait := 0.8
## Cuánto (rad) se abre la cámara de persecución hacia el tajo mientras la calle lo bordea.
@export var pit_look_yaw := 0.4
@export_group("Garita")
## El taxi se detiene a esta distancia (m) antes del final de la calle y empieza a frenar solo `brake_distance` antes.
@export var stop_margin := 7.0
@export var brake_distance := 55.0
@export_group("Llegada")
## Dónde reaparece el Castillo de Lourdes para el plano de llegada (lo fija dev/build_taxi.gd).
@export var castle_arrival_position := Vector3.ZERO
## El castillo solo se reubica cuando ya quedó atrás: pasada esta distancia de la calle y a más de ~80° del frente de la cámara.
@export var castle_relocate_after_s := 200.0
## Cuánto (m) avanza lentamente la cámara de llegada durante la escena.
@export var arrival_drift := 1.4
## El taxi se estaciona arrimado a la derecha (m desde el centro de la calle), junto a la entrada de Cráter.
@export var park_lateral := 2.0
@export_group("Reacciones de Wilmer")
## Segundos de manejo antes de poner la chicha, y antes de apurar si el reloj ya está en rojo.
@export var chicha_after := 1.2
@export var hurry_after := 1.0
## Un auto o bus "en el camino": a esta distancia (m) por delante y a menos de `traffic_lane` m de lado.
@export var traffic_reach := 16.0
@export var traffic_lane := 3.0
@export var traffic_cooldown := 7.0
## Frenada fuerte: pierde esta velocidad (m/s) en medio segundo, yendo a más de 12 m/s.
@export var hard_brake_drop := 8.0
@export var hard_brake_cooldown := 9.0
@export var crash_cooldown := 2.5

const CAMERA_OFFSET := Transform3D(Basis(Vector3.RIGHT, -0.17), Vector3(0, 3.0, 9.0))
const RoadModel := preload("res://scripts/road_model.gd")
const RouteBuilder := preload("res://scripts/route_builder.gd")
## Comentarios de Wilmer que un choque puede interrumpir (el QTE y la frase de arranque no).
const INTERRUPTIBLE := ["TAXI_CHICHA", "TAXI_TRAFICO_1", "TAXI_TRAFICO_2", "TAXI_FRENO", "TAXI_APURA", "TAXI_LOURDES",
	"TAXI_CHOQUE_1", "TAXI_CHOQUE_2"]

var mode := Mode.WAIT
var road: RefCounted
## Segundos que el jugador lleva manejando (desde que Wilmer le suelta el volante).
var drive_time := 0.0
## Wilmer ya puso la chicha (música a todo volumen en el taxi).
var chicha_on := false
## Lo que Wilmer dijo manejando (nodos, en orden): lo lee la prueba.
var spoken: Array[String] = []
## El castillo ya está en su lugar de la llegada.
var castle_relocated := false

var _castle_done := false
var _qte_done := false
var _chicha_done := false
var _hurry_done := false
var _shake := 0.0
var _traffic_index := 0
var _crash_index := 0
var _last_said: Dictionary = {}
var _speed_samples: Array[Vector2] = []
var _last_bump_time := -99.0
var _traffic: Array[Node] = []

@onready var _path: Path3D = $TaxiPath
@onready var _car: Node3D = $DriveTaxi
@onready var _cam: Camera3D = $ChaseCamera
@onready var _arrival_cam: Camera3D = $ArrivalCam
@onready var _rain: Node3D = $Rain
@onready var _qte: CanvasLayer = $Qte
@onready var _drive_hud: CanvasLayer = $DriveHud
@onready var _progress_bar: ProgressBar = %DriveProgressBar
@onready var _speed_label: Label = %DriveSpeedLabel
@onready var _castle: Node3D = $CastilloDeLourdes
@onready var _mesa: Node3D = $CastleMesa


func _ready() -> void:
	super._ready()
	road = RoadModel.new(_path.curve, 1.0)
	_qte.finished.connect(_on_qte_finished)
	_car.stopped.connect(_on_car_stopped)
	_car.bumped.connect(_on_bumped)
	DialogueManager.node_event.connect(_on_node_event)
	_drive_hud.visible = false
	_progress_bar.max_value = road.length
	if has_node("TrafficPath"):
		_traffic.assign(get_node("TrafficPath").get_children())
	_car.activate(road, 0.0, 0.0, 0.0)  # el taxi de Wilmer, parado en la salida
	_car.controllable = false
	_cam.global_transform = _car.global_transform * CAMERA_OFFSET
	await get_tree().create_timer(intro_wait).timeout
	DialogueManager.play_node("TAXI_AGARRESE")


## Distancia (m) donde empieza el frenado automático de la garita.
func brake_start_s() -> float:
	return road.length - stop_margin - brake_distance


## Distancia (m) de la línea de parada.
func stop_s() -> float:
	return road.length - stop_margin


func _process(delta: float) -> void:
	if mode == Mode.ARRIVED:
		_process_arrival(delta)
		return
	# Una sola cámara de persecución para todo el viaje
	var desired: Transform3D = _car.global_transform * CAMERA_OFFSET
	var look := _pit_look_bias()
	if absf(look) > 0.001:  # junto al tajo la cámara se abre hacia el abismo (a la izquierda), sin perder de vista la calle
		var pivot: Vector3 = _car.global_position
		desired = Transform3D(Basis(Vector3.UP, look), pivot) * Transform3D(Basis(), -pivot) * desired
	_cam.global_transform = _cam.global_transform.interpolate_with(desired, 1.0 - exp(-7.0 * delta))
	_cam.fov = lerpf(_cam.fov, 68.0 + clampf(_car.speed, 0.0, 30.0) * 0.5, 1.0 - exp(-3.0 * delta))
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		_cam.h_offset = randf_range(-1.0, 1.0) * _shake * 0.4
		_cam.v_offset = randf_range(-1.0, 1.0) * _shake * 0.4
	else:
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0
	_rain.global_position = _cam.global_position + Vector3(0, 12, 0)

	if mode == Mode.DRIVE or mode == Mode.STOPPING:
		_progress_bar.value = _car.s
		_speed_label.text = "%d km/h" % int(absf(_car.speed) * 3.6)
	if mode == Mode.DRIVE:
		_process_drive(delta)
	_try_relocate_castle()


## Cuánto (rad, + = a la izquierda) se abre la cámara hacia el tajo: máximo `pit_look_yaw` mientras la calle lo bordea.
func _pit_look_bias() -> float:
	if mode != Mode.DRIVE:
		return 0.0
	var s: float = _car.s
	var rise := smoothstep(RouteBuilder.PIT_START + 4.0, RouteBuilder.PIT_START + 28.0, s)
	var fall := 1.0 - smoothstep(RouteBuilder.URBAN_END + 56.0, RouteBuilder.URBAN_END + 92.0, s)
	return pit_look_yaw * rise * fall


func _process_drive(delta: float) -> void:
	drive_time += delta
	_sample_speed()
	var busy := DialogueManager.is_playing()
	# Una sola cosa por fotograma. El QTE manda (a toda velocidad el tramo es corto y no puede esperar a que termine un
	# comentario); las líneas de Wilmer esperan a que no haya otra en curso.
	if not _qte_done and _car.s >= qte_trigger_s:
		_qte_done = true
		_qte.start()
	elif not _hurry_done and MissionClock.is_warning() and drive_time >= hurry_after and not busy:
		_hurry_done = true  # el reloj está en rojo: Wilmer apura (antes que la chicha y el castillo)
		_say("TAXI_APURA", "hurry", 0.0)
	elif not _castle_done and _car.s >= castle_trigger_s and not busy and not _hurry_pending():
		_castle_done = true
		_say("TAXI_LOURDES", "castle", 0.0)
	elif not _chicha_done and drive_time >= chicha_after and not busy and not _hurry_pending():
		_chicha_done = true
		_say("TAXI_CHICHA", "chicha", 0.0)
	elif _hard_braking():
		_say("TAXI_FRENO", "brake", hard_brake_cooldown)
	elif _traffic_in_the_way():
		if _say("TAXI_TRAFICO_%d" % (1 + _traffic_index % 2), "traffic", traffic_cooldown):
			_traffic_index += 1  # se alternan las dos quejas
	if _car.s >= brake_start_s():
		_begin_stop()


## Reproduce un comentario de Wilmer si no hay otro en curso (`interrupt`: pisa los comentarios menores) y respeta su enfriamiento.
func _say(node_id: String, key: String, cooldown: float, interrupt := false) -> bool:
	if drive_time - float(_last_said.get(key, -999.0)) < cooldown:
		return false
	if DialogueManager.is_playing() and not (interrupt and DialogueManager.current_node_id in INTERRUPTIBLE):
		return false
	if GameFlow.qte_active:
		return false  # el QTE tiene prioridad sobre cualquier comentario
	_last_said[key] = drive_time
	spoken.append(node_id)
	DialogueManager.play_node(node_id)
	return true


## ¿Hay un auto o bus por delante, a pocos metros y casi en el carril del jugador? (Wilmer se queja de quien estorba).
## Se mide en coordenadas de calle (s, d), así que vale también en las curvas.
func _traffic_in_the_way() -> bool:
	if _car.speed <= 6.0:
		return false
	for vehicle: Node in _traffic:
		var node := vehicle as Node3D
		if node == null or not node.visible:
			continue
		var there: Vector2 = road.project(node.global_position, _car.s)
		var half_length := 5.2 if str(node.get_meta("kind", "car")) == "bus" else 2.4
		var gap: float = there.x - _car.s - half_length
		if gap > 0.5 and gap < traffic_reach and absf(there.y - _car.d) < traffic_lane:
			return true
	return false


## Con el reloj en rojo y Wilmer sin apurar todavía, los comentarios de relleno esperan: lo urgente va primero.
func _hurry_pending() -> bool:
	return not _hurry_done and MissionClock.is_warning()


## Guarda la velocidad de cada fotograma (la ventana de medio segundo con que se mide la frenada).
func _sample_speed() -> void:
	_speed_samples.append(Vector2(drive_time, _car.speed))
	while _speed_samples.size() > 1 and drive_time - _speed_samples[0].x > 0.5:
		_speed_samples.pop_front()


## ¿Frenó fuerte? (perdió `hard_brake_drop` m/s en medio segundo apretando el freno, sin que sea un choque ni el frenado de la garita)
func _hard_braking() -> bool:
	var now := drive_time
	var peak := 0.0
	for sample: Vector2 in _speed_samples:
		peak = maxf(peak, sample.y)
	return peak > 12.0 and peak - _car.speed >= hard_brake_drop and now - _last_bump_time > 1.0 \
		and Input.is_action_pressed("move_back") and _car.controllable


func _on_bumped() -> void:
	_shake = 0.45
	if mode != Mode.DRIVE:
		return
	_last_bump_time = drive_time
	if _say("TAXI_CHOQUE_%d" % (1 + _crash_index % 2), "crash", crash_cooldown, true):
		_crash_index += 1


func _on_node_event(event_name: String, _node_id: String) -> void:
	if event_name == "start_drive":
		_begin_drive()
	elif event_name == "chicha_on":
		chicha_on = true


func _begin_drive() -> void:
	if mode != Mode.WAIT:
		return
	mode = Mode.DRIVE
	drive_time = 0.0
	_car.controllable = true
	_drive_hud.visible = true
	drive_started.emit()


## Llegando a la garita el taxi frena solo (el jugador ya no maneja).
func _begin_stop() -> void:
	if mode != Mode.DRIVE:
		return
	mode = Mode.STOPPING
	_qte.cancel()
	_car.begin_stop(stop_s(), park_lateral)
	drive_ended.emit()


func _on_car_stopped() -> void:
	if mode != Mode.STOPPING:
		return
	mode = Mode.ARRIVED
	_drive_hud.visible = false
	_relocate_castle()  # por si no se alcanzó antes (el jugador no lo ve: la cámara cambia de plano ahora mismo)
	for vehicle: Node in _traffic:  # la calle de la garita queda libre para el plano de llegada
		vehicle.set_process(false)
		(vehicle as Node3D).visible = false
	_arrival_cam.make_current()
	arrived.emit()
	DialogueManager.play_node("TAXI_LLEGADA")


## Plano de llegada: la cámara fija se acerca despacio (Cráter a la derecha, el castillo de fondo).
func _process_arrival(delta: float) -> void:
	_arrival_cam.global_position += -_arrival_cam.global_transform.basis.z * (arrival_drift / 8.0) * delta
	_rain.global_position = _arrival_cam.global_position + Vector3(0, 12, 0)


func _on_qte_finished(success: bool) -> void:
	if success:
		_car.boost(qte_boost, qte_boost_seconds)
	if mode == Mode.DRIVE:
		spoken.append("TAXI_QTE_OK" if success else "TAXI_QTE_FAIL")
		DialogueManager.play_node("TAXI_QTE_OK" if success else "TAXI_QTE_FAIL")


## Reubica el Castillo de Lourdes delante de la garita cuando ya quedó atrás, fuera de la vista del jugador.
func _try_relocate_castle() -> void:
	if castle_relocated or mode == Mode.WAIT or _car.s < castle_relocate_after_s:
		return
	var to_castle := _castle.global_position - _cam.global_position
	to_castle.y = 0.0
	var forward := -_cam.global_transform.basis.z
	forward.y = 0.0
	if to_castle.length() > 1.0 and forward.normalized().dot(to_castle.normalized()) < 0.17:
		_relocate_castle()


func _relocate_castle() -> void:
	if castle_relocated:
		return
	castle_relocated = true
	var drop := _castle.global_position.y - _mesa.global_position.y  # la meseta cuelga bajo el castillo
	var stop_pos: Vector3 = _car.global_position
	var toward := stop_pos - castle_arrival_position
	toward.y = 0.0
	_castle.global_transform = Transform3D(Basis.looking_at(-toward.normalized(), Vector3.UP), castle_arrival_position)
	_mesa.global_position = castle_arrival_position - Vector3(0.0, drop, 0.0)
