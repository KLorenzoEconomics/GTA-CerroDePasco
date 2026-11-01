extends Node
## Menú de pausa (Esc en plena partida): pausa de verdad (árbol, escala de tiempo, temporizadores y efectos), se reanuda con Esc o REANUDAR
## devolviendo todo como estaba (incluida una escala de tiempo distinta de 1), y desde él se puede volver al menú principal o salir. No se abre
## en el menú principal, durante un fundido ni en los créditos.
## Ejecutar:  Godot --headless --path . res://tests/TestPause.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _fired := {"v": false}
var _transitions: Array[String] = []


func _ready() -> void:
	GameFlow.fade_seconds = 0.05
	GameFlow.loading_seconds = 0.1
	GameFlow.transition_started.connect(func(path: String, _s: int) -> void: _transitions.append(path))
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	GameFlow.state = GameFlow.State.TERMINAL
	var pause: CanvasLayer = GameFlow._pause_menu
	if pause == null:
		return _fail("GameFlow debía crear el menú de pausa")

	# 1. Esc en plena partida lo abre y pausa de verdad
	if not pause.can_open():
		return _fail("en plena partida se podía pausar")
	Engine.time_scale = 0.7  # (el "facto" de Nash baja la escala: al reanudar debe volver a 0.7)
	var voice := AudioStreamPlayer.new()  # una voz sonando (como la de un diálogo en curso)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var silence := PackedByteArray()  # `wav.data.resize()` agrandaría una copia: la "voz" duraría 2 bytes y terminaría antes de reanudar
	silence.resize(22050 * 4)
	wav.data = silence
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = 22050 * 2
	voice.stream = wav
	stage.add_child(voice)
	voice.play()
	await get_tree().process_frame
	_press_escape()
	await get_tree().process_frame
	if not voice.stream_paused:
		return _fail("con la pausa abierta lo que estaba sonando (la voz del diálogo) debía callarse")
	if not pause.is_open or not GameFlow.is_pause_menu_open() or not get_tree().paused or Engine.time_scale != 0.0:
		return _fail("Esc debía abrir la pausa, pausar el árbol y detener el tiempo (abierto %s, pausado %s, escala %s)" % [pause.is_open, get_tree().paused, Engine.time_scale])
	if Cheats._codes_enabled():
		return _fail("con la pausa abierta los códigos secretos no valen")
	# nada avanza: ni un temporizador de escena ni el reloj de la misión, ni un diálogo
	get_tree().create_timer(0.4).timeout.connect(func() -> void: _fired["v"] = true)
	var clock_before := MissionClock.clock_text()
	MissionClock.running = true
	for i in 90:
		await get_tree().process_frame
	if _fired["v"]:
		return _fail("un temporizador de escena avanzó con la pausa abierta")
	if MissionClock.clock_text() != clock_before:
		return _fail("el reloj de la misión avanzó con la pausa abierta")
	if pause.can_open():
		return _fail("con la pausa abierta no se abre otra")

	# 2. Esc de nuevo la cierra y todo vuelve como estaba
	_press_escape()
	await get_tree().process_frame
	if voice.stream_paused or not voice.playing:
		return _fail("al reanudar la voz debía seguir por donde iba")
	voice.queue_free()
	if pause.is_open or get_tree().paused or not is_equal_approx(Engine.time_scale, 0.7):
		return _fail("Esc debía reanudar y devolver la escala de tiempo (0.7, hay %s; pausado %s)" % [Engine.time_scale, get_tree().paused])
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.8).timeout
	if not _fired["v"]:
		return _fail("tras reanudar el temporizador debía seguir")

	# 3. REANUDAR (botón) y OPCIONES (panel con Esc para volver sin cerrar la pausa)
	pause.open()
	pause._buttons[0].pressed.emit()
	await get_tree().process_frame
	if pause.is_open or get_tree().paused:
		return _fail("REANUDAR debía cerrar la pausa")
	pause.open()
	pause._buttons[1].pressed.emit()
	await get_tree().process_frame
	if pause._options == null or not pause.is_open:
		return _fail("OPCIONES debía abrir el panel dentro de la pausa")
	pause._options.close()
	await get_tree().process_frame
	if pause._options != null or not pause.is_open or not pause._column.visible:
		return _fail("cerrar las opciones debía volver al menú de pausa")
	pause.close()

	# 4. MENÚ PRINCIPAL pide confirmación; NO deja todo igual y SÍ vuelve al menú con el tiempo normal
	pause.open()
	pause._buttons[2].pressed.emit()
	if pause.confirming != "menu" or pause._column.visible or not pause._confirm_box.visible:
		return _fail("MENÚ PRINCIPAL debía pedir confirmación")
	pause._confirm_box.get_node("No").pressed.emit()
	if pause.confirming != "" or not pause._column.visible or not pause.is_open:
		return _fail("NO debía volver al menú de pausa")
	pause._buttons[2].pressed.emit()
	_transitions.clear()
	GameFlow.qte_active = true  # (a mitad de una partida: nada de esto debe llegar a la siguiente)
	GameFlow.choice_walk = true
	GameFlow.focus_lock = true
	GameFlow.cinematic_lock = true
	GameFlow.set_vision_active(true)
	pause._confirm_box.get_node("Yes").pressed.emit()
	await get_tree().process_frame
	if GameFlow.qte_active or GameFlow.choice_walk or GameFlow.focus_lock or GameFlow.cinematic_lock or GameFlow.vision_active:
		return _fail("volver al menú debía soltar los bloqueos de la partida (qte %s, caminar al elegir %s, plano %s, cinemática %s, visión %s)" % [
			GameFlow.qte_active, GameFlow.choice_walk, GameFlow.focus_lock, GameFlow.cinematic_lock, GameFlow.vision_active])
	if pause.is_open or get_tree().paused or Engine.time_scale != 1.0:
		return _fail("SÍ debía cerrar la pausa con el tiempo normal (escala %s)" % Engine.time_scale)
	await get_tree().create_timer(0.5).timeout
	if not _transitions.any(func(p: String) -> bool: return p.ends_with("MainMenu.tscn")):
		return _fail("SÍ debía llevar al menú principal (%s)" % [_transitions])

	# 5. No se abre en el menú principal ni en los créditos ni en un fundido
	await get_tree().create_timer(1.2).timeout
	var menu_scene := get_tree().current_scene
	if menu_scene == null or not menu_scene.scene_file_path.ends_with("MainMenu.tscn"):
		return _fail("debía estar en el menú principal")
	if pause.can_open():
		return _fail("en el menú principal Esc no abre la pausa")
	GameFlow.state = GameFlow.State.CREDITS
	if pause.can_open():
		return _fail("en los créditos no se pausa")
	GameFlow.state = GameFlow.State.INTRO
	print("PASS  menú de pausa: Esc pausa el árbol, el tiempo y los efectos, reanuda devolviendo la escala, opciones, menú principal con confirmación; cerrado en el menú y los créditos")
	get_tree().quit(0)


func _press_escape() -> void:
	var press := InputEventKey.new()
	press.keycode = KEY_ESCAPE
	press.physical_keycode = KEY_ESCAPE
	press.pressed = true
	Input.parse_input_event(press)
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)


func _fail(reason: String) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	push_error("FAIL  menú de pausa: " + reason)
	print("FAIL  menú de pausa: ", reason)
	get_tree().quit(1)
