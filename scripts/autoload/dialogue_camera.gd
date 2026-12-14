extends Node
## Cámara cinematográfica de los diálogos: en cada línea de un hablante con presencia en la escena (SpeakerActor), la cámara
## se acerca a su cara con un plano cerrado (leve, de tres cuartos, con un empuje lento hacia él mientras habla) y al terminar
## la conversación vuelve a la cámara del juego. El jugador queda quieto mientras dura el plano (GameFlow.focus_lock).
##
## Plano y contraplano: si `pairs` dice quién escucha a cada hablante ({"VALDIVIA": "LUCIA", ...}) y ese oyente está en
## escena, el plano de quien habla se hace por encima del hombro de su oyente (la cámara detrás del oyente, mirando a quien
## habla). La sala de negociación lo usa para armar Valdivia ↔ Lucía (con el ventanal y los mineros de fondo en el plano
## de Valdivia), Lourdes sobre el hombro de Nash y Nash sobre el de Lucía.
##
## No corta cuando: el hablante no está en escena (locutor, llamadas, mineros de la multitud), el nodo trae "focus": false
## (la matriz, la protesta o la decisión ya llevan su propio encuadre), hay opciones o panel de apuestas, o se salta la
## cinemática. Solo actúa en terminal, empresa y sala (los estados con personajes en escena).

const DISTANCE := 2.9
## Ángulo (rad) respecto al frente del personaje: tres cuartos, no de frente.
const SIDE_ANGLE := 0.42
const FOCUS_FOV := 36.0
## Cuánto (m) por debajo de la cara apunta la cámara: plano medio (de la cintura para arriba), nunca un primer plano de la boca.
const FRAME_DROP := 0.28
const GLIDE_SECONDS := 0.5
const RELEASE_SECONDS := 0.5
## Cuánto (m) se acerca la cámara a la cara durante una línea.
const PUSH_IN := 0.2
## Más cerca que esto (m) el plano choca con una pared: se prueba otro lado.
const MIN_CLEAR := 1.8
## Por encima del hombro: cuánto (m) se retrasa la cámara detrás del oyente, cuánto se desvía a un lado y el campo de visión.
const SHOULDER_BACK := 0.55
const SHOULDER_SIDE := 0.3
const SHOULDER_FOV := 40.0
## Planos con tipo (`shot_plan`): desde atrás del hablante y por la ventanilla.
const BEHIND_FOV := 52.0
const BEHIND_BACK := 1.0
const BEHIND_SIDE := 0.4
const BEHIND_UP := 0.08
const SIDE_FOV := 38.0
const SIDE_DISTANCE := 2.0
const INSIDE_DISTANCE := 1.3
const INSIDE_FOV := 50.0
const FIRST_GLIDE_SECONDS := 1.2
const CUT_GLIDE_SECONDS := 0.45

var enabled := true
## Permite los planos también en el taxi (solo la llegada: mientras se maneja el jugador conserva la cámara).
var allow_in_taxi := false
## Tipo de plano de cada línea del nodo, en orden ("front" cerrado de tres cuartos, "side_left" / "side_right" por la ventanilla,
## "behind" desde atrás del hablante: se le ve la espalda y lo que él mira, "shoulder" sobre el hombro de su oyente); vacío =
## el de siempre. Se repite el último si el nodo tiene más líneas.
var shot_plan: Array = []
## Quién escucha a cada hablante (claves de Dialogues.json); vacío = solo planos cerrados sobre quien habla.
var pairs := {}
## Planos compuestos a mano por la escena (la sala): {hablante: {"pos": Vector3 cámara, "aim": Vector3 desvío del punto de mira respecto
## de su cara (para dejarlo en un tercio), "fov": float}}. Mandan sobre todo lo calculado.
var authored := {}
## Corte seco entre hablantes (cine): sin deslizar la cámara de uno a otro; el mismo hablante seguido conserva su plano.
var hard_cuts := false
## Escena filmada a mano, línea por línea (el recibimiento de Lourdes): un Array por línea del nodo con sus planos en orden, y corte seco entre plano y
## plano. Cada plano: {"pos": cámara, "look": punto de mira, "fov", "drift": movimiento lento de la cámara (m/s), "at": fracción de la línea en que entra}.
## Manda sobre todo lo demás; las líneas que no estén aquí usan el plano de siempre.
var scene_shots: Array = []
## Lo que tarda la cámara en volver al juego al terminar una conversación.
var release_seconds := RELEASE_SECONDS
## Hay un plano sobre alguien.
var active := false
var current_speaker := ""
## Planos hechos desde que arrancó el juego (lo leen las pruebas).
var shots := 0

var last_was_shoulder := false
## Tipo de plano de la última línea ("" = el de siempre).
var last_kind := ""
var _line_no := 0
var _shot_fov := FOCUS_FOV
var _fov_from := 70.0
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
var _line_shots: Array = []
var _line_index := -1
var _shot_start := 0.0


func _ready() -> void:
	_cam.name = "DialogueCam"
	_cam.fov = FOCUS_FOV
	add_child(_cam)
	DialogueManager.line_started.connect(_on_line_started)
	DialogueManager.node_finished.connect(func(_id: String) -> void: _idle_frames = 2)
	DialogueManager.node_started.connect(func(_id: String) -> void: _line_no = 0)
	DialogueManager.dialogue_stopped.connect(func() -> void: release(true))
	DialogueManager.choices_presented.connect(func(_c: Array, _t: float) -> void: release(true))
	DialogueManager.stakes_presented.connect(func(_s: Dictionary, _n: String) -> void: release(true))
	DialogueManager.fast_forward_changed.connect(func(on: bool) -> void:
		if on:
			release(true))
	GameFlow.transition_started.connect(func(_p: String, _s: int) -> void:
		release(true)
		allow_in_taxi = false  # los planos del taxi solo valen para su llegada
		pairs = {}
		shot_plan = []
		scene_shots = []
		release_seconds = RELEASE_SECONDS)
	set_process(false)


func _process(delta: float) -> void:
	# Un nodo que encadena a otro no suelta la cámara entre uno y otro: se espera un par de fotogramas a ver si sigue otra línea.
	if _idle_frames > 0:
		_idle_frames -= 1
		if _idle_frames == 0:
			release()
	if active and not _line_shots.is_empty():
		_line_time += delta
		_play_line_shots()
		return
	if _glide < 1.0:
		_glide = minf(_glide + delta / maxf(_glide_seconds, 0.01), 1.0)
	var t := smoothstep(0.0, 1.0, _glide)
	var xf := _from.interpolate_with(_to, t)
	if active:
		_line_time += delta
		var push := PUSH_IN * clampf(_line_time / maxf(_line_length, 0.5), 0.0, 1.0) * t
		xf.origin += -xf.basis.z * push
		_cam.fov = lerpf(_fov_from, _shot_fov, t)
	elif _releasing:
		_cam.fov = lerpf(_shot_fov, _prev_fov, t)
	_cam.global_transform = xf
	if _releasing and _glide >= 1.0:
		_finish_release()


## ¿Puede haber plano ahora? (estado de juego con personajes en escena y cámara 3D disponible)
func allowed() -> bool:
	if not enabled or DialogueManager.fast_forward:
		return false
	var state: int = GameFlow.state
	var in_taxi := state == GameFlow.State.TAXI and allow_in_taxi
	if state != GameFlow.State.TERMINAL and state != GameFlow.State.PARAGSHA and state != GameFlow.State.NEGOTIATION and not in_taxi:
		return false
	var node: Dictionary = DialogueManager.nodes.get(DialogueManager.current_node_id, {})
	if not bool(node.get("focus", true)) or node.has("choices"):
		return false
	return get_viewport().get_camera_3d() != null


func _on_line_started(speaker: String, _text: String, duration: float, _thought: bool) -> void:
	_idle_frames = -1
	if not DialogueManager.current_line_focus:
		release()  # esta línea corre sola: la cámara vuelve al juego en vez de enfocar a quien habla
		return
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
	var kind := ""
	if not shot_plan.is_empty():
		kind = str(shot_plan[mini(_line_no, shot_plan.size() - 1)])
	_line_no += 1
	last_kind = kind
	var speaker_id := str(actor.get("speaker_id"))
	if not _line_shots.is_empty():
		current_speaker = ""  # lo filmado se acabó: el plano que sigue entra con su corte, aunque hable el mismo
	_line_shots = []
	if _line_no <= scene_shots.size():
		_start_line_shots(scene_shots[_line_no - 1], speaker_id, duration)
		return
	if authored.has(speaker_id):
		_authored_shot(actor, speaker_id, duration)
		return
	var listener := _find_actor(str(pairs.get(speaker_id, "")))
	var shot := Transform3D.IDENTITY
	_shot_fov = FOCUS_FOV
	match kind:
		"behind", "behind_left", "behind_right":
			shot = _behind_shot(actor, -1.0 if kind == "behind_left" else 1.0)
			_shot_fov = BEHIND_FOV
		"side_left", "side_right":
			shot = _side_shot(actor, -1.0 if kind == "side_left" else 1.0, SIDE_DISTANCE, 0.9)
			_shot_fov = SIDE_FOV
		"inside_left", "inside_right":  # desde el asiento de al lado, dentro del auto
			shot = _side_shot(actor, -1.0 if kind == "inside_left" else 1.0, INSIDE_DISTANCE, 0.3)
			_shot_fov = INSIDE_FOV
		"front_left", "front_right":
			shot = _front_shot(actor, 0.75 if kind == "front_left" else -0.75)
			_shot_fov = FOCUS_FOV
		"front":
			pass
		_:
			if listener != null and listener != actor:
				shot = _shoulder_shot(actor, listener)
	last_was_shoulder = kind == "" or kind == "shoulder"
	last_was_shoulder = last_was_shoulder and shot != Transform3D.IDENTITY
	if last_was_shoulder:
		_shot_fov = SHOULDER_FOV
	if shot == Transform3D.IDENTITY:
		shot = compute_shot(actor)
		_shot_fov = FOCUS_FOV
	var first := not active
	if not active:
		var game_cam := get_viewport().get_camera_3d()
		if game_cam == _cam or game_cam == null:
			return
		_prev = game_cam
		_prev_fov = game_cam.fov
		_from = game_cam.global_transform
		_cam.global_transform = _from
		_cam.fov = _prev_fov
		_fov_from = _prev_fov
		_cam.make_current()
		active = true
		GameFlow.focus_lock = true
	else:
		_from = _cam.global_transform
		_fov_from = _cam.fov
	_releasing = false
	_to = shot
	_glide = 0.0
	# del plano general al primer plano de la conversación la cámara se toma su tiempo; entre líneas corta con un deslizamiento corto
	_glide_seconds = FIRST_GLIDE_SECONDS if first and kind != "" else (CUT_GLIDE_SECONDS if kind != "" else GLIDE_SECONDS)
	_line_time = 0.0
	_line_length = duration
	current_speaker = str(actor.get("speaker_id"))
	shots += 1
	set_process(true)


## Plano compuesto a mano (`authored`). Con `hard_cuts`: al cambiar de hablante corta seco al plano nuevo (sin barrido); si sigue
## hablando el mismo, el plano continúa y el empuje lento se estira a lo que dure la línea nueva.
func _authored_shot(actor: Node, speaker_id: String, duration: float) -> void:
	var plan: Dictionary = authored[speaker_id]
	var face: Vector3 = actor.call("focus_point")
	var pos: Vector3 = plan["pos"]
	var aim: Vector3 = face + (plan.get("aim", Vector3.ZERO) as Vector3)
	var shot := Transform3D(Basis.looking_at((aim - pos).normalized(), Vector3.UP), pos)
	var fov := float(plan.get("fov", FOCUS_FOV))
	last_kind = "authored"
	last_was_shoulder = false
	if active and hard_cuts and current_speaker == speaker_id:
		_line_length = _line_time + duration  # el mismo plano sigue: el empuje continúa sin saltos
		return
	if not active:
		var game_cam := get_viewport().get_camera_3d()
		if game_cam == _cam or game_cam == null:
			return
		_prev = game_cam
		_prev_fov = game_cam.fov
		_cam.make_current()
		active = true
		GameFlow.focus_lock = true
	_releasing = false
	_from = shot
	_to = shot
	_glide = 1.0
	_shot_fov = fov
	_fov_from = fov
	_cam.fov = fov
	_cam.global_transform = shot
	_line_time = 0.0
	_line_length = duration
	current_speaker = speaker_id
	shots += 1
	set_process(true)


## Empieza los planos filmados de una línea (`scene_shots`).
func _start_line_shots(line_shots: Array, speaker_id: String, duration: float) -> void:
	if not active:
		var game_cam := get_viewport().get_camera_3d()
		if game_cam == _cam or game_cam == null:
			return
		_prev = game_cam
		_prev_fov = game_cam.fov
		_cam.make_current()
		active = true
		GameFlow.focus_lock = true
	_releasing = false
	_line_shots = line_shots
	_line_index = -1
	_line_time = 0.0
	_line_length = duration
	last_kind = "scene"
	last_was_shoulder = false
	current_speaker = speaker_id
	_play_line_shots()
	set_process(true)


## Corta al plano que toca en este momento de la línea y mueve la cámara; el movimiento no se detiene en la pausa tras la línea.
func _play_line_shots() -> void:
	var next := _line_index + 1
	if next < _line_shots.size() and _line_time >= float((_line_shots[next] as Dictionary).get("at", 0.0)) * _line_length:
		_line_index = next
		_shot_start = _line_time
		_shot_fov = float((_line_shots[next] as Dictionary).get("fov", FOCUS_FOV))
		_cam.fov = _shot_fov
		shots += 1
	var shot: Dictionary = _line_shots[_line_index]
	var pos: Vector3 = (shot["pos"] as Vector3) + (shot.get("drift", Vector3.ZERO) as Vector3) * (_line_time - _shot_start)
	_cam.global_transform = Transform3D(Basis.looking_at(((shot["look"] as Vector3) - pos).normalized(), Vector3.UP), pos)


## Vuelve a la cámara del juego (de golpe o con un deslizamiento corto).
func release(instant := false) -> void:
	_idle_frames = -1
	_line_shots = []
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
	_glide_seconds = release_seconds


func _finish_release() -> void:
	_releasing = false
	_glide = 1.0
	release_seconds = RELEASE_SECONDS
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
	for angle: float in [SIDE_ANGLE, -SIDE_ANGLE, SIDE_ANGLE * 2.4, -SIDE_ANGLE * 2.4, SIDE_ANGLE * 3.4, -SIDE_ANGLE * 3.4]:
		var dir := front.rotated(Vector3.UP, angle)
		var want := head + dir * DISTANCE + Vector3(0.0, -0.05, 0.0)
		var query := PhysicsRayQueryParameters3D.create(head, want, 1, exclude)
		var hit := space.intersect_ray(query)
		var clear := DISTANCE
		var pos := want
		if not hit.is_empty():
			clear = head.distance_to(hit.position) - 0.2
			pos = head + (want - head).normalized() * maxf(clear, 0.3)
		if _player_blocks(pos, head, body):
			clear = 0.05  # Nash (en otra capa de colisión, los rayos no lo ven) se interpone: se veía su espalda, no la cara
		if clear > best_clear:
			best_clear = clear
			best_pos = pos
		if clear >= MIN_CLEAR * 1.3:
			break  # este lado alcanza: no hace falta seguir probando
	var look_at := head + Vector3(0.0, -FRAME_DROP, 0.0)
	return Transform3D(Basis.looking_at((look_at - best_pos).normalized(), Vector3.UP), best_pos)


## ¿El cuerpo de Nash corta la línea cámara → cara? (su eje vertical, de los pies a la coronilla, a menos de 0.45 m de la línea)
func _player_blocks(from: Vector3, to: Vector3, speaker_body: Node) -> bool:
	for node: Node in get_tree().get_nodes_in_group("player"):
		var player := node as Node3D
		if player == null or player == speaker_body or not player.is_visible_in_tree():
			continue
		var feet := player.global_position
		var segment := Geometry3D.get_closest_points_between_segments(from, to, feet + Vector3(0, 0.2, 0), feet + Vector3(0, 1.85, 0))
		if (segment[0] as Vector3).distance_to(segment[1]) < 0.45:
			return true
	return false


## Plano desde atrás del hablante: se le ve la espalda y la nuca, a un lado del cuadro, y lo que tiene delante (el parabrisas, la calle).
func _behind_shot(actor: Node, side := 1.0) -> Transform3D:
	var head: Vector3 = actor.call("focus_point")
	var front: Vector3 = actor.call("front_direction")
	var right := front.cross(Vector3.UP)
	var pos := head - front * BEHIND_BACK + right * BEHIND_SIDE * side + Vector3(0.0, BEHIND_UP, 0.0)
	# apunta un poco hacia el otro lado: la cabeza queda en un tercio del cuadro y el resto muestra lo que tiene delante
	var target := head + front * 1.6 - right * 0.2 * side + Vector3(0.0, -0.4, 0.0)  # mira hacia abajo: las cabezas arriba, el techo casi fuera del cuadro
	return Transform3D(Basis.looking_at((target - pos).normalized(), Vector3.UP), pos)


## Plano de frente al personaje con un ángulo fijo (rad, + a su izquierda): de tres cuartos, sin elegir lado por rayos (en el taxi no hay paredes).
func _front_shot(actor: Node, angle: float) -> Transform3D:
	var head: Vector3 = actor.call("focus_point")
	var front: Vector3 = actor.call("front_direction")
	var pos := head + front.rotated(Vector3.UP, angle) * (DISTANCE - 0.2) + Vector3(0.0, 0.18, 0.0)  # un poco desde arriba: el capó y el espejo no tapan la cara
	var target := head + Vector3(0.0, -FRAME_DROP * 0.3, 0.0)
	return Transform3D(Basis.looking_at((target - pos).normalized(), Vector3.UP), pos)


## Plano por la ventanilla: de perfil y un poco desde delante, sobre el lado `side` (-1 izquierda, +1 derecha del personaje).
func _side_shot(actor: Node, side: float, distance: float, ahead: float) -> Transform3D:
	var head: Vector3 = actor.call("focus_point")
	var front: Vector3 = actor.call("front_direction")
	var right := front.cross(Vector3.UP)
	var pos := head + right * side * distance + front * ahead + Vector3(0.0, -0.02, 0.0)
	var target := head + Vector3(0.0, -FRAME_DROP * (0.6 if distance > 1.5 else 1.0), 0.0)
	return Transform3D(Basis.looking_at((target - pos).normalized(), Vector3.UP), pos)


## Plano por encima del hombro de `listener` mirando a `speaker`; IDENTITY si algo estorba (entonces va el plano cerrado).
func _shoulder_shot(speaker: Node, listener: Node) -> Transform3D:
	var speaker_head: Vector3 = speaker.call("focus_point")
	var listener_head: Vector3 = listener.call("focus_point")
	var away := listener_head - speaker_head  # de quien habla hacia el oyente: la cámara se va más allá del oyente
	away.y = 0.0
	if away.length() < 0.5 or away.length() > 11.0:
		return Transform3D.IDENTITY
	away = away.normalized()
	var side := away.cross(Vector3.UP)  # un poco a la derecha del oyente (visto desde la cámara)
	var cam_pos := listener_head + away * SHOULDER_BACK + side * SHOULDER_SIDE + Vector3(0.0, 0.08, 0.0)
	var exclude: Array[RID] = []
	for who: Node in [speaker, listener]:
		var body := who.get_parent()
		if body is CollisionObject3D:
			exclude.append((body as CollisionObject3D).get_rid())
	var space := (speaker.get_parent() as Node3D).get_world_3d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(speaker_head, cam_pos, 1, exclude)).is_empty():
		return Transform3D.IDENTITY
	var look_at := speaker_head + Vector3(0.0, -FRAME_DROP, 0.0)
	return Transform3D(Basis.looking_at((look_at - cam_pos).normalized(), Vector3.UP), cam_pos)
