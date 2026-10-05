extends "res://scripts/level.gd"
## Paragsha: exterior con mineros, lobby corporativo (Lourdes recibe a Nash y sube con él en el ascensor) y sala de negociación.
## En la sala el encuadre lo lleva la cámara de la sala (plano abierto en los diálogos, plano del ventanal en las
## decisiones) y la protesta de abajo se agita durante las decisiones. También encadena la escena de la sala y
## dirige la matriz del ventanal.
## El final verdadero (END_VERDADERO) termina con Nash alejándose bajo la lluvia entre los mineros de la protesta:
## al salir la tarjeta del final se corta a un plano exterior (EndingCam, detrás de Nash) y Nash camina hacia el norte
## entre los mineros que festejan, mientras dura la pausa del nodo.

## Tras terminar el nodo (clave) arranca el siguiente (valor).
const SALA_CHAIN := {
	"SALA_01": "SALA_LUCIA",
	"SALA_LUCIA": "SALA_VISION",
	"SALA_VISION": "SALA_VISION_B",
}
## Nash en la sala: de pie en el centro del lado oeste de la mesa, frente a Lourdes (que está sentada en el lado este);
## Valdivia queda al norte (junto al ventanal) y Lucía al sur. Mira hacia +X (Lourdes).
const SALA_POSITION := Vector3(-1.75, 4.7, -31.8)
const SALA_YAW := -PI / 2.0
## Dónde se queda Lucía al entrar (al sur de la mesa, frente a Valdivia) y por dónde entra.
const LUCIA_STAND := Vector3(0.0, 4.5, -27.9)
const LUCIA_DOOR := Vector3(5.0, 4.5, -26.7)
## Quién escucha a cada hablante en la sala: el plano de cada uno sale por encima del hombro de su oyente (plano y contraplano).
const SALA_PAIRS := {"VALDIVIA": "LUCIA", "LUCIA": "VALDIVIA", "NASH": "LUCIA", "LOURDES": "NASH"}
## Lourdes espera junto a los ascensores a que Nash suba (en el lobby) y a dónde llega al subir.
const LOURDES_AT_ELEVATOR := Vector3(4.6, 0.0, -12.2)

@export_group("Final verdadero")
## Nash sale por el norte del edificio y camina entre los mineros: de `walk_from` a `walk_to` en `walk_seconds`.
@export var walk_from := Vector3(0.0, 0.1, -47.0)
@export var walk_to := Vector3(0.0, 0.1, -74.0)
@export var walk_seconds := 8.0
## La cámara va detrás de Nash (a esta distancia, un poco a la derecha), baja y se mantiene por debajo de la banderola
## (que cuelga a 2.5 m) para pasar sin tocarla; así la ve de frente, con el texto, por encima de Nash.
@export var walk_camera_distance := 6.5
@export var walk_camera_side := 1.1
@export var walk_camera_height := Vector2(1.7, 2.2)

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

var in_sala := false
## Lourdes ya recibió a Nash en el lobby (sin eso el ascensor no sube).
var lourdes_met := false
## Nash se está alejando (plano final del final verdadero).
var walking_away := false

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _walk_light: OmniLight3D


func _ready() -> void:
	super._ready()
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.stakes_presented.connect(_on_stakes_presented)
	DialogueManager.screen_text.connect(_on_screen_text)
	DialogueManager.choice_made.connect(_on_choice_made)
	GameFlow.state_changed.connect(_on_state_changed)
	_elevator.interacted.connect(_on_elevator_interacted)
	_lucia.visible = false  # entra por la puerta cuando empieza SALA_LUCIA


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
			await _board.play_write_sequence()
			await _board.play_backward_induction()
		"SALA_PROPUESTA":
			_board.show_pareto_deal()
		"END_VERDADERO":
			_protest.set_intensity(1.0)  # los mineros estallan de alegría


func _on_node_finished(node_id: String) -> void:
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
	_sala_cam.set_window_shot(true)
	_protest.set_intensity(1.0)
	_board.visible = false  # la matriz del cristal taparía a los mineros


func _on_choice_made(_choice: Dictionary, _node_id: String) -> void:
	if not in_sala:
		return
	_sala_cam.set_window_shot(false)
	_protest.set_intensity(_protest.calm_intensity)
	_board.visible = true


func _on_state_changed(_new_state: int, _old_state: int) -> void:
	if in_sala:
		GameFlow.cinematic_lock = true  # en la sala el jugador no se mueve: cambiar de estado no lo suelta


## Plano final del final verdadero: Nash se aleja bajo la lluvia entre los mineros que festejan. Sale al aparecer la
## tarjeta del final y dura `walk_seconds` (menos que la pausa del nodo, que sigue hasta el epílogo).
func _on_screen_text(_lines: Array, node_id: String) -> void:
	if node_id == "END_VERDADERO" and not walking_away:
		_walk_away()


func _walk_away() -> void:
	walking_away = true
	await _fade_to(1.0, 0.4)
	_board.visible = false
	_player.global_position = walk_from
	_player.get_node("Visual").rotation.y = 0.0  # camina hacia el norte (-Z)
	_player.scripted_motion = true
	if _player.model != null:
		_player.model.locomote(true, false)  # la animación de caminar hace el paso (sin rebote falso)
	_protest.set_intensity(1.0)
	_ensure_walk_light()
	_ending_cam.make_current()
	_place_ending_camera(0.0)
	await _fade_to(0.0, 0.7)
	var elapsed := 0.0
	while elapsed < walk_seconds:
		await get_tree().process_frame
		# con el avance rápido (ESPACIO mantenido) el plano también corre más rápido
		elapsed += get_process_delta_time() * (40.0 if DialogueManager.fast_forward else 1.0)
		var t := clampf(elapsed / walk_seconds, 0.0, 1.0)
		_player.global_position = walk_from.lerp(walk_to, t)
		_place_ending_camera(t)


func _place_ending_camera(t: float) -> void:
	var nash := walk_from.lerp(walk_to, t)
	_ending_cam.global_position = Vector3(walk_camera_side, lerpf(walk_camera_height.x, walk_camera_height.y, smoothstep(0.0, 1.0, t)),
		nash.z + walk_camera_distance)
	_ending_cam.look_at(Vector3(0.0, 3.4, nash.z - 6.0), Vector3.UP)  # Nash queda en el tercio de abajo, bajo la tarjeta del final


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
