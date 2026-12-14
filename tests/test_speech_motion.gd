extends Node
## Habla sin rig facial: mientras suena una línea la cabeza y el cuello del hablante se mueven con el volumen de la voz
## (CharacterModel.talk_motion), el retrato del subtítulo late (Subtitles) y la cámara de los diálogos usa planos medios.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestSpeechMotion.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	ConsequenceManager.reset()
	await get_tree().process_frame
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(level)
	await get_tree().process_frame
	get_tree().current_scene = level
	await _wait(0.5)
	DialogueManager.stop_dialogue()

	var valdivia: Node3D = level.get_node("Sala/Valdivia")
	valdivia.visible = true
	var model := valdivia.find_children("*", "CharacterModel", true, false)[0] as CharacterModel
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var head := -1
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).to_lower().ends_with("head"):
			head = i
	if head < 0:
		return _fail("el modelo de Valdivia no tiene hueso de cabeza")
	if model.talk_motion != 0.0:
		return _fail("en reposo la cabeza no debía moverse (%.3f)" % model.talk_motion)

	# habla Valdivia: SALA_01 abre con una línea suya
	DialogueManager.play_node("SALA_01")
	var peak := 0.0
	var max_swing := 0.0
	var ear_gap := INF
	var left_hand := skeleton.find_bone("mixamorig_LeftHand")
	var seen_pulse := false
	var t := 0.0
	while t < 2.5:
		await get_tree().process_frame
		t += get_process_delta_time()
		peak = maxf(peak, model.talk_motion)
		if model._animated.has(head):  # lo que se añade a la pose animada, no lo que ya hace la animación
			max_swing = maxf(max_swing, (model._animated[head] as Quaternion).angle_to(model._written[head]))
		if t > 1.0:  # al teléfono la muñeca está junto a la oreja (la animación la dejaba detrás de la cabeza)
			var from_hand := skeleton.global_transform * skeleton.get_bone_global_pose(left_hand).origin
			ear_gap = minf(ear_gap, from_hand.distance_to(skeleton.global_transform * skeleton.get_bone_global_pose(head).origin))
		var frame := GameFlow.get_node("Subtitles").get_node("%PortraitFrame") as Control
		if frame.scale.x > 1.01:
			seen_pulse = true
	if peak < 0.1:
		return _fail("mientras habla la cabeza debía moverse con la voz (movimiento máximo %.3f)" % peak)
	if max_swing < 0.01 or max_swing > 0.3:
		return _fail("el giro de la cabeza debía ser sutil (máx %.3f rad)" % max_swing)
	if ear_gap > 0.25:
		return _fail("al teléfono la mano de Valdivia debía estar junto a la cabeza (a %.2f m)" % ear_gap)
	if not seen_pulse:
		return _fail("el retrato del subtítulo debía latir con la voz")

	DialogueManager.stop_dialogue()
	await _wait(1.5)
	if model.talk_motion > 0.02:
		return _fail("al callar la cabeza debía volver a su sitio (%.3f)" % model.talk_motion)
	print("PASS  habla sin rig facial: la cabeza se mueve con la voz (hasta %.3f, giro máx %.3f rad), el retrato late y vuelve a reposo" % [peak, max_swing])
	_done = true
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _fail(message: String) -> void:
	if _done:
		return
	_done = true
	printerr("FAIL  " + message)
	get_tree().quit(1)
