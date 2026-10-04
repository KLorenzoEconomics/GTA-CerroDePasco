extends "res://scripts/level.gd"
## Terminal. Si llegamos desde la intro (sin saltarla), Nash baja del bus, camina hasta el andén y aparece el título
## del juego antes de darle el control al jugador. Los tiempos son los de Content/Data/intro_timings.tres.
## Mantener ESPACIO 1 s salta la llegada.

const TIMINGS_PATH := "res://Content/Data/intro_timings.tres"
## Puerta del bus de llegada (andén sur) y el punto del andén donde Nash se detiene.
const DOOR_POS := Vector3(-15.0, 0.3, 29.5)
const EXIT_POS := Vector3(-11.2, 0.3, 31.2)

var timings: Resource
var arrival_running := false
## La llegada ya se reprodujo (lo comprueban las pruebas).
var arrival_done := false

@onready var _player: CharacterBody3D = $Player
@onready var _arrival_cam: Camera3D = $ArrivalCam


func _ready() -> void:
	timings = load(TIMINGS_PATH)
	super._ready()
	if GameFlow.consume_arrival():
		_arrival()


func _arrival() -> void:
	arrival_running = true
	GameFlow.cinematic_lock = true
	GameFlow.set_hud_visible(false)
	GameFlow.begin_cinematic(_skip_arrival)
	_player.global_position = DOOR_POS
	_player.get_node("Visual").rotation.y = -PI / 2.0  # mira hacia +X, a la calle del andén
	_arrival_cam.make_current()

	# Nash baja del bus y camina hasta el andén.
	var seconds: float = timings.nash_exit_seconds
	var elapsed := 0.0
	while elapsed < seconds and arrival_running:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		_player.global_position = DOOR_POS.lerp(EXIT_POS, smoothstep(0.0, 1.0, clampf(elapsed / seconds, 0.0, 1.0)))
	if not arrival_running:
		return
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
	_player.global_position = EXIT_POS
	_end_arrival()


func _end_arrival() -> void:
	arrival_running = false
	arrival_done = true
	(_player.get_node("CameraYaw/CameraPitch/Arm/Camera3D") as Camera3D).make_current()
	GameFlow.cinematic_lock = false
	GameFlow.set_hud_visible(true)
	GameFlow.end_cinematic()


func _wait(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds and arrival_running:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
