extends Node
## Sonido del epílogo: cada final suena como lo que dice el locutor. "Ciudad apagada": «El tajo amaneció mudo, los camiones parados, y en la
## plaza solo se escucha la lluvia… y la rabia»: llueve, la multitud se oye (la rabia), no hay camiones, viento ni pájaros ni ciudad de fondo.
## Los demás finales no llevan lluvia. Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestDawnSound.tscn -- --sfx
## Código de salida: 0 = PASS, 1 = FAIL.


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	var report := {}
	for ending in ["END_APAGADA", "END_VERDADERO", "END_PAZFRIA", "END_ORGULLO"]:
		report[ending] = await _listen(ending)
		print("  ", ending, " ", report[ending])
	var apagada: Dictionary = report["END_APAGADA"]
	if apagada["mode"] != "out" or not apagada["rain"]:
		return _fail("Ciudad apagada: debía llover en la plaza (modo '%s')" % apagada["mode"])
	if apagada["rain_db"] < -8.0 or apagada["rain_db"] > 0.0:
		return _fail("Ciudad apagada: la lluvia debía oírse clara (%.1f dB)" % apagada["rain_db"])
	if not apagada["protest"] or apagada["protest_db"] < -20.0:
		return _fail("Ciudad apagada: la rabia de la multitud debía oírse (%.1f dB)" % apagada["protest_db"])
	for silent in ["wind", "trucks", "birds", "city"]:
		if apagada[silent]:
			return _fail("Ciudad apagada: «solo se escucha la lluvia y la rabia»: no debía sonar '%s'" % silent)
	for ending in ["END_VERDADERO", "END_PAZFRIA", "END_ORGULLO"]:
		if report[ending]["rain"]:
			return _fail("%s: no debía llover" % ending)
	if not report["END_VERDADERO"]["trucks"] or not report["END_VERDADERO"]["wind"]:
		return _fail("el amanecer del acuerdo conserva el viento y los camiones trabajando")
	print("PASS  epílogo: Ciudad apagada suena a lluvia y rabia (sin camiones, viento ni ciudad); los otros finales no cambian")
	get_tree().quit(0)


## Carga el epílogo de un final y devuelve qué suena a los 4 s.
func _listen(ending: String) -> Dictionary:
	ConsequenceManager.ending = ending
	GameFlow.state = GameFlow.State.ENDING
	var dawn: Node = (load("res://scenes/Dawn.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(dawn)
	get_tree().current_scene = dawn
	for i in 240:
		await get_tree().process_frame
	var info := {
		"mode": Sfx.rain_mode(), "rain": Sfx.loop_active("rain"), "rain_db": Sfx._rain_db,
		"protest": Sfx.loop_active("protest"), "protest_db": Sfx.protest_db(),
		"wind": Sfx.loop_active("dawn_wind"), "trucks": Sfx.loop_active("dawn_trucks"),
		"city": Sfx.loop_active("city"), "birds": Sfx.is_playing("bird_1") or Sfx.is_playing("bird_2"),
	}
	DialogueManager.stop_dialogue()
	dawn.free()
	GameFlow.state = GameFlow.State.ENDING
	var stage := Node.new()
	get_tree().root.add_child(stage)
	get_tree().current_scene = stage
	for i in 120:
		await get_tree().process_frame
	return info


func _fail(reason: String) -> void:
	print("FAIL  epílogo (sonido): ", reason)
	get_tree().quit(1)
