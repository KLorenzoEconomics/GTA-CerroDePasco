extends PathFollow3D
## Auto del tráfico (NPC): recorre un Path3D cerrado en bucle y VIVE como en un GTA: tiene su propia velocidad de crucero, frena
## si hay otro auto delante (guarda la distancia) o si el jugador (Nash a pie, o el taxi que maneja Wilmer) se le cruza por
## delante, vuelve a acelerar cuando se despeja, y si lo chocan sale empujado de lado y girando antes de enderezarse.
## Los autos del carril de ida y de vuelta comparten el mismo bucle (con un retorno en U fuera de la vista, escondido por la niebla).
## Solo se ven mientras están sobre la calle de verdad: `visible_ranges` son los tramos (en `progress`) donde se ven.
##
## Los obstáculos que respetan son los nodos del grupo `traffic_obstacle` (Nash y el taxi del jugador).
## El nodo hijo "Body" (el modelo) es el que se desplaza y gira al recibir un golpe (`shove`).

## Velocidad de crucero (m/s). La real (`current_speed`) sube y baja según el tráfico.
@export var speed := 12.0
@export var visible_ranges: Array[Vector2] = []
## Aceleración y frenada (m/s²) y largo del auto (m, para medir el hueco con el de adelante).
@export var accel := 4.5
@export var brake := 13.0
@export var length := 4.6
## Hueco mínimo con el de adelante (m) y segundos de distancia que guarda a velocidad de crucero.
@export var min_gap := 4.5
@export var follow_time := 1.2
## Ancho (m, a cada lado del eje) en que un peatón o auto "está en el camino".
@export var lane_half_width := 1.7
## Distancia del centro del auto a su parachoques (m): desde ahí se mide cuánto falta para llegar a Nash o al taxi del jugador.
## 0 = se deduce del tipo (bus 5.3, auto 2.3; la caja de choque del bus mide 10.6 m).
@export var front_offset := 0.0
## Si es false ignora a los demás (autos y jugador): va siempre a su velocidad de crucero (lo usan las pruebas).
@export var yields := true

## Velocidad real ahora (m/s): lo que se ve; la de crucero es `speed`.
var current_speed := 0.0
## El auto frena por alguien (lo leen las pruebas).
var braking_for_obstacle := false

var _body: Node3D
var _path_length := 0.0
var _shove_offset := 0.0
var _shove_velocity := 0.0
var _shove_yaw := 0.0
var _shove_yaw_velocity := 0.0
var _body_rest := Vector3.ZERO
## Inclinación de cabeceo (rad, + = trompa arriba) y elevación (m) con que el cuerpo se apoya en la calle bajo sus dos ejes.
var _ride_pitch := 0.0
var _ride_lift := 0.0
## Motor con posición (se oye al pasar a tu lado) y su tono base.
var _engine: AudioStreamPlayer3D
var _engine_base := 1.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON  # (ver arcade_car.gd)
	loop = true
	rotation_mode = PathFollow3D.ROTATION_Y  # el rumbo lo da la curva; la inclinación la calcula `_update_ride` con los ejes del auto
	add_to_group("traffic_cars")
	current_speed = speed
	if front_offset <= 0.0:
		front_offset = 5.3 if str(get_meta("kind", "car")) == "bus" else 2.3
	_body = get_node_or_null("Body") as Node3D
	if _body != null:
		_body_rest = _body.position
	var path := get_parent() as Path3D
	if path != null and path.curve != null:
		_path_length = path.curve.get_baked_length()
	_update_ride(0.0)
	_update_shove(0.0)
	var is_bus := str(get_meta("kind", "car")) == "bus"
	_engine_base = randf_range(0.72, 0.86) if is_bus else randf_range(0.95, 1.2)
	_engine = Sfx.attach_loop_3d(self, "engine_diesel" if is_bus else "engine_idle", -8.0 if is_bus else -11.0,
			_engine_base, 40.0, 6.0)


## El nivel no pudo atender el reclamo ahora (otra charla en curso, enfriamiento, Nash pensando un facto): no se pierde, se vuelve a intentar enseguida
## en vez de esperar `BLOCKED_COMPLAIN_EVERY` s.
func retry_complaint(delay := 0.7) -> void:
	complaints = maxi(complaints - 1, 0)
	_blocked_time = BLOCKED_COMPLAIN_AFTER + complaints * BLOCKED_COMPLAIN_EVERY - delay


## Nash a pie se paró delante y el vehículo lleva `BLOCKED_COMPLAIN_AFTER` s detenido por él: el chofer (o el cobrador del bus)
## le reclama (terminal_level.gd elige la frase). Si Nash sigue plantado, a medio camino toca la bocina y cada `BLOCKED_COMPLAIN_EVERY` s
## vuelve a reclamar (`complaints` cuenta los reclamos de esta parada), hasta que se aparte.
signal blocked_by_player(car: Node3D)
const BLOCKED_COMPLAIN_AFTER := 1.1
const BLOCKED_COMPLAIN_EVERY := 5.5
var complaints := 0
var _blocked_time := 0.0
var _blocked_by_player := false
## El taxi del jugador está pegado a su trompa y no se mueve: tras BACK_AFTER s retrocede BACK_SECONDS s (como un conductor de verdad)
## para dejarlo salir, si no tiene a nadie detrás. Sin esto un choque de frente contra el riel dejaba a los dos clavados.
const BACK_AFTER := 0.9
const BACK_SECONDS := 1.8
const BACK_SPEED := 2.4
var _nose_to_nose := false
var _nose_time := 0.0
var _backing := 0.0


func _physics_process(delta: float) -> void:
	_blocked_by_player = false
	_nose_to_nose = false
	var target := minf(speed, _speed_cap())
	if _nose_to_nose and absf(current_speed) < 0.5:
		_nose_time += delta
		if _nose_time > BACK_AFTER and _backing <= 0.0 and _room_behind():
			_backing = BACK_SECONDS
	elif not _nose_to_nose:
		_nose_time = 0.0
	if _backing > 0.0:
		_backing -= delta
		target = -BACK_SPEED if _room_behind() else 0.0
	if _blocked_by_player and visible:
		_blocked_time += delta
		var next_complaint := BLOCKED_COMPLAIN_AFTER + complaints * BLOCKED_COMPLAIN_EVERY
		if _blocked_time >= next_complaint:
			complaints += 1
			blocked_by_player.emit(self)
		elif complaints > 0 and _blocked_time >= next_complaint - BLOCKED_COMPLAIN_EVERY * 0.5 \
				and _blocked_time - delta < next_complaint - BLOCKED_COMPLAIN_EVERY * 0.5:  # entre reclamo y reclamo, un bocinazo corto
			Sfx.play_3d("horn", global_position, -5.0, randf_range(0.95, 1.08), 60.0)
	elif target > 2.0:
		_blocked_time = 0.0
		complaints = 0
	braking_for_obstacle = target < speed - 0.5
	current_speed = move_toward(current_speed, target, (accel if target > current_speed else brake) * delta)
	progress += current_speed * delta
	_update_ride(delta)
	_update_shove(delta)


func _process(_delta: float) -> void:
	_update_visibility()
	if _engine != null:  # solo suena lo que se ve; el tono sube con la velocidad
		_engine.stream_paused = not visible
		_engine.pitch_scale = _engine_base * (0.8 + 0.9 * clampf(absf(current_speed) / maxf(speed, 1.0), 0.0, 1.3))


## Deja de moverse y de verse (la calle de la garita queda libre para el plano de llegada).
func freeze() -> void:
	if _engine != null:
		_engine.queue_free()
		_engine = null
	set_process(false)
	set_physics_process(false)
	visible = false


## Choque: lo empujan hacia `away` (mundo, desde quien lo golpea) con `strength` m/s: sale de lado, gira y pierde velocidad.
func shove(away: Vector3, strength: float) -> void:
	var side := signf(global_transform.basis.x.dot(away))
	if side == 0.0:
		side = 1.0
	if randf() < 0.6:  # el chofer toca la bocina (un poco después del golpe)
		Sfx.play_3d("horn", global_position, -4.0, randf_range(0.9, 1.1), 60.0, randf_range(0.3, 0.8))
	_shove_velocity += side * clampf(strength * 0.12, 0.5, 2.2)
	_shove_yaw_velocity += side * clampf(strength * 0.08, 0.3, 1.4)
	current_speed *= 0.45


## Velocidad máxima que le permite el tráfico (m/s): el auto de adelante y el jugador que está en su camino.
func _speed_cap() -> float:
	var cap := 1000.0
	if not yields:
		return cap
	if _path_length > 0.0:
		var lookahead := min_gap + current_speed * follow_time + 10.0
		for other: Node in get_tree().get_nodes_in_group("traffic_cars"):
			if other == self or other.get_parent() != get_parent():
				continue
			var gap := fposmod((other as PathFollow3D).progress - progress, _path_length) - length
			if gap < lookahead:
				var leader_speed: float = (other as Node).get("current_speed")
				cap = minf(cap, leader_speed + sqrt(2.0 * brake * 0.5 * maxf(gap - min_gap, 0.0)))
	var inverse := global_transform.affine_inverse()
	var reach := 3.0 + current_speed * 1.3
	for obstacle: Node in get_tree().get_nodes_in_group("traffic_obstacle"):
		var node := obstacle as Node3D
		if node == null or not node.is_visible_in_tree() or not visible:
			continue
		var local := inverse * node.global_position
		var ahead := -local.z - front_offset  # distancia desde el parachoques hasta el obstáculo
		if ahead > -1.5 and ahead < reach and absf(local.x) < lane_half_width:
			cap = minf(cap, sqrt(2.0 * brake * 0.6 * maxf(ahead - 2.0, 0.0)))
			if ahead < 7.0 and node.is_in_group("player"):
				_blocked_by_player = true
		# pegado al cuerpo (de lado, o ya contra el parachoques): se detiene, no lo roza ni lo arrastra
		if absf(local.x) < 2.0 and local.z > -front_offset - 0.8 and local.z < front_offset + 0.8:
			cap = 0.0
			if node.has_method("begin_stop") and local.z < 0.0:  # el taxi del jugador de frente, contra su trompa
				_nose_to_nose = true
	return cap


## ¿Hay sitio para retroceder? (ningún otro auto de su carril a menos de su largo + 3 m detrás)
func _room_behind() -> bool:
	if _path_length <= 0.0:
		return true
	for other: Node in get_tree().get_nodes_in_group("traffic_cars"):
		if other == self or other.get_parent() != get_parent() or not (other as Node3D).visible:
			continue
		var behind := fposmod(progress - (other as PathFollow3D).progress, _path_length)
		if behind < length + 3.0 and behind > 0.0:
			return false
	return true


## Apoya el cuerpo sobre la calle por debajo de sus dos ejes (a 0.7 del largo hacia cada lado): se inclina con la cuerda entre la calle
## de adelante y la de atrás y sube lo justo para que ningún eje quede bajo el asfalto. Con solo la tangente del centro (ROTATION_ORIENTED)
## la trompa se hundía casi un metro en el quiebre donde empieza una subida (la rampa del oeste de la avenida del terminal).
func _update_ride(delta: float) -> void:
	var path := get_parent() as Path3D
	if _body == null or path == null or path.curve == null or _path_length <= 0.0:
		return
	var half := front_offset * 0.7
	var front := path.to_global(path.curve.sample_baked(fposmod(progress + half, _path_length)))
	var rear := path.to_global(path.curve.sample_baked(fposmod(progress - half, _path_length)))
	var run := Vector2(front.x - rear.x, front.z - rear.z).length()
	var pitch := atan2(front.y - rear.y, maxf(run, 0.01))
	var lift := maxf((front.y + rear.y) * 0.5, global_position.y) - global_position.y
	var blend := 1.0 if delta <= 0.0 else 1.0 - exp(-14.0 * delta)
	_ride_pitch = lerp_angle(_ride_pitch, pitch, blend)
	_ride_lift = lerpf(_ride_lift, lift, blend)


func _update_shove(delta: float) -> void:
	if _body == null:
		return
	# resortes amortiguados: el auto vuelve a su carril y a su rumbo
	_shove_velocity += (-18.0 * _shove_offset - 6.0 * _shove_velocity) * delta
	_shove_offset += _shove_velocity * delta
	_shove_yaw_velocity += (-14.0 * _shove_yaw - 4.5 * _shove_yaw_velocity) * delta
	_shove_yaw += _shove_yaw_velocity * delta
	_body.position = _body_rest + Vector3(_shove_offset, _ride_lift, 0.0)
	_body.rotation.y = _shove_yaw
	_body.rotation.x = _ride_pitch


func _update_visibility() -> void:
	if visible_ranges.is_empty():
		visible = true
		return
	var shown := false
	for range_: Vector2 in visible_ranges:
		if progress >= range_.x and progress <= range_.y:
			shown = true
			break
	visible = shown
