class_name JaladoresChase
extends Node
## Los tres cobradores del terminal (Jalador1/2/3, personajes de Meshy/Mixamo que hablan: JALADOR_1/2/3).
##  * Normalmente: cada uno pasa el rato de pie y, de rato en rato, llama a los pasajeros (saluda con el brazo, señala, grita).
##  * En TERM_JALADORES: los tres persiguen al mismo pasajero, que se les escapa. El pasajero (un joven) camina rápido por
##    `passenger_route`; los cobradores van detrás, cada uno a su distancia (`gaps`), y cada vez que le toca su línea se paran a
##    gritar su destino (SpeakerActor pone su animación de gritar). Al terminar el diálogo desisten y vuelven a su sitio.
## Ninguno tiene colisión: no le cierran el paso a Nash, y si el jugador pasa encima solo se hacen a un lado.

const CALL_ANIMS := [&"yell", &"wave", &"point"]
const WALK_REF_SPEED := 1.35

@export var chasers: Array[NodePath] = []
@export var passenger: NodePath
## Ropa del pasajero (variante de color del joven; ver Pedestrian.apply_variant).
@export var passenger_variant := 2
@export var passenger_route: PackedVector3Array = PackedVector3Array()
@export var passenger_speed := 2.4
@export var chaser_speed := 2.2
## Cuánto va cada cobrador detrás del pasajero (m) y a un costado (m, + = a su derecha).
@export var gaps: PackedFloat32Array = PackedFloat32Array([3.4, 5.2, 7.0])
@export var side_offsets: PackedFloat32Array = PackedFloat32Array([-0.8, 0.9, -0.2])
@export var yield_radius := 1.3
@export var yield_distance := 0.9

## La persecución está en marcha (lo comprueban las pruebas).
var chasing := false
var passenger_gone := false

var _bodies: Array[Node3D] = []
var _models: Array[CharacterModel] = []
var _homes: Array[Vector3] = []
var _home_yaws: Array[float] = []
var _states: Array[String] = []  # idle, call, chase, return
var _timers: Array[float] = []
var _pushes: Array[Vector3] = []
var _passenger_node: Node3D
var _passenger_model: CharacterModel
var _route_index := 1
var _player: Node3D


func _ready() -> void:
	for path in chasers:
		var body := get_node(path) as Node3D
		_bodies.append(body)
		_models.append(body.find_children("*", "CharacterModel", true, false)[0] as CharacterModel)
		_homes.append(body.position)
		_home_yaws.append(body.rotation.y)
		_states.append("idle")
		_timers.append(randf_range(0.5, 4.0))
		_pushes.append(Vector3.ZERO)
	_passenger_node = get_node_or_null(passenger) as Node3D
	if _passenger_node != null:
		_passenger_model = _passenger_node.get_node_or_null("Model") as CharacterModel
		Pedestrian.apply_variant(_passenger_model, "npc_joven", passenger_variant)
		_passenger_node.visible = false
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.dialogue_stopped.connect(_on_dialogue_stopped)


func _on_node_started(node_id: String) -> void:
	if node_id != "TERM_JALADORES" or chasing:
		return
	chasing = true
	_route_index = 1
	if _passenger_node != null and passenger_route.size() >= 2:
		_passenger_node.position = passenger_route[0]
		_passenger_node.visible = true
		passenger_gone = false
		if _passenger_model != null:
			_passenger_model.play(&"walk", 0.2, passenger_speed / WALK_REF_SPEED)
	for i in _bodies.size():
		_states[i] = "chase"


func _on_node_finished(node_id: String) -> void:
	if node_id == "TERM_JALADORES":
		_give_up()


func _on_dialogue_stopped() -> void:
	if chasing:
		_give_up()


## Desisten: cada uno vuelve caminando a su sitio. El pasajero termina su camino.
func _give_up() -> void:
	chasing = false
	for i in _bodies.size():
		_states[i] = "return"


func _process(delta: float) -> void:
	_move_passenger(delta)
	for i in _bodies.size():
		_update_chaser(i, delta)
		_yield_to_player(i, delta)


func _move_passenger(delta: float) -> void:
	if _passenger_node == null or not _passenger_node.visible or passenger_route.size() < 2:
		return
	var to := passenger_route[_route_index] - _passenger_node.position
	var step := passenger_speed * delta
	if to.length() <= step:
		_passenger_node.position = passenger_route[_route_index]
		if _route_index + 1 >= passenger_route.size():
			_passenger_node.visible = false  # se perdió entre la gente
			passenger_gone = true
			return
		_route_index += 1
		return
	_passenger_node.position += to.normalized() * step
	_passenger_node.rotation.y = lerp_angle(_passenger_node.rotation.y, atan2(-to.x, -to.z), clampf(8.0 * delta, 0.0, 1.0))


func _update_chaser(i: int, delta: float) -> void:
	var body := _bodies[i]
	var model := _models[i]
	if model.line_anim != &"":  # le toca su línea: se para a gritar su destino, mirando al pasajero
		if chasing and _passenger_node != null and _passenger_node.visible:
			_face(body, _passenger_node.position - body.position, delta)
		return
	match _states[i]:
		"chase":
			_chase(i, delta)
		"return":
			var to := _homes[i] - body.position
			if to.length() <= 0.15:
				body.position = _homes[i]
				_states[i] = "idle"
				_timers[i] = randf_range(0.5, 2.5)
				return
			_walk_toward(body, model, to, 1.5, delta)
		"idle":
			_ambient(i, delta, false)
		"call":
			_ambient(i, delta, true)


func _chase(i: int, delta: float) -> void:
	var body := _bodies[i]
	var model := _models[i]
	if _passenger_node == null or not _passenger_node.visible:
		model.play(&"idle", 0.3)
		return
	# punto detrás del pasajero (según hacia dónde camina), a su costado
	var heading := Vector3(-sin(_passenger_node.rotation.y), 0.0, -cos(_passenger_node.rotation.y))
	var right := Vector3(heading.z * -1.0, 0.0, heading.x)  # a la derecha del rumbo
	var target := _passenger_node.position - heading * gaps[i] + right * side_offsets[i]
	var to := target - body.position
	to.y = 0.0
	if to.length() < 0.35:  # alcanzó su lugar: espera gritando (si no le toca línea, saluda con el brazo)
		_face(body, _passenger_node.position - body.position, delta)
		model.play(&"wave" if model.has_animation(&"wave") else &"idle", 0.3)
		return
	_walk_toward(body, model, to, chaser_speed, delta)


func _walk_toward(body: Node3D, model: CharacterModel, to: Vector3, speed: float, delta: float) -> void:
	var dist := to.length()
	body.position += to / dist * minf(speed * delta, dist)
	_face(body, to, delta)
	model.play(&"walk", 0.2, speed / WALK_REF_SPEED)


func _face(body: Node3D, to: Vector3, delta: float) -> void:
	if Vector2(to.x, to.z).length() > 0.01:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-to.x, -to.z), clampf(8.0 * delta, 0.0, 1.0))


## De pie: unos segundos quieto y, de rato en rato, llama a los pasajeros con una animación (grita, saluda o señala).
func _ambient(i: int, delta: float, calling: bool) -> void:
	var model := _models[i]
	var body := _bodies[i]
	body.rotation.y = lerp_angle(body.rotation.y, _home_yaws[i], clampf(4.0 * delta, 0.0, 1.0))
	_timers[i] -= delta
	if _timers[i] <= 0.0:
		_states[i] = "idle" if calling else "call"
		_timers[i] = randf_range(2.5, 6.0) if _states[i] == "idle" else randf_range(3.0, 5.0)
	if _states[i] == "call":
		var options: Array[StringName] = []
		for anim in CALL_ANIMS:
			if model.has_animation(anim):
				options.append(anim)
		if model.current() not in options and not options.is_empty():
			model.play(options[(i + int(_timers[i] * 10.0)) % options.size()], 0.3)
	else:
		model.play(&"idle", 0.4)


func _yield_to_player(i: int, delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var body := _bodies[i]
	var away := body.global_position - _player.global_position
	away.y = 0.0
	var dist := away.length()
	var want := Vector3.ZERO
	if dist < yield_radius:
		want = (away.normalized() if dist > 0.01 else Vector3.RIGHT) * yield_distance * (1.0 - dist / yield_radius)
	_pushes[i] = _pushes[i].lerp(want, clampf(7.0 * delta, 0.0, 1.0))
	_models[i].position = body.global_transform.basis.inverse() * _pushes[i]
