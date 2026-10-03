extends "res://scripts/level.gd"
## Viaje en taxi (L_Taxi). El taxi recorre el spline solo; en la "llamada de Wilmer" el jugador
## recibe el volante 20 s en una calle con tráfico y Wilmer lo recupera antes del volquete.
##
## Quién manda cada cambio lo decide Dialogues.json:
##   TAXI_LLAMADA_WILMER      "onFinish": "give_control"  -> empieza el tramo manejable
##   TAXI_LLAMADA_WILMER_FIN  "onStart":  "take_control"  -> el piloto automático reincorpora el auto
## (el nodo FIN lo dispara este script al agotarse los 20 s o al llegar al final de la recta).

signal drive_started
signal drive_ended

enum Mode { AUTO, DRIVE, MERGE }

@export var drive_seconds := 20.0
## Z global donde acaba la recta: al pasarla se corta el control aunque queden segundos.
@export var straight_end_z := -690.0

const CAMERA_OFFSET := Transform3D(Basis(Vector3.RIGHT, -0.17), Vector3(0, 3.0, 9.0))

var mode := Mode.AUTO

var _drive_left := 0.0
var _shake := 0.0

@onready var _path: Path3D = $TaxiPath
@onready var _mover: PathFollow3D = $TaxiPath/TaxiFollow
@onready var _mover_visual: Node3D = $TaxiPath/TaxiFollow/TaxiVisual
@onready var _car: CharacterBody3D = $DriveTaxi
@onready var _cam: Camera3D = $ChaseCamera
@onready var _rain: Node3D = $Rain
@onready var _qte: CanvasLayer = $Qte
@onready var _drive_hud: CanvasLayer = $DriveHud
@onready var _time_bar: ProgressBar = %DriveTimeBar
@onready var _speed_label: Label = %DriveSpeedLabel


func _ready() -> void:
	super._ready()
	_mover.distance_event.connect(_on_distance_event)
	_qte.finished.connect(_on_qte_finished)
	_car.merged.connect(_on_car_merged)
	_car.bumped.connect(func() -> void: _shake = 0.45)
	DialogueManager.node_event.connect(_on_node_event)
	_drive_hud.visible = false
	_time_bar.max_value = drive_seconds
	_cam.global_transform = _mover.global_transform * CAMERA_OFFSET
	await get_tree().create_timer(1.0).timeout
	_mover.start()
	DialogueManager.play_node("TAXI_COMBI")


func _process(delta: float) -> void:
	# Una sola cámara de persecución para los dos modos: al devolver el control no hay corte.
	var target: Node3D = _mover if mode == Mode.AUTO else _car
	var desired: Transform3D = target.global_transform * CAMERA_OFFSET
	_cam.global_transform = _cam.global_transform.interpolate_with(desired, 1.0 - exp(-7.0 * delta))
	var speed: float = _mover.current_speed if mode == Mode.AUTO else _car.speed
	_cam.fov = lerpf(_cam.fov, 68.0 + clampf(speed, 0.0, 30.0) * 0.5, 1.0 - exp(-3.0 * delta))
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		_cam.h_offset = randf_range(-1.0, 1.0) * _shake * 0.4
		_cam.v_offset = randf_range(-1.0, 1.0) * _shake * 0.4
	else:
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0
	_rain.global_position = _cam.global_position + Vector3(0, 12, 0)

	if mode == Mode.DRIVE:
		_drive_left -= delta
		_time_bar.value = maxf(_drive_left, 0.0)
		_speed_label.text = "%d km/h" % int(absf(_car.speed) * 3.6)
		if _drive_left <= 0.0 or _car.global_position.z < straight_end_z:
			mode = Mode.MERGE  # evita disparar el nodo dos veces; take_control termina el cambio
			DialogueManager.play_node("TAXI_LLAMADA_WILMER_FIN")


func _on_node_event(event_name: String, _node_id: String) -> void:
	match event_name:
		"give_control":
			_begin_drive()
		"take_control":
			_end_drive()


func _begin_drive() -> void:
	if mode != Mode.AUTO:
		return
	mode = Mode.DRIVE
	_mover.pause()
	_mover_visual.visible = false
	_car.activate(_mover.global_transform, _mover.current_speed)
	_car.controllable = true
	_drive_left = drive_seconds
	_time_bar.value = drive_seconds
	_drive_hud.visible = true
	GameFlow.set_objective("¡Maneja tú! W/S acelerar y frenar · A/D girar")
	drive_started.emit()


func _end_drive() -> void:
	if mode == Mode.AUTO:
		return
	mode = Mode.MERGE
	_car.controllable = false
	_car.start_autopilot(_path, _mover.max_speed * 0.85)
	_drive_hud.visible = false
	GameFlow.set_objective("")


func _on_car_merged() -> void:
	# Se reincorpora al spline donde esté el auto y el taxi automático sigue desde ahí.
	var offset := _path.curve.get_closest_offset(_path.to_local(_car.global_position))
	_mover.progress = offset
	_mover.resume(_car.speed)
	_mover_visual.visible = true
	_car.deactivate()
	mode = Mode.AUTO
	drive_ended.emit()


func _on_distance_event(event_name: String) -> void:
	match event_name:
		"llamada":
			DialogueManager.play_node("TAXI_LLAMADA_WILMER")
		"castillo":
			DialogueManager.play_node("TAXI_LOURDES")
		"qte":
			_qte.start()
		"volquete":
			DialogueManager.play_node("TAXI_VOLQUETE")
		"arrived":
			DialogueManager.play_node("TAXI_LLEGADA")


func _on_qte_finished(success: bool) -> void:
	_mover.speed_modifier = 1.25 if success else 0.7
	DialogueManager.play_node("TAXI_QTE_OK" if success else "TAXI_QTE_FAIL")
	await get_tree().create_timer(3.0).timeout
	_mover.speed_modifier = 1.0
