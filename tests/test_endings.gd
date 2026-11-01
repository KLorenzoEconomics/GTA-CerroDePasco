extends Node
## Epílogo "PASCO, 6:00 A.M.": cada uno de los 4 finales tiene su cinemática y su portada de periódico,
## y después viene "¿VALIÓ LA PENA?" y los créditos.
## Ejecutar:  Godot --headless --path . res://tests/TestEndings.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const ENDINGS := ["END_VERDADERO", "END_PAZFRIA", "END_APAGADA", "END_ORGULLO"]

var _started: Array = []
var _zoom_paths: Array = []
var _credits := false
var _dawn_scene := load("res://scenes/Dawn.tscn") as PackedScene  # viva toda la prueba, como en GameFlow.preloaded: un Environment compartido se notaría


func _ready() -> void:
	DialogueManager.speed_scale = 50.0
	GameFlow.loading_seconds = 100.0
	DialogueManager.node_started.connect(func(id: String) -> void:
		_started.append(id)
		if id == "CREDITS":
			_credits = true)
	DialogueManager.zoom_requested.connect(func(path: String, _c: String, _id: String) -> void: _zoom_paths.append(path))

	var looks_seen: Array = []
	var worth: Node = GameFlow.get_node("WorthIt")
	var zoom: Node = GameFlow.get_node("ZoomView")
	for ending in ENDINGS:
		_started.clear()
		_zoom_paths.clear()
		_credits = false
		ConsequenceManager.ending = ending
		var dawn: Node = _dawn_scene.instantiate()
		add_child(dawn)
		var fog: float = (dawn.get_node("WorldEnvironment") as WorldEnvironment).environment.fog_density
		var fog_wanted: float = dawn.STRIKE_FOG if ending == "END_APAGADA" else 0.0065
		if not is_equal_approx(fog, fog_wanted):
			return _fail("%s: la niebla debía ser %.4f y es %.4f (¿heredada del final anterior?)" % [ending, fog_wanted, fog])

		var suffix: String = ending.trim_prefix("END_")
		var worth_checked := false
		var zoom_checked := false
		var waited := 0.0
		while not _credits and waited < 20.0:
			await get_tree().process_frame  # cada fotograma: a velocidad ×50 algunas pantallas duran menos de 0.1 s
			waited += get_process_delta_time()
			if "VALIO_LA_PENA" in _started and not worth_checked and worth.visible:
				worth_checked = true
				var grid: GridContainer = worth.get_node("%WorthGrid")
				# (las celdas de la vez anterior pueden seguir en el árbol, ya marcadas para borrarse, hasta el fin del fotograma)
				var cells: Array = grid.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
				if cells.size() != 20:
					return _fail("%s: la tabla debía tener 20 celdas y tiene %d" % [ending, cells.size()])
				var mine := 0
				for cell: Label in cells:
					if cell.text.begins_with("▶ "):
						mine += 1
				if mine != 1:
					return _fail("%s: debía resaltarse exactamente tu final (resaltados: %d)" % [ending, mine])
			if _zoom_paths.size() > 0 and not zoom_checked and zoom.visible:
				zoom_checked = true
				if zoom.get_node("%ZoomTexture").texture == null:
					return _fail("%s: la portada del periódico no cargó" % ending)
		if not _credits:
			return _fail("%s: no llegó a los créditos; nodos: %s" % [ending, _started])
		if _started.slice(0, 3) != ["PASCO_" + suffix, "VALIO_LA_PENA", "CREDITS"]:
			return _fail("%s: orden de nodos inesperado: %s" % [ending, _started])
		if _zoom_paths != ["res://assets/newspapers/FRONT_%s.png" % ending]:
			return _fail("%s: portada incorrecta: %s" % [ending, _zoom_paths])
		if not worth_checked or not zoom_checked:
			return _fail("%s: no se vio la portada (%s) o '¿VALIÓ LA PENA?' (%s)" % [ending, zoom_checked, worth_checked])
		looks_seen.append("%s/%s/%s" % [dawn.look["lamps"], dawn.look["crowd"], dawn.look["sky"]])
		DialogueManager.stop_dialogue()
		dawn.queue_free()
		await get_tree().process_frame

	var distinct := {}
	for look in looks_seen:
		distinct[look] = true
	if distinct.size() != 4:
		return _fail("las 4 cinemáticas debían ser distintas: %s" % [looks_seen])
	print("PASS  epílogos: 4 cinemáticas distintas con su portada, '¿VALIÓ LA PENA?' y créditos")
	get_tree().quit(0)


func _fail(reason: String) -> void:
	print("FAIL  epílogos: ", reason)
	get_tree().quit(1)
