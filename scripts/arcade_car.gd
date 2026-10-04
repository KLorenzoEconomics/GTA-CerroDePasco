extends Node3D
## Auto arcade del taxi (lo maneja el jugador, que es Wilmer, de la salida a la garita).
## Sin VehicleBody3D ni física: el auto se mueve en "coordenadas de calle" sobre el modelo de la calle (road_model.gd):
##   s = distancia recorrida, d = desplazamiento lateral (positivo a la derecha), psi = giro respecto a la calle.
## Así sigue las curvas y las cuestas sin rebotes ni ruedas enganchadas, y los rieles (|d| máximo) lo frenan al rozarlos.
##   W/S (o flechas) acelerar y frenar/reversa · A/D girar
## El tráfico lo golpea por Areas (capa 16): un choque le quita velocidad y lo empuja de lado, sin daño.
## Al llegar a la garita, begin_stop() lo frena solo hasta detenerlo en la línea de parada y emite `stopped`.
## boost() da un empujón de velocidad (el QTE "¡MÁS RÁPIDO!").

signal bumped
signal stopped

@export var max_speed := 26.0
@export var acceleration := 15.0
@export var brake_force := 30.0
@export var coast_drag := 3.0
@export var reverse_max := 7.0
@export var max_steer_rate := 1.9
@export var bump_cooldown := 0.6
## Desplazamiento lateral máximo: los rieles están a 4.2 m del centro y el auto mide ~1.9 m de ancho.
@export var lateral_limit := 3.1
## Cuánto frena o empuja la pendiente (m/s² por unidad de pendiente: una cuesta del 10 % son 0.8 m/s²).
@export var grade_force := 8.0
## Desaceleración cómoda con la que frena solo al llegar a la parada (m/s²).
@export var stop_comfort := 8.0

var road: RefCounted
## Distancia a lo largo de la calle, desplazamiento lateral y giro respecto a la calle (+ = hacia la izquierda).
var s := 0.0
var d := 0.0
var psi := 0.0
## Velocidad con signo a lo largo del morro (negativa = reversa).
var speed := 0.0
var controllable := false
var active := false
var stopping := false

var _stop_s := 0.0
var _stop_lateral := 0.0
var _bump_timer := 0.0
var _boost_timer := 0.0
var _boost_fraction := 0.0
var _rail_scrape := false

@onready var _visual: Node3D = $Visual
@onready var _hitbox: Area3D = $Hitbox


func _ready() -> void:
	_hitbox.area_entered.connect(_on_hitbox_area_entered)
	deactivate()


## Coloca el auto en la calle (distancia, desplazamiento lateral y velocidad iniciales).
func activate(road_model: RefCounted, start_s := 0.0, start_d := 0.0, start_speed := 0.0) -> void:
	road = road_model
	s = start_s
	d = start_d
	psi = 0.0
	speed = start_speed
	stopping = false
	active = true
	visible = true
	_place()
	set_physics_process(true)


func deactivate() -> void:
	active = false
	controllable = false
	stopping = false
	visible = false
	set_physics_process(false)


## Empujón: durante `seconds` el auto acelera más y llega hasta max_speed * (1 + fraction).
func boost(fraction: float, seconds: float) -> void:
	_boost_fraction = fraction
	_boost_timer = seconds


func top_speed() -> float:
	return max_speed * (1.0 + (_boost_fraction if _boost_timer > 0.0 else 0.0))


## Velocidad máxima de giro (rad/s) con la velocidad actual: parado no gira y a alta velocidad se endurece.
func steer_rate() -> float:
	var grip := clampf(absf(speed) / 5.0, 0.0, 1.0)
	return lerpf(max_steer_rate, max_steer_rate * 0.45, clampf(absf(speed) / top_speed(), 0.0, 1.0)) * grip


## Quita el control y frena solo hasta detenerse en la distancia `stop_at` de la calle, arrimándose al desplazamiento
## lateral `lateral` (positivo = a la derecha: el taxi se estaciona junto a la entrada de Cráter).
func begin_stop(stop_at: float, lateral := 0.0) -> void:
	controllable = false
	stopping = true
	_stop_s = stop_at
	_stop_lateral = clampf(lateral, -lateral_limit, lateral_limit)


func _physics_process(delta: float) -> void:
	if not active or road == null:
		return
	var throttle := 0.0
	var steer := 0.0
	if controllable:
		throttle = Input.get_axis("move_back", "move_forward")
		steer = Input.get_axis("move_right", "move_left")  # +1 = girar a la izquierda
	elif stopping:
		var inputs := _stop_inputs()
		throttle = inputs.x
		steer = inputs.y

	_update_speed(throttle, delta)
	_bump_timer = maxf(_bump_timer - delta, 0.0)
	_boost_timer = maxf(_boost_timer - delta, 0.0)

	# Movimiento sobre la calle. kappa > 0 = curva a la izquierda; a la derecha del eje (d > 0) el camino es más largo
	# en esas curvas y más corto en las curvas a la derecha.
	var kappa: float = road.kappa_at(s)
	var omega := steer * steer_rate() * signf(speed)
	var ds_dt := speed * cos(psi) / maxf(1.0 + kappa * d, 0.3)
	s += ds_dt * delta
	d -= speed * sin(psi) * delta
	psi = wrapf(psi + (omega - kappa * ds_dt) * delta, -PI, PI)

	_rail_scrape = false
	if absf(d) > lateral_limit:
		var outward := signf(d)
		d = outward * lateral_limit
		if sin(psi) * outward < 0.0:  # apunta hacia afuera: el riel lo endereza
			psi *= 0.4
		_rail_scrape = true
		speed *= 1.0 - minf(0.9 * delta, 0.5)
		if _bump_timer <= 0.0 and absf(speed) > 6.0:
			_bump_timer = bump_cooldown
			speed *= 0.82
			bumped.emit()
	if s >= road.length - 0.3:  # se acabó la calle
		s = road.length - 0.3
		speed = minf(speed, 0.0)
	elif s <= 0.0:
		s = 0.0
		speed = maxf(speed, 0.0)

	_place()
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
	if absf(speed) > 0.5 or throttle != 0.0:
		speed -= grade_force * road.grade_at(s) * delta  # cuesta arriba frena, cuesta abajo empuja
	speed = clampf(speed, -reverse_max, top_speed())


## Frenado automático: sigue un perfil de velocidad que llega a cero justo en la línea de parada.
## Devuelve Vector2(acelerador, giro).
func _stop_inputs() -> Vector2:
	var remaining := _stop_s - s
	var wanted := sqrt(2.0 * stop_comfort * maxf(remaining, 0.0))
	if remaining > 0.8:
		wanted = maxf(wanted, 1.0)  # un hilo de velocidad para no quedarse corto
	var throttle := clampf((wanted - speed) * 0.7, -1.0, 0.6)
	if (remaining <= 0.6 and speed < 0.15) or (remaining < -1.0 and speed < 0.6):
		speed = 0.0
		stopping = false
		stopped.emit()
		return Vector2.ZERO  # ya quieto: ni acelerador ni giro (con el freno puesto se iría hacia atrás)
	# sigue la calle (aunque haya curva) y vuelve hacia el centro: giro necesario para la curvatura que viene
	# más un ajuste del rumbo hacia el centro
	var ahead := minf(s + 3.0 + maxf(speed, 0.0) * 0.2, road.length)
	var target_psi := clampf((d - _stop_lateral) * 0.15, -0.3, 0.3)
	var omega: float = road.kappa_at(ahead) * maxf(speed, 0.0) + 3.0 * (target_psi - psi)
	var steer := clampf(omega / maxf(steer_rate(), 0.2), -1.0, 1.0)
	return Vector2(throttle, steer)


## Pone el nodo en el mundo según (s, d, psi): altura y cabeceo de la calle, giro de la calle más psi.
func _place() -> void:
	var yaw: float = road.yaw_at(s) + psi
	var pos: Vector3 = road.world_position(s, d)
	var basis := Basis.from_euler(Vector3(road.pitch_at(s), yaw, 0.0), EULER_ORDER_YXZ)
	global_transform = Transform3D(basis, pos)


func _on_hitbox_area_entered(area: Area3D) -> void:
	if _bump_timer > 0.0 or not area.is_in_group("traffic_bump"):
		return
	_bump_timer = bump_cooldown
	var away: Vector3 = global_position - area.global_position
	var side: float = signf(away.dot(road.right_at(s)))
	d = clampf(d + (side if side != 0.0 else 1.0) * 0.7, -lateral_limit, lateral_limit)
	speed *= 0.4
	bumped.emit()
