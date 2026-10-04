extends "res://scripts/level.gd"
## Paragsha: exterior con mineros, lobby, ascensor de vidrio y sala de negociación.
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
## Nash en la sala: junto al ventanal, a la izquierda (se ve de espaldas en el plano del ventanal).
const SALA_POSITION := Vector3(-2.4, 4.7, -35.4)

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
@onready var _player: Node3D = $Player
@onready var _sala_cam: Camera3D = $Sala/SalaCam
@onready var _protest: Node3D = $Protest/ProtestCrowd
@onready var _ending_cam: Camera3D = $EndingCam

var in_sala := false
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
	_elevator.interacted.connect(_on_elevator_used)


func _on_elevator_used(_who: Node3D) -> void:
	# El ascensor sube: fundido rápido y Nash aparece en la sala de directorio.
	GameFlow.cinematic_lock = true
	await _fade_to(1.0, 0.6)
	_player.global_position = SALA_POSITION
	_player.get_node("Visual").rotation.y = 0.0  # mira al ventanal (norte)
	in_sala = true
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
	match node_id:
		"SALA_VISION":
			await _board.play_write_sequence()
			await _board.play_backward_induction()
		"SALA_PROPUESTA":
			_board.show_pareto_deal()
		"END_VERDADERO":
			_protest.set_intensity(1.0)  # los mineros estallan de alegría


func _on_node_finished(node_id: String) -> void:
	if SALA_CHAIN.has(node_id):
		DialogueManager.play_node(SALA_CHAIN[node_id])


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
	_protest.set_intensity(1.0)
	_ensure_walk_light()
	_ending_cam.make_current()
	_place_ending_camera(0.0)
	await _fade_to(0.0, 0.7)
	var elapsed := 0.0
	var step := 0.0
	while elapsed < walk_seconds:
		await get_tree().process_frame
		# con el avance rápido (ESPACIO mantenido) el plano también corre más rápido
		elapsed += get_process_delta_time() * (40.0 if DialogueManager.fast_forward else 1.0)
		var t := clampf(elapsed / walk_seconds, 0.0, 1.0)
		step += get_process_delta_time()
		var pos := walk_from.lerp(walk_to, t)
		pos.y += absf(sin(step * 5.2)) * 0.05  # paso tranquilo
		pos.x += sin(step * 2.6) * 0.04
		_player.global_position = pos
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
