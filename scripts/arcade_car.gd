extends CharacterBody3D
## Auto arcade para el tramo manejable del taxi. SIN VehicleBody3D: la física es cinemática
## (velocidad escalar + giro), así no hay rebotes raros ni ruedas que se enganchen.
##   W/S (o flechas) acelerar y frenar/reversa · A/D girar
## Los rieles de la calle son StaticBody3D (capa 1) y lo frenan al rozarlos. El tráfico lo golpea
## por Areas (capa 16): un choque le quita velocidad y lo empuja, sin daño.
## Al devolver el control (start_autopilot) un piloto automático lo reincorpora al spline.
## boost() da un empujón de velocidad (el QTE "¡MÁS RÁPIDO!").

signal bumped
signal merged

@export var max_speed := 26.0
@export var acceleration := 15.0
@export var brake_force := 30.0
@export var coast_drag := 3.0
@export var reverse_max := 7.0
@export var max_steer_rate := 1.9
@export var bump_cooldown := 0.6

## Velocidad con signo a lo largo del morro (negativa = reversa).
var speed := 0.0
var controllable := false
var active := false

var _autopilot_path: Path3D = null
var _autopilot_speed := 17.0
var _bump_push := Vector3.ZERO
var _bump_timer := 0.0
var _boost_timer := 0.0
var _boost_fraction := 0.0

@onready var _visual: Node3D = $Visual
@onready var _hitbox: Area3D = $Hitbox


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING  # calle plana: sin suelo ni gravedad
	_hitbox.area_entered.connect(_on_hitbox_area_entered)
	deactivate()


## Pone el auto en la pose (y velocidad) del taxi automático.
func activate(pose: Transform3D, start_speed: float) -> void:
	global_transform = pose
	speed = start_speed
	velocity = Vector3.ZERO
	_bump_push = Vector3.ZERO
	active = true
	visible = true
	set_physics_process(true)


func deactivate() -> void:
	active = false
	controllable = false
	_autopilot_path = null
	visible = false
	set_physics_process(false)


## Empujón: durante `seconds` el auto acelera más y llega hasta max_speed * (1 + fraction).
func boost(fraction: float, seconds: float) -> void:
	_boost_fraction = fraction
	_boost_timer = seconds


func top_speed() -> float:
	return max_speed * (1.0 + (_boost_fraction if _boost_timer > 0.0 else 0.0))


func start_autopilot(path: Path3D, target_speed: float) -> void:
	controllable = false
	_autopilot_path = path
	_autopilot_speed = target_speed


func _physics_process(delta: float) -> void:
	var throttle := 0.0
	var steer := 0.0
	if controllable:
		throttle = Input.get_axis("move_back", "move_forward")
		steer = Input.get_axis("move_right", "move_left")  # +1 = girar a la izquierda
	elif _autopilot_path != null:
		var inputs := _autopilot_inputs()
		throttle = inputs.x
		steer = inputs.y

	_update_speed(throttle, delta)
	_bump_timer = maxf(_bump_timer - delta, 0.0)
	_boost_timer = maxf(_boost_timer - delta, 0.0)

	# Dirección: el giro depende de la velocidad (parado no gira) y se endurece a alta velocidad.
	var grip := clampf(absf(speed) / 5.0, 0.0, 1.0)
	var rate := lerpf(max_steer_rate, max_steer_rate * 0.45, clampf(absf(speed) / top_speed(), 0.0, 1.0))
	rotate_y(steer * rate * grip * signf(speed) * delta)

	var forward := -global_transform.basis.z
	velocity = forward * speed + _bump_push
	velocity.y = 0.0
	move_and_slide()
	global_position.y = 0.0
	# Si un riel lo frena, la velocidad real manda.
	speed = clampf(get_real_velocity().dot(forward), -reverse_max, top_speed())
	_bump_push = _bump_push.move_toward(Vector3.ZERO, 12.0 * delta)

	# Inclinación de la carrocería en las curvas
	var roll := -steer * 0.07 * clampf(speed / top_speed(), 0.0, 1.0)
	_visual.rotation.z = lerpf(_visual.rotation.z, roll, 6.0 * delta)


func _update_speed(throttle: float, delta: float) -> void:
	if throttle > 0.0:
		if speed >= 0.0:
			var boosted := 1.8 if _boost_timer > 0.0 else 1.0
			speed += acceleration * boosted * throttle * (1.0 - clampf(speed / top_speed(), 0.0, 1.0) * 0.6) * delta
		else:
			speed += brake_force * delta
	elif throttle < 0.0:
		if speed > 0.0:
			speed -= brake_force * -throttle * delta
		else:
			speed -= acceleration * 0.6 * -throttle * delta
	else:
		speed = move_toward(speed, 0.0, coast_drag * delta)
	speed = clampf(speed, -reverse_max, top_speed())


## Piloto automático (persecución pura): apunta a un punto un poco adelante sobre el spline.
## Devuelve Vector2(acelerador, giro). Emite `merged` cuando ya va sobre la línea y alineado.
func _autopilot_inputs() -> Vector2:
	var curve := _autopilot_path.curve
	var offset := curve.get_closest_offset(_autopilot_path.to_local(global_position))
	var closest := _autopilot_path.to_global(curve.sample_baked(offset))
	var lookahead := 8.0 + absf(speed) * 0.6
	var target := _autopilot_path.to_global(curve.sample_baked(minf(offset + lookahead, curve.get_baked_length())))

	var to_target := target - global_position
	to_target.y = 0.0
	var forward := -global_transform.basis.z
	var angle := forward.signed_angle_to(to_target, Vector3.UP)  # + = el objetivo está a la izquierda
	var lateral := Vector2(global_position.x - closest.x, global_position.z - closest.z).length()
	if lateral < 1.0 and absf(angle) < 0.12:
		_autopilot_path = null
		merged.emit()
	return Vector2(clampf((_autopilot_speed - speed) * 0.5, -1.0, 1.0), clampf(angle * 2.0, -1.0, 1.0))


func _on_hitbox_area_entered(area: Area3D) -> void:
	if _bump_timer > 0.0 or not area.is_in_group("traffic_bump"):
		return
	_bump_timer = bump_cooldown
	var away := global_position - area.global_position
	away.y = 0.0
	_bump_push = away.normalized() * 4.0
	speed *= 0.4
	bumped.emit()
