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
	# radio y comentarios: de fábrica suenan, se pueden apagar, se guardan y solo callan las radios
	if not GameSettings.radio_enabled() or not GameSettings.chatter_enabled():
		return _fail("de fábrica la radio y los comentarios al manejar debían estar activados")
	GameSettings.set_radio_enabled(false)
	GameSettings.set_chatter_enabled(false)
	var radio_bus := AudioServer.get_bus_index(GameSettings.RADIO_BUS)
	var music_bus := AudioServer.get_bus_index(GameSettings.MUSIC_BUS)
	if radio_bus == -1 or not AudioServer.is_bus_mute(radio_bus):
		return _fail("sin radio el bus de radio debía quedar silenciado")
	if music_bus == -1 or AudioServer.is_bus_mute(music_bus):
		return _fail("apagar la radio no debía callar la música de la historia")
	if GameSettings.RADIO_BUSES.has("IntroMusic"):
		return _fail("la opción de la radio no debía tocar la música de la intro")
	GameSettings.use_file(FILE)
	if GameSettings.radio_enabled() or GameSettings.chatter_enabled():
		return _fail("la radio y los comentarios apagados debían quedar guardados")
	var radio := TaxiRadio.new()
	add_child(radio)
	radio.step(1)
	if radio.touched or radio.station != -1:
		return _fail("con la radio desactivada la rueda del ratón no debía cambiar de estación")
	radio.queue_free()
	GameSettings.set_radio_enabled(true)
	if AudioServer.is_bus_mute(radio_bus):
		return _fail("al volver a activar la radio su bus debía sonar")
	GameSettings.set_chatter_enabled(false)
	GameSettings.reset_audio()
	if not GameSettings.radio_enabled() or not GameSettings.chatter_enabled():
		return _fail("restablecer debía reactivar la radio y los comentarios")
	# lo que se apaga en VUELTA AL TAJO vale solo allí, y sobrevive a volver a abrir el juego
	GameSettings.set_race_scope(true)
	GameSettings.set_radio_enabled(false)
	GameSettings.set_chatter_enabled(false)
	if not AudioServer.is_bus_mute(radio_bus):
		return _fail("en la carrera, apagar la radio debía callarla")
	GameSettings.set_race_scope(false)
	if not GameSettings.radio_enabled() or not GameSettings.chatter_enabled() or AudioServer.is_bus_mute(radio_bus):
		return _fail("lo apagado en la carrera no debía tocar la radio ni los comentarios de la historia")
	GameSettings.use_file(FILE)
	GameSettings.set_race_scope(true)
	if GameSettings.radio_enabled() or GameSettings.chatter_enabled():
		return _fail("la carrera debía recordar sus interruptores")
	GameSettings.set_race_scope(false)
	GameSettings.reset_audio()
	# un archivo de cuando compartían interruptores: la historia vuelve a sonar y lo apagado queda para la carrera
	var old_file := ConfigFile.new()
	old_file.set_value("audio", "radio", false)
	old_file.set_value("audio", "chatter", false)
	old_file.save(FILE)
	GameSettings.use_file(FILE)
	if not GameSettings.radio_enabled() or not GameSettings.chatter_enabled():
		return _fail("un archivo viejo no debía dejar sin radio a la historia")
	GameSettings.set_race_scope(true)
	var race_off := not GameSettings.radio_enabled() and not GameSettings.chatter_enabled()
	GameSettings.set_race_scope(false)
	if not race_off:
		return _fail("lo apagado en un archivo viejo debía quedar para la carrera")
	GameSettings.reset_audio()
	# muestras de OPCIONES > AUDIO: al mover un deslizador suena una muestra, la voz sigue al deslizador y "general" las mezcla todas
	var panel := (load("res://scripts/ui/options_panel.gd") as GDScript).new() as Control
	panel.samples_enabled = true
	add_child(panel)
	await get_tree().process_frame
	panel.show_tab(panel.TABS.find("AUDIO"))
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
	# pantalla: de fábrica, pantalla completa a la resolución nativa y la escala 3D de project.godot (el juego se ve igual que antes de existir la opción)
	if GameSettings.window_mode() != "fullscreen" or GameSettings.resolution() != Vector2i(1920, 1080):
		return _fail("de fábrica debía ser pantalla completa a la resolución nativa")
	if absf(GameSettings.scale_3d() - float(ProjectSettings.get_setting("rendering/scaling_3d/scale"))) > 0.001:
		return _fail("de fábrica la escala 3D debía ser la de project.godot (%.2f)" % GameSettings.scale_3d())
	# en un monitor de 1366×768 no aparece lo que no cabe; un monitor raro suma su nativa en orden; en ventana no se suma
	var laptop := GameSettings.fit_resolutions(Vector2i(1366, 768), true)
	if laptop != ([Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1366, 768)] as Array[Vector2i]):
		return _fail("la lista debía recortarse al monitor: %s" % str(laptop))
	var wide := GameSettings.fit_resolutions(Vector2i(2560, 1080), true)
	if wide.back() != Vector2i(2560, 1080) or wide[wide.size() - 2] != Vector2i(1920, 1080):
		return _fail("la nativa de un monitor ancho debía sumarse en orden: %s" % str(wide))
	if GameSettings.fit_resolutions(Vector2i(1920, 1000), false).back() != Vector2i(1600, 900):
		return _fail("en ventana solo debían quedar las que caben bajo la barra de título")
	if GameSettings.fit_resolutions(Vector2i(800, 600), true).back() != Vector2i(800, 600) or GameSettings.fit_resolutions(Vector2i(800, 600), false) != ([Vector2i(960, 540)] as Array[Vector2i]):
		return _fail("un monitor muy chico debía quedar con su nativa, o con la mínima en ventana")
	# en pantalla completa una resolución menor dibuja el 3D más chico sobre el monitor entero, y la escala se multiplica
	GameSettings.set_resolution(Vector2i(1280, 720))
	GameSettings.set_render_scale(1.0)
	if absf(GameSettings.scale_3d() - 720.0 / 1080.0) > 0.001 or GameSettings.render_size() != Vector2i(1280, 720):
		return _fail("1280×720 al 100 %% debía dibujar el 3D a 1280×720 (%s)" % str(GameSettings.render_size()))
	GameSettings.set_render_scale(0.5)
	if GameSettings.render_size() != Vector2i(640, 360):
		return _fail("la escala 3D debía multiplicarse sobre la resolución (%s)" % str(GameSettings.render_size()))
	GameSettings.set_render_scale(0.1)
	if GameSettings.render_scale() != GameSettings.RENDER_SCALE_MIN:
		return _fail("la escala 3D debía limitarse a %.2f" % GameSettings.RENDER_SCALE_MIN)
	GameSettings.set_render_scale(1.0)
	# cada modo recuerda su resolución; la de la ventana es el tamaño de la ventana, no toca la escala; F11 no hace nada sin ventana que cambiar
	GameSettings.set_window_mode("windowed")
	if GameSettings.is_fullscreen() or GameSettings.resolution() != GameSettings.WINDOWED_DEFAULT or GameSettings.scale_3d() != 1.0:
		return _fail("en ventana debía usarse el tamaño de ventana de fábrica, sin reducir el 3D")
	GameSettings.set_resolution(Vector2i(1600, 900))
	GameSettings.set_window_mode("exclusive")
	if GameSettings.resolution() != Vector2i(1280, 720) or not GameSettings.is_fullscreen():
		return _fail("volver a pantalla completa debía recuperar su resolución")
	GameSettings.toggle_fullscreen()
	if GameSettings.window_mode() != "exclusive":
		return _fail("F11 no debía cambiar nada sin una ventana que cambiar")
	# la nativa se guarda como "la del monitor" (sigue valiendo con otro monitor); lo demás queda en el archivo
	GameSettings.set_resolution(Vector2i(1920, 1080))
	GameSettings.set_window_mode("windowed")
	GameSettings.use_file(FILE)
	if GameSettings.window_mode() != "windowed" or GameSettings.resolution() != Vector2i(1600, 900) or GameSettings.render_scale() != 1.0:
		return _fail("el modo, la resolución y la escala 3D debían quedar guardados en el archivo")
	# una resolución guardada que ya no cabe (otro monitor) cae a la mayor de la lista
	var stale := ConfigFile.new()
	stale.load(FILE)
	stale.set_value("display", "res_window", Vector2i(7680, 4320))
	stale.set_value("display", "mode", "inventado")
	stale.save(FILE)
	GameSettings.use_file(FILE)
	if GameSettings.window_mode() != "fullscreen" or GameSettings.resolution() != Vector2i(1920, 1080):
		return _fail("un modo desconocido debía volver al de fábrica")
	GameSettings.set_window_mode("windowed")
	if GameSettings.resolution() != GameSettings.resolutions().back():
		return _fail("una resolución que ya no cabe debía caer a la mayor de la lista")
	# la pestaña muestra lo vigente; elegir en la lista lo aplica y restablecer vuelve a la fábrica
	panel = (load("res://scripts/ui/options_panel.gd") as GDScript).new() as Control
	add_child(panel)
	await get_tree().process_frame
	panel.show_tab(panel.TABS.find("PANTALLA"))
	var mode_row: OptionButton = panel._mode_option
	var res_row: OptionButton = panel._resolution_option
	if mode_row == null or mode_row.get_item_text(mode_row.selected) != "Ventana" or not mode_row.disabled:
		return _fail("PANTALLA debía mostrar el modo vigente (y bloquearlo sin ventana)")
	panel._on_resolution_chosen(0)
	if GameSettings.resolution() != GameSettings.resolutions()[0] or res_row.selected != 0:
		return _fail("elegir en la lista debía aplicar la resolución")
	panel._on_mode_chosen(0)
	if mode_row.selected != 0 or res_row.get_item_text(res_row.selected) != "1920 × 1080  (nativa)":
		return _fail("cambiar de modo debía refrescar la lista (%s)" % res_row.get_item_text(res_row.selected))
	panel.get_node("Panel").find_child("ResetDisplay", true, false).emit_signal("pressed")
	if GameSettings.window_mode() != "fullscreen" or absf(GameSettings.render_scale() - GameSettings.default_render_scale()) > 0.001:
		return _fail("restablecer debía volver a los valores de fábrica")
	panel.queue_free()
	await get_tree().process_frame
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
