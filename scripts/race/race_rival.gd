extends Node3D
## Rival de "VUELTA AL TAJO": el taxi de Don Wilmer, que sigue la pista a velocidad CONSTANTE por un carril fijo (sin IA ni física).
## Está en el grupo "traffic_cars" para que el auto del jugador choque con él como con el tráfico del taxi (arcade_car.gd: `_resolve_traffic`
## lee `current_speed`, la meta `kind` y el nodo `Body`).

var road: RefCounted
## Distancia de la calle y desplazamiento lateral (+ = derecha).
var s := 0.0
var d := 1.8
## Velocidad constante (m/s) y velocidad actual (la lee el choque del jugador).
var speed := 19.0
var current_speed := 0.0
var running := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_to_group("traffic_cars")
	set_meta("kind", "car")


func place(road_model: RefCounted, start_s: float, lateral: float) -> void:
	road = road_model
	s = start_s
	d = lateral
	running = false
	current_speed = 0.0
	_place()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if road == null or not running:
		return
	s = minf(s + speed * delta, road.length - 0.3)
	current_speed = speed
	_place()


## Segundos que le faltan (desde ahora) para llegar a la distancia `target_s` de la calle.
func time_to(target_s: float) -> float:
	return maxf(target_s - s, 0.0) / speed


func _place() -> void:
	var yaw: float = road.yaw_at(s)
	var basis := Basis.from_euler(Vector3(road.pitch_at(s), yaw, 0.0), EULER_ORDER_YXZ)
	global_transform = Transform3D(basis, road.world_position(s, d))
