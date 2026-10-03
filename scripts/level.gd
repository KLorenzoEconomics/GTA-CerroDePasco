extends Node3D
## Base de los niveles: avisa a GameFlow que el nivel está listo.
## default_state se usa al ejecutar la escena sola desde el editor (F6).

@export_enum("Intro", "Terminal", "Taxi", "Paragsha", "Negotiation", "Ending", "Epilogue", "Credits") var default_state := 1
## Los niveles sin jugador (cinemáticas) ocultan el HUD.
@export var show_hud := true


func _ready() -> void:
	GameFlow.level_loaded(default_state, show_hud)
