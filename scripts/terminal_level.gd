extends "res://scripts/level.gd"
## Terminal. Si llegamos desde la intro (sin saltarla), la llegada es estilo Resident Evil 4: un auto negro viejo entra al
## terminal bajo la lluvia, se detiene, Nash baja por la puerta de atrás y el auto se va (en reversa) mientras Nash camina
## a su lugar; entonces aparece el título del juego y el jugador recibe el control. El terminal está casi vacío a esa hora
## (por eso hay tan poca gente). Los tiempos son los de Content/Data/intro_timings.tres. Mantener ESPACIO 1 s salta la llegada.
## Mientras dura la llegada el reloj de la misión (MissionClock) está detenido.

const TIMINGS_PATH := "res://Content/Data/intro_timings.tres"
## El auto viene por la calle del sur (entra desde lejos, fuera de la vista) y se detiene en CAR_STOP, mirando al norte.
const CAR_START := Vector3(4.5, 0.0, 112.0)
const CAR_STOP := Vector3(4.5, 0.0, 35.0)
## Dónde queda Nash al bajar (junto a la puerta trasera izquierda) y a dónde camina.
const DOOR_POS := Vector3(2.7, 0.1, 35.7)
const EXIT_POS := Vector3(1.0, 0.1, 29.5)
const DOOR_OPEN_DEGREES := -72.0

var timings: Resource
var arrival_running := false
## La llegada ya se reprodujo (lo comprueban las pruebas).
var arrival_done := false
## El auto negro ya se fue (lo comprueban las pruebas).
var car_left := false

var _look := Vector3.ZERO

@onready var _player: CharacterBody3D = $Player
@onready var _arrival_cam: Camera3D = $ArrivalCam
@onready var _car: Node3D = $BlackCar
@onready var _door: Node3D = $BlackCar/RearDoor


func _ready() -> void:
	timings = load(TIMINGS_PATH)
	super._ready()
	_car.visible = false
	if GameFlow.consume_arrival():
		_arrival()


## Línea de tiempo (s): el auto llega -> pausa -> la puerta abre -> Nash baja y camina -> el auto se va -> título.
func _arrival() -> void:
	arrival_running = true
	GameFlow.cinematic_lock = true
	GameFlow.set_hud_visible(false)
	GameFlow.begin_cinematic(_skip_arrival)
	MissionClock.hold = true
	var arrive: float = timings.car_arrive_seconds
	var opens: float = arrive + timings.door_pause
	var walk0: float = opens + timings.door_open_seconds * 0.6
	var leave0: float = walk0 + timings.car_leave_delay
	var total: float = maxf(walk0 + timings.nash_exit_seconds, leave0 + timings.car_leave_seconds)

	_car.visible = true
	_car.position = CAR_START
	_door.rotation_degrees.y = 0.0
	_player.visible = false
	_player.global_position = DOOR_POS
	var face: Vector3 = EXIT_POS - DOOR_POS
	_player.get_node("Visual").rotation.y = atan2(-face.x, -face.z)
	_arrival_cam.make_current()
	_look = CAR_START + Vector3(0.0, 1.0, 0.0)

	var elapsed := 0.0
	while elapsed < total and arrival_running:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		elapsed += delta
		# 1. el auto entra y frena suave
		if elapsed < arrive:
			var t := elapsed / arrive
			_car.position = CAR_START.lerp(CAR_STOP, 1.0 - pow(1.0 - t, 2.4))
		# 2. la puerta de atrás se abre; 3. al cerrar, el auto arranca en reversa
		var open_t := clampf((elapsed - opens) / maxf(float(timings.door_open_seconds), 0.01), 0.0, 1.0)
		var close_t := clampf((elapsed - leave0 + 0.4) / 0.5, 0.0, 1.0)
		_door.rotation_degrees.y = DOOR_OPEN_DEGREES * smoothstep(0.0, 1.0, open_t) * (1.0 - smoothstep(0.0, 1.0, close_t))
		if elapsed >= leave0:
			var back := clampf((elapsed - leave0) / maxf(float(timings.car_leave_seconds), 0.01), 0.0, 1.0)
			_car.position = CAR_STOP.lerp(CAR_START, back * back)  # acelera hacia atrás
		# Nash aparece con la puerta ya abierta y camina a su lugar
		if open_t > 0.5:
			_player.visible = true
		if elapsed >= walk0:
			var walk := clampf((elapsed - walk0) / maxf(float(timings.nash_exit_seconds), 0.01), 0.0, 1.0)
			_player.global_position = DOOR_POS.lerp(EXIT_POS, smoothstep(0.0, 1.0, walk))
		# La cámara (fija) sigue con la mirada al auto y después a Nash
		var target: Vector3 = _car.global_position + Vector3(0.0, 1.0, 0.0)
		if _player.visible:
			target = _player.global_position + Vector3(0.0, 1.2, 0.0)
			if elapsed >= leave0 + 1.0:  # el auto se aleja: la cámara se queda con Nash
				target = _player.global_position + Vector3(0.0, 1.3, 0.0)
		_look = _look.lerp(target, 1.0 - exp(-3.5 * delta))
		_arrival_cam.look_at(_look, Vector3.UP)
	if not arrival_running:
		return
	_hide_car()
	await _wait(timings.title_delay)
	if not arrival_running:
		return
	if GameFlow.title_cards != null:
		await GameFlow.title_cards.play_card(DialogueManager.game_title, "game_title",
			timings.title_fade_in, timings.title_hold, timings.title_fade_out)
	if arrival_running:
		_end_arrival()


func _skip_arrival() -> void:
	if not arrival_running:
		return
	arrival_running = false
	if GameFlow.title_cards != null:
		GameFlow.title_cards.cancel()
	_hide_car()
	_player.global_position = EXIT_POS
	_end_arrival()


func _hide_car() -> void:
	_car.visible = false
	_car.position = CAR_START
	car_left = true


func _end_arrival() -> void:
	arrival_running = false
	arrival_done = true
	_player.visible = true
	(_player.get_node("CameraYaw/CameraPitch/Arm/Camera3D") as Camera3D).make_current()
	GameFlow.cinematic_lock = false
	GameFlow.set_hud_visible(true)
	GameFlow.end_cinematic()
	MissionClock.hold = false


func _wait(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds and arrival_running:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
