class_name Pedestrian
extends Node3D
## Un peatón de fondo (el joven y la señorita de Meshy/Mixamo): camina por una ruta fija y, de vez en cuando, se detiene a mirar el
## celular o alrededor. Hijo suyo: un `CharacterModel` llamado "Model".
##
## No estorba: no tiene colisión (ni Nash ni el taxi lo golpean) y, si el jugador pasa a menos de `yield_radius`, solo el modelo
## se aparta unos pasos (el peatón sigue su ruta). Las posiciones de la ruta están en el espacio local del padre.

## Variantes de color de la ropa (0 = la original): el joven y la señorita cambian de malla (colores de vértice: la textura de Meshy es un atlas de islas sueltas y no admite reducir la malla).
## Se cargan al instanciar (no hay Resource en const/static: quedarían vivos al cerrar).
const JOVEN_MESH := "res://assets/characters/npc/joven/joven_mesh_%d.res"
const SENORITA_MESH := "res://assets/characters/npc/señorita/senorita_mesh_%d.res"
const VARIANTS := 2
## (El celular se calcula en `joven_phone_grip()`: en la mano derecha del joven, entre las dos manos, con la pantalla hacia su cara.)

## Modelo (scenes/models/<id>.scn) y variante de color de este peatón.
@export var model_id := ""
@export var variant := 0
## Puntos de la ruta (espacio local del padre; la altura es la de la vereda o el piso).
@export var route: PackedVector3Array = PackedVector3Array()
## Va y vuelve por la ruta (si no, la recorre en círculo, uniendo el último punto con el primero).
@export var ping_pong := true
## m/s (la animación de caminar de Mixamo da su paso a ~1.35 m/s).
@export var speed := 1.3
## Probabilidad de detenerse al llegar a un punto y cuánto (s, mín-máx).
@export_range(0.0, 1.0) var pause_chance := 0.6
@export var pause_seconds := Vector2(3.0, 7.0)
## Animaciones de pausa (una al azar): `phone` (celular), `look` (mira alrededor), `idle`.
@export var pause_anims: Array[StringName] = [&"phone", &"idle"]
## En qué punto de la ruta empieza (0 a 1 del largo total): así los peatones no caminan al compás.
@export_range(0.0, 1.0) var phase := 0.0
## A qué distancia (m) del jugador el modelo se hace a un lado, y cuánto (m) como máximo.
@export var yield_radius := 1.3
@export var yield_distance := 0.9

var model: CharacterModel
## Está detenido mirando el celular o alrededor.
var paused := false

var _index := 1  # punto al que va
var _step := 1
var _pause_left := 0.0
var _push := Vector3.ZERO
var _player: Node3D


func _ready() -> void:
	model = get_node_or_null("Model") as CharacterModel
	apply_variant(model, model_id, variant)
	if model != null and model_id == "npc_joven":  # el joven mira un celular cuando suena su animación de escribir mensajes
		model.attach_phone("mixamorig_RightHand", joven_phone_grip(), [&"phone", &"texting_while_standing"])
	if route.size() < 2:
		set_process(false)
		return
	_place_on_route()
	_walk()


## Dónde queda el celular respecto de la mano derecha del joven mientras escribe (hueso de Mixamo: +Y hacia los dedos, +X hacia arriba,
## +Z hacia el centro del cuerpo; m): a lo largo de los dedos, hacia la otra mano y con la pantalla inclinada hacia su cara.
static func joven_phone_grip() -> Transform3D:
	var upright := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))
	return Transform3D(upright * Basis(Vector3.RIGHT, deg_to_rad(-20.0)), Vector3(0.025, 0.07, 0.075))


## Pone a `model` (un modelo de npc_joven / npc_senorita) la ropa de su variante de color (0 o fuera de rango: la original).
static func apply_variant(model: Node, id: String, variant: int) -> void:
	if model == null or variant <= 0:
		return
	var body := model.find_child("Body", true, false) as MeshInstance3D
	if body == null:
		return
	if variant > VARIANTS:
		return
	if id == "npc_joven":
		body.mesh = load(JOVEN_MESH % variant)
	elif id == "npc_senorita":
		body.mesh = load(SENORITA_MESH % variant)


## Lo que dura una vuelta por la ruta (no cuenta el regreso del ping-pong ni las pausas).
func route_length() -> float:
	var total := 0.0
	for i in route.size() - 1:
		total += route[i].distance_to(route[i + 1])
	return total


func _place_on_route() -> void:
	var left := phase * route_length()
	_index = 1
	_step = 1
	for i in route.size() - 1:
		var seg := route[i].distance_to(route[i + 1])
		if left <= seg or i == route.size() - 2:
			position = route[i].lerp(route[i + 1], clampf(left / maxf(seg, 0.001), 0.0, 1.0))
			_index = i + 1
			break
		left -= seg
	var to := route[_index] - position
	if to.length() > 0.01:
		rotation.y = atan2(-to.x, -to.z)


func _process(delta: float) -> void:
	_yield_to_player(delta)
	if paused:
		_pause_left -= delta
		if _pause_left <= 0.0:
			paused = false
			_walk()
		return
	var to := route[_index] - position
	var dist := to.length()
	var step := speed * delta
	if dist <= step:
		position = route[_index]
		_arrive()
		return
	position += to / dist * step
	var flat := Vector3(to.x, 0.0, to.z)
	if flat.length() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), clampf(8.0 * delta, 0.0, 1.0))


func _arrive() -> void:
	if ping_pong:
		if _index + _step < 0 or _index + _step >= route.size():
			_step = -_step
		_index += _step
	else:
		_index = (_index + 1) % route.size()
	if randf() < pause_chance and not pause_anims.is_empty():
		paused = true
		_pause_left = randf_range(pause_seconds.x, pause_seconds.y)
		if model != null:
			model.play(pause_anims[randi() % pause_anims.size()], 0.3)


func _walk() -> void:
	if model != null:
		model.play(&"walk", 0.3, speed / 1.35)


## Si el jugador está encima, el modelo se corre hacia el lado contrario (suave); solo es visual.
func _yield_to_player(delta: float) -> void:
	if model == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var away := global_position - _player.global_position
	away.y = 0.0
	var dist := away.length()
	var want := Vector3.ZERO
	if dist < yield_radius:
		want = (away.normalized() if dist > 0.01 else global_transform.basis.x) * yield_distance * (1.0 - dist / yield_radius)
	_push = _push.lerp(want, clampf(7.0 * delta, 0.0, 1.0))
	model.position = global_transform.basis.inverse() * _push
