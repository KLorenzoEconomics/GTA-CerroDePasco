extends Node3D
## Auto arcade del taxi (lo maneja el jugador, que es Wilmer, de la salida a la garita) con la sensación de un GTA V.
## Sin VehicleBody3D ni física: el auto se mueve en "coordenadas de calle" sobre el modelo de la calle (road_model.gd):
##   s = distancia recorrida, d = desplazamiento lateral (positivo a la derecha), psi = giro de la NARIZ respecto a la calle,
##   vel_angle = giro de la DIRECCIÓN DE MARCHA respecto a la calle (positivo = a la izquierda).
## Así sigue las curvas y las cuestas sin rebotes ni ruedas enganchadas, y los rieles (|d| máximo) lo frenan al rozarlos.
##
## Controles (como en GTA V con teclado):
##   W / S (o flechas) acelerar y frenar (parado, S da reversa) · A / D girar · ESPACIO freno de mano (derrape)
## Lo que lo hace sentir como un auto de verdad:
##   * el volante tiene inercia (tarda ~0.2 s en llegar al tope y vuelve solo) y se endurece con la velocidad;
##   * la dirección de marcha SIGUE a la nariz con retraso (`grip`): al girar fuerte el auto "patina" un poco hacia afuera, y con
##     el freno de mano la cola se va (derrape) y pierde velocidad; el humo de las llantas y el chirrido visual lo delatan;
##   * la carrocería se cabecea al acelerar y frenar, se inclina en las curvas y rebota con la velocidad;
##   * chispas al rozar los rieles; el tráfico (NPC) sale empujado y girando cuando lo chocan (`TrafficCar.shove`).
## Al llegar a la garita, begin_stop() lo frena solo hasta detenerlo en la línea de parada y emite `stopped`.
## boost() da un empujón de velocidad (el QTE "¡MÁS RÁPIDO!").

signal bumped
signal stopped
## Un golpe (con otro vehículo o un riel): `strength` es la velocidad de choque (m/s) y `local_point` dónde pegó, en el espacio del taxi.
signal crashed(strength: float, local_point: Vector3)

## Medidas del taxi (mitad del ancho y del largo, m) para chocar con el tráfico como un cuerpo sólido.
## Medio ancho y medio largo de la carrocería para los choques (los cambia set_body_size: un código puede poner un bus).
var half_width := 0.95
var half_length := 2.25

@export var max_speed := 26.0
@export var acceleration := 15.0
@export var brake_force := 30.0
@export var coast_drag := 3.0
@export var reverse_max := 7.0
@export var max_steer_rate := 1.5
@export var bump_cooldown := 0.6
## Un choque suena y abolla UNA vez por contacto (VUELTA AL TAJO): mientras el auto siga pegado a otro vehículo o al riel no se repite cada 0.45 s ni cada 0.6 s.
@export var crash_once_per_contact := false
## Segundos sin tocar nada tras los cuales un nuevo roce cuenta como otro choque.
const CONTACT_RELEASE := 0.9
## Desplazamiento lateral máximo: los rieles están a 4.2 m del centro y el auto mide ~1.9 m de ancho.
@export var lateral_limit := 3.1
## Cuánto frena o empuja la pendiente (m/s² por unidad de pendiente: una cuesta del 10 % son 0.8 m/s²).
@export var grade_force := 8.0
## Desaceleración cómoda con la que frena solo al llegar a la parada (m/s²).
@export var stop_comfort := 8.0
@export_group("Sensación de manejo")
## Qué tan rápido llega el volante al tope al apretar A/D (1/s) y qué tan rápido vuelve al centro al soltarlo.
@export var steer_attack := 3.0
@export var steer_release := 5.0
## Con qué fuerza (rad/s) la dirección de marcha sigue a la nariz: menos = más patinada.
@export var grip := 11.0
@export var handbrake_grip := 1.7
## Cuánto más gira la nariz con el freno de mano (la cola se va).
@export var handbrake_yaw_boost := 1.5
## Patinada máxima entre la nariz y la dirección de marcha (rad).
@export var max_slip := 0.8

var road: RefCounted
## Distancia a lo largo de la calle, desplazamiento lateral y giro de la nariz respecto a la calle (+ = hacia la izquierda).
var s := 0.0
var d := 0.0
var psi := 0.0
## Giro de la dirección de marcha respecto a la calle (+ = hacia la izquierda); sigue a `psi` con retraso.
var vel_angle := 0.0
## Velocidad con signo a lo largo de la marcha (negativa = reversa).
var speed := 0.0
## Posición del volante (-1 a 1, + = izquierda), con inercia.
var steer := 0.0
## Aceleración longitudinal suavizada (m/s²): lo usa la carrocería para cabecear.
var accel_long := 0.0
var handbrake := false
var controllable := false
var active := false
var stopping := false

var _stop_s := 0.0
var _stop_lateral := 0.0
var _bump_timer := 0.0
var _boost_timer := 0.0
var _boost_fraction := 0.0
var _rail_scrape := false
var _time := 0.0
var _smoke: Array[GPUParticles3D] = []
## Chispas al rozar el riel y en cada choque (car_sparks.gd).
var _sparks: CarSparks
var _crash_cooldown := 0.0
## Segundos seguidos tocando a otro vehículo y, mientras dura, el choque no empuja (red de seguridad: nunca se queda clavado; ver _resolve_traffic).
var _overlap_time := 0.0
var _traffic_ghost := 0.0
const STUCK_GHOST_AFTER := 3.0
const STUCK_GHOST_SECONDS := 2.2
## Sonido: tono suavizado del motor y si el freno de mano estaba puesto el fotograma anterior.
var _engine_pitch := 0.8
var _was_handbrake := false
## El daño de la carrocería (abolladuras, humo, faro roto): ver car_damage.gd.
var damage: CarDamage

@onready var _visual: Node3D = $Visual
@onready var _hitbox: Area3D = $Hitbox


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON  # se mueve a 60 Hz: entre un paso y el otro se dibuja interpolado (sin temblor)
	add_to_group("traffic_obstacle")  # el tráfico frena si se le cruza por delante
	_build_fx()
	damage = CarDamage.new()
	damage.name = "Damage"
	add_child(damage)
	damage.setup(self, _visual)
	crashed.connect(damage.hit)
	crashed.connect(_sparks.burst)
	deactivate()


## Coloca el auto en la calle (distancia, desplazamiento lateral y velocidad iniciales).
func activate(road_model: RefCounted, start_s := 0.0, start_d := 0.0, start_speed := 0.0) -> void:
	road = road_model
	s = start_s
	d = start_d
	psi = 0.0
	vel_angle = 0.0
	steer = 0.0
	speed = start_speed
	stopping = false
	active = true
	visible = true
	teleport()
	set_physics_process(true)


## Lo pone ya en su sitio (según s, d y psi) sin que el dibujado lo arrastre desde donde estaba (reaparecer, empezar).
func teleport() -> void:
	_place()
	reset_physics_interpolation()


func deactivate() -> void:
	for channel in ["taxi_engine", "taxi_tires", "taxi_skid", "taxi_scrape"]:
		Sfx.stop_loop(channel, 0.3)
	active = false
	controllable = false
	stopping = false
	visible = false
	set_physics_process(false)


## Empujón: durante `seconds` el auto acelera más y llega hasta max_speed * (1 + fraction).
func boost(fraction: float, seconds: float) -> void:
	if fraction > 0.0 and seconds > 0.0:
		Sfx.play("boost", -5.0)
	_boost_fraction = fraction
	_boost_timer = seconds


func boosting() -> bool:
	return _boost_timer > 0.0


func top_speed() -> float:
	return max_speed * (1.0 + (_boost_fraction if _boost_timer > 0.0 else 0.0))


## Velocidad máxima de giro (rad/s) con la velocidad actual: parado no gira y a alta velocidad se endurece.
func steer_rate() -> float:
	var grip_factor := clampf(absf(speed) / 5.0, 0.0, 1.0)
	return lerpf(max_steer_rate, max_steer_rate * 0.45, clampf(absf(speed) / top_speed(), 0.0, 1.0)) * grip_factor


## Cuánto patina: ángulo (rad) entre la dirección de marcha y la nariz (+ = el auto se desliza hacia la izquierda).
func slip() -> float:
	return angle_difference(psi, vel_angle)


## ¿Va derrapando? (patinada fuerte y rápido)
func is_drifting() -> bool:
	return absf(slip()) > 0.2 and absf(speed) > 6.0


## Rumbo del mundo (rotación en Y) de la nariz y de la dirección de marcha (la cámara de persecución sigue la segunda).
func nose_yaw() -> float:
	return road.yaw_at(s) + psi


func velocity_yaw() -> float:
	return road.yaw_at(s) + vel_angle


## Lo mismo que `nose_yaw` / `velocity_yaw`, pero como se DIBUJA el auto (interpolado entre un paso de física y el otro): la cámara los usa para
## no moverse a saltos de 60 Hz.
func nose_yaw_drawn() -> float:
	return get_global_transform_interpolated().basis.get_euler(EULER_ORDER_YXZ).y


func velocity_yaw_drawn() -> float:
	return nose_yaw_drawn() + angle_difference(psi, vel_angle)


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
	_time += delta
	var throttle := 0.0
	var steer_target := 0.0
	handbrake = false
	if controllable:
		throttle = Input.get_axis("move_back", "move_forward")
		steer_target = Input.get_axis("move_right", "move_left")  # +1 = girar a la izquierda
		handbrake = Input.is_action_pressed("handbrake") and not GameFlow.qte_active
		# el volante tiene inercia: tarda en llegar al tope y vuelve solo (al invertir el giro cruza el centro rápido)
		var rate := steer_attack if (steer_target != 0.0 and signf(steer_target) == signf(steer)) or steer == 0.0 else steer_release
		steer = move_toward(steer, steer_target, rate * delta)
	elif stopping:
		var inputs := _stop_inputs()
		throttle = inputs.x
		steer = inputs.y  # el frenado automático gira sin inercia: su controlador lo supone

	var previous_speed := speed
	_update_speed(throttle, delta)
	if handbrake:
		speed = move_toward(speed, 0.0, 5.5 * delta)  # las llantas traseras trabadas frenan
	_bump_timer = maxf(_bump_timer - delta, 0.0)
	_boost_timer = maxf(_boost_timer - delta, 0.0)
	accel_long = lerpf(accel_long, (speed - previous_speed) / maxf(delta, 0.0001), 1.0 - exp(-8.0 * delta))

	# Movimiento sobre la calle. kappa > 0 = curva a la izquierda; a la derecha del eje (d > 0) el camino es más largo
	# en esas curvas y más corto en las curvas a la derecha. La marcha va por `vel_angle`; la nariz (`psi`) la adelanta al girar.
	var kappa: float = road.kappa_at(s)
	var yaw_rate := steer * steer_rate() * signf(speed)
	if handbrake and absf(speed) > 5.0:
		yaw_rate *= handbrake_yaw_boost
	var ds_dt := speed * cos(vel_angle) / maxf(1.0 + kappa * d, 0.3)
	s += ds_dt * delta
	d -= speed * sin(vel_angle) * delta
	psi = wrapf(psi + (yaw_rate - kappa * ds_dt) * delta, -PI, PI)
	var follow := handbrake_grip if handbrake else grip
	follow *= 1.0 + 5.0 * (1.0 - clampf(absf(speed) / 6.0, 0.0, 1.0))  # casi parado no patina
	if not controllable:
		follow = maxf(follow, 30.0)  # el frenado automático no derrapa
	vel_angle = wrapf(vel_angle + (follow * angle_difference(vel_angle, psi) - kappa * ds_dt) * delta, -PI, PI)
	var slide := angle_difference(psi, vel_angle)
	if absf(slide) > max_slip:
		slide = signf(slide) * max_slip
		vel_angle = wrapf(psi + slide, -PI, PI)
	if absf(speed) > 1.0:
		speed -= signf(speed) * absf(sin(slide)) * absf(speed) * 1.1 * delta  # patinar raspa las llantas: pierde velocidad

	_rail_scrape = false
	if absf(d) > lateral_limit:
		var outward := signf(d)
		d = outward * lateral_limit
		if sin(vel_angle) * outward < 0.0:  # apunta hacia afuera: el riel lo endereza
			psi *= 0.4
			vel_angle *= 0.4
		_rail_scrape = true
		speed *= 1.0 - minf(0.9 * delta, 0.5)
		if _bump_timer <= 0.0 and absf(speed) > 6.0:
			_bump_timer = bump_cooldown
			var impact := absf(speed) * clampf(absf(sin(vel_angle)) + 0.3, 0.3, 1.0)
			speed *= 0.82
			bumped.emit()
			Sfx.play("crash_rail", clampf(-9.0 + impact * 0.5, -9.0, 0.0), randf_range(0.92, 1.08))
			crashed.emit(impact, Vector3(outward * half_width, 0.6, -0.4))
		if crash_once_per_contact:
			_bump_timer = maxf(_bump_timer, CONTACT_RELEASE)  # pegado al riel: el roce sigue sonando (scrape) pero no vuelve a "chocar"
	if s >= road.length - 0.3:  # se acabó la calle
		s = road.length - 0.3
		speed = minf(speed, 0.0)
	elif s <= 0.0:
		s = 0.0
		speed = maxf(speed, 0.0)

	_crash_cooldown = maxf(_crash_cooldown - delta, 0.0)
	if _hitbox.collision_mask != 0:  # (las pruebas apagan los choques con la máscara del Hitbox)
		_resolve_traffic()
	_place()
	_animate_body(delta, throttle)
	_update_fx(throttle)
	_update_sound(delta, throttle)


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
	var wheel := clampf(omega / maxf(steer_rate(), 0.2), -1.0, 1.0)
	return Vector2(throttle, wheel)


## Pone el nodo en el mundo según (s, d, psi): altura y cabeceo de la calle, giro de la calle más psi.
func _place() -> void:
	var yaw: float = road.yaw_at(s) + psi
	var pos: Vector3 = road.world_position(s, d)
	var basis := Basis.from_euler(Vector3(road.pitch_at(s), yaw, 0.0), EULER_ORDER_YXZ)
	global_transform = Transform3D(basis, pos)


## La carrocería (el nodo Visual): se cabecea al acelerar y frenar, se inclina en las curvas y al patinar, y rebota con la velocidad.
func _animate_body(delta: float, throttle: float) -> void:
	var fraction := clampf(speed / top_speed(), -0.3, 1.0)
	var pitch := clampf(accel_long * 0.0035, -0.07, 0.055)
	var roll := -steer * 0.075 * absf(fraction) + slip() * 0.12
	var rotation_target := Vector3(pitch, 0.0, roll)
	_visual.rotation = _visual.rotation.lerp(rotation_target, 1.0 - exp(-7.0 * delta))
	var bounce := 0.011 * sin(_time * 23.0) * clampf(absf(speed) / 12.0, 0.0, 1.0) * (1.0 + 0.8 * float(_rail_scrape))
	_visual.position.y = lerpf(_visual.position.y, bounce - pitch * 0.35, 1.0 - exp(-12.0 * delta))


## Choque sólido con el tráfico: el taxi y cada auto/bus son rectángulos y no se atraviesan. Si se tocan, el taxi sale por donde
## menos se encaja (se corrige `s` y `d`), pierde la velocidad con que chocó y gira un poco; el otro auto sale empujado y el golpe
## se anuncia con `crashed` (lo usa el daño de la carrocería) y `bumped`.
func _resolve_traffic() -> void:
	var yaw: float = road.yaw_at(s) + psi
	var me := road.world_position(s, d) as Vector3
	var my_c := Vector2(me.x, me.z)
	var my_f := Vector2(-sin(yaw), -cos(yaw))
	var my_r := Vector2(cos(yaw), -sin(yaw))
	var road_yaw: float = road.yaw_at(s)
	var road_f := Vector2(-sin(road_yaw), -cos(road_yaw))
	var road_r := Vector2(cos(road_yaw), -sin(road_yaw))
	var delta := get_physics_process_delta_time()
	_traffic_ghost = maxf(_traffic_ghost - delta, 0.0)
	var touching := false
	for node in get_tree().get_nodes_in_group("traffic_cars"):
		var car := node as Node3D
		if car == null or not car.is_visible_in_tree():
			continue
		var body := car.get_node_or_null("Body") as Node3D
		var xf: Transform3D = (body if body != null else car).global_transform
		var oc := Vector2(xf.origin.x, xf.origin.z)
		if my_c.distance_to(oc) > 9.0 or absf(xf.origin.y - me.y) > 2.5:
			continue
		var big := str(car.get_meta("kind", "car")) == "bus"
		var hl := 5.25 if big else 2.3  # medidas del modelo (bus 10.4 m, auto 4.6 m): sin solape que se vea
		var hw := 1.3 if big else 0.95
		var of := Vector2(-xf.basis.z.x, -xf.basis.z.z).normalized()
		var orr := Vector2(xf.basis.x.x, xf.basis.x.z).normalized()
		var candidates: Array[Vector4] = []  # (eje hacia afuera del otro auto, solape, peso)
		var separated := false
		var axis_index := -1
		for axis: Vector2 in [my_f, my_r, of, orr]:
			axis_index += 1
			var radius_me := half_length * absf(axis.dot(my_f)) + half_width * absf(axis.dot(my_r))
			var radius_other := hl * absf(axis.dot(of)) + hw * absf(axis.dot(orr))
			var gap := (my_c - oc).dot(axis)
			var overlap := radius_me + radius_other - absf(gap)
			if overlap <= 0.0:
				separated = true
				break
			var outward := axis * (1.0 if gap >= 0.0 else -1.0)
			# Los ejes de lado (my_r, orr) pesan más: un auto que se hunde en el otro de frente sale hacia atrás, no de lado de un salto de 2 m.
			candidates.append(Vector4(outward.x, outward.y, overlap, 1.0 if axis_index % 2 == 0 else 1.7))
		if separated:
			continue
		touching = true
		if _traffic_ghost > 0.0:
			continue  # red de seguridad: atascado demasiado rato, atraviesa un momento al otro auto para poder seguir
		# Sale del cuerpo del otro por el eje de menor solape que SE PUEDA: pegado al riel no hay sitio para salir de lado (el límite lateral
		# se tragaba el empuje y el taxi quedaba clavado dentro del otro auto), así que se elige el siguiente eje (hacia atrás o hacia el centro).
		candidates.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.z * a.w < b.z * b.w)
		var best := candidates[0].z
		var best_axis := Vector2(candidates[0].x, candidates[0].y)
		for candidate in candidates:
			var axis_out := Vector2(candidate.x, candidate.y)
			var new_d := d + (axis_out * (candidate.z + 0.02)).dot(road_r)
			if absf(new_d) <= lateral_limit + 0.02 or absf(new_d) < absf(d):
				best = candidate.z
				best_axis = axis_out
				break
		# el empuje (en el mundo) se pasa a la calle (s adelante, d a la derecha).
		var push := best_axis * (best + 0.02)
		s += push.dot(road_f)
		d = clampf(d + push.dot(road_r), -lateral_limit, lateral_limit)
		# Cuánto se acercaban (m/s) a lo largo de la normal del choque.
		var dir_yaw := velocity_yaw()
		var heading := Vector2(-sin(dir_yaw), -cos(dir_yaw))
		var vel := heading * speed
		var other_vel := of * float(car.get("current_speed"))
		var closing := (vel - other_vel).dot(-best_axis)
		if closing <= 0.0:
			continue
		var head_on := absf(best_axis.dot(heading))
		if crash_once_per_contact and best_axis.dot(heading) > 0.0:
			speed = minf(speed + closing * head_on * 0.9, top_speed())  # lo golpean por detrás: recibe el empuje en vez de quedarse quieto mientras lo arrastran
		else:
			speed -= signf(speed) * minf(absf(speed), closing * head_on * 1.0)  # el golpe se come la velocidad de frente
		# Resbala hacia el lado con más sitio (no se queda clavado detrás del otro): hacia el centro de la calle o, si ya está
		# ahí, hacia el lado opuesto al auto; así siempre se puede esquivar y seguir manejando.
		var there: Vector2 = road.project(Vector3(oc.x, me.y, oc.y), s)
		var side := signf(d - there.y)
		if absf(d - there.y) < 0.35:
			side = -signf(d) if absf(d) > 0.4 else 1.0
		d = clampf(d + side * minf(closing * 0.02 + 0.03, 0.12), -lateral_limit, lateral_limit)
		speed *= 1.0 - minf(2.5 * get_physics_process_delta_time() * (1.0 - head_on), 0.3)  # y rozar frena un poco
		var spin := my_f.cross(best_axis)  # de qué lado lo golpea: la nariz se desvía
		psi = wrapf(psi + clampf(spin * closing * 0.012, -0.12, 0.12), -PI, PI)
		if closing > 1.5 and _crash_cooldown <= 0.0:
			_crash_cooldown = 0.45
			var away_other := Vector3(-best_axis.x, 0.0, -best_axis.y)  # de quien choca hacia el otro auto
			if car.has_method("shove"):
				car.shove(away_other, closing)
			CarDamage.hit_npc(car, closing, Vector3((my_c.x + oc.x) * 0.5, me.y + 0.6, (my_c.y + oc.y) * 0.5))  # el otro auto también se abolla
			var to_other := Vector2(away_other.x, away_other.z)
			var local := Vector3(clampf(to_other.dot(my_r) * 3.0, -half_width, half_width), 0.6,
					clampf(-to_other.dot(my_f) * 5.0, -half_length, half_length))
			bumped.emit()
			Sfx.play("crash_heavy" if closing > 6.0 else "crash_light", clampf(-8.0 + closing * 0.7, -8.0, 2.0), randf_range(0.92, 1.08))
			crashed.emit(closing, local)
	# Red de seguridad: si lleva más de STUCK_GHOST_AFTER s tocando a otro vehículo sin poder soltarse, lo atraviesa un momento (nunca queda clavado).
	if touching:
		_overlap_time += delta
		if _overlap_time > STUCK_GHOST_AFTER:
			_traffic_ghost = STUCK_GHOST_SECONDS
			_overlap_time = 0.0
	else:
		_overlap_time = maxf(_overlap_time - delta * 2.0, 0.0)
	if touching and crash_once_per_contact:
		_crash_cooldown = maxf(_crash_cooldown, CONTACT_RELEASE)  # sigue pegado: no vuelve a sonar hasta soltarse


# ---------- sonido ----------

## Motor (tono con marchas: sube dentro de cada una y cae al cambiar), llantas sobre el asfalto mojado, chirrido al patinar o con el
## freno de mano y roce del riel. Todo sigue la velocidad del auto; al cambiar de escena Sfx corta estos bucles solos.
func _update_sound(delta: float, throttle: float) -> void:
	var fraction := clampf(absf(speed) / maxf(max_speed, 1.0), 0.0, 1.3)
	var gears := 4.0
	var gear := floorf(minf(fraction, 0.999) * gears)
	var within := fraction * gears - gear
	var target := 0.72 + 0.1 * gear + 0.5 * within + 0.14 * maxf(throttle, 0.0)
	if speed < -0.5:
		target = 0.8 + 0.5 * clampf(-speed / reverse_max, 0.0, 1.0)  # reversa: un lamento más agudo
	_engine_pitch = lerpf(_engine_pitch, target, 1.0 - exp(-9.0 * delta))
	Sfx.loop("taxi_engine", "engine_taxi", -11.0 + 4.0 * clampf(throttle, 0.0, 1.0) + 3.0 * fraction, _engine_pitch)
	Sfx.loop("taxi_tires", "tire_hiss", lerpf(-46.0, -17.0, clampf(absf(speed) / 18.0, 0.0, 1.0)), 0.85 + 0.35 * fraction)
	var skidding := is_drifting() or (handbrake and absf(speed) > 4.0)
	if skidding:
		Sfx.loop("taxi_skid", "tire_skid", -9.0 + minf(absf(slip()) * 6.0, 5.0), 0.9 + 0.25 * fraction, 0.12)
	else:
		Sfx.stop_loop("taxi_skid", 0.18)
	if _rail_scrape and absf(speed) > 3.0:
		Sfx.loop("taxi_scrape", "rail_scrape", -8.0, 0.8 + 0.5 * fraction, 0.05)
	else:
		Sfx.stop_loop("taxi_scrape", 0.12)
	if handbrake and not _was_handbrake and absf(speed) > 4.0:
		Sfx.play("handbrake", -6.0)
	_was_handbrake = handbrake


# ---------- humo de llantas y chispas ----------

func _build_fx() -> void:
	var soft := GradientTexture2D.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	soft.gradient = gradient
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64

	var smoke_material := StandardMaterial3D.new()
	smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_material.albedo_texture = soft
	smoke_material.albedo_color = Color(0.82, 0.82, 0.85, 0.55)
	smoke_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_material.vertex_color_use_as_albedo = true
	var smoke_quad := QuadMesh.new()
	smoke_quad.size = Vector2(1.0, 1.0)
	smoke_quad.material = smoke_material
	var smoke_process := ParticleProcessMaterial.new()
	smoke_process.direction = Vector3(0, 1, 0)
	smoke_process.spread = 35.0
	smoke_process.initial_velocity_min = 0.4
	smoke_process.initial_velocity_max = 1.4
	smoke_process.gravity = Vector3(0, 0.25, 0)
	smoke_process.scale_min = 0.9
	smoke_process.scale_max = 1.6
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	smoke_process.color_ramp = fade_texture
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.8))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	smoke_process.scale_curve = grow_texture
	for side in [-1.0, 1.0]:
		var puff := GPUParticles3D.new()
		puff.name = "TireSmoke%s" % ("L" if side < 0.0 else "R")
		puff.position = Vector3(side * 0.8, 0.22, 1.6)  # las llantas traseras (el auto mira a -Z)
		puff.amount = 22
		puff.lifetime = 0.9
		puff.local_coords = false
		puff.emitting = false
		puff.process_material = smoke_process
		puff.draw_pass_1 = smoke_quad
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		_smoke.append(puff)

	_sparks = CarSparks.new()
	_sparks.name = "Sparks"
	add_child(_sparks)


func _update_fx(throttle: float) -> void:
	var smoking := (absf(slip()) > 0.18 and absf(speed) > 5.0) or (handbrake and absf(speed) > 4.0) \
		or (throttle < -0.9 and speed > 14.0)
	for puff in _smoke:
		puff.emitting = smoking and visible
	_sparks.scrape(_rail_scrape and absf(speed) > 3.0 and visible, signf(d), absf(speed), get_physics_process_delta_time())  # del lado del riel que roza


## Otro vehículo (códigos secretos): medidas de choque, límite lateral contra los rieles, zona de golpe y daño sobre el modelo nuevo.
func set_body_size(half_len: float, half_wid: float, lateral: float, model: Node = null) -> void:
	half_length = half_len
	half_width = half_wid
	lateral_limit = lateral
	var shape := (_hitbox.get_child(0) as CollisionShape3D).shape as BoxShape3D
	if shape != null:
		shape = shape.duplicate() as BoxShape3D
		shape.size = Vector3(half_wid * 2.0, shape.size.y, half_len * 2.0)
		(_hitbox.get_child(0) as CollisionShape3D).shape = shape
	if damage != null:
		crashed.disconnect(damage.hit)
		damage.queue_free()
	damage = CarDamage.new()
	damage.name = "Damage2"
	add_child(damage)
	damage.setup(self, _visual, model)  # las abolladuras van sobre el modelo que se ve
	crashed.connect(damage.hit)
