extends "res://scripts/level.gd"
## Paragsha: exterior con mineros, lobby corporativo (Lourdes recibe a Nash y sube con él en el ascensor) y sala de negociación.
## En la sala el encuadre lo lleva la cámara de la sala (plano abierto en los diálogos, plano del ventanal en las
## decisiones) y la protesta de abajo se agita durante las decisiones. También encadena la escena de la sala y
## dirige la matriz del ventanal.
## El final verdadero (END_VERDADERO): tras la firma, Nash se va hacia el ascensor de la sala y Lucía lo alcanza por detrás
## (END_VERDADERO_ADIOS: su última conversación); Nash baja en el ascensor, cruza el lobby y sale bajo la lluvia entre los
## mineros que festejan mientras las luces del tajo se encienden en cascada; después la portada del periódico, el cartel
## final (assets/ui/end_card.png si existe) y los créditos. No hay amanecer: la escena donde Nash sale caminando se queda.

## Tras terminar el nodo (clave) arranca el siguiente (valor).
const SALA_CHAIN := {
	"SALA_01": "SALA_LUCIA",
	"SALA_LUCIA": "SALA_VISION",
	"SALA_VISION": "SALA_VISION_B",
}
## Nash en la sala: de pie en el centro del lado oeste de la mesa, frente a Lourdes (que está sentada en el lado este);
## Valdivia queda al norte (junto al ventanal) y Lucía al sur. Mira hacia +X (Lourdes).
const SALA_POSITION := Vector3(-1.75, 4.7, -31.8)
const SALA_FLOOR_Y := 4.5
const SALA_YAW := -PI / 2.0
## Dónde se queda Lucía al entrar (al sur de la mesa, frente a Valdivia) y por dónde entra.
const LUCIA_STAND := Vector3(0.0, 4.5, -27.9)
const LUCIA_DOOR := Vector3(5.0, 4.5, -26.7)
## Quién escucha a cada hablante en la sala: el plano de cada uno sale por encima del hombro de su oyente (plano y contraplano).
const SALA_PAIRS := {"VALDIVIA": "LUCIA", "LUCIA": "VALDIVIA", "NASH": "LUCIA", "LOURDES": "NASH"}
## El ventanal de la sala está en z = WINDOW_Z: el reflejo de Nash en el cristal es su imagen espejada al otro lado.
const WINDOW_Z := -38.0
## El lobby es un recinto cerrado (x, z): ahí y en la sala no cae lluvia sobre el jugador.
const LOBBY_RECT := Rect2(-11.0, -16.0, 22.0, 24.0)
## Lourdes espera junto a los ascensores a que Nash suba (en el lobby) y a dónde llega al subir.
const LOURDES_AT_ELEVATOR := Vector3(4.6, 0.0, -12.2)

## Final verdadero: dónde queda cada quien. El ascensor de la sala está en la pared oeste; Nash se detiene a medio camino
## cuando Lucía lo alcanza; el ascensor del lobby (el de la derecha) lo deja de cara al salón y la puerta da a la plaza.
const SALA_ELEV_FRONT := Vector3(-5.6, 4.5, -28.0)
const SALA_ELEV_INSIDE := Vector3(-7.9, 4.5, -28.0)
const CHAT_NASH := Vector3(-4.0, 4.5, -28.7)
const CHAT_LUCIA := Vector3(-1.8, 4.5, -28.3)
const LOBBY_ELEV := Vector3(8.0, 0.1, -17.0)  # dentro de la cabina, detrás del muro
const LOBBY_DOOR := Vector3(0.0, 0.1, 7.5)
const PLAZA_STOP := Vector3(0.0, 0.1, 18.0)
const WALK_SPEED := 1.7
## El apretón de manos de la firma, junto a la cabecera norte de la mesa (lado este).
const HANDSHAKE_VALDIVIA := Vector3(1.5, 4.5, -35.7)
const HANDSHAKE_LUCIA := Vector3(2.4, 4.5, -35.7)

@onready var _board: Node3D = $Sala/MatrixBoard
@onready var _elevator: Area3D = $Lobby/ElevatorTrigger
@onready var _lourdes_lobby: Node3D = $Lobby/Lourdes
@onready var _lucia: Node3D = $Sala/Lucia
@onready var _door_pivot: Node3D = $Sala/DoorPivot
@onready var _table_helmet: Node3D = $Sala/TableHelmet
@onready var _player: Node3D = $Player
@onready var _sala_cam: Camera3D = $Sala/SalaCam
@onready var _protest: Node3D = $Protest/ProtestCrowd
@onready var _ending_cam: Camera3D = $EndingCam
@onready var _tajo: Node3D = $TajoLights
@onready var _env: Environment = ($WorldEnvironment as WorldEnvironment).environment
@onready var _reflection: Node3D = $Sala/NashReflection
@onready var _player_rain: GPUParticles3D = $Player/Rain

var in_sala := false
## Lourdes ya recibió a Nash en el lobby (sin eso el ascensor no sube).
var lourdes_met := false
## Fase del final verdadero: "", "walk", "chat", "elevator", "lobby", "plaza".
var ending_phase := ""
## Nash ya salió del edificio (la lluvia vuelve a caer sobre él).
var ending_outside := false
## El final verdadero llegó a la portada (lo comprueban las pruebas).
var ending_reached_cover := false

var _door_closed := {}
var _handshake_done := true
## Segundos que lleva Nash en la plaza (mueve la cámara que sube hacia el tajo).
var _plaza_time := 0.0

var _glass_on := false
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _walk_light: OmniLight3D


func _ready() -> void:
	super._ready()
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.stakes_presented.connect(_on_stakes_presented)
	DialogueManager.choice_made.connect(_on_choice_made)
	DialogueManager.line_started.connect(_on_line_started)
	GameFlow.state_changed.connect(_on_state_changed)
	_elevator.interacted.connect(_on_elevator_interacted)
	_lucia.visible = false  # entra por la puerta cuando empieza SALA_LUCIA
	var valdivia_model := get_node_or_null("Sala/Valdivia/Model") as CharacterModel
	if valdivia_model != null:
		valdivia_model.attach_phone()  # el ingeniero atiende el celular (SALA_01_01)
	_ghostify(_reflection)
	_reflection.visible = false


func _process(_delta: float) -> void:
	if in_sala:  # los pagos flotantes de la Visión estorbarían a la matriz del cristal: se atenúan mientras dura el plano
		for target: Node in get_tree().get_nodes_in_group("payoffs"):
			var label := target.get_node_or_null("PayoffLabel") as Label3D
			if label != null:
				label.modulate.a = 0.0 if _glass_on else 1.0
				label.outline_modulate.a = label.modulate.a
	# La lluvia que sigue al jugador no puede caer dentro del lobby ni de la sala (atraviesa los techos).
	if _player_rain != null:
		_player_rain.emitting = not _is_indoors()


func _is_indoors() -> bool:
	if in_sala:
		return not ending_outside
	var p := _player.global_position
	return LOBBY_RECT.has_point(Vector2(p.x, p.z)) and p.y < 3.0


## Reflejo de Nash en el vidrio: una copia suya, casi transparente y azulada, al otro lado del cristal.
func _ghostify(node: Node) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD  # los reflejos suman luz: una silueta tenue sobre la noche
	mat.albedo_color = Color(0.5, 0.68, 0.95, 0.32)
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Muestra el reflejo en la posición espejada de Nash (según el plano del ventanal).
func _show_reflection(shown: bool) -> void:
	_reflection.visible = shown
	if shown:
		var p := _player.global_position
		_reflection.global_position = Vector3(p.x, SALA_FLOOR_Y, 2.0 * WINDOW_Z - p.z)
		_reflection.rotation.y = _player.get_node("Visual").rotation.y


func _exit_tree() -> void:
	DialogueCamera.pairs = {}  # el plano y contraplano es solo de la sala


## Interactuar con el ascensor: solo sube una vez que Lourdes recibió a Nash.
func _on_elevator_interacted(who: Node3D) -> void:
	if lourdes_met:
		_on_elevator_used(who)


func _on_elevator_used(_who: Node3D) -> void:
	# El ascensor sube con Lourdes: fundido rápido y los dos aparecen en la sala de directorio (ella ya está en su silla).
	GameFlow.cinematic_lock = true
	_lourdes_lobby.global_position = _lourdes_lobby.global_position.lerp(LOURDES_AT_ELEVATOR, 1.0)
	await _fade_to(1.0, 0.6)
	_lourdes_lobby.visible = false  # subió con Nash: arriba la espera sentada junto a la mesa
	_player.global_position = SALA_POSITION
	_player.get_node("Visual").rotation.y = SALA_YAW
	in_sala = true
	DialogueCamera.pairs = SALA_PAIRS
	_sala_cam.make_current()
	await get_tree().create_timer(1.0).timeout
	await _fade_to(0.0, 0.6)
	DialogueManager.play_node("SALA_01")


## Fundido a negro (alpha 1) o de vuelta (alpha 0) sobre todo el juego.
func _fade_to(alpha: float, seconds: float) -> void:
	if _fade_layer == null:
		_fade_rect = ColorRect.new()
		_fade_rect.color = Color(0, 0, 0, 0)
		_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_layer = CanvasLayer.new()
		_fade_layer.layer = 50
		_fade_layer.add_child(_fade_rect)
		add_child(_fade_layer)
	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", alpha, seconds)
	await tween.finished


func _on_node_started(node_id: String) -> void:
	if in_sala and node_id != "SALA_01":
		_lucia_present()  # si se salta la entrada (pruebas, avance rápido) igual está en su lugar
	match node_id:
		"SALA_VISION":
			_glass_shot(true)  # plano cercano del vidrio mientras Nash escribe y poda la matriz
			await _board.play_write_sequence()
			await _board.play_backward_induction()
		"SALA_D1", "SALA_D2":
			_glass_shot(true)  # la cámara se toma su tiempo en el vidrio antes de mostrar las opciones
		"SALA_PROPUESTA":
			_board.show_pareto_deal()
		"END_VERDADERO":
			_protest.set_intensity(1.0)  # los mineros estallan de alegría
			_show_reflection(false)
			_handshake()


func _on_node_finished(node_id: String) -> void:
	if node_id == "END_VERDADERO":
		_ending_walk_to_elevator()
	elif node_id == "END_VERDADERO_ADIOS":
		_ending_exit()
	elif node_id == "END_VERDADERO_PORTADA":
		ending_reached_cover = true
	if node_id == "PAR_LOURDES" or node_id == "PAR_LOURDES_TARDE":
		lourdes_met = true
		_lourdes_walk_to_elevator()
	if SALA_CHAIN.has(node_id):
		if SALA_CHAIN[node_id] == "SALA_LUCIA":
			await _lucia_enters()
		DialogueManager.play_node(SALA_CHAIN[node_id])


## Lourdes camina hasta los ascensores y espera a Nash (el lobby no se queda vacío ni ella parada lejos).
func _lourdes_walk_to_elevator() -> void:
	var model := _lourdes_lobby.get_node_or_null("Model") as CharacterModel
	var from := _lourdes_lobby.global_position
	var distance := from.distance_to(LOURDES_AT_ELEVATOR)
	if distance < 0.05:
		return  # ya está junto al ascensor (p. ej. si el jugador subió antes de que ella terminara de hablar)
	if model != null:
		model.set_pose(&"walk")
	_lourdes_lobby.look_at(Vector3(LOURDES_AT_ELEVATOR.x, from.y, LOURDES_AT_ELEVATOR.z), Vector3.UP)
	var seconds := maxf(distance / 1.4, 0.1)
	var elapsed := 0.0
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		_lourdes_lobby.global_position = from.lerp(LOURDES_AT_ELEVATOR, clampf(elapsed / seconds, 0.0, 1.0))
	if model != null:
		model.set_pose(&"")
	_lourdes_lobby.rotation.y = PI  # espera de cara a la puerta (mira a +Z)


## Lucía abre la puerta de golpe, deja el casco mojado sobre la mesa y se para frente a Valdivia, al otro extremo.
func _lucia_enters() -> void:
	_lucia.global_position = LUCIA_DOOR
	_lucia.visible = true
	var model := _lucia.get_node_or_null("Model") as CharacterModel
	if model != null:
		model.set_pose(&"walk")
	var elapsed := 0.0
	while elapsed < 2.4 and is_inside_tree():
		await get_tree().process_frame
		var delta := get_process_delta_time() * (40.0 if DialogueManager.fast_forward else 1.0)
		elapsed += delta
		var t := clampf(elapsed / 2.4, 0.0, 1.0)
		_door_pivot.rotation_degrees.y = 100.0 * smoothstep(0.0, 0.25, t) * (1.0 - 0.0)  # se abre de golpe y queda abierta
		_lucia.global_position = LUCIA_DOOR.lerp(LUCIA_STAND, smoothstep(0.1, 1.0, t))
	if model != null:
		model.set_pose(&"")
	_table_helmet.visible = true


## Lucía ya en su lugar (si no entró todavía, aparece ahí).
func _lucia_present() -> void:
	if _lucia.visible:
		return
	_lucia.global_position = LUCIA_STAND
	_lucia.visible = true
	_table_helmet.visible = true


## Decisión: la cámara se acerca al ventanal y la protesta de abajo se agita (balanceo, puños arriba).
func _on_stakes_presented(_stakes: Dictionary, _node_id: String) -> void:
	if not in_sala:
		return
	_show_reflection(false)
	_glass_on = false
	_sala_cam.set_window_shot(true)
	_protest.set_intensity(1.0)
	_board.visible = false  # la matriz del cristal taparía a los mineros


## Plano cercano del vidrio (matriz brillando, reflejo de Nash, lluvia corriendo, mineros desenfocados) o de vuelta al abierto.
func _glass_shot(active: bool) -> void:
	if not in_sala:
		return
	_show_reflection(active)
	_sala_cam.set_glass_shot(active)
	_glass_on = active


func _on_choice_made(_choice: Dictionary, _node_id: String) -> void:
	if not in_sala:
		return
	_show_reflection(false)
	_glass_on = false
	_sala_cam.set_window_shot(false)
	_protest.set_intensity(_protest.calm_intensity)
	_board.visible = true


func _on_state_changed(_new_state: int, _old_state: int) -> void:
	if in_sala:
		GameFlow.cinematic_lock = true  # en la sala el jugador no se mueve: cambiar de estado no lo suelta


## Luz cálida que sigue a Nash por la espalda (sin ella el abrigo oscuro se pierde en la noche).
func _ensure_walk_light() -> void:
	if _walk_light != null:
		return
	_walk_light = OmniLight3D.new()
	_walk_light.name = "WalkLight"
	_walk_light.position = Vector3(0.0, 2.6, 2.4)
	_walk_light.light_color = Color(1.0, 0.82, 0.55)
	_walk_light.light_energy = 2.6
	_walk_light.omni_range = 9.0
	_walk_light.shadow_enabled = false
	_player.add_child(_walk_light)


# ======================================================================
# Final verdadero
# ======================================================================

## Firma: Lucía rodea la mesa por el lado este y Valdivia sale a su encuentro junto a la cabecera norte; se dan la mano
## (de verdad: se miran de frente a ~1 m, no es un saludo al aire).
func _handshake() -> void:
	_handshake_done = false
	var valdivia := get_node_or_null("Sala/Valdivia") as Node3D
	if valdivia == null:
		_handshake_done = true
		return
	var v_model := valdivia.get_node_or_null("Model") as CharacterModel
	var l_model := _lucia.get_node_or_null("Model") as CharacterModel
	var route: Array[Vector3] = [_lucia.global_position, Vector3(3.4, SALA_FLOOR_Y, -28.2), Vector3(3.4, SALA_FLOOR_Y, -35.0), HANDSHAKE_LUCIA]
	var length := _path_length(route)
	var v_from := valdivia.global_position
	var seconds := length / 2.3
	var elapsed := 0.0
	if l_model != null:
		l_model.set_pose(&"walk")
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += _ending_dt()
		_move_along(_lucia, route, length * clampf(elapsed / seconds, 0.0, 1.0))
		if elapsed > seconds - 1.3:  # Valdivia sale a su encuentro al final
			if v_model != null:
				v_model.set_pose(&"walk")
			var t := clampf((elapsed - (seconds - 1.3)) / 1.3, 0.0, 1.0)
			_face_and_move(valdivia, v_from, HANDSHAKE_VALDIVIA, t, valdivia)
	if l_model != null:
		l_model.set_pose(&"")
	valdivia.global_position = HANDSHAKE_VALDIVIA
	valdivia.rotation.y = -PI / 2.0  # mira a +X, hacia Lucía
	_lucia.global_position = HANDSHAKE_LUCIA
	_lucia.rotation.y = PI / 2.0
	if v_model != null:
		v_model.set_pose(&"handshake")
	await _wait(2.2)
	if v_model != null:
		v_model.set_pose(&"")
	_handshake_done = true


func _path_length(points: Array[Vector3]) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	return total


## Coloca `body` a `dist` metros del inicio de la ruta, mirando hacia donde va.
func _move_along(body: Node3D, points: Array[Vector3], dist: float) -> void:
	var left := dist
	for i in range(1, points.size()):
		var leg := points[i].distance_to(points[i - 1])
		if left <= leg or i == points.size() - 1:
			var dir := points[i] - points[i - 1]
			dir.y = 0.0
			body.global_position = points[i - 1].lerp(points[i], clampf(left / maxf(leg, 0.001), 0.0, 1.0))
			if dir.length() > 0.01:
				body.rotation.y = atan2(-dir.x, -dir.z)
			return
		left -= leg


## Tras la firma: Nash se va hacia el ascensor; a medio camino Lucía lo alcanza por detrás y se detiene.
func _ending_walk_to_elevator() -> void:
	ending_phase = "walk"
	while not _handshake_done and is_inside_tree():  # el apretón de manos termina primero
		await get_tree().process_frame
	_prepare_ending_cam(52.0)
	var nash_from := _player.global_position
	_player.scripted_motion = true
	var seconds := nash_from.distance_to(CHAT_NASH) / WALK_SPEED
	var lucia_route: Array[Vector3] = [_lucia.global_position, Vector3(-2.0, SALA_FLOOR_Y, -35.9), CHAT_LUCIA]
	var lucia_length := _path_length(lucia_route)
	var lucia_seconds := lucia_length / (WALK_SPEED * 1.35)
	var lucia_model := _lucia.get_node_or_null("Model") as CharacterModel
	_player.model.locomote(true, false)
	var elapsed := 0.0
	var lucia_started := false
	while elapsed < seconds + 0.2 and is_inside_tree():
		await get_tree().process_frame
		elapsed += _ending_dt()
		_face_and_move(_player, nash_from, CHAT_NASH, clampf(elapsed / seconds, 0.0, 1.0), _player.get_node("Visual"))
		if elapsed > 1.2:  # Lucía sale detrás de él
			if not lucia_started:
				lucia_started = true
				if lucia_model != null:
					lucia_model.set_pose(&"walk")
			_move_along(_lucia, lucia_route, lucia_length * clampf((elapsed - 1.2) / lucia_seconds, 0.0, 1.0))
		_ending_cam.global_position = Vector3(4.4, 6.3, -31.0)
		_ending_cam.look_at(_player.global_position + Vector3(-0.8, 1.5, -0.2), Vector3.UP)
	_player.model.locomote(false, false)
	if lucia_model != null:
		lucia_model.set_pose(&"")
	_lucia.global_position = CHAT_LUCIA
	_player.global_position = CHAT_NASH
	# se miran: Nash gira hacia Lucía y ella hacia él
	_player.get_node("Visual").rotation.y = -PI / 2.0
	_lucia.rotation.y = PI / 2.0
	ending_phase = "chat"
	_chat_shot("LUCIA")
	DialogueManager.play_node("END_VERDADERO_ADIOS")


func _ending_dt() -> float:
	return get_process_delta_time() * (40.0 if DialogueManager.fast_forward else 1.0)


## Pone `body` entre `from` y `to` (t en 0-1) mirando hacia donde va (`turner` es el nodo que gira).
func _face_and_move(body: Node3D, from: Vector3, to: Vector3, t: float, turner: Node3D) -> void:
	body.global_position = from.lerp(to, t)
	var dir := to - from
	dir.y = 0.0
	if dir.length() > 0.01:
		turner.rotation.y = atan2(-dir.x, -dir.z)


func _prepare_ending_cam(fov := 40.0) -> void:
	_ending_cam.fov = fov
	_ending_cam.make_current()


## Plano y contraplano de la última conversación: sobre el hombro de quien escucha, a la altura de los ojos.
func _on_line_started(speaker: String, _text: String, _duration: float, _thought: bool) -> void:
	if ending_phase == "chat":
		_chat_shot(speaker)


func _chat_shot(speaker: String) -> void:
	var a := CHAT_NASH
	var b := CHAT_LUCIA
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP)
	var eye := Vector3(0.0, 1.62, 0.0)
	_prepare_ending_cam(38.0)
	if speaker == "NASH":  # Nash habla: la cámara detrás de Lucía, mirándolo
		_ending_cam.global_position = b + d * 0.9 + eye - side * 0.55
		_ending_cam.look_at(a + Vector3(0.0, 1.6, 0.0), Vector3.UP)
	else:  # Lucía habla: la cámara detrás de Nash, mirándola
		_ending_cam.global_position = a - d * 0.9 + eye + side * 0.55
		_ending_cam.look_at(b + Vector3(0.0, 1.58, 0.0), Vector3.UP)


## Nash baja en el ascensor, cruza el lobby y sale bajo la lluvia; las luces del tajo se encienden; después la portada.
func _ending_exit() -> void:
	ending_phase = "elevator"
	_elevator.set_deferred("monitoring", false)  # el aviso "Subir" no debe asomar en la cinemática
	GameFlow.hide_prompt()
	_ending_cam.fov = 46.0
	_ending_cam.global_position = Vector3(-1.6, 6.1, -31.4)
	_ending_cam.look_at(Vector3(-6.9, 5.7, -28.0), Vector3.UP)
	var turner := _player.get_node("Visual") as Node3D
	await _walk_to(_player, SALA_ELEV_FRONT, WALK_SPEED, turner)
	await _slide_doors("Sala/SalaElevDoorL", "Sala/SalaElevDoorR", 1.0, 0.9, true)
	await _walk_to(_player, SALA_ELEV_INSIDE, WALK_SPEED, turner)
	await _slide_doors("Sala/SalaElevDoorL", "Sala/SalaElevDoorR", 1.0, 0.9, false)
	await _fade_to(1.0, 0.6)
	await _wait(0.8)
	# --- el lobby: Nash sale del ascensor de la derecha, de cara al salón ---
	ending_phase = "lobby"
	_lucia.visible = false
	_player.global_position = LOBBY_ELEV
	_player.velocity = Vector3.ZERO
	turner.rotation.y = PI  # mira a +Z
	_place_lobby_camera(_player.global_position)
	await _fade_to(0.0, 0.7)
	await _slide_doors("Lobby/ElevatorDoorRB", "Lobby/ElevatorDoorLB", 1.0, 0.9, true)
	_player.model.locomote(true, false)
	var from := _player.global_position
	for target: Vector3 in [LOBBY_DOOR, PLAZA_STOP]:
		var seconds := from.distance_to(target) / WALK_SPEED
		var elapsed := 0.0
		while elapsed < seconds and is_inside_tree():
			await get_tree().process_frame
			elapsed += _ending_dt()
			_face_and_move(_player, from, target, clampf(elapsed / seconds, 0.0, 1.0), turner)
			if not ending_outside and _player.global_position.z > 8.2:
				_ending_outside_begins()
			if ending_outside:
				_plaza_time += _ending_dt()
			_update_exit_camera()
		from = target
	_player.model.locomote(false, false)
	await _wait_exit_cam(2.5)
	_tajo.ignite(3.6)
	await _wait_exit_cam(6.5)
	DialogueManager.play_node("END_VERDADERO_PORTADA")


## Cuando Nash cruza la puerta: llueve sobre él, los mineros festejan (puños y brazos en alto) y la niebla se aclara para que
## se vean las luces del tajo al fondo.
func _ending_outside_begins() -> void:
	ending_outside = true
	ending_phase = "plaza"
	var crowd := get_node_or_null("Exterior/MinersCrowd") as MultiMeshInstance3D
	if crowd != null:
		var cheer := load("res://assets/characters/npc/mineros/minero_cheer_mesh.res") as Mesh
		if cheer != null:
			crowd.multimesh.mesh = cheer
	_ensure_walk_light()
	var tween := create_tween()
	tween.tween_property(_env, "fog_density", 0.004, 2.0)


## Cámara del lobby: delante de Nash (hacia donde camina), mirándolo de frente con el salón de fondo.
func _place_lobby_camera(nash: Vector3) -> void:
	var ahead := (LOBBY_DOOR - LOBBY_ELEV).normalized()
	var side := ahead.cross(Vector3.UP)
	var pos := nash + ahead * 5.2 + side * 1.1 + Vector3(0.0, 1.55, 0.0)
	pos.z = minf(pos.z, 11.0)
	_ending_cam.fov = 48.0
	_ending_cam.global_position = pos
	_ending_cam.look_at(nash + Vector3(0.0, 1.35, 0.0), Vector3.UP)
	_ending_cam.make_current()


func _update_exit_camera() -> void:
	var nash := _player.global_position
	if not ending_outside:
		_place_lobby_camera(nash)
		return
	# En la plaza: cámara baja al sur, mirando al norte; con el tiempo sube la vista para mostrar las luces del tajo sobre el edificio.
	var rise := smoothstep(1.5, 8.0, _plaza_time)
	_ending_cam.fov = 54.0
	_ending_cam.global_position = Vector3(-0.5, 1.5, 26.0)
	_ending_cam.look_at(Vector3(0.0, lerpf(2.2, 18.6, rise), lerpf(8.0, -30.0, rise)), Vector3.UP)


## Espera `seconds` sin soltar la cámara de la plaza (sigue subiendo la vista).
func _wait_exit_cam(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		var dt := _ending_dt()
		elapsed += dt
		_plaza_time += dt
		_update_exit_camera()


## Camina `body` hasta `target` (a `speed` m/s) con la animación de caminar.
func _walk_to(body: Node3D, target: Vector3, speed: float, turner: Node3D) -> void:
	var from := body.global_position
	var seconds := maxf(from.distance_to(target) / speed, 0.05)
	_player.model.locomote(true, false)
	var elapsed := 0.0
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += _ending_dt()
		_face_and_move(body, from, target, clampf(elapsed / seconds, 0.0, 1.0), turner)
	_player.model.locomote(false, false)


## Puertas de un ascensor (rutas desde este nodo): la primera se desliza hacia un lado y la segunda hacia el otro
## (en Z las de la sala, en X las del lobby). `opening` las abre; si no, las cierra.
func _slide_doors(path_a: String, path_b: String, distance: float, seconds: float, opening: bool) -> void:
	var door_a := get_node_or_null(path_a) as Node3D
	var door_b := get_node_or_null(path_b) as Node3D
	if door_a == null or door_b == null:
		return
	if not _door_closed.has(path_a):
		_door_closed[path_a] = door_a.position
		_door_closed[path_b] = door_b.position
	var axis := Vector3(1, 0, 0) if path_a.begins_with("Lobby") else Vector3(0, 0, 1)
	var elapsed := 0.0
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += _ending_dt()
		var t := smoothstep(0.0, 1.0, clampf(elapsed / seconds, 0.0, 1.0))
		var open_amount := t if opening else 1.0 - t
		door_a.position = _door_closed[path_a] + axis * distance * open_amount
		door_b.position = _door_closed[path_b] - axis * distance * open_amount
	var final_amount := 1.0 if opening else 0.0
	door_a.position = _door_closed[path_a] + axis * distance * final_amount
	door_b.position = _door_closed[path_b] - axis * distance * final_amount


func _wait(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += _ending_dt()
