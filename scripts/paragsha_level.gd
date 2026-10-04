extends "res://scripts/level.gd"
## Paragsha: exterior con mineros, lobby, ascensor de vidrio y sala de negociación.
## En la sala el encuadre lo lleva la cámara de la sala (plano abierto en los diálogos, plano del ventanal en las
## decisiones) y la protesta de abajo se agita durante las decisiones. También encadena la escena de la sala y
## dirige la matriz del ventanal.

## Tras terminar el nodo (clave) arranca el siguiente (valor).
const SALA_CHAIN := {
	"SALA_01": "SALA_LUCIA",
	"SALA_LUCIA": "SALA_VISION",
	"SALA_VISION": "SALA_VISION_B",
}
## Nash en la sala: junto al ventanal, a la izquierda (se ve de espaldas en el plano del ventanal).
const SALA_POSITION := Vector3(-2.4, 4.7, -35.4)

@onready var _board: Node3D = $Sala/MatrixBoard
@onready var _elevator: Area3D = $Lobby/ElevatorTrigger
@onready var _player: Node3D = $Player
@onready var _sala_cam: Camera3D = $Sala/SalaCam
@onready var _protest: Node3D = $Protest/ProtestCrowd

var in_sala := false


func _ready() -> void:
	super._ready()
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.stakes_presented.connect(_on_stakes_presented)
	DialogueManager.choice_made.connect(_on_choice_made)
	GameFlow.state_changed.connect(_on_state_changed)
	_elevator.interacted.connect(_on_elevator_used)


func _on_elevator_used(_who: Node3D) -> void:
	# El ascensor sube: fundido rápido y Nash aparece en la sala de directorio.
	GameFlow.cinematic_lock = true
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.add_child(fade)
	add_child(layer)
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, 0.6)
	await tween.finished
	_player.global_position = SALA_POSITION
	_player.get_node("Visual").rotation.y = 0.0  # mira al ventanal (norte)
	in_sala = true
	_sala_cam.make_current()
	await get_tree().create_timer(1.0).timeout
	var tween_out := create_tween()
	tween_out.tween_property(fade, "color:a", 0.0, 0.6)
	await tween_out.finished
	layer.queue_free()
	DialogueManager.play_node("SALA_01")


func _on_node_started(node_id: String) -> void:
	match node_id:
		"SALA_VISION":
			await _board.play_write_sequence()
			await _board.play_backward_induction()
		"SALA_PROPUESTA":
			_board.show_pareto_deal()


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
