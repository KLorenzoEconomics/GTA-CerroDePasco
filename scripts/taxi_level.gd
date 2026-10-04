extends "res://scripts/level.gd"
## Viaje en taxi (L_Taxi). El jugador es WILMER, el taxista, y maneja de la salida a la garita SIN cinemáticas en medio:
##   1. Wilmer dice "Agárrese, causa." (TAXI_AGARRESE; su "onFinish": "start_drive" suelta el volante).
##   2. El jugador maneja la ruta entera (route_builder.gd: curvas cerradas y abiertas, subidas y bajadas, tráfico en bucle).
##      Por el camino suenan TAXI_COMBI, el Castillo de Lourdes (TAXI_LOURDES) y el QTE "¡MÁS RÁPIDO!" (machacar ESPACIO =
##      empujón de velocidad). A velocidad normal la ruta dura 20 s como máximo.
##   3. Al llegar a la garita el taxi frena solo hasta la línea de parada y sigue la escena de llegada (TAXI_LLEGADA),
##      que lleva a Paragsha.

signal drive_started
## El jugador pierde el control: el taxi entra en la zona de frenado de la garita.
signal drive_ended
## El taxi se detuvo en la línea de parada.
signal arrived

enum Mode { WAIT, DRIVE, STOPPING, ARRIVED }

@export_group("Tramo manejable")
## Velocidad "normal" de referencia (m/s, 72 km/h): la ruta está diseñada para durar 20 s como máximo a esa velocidad.
@export var normal_speed := 20.0
@export var combi_line_after := 4.0
## Distancias de la calle (m) donde suenan el comentario del Castillo de Lourdes y el QTE (las fija dev/build_taxi.gd).
@export var castle_trigger_s := 12.0
@export var qte_trigger_s := 230.0
@export var qte_boost := 0.3
@export var qte_boost_seconds := 3.0
@export var intro_wait := 0.8
@export_group("Garita")
## El taxi se detiene a esta distancia (m) antes del final de la calle y empieza a frenar solo `brake_distance` antes.
@export var stop_margin := 7.0
@export var brake_distance := 55.0

const CAMERA_OFFSET := Transform3D(Basis(Vector3.RIGHT, -0.17), Vector3(0, 3.0, 9.0))
const RoadModel := preload("res://scripts/road_model.gd")

var mode := Mode.WAIT
var road: RefCounted
## Segundos que el jugador lleva manejando (desde que Wilmer le suelta el volante).
var drive_time := 0.0

var _combi_done := false
var _castle_done := false
var _qte_done := false
var _shake := 0.0

@onready var _path: Path3D = $TaxiPath
@onready var _car: Node3D = $DriveTaxi
@onready var _cam: Camera3D = $ChaseCamera
@onready var _rain: Node3D = $Rain
@onready var _qte: CanvasLayer = $Qte
@onready var _drive_hud: CanvasLayer = $DriveHud
@onready var _progress_bar: ProgressBar = %DriveProgressBar
@onready var _speed_label: Label = %DriveSpeedLabel


func _ready() -> void:
	super._ready()
	road = RoadModel.new(_path.curve, 1.0)
	_qte.finished.connect(_on_qte_finished)
	_car.stopped.connect(_on_car_stopped)
	_car.bumped.connect(func() -> void: _shake = 0.45)
	DialogueManager.node_event.connect(_on_node_event)
	_drive_hud.visible = false
	_progress_bar.max_value = road.length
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
	# Una sola cámara de persecución para todo el viaje
	var desired: Transform3D = _car.global_transform * CAMERA_OFFSET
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


func _process_drive(delta: float) -> void:
	drive_time += delta
	var busy := DialogueManager.is_playing()
	# Una sola cosa por fotograma. El QTE manda (a toda velocidad el tramo es corto y no puede esperar a que termine un
	# comentario); las líneas de Wilmer esperan a que no haya otra en curso.
	if not _qte_done and _car.s >= qte_trigger_s:
		_qte_done = true
		_qte.start()
	elif not _castle_done and _car.s >= castle_trigger_s and not busy:
		_castle_done = true
		DialogueManager.play_node("TAXI_LOURDES")
	elif not _combi_done and drive_time >= combi_line_after and not busy:
		_combi_done = true
		DialogueManager.play_node("TAXI_COMBI")
	if _car.s >= brake_start_s():
		_begin_stop()


func _on_node_event(event_name: String, _node_id: String) -> void:
	if event_name == "start_drive":
		_begin_drive()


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
	_car.begin_stop(stop_s())
	drive_ended.emit()


func _on_car_stopped() -> void:
	if mode != Mode.STOPPING:
		return
	mode = Mode.ARRIVED
	_drive_hud.visible = false
	arrived.emit()
	DialogueManager.play_node("TAXI_LLEGADA")


func _on_qte_finished(success: bool) -> void:
	if success:
		_car.boost(qte_boost, qte_boost_seconds)
	if mode == Mode.DRIVE:
		DialogueManager.play_node("TAXI_QTE_OK" if success else "TAXI_QTE_FAIL")
