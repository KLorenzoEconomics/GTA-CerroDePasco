extends Node3D
## Un vehículo del tráfico de "VUELTA AL TAJO": da vueltas al circuito a velocidad constante por un carril fijo (sin IA ni física, como el rival). El auto del jugador
## choca con él como con el tráfico del taxi (arcade_car.gd: `_resolve_traffic` lee el grupo "traffic_cars", la meta `kind`, el nodo `Body` y `current_speed`).
## Va por la derecha (el mismo sentido que la carrera) a la velocidad del rival: nunca lo alcanza ni se le cruza, y el jugador lo rebasa por la izquierda.

const RouteBuilder := preload("res://scripts/route_builder.gd")

var track: RefCounted
## Distancia (m) por el circuito cerrado y desplazamiento lateral (+ = derecha).
var lap_s := 0.0
var d := 2.2
var speed := 19.0
var current_speed := 0.0
var running := false
## Tras un golpe baja la marcha un momento (se suelta del auto del jugador en vez de arrastrarlo) y recupera la velocidad.
const SLOW_SECONDS := 1.8
const SLOW_RECOVER := 0.7
var _slow := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_to_group("traffic_cars")
	add_to_group("race_traffic")


func place(race_track: RefCounted, start_s: float, lateral: float) -> void:
	track = race_track
	lap_s = fposmod(start_s, track.loop_length)
	d = lateral
	running = false
	current_speed = 0.0
	_slow = 0.0
	_place()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if track == null or not running:
		return
	_slow = maxf(_slow - delta, 0.0)
	current_speed = speed * (1.0 - 0.6 * clampf(_slow / SLOW_RECOVER, 0.0, 1.0))
	lap_s = fposmod(lap_s + current_speed * delta, track.loop_length)
	_place()


## Lo chocó el auto del jugador (arcade_car.gd): frena un momento.
func shove(_direction: Vector3, _strength: float) -> void:
	_slow = SLOW_SECONDS


func _place() -> void:
	var yaw: float = track.yaw_at_loop(lap_s)
	var pos: Vector3 = track.position_at_loop(lap_s)
	var ahead: Vector3 = track.position_at_loop(lap_s + 2.0)
	var behind: Vector3 = track.position_at_loop(lap_s - 2.0)
	var pitch := atan2(ahead.y - behind.y, Vector2(ahead.x - behind.x, ahead.z - behind.z).length())
	global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0), EULER_ORDER_YXZ), pos + RouteBuilder.right_of(yaw) * d)
