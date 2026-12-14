extends "res://scripts/level.gd"

const LuciaLook := preload("res://scripts/lucia_look.gd")
const CrowdFill := preload("res://scripts/crowd_fill.gd")
## Paragsha: exterior con mineros, lobby corporativo (Lourdes recibe a Nash y sube con él en el ascensor) y sala de negociación.
## En la sala el encuadre lo lleva la cámara de la sala (plano abierto en los diálogos, plano del ventanal en las
## decisiones) y la protesta de abajo se agita durante las decisiones. También encadena la escena de la sala y
## dirige la matriz del ventanal.
## El final verdadero (END_VERDADERO): tras la firma, un fundido a negro deja a Nash y a Lucía frente a frente en la esquina de la puerta de la sala, del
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
	"SALA_LOURDES_REPROCHE": "SALA_01",  # Nash subió después de que Lourdes se fue sola: la sala ya va con sus ramas _TARDE
}
## Al pie de la escalera Lourdes espera a Nash (ya no suben solos): le insiste tras estos segundos de silencio, en este orden, y si aun
## así no sube, se va sola (llega tarde: PAR_LOURDES_SUBE_SOLA).
const LOURDES_NUDGES := [["PAR_LOURDES_ESPERA_1", 14.0], ["PAR_LOURDES_ESPERA_2", 12.0]]
const LOURDES_LEAVES_AFTER := 12.0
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
## Con Lourdes esperando, basta pisar los primeros escalones (hasta esta z) para pasar a la reunión: sin E.
const STAIRS_AUTO_CLIMB_Z := STAIRS_FOOT_Z - 0.9
## El recibimiento de Lourdes se filma como una escena: Nash camina hasta quedar frente a ella y cada frase tiene su plano, con cortes secos y la cámara
## moviéndose apenas. Primero, desde detrás de Lourdes, Nash llega con la lluvia y la protesta en la puerta de vidrio; "at" es la fracción de la línea en
## que entra cada plano (`LOURDES_SHOT_CUTS`: dónde termina cada frase en la voz).
const LOURDES_TALK_MARK := Vector3(1.35, FLOOR_Y, -0.2)
const LOURDES_TALK_WALK := 2.2  ## m/s de Nash hasta su marca
const LOURDES_TALK_RELEASE := 1.3  ## la cámara vuelve despacio mientras ella se va a la escalera
const LOURDES_SHOT_ARRIVAL := {"pos": Vector3(2.95, 1.42, -2.9), "look": Vector3(-1.8, 1.32, 2.2), "fov": 33.0, "drift": Vector3(0.015, 0.0, -0.03)}
const LOURDES_SHOT_FACE := {"pos": Vector3(3.0, 1.56, 0.1), "look": Vector3(1.32, 1.5, -2.2), "fov": 29.0, "drift": Vector3(-0.03, 0.0, -0.05)}
const LOURDES_SHOT_NASH := {"pos": Vector3(2.5, 1.62, -2.95), "look": Vector3(1.15, 1.56, -0.2), "fov": 29.0, "drift": Vector3(-0.03, 0.0, 0.05)}
const LOURDES_SHOT_TWO := {"pos": Vector3(-3.3, 1.2, -1.35), "look": Vector3(1.65, 1.36, -1.2), "fov": 27.0, "drift": Vector3(0.1, 0.0, 0.0)}
const LOURDES_SHOT_CLOSE := {"pos": Vector3(2.75, 1.6, -0.75), "look": Vector3(1.6, 1.56, -2.2), "fov": 24.0, "drift": Vector3(-0.02, 0.0, -0.03)}
const LOURDES_SHOT_CUTS := {"PAR_LOURDES": [0.39, 0.33], "PAR_LOURDES_TARDE": [0.2, 0.2]}
const LOURDES_KEY_POS := Vector3(2.2, 2.5, -1.0)  ## luz de relleno de la escena: los dos visten oscuro y el lobby es tenue
const LOURDES_KEY_ENERGY := 1.1
## El celular de Valdivia, respecto del hueso de su cabeza: contra la oreja, con la pantalla hacia ella y la parte de abajo hacia la boca, y la mano por fuera
## (medidos con dev/_valdivia_phone.gd).
const VALDIVIA_PHONE_GRIP := Transform3D(Basis(Vector3(0.0, 0.574, 0.819), Vector3(0.0, 0.819, -0.574), Vector3(-1.0, 0.0, 0.0)), Vector3(0.098, 0.085, 0.02))
const VALDIVIA_HAND_GRIP := Transform3D(Basis(Vector3(0.0, 0.574, 0.819), Vector3(0.0, 0.819, -0.574), Vector3(-1.0, 0.0, 0.0)), Vector3(0.118, -0.017, 0.048))
const VALDIVIA_ELBOW := Vector3(-0.3, -1.0, -0.4)
## La llamada se filma desde el lado del celular (el plano de siempre de Valdivia lo ve por la otra mejilla).
const VALDIVIA_CALL_SHOT := {"pos": Vector3(1.45, 5.95, -33.75), "look": Vector3(0.28, 5.92, -35.9), "fov": 27.0, "drift": Vector3(-0.015, 0.0, -0.025)}
## La puerta de la sala vista desde el descanso (en el final Nash sale por aquí).
## Por dónde cruza la puerta Lourdes (más a la derecha que el centro: la hoja abierta queda pegada a la jamba izquierda).
const LOURDES_DOOR_X := 5.15
## Cuando Lourdes sube sola, el reloj gana estos minutos de juego a lo largo de estos segundos reales (nunca llega solo a las 10:30).
const LOURDES_LEFT_MINUTES := 25.0
const LOURDES_LEFT_SECONDS := 10.0
const DOOR_OUTSIDE := Vector3(STAIRS_X, SALA_FLOOR_Y, -25.4)

## Final verdadero: dónde queda cada quien. Nash se detiene a medio camino cuando Lucía lo alcanza; de ahí sale por la puerta de la
## sala, baja la escalera, cruza el lobby y la puerta da a la plaza.
## La despedida es en la esquina de la puerta, del lado de adentro (Nash no la cruza: la puerta se abre recién cuando el jugador
## recupera el control): tras la firma un fundido a negro los deja ya ahí, frente a frente.
const CHAT_NASH := Vector3(3.15, 4.5, -27.2)  # al costado de la puerta, fuera del giro de la hoja (bisagra en x = 4.4)
const CHAT_LUCIA := Vector3(1.7, 4.5, -27.55)
const LOBBY_DOOR := Vector3(0.0, 0.1, 7.5)
const PLAZA_STOP := Vector3(8.0, 0.1, 34.0)  # Nash se aleja hacia el sur zigzagueando entre las filas de mineros
## Los huecos del laberinto de mineros por los que sale (el último punto es PLAZA_STOP).
const MAZE_EXIT := [Vector3(4.0, 0.1, 17.0), Vector3(-6.0, 0.1, 23.0), Vector3(8.0, 0.1, 29.0)]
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
## CAFECONLUCIA (`clear_rain`): cuánto tarda en escampar, el respiro con solo el goteo antes de que suene el teléfono y cuánto tarda
## el cielo en abrirse (sigue durante la llamada).
const CLEAR_SECONDS := 9.0
const CLEAR_BEAT := 1.6
const CLEAR_SKY_SECONDS := 18.0
## La lluvia fina del final: gotas más cortas y más tenues que las del aguacero.
const DRIZZLE_LENGTH := 0.22
const DRIZZLE_ALPHA := 0.38
## Subida automática por la escalera (`_walk_up_stairs`): paso de escalera (m/s en planta: ~2 escalones de 0.35 m por segundo, algo
## vivo), cuánto avanza la caminata de Mixamo a velocidad 1 (m/s; en escalera el paso es más corto) y cuánto se le ve subir antes
## del fundido.
const CLIMB_SPEED := 1.15
const CLIMB_STRIDE := 1.35
const CLIMB_VISIBLE := 1.4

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
@onready var _env: Environment = _own_environment()
@onready var _reflection: Node3D = $Sala/NashReflection
@onready var _player_rain: GPUParticles3D = $Player/Rain

var in_sala := false
## Lourdes ya recibió a Nash en el lobby (sin eso el ascensor no sube).
var lourdes_met := false
## Lourdes se cansó de esperar y subió sin Nash.
var lourdes_left := false
## Fase del final verdadero: "", "walk", "chat", "stairs", "lobby", "plaza".
var ending_phase := ""
## Nash ya salió del edificio (la lluvia vuelve a caer sobre él).
var ending_outside := false
## El paseo de Nash terminó: se encienden las luces del tajo y vienen la portada y los créditos.
var ending_walk_done := false
## El final verdadero llegó a la portada (lo comprueban las pruebas).
var ending_reached_cover := false
## Ya escampó (o está escampando) con el truco CAFECONLUCIA.
var rain_cleared := false
var _ascending := false


## Cuántas veces lo regresaron por salirse del patio (lo comprueban las pruebas).
var returns := 0
var _returning := false
var _return_cooldown := 0.0

var _door_closed := {}
var _door_tween: Tween  # la puerta de la sala (Lourdes la abre al subir sola)
var _lourdes_key: OmniLight3D  # la luz de relleno del recibimiento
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


## Los mineros de la entrada gritan la consigna en oleadas (crowd_fill.gd: `chant`) y hay más con esqueleto: así la escena guardada no
## depende de haberse regenerado.
func _chant_the_maze() -> void:
	var exterior := get_node_or_null("Exterior")
	if exterior == null:
		return
	for node in exterior.get_children():
		if str(node.name).begins_with("MazeRow") and node.has_method("ensure_animated"):
			node.set("chant", true)
			node.call("ensure_animated", 2)


## Lucía de la primera partida: la escena trae a la nueva y, mientras el jugador no haya llegado a un final, se cambia por la del inicio
## (mismo esqueleto de Mixamo y mismas animaciones: se conservan sus ajustes y la altura a la que la cámara apunta a su cara).
func _apply_lucia_look() -> void:
	var current := _lucia.get_node_or_null("Model") as Node3D
	if current == null or LuciaLook.use_new():
		return
	var scene := load(LuciaLook.scene_path()) as PackedScene
	if scene == null:
		return
	var replacement := scene.instantiate() as Node3D
	for property: String in ["character_id", "rest_anim", "talk_anim", "talk_turn_bias", "walk_drop"]:
		replacement.set(property, current.get(property))
	replacement.transform = current.transform
	_lucia.add_child(replacement)
	_lucia.move_child(replacement, current.get_index())
	_lucia.remove_child(current)
	current.free()
	replacement.name = "Model"
	var actor := _lucia.get_node_or_null("SpeakerActor")
	if actor != null:
		actor.set("focus_height", LuciaLook.face_height())
		actor.call("rebind_model")  # su SpeakerActor ya había arrancado con el modelo que se acaba de cambiar: sin esto Lucía no hace ningún gesto al hablar


func _ready() -> void:
	_apply_lucia_look()
	_chant_the_maze()
	super._ready()
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.stakes_presented.connect(_on_stakes_presented)
	DialogueManager.choice_made.connect(_on_choice_made)
	DialogueManager.choices_presented.connect(_on_choices_heartbeat)
	DialogueManager.line_started.connect(_on_line_started)
	DialogueManager.dialogue_stopped.connect(_end_lourdes_film)
	_stairs_trigger.interacted.connect(_on_stairs_interacted)
	# Al entrar a la oficina los mineros de la entrada se callan con un fundido y Lourdes recibe a Nash de inmediato
	var lourdes_trigger := get_node_or_null("Lobby/TriggerLourdes")
	if lourdes_trigger != null:
		lourdes_trigger.set("interrupts", PackedStringArray(["PAR_MINEROS"]))
	_stairs_trigger.monitoring = false  # sin aviso "Subir a la reunión" (E): se sube con solo empezar a subir (_check_stairs_climb)
	GameFlow.state_changed.connect(_on_state_changed)
	_lucia.visible = false  # entra por la puerta cuando empieza SALA_LUCIA
	var valdivia_model := get_node_or_null("Sala/Valdivia/Model") as CharacterModel
	if valdivia_model != null:
		# el ingeniero atiende el celular (SALA_01_01) con la mano en la oreja; la derecha queda quieta junto al cuerpo (ARM_AT_REST en dev/build_models.gd)
		valdivia_model.hold_phone_at_ear(VALDIVIA_PHONE_GRIP, VALDIVIA_HAND_GRIP, VALDIVIA_ELBOW)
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
	_solid_door()


## La hoja de la puerta de la sala era solo una malla: abierta, Nash la atravesaba. Un cuerpo animable del tamaño de la hoja, en su
## mismo marco, gira con ella (cerrada tapa el vano; abierta queda como una pared más).
func _solid_door() -> void:
	var mesh := _door_pivot.get_node_or_null("Door/Mesh") as MeshInstance3D
	if mesh == null or not (mesh.mesh is BoxMesh):
		return
	var body := AnimatableBody3D.new()
	body.name = "DoorBody"
	body.sync_to_physics = false  # la mueve el tween del pivote, no la física
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (mesh.mesh as BoxMesh).size
	shape.shape = box
	body.add_child(shape)
	body.transform = mesh.transform
	mesh.get_parent().add_child(body)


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
				label.modulate.a = 0.0 if _glass_on or _board.is_showing() else 1.0  # la matriz ya dice esos números
				label.outline_modulate.a = label.modulate.a
	# La lluvia que sigue al jugador no puede caer dentro del lobby, la escalera ni la sala (atraviesa los techos).
	if _player_rain != null:
		_player_rain.emitting = not _is_indoors()
	_update_sound()
	_check_stairs_climb()
	_release_stuck_motion()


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
		if Cheats.clearing or Cheats.calling:  # escampa y llama Lucía: la multitud se aquieta a lo lejos
			db -= 8.0
	elif _player != null:
		db += 5.0 * CrowdFill.wave(_player.global_position.x, _player.global_position.z - 8.0, CrowdFill.chant_clock())  # cada ola de consigna se oye más fuerte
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


## Interactuar en la escalera (el disparador quedó apagado; lo usan las pruebas): solo sube una vez que Lourdes recibió a Nash.
func _on_stairs_interacted(who: Node3D) -> void:
	if lourdes_met and not in_sala:
		_on_elevator_used(who)


## Si el juego le devolvió el control a Nash (sin bloqueo) pero el movimiento "por guion" quedó activo, camina sin su animación de caminar:
## se suelta. Solo fuera de la sala, la subida y los finales, y con la escena de Lourdes ya terminada.
func _release_stuck_motion() -> void:
	if _player.scripted_motion and not GameFlow.is_player_locked() and not in_sala and not _ascending and ending_phase == "" and _lourdes_key == null:
		_player.scripted_motion = false


## Nash empieza a subir la escalera después de hablar con Lourdes: pasa solo a la reunión. Si Lourdes lo estaba apurando se le corta
## la frase; si otra charla está en curso (ella se va sola), sube al terminarla.
func _check_stairs_climb() -> void:
	if not lourdes_met or in_sala or _ascending or ending_phase != "":
		return
	var p := _player.global_position
	if not STAIRS_RECT.has_point(Vector2(p.x, p.z)) or p.z > STAIRS_AUTO_CLIMB_Z:
		return
	if DialogueManager.is_playing():
		if not DialogueManager.current_node_id.begins_with("PAR_LOURDES_ESPERA"):
			return
		DialogueManager.stop_dialogue()
	_on_elevator_used(_player)


## Sube a la reunión: fundido rápido y los dos aparecen en la sala (ella ya está en su silla).
func _on_elevator_used(_who: Node3D) -> void:
	if _ascending:
		return
	_ascending = true
	GameFlow.cinematic_lock = true
	GameFlow.hide_prompt()
	var p := _player.global_position
	if STAIRS_RECT.has_point(Vector2(p.x, p.z)):
		# ya va subiendo: se le ve seguir escalón por escalón (sus pasos los dan los pies de la animación) y recién después se funde
		_walk_up_stairs(CLIMB_VISIBLE + 0.9)
		_climb_steps(5, CLIMB_VISIBLE + 0.9)  # y en negro, los últimos escalones
		await get_tree().create_timer(CLIMB_VISIBLE).timeout
		if not is_inside_tree():
			return
	else:
		_climb_steps(10)  # se sube por una escalera: pasos, no ascensor
	await _fade_to(1.0, 0.9)
	_player.scripted_motion = false
	_begin_sala()
	await get_tree().create_timer(1.4).timeout
	await _fade_to(0.0, 0.9)
	if lourdes_left:  # ella subió primero y lo recibe con el reproche
		DialogueManager.play_node("SALA_LOURDES_REPROCHE")
	else:
		DialogueManager.play_node(_sala_node("SALA_01"))


## Si Nash llegó tarde (flag LlegoTarde, que escribe PAR_LOURDES_TARDE), la sala usa la variante <nodo>_TARDE (mismas cámaras y
## animaciones, otras palabras); si no, el nodo normal.
func _sala_node(base: String) -> String:
	if ConsequenceManager.has_flag("LlegoTarde") and DialogueManager.has_node_id(base + "_TARDE"):
		return base + "_TARDE"
	return base


## Los pasos de subir la escalera (uno cada 0.26 s, tras `delay` s), mientras la pantalla se funde.
func _climb_steps(count: int, delay := 0.0) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	for _i in count:
		Sfx.step(false)
		await get_tree().create_timer(0.26).timeout


## Nash sigue escalera arriba por su cuenta durante `seconds` (caminando, de cara al norte), pegado a la línea de los escalones.
## Para que se vea natural: arranca con la velocidad que traía (sin frenazo) y la lleva poco a poco al paso de escalera, la animación
## de caminar va a la cadencia de ese paso (los pies no patinan ni pedalean en el aire) y se arrima al centro y gira hacia arriba
## de a poco, sin tirones. Los pasos suenan con los pies de la animación.
func _walk_up_stairs(seconds: float) -> void:
	var start_speed := clampf(Vector2(_player.velocity.x, _player.velocity.z).length(), CLIMB_SPEED, 3.0)
	_player.scripted_motion = true
	_player.velocity = Vector3.ZERO
	var visual := _player.get_node("Visual") as Node3D
	if _player.model != null:
		_player.model.locomote(true, false)
	var current := start_speed
	var elapsed := 0.0
	while elapsed < seconds:
		await get_tree().process_frame
		if not is_inside_tree() or in_sala:
			return  # ya está en la sala: no moverlo de su lugar
		var delta := get_process_delta_time()
		elapsed += delta
		current = lerpf(current, CLIMB_SPEED, 1.0 - exp(-2.5 * delta))
		var p := _player.global_position
		var z := maxf(p.z - current * delta, STAIRS_TOP_Z + 0.5)
		_player.global_position = Vector3(lerpf(p.x, STAIRS_X, 1.0 - exp(-2.0 * delta)), stair_y(z), z)
		visual.rotation.y = lerp_angle(visual.rotation.y, 0.0, 1.0 - exp(-5.0 * delta))
		if _player.model != null and _player.model.player != null:
			_player.model.player.speed_scale = current / CLIMB_STRIDE  # la cadencia sigue a la velocidad


## Deja a Nash en su lugar frente a Lourdes (sentada junto a la mesa) y pasa a la cámara de la sala.
func _begin_sala() -> void:
	_lourdes_lobby.visible = false  # subió primero: arriba la espera sentada junto a la mesa
	_player.global_position = SALA_POSITION
	_player.velocity = Vector3.ZERO
	_player.get_node("Visual").rotation.y = SALA_YAW
	in_sala = true
	GameFlow.set_objective(GameFlow.OBJECTIVES[GameFlow.State.NEGOTIATION])  # ya subió: se acaba el "Sube a la reunión" de la espera de Lourdes
	MissionClock.finish_catch_up()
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
		"PAR_LOURDES", "PAR_LOURDES_TARDE":
			_film_lourdes_greeting(node_id)
		"SALA_01", "SALA_01_TARDE":
			DialogueCamera.scene_shots = [[VALDIVIA_CALL_SHOT]]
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
	if node_id == "SALA_01" or node_id == "SALA_01_TARDE":
		_end_lourdes_film()  # (también suelta los planos de la llamada de Valdivia)
	if node_id == "PAR_LOURDES" or node_id == "PAR_LOURDES_TARDE":
		lourdes_met = true
		GameFlow.set_objective("Sube a la reunión (escalera del fondo)")
		_end_lourdes_film()  # Nash recupera el control de inmediato (con sus animaciones); Lourdes camina a la escalera por su lado
		_lourdes_walk_to_stairs()
	if node_id == "PAR_LOURDES_SUBE_SOLA":
		_lourdes_climbs_away()
	if SALA_CHAIN.has(node_id):
		if SALA_CHAIN[node_id] == "SALA_LUCIA":
			await _lucia_enters()
		DialogueManager.play_node(_sala_node(SALA_CHAIN[node_id]))


## Prepara los planos del recibimiento y lleva a Nash a su marca frente a Lourdes, de cara a ella; la cámara del juego queda a su espalda para cuando vuelva.
func _film_lourdes_greeting(node_id: String) -> void:
	var cuts: Array = LOURDES_SHOT_CUTS[node_id]
	var face := LOURDES_SHOT_FACE.duplicate()
	face["at"] = cuts[0]
	var close := LOURDES_SHOT_CLOSE.duplicate()
	close["at"] = cuts[1]
	DialogueCamera.scene_shots = [[LOURDES_SHOT_ARRIVAL, face], [LOURDES_SHOT_NASH], [LOURDES_SHOT_TWO, close]]
	DialogueCamera.release_seconds = LOURDES_TALK_RELEASE
	GameFlow.set_hud_visible(false)  # la escena va limpia: solo los subtítulos
	_lourdes_key = OmniLight3D.new()
	_lourdes_key.position = LOURDES_KEY_POS
	_lourdes_key.light_color = Color(1.0, 0.86, 0.68)
	_lourdes_key.light_energy = LOURDES_KEY_ENERGY
	_lourdes_key.omni_range = 5.5
	add_child(_lourdes_key)
	var to_lourdes := _lourdes_lobby.global_position - LOURDES_TALK_MARK
	var facing := atan2(-to_lourdes.x, -to_lourdes.z)
	var from := _player.global_position
	var mark := Vector3(LOURDES_TALK_MARK.x, from.y, LOURDES_TALK_MARK.z)
	_lourdes_lobby.rotation.y = atan2(to_lourdes.x, to_lourdes.z)
	(_player.get_node("CameraYaw") as Node3D).rotation.y = facing
	var visual := _player.get_node("Visual") as Node3D
	_player.scripted_motion = true
	_player.velocity = Vector3.ZERO
	GameFlow.cinematic_lock = true  # Nash no se mueve en ningún momento de la escena (el negro, la pausa previa ni la charla)
	# sin caminata: fundido a negro y al volver Nash ya está frente a Lourdes
	var speed := 40.0 if DialogueManager.fast_forward else 1.0
	await GameFlow.screen_to_black(0.35 / speed)
	if not is_inside_tree() or in_sala:
		return
	if _player.model != null:
		_player.model.locomote(false, false)
	_player.global_position = mark
	visual.rotation.y = facing
	GameFlow.cinematic_lock = true  # (el cambio de estado a NEGOTIATION lo suelta: se vuelve a cerrar)
	await get_tree().process_frame  # que el primer cuadro visible ya sea el plano de la conversación
	await get_tree().create_timer(0.6 / speed).timeout  # pantalla negra breve antes de mostrarlos frente a frente
	if not is_inside_tree() or in_sala:
		return
	GameFlow.screen_from_black(0.7 / speed)



## Se acabó la escena: vuelve el HUD y la luz de relleno se apaga con la vuelta de la cámara.
func _end_lourdes_film() -> void:
	DialogueCamera.scene_shots = []
	if _lourdes_key == null:
		return
	_player.scripted_motion = false
	GameFlow.cinematic_lock = false
	GameFlow.set_hud_visible(true)
	var light := _lourdes_key
	_lourdes_key = null
	var fade := create_tween()
	fade.tween_property(light, "light_energy", 0.0, LOURDES_TALK_RELEASE)
	fade.tween_callback(light.queue_free)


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
	var seconds := maxf(distance / 1.1, 0.1)
	var elapsed := 0.0
	while elapsed < seconds and is_inside_tree():
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		_lourdes_lobby.global_position = from.lerp(LOURDES_AT_STAIRS, clampf(elapsed / seconds, 0.0, 1.0))
	if model != null:
		model.set_pose(&"")
	_lourdes_lobby.rotation.y = PI  # espera de cara a Nash, que viene del frente del lobby (mira a +Z)
	await get_tree().create_timer(0.8).timeout
	_lourdes_waits_for_nash()


## Lourdes espera al pie de la escalera: dos recordatorios y, si Nash sigue sin subir, se va sola (PAR_LOURDES_SUBE_SOLA).
func _lourdes_waits_for_nash() -> void:
	for nudge: Array in LOURDES_NUDGES:
		if not await _wait_for_climb(float(nudge[1])):
			return
		DialogueManager.play_node(str(nudge[0]))
	if not await _wait_for_climb(LOURDES_LEAVES_AFTER):
		return
	GameFlow.set_objective("Sube a la reunión (Lourdes ya se cansó de esperar)")
	DialogueManager.play_node("PAR_LOURDES_SUBE_SOLA")


## Espera `seconds` (sin hablar encima de otro diálogo). false si Nash ya subió o la escena se fue.
func _wait_for_climb(seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < seconds or DialogueManager.is_playing():
		if not is_inside_tree() or in_sala or _ascending:
			return false
		await get_tree().create_timer(0.25).timeout
		if not DialogueManager.is_playing():
			elapsed += 0.25
	return not (in_sala or _ascending)


## Lourdes sube sola: va al pie de la escalera, la sube entera a la vista (escalón por escalón), abre la puerta de la sala, entra, la cierra detrás
## de sí y recién entonces deja de verse (ya está adentro, sentada a la mesa). Nash puede seguirla cuando quiera (basta empezar a subir); arriba lo
## recibe con el reproche, ya con la reunión empezada.
func _lourdes_climbs_away() -> void:
	lourdes_left = true
	if in_sala or _ascending:
		return
	MissionClock.catch_up(LOURDES_LEFT_MINUTES, LOURDES_LEFT_SECONDS)  # pasó un buen rato esperando: el reloj lo refleja de a poco mientras ella sube
	var model := _lourdes_lobby.get_node_or_null("Model") as CharacterModel
	if model != null:
		model.set_pose(&"walk")
	var foot := Vector3(STAIRS_X - 0.4, FLOOR_Y, STAIRS_FOOT_Z + 0.4)
	var landing := Vector3(LOURDES_DOOR_X, SALA_FLOOR_Y, DOOR_OUTSIDE.z + 1.0)  # frente a la puerta, a un paso
	var inside := Vector3(LOURDES_DOOR_X, SALA_FLOOR_Y, DOOR_OUTSIDE.z - 3.4)  # ya adentro, junto a la puerta
	for target: Vector3 in [foot, landing]:
		if not await _lourdes_walk_to(target, model):
			return
	_set_sala_door(true, 0.55)  # la hoja gira hacia adentro mientras ella da los últimos pasos
	var crossed := await _lourdes_walk_to(inside, model)
	if not in_sala:
		if model != null:
			model.set_pose(&"")
		_set_sala_door(false, 0.6)
		Sfx.play("door_slam", -14.0)  # la cierra detrás de sí
		await get_tree().create_timer(0.7).timeout
	elif not crossed:
		_set_sala_door(false, 0.01)  # Nash ya pasó a la sala: la puerta no se queda abierta a medias
		return
	_lourdes_lobby.visible = false  # está adentro


## Abre (hacia adentro de la sala) o cierra la puerta de la sala; una orden nueva reemplaza a la anterior.
func _set_sala_door(open: bool, seconds: float) -> void:
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = create_tween()
	_door_tween.tween_property(_door_pivot, "rotation_degrees:y", 100.0 if open else 0.0, seconds)


## Lourdes camina hasta `target` a paso de tacones; en la escalera la altura sigue los escalones. false si Nash ya pasó a la sala.
func _lourdes_walk_to(target: Vector3, model: CharacterModel) -> bool:
	const SPEED := 1.25
	var from := _lourdes_lobby.global_position
	var flat := Vector2(target.x - from.x, target.z - from.z)
	if flat.length() > 0.05:
		_lourdes_lobby.look_at(Vector3(target.x, from.y, target.z), Vector3.UP)
	var seconds := maxf(flat.length() / SPEED, 0.1)
	var elapsed := 0.0
	var step_clock := 0.0
	while elapsed < seconds:
		await get_tree().process_frame
		if not is_inside_tree() or in_sala:
			if model != null:
				model.set_pose(&"")
			return false
		var delta := get_process_delta_time()
		elapsed += delta
		step_clock += delta
		if step_clock >= 0.42:
			step_clock = 0.0
			Sfx.step(false)
		var p := from.lerp(target, clampf(elapsed / seconds, 0.0, 1.0))
		if STAIRS_RECT.has_point(Vector2(p.x, p.z)):
			p.y = stair_y(p.z)
		_lourdes_lobby.global_position = p
	return true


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


## Tras la firma: fundido a negro y, al volver, Nash y Lucía ya están en la esquina de la puerta (del lado de adentro), frente a frente;
## hablan ahí (END_VERDADERO_ADIOS). Sin la caminata: el corte lleva directo a la conversación.
const CHAT_FADE := 0.6


func _ending_walk_to_chat() -> void:
	ending_phase = "walk"
	while not _handshake_done and is_inside_tree():  # el apretón de manos termina primero
		await get_tree().process_frame
	_player.scripted_motion = true
	_player.velocity = Vector3.ZERO
	await GameFlow.screen_to_black(CHAT_FADE / (40.0 if DialogueManager.fast_forward else 1.0))
	if not is_inside_tree():
		return
	var lucia_model := _lucia.get_node_or_null("Model") as CharacterModel
	if lucia_model != null:
		lucia_model.set_pose(&"")
	_player.model.locomote(false, false)
	_lucia.global_position = CHAT_LUCIA
	_player.global_position = CHAT_NASH
	# se miran: Nash hacia Lucía y ella hacia él
	var visual := _player.get_node("Visual") as Node3D
	var to_lucia := CHAT_LUCIA - CHAT_NASH
	visual.rotation.y = atan2(-to_lucia.x, -to_lucia.z)
	_player.rotation.y = 0.0  # el cuerpo no gira: solo su modelo (Visual)
	_lucia.rotation.y = atan2(to_lucia.x, to_lucia.z)
	ending_phase = "chat"
	_chat_shot("LUCIA")
	await get_tree().process_frame  # que el primer cuadro visible ya sea el plano de la conversación
	GameFlow.screen_from_black(CHAT_FADE / (40.0 if DialogueManager.fast_forward else 1.0))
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
	var door_shut := false
	while is_inside_tree():
		await get_tree().process_frame
		var z := _player.global_position.z
		if not door_shut and z > DOOR_OUTSIDE.z + 1.8:  # ya bajó de la puerta: se cierra detrás de él y Lucía queda adentro (no se vuelve)
			door_shut = true
			create_tween().tween_property(_door_pivot, "rotation_degrees:y", 0.0, 0.6)
			_lucia.visible = false
		if ending_phase == "stairs" and z > -14.5:
			ending_phase = "lobby"
			_lucia.visible = false
			MusicManager.play_for("ending_verdadero")  # al terminar de bajar la escalera entra la canción del final (sigue hasta los créditos)
		if ending_phase == "lobby" and z > 8.2 and not ending_outside:  # cruzó la puerta de vidrio: afuera llueve y los mineros festejan
			_ending_outside_begins()
		if ending_outside:
			if not DialogueManager.is_playing() and not Cheats.clearing:  # la llamada de Lucía (CAFECONLUCIA, y la lluvia que escampa antes) no se corta por el reloj del paseo
				outside_time += get_process_delta_time()
			if outside_time >= FREE_WALK_SECONDS:
				break
	if not is_inside_tree():
		return  # la escena se cambió mientras Nash caminaba (menú, medianoche): no seguir con el final
	# Nash sigue bajo el control del jugador hasta aquí: se encienden las luces del tajo, la portada y los créditos
	ending_walk_done = true  # ya no hay paseo: una llamada cortaría lo que sigue
	_tajo.ignite(2.4)
	await get_tree().create_timer(3.4).timeout
	if not is_inside_tree():
		return
	GameFlow.cinematic_lock = true
	GameFlow.set_objective("")
	_player.velocity = Vector3.ZERO
	DialogueManager.play_node("END_VERDADERO_PORTADA")


## El Environment es un sub-recurso de la escena y GameFlow.preloaded la mantiene viva: sin una copia, la niebla y las nubes que cambia el final seguirían
## así en la partida siguiente. Se copia antes de que CinematicGrade lo gradúe (el suyo es diferido), así cada partida arranca del de la escena.
func _own_environment() -> Environment:
	var holder := $WorldEnvironment as WorldEnvironment
	holder.environment = holder.environment.duplicate()
	return holder.environment


## Cuando Nash cruza la puerta: llueve sobre él, los mineros festejan (puños y brazos en alto) y la niebla se aclara para que
## se vean las luces del tajo al fondo.
func _ending_outside_begins() -> void:
	ending_outside = true
	Cheats.on_ending_outside()  # CAFECONLUCIA preparado en una partida anterior: Lucía llama
	ending_phase = "plaza"
	for row in find_children("MazeRow*", "MultiMeshInstance3D", true, false):  # los mineros de la entrada festejan el acuerdo
		if row.has_method("celebrate"):
			row.celebrate()
	_ensure_walk_light()
	var tween := create_tween()
	tween.tween_property(_env, "fog_density", 0.004, 2.0)


## CAFECONLUCIA: Lucía llama a decir "Nash… dejó de llover", así que antes escampa de verdad (Cheats espera a que esto termine).
## El aguacero afloja en rachas hasta una llovizna de gotas cortas y tenues y se va; su sonido baja y se aleja (Sfx.rain_strength),
## entra el goteo de techos y toldos, la niebla se aclara y las nubes se abren: salen las estrellas y la luna alumbra más. Después,
## un respiro con solo el goteo. Escampa una sola vez: la lluvia ya no vuelve en lo que queda del final.
func clear_rain() -> void:
	if rain_cleared:
		return
	rain_cleared = true
	var rains: Array[GPUParticles3D] = []
	for node: Node in get_tree().get_nodes_in_group("rain"):
		if node is GPUParticles3D and is_ancestor_of(node):
			rains.append(node)
	var looks := {}
	Sfx.loop("drips", "drips", -40.0, 1.0, 0.0, Sfx.BUS_AMBIENT)
	_open_sky()
	create_tween().tween_property(_env, "fog_density", 0.0022, CLEAR_SECONDS).set_trans(Tween.TRANS_SINE)
	var elapsed := 0.0
	while elapsed < CLEAR_SECONDS and is_inside_tree():
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var t := clampf(elapsed / CLEAR_SECONDS, 0.0, 1.0)
		# cae rápido al principio y se queda un rato en llovizna; las rachas (el seno) se apagan con ella
		var strength := pow(1.0 - t, 1.7) * (1.0 + 0.18 * sin(elapsed * 1.9) * (1.0 - t))
		_set_rain(rains, looks, clampf(strength, 0.0, 1.0))
		Sfx.set_loop("drips", lerpf(-40.0, -15.0, smoothstep(0.2, 0.85, t)))
	if not is_inside_tree():
		return
	_set_rain(rains, looks, 0.0)
	await get_tree().create_timer(CLEAR_BEAT).timeout


## Lluvia al `strength` (0-1): menos gotas (amount_ratio no reinicia las que ya caen), más cortas y más tenues, y el sonido igual.
func _set_rain(rains: Array[GPUParticles3D], looks: Dictionary, strength: float) -> void:
	Sfx.rain_strength = strength
	for rain in rains:
		if not is_instance_valid(rain):
			continue
		rain.amount_ratio = strength
		var mesh := rain.draw_pass_1 as BoxMesh
		if mesh == null:
			continue
		var mat := mesh.material as StandardMaterial3D
		if not looks.has(rain):
			looks[rain] = [mesh.size.y, mat.albedo_color.a if mat != null else 1.0]
		var base: Array = looks[rain]
		var drizzle := 1.0 - smoothstep(0.0, 0.6, strength)
		mesh.size.y = lerpf(float(base[0]), DRIZZLE_LENGTH, drizzle)
		if mat != null:
			mat.albedo_color.a = lerpf(float(base[1]), DRIZZLE_ALPHA, drizzle)


## Las nubes se abren (`cloud_cover` de night_sky.gdshader) y la luna, ya sin velo, alumbra más.
func _open_sky() -> void:
	var sky_mat: ShaderMaterial = null
	if _env.sky != null:
		sky_mat = _env.sky.sky_material as ShaderMaterial
	if sky_mat != null:
		var cover := func(value: float) -> void: sky_mat.set_shader_parameter("cloud_cover", value)
		create_tween().tween_method(cover, 1.0, 0.0, CLEAR_SKY_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var moon := get_node_or_null("Moon") as DirectionalLight3D
	if moon != null:
		create_tween().tween_property(moon, "light_energy", moon.light_energy * 1.7, CLEAR_SKY_SECONDS).set_trans(Tween.TRANS_SINE)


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
