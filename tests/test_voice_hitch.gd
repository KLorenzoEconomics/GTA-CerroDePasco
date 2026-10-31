extends Node
## Un tirón del juego (cargar una escena grande justo cuando empieza el locutor del epílogo) gastaba el temporizador de la línea de golpe y la voz se
## cortaba a la mitad. Ahora, si el tiempo de la línea se cumple con la voz aún sonando, se espera a que la voz termine.
## Ejecutar (con voces, en tiempo real):  Godot --headless --path . res://tests/TestVoiceHitch.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _ended: Array[float] = []
var _t0 := 0.0


func _ready() -> void:
	await get_tree().process_frame
	if not DialogueManager.voice_enabled:
		print("PASS  (sin voces: nada que comprobar)")
		get_tree().quit(0)
		return
	DialogueManager.wait_for_voice = true  # (en headless la guardia viene apagada: las pruebas simulan el tiempo más rápido que el audio)
	DialogueManager.line_ended.connect(func(_s: String) -> void: _ended.append(float(Time.get_ticks_msec() - _t0) / 1000.0))
	_t0 = Time.get_ticks_msec()
	DialogueManager.play_node("PASCO_APAGADA")  # LOCUTOR, 3 s de voz
	await get_tree().create_timer(0.4).timeout
	var voice: AudioStreamPlayer = DialogueManager._voice
	if not voice.playing or voice.stream == null:
		return _fail("la voz del locutor debía estar sonando")
	var length := voice.stream.get_length()
	# el tirón: el temporizador de la línea se cumple con la voz a medias
	DialogueManager._line_timer.timeout.emit()
	await get_tree().create_timer(0.5).timeout
	if not _ended.is_empty() or not voice.playing:
		return _fail("con la voz sonando la línea no debía terminar antes de tiempo (terminó a los %s s, la voz dura %.2f s)" % [_ended, length])
	# y termina cuando la voz termina (no mucho después)
	var waited := 0.0
	while _ended.is_empty() and waited < length + 2.0:
		await get_tree().create_timer(0.05).timeout
		waited += 0.05
	if _ended.is_empty():
		return _fail("la línea debía terminar al acabar la voz")
	if _ended[0] < length - 0.15 or _ended[0] > length + 0.7:
		return _fail("la línea debía terminar con la voz (%.2f s; la voz dura %.2f s)" % [_ended[0], length])
	DialogueManager.stop_dialogue()
	print("PASS  voz del locutor: un tirón no la corta (la línea termina a los %.2f s, la voz dura %.2f s)" % [_ended[0], length])
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("FAIL  " + reason)
	print("FAIL  " + reason)
	get_tree().quit(1)
