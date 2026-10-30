extends CharacterBody3D
## Jon Nash en tercera persona: WASD, SHIFT corre, ESPACIO salta, ratón para la cámara, Esc suelta el ratón.
## E (interactuar) lo maneja cada Interactable; Q (visión) lo maneja EquilibriumVision.
## ESPACIO solo salta si no hay diálogo en curso: con un diálogo, GameFlow lo usa para pasar de línea.

## 3.0 m/s caminando y 7.7 m/s corriendo (antes 3.175 y 5.6, y antes 2.25 y 3.9: con 2.25 se hacía eterno cruzar el patio); la animación va al
## mismo ritmo (ver `_apply_anim_scale`).
@export var speed := 3.0
@export var run_multiplier := 2.567  # correr = 7.7 m/s
const BURST_SECONDS := 0.3
@export var jump_velocity := 5.6  # 0.78 m de altura, 0.56 s en el aire
@export var mouse_sensitivity := 0.003
@export var gravity := 20.0

@onready var _yaw: Node3D = $CameraYaw
@onready var _pitch: Node3D = $CameraYaw/CameraPitch
@onready var _visual: Node3D = $Visual
@onready var _camera: Camera3D = $CameraYaw/CameraPitch/Arm/Camera3D

var _base_fov := 70.0
var is_running := false
var _jump_age := 0.0  # segundos desde que despegó (la animación espera a dejar el suelo antes de terminar)
var _moving_input := false
var _burst := 0.0  # 1 al empezar a correr, baja a 0 en BURST_SECONDS
var _last_pos := Vector3.ZERO
var _walking_sound := 0  # 0 quieto, 1 camina, 2 corre (según lo que se movió de verdad)
var _air_time := 0.0
## El modelo animado de Nash (idle / walk / run; al hablar lo anima su SpeakerActor).
var model: CharacterModel
## Una cinemática mueve a Nash por su cuenta (llegada, final): entonces ella elige walk / idle, no este script.
var scripted_motion := false:
	set(value):
		scripted_motion = value
		_apply_anim_scale()

## Velocidad de la animación de caminar y de correr (1 = el paso de Mixamo: ~1.8 m/s caminando y ~3 m/s corriendo). Con 3.4 y 5.9 m/s
## los pies no patinan del todo si la caminata va a 1.5-1.6 y la carrera a 1.9.
const MANUAL_WALK_SCALE := 1.01
const MANUAL_RUN_SCALE := 1.03
const SCRIPTED_WALK_SCALE := 1.5


const SpeakerActor := preload("res://scripts/speaker_actor.gd")


func _ready() -> void:
	add_to_group("player")
	add_to_group("traffic_obstacle")  # los autos del tráfico frenan si Nash se les cruza por delante
	_base_fov = _camera.fov
	model = _visual.get_node_or_null("Model") as CharacterModel
	if model != null:
		model.line_gestures = false  # al interactuar o hablar Nash se queda en reposo: sin animaciones extra
		model.track_feet = true  # un paso suena cada vez que un pie toca el suelo
		model.straighten_feet = true  # parado, los pies miran hacia adelante (el reposo de Mixamo los abre como pato)
		model.footstep.connect(_on_footstep)
	_apply_anim_scale()
	_last_pos = global_position
	# Nash en los planos de diálogo: su cara y hacia dónde mira (el modelo "Visual"); se arma aquí para no tocar Player.tscn
	var actor := Node.new()
	actor.set_script(SpeakerActor)
	actor.name = "SpeakerActor"
	actor.set("speaker_id", "NASH")
	actor.set("focus_height", 1.72)
	actor.set("front_node", NodePath("../Visual"))
	add_child(actor)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if GameFlow.is_player_locked():
			return
		var sensitivity := mouse_sensitivity * GameSettings.look_scale()  # OPCIONES → SENSIBILIDAD
		_yaw.rotate_y(-event.relative.x * sensitivity)
		_pitch.rotation.x = clampf(_pitch.rotation.x - event.relative.y * sensitivity, -1.2, 0.35)
	elif event.is_action_pressed("attack") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_try_punch()
	elif event.is_action_pressed("jump"):
		if is_on_floor() and not scripted_motion and not GameFlow.is_player_locked() and (not DialogueManager.is_playing() or DialogueManager.current_node_id.begins_with("NASH_FACTO_")):  # pensando un facto (Q) también se salta
			velocity.y = jump_velocity
			_jump_age = 0.0
			if model != null:  # el salto físico manda; la animación lo acompaña y dura lo que el salto en el aire
				model.start_jump(is_running and _moving_input, 2.0 * jump_velocity / gravity)
	elif event.is_action_pressed("ui_cancel"):
		if not GameFlow.can_open_pause():  # con el menú de pausa disponible Esc lo abre (él recuerda si el ratón estaba capturado)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE \
			and not GameFlow.choice_lock and not GameFlow.is_map_open():  # un clic fuera de la ventana del mapa no le roba el ratón
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var direction := Vector3.ZERO
	if not GameFlow.is_player_locked():
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		direction = _yaw.global_transform.basis * Vector3(input.x, 0.0, input.y)
		direction.y = 0.0
		direction = direction.normalized()

	_moving_input = direction.length() > 0.1
	var was_running := is_running
	is_running = direction.length() > 0.1 and Input.is_action_pressed("run")
	if is_running and not was_running and is_on_floor():
		_burst = 1.0  # arranque de la carrera: un impulso corto y un golpe de cámara
	_burst = maxf(_burst - delta / BURST_SECONDS, 0.0)
	var current_speed := speed * (run_multiplier if is_running else 1.0) * (1.0 + 0.3 * _burst)
	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed
	move_and_slide()

	_jump_age += delta
	if model != null and model.is_jumping() and is_on_floor() and _jump_age > 0.12:
		model.end_jump()
	if model != null and not scripted_motion:
		model.locomote(direction.length() > 0.1, is_running)
	if direction.length() > 0.1:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-direction.x, -direction.z), 10.0 * delta)
	# Al correr el campo de visión se abre un poco (sensación de velocidad, sin carteles)
	_update_sound(delta)
	var fov_target := _base_fov + (6.0 if is_running else 0.0) + 8.0 * _burst + (3.0 if not is_on_floor() else 0.0)
	_camera.fov = lerpf(_camera.fov, fov_target, 1.0 - exp(-8.0 * delta))


## Pasos (WALK / RUN de assets/audio/efectos/) y caída. Se mide el desplazamiento real: así también suenan las caminatas de las
## cinemáticas (llegada, final) y no suenan si Nash empuja una pared o está quieto. Un salto grande (teletransporte) no cuenta.
func _update_sound(delta: float) -> void:
	var moved := Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length() / maxf(delta, 0.0001)
	_last_pos = global_position
	var gait := 0
	if is_visible_in_tree() and moved > 0.5 and moved < 14.0 and (is_on_floor() or scripted_motion):
		gait = 2 if (is_running and not scripted_motion) else 1
	if model == null or not model.can_track_feet():
		Sfx.footsteps(gait)  # sin huesos de los pies: los pasos suenan como bucle por tiempo
	_walking_sound = gait
	if is_on_floor():
		if _air_time > 0.3 and not scripted_motion:
			Sfx.play("land_thud", clampf(-9.0 + _air_time * 6.0, -9.0, -2.0), randf_range(0.95, 1.05))  # el golpe seco de las suelas al caer
		_air_time = 0.0
	else:
		_air_time += delta


## Un pie tocó el suelo: suena un paso (WALK o RUN, cortados paso a paso por Tools/slice_steps.py) si Nash de verdad se está moviendo.
func _on_footstep(_side: int) -> void:
	if _walking_sound > 0 and is_visible_in_tree() and (is_on_floor() or scripted_motion):
		Sfx.step(_walking_sound == 2)


func _apply_anim_scale() -> void:
	if model == null:
		return
	model.walk_speed_scale = SCRIPTED_WALK_SCALE if scripted_motion else MANUAL_WALK_SCALE
	model.run_speed_scale = MANUAL_RUN_SCALE


## Golpear (F o clic, como en GTA): Nash no le pega a nadie. Si hay alguien a mano, lo dice (NASH_NO_PELEA_*, en orden y sin
## repetir seguido); lejos de todos no pasa nada.
const PUNCH_REACH := 2.4
const PUNCH_COOLDOWN := 2.5
var _punch_line := 0
var _punch_ready_at := 0.0


func _try_punch() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _punch_ready_at or scripted_motion or GameFlow.is_player_locked() or DialogueManager.is_playing():
		return
	if GameFlow.state != GameFlow.State.TERMINAL and GameFlow.state != GameFlow.State.PARAGSHA:
		return
	var near := false
	for node: Node in get_tree().get_nodes_in_group("character_models"):
		var other := node as Node3D
		if other == null or is_ancestor_of(other) or not other.is_visible_in_tree():
			continue
		if other.global_position.distance_to(global_position) < PUNCH_REACH:
			near = true
			break
	if not near:
		return
	var lines: Array[String] = []
	var i := 1
	while DialogueManager.has_node_id("NASH_NO_PELEA_%02d" % i):
		lines.append("NASH_NO_PELEA_%02d" % i)
		i += 1
	if lines.is_empty():
		return
	_punch_ready_at = now + PUNCH_COOLDOWN
	DialogueManager.play_node(lines[_punch_line % lines.size()])
	_punch_line += 1
