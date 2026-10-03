extends CharacterBody3D
## Jon Nash en tercera persona: WASD, ratón para la cámara, Esc suelta el ratón.
## E (interactuar) lo maneja cada Interactable; Q (visión) lo maneja EquilibriumVision.

@export var speed := 4.5
@export var mouse_sensitivity := 0.003
@export var gravity := 20.0

@onready var _yaw: Node3D = $CameraYaw
@onready var _pitch: Node3D = $CameraYaw/CameraPitch
@onready var _visual: Node3D = $Visual


func _ready() -> void:
	add_to_group("player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if GameFlow.is_player_locked():
			return
		_yaw.rotate_y(-event.relative.x * mouse_sensitivity)
		_pitch.rotation.x = clampf(_pitch.rotation.x - event.relative.y * mouse_sensitivity, -1.2, 0.35)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE \
			and not GameFlow.choice_lock:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	var direction := Vector3.ZERO
	if not GameFlow.is_player_locked():
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		direction = _yaw.global_transform.basis * Vector3(input.x, 0.0, input.y)
		direction.y = 0.0
		direction = direction.normalized()

	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()

	if direction.length() > 0.1:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-direction.x, -direction.z), 10.0 * delta)
