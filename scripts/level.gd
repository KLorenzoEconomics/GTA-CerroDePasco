extends Node3D
## Base de los niveles: avisa a GameFlow que el nivel está listo.
## default_state se usa al ejecutar la escena sola desde el editor (F6).

@export_enum("Intro", "Terminal", "Taxi", "Paragsha", "Negotiation", "Ending", "Credits") var default_state := 1


func _ready() -> void:
	GameFlow.level_loaded(default_state)
