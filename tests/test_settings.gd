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
