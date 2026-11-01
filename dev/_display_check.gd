extends SceneTree
## Prueba de OPCIONES > PANTALLA con ventana de verdad (la suite va en headless y ahí no hay ventana que cambiar). Usa un archivo aparte: no toca los ajustes.
## Ejecutar:  Godot --path . --script res://dev/_display_check.gd
## Recorre cada modo y resolución y compara lo pedido con lo que quedó en el sistema: tamaño, modo, posición centrada y escala 3D del viewport.

const FILE := "user://display_check.cfg"

var _errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.remove_absolute(FILE)
	GameSettings.use_file(FILE)
	await _settle()
	var screen := DisplayServer.window_get_current_screen()
	print("monitor ", DisplayServer.screen_get_size(screen), "  zona útil ", DisplayServer.screen_get_usable_rect(screen))

	GameSettings.set_window_mode("windowed")
	await _settle()
	print("en ventana: ", GameSettings.resolutions())
	for size: Vector2i in GameSettings.resolutions():
		GameSettings.set_resolution(size)
		await _settle()
		_check_window(size)

	GameSettings.set_render_scale(0.75)
	for id: String in ["fullscreen", "exclusive"]:
		GameSettings.set_window_mode(id)
		await _settle()
		print(id, ": ", GameSettings.resolutions())
		for size: Vector2i in GameSettings.resolutions():
			GameSettings.set_resolution(size)
			await _settle()
			_check_full(id)

	# F11 de ida y vuelta: la ventana recupera su tamaño y lo guardado sigue a la pantalla
	GameSettings.set_window_mode("fullscreen")
	GameSettings.set_resolution(GameSettings.display_area(true))
	await _settle()
	GameSettings.toggle_fullscreen()
	await _settle()
	_check_window(GameSettings.resolution())
	GameSettings.toggle_fullscreen()
	await _settle()
	_check_full("fullscreen")

	DirAccess.remove_absolute(FILE)
	GameSettings.use_file(GameSettings.DEFAULT_PATH)
	print("PASS  pantalla" if _errors == 0 else "FAIL  pantalla: %d errores" % _errors)
	quit(0 if _errors == 0 else 1)


## Los cambios de ventana llegan al motor en los fotogramas siguientes.
func _settle() -> void:
	for i in 12:
		await process_frame


func _check_window(size: Vector2i) -> void:
	var real := DisplayServer.window_get_size()
	var pos := DisplayServer.window_get_position()
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var line := "ventana %s -> %s en %s, modo %d, 3D %.3f" % [size, real, pos, DisplayServer.window_get_mode(), root.scaling_3d_scale]
	var centered := absi(pos.x - (usable.position.x + (usable.size.x - size.x) / 2)) <= 2
	var title_visible := pos.y >= usable.position.y + GameSettings.TITLE_BAR_MARGIN  # la posición es la del contenido: la barra de título va encima
	_report(line, real == size and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and root.size == size and centered and title_visible)


func _check_full(id: String) -> void:
	var real := DisplayServer.window_get_size()
	var want_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if id == "fullscreen" else DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	var line := "%s %s -> ventana %s, modo %d, 3D %.3f (%s)" % [id, GameSettings.resolution(), real, DisplayServer.window_get_mode(), root.scaling_3d_scale, GameSettings.render_size()]
	var want_scale := GameSettings.render_scale() * float(GameSettings.resolution().y) / float(GameSettings.display_area().y)
	_report(line, real == GameSettings.display_area() and DisplayServer.window_get_mode() == want_mode and absf(root.scaling_3d_scale - want_scale) < 0.001)


func _report(line: String, ok: bool) -> void:
	print("  ok    " if ok else "  MAL   ", line)
	if not ok:
		_errors += 1
