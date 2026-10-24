extends "res://scripts/level.gd"
## Paragsha: exterior con mineros, lobby corporativo (Lourdes recibe a Nash y sube con él en el ascensor) y sala de negociación.
## En la sala el encuadre lo lleva la cámara de la sala (plano abierto en los diálogos, plano del ventanal en las
## decisiones) y la protesta de abajo se agita durante las decisiones. También encadena la escena de la sala y
## dirige la matriz del ventanal.
## El final verdadero (END_VERDADERO): tras la firma, Nash camina hacia la esquina de la puerta de la sala y Lucía lo alcanza allí, del
## lado de adentro (END_VERDADERO_ADIOS: su última conversación); después el jugador abre la puerta, baja la escalera, cruza el lobby y
## sale bajo la lluvia entre los mineros que festejan mientras las luces del tajo se encienden en cascada; después la portada del
## periódico, el cartel final (assets/ui/end_card.png si existe) y los créditos. No hay amanecer: la escena donde Nash sale caminando se queda.
## Todo el tramo caminado va a la velocidad normal de Nash (3.4 m/s) y las pausas son cortas: sin la despedida de Lucía (voz) dura ~30 s.

## Tras terminar el nodo (clave) arranca el siguiente (valor).
const SALA_CHAIN := {
	"SALA_01": "SALA_LUCIA",
	"SALA_01_TARDE": "SALA_LUCIA",
	"SALA_LUCIA": "SALA_VISION",
	"SALA_LUCIA_TARDE": "SALA_VISION",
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
## Planos de cine de la sala, compuestos a mano (DialogueCamera.authored): plano medio a la altura de los ojos, lente cerrado y cada uno
## en un tercio, mirando hacia el otro lado del cuadro. Valdivia (de pie junto al ventanal, norte) un poco contrapicado con la
## protesta detrás; Lucía (de pie al sur) en contraplano; Nash (lado oeste) desde el otro lado de la mesa; Lourdes (sentada al este) a la
## altura de sus ojos. "aim" corre el punto de mira para dejar a cada uno en su tercio.
const SALA_SHOTS := {
	"VALDIVIA": {"pos": Vector3(-1.15, 5.98, -32.7), "aim": Vector3(-0.42, -0.12, 0.0), "fov": 30.0},
	"LUCIA": {"pos": Vector3(-0.85, 5.9, -30.75), "aim": Vector3(0.3, -0.1, 0.0), "fov": 30.0},
	"NASH": {"pos": Vector3(0.95, 6.02, -33.1), "aim": Vector3(0.0, -0.12, 0.34), "fov": 31.0},
	"LOURDES": {"pos": Vector3(-0.55, 5.72, -33.35), "aim": Vector3(0.0, -0.1, -0.3), "fov": 30.0},
}
## El ventanal de la sala está en z = WINDOW_Z: el reflejo de Nash en el cristal es su imagen espejada al otro lado.
const WINDOW_Z := -38.0
## El lobby es un recinto cerrado (x, z): ahí y en la sala no cae lluvia sobre el jugador.
const LOBBY_RECT := Rect2(-11.0, -16.0, 22.0, 24.0)
## La escalera del lobby a la sala (el edificio tiene dos pisos; los mismos números que dev/build_paragsha.gd). Sube hacia el norte de
## y = 0.1 (el mármol del lobby, a 0.0 se hundía al caminar) en STAIRS_FOOT_Z a SALA_FLOOR_Y en STAIRS_TOP_Z, y desemboca en la puerta de la sala.
const STAIRS_X := 5.0
const STAIRS_FOOT_Z := -15.2
const STAIRS_TOP_Z := -25.0
const FLOOR_Y := 0.1
const STAIRS_FOOT := Vector3(STAIRS_X, FLOOR_Y, STAIRS_FOOT_Z)
const STAIRS_TOP := Vector3(STAIRS_X, SALA_FLOOR_Y, STAIRS_TOP_Z)
## Dónde espera Lourdes a Nash, al pie de la escalera.
const LOURDES_AT_STAIRS := Vector3(3.2, FLOOR_Y, -12.6)
const STAIRS_RECT := Rect2(3.4, -26.4, 3.2, 11.0)  # la caja de la escalera (x, z): es interior, ahí no llueve
## La puerta de la sala vista desde el descanso (en el final Nash sale por aquí).
const DOOR_OUTSIDE := Vector3(STAIRS_X, SALA_FLOOR_Y, -25.4)

## Final verdadero: dónde queda cada quien. Nash se detiene a medio camino cuando Lucía lo alcanza; de ahí sale por la puerta de la
## sala, baja la escalera, cruza el lobby y la puerta da a la plaza.
## La despedida es en la esquina de la puerta, del lado de adentro (Nash no la cruza: la puerta se abre recién cuando el jugador
## recupera el control): Nash camina hasta allí por el sur de la mesa y Lucía lo alcanza por el lado este.
const CHAT_NASH := Vector3(3.15, 4.5, -27.2)  # al costado de la puerta, fuera del giro de la hoja (bisagra en x = 4.4)
const CHAT_LUCIA := Vector3(1.7, 4.5, -27.55)
const DOOR_WAYPOINT := Vector3(-1.0, 4.5, -27.6)  # por el sur de la mesa, rumbo a la esquina de la puerta
const LOBBY_DOOR := Vector3(0.0, 0.1, 7.5)
const PLAZA_STOP := Vector3(10.0, 0.1, 34.0)  # Nash se aleja hacia el sur zigzagueando entre las filas de mineros
## Los huecos del laberinto de mineros por los que sale (el último punto es PLAZA_STOP).
const MAZE_EXIT := [Vector3(8.0, 0.1, 17.0), Vector3(-10.0, 0.1, 23.0), Vector3(10.0, 0.1, 29.0)]
## Al cruzar esta z del lobby (cerca de la puerta de vidrio) el jugador suelta el control y sale solo a la plaza.
const LOBBY_EXIT_Z := 5.5
## Cuánto camina el jugador libremente afuera (entre los mineros que festejan) antes de que se enciendan las luces del tajo y salga la portada.
const FREE_WALK_SECONDS := 12.0
## Si Nash intenta salir del patio vuelve a la entrada (z) tras el fundido; cada cuánto puede repetirse.
const RETURN_Z := 36.0
const RETURN_COOLDOWN := 4.0
## Velocidad de las caminatas del final (m/s): la de Nash cuando el jugador lo maneja (con 1.7 la escena se arrastraba) y, en el lobby,
## un paso más vivo. Lucía lo alcanza más rápido.
const WALK_SPEED := 3.4
const LOBBY_WALK_SPEED := 4.2
## Cuánto dura cada tramo de pausa del final (s): todo el final corre a la mitad de lo que tardaba.
const DOOR_SECONDS := 0.5
const EXIT_FADE := 0.35
## Cuando Nash escribe la matriz en el vidrio Valdivia se hace a un lado (si no, su cuerpo tapa la protesta de abajo en el plano del vidrio).
const VALDIVIA_ASIDE := Vector3(-1.7, 4.5, -35.9)
## El apretón de manos de la firma, junto a la cabecera norte de la mesa (lado este).
const HANDSHAKE_VALDIVIA := Vector3(1.5, 4.5, -35.7)
const HANDSHAKE_LUCIA := Vector3(2.4, 4.5, -35.7)

@onready var _board: Node3D = $Sala/MatrixBoard
@onready var _stairs_trigger: Area3D = $Lobby/StairsTrigger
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
## Fase del final verdadero: "", "walk", "chat", "stairs", "lobby", "plaza".
var ending_phase := ""
## Nash ya salió del edificio (la lluvia vuelve a caer sobre él).
var ending_outside := false
## El final verdadero llegó a la portada (lo comprueban las pruebas).
var ending_reached_cover := false
var _ascending := false


## Cuántas veces lo regresaron por salirse del patio (lo comprueban las pruebas).
var returns := 0
var _returning := false
var _return_cooldown := 0.0

var _door_closed := {}
var _handshake_done := true
## Valdivia ya se apartó del ventanal (o va en camino).
var _valdivia_aside := false
## Segundos que lleva Nash en la plaza (mueve la cámara que sube hacia el tajo).
var _plaza_time := 0.0

var _glass_on := false
var _crowd_excited := false
var _was_indoors := false
var _walking_free := false
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _walk_light: OmniLight3D


func _ready() -> void:
	super._ready()
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.stakes_presented.connect(_on_stakes_presented)
	DialogueManager.choice_made.connect(_on_choice_made)
	DialogueManager.choices_presented.connect(_on_choices_heartbeat)
	DialogueManager.line_started.connect(_on_line_started)
	_stairs_trigger.interacted.connect(_on_stairs_interacted)
	GameFlow.state_changed.connect(_on_state_changed)
	_lucia.visible = false  # entra por la puerta cuando empieza SALA_LUCIA
	var valdivia_model := get_node_or_null("Sala/Valdivia/Model") as CharacterModel
	if valdivia_model != null:
		valdivia_model.attach_phone()  # el ingeniero atiende el celular (SALA_01_01)
		valdivia_model.walk_drop = 0.063  # su caminata es la de Nash (mismo esqueleto): sin esto flota 6 cm
	var lourdes_model := _lourdes_lobby.get_node_or_null("Model") as CharacterModel
	if lourdes_model != null:
		lourdes_model.walk_drop = -0.015  # al caminar sus caderas bajan y los tacones se hundían 1.3 cm en el mármol: se sube ese poco
	var key := OmniLight3D.new()  # luz de relleno cálida sobre Lucía cuando habla (si no, su chaqueta oscura se pierde en la sala)
	key.name = "LuciaKey"
	key.position = Vector3(0.0, 2.3, -1.6)
	key.light_color = Color(1.0, 0.9, 0.78)
	key.light_energy = 0.0
	key.omni_range = 4.5
	key.shadow_enabled = false
	_lucia.add_child(key)
	_ghostify(_reflection)
	_reflection.visible = false


## Si Nash intenta salir del patio (el cerco del oeste, del este o el portón del sur), un fundido corto lo deja de vuelta en la
## entrada, mirando a las oficinas, y dice que tiene que ir a la reunión (PAR_REGRESA_1 / 2, se alternan). `return_zone.gd` lo llama.
func send_back(_kind := "yard") -> void:
	if _returning or _return_cooldown > 0.0 or in_sala or ending_phase != "" or GameFlow.is_cinematic() or GameFlow.choice_lock:
		return
	_returning = true
	GameFlow.cinematic_lock = true
	Sfx.play("whoosh_soft", -8.0)
	await GameFlow.screen_to_black(0.3)
	if not is_inside_tree():
		_returning = false
		return
	DialogueManager.stop_dialogue()
	var here := _player.global_position
	_player.global_position = Vector3(clampf(here.x * 0.4, -14.0, 14.0), 0.1, RETURN_Z)
	_player.velocity = Vector3.ZERO
	(_player.get_node("CameraYaw") as Node3D).rotation.y = 0.0  # al norte (-Z): de frente a las oficinas y a los mineros
	(_player.get_node("Visual") as Node3D).rotation.y = 0.0
	returns += 1
	var node_id := "PAR_REGRESA_%d" % (1 + (returns - 1) % 2)
	var layer := CanvasLayer.new()  # pantalla negra con el texto, por encima de todo
	layer.layer = 90
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	var label := Label.new()
	label.text = str(DialogueManager.nodes[node_id]["lines"][0]["text"])
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 38)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.add_child(label)
	add_child(layer)
	DialogueManager.play_node(node_id)
	while DialogueManager.current_node_id == node_id and is_inside_tree():
		await get_tree().process_frame
	layer.queue_free()
	if GameFlow.time_up or not is_inside_tree():  # llegó la medianoche durante el regreso: el negro y el bloqueo son suyos
		_returning = false
		return
	await GameFlow.screen_from_black(0.3)
	GameFlow.cinematic_lock = false
	_return_cooldown = RETURN_COOLDOWN
	_returning = false


func _process(delta: float) -> void:
	_return_cooldown = maxf(_return_cooldown - delta, 0.0)
	if in_sala:  # los pagos flotantes de la Visión estorbarían a la matriz del cristal: se atenúan mientras dura el plano
		for target: Node in get_tree().get_nodes_in_group("payoffs"):
			var label := target.get_node_or_null("PayoffLabel") as Label3D
			if label != null:
				label.modulate.a = 0.0 if _glass_on else 1.0
				label.outline_modulate.a = label.modulate.a
	# La lluvia que sigue al jugador no puede caer dentro del lobby, la escalera ni la sala (atraviesa los techos).
	if _player_rain != null:
		_player_rain.emitting = not _is_indoors()
	_update_sound()


## Sonido de la escena: la protesta de abajo (el archivo "protesta") suena fuerte en el patio y apagada a través de las paredes
## (más abierta y más alta cuando los mineros se agitan en las decisiones o festejan), y la puerta de vidrio del lobby.
func _update_sound() -> void:
	if GameFlow.is_transitioning():
		return  # al irse a otra escena (epílogo, créditos) la protesta ya se apagó: no volver a subirla cada fotograma
	var indoors := _is_indoors()
	if indoors != _was_indoors:
		if not in_sala:
			Sfx.play("glass_door", -6.0)  # Nash cruza la puerta de vidrio (al entrar o al salir)
		_was_indoors = indoors
	var db := -5.0
	var cut := 20500.0
	if in_sala and not ending_outside:  # a través del ventanal
		db = -15.0 if not _crowd_excited else -8.0
		cut = 1400.0 if not _crowd_excited else 2400.0
	elif indoors:  # el lobby: se oye apagada
		db = -17.0
		cut = 1000.0
	elif ending_outside:
		db = -9.0
	Sfx.set_protest(db, cut)


## Cambia el ánimo de la protesta (imagen y sonido).
func _set_crowd(level: float) -> void:
	_crowd_excited = level > 0.5
	_protest.set_intensity(level)


## Altura de la escalera en z (la línea de las narices de los escalones; igual que dev/build_paragsha.gd).
static func stair_y(z: float) -> float:
	return lerpf(FLOOR_Y, SALA_FLOOR_Y, clampf((STAIRS_FOOT_Z - z) / (STAIRS_FOOT_Z - STAIRS_TOP_Z), 0.0, 1.0))


func _is_indoors() -> bool:
	if in_sala:
		return not ending_outside
	var p := _player.global_position
	if STAIRS_RECT.has_point(Vector2(p.x, p.z)):
		return true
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
	DialogueCamera.authored = {}
	DialogueCamera.hard_cuts = false


## Interactuar en la escalera ("Subir a la reunión", E): solo sube una vez que Lourdes recibió a Nash.
func _on_stairs_interacted(who: Node3D) -> void:
	if lourdes_met and not in_sala:
		_on_elevator_used(who)


## Sube a la reunión: fundido rápido y los dos aparecen en la sala (ella ya está en su silla).
func _on_elevator_used(_who: Node3D) -> void:
	if _ascending:
		return
	_ascending = true
	GameFlow.cinematic_lock = true
	GameFlow.hide_prompt()
	_climb_steps(7)  # se sube por una escalera: pasos, no ascensor
	await _fade_to(1.0, 0.6)
	_begin_sala()
	await get_tree().create_timer(1.0).timeout
	await _fade_to(0.0, 0.6)
	DialogueManager.play_node(_sala_node("SALA_01"))


## Si Nash llegó tarde (flag LlegoTarde, que escribe PAR_LOURDES_TARDE), la sala usa la variante <nodo>_TARDE (mismas cámaras y
## animaciones, otras palabras); si no, el nodo normal.
func _sala_node(base: String) -> String:
	if ConsequenceManager.has_flag("LlegoTarde") and DialogueManager.has_node_id(base + "_TARDE"):
		return base + "_TARDE"
	return base


## Los pasos de subir la escalera (uno cada 0.26 s), mientras la pantalla se funde.
func _climb_steps(count: int) -> void:
	for _i in count:
		Sfx.step(false)
		await get_tree().create_timer(0.26).timeout


## Deja a Nash en su lugar frente a Lourdes (sentada junto a la mesa) y pasa a la cámara de la sala.
func _begin_sala() -> void:
	_lourdes_lobby.visible = false  # subió primero: arriba la espera sentada junto a la mesa
	_player.global_position = SALA_POSITION
	_player.velocity = Vector3.ZERO
	_player.get_node("Visual").rotation.y = SALA_YAW
	in_sala = true
	_lucia_present()  # ya está en su lugar al subir: no entra caminando
	DialogueCamera.pairs = SALA_PAIRS
	DialogueCamera.authored = SALA_SHOTS
	DialogueCamera.hard_cuts = true
	_sala_cam.make_current()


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
	if in_sala and not node_id.begins_with("SALA_01"):
		_lucia_present()  # si se salta la entrada (pruebas, avance rápido) igual está en su lugar
	match node_id:
		"SALA_VISION":
			_free_walk(true)  # mientras la matriz está en el vidrio el jugador camina con Nash y la mira a su gusto
			await _board.play_write_sequence()
			await _board.play_backward_induction()
		"SALA_D1", "SALA_D2":
			_free_walk(false)
			_glass_shot(true)  # la cámara se toma su tiempo en el vidrio antes de mostrar las opciones
		"SALA_PROPUESTA":
			_board.show_pareto_deal()
		"END_VERDADERO":
			MusicManager.play_for("")  # la música de suspenso se apaga con la firma: el final es un alivio
			_set_crowd(1.0)  # los mineros estallan de alegría
			_show_reflection(false)
			_handshake_done = true  # sin apretón de manos: se pasa de frente a la despedida


func _on_node_finished(node_id: String) -> void:
	if node_id == "END_VERDADERO":
		_ending_walk_to_chat()
	elif node_id == "END_VERDADERO_ADIOS":
		_ending_release()
	elif node_id == "END_VERDADERO_PORTADA":
		ending_reached_cover = true
	if node_id == "PAR_LOURDES" or node_id == "PAR_LOURDES_TARDE":
		lourdes_met = true
		GameFlow.set_objective("Sube a la reunión (escalera del fondo)")
		_lourdes_walk_to_stairs()
	if SALA_CHAIN.has(node_id):
		if SALA_CHAIN[node_id] == "SALA_LUCIA":
			await _lucia_enters()
		DialogueManager.play_node(_sala_node(SALA_CHAIN[node_id]))


## Lourdes camina hasta el pie de la escalera y espera a Nash (el lobby no se queda vacío ni ella parada lejos).
func _lourdes_walk_to_stairs() -> void:
	var model := _lourdes_lobby.get_node_or_null("Model") as CharacterModel
	var from := _lourdes_lobby.global_position
	var distance := from.distance_to(LOURDES_AT_STAIRS)
	if distance < 0.05:
		return  # ya está al pie de la escalera (p. ej. si el jugador subió antes de que ella terminara de hablar)
	if model != null:
		model.set_pose(&"walk")
	_lourdes_lobby.look_at(Vector3(LOURDES_AT_STAIRS.x, from.y, LOURDES_AT_STAIRS.z), Vector3.UP)
	var seconds := maxf(distance / 1.4, 0.1)
	var elapsed := 0.0
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		_lourdes_lobby.global_position = from.lerp(LOURDES_AT_STAIRS, clampf(elapsed / seconds, 0.0, 1.0))
	if model != null:
		model.set_pose(&"")
	_lourdes_lobby.rotation.y = PI  # espera de cara a Nash, que viene del frente del lobby (mira a +Z)
	await get_tree().create_timer(0.8).timeout
	if lourdes_met and not in_sala and not _ascending:  # y suben juntos, sin que el jugador tenga que pedirlo
		_on_elevator_used(null)


## Lucía ya espera en su lugar frente a Valdivia (con el casco mojado sobre la mesa): no entra caminando.
func _lucia_enters() -> void:
	_lucia_present()


## Lucía ya en su lugar (si no entró todavía, aparece ahí).
func _lucia_present() -> void:
	if _lucia.visible:
		return
	_lucia.global_position = LUCIA_STAND
	_lucia.visible = true
	_table_helmet.visible = true


## Decisión: la cámara se acerca al ventanal y la protesta de abajo se agita (balanceo, puños arriba).
func _on_stakes_presented(_stakes: Dictionary, node_id: String) -> void:
	if not in_sala:
		return
	_show_reflection(false)
	_glass_on = false
	_set_crowd(1.0)
	# mientras decide, Nash camina libre y la Visión de Equilibrio (el efecto celeste) queda encendida
	_free_walk(true)
	GameFlow.choice_walk = true
	DialogueManager.vision_requested.emit(true, node_id)


## Con la matriz en el vidrio el jugador maneja a Nash (cámara propia); al llegar la decisión vuelve a su sitio y a la cámara de la sala.
func _free_walk(on: bool) -> void:
	if not in_sala or on == _walking_free:
		return
	_walking_free = on
	_show_reflection(false)
	_glass_on = false
	if on:
		_sala_cam.set_glass_shot(false)
		(_player.get_node("CameraYaw/CameraPitch/Arm/Camera3D") as Camera3D).make_current()
		GameFlow.cinematic_lock = false
	else:
		GameFlow.cinematic_lock = true
		_player.velocity = Vector3.ZERO
		_player.global_position = SALA_POSITION
		_player.get_node("Visual").rotation.y = SALA_YAW
		_player.model.locomote(false, false)
		_sala_cam.make_current()


## Plano cercano del vidrio (matriz brillando, reflejo de Nash, lluvia corriendo, mineros desenfocados) o de vuelta al abierto.
func _glass_shot(active: bool) -> void:
	if not in_sala:
		return
	_show_reflection(active)
	_sala_cam.set_glass_shot(active)
	_glass_on = active


## Latidos sutiles mientras Nash decide (solo entonces): suben con las opciones y se apagan al elegir.
func _on_choices_heartbeat(_choices: Array, _time_limit: float) -> void:
	if in_sala and Sfx.has("heartbeat"):
		Sfx.loop("heart", "heartbeat", -24.0, 1.0, 1.5)


func _on_choice_made(_choice: Dictionary, _node_id: String) -> void:
	Sfx.stop_loop("heart", 0.8)
	if not in_sala:
		return
	GameFlow.choice_walk = false
	DialogueManager.vision_requested.emit(false, _node_id)
	_free_walk(false)
	_show_reflection(false)
	_glass_on = false
	_sala_cam.set_window_shot(false)
	_set_crowd(_protest.calm_intensity)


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

## Valdivia da unos pasos hacia el oeste, junto al ventanal, y vuelve a mirar a la sala: el plano del vidrio queda libre.
func _valdivia_step_aside() -> void:
	if _valdivia_aside:
		return
	var valdivia := get_node_or_null("Sala/Valdivia") as Node3D
	if valdivia == null:
		return
	_valdivia_aside = true
	var model := valdivia.get_node_or_null("Model") as CharacterModel
	var from := valdivia.global_position
	var seconds := maxf(from.distance_to(VALDIVIA_ASIDE) / 1.8, 0.1)
	if model != null:
		model.set_pose(&"walk", 1.2)
	var elapsed := 0.0
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += _ending_dt()
		_face_and_move(valdivia, from, VALDIVIA_ASIDE, clampf(elapsed / seconds, 0.0, 1.0), valdivia)
	valdivia.global_position = VALDIVIA_ASIDE
	valdivia.rotation.y = PI  # de cara a la sala
	if model != null:
		model.set_pose(&"")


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
	var v_walk := maxf(v_from.distance_to(HANDSHAKE_VALDIVIA) / 2.6, 0.9)  # lo que tarda Valdivia en llegar (se apartó antes)
	var seconds := maxf(length / 3.4, v_walk + 0.5)
	var elapsed := 0.0
	if l_model != null:
		l_model.set_pose(&"walk", 2.4)
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += _ending_dt()
		_move_along(_lucia, route, length * clampf(elapsed / seconds, 0.0, 1.0))
		if elapsed > seconds - v_walk:  # Valdivia sale a su encuentro al final
			if v_model != null:
				v_model.set_pose(&"walk", 1.6)
			var t := clampf((elapsed - (seconds - v_walk)) / v_walk, 0.0, 1.0)
			_face_and_move(valdivia, v_from, HANDSHAKE_VALDIVIA, t, valdivia)
	if l_model != null:
		l_model.set_pose(&"")
	valdivia.global_position = HANDSHAKE_VALDIVIA
	valdivia.rotation.y = -PI / 2.0  # mira a +X, hacia Lucía
	_lucia.global_position = HANDSHAKE_LUCIA
	_lucia.rotation.y = PI / 2.0
	if v_model != null:
		v_model.set_pose(&"handshake")
	Sfx.play("cloth_rustle", -9.0)
	await _wait(1.1)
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


## Tras la firma: Nash camina hacia la esquina de la puerta (sin cruzarla) y Lucía lo alcanza allí; se miran y hablan.
func _ending_walk_to_chat() -> void:
	ending_phase = "walk"
	while not _handshake_done and is_inside_tree():  # el apretón de manos termina primero
		await get_tree().process_frame
	_prepare_ending_cam(52.0)
	var nash_from := _player.global_position
	_player.scripted_motion = true
	_player.velocity = Vector3.ZERO
	var nash_route: Array[Vector3] = [nash_from, DOOR_WAYPOINT, CHAT_NASH]
	var nash_length := _path_length(nash_route)
	var seconds := nash_length / WALK_SPEED
	var lucia_route: Array[Vector3] = [_lucia.global_position, Vector3(3.4, SALA_FLOOR_Y, -34.0), CHAT_LUCIA]
	if _lucia.global_position.z > -30.0:  # sin apretón de manos ella sigue al sur de la mesa: va directo a la esquina
		lucia_route = [_lucia.global_position, CHAT_LUCIA]
	var lucia_length := _path_length(lucia_route)
	var lucia_seconds := lucia_length / (WALK_SPEED * 1.2)
	var lucia_model := _lucia.get_node_or_null("Model") as CharacterModel
	_player.model.locomote(true, false)
	var visual := _player.get_node("Visual") as Node3D
	var elapsed := 0.0
	var lucia_started := false
	while elapsed < maxf(seconds, lucia_seconds + 0.6) + 0.2 and is_inside_tree():
		await get_tree().process_frame
		elapsed += _ending_dt()
		if elapsed <= seconds:
			var before := _player.global_position
			_move_along(_player, nash_route, nash_length * clampf(elapsed / seconds, 0.0, 1.0))
			var step := _player.global_position - before
			step.y = 0.0
			if step.length() > 0.0005:
				visual.rotation.y = atan2(-step.x, -step.z)
			_player.rotation.y = 0.0  # el cuerpo no gira: solo su modelo (Visual)
		elif _player.model != null:
			_player.model.locomote(false, false)  # Nash se detiene en la esquina al oír a Lucía
			_player.global_position = CHAT_NASH
		_player.velocity = Vector3.ZERO
		if elapsed > 0.5:  # Lucía sale detrás de él
			if not lucia_started:
				lucia_started = true
				if lucia_model != null:
					lucia_model.set_pose(&"walk", 2.0)
			_move_along(_lucia, lucia_route, lucia_length * clampf((elapsed - 0.5) / lucia_seconds, 0.0, 1.0))
		_ending_cam.global_position = Vector3(0.0, 6.4, -32.0)
		_ending_cam.look_at(_player.global_position.lerp(_lucia.global_position, 0.4) + Vector3(0.0, 1.5, 0.0), Vector3.UP)
	_player.model.locomote(false, false)
	if lucia_model != null:
		lucia_model.set_pose(&"")
	_lucia.global_position = CHAT_LUCIA
	_player.global_position = CHAT_NASH
	# se miran: Nash gira hacia Lucía y ella hacia él
	var to_lucia := CHAT_LUCIA - CHAT_NASH
	visual.rotation.y = atan2(-to_lucia.x, -to_lucia.z)
	_lucia.rotation.y = atan2(to_lucia.x, to_lucia.z)
	ending_phase = "chat"
	_chat_shot("LUCIA")
	DialogueManager.play_node("END_VERDADERO_ADIOS")
	while ending_phase == "chat" and is_inside_tree():  # quietos mientras hablan (la física no los corre)
		_player.global_position = CHAT_NASH
		_player.velocity = Vector3.ZERO
		_lucia.global_position = CHAT_LUCIA
		await get_tree().physics_frame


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
	var key := _lucia.get_node_or_null("LuciaKey") as OmniLight3D
	if key != null:
		key.light_energy = 0.8 if (speaker == "LUCIA" and (in_sala or ending_phase == "chat")) else 0.0
	_face_speaker(speaker)
	if ending_phase == "chat":
		_chat_shot(speaker)


## Nash y Lucía se miran de verdad durante las conversaciones de la sala: Lucía siempre de frente a Nash y Nash hacia quien habla
## (Lucía por defecto; Valdivia o Lourdes cuando les toca).
func _face_speaker(speaker: String) -> void:
	if not in_sala or ending_phase != "" or _walking_free or not _lucia.visible:
		return
	var lucia_to_nash := _player.global_position - _lucia.global_position
	create_tween().tween_property(_lucia, "rotation:y", lerp_angle(_lucia.rotation.y, atan2(-lucia_to_nash.x, -lucia_to_nash.z), 1.0), 0.45)
	# Nash NO gira con cada línea (en los cortes de cámara se le veía rotar): queda plantado de frente a la mesa (SALA_YAW) toda la
	# conversación; a quien habla lo sigue solo con la cabeza (CharacterModel), y los planos de la sala (SALA_SHOTS) lo encuadran así.
	(_player.get_node("Visual") as Node3D).rotation.y = SALA_YAW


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


## Tras la última palabra de Lucía el jugador recupera el control en la esquina: la puerta de la sala se abre y él la cruza y baja la
## escalera.
## Nash sigue bajo el control del jugador hasta la plaza: afuera camina entre los mineros que festejan y a los FREE_WALK_SECONDS se encienden
## las luces del tajo.
func _ending_release() -> void:
	ending_phase = "stairs"
	_stairs_trigger.set_deferred("monitoring", false)  # el aviso "Subir a la reunión" no debe asomar
	GameFlow.hide_prompt()
	create_tween().tween_property(_door_pivot, "rotation_degrees:y", 100.0, 0.5)
	_player.model.locomote(false, false)
	_player.scripted_motion = false
	_player.velocity = Vector3.ZERO
	var camera_yaw := _player.get_node("CameraYaw") as Node3D
	camera_yaw.rotation.y = PI  # la cámara detrás de Nash, mirando hacia la puerta (sur)
	(_player.get_node("CameraYaw/CameraPitch/Arm/Camera3D") as Camera3D).make_current()
	GameFlow.cinematic_lock = false
	GameFlow.set_objective("Baja por la escalera y sal del edificio")
	var outside_time := 0.0
	while is_inside_tree():
		await get_tree().process_frame
		var z := _player.global_position.z
		if ending_phase == "stairs" and z > -14.5:
			ending_phase = "lobby"
			_lucia.visible = false
			MusicManager.play_for("ending_verdadero")  # al terminar de bajar la escalera entra la canción del final (sigue hasta los créditos)
		if ending_phase == "lobby" and z > 8.2 and not ending_outside:  # cruzó la puerta de vidrio: afuera llueve y los mineros festejan
			_ending_outside_begins()
		if ending_outside:
			if not DialogueManager.is_playing():  # la llamada de Lucía (código CAFECONLUCIA) no se corta por el reloj del paseo
				outside_time += get_process_delta_time()
			if outside_time >= FREE_WALK_SECONDS:
				break
	if not is_inside_tree():
		return  # la escena se cambió mientras Nash caminaba (menú, medianoche): no seguir con el final
	# Nash sigue bajo el control del jugador hasta aquí: se encienden las luces del tajo, la portada y los créditos
	_tajo.ignite(2.4)
	await get_tree().create_timer(3.4).timeout
	if not is_inside_tree():
		return
	GameFlow.cinematic_lock = true
	GameFlow.set_objective("")
	_player.velocity = Vector3.ZERO
	DialogueManager.play_node("END_VERDADERO_PORTADA")


## Cuando Nash cruza la puerta: llueve sobre él, los mineros festejan (puños y brazos en alto) y la niebla se aclara para que
## se vean las luces del tajo al fondo.
func _ending_outside_begins() -> void:
	ending_outside = true
	ending_phase = "plaza"
	for row in find_children("MazeRow*", "MultiMeshInstance3D", true, false):  # los mineros de la entrada festejan el acuerdo
		if row.has_method("celebrate"):
			row.celebrate()
	_ensure_walk_light()
	var tween := create_tween()
	tween.tween_property(_env, "fog_density", 0.004, 2.0)


## Cámara del lobby: delante de Nash (hacia donde camina), mirándolo de frente con el salón de fondo.
func _place_lobby_camera(nash: Vector3) -> void:
	var ahead := (LOBBY_DOOR - STAIRS_FOOT).normalized()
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
		if nash.z < -26.3:  # todavía en la sala: plano abierto desde el lado oeste de la mesa
			_ending_cam.fov = 46.0
			_ending_cam.global_position = Vector3(-2.6, 6.3, -32.0)
			_ending_cam.look_at(nash + Vector3(0.0, 1.3, 0.0), Vector3.UP)
		elif nash.z < -14.5:  # en la escalera: la cámara baja delante de él, dentro de la caja de la escalera
			var ahead_z := minf(nash.z + 4.8, -12.0)
			_ending_cam.fov = 50.0
			_ending_cam.global_position = Vector3(STAIRS_X + 0.7, stair_y(ahead_z) + 1.9, ahead_z)
			_ending_cam.look_at(nash + Vector3(0.0, 1.3, 0.0), Vector3.UP)
		else:
			_place_lobby_camera(nash)
		return
	# Afuera: la cámara va detrás de Nash (de espaldas), un poco por encima del hombro, mientras se aleja entre los mineros que
	# festejan con sus carteles; con el tiempo sube despacio.
	var rise := smoothstep(0.6, 6.0, _plaza_time)
	_ending_cam.fov = 52.0
	_ending_cam.global_position = nash + Vector3(0.35, lerpf(1.75, 2.5, rise), -3.7 - rise * 0.8)
	_ending_cam.look_at(nash + Vector3(0.0, lerpf(1.45, 1.7, rise), 6.0), Vector3.UP)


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


func _wait(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += _ending_dt()
