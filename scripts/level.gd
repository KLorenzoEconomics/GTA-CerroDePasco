extends Node3D
## Base de los niveles: avisa a GameFlow que el nivel está listo.
## default_state se usa al ejecutar la escena sola desde el editor (F6).

@export_enum("Intro", "Terminal", "Taxi", "Paragsha", "Negotiation", "Ending", "Epilogue", "Credits", "Race") var default_state := 1
## Los niveles sin jugador (cinemáticas) ocultan el HUD.
@export var show_hud := true


func _ready() -> void:
	_strip_lamp_boxes()
	VehicleLights.dress_all(self)
	GameFlow.level_loaded(default_state, show_hud)


## Los faros y las luces traseras de los autos eran cajitas blancas y rojas pegadas por fuera (`_lamp_pairs` de dev/build_scenes.gd) que
## no coincidían con las mallas de Meshy y quedaban flotando delante y detrás de cada auto. Los modelos ya traen sus luces en la textura y
## el haz de luz lo da el `SpotLight3D`; las cajitas se quitan al cargar (las motos de la garita y demás luces propias no se tocan).
func _strip_lamp_boxes() -> void:
	for node in find_children("*", "Node3D", true, false):
		var lamp_name := String(node.name)
		if lamp_name.begins_with("Headlight") and not lamp_name.begins_with("Headlights") or lamp_name.begins_with("Taillight"):
			node.queue_free()
