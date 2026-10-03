extends "res://scripts/level.gd"
## Paragsha: exterior con mineros, lobby, ascensor de vidrio y sala de negociación.
## Encadena la escena de la sala y dirige la matriz del ventanal.

## Tras terminar el nodo (clave) arranca el siguiente (valor).
const SALA_CHAIN := {
	"SALA_01": "SALA_LUCIA",
	"SALA_LUCIA": "SALA_VISION",
	"SALA_VISION": "SALA_VISION_B",
}
const SALA_POSITION := Vector3(0, 12.2, -28)

@onready var _board: Node3D = $Sala/MatrixBoard
@onready var _elevator: Area3D = $Lobby/ElevatorTrigger
@onready var _player: Node3D = $Player


func _ready() -> void:
	super._ready()
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	_elevator.interacted.connect(_on_elevator_used)


func _on_elevator_used(_who: Node3D) -> void:
	# El ascensor sube: fundido rápido y el jugador aparece en la sala de directorio.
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
	await get_tree().create_timer(1.0).timeout
	var tween_out := create_tween()
	tween_out.tween_property(fade, "color:a", 0.0, 0.6)
	await tween_out.finished
	layer.queue_free()
	GameFlow.cinematic_lock = false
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
