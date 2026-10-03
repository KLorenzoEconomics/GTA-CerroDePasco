extends "res://scripts/level.gd"
## Viaje en taxi (L_Taxi): el taxi recorre el spline y cada evento por distancia dispara su nodo.

@onready var _mover: PathFollow3D = $TaxiPath/TaxiFollow
@onready var _qte: CanvasLayer = $Qte


func _ready() -> void:
	super._ready()
	_mover.distance_event.connect(_on_distance_event)
	_qte.finished.connect(_on_qte_finished)
	await get_tree().create_timer(1.0).timeout
	_mover.start()
	DialogueManager.play_node("TAXI_COMBI")


func _on_distance_event(event_name: String) -> void:
	match event_name:
		"castillo":
			DialogueManager.play_node("TAXI_LOURDES")
		"qte":
			_qte.start()
		"volquete":
			DialogueManager.play_node("TAXI_VOLQUETE")
		"arrived":
			DialogueManager.play_node("TAXI_LLEGADA")


func _on_qte_finished(success: bool) -> void:
	_mover.speed_modifier = 1.25 if success else 0.7
	DialogueManager.play_node("TAXI_QTE_OK" if success else "TAXI_QTE_FAIL")
	await get_tree().create_timer(3.0).timeout
	_mover.speed_modifier = 1.0
