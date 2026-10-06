extends CharacterBody3D
## Jon Nash en tercera persona: WASD, SHIFT corre, ESPACIO salta, ratón para la cámara, Esc suelta el ratón.
## E (interactuar) lo maneja cada Interactable; Q (visión) lo maneja EquilibriumVision.
## ESPACIO solo salta si no hay diálogo en curso: con un diálogo, GameFlow lo usa para pasar de línea.

## Mitad de lo que era (4.5 m/s): Nash camina y corre a la mitad de velocidad; la animación va al mismo ritmo (ver `_apply_anim_scale`).
@export var speed := 2.25
@export var run_multiplier := 1.75
@export var jump_velocity := 6.5
@export var mouse_sensitivity := 0.003
@export var gravity := 20.0

@onready var _yaw: Node3D = $CameraYaw
@onready var _pitch: Node3D = $CameraYaw/CameraPitch
@onready var _visual: Node3D = $Visual
@onready var _camera: Camera3D = $CameraYaw/CameraPitch/Arm/Camera3D

var _base_fov := 70.0
var is_running := false
## El modelo animado de Nash (idle / walk / run; al hablar lo anima su SpeakerActor).
var model: CharacterModel
## Una cinemática mueve a Nash por su cuenta (llegada, final): entonces ella elige walk / idle, no este script.
var scripted_motion := false:
	set(value):
		scripted_motion = value
		_apply_anim_scale()

## Velocidad de la animación de caminar/correr con el jugador al mando (la mitad que en las cinemáticas, donde Nash se mueve solo).
const MANUAL_ANIM_SCALE := 0.75
const SCRIPTED_ANIM_SCALE := 1.5


const SpeakerActor := preload("res://scripts/speaker_actor.gd")


func _ready() -> void:
	add_to_group("player")
	_base_fov = _camera.fov
	model = _visual.get_node_or_null("Model") as CharacterModel
	_apply_anim_scale()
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
		_yaw.rotate_y(-event.relative.x * mouse_sensitivity)
		_pitch.rotation.x = clampf(_pitch.rotation.x - event.relative.y * mouse_sensitivity, -1.2, 0.35)
	elif event.is_action_pressed("jump"):
		if is_on_floor() and not GameFlow.is_player_locked() and not DialogueManager.is_playing():
			velocity.y = jump_velocity
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE \
			and not GameFlow.choice_lock:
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

	is_running = direction.length() > 0.1 and Input.is_action_pressed("run")
	var current_speed := speed * (run_multiplier if is_running else 1.0)
	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed
	move_and_slide()

	if model != null and not scripted_motion:
		model.locomote(direction.length() > 0.1, is_running)
	if direction.length() > 0.1:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-direction.x, -direction.z), 10.0 * delta)
	# Al correr el campo de visión se abre un poco (sensación de velocidad, sin carteles)
	_camera.fov = lerpf(_camera.fov, _base_fov + (6.0 if is_running else 0.0), 1.0 - exp(-6.0 * delta))


func _apply_anim_scale() -> void:
	if model == null:
		return
	var anim_scale := SCRIPTED_ANIM_SCALE if scripted_motion else MANUAL_ANIM_SCALE
	model.walk_speed_scale = anim_scale
	model.run_speed_scale = anim_scale
