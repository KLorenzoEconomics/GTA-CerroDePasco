extends Node
## Cámara cinematográfica de los diálogos: en cada línea de un hablante con presencia en la escena (SpeakerActor), la cámara
## se acerca a su cara con un plano cerrado (leve, de tres cuartos, con un empuje lento hacia él mientras habla) y al terminar
## la conversación vuelve a la cámara del juego. El jugador queda quieto mientras dura el plano (GameFlow.focus_lock).
##
## No corta cuando: el hablante no está en escena (locutor, llamadas, mineros de la multitud), el nodo trae "focus": false
## (la matriz, la protesta o la decisión ya llevan su propio encuadre), hay opciones o panel de apuestas, o se salta la
## cinemática. Solo actúa en terminal, empresa y sala (los estados con personajes en escena).

const DISTANCE := 2.3
## Ángulo (rad) respecto al frente del personaje: tres cuartos, no de frente.
const SIDE_ANGLE := 0.42
const FOCUS_FOV := 40.0
const GLIDE_SECONDS := 0.5
const RELEASE_SECONDS := 0.5
## Cuánto (m) se acerca la cámara a la cara durante una línea.
const PUSH_IN := 0.3
## Más cerca que esto (m) el plano choca con una pared: se prueba otro lado.
const MIN_CLEAR := 1.4

var enabled := true
## Hay un plano sobre alguien.
var active := false
var current_speaker := ""
## Planos hechos desde que arrancó el juego (lo leen las pruebas).
var shots := 0

var _cam := Camera3D.new()
var _prev: Camera3D
var _prev_fov := 70.0
var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY
var _glide := 1.0
var _glide_seconds := GLIDE_SECONDS
var _releasing := false
var _line_time := 0.0
var _line_length := 1.0
var _idle_frames := -1


func _ready() -> void:
	_cam.name = "DialogueCam"
	_cam.fov = FOCUS_FOV
	add_child(_cam)
	DialogueManager.line_started.connect(_on_line_started)
	DialogueManager.node_finished.connect(func(_id: String) -> void: _idle_frames = 2)
	DialogueManager.dialogue_stopped.connect(func() -> void: release(true))
	DialogueManager.choices_presented.connect(func(_c: Array, _t: float) -> void: release(true))
	DialogueManager.stakes_presented.connect(func(_s: Dictionary, _n: String) -> void: release(true))
	DialogueManager.fast_forward_changed.connect(func(on: bool) -> void:
		if on:
			release(true))
	GameFlow.transition_started.connect(func(_p: String, _s: int) -> void: release(true))
	set_process(false)


func _process(delta: float) -> void:
	# Un nodo que encadena a otro no suelta la cámara entre uno y otro: se espera un par de fotogramas a ver si sigue otra línea.
	if _idle_frames > 0:
		_idle_frames -= 1
		if _idle_frames == 0:
			release()
	if _glide < 1.0:
		_glide = minf(_glide + delta / maxf(_glide_seconds, 0.01), 1.0)
	var t := smoothstep(0.0, 1.0, _glide)
	var xf := _from.interpolate_with(_to, t)
	if active:
		_line_time += delta
		var push := PUSH_IN * clampf(_line_time / maxf(_line_length, 0.5), 0.0, 1.0) * t
		xf.origin += -xf.basis.z * push
		_cam.fov = lerpf(_prev_fov, FOCUS_FOV, t)
	elif _releasing:
		_cam.fov = lerpf(FOCUS_FOV, _prev_fov, t)
	_cam.global_transform = xf
	if _releasing and _glide >= 1.0:
		_finish_release()


## ¿Puede haber plano ahora? (estado de juego con personajes en escena y cámara 3D disponible)
func allowed() -> bool:
	if not enabled or DialogueManager.fast_forward:
		return false
	var state: int = GameFlow.state
	if state != GameFlow.State.TERMINAL and state != GameFlow.State.PARAGSHA and state != GameFlow.State.NEGOTIATION:
		return false
	var node: Dictionary = DialogueManager.nodes.get(DialogueManager.current_node_id, {})
	if not bool(node.get("focus", true)) or node.has("choices"):
		return false
	return get_viewport().get_camera_3d() != null


func _on_line_started(speaker: String, _text: String, duration: float, _thought: bool) -> void:
	_idle_frames = -1
	if not allowed() or (speaker != "" and speaker == DialogueManager.current_call_caller):
		release(true)
		return
	var actor := _find_actor(speaker)
	if actor == null:
		release()  # habla alguien que no está en escena: se vuelve a la cámara del juego
		return
	_begin_shot(actor, duration)


## Plano cerrado sobre `actor` (SpeakerActor) durante `duration` s.
func _begin_shot(actor: Node, duration: float) -> void:
	var shot := compute_shot(actor)
	if not active:
		var game_cam := get_viewport().get_camera_3d()
		if game_cam == _cam or game_cam == null:
			return
		_prev = game_cam
		_prev_fov = game_cam.fov
		_from = game_cam.global_transform
		_cam.global_transform = _from
		_cam.fov = _prev_fov
		_cam.make_current()
		active = true
		GameFlow.focus_lock = true
	else:
		_from = _cam.global_transform
	_releasing = false
	_to = shot
	_glide = 0.0
	_glide_seconds = GLIDE_SECONDS
	_line_time = 0.0
	_line_length = duration
	current_speaker = str(actor.get("speaker_id"))
	shots += 1
	set_process(true)


## Vuelve a la cámara del juego (de golpe o con un deslizamiento corto).
func release(instant := false) -> void:
	_idle_frames = -1
	if not active:
		return
	active = false
	current_speaker = ""
	GameFlow.focus_lock = false
	if instant or _prev == null or not is_instance_valid(_prev):
		_finish_release()
		return
	_releasing = true
	_from = _cam.global_transform
	_to = _prev.global_transform
	_glide = 0.0
	_glide_seconds = RELEASE_SECONDS


func _finish_release() -> void:
	_releasing = false
	_glide = 1.0
	set_process(false)
	# Si otra cámara (la de la sala, la del final) tomó el control mientras tanto, no se la quitamos.
	if is_instance_valid(_prev) and _prev.is_inside_tree() and get_viewport().get_camera_3d() == _cam:
		_prev.make_current()
	_prev = null


func _find_actor(speaker: String) -> Node:
	if speaker == "":
		return null
	for actor in get_tree().get_nodes_in_group("speaker_actors"):
		var body := actor.get_parent() as Node3D
		if str(actor.get("speaker_id")) == speaker and body != null and body.is_visible_in_tree() and body.is_inside_tree():
			return actor
	return null


## Posición y orientación del plano sobre un SpeakerActor: delante de su cara, un poco de lado, mirándola. Si una pared
## estorba se prueba el otro lado y, al final, el que quede más despejado.
func compute_shot(actor: Node) -> Transform3D:
	var head: Vector3 = actor.call("focus_point")
	var front: Vector3 = actor.call("front_direction")
	var body := actor.get_parent() as Node3D
	var exclude: Array[RID] = []
	if body is CollisionObject3D:
		exclude.append((body as CollisionObject3D).get_rid())
	var space := body.get_world_3d().direct_space_state
	var best_pos := head + front * DISTANCE
	var best_clear := -1.0
	for angle: float in [SIDE_ANGLE, -SIDE_ANGLE, SIDE_ANGLE * 2.4, -SIDE_ANGLE * 2.4]:
		var dir := front.rotated(Vector3.UP, angle)
		var want := head + dir * DISTANCE + Vector3(0.0, -0.05, 0.0)
		var query := PhysicsRayQueryParameters3D.create(head, want, 1, exclude)
		var hit := space.intersect_ray(query)
		var clear := DISTANCE
		var pos := want
		if not hit.is_empty():
			clear = head.distance_to(hit.position) - 0.2
			pos = head + (want - head).normalized() * maxf(clear, 0.3)
		if clear > best_clear:
			best_clear = clear
			best_pos = pos
		if clear >= MIN_CLEAR * 1.3:
			break  # este lado alcanza: no hace falta seguir probando
	var look_at := head + Vector3(0.0, -0.05, 0.0)
	return Transform3D(Basis.looking_at((look_at - best_pos).normalized(), Vector3.UP), best_pos)
