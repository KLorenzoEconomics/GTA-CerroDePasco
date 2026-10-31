extends Node
## Ajustes del jugador (OPCIONES): sensibilidad y cambio de botones se guardan, se aplican al InputMap y las teclas repetidas se intercambian.
## Usa un archivo aparte (user://test_settings.cfg): no toca los ajustes reales.
## Ejecutar:  Godot --headless --path . res://tests/TestSettings.tscn      Código de salida: 0 = PASS, 1 = FAIL.

const FILE := "user://test_settings.cfg"


func _ready() -> void:
	DirAccess.remove_absolute(FILE)
	GameSettings.use_file(FILE)
	await get_tree().process_frame
	GameSettings.apply_bindings()
	if GameSettings.key_of("run") != KEY_SHIFT or GameSettings.look_scale() != 1.0:
		return _fail("de fábrica Correr = Shift y sensibilidad 1.0")
	if not InputMap.action_has_event("move_forward", _key(KEY_UP)):
		return _fail("las flechas siguen valiendo para moverse con la tecla de fábrica")
	# cambiar una tecla
	GameSettings.rebind("run", KEY_R)
	if GameSettings.key_of("run") != KEY_R or not InputMap.action_has_event("run", _key(KEY_R)) or InputMap.action_has_event("run", _key(KEY_SHIFT)):
		return _fail("Correr debía pasar a R en el InputMap")
	# una tecla ya usada intercambia las dos acciones
	var swapped := GameSettings.rebind("interact", KEY_R)
	if swapped != "run" or GameSettings.key_of("run") != KEY_E or GameSettings.key_of("interact") != KEY_R:
		return _fail("repetir una tecla debía intercambiar las acciones (movió '%s')" % swapped)
	# ESPACIO es una sola acción para el juego: diálogo, salto, QTE y freno de mano
	GameSettings.rebind("advance", KEY_F)
	for action in ["advance", "jump", "qte_press", "handbrake"]:
		if not InputMap.action_has_event(action, _key(KEY_F)):
			return _fail("la acción %s debía seguir a la tecla de Acción" % action)
	if GameSettings.rebind("run", KEY_ESCAPE) != "" or GameSettings.key_of("run") != KEY_E:
		return _fail("Esc está reservada: no debía asignarse")
	# sensibilidad
	GameSettings.set_look_scale(1.7)
	GameSettings.set_drive_scale(99.0)
	if absf(GameSettings.look_scale() - 1.7) > 0.001 or GameSettings.drive_scale() != GameSettings.LOOK_MAX:
		return _fail("la sensibilidad debía guardarse y limitarse a %.2f" % GameSettings.LOOK_MAX)
	# se guardan en el archivo: otra lectura los recupera
	GameSettings.use_file(FILE)
	if GameSettings.key_of("interact") != KEY_R or GameSettings.key_of("advance") != KEY_F or absf(GameSettings.look_scale() - 1.7) > 0.001:
		return _fail("los ajustes debían quedar guardados en el archivo")
	# volumen: valores de fábrica, se limitan a 0-1, se guardan, se pasan a decibelios y mueven el bus general
	if GameSettings.audio_level("master") != 1.0 or GameSettings.audio_db("voice") != 0.0:
		return _fail("el volumen de fábrica debía ser 100 % (0 dB)")
	GameSettings.set_audio_level(0.5, "master")
	GameSettings.set_audio_level(2.0, "music")
	GameSettings.set_audio_level(0.0, "voice")
	if absf(GameSettings.audio_db("master") - linear_to_db(0.5)) > 0.01 or GameSettings.audio_level("music") != 1.0 or GameSettings.audio_db("voice") > -79.0:
		return _fail("los volúmenes debían pasar a decibelios y limitarse a 0-1")
	if absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.5)) > 0.01:
		return _fail("el volumen general debía mover el bus Master")
	GameSettings.use_file(FILE)
	if absf(GameSettings.audio_level("master") - 0.5) > 0.001 or GameSettings.audio_level("voice") != 0.0:
		return _fail("el volumen debía quedar guardado en el archivo")
	GameSettings.reset_audio()
	if GameSettings.audio_level("master") != 1.0 or absf(AudioServer.get_bus_volume_db(0)) > 0.01:
		return _fail("restablecer debía devolver el volumen de fábrica")
	# muestras de OPCIONES > AUDIO: al mover un deslizador suena una muestra, la voz sigue al deslizador y "general" las mezcla todas
	var panel := (load("res://scripts/ui/options_panel.gd") as GDScript).new() as Control
	panel.samples_enabled = true
	add_child(panel)
	await get_tree().process_frame
	panel.show_tab(2)
	GameSettings.set_audio_level(0.5, "voice")
	panel.play_sample("voice")
	var voice_players: Array = panel._samples.get("voice", [])
	if voice_players.size() != 1 or not (voice_players[0] as AudioStreamPlayer).playing:
		return _fail("mover VOCES debía hacer sonar una frase de muestra")
	if absf((voice_players[0] as AudioStreamPlayer).volume_db - linear_to_db(0.5)) > 0.01:
		return _fail("la muestra de voz debía sonar al nivel del deslizador (%.1f dB)" % (voice_players[0] as AudioStreamPlayer).volume_db)
	GameSettings.set_audio_level(0.25, "voice")
	panel.play_sample("voice")
	if absf((voice_players[0] as AudioStreamPlayer).volume_db - linear_to_db(0.25)) > 0.01:
		return _fail("la muestra de voz debía bajar mientras se arrastra")
	panel.play_sample("master")
	for layer: String in ["voice", "music", "effects"]:
		var players: Array = panel._samples.get(layer, [])
		if players.is_empty() or not (players[0] as AudioStreamPlayer).playing:
			return _fail("el volumen general debía mezclar la muestra de %s" % layer)
	panel.show_tab(0)
	if not panel._samples.is_empty():
		return _fail("al cambiar de pestaña las muestras debían soltarse")
	panel.queue_free()
	await get_tree().process_frame
	GameSettings.reset_audio()
	# restablecer
	GameSettings.reset_bindings()
	GameSettings.set_look_scale(1.0)
	GameSettings.set_drive_scale(1.0)
	if GameSettings.key_of("interact") != KEY_E or GameSettings.key_of("advance") != KEY_SPACE or not InputMap.action_has_event("advance", _key(KEY_SPACE)):
		return _fail("restablecer debía devolver las teclas de fábrica")
	DirAccess.remove_absolute(FILE)
	GameSettings.use_file(GameSettings.DEFAULT_PATH)
	GameSettings.apply_bindings()
	print("PASS  ajustes: teclas y sensibilidad se guardan, se aplican al InputMap, se intercambian y se restablecen")
	get_tree().quit(0)


func _key(keycode: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode as Key
	return event


func _fail(reason: String) -> void:
	print("FAIL  ajustes: ", reason)
	GameSettings.use_file(GameSettings.DEFAULT_PATH)
	get_tree().quit(1)
