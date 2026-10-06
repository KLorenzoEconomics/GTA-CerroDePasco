extends "res://scripts/level.gd"
## Terminal. Si llegamos desde la intro (sin saltarla), la llegada es estilo Resident Evil 4: un auto negro viejo entra al
## terminal bajo la lluvia, se detiene, Nash baja por la puerta de atrás y el auto se va (en reversa) mientras Nash camina
## a su lugar; entonces aparece el título del juego y el jugador recibe el control. El terminal está casi vacío a esa hora
## (por eso hay tan poca gente). Los tiempos son los de Content/Data/intro_timings.tres. Mantener ESPACIO 1 s salta la llegada.
## Mientras dura la llegada el reloj de la misión (MissionClock) está detenido.

const TIMINGS_PATH := "res://Content/Data/intro_timings.tres"
## El auto viene por la calle que sube hasta el arco azul del sur (x = -20), entra al patio y se detiene en CAR_STOP (centro-sur),
## mirando al noreste. El recorrido es una recta hasta ARCH_IN y una curva (Bézier cuadrática) hasta CAR_STOP.
const CAR_START := Vector3(-20.0, 0.0, 125.0)
const ARCH_IN := Vector3(-20.0, 0.0, 34.0)
const CAR_TURN := Vector3(-20.0, 0.0, 28.0)
const CAR_STOP := Vector3(-6.0, 0.0, 20.0)
## Dónde queda Nash al bajar (junto a la puerta trasera izquierda) y a dónde camina.
const DOOR_POS := Vector3(-7.4, 0.1, 18.5)
const EXIT_POS := Vector3(-3.5, 0.1, 12.5)
const DOOR_OPEN_DEGREES := -72.0
## Cuánto sube el modelo de cada personaje en esta escena (el concreto mojado del patio llega a 0.05 m, las puddles a 0.065).
const FOOT_LIFT := 0.06

var timings: Resource
var arrival_running := false
## La llegada ya se reprodujo (lo comprueban las pruebas).
var arrival_done := false
## El auto negro ya se fue (lo comprueban las pruebas).
var car_left := false

var _look := Vector3.ZERO
## Recorrido del auto muestreado: posiciones y largo acumulado.
var _path: PackedVector3Array = PackedVector3Array()
var _path_len: PackedFloat32Array = PackedFloat32Array()

@onready var _player: CharacterBody3D = $Player
@onready var _arrival_cam: Camera3D = $ArrivalCam
@onready var _car: Node3D = $BlackCar
@onready var _door: Node3D = $BlackCar/RearDoor


func _init() -> void:
	# El patio, la avenida y las veredas se ven 4-8 cm por encima de la colisión: los pies de los personajes (Nash, cobradores,
	# peatones, Wilmer) suben esa altura (ver CharacterModel._apply_foot_lift) para no hundirse en el piso.
	set_meta(&"foot_lift", FOOT_LIFT)


func _ready() -> void:
	timings = load(TIMINGS_PATH)
	super._ready()
	_car.visible = false
	_build_path()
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
	_place_car(0.0)
	_door.rotation_degrees.y = 0.0
	_player.visible = false
	_set_rain(false)  # antes de que Nash baje del auto no llueve
	_player.scripted_motion = true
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
			_place_car(1.0 - pow(1.0 - t, 2.4))
		# 2. la puerta de atrás se abre; 3. al cerrar, el auto arranca en reversa
		var open_t := clampf((elapsed - opens) / maxf(float(timings.door_open_seconds), 0.01), 0.0, 1.0)
		var close_t := clampf((elapsed - leave0 + 0.4) / 0.5, 0.0, 1.0)
		_door.rotation_degrees.y = DOOR_OPEN_DEGREES * smoothstep(0.0, 1.0, open_t) * (1.0 - smoothstep(0.0, 1.0, close_t))
		if elapsed >= leave0:
			var back := clampf((elapsed - leave0) / maxf(float(timings.car_leave_seconds), 0.01), 0.0, 1.0)
			_place_car(1.0 - back * back)  # acelera hacia atrás, por el mismo camino
		# Nash aparece con la puerta ya abierta y camina a su lugar
		if open_t > 0.5:
			_player.visible = true
			_set_rain(true)
		if elapsed >= walk0:
			var walk := clampf((elapsed - walk0) / maxf(float(timings.nash_exit_seconds), 0.01), 0.0, 1.0)
			_player.global_position = DOOR_POS.lerp(EXIT_POS, smoothstep(0.0, 1.0, walk))
			if _player.model != null:
				_player.model.locomote(walk < 0.97, false)  # camina hasta su lugar y se queda en reposo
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


## La lluvia que sigue al jugador (Player/Rain).
func _set_rain(on: bool) -> void:
	var rain := _player.get_node_or_null("Rain") as GPUParticles3D
	if rain != null:
		rain.emitting = on


func _build_path() -> void:
	_path = PackedVector3Array([CAR_START, ARCH_IN])
	for i in range(1, 25):
		var t := float(i) / 24.0
		_path.append(ARCH_IN.lerp(CAR_TURN, t).lerp(CAR_TURN.lerp(CAR_STOP, t), t))
	_path_len = PackedFloat32Array([0.0])
	for i in range(1, _path.size()):
		_path_len.append(_path_len[i - 1] + _path[i].distance_to(_path[i - 1]))


## Pone el auto a la fracción `f` (0 = lejos, 1 = estacionado) del recorrido, con el frente hacia donde avanza.
func _place_car(f: float) -> void:
	if _path.is_empty():
		_build_path()
	var dist := clampf(f, 0.0, 1.0) * _path_len[_path_len.size() - 1]
	var i := 1
	while i < _path.size() - 1 and _path_len[i] < dist:
		i += 1
	var seg := maxf(_path_len[i] - _path_len[i - 1], 0.001)
	var k := clampf((dist - _path_len[i - 1]) / seg, 0.0, 1.0)
	_car.position = _path[i - 1].lerp(_path[i], k)
	var tangent := _path[i] - _path[i - 1]
	_car.rotation.y = atan2(-tangent.x, -tangent.z)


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
	_place_car(0.0)
	car_left = true


func _end_arrival() -> void:
	arrival_running = false
	arrival_done = true
	_set_rain(true)
	_player.visible = true
	_player.scripted_motion = false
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
