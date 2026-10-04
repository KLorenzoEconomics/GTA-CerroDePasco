extends "res://scripts/level.gd"
## Viaje en taxi (L_Taxi). El jugador es WILMER, el taxista:
##   1. Wilmer dice "Agárrese, causa." (TAXI_AGARRESE; su "onFinish": "start_drive" suelta el volante).
##   2. Tramo manejable: el jugador maneja una recta con combis y taxis en bucle. Por el camino suenan TAXI_COMBI,
##      el Castillo de Lourdes (TAXI_LOURDES) y el QTE "¡MÁS RÁPIDO!" (machacar ESPACIO = empujón de velocidad).
##   3. Al terminar el tramo (drive_seconds o drive_distance) un piloto automático reincorpora el auto al spline
##      y entra la cinemática del volquete (TAXI_VOLQUETE, con un corte de cámara bajo el paso elevado) y la llegada.
## Mantener ESPACIO 1 s durante la cinemática la salta (directo a Paragsha).

signal drive_started
signal drive_ended

enum Mode { WAIT, DRIVE, MERGE, CINEMATIC }

@export_group("Tramo manejable")
@export var drive_seconds := 20.0
## El tramo también termina al recorrer esta distancia (m) desde la salida.
@export var drive_distance := 430.0
@export var combi_line_after := 5.0
@export var castle_trigger_z := -170.0
@export var qte_trigger_z := -320.0
@export var qte_boost := 0.3
@export var qte_boost_seconds := 3.0
@export var intro_wait := 0.8
@export_group("Cinemática del volquete")
## Aunque el tramo termine lejos, el taxi automático llega al volquete en más o menos este tiempo.
@export var catchup_seconds := 4.0
@export var cinematic_speed := 12.0
@export var cutaway_seconds := 4.5
## El volquete cruza el paso elevado de lado a lado mientras dura el corte (m/s).
@export var truck_speed := 7.0

const CAMERA_OFFSET := Transform3D(Basis(Vector3.RIGHT, -0.17), Vector3(0, 3.0, 9.0))

var mode := Mode.WAIT

var _drive_time := 0.0
var _combi_done := false
var _castle_done := false
var _qte_done := false
var _shake := 0.0
var _cutaway_left := 0.0
var _volquete_offset := 470.0

@onready var _path: Path3D = $TaxiPath
@onready var _mover: PathFollow3D = $TaxiPath/TaxiFollow
@onready var _mover_visual: Node3D = $TaxiPath/TaxiFollow/TaxiVisual
@onready var _car: CharacterBody3D = $DriveTaxi
@onready var _cam: Camera3D = $ChaseCamera
@onready var _cutaway: Camera3D = $VolqueteCam
@onready var _truck: Node3D = $VolquetePass/Volquete
@onready var _rain: Node3D = $Rain
@onready var _qte: CanvasLayer = $Qte
@onready var _drive_hud: CanvasLayer = $DriveHud
@onready var _time_bar: ProgressBar = %DriveTimeBar
@onready var _speed_label: Label = %DriveSpeedLabel


func _ready() -> void:
	super._ready()
	_mover.progress = 0.0
	_volquete_offset = float(_mover.events.get("volquete", 470.0))
	_mover.distance_event.connect(_on_distance_event)
	_qte.finished.connect(_on_qte_finished)
	_car.merged.connect(_on_car_merged)
	_car.bumped.connect(func() -> void: _shake = 0.45)
	DialogueManager.node_event.connect(_on_node_event)
	_mover_visual.visible = false
	_drive_hud.visible = false
	_time_bar.max_value = drive_seconds
	_car.activate(_mover.global_transform, 0.0)  # el taxi de Wilmer, parado en la salida
	_car.controllable = false
	_cam.global_transform = _car.global_transform * CAMERA_OFFSET
	await get_tree().create_timer(intro_wait).timeout
	DialogueManager.play_node("TAXI_AGARRESE")


func _process(delta: float) -> void:
	# Una sola cámara de persecución para todo el viaje: al reincorporarse el auto no hay corte.
	var target: Node3D = _mover if mode == Mode.CINEMATIC else _car
	var desired: Transform3D = target.global_transform * CAMERA_OFFSET
	_cam.global_transform = _cam.global_transform.interpolate_with(desired, 1.0 - exp(-7.0 * delta))
	var speed: float = _mover.current_speed if mode == Mode.CINEMATIC else _car.speed
	_cam.fov = lerpf(_cam.fov, 68.0 + clampf(speed, 0.0, 30.0) * 0.5, 1.0 - exp(-3.0 * delta))
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		_cam.h_offset = randf_range(-1.0, 1.0) * _shake * 0.4
		_cam.v_offset = randf_range(-1.0, 1.0) * _shake * 0.4
	else:
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0
	_rain.global_position = _cam.global_position + Vector3(0, 12, 0)

	match mode:
		Mode.DRIVE:
			_process_drive(delta)
		Mode.CINEMATIC:
			_process_cinematic(delta)


func _process_drive(delta: float) -> void:
	_drive_time += delta
	_time_bar.value = maxf(drive_seconds - _drive_time, 0.0)
	_speed_label.text = "%d km/h" % int(absf(_car.speed) * 3.6)
	var z := _car.global_position.z
	var busy := DialogueManager.is_playing()
	# Una sola cosa por fotograma. El QTE manda (a toda velocidad el tramo dura ~16 s y no puede esperar a que
	# termine el comentario del castillo); las líneas de Wilmer esperan a que no haya otra en curso.
	if not _qte_done and z < qte_trigger_z:
		_qte_done = true
		_qte.start()
	elif not _combi_done and _drive_time >= combi_line_after and not busy:
		_combi_done = true
		DialogueManager.play_node("TAXI_COMBI")
	elif not _castle_done and z < castle_trigger_z and not busy:
		_castle_done = true
		DialogueManager.play_node("TAXI_LOURDES")
	if _drive_time >= drive_seconds or z < -drive_distance:
		_end_drive()


func _process_cinematic(delta: float) -> void:
	var to_event := _volquete_offset - _mover.progress
	_mover.override_speed = clampf(to_event / catchup_seconds, cinematic_speed, 45.0) if to_event > 0.0 else cinematic_speed
	if _cutaway_left > 0.0:
		_cutaway_left -= delta
		_truck.position.x -= truck_speed * delta
		if _cutaway_left <= 0.0:
			_cam.make_current()


func _on_node_event(event_name: String, _node_id: String) -> void:
	if event_name == "start_drive":
		_begin_drive()


func _begin_drive() -> void:
	if mode != Mode.WAIT:
		return
	mode = Mode.DRIVE
	_drive_time = 0.0
	_car.controllable = true
	_drive_hud.visible = true
	drive_started.emit()


func _end_drive() -> void:
	if mode != Mode.DRIVE:
		return
	mode = Mode.MERGE
	_car.controllable = false
	_qte.cancel()
	_drive_hud.visible = false
	_car.start_autopilot(_path, cinematic_speed)


func _on_car_merged() -> void:
	# El taxi automático sigue desde donde quedó el auto del jugador: empieza la cinemática.
	var offset := _path.curve.get_closest_offset(_path.to_local(_car.global_position))
	_mover.progress = offset
	_mover.resume(_car.speed)
	_mover_visual.visible = true
	_car.deactivate()
	mode = Mode.CINEMATIC
	GameFlow.begin_cinematic(_skip_cinematic)
	drive_ended.emit()


func _on_distance_event(event_name: String) -> void:
	match event_name:
		"volquete":
			DialogueManager.play_node("TAXI_VOLQUETE")
			_cutaway.make_current()  # corte a ras de calle: el taxi pasa bajo el volquete
			_cutaway_left = cutaway_seconds
			_truck.position.x = truck_speed * cutaway_seconds * 0.5  # entra por un lado y cruza hasta el otro
		"arrived":
			DialogueManager.play_node("TAXI_LLEGADA")


func _on_qte_finished(success: bool) -> void:
	if success:
		_car.boost(qte_boost, qte_boost_seconds)
	if mode == Mode.DRIVE:
		DialogueManager.play_node("TAXI_QTE_OK" if success else "TAXI_QTE_FAIL")


## Saltar la cinemática del volquete: directo a Paragsha.
func _skip_cinematic() -> void:
	DialogueManager.stop_dialogue()
	GameFlow.end_cinematic()
	GameFlow.set_state(GameFlow.State.PARAGSHA)
