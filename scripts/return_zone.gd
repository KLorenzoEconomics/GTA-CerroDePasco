extends Area3D
## Zona prohibida del terminal: si Nash se mete (siguiendo de largo por la avenida, cruzando al otro lado), el nivel lo regresa donde
## está Don Wilmer, que le grita que así no llegará a la reunión (`terminal_level.send_back`). Mira cada 0.3 s quién hay adentro
## (no solo al entrar), así vuelve a funcionar aunque Nash esté dentro cuando termina un diálogo o la llegada.

## "avenue": lo regresa junto a Wilmer; "passage": lo regresa a la boca del pasaje del mercado (norte), de cara al patio.
@export var kind := "avenue"

var _timer := Timer.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # el jugador vive en la capa 2
	_timer.wait_time = 0.3
	_timer.autostart = true
	_timer.timeout.connect(_check)
	add_child(_timer)


func _check() -> void:
	for body: Node3D in get_overlapping_bodies():
		if body.is_in_group("player"):
			var level := get_parent()
			if level.has_method("send_back"):
				level.send_back(kind)
			return
