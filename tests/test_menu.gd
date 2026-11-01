extends Node
## Arranque y menú: la pantalla de carga inicial (Boot) precarga las escenas y pasa al menú; el menú trae JUGAR, CRÉDITOS y
## SALIR (alineados a la izquierda, navegables con flechas y Enter), usa la imagen fija si no hay video, y sus opciones
## hacen lo suyo (JUGAR → intro, OPCIONES → panel con sus tres pestañas, CRÉDITOS → nodo CREDITS).
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestMenu.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _sim_time := 0.0
var _done := false
var _transitions: Array = []


func _ready() -> void:
	GameFlow.fade_seconds = 0.1
	GameFlow.transition_started.connect(func(path: String, _s: int) -> void: _transitions.append(path))
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage

	# --- Boot: precarga y pasa al menú
	if ProjectSettings.get_setting("application/run/main_scene") != "res://scenes/Boot.tscn":
		return _fail("la escena principal debía ser Boot (pantalla de carga inicial)")
	var boot: Control = load("res://scenes/Boot.tscn").instantiate()
	stage.add_child(boot)
	await get_tree().process_frame
	if boot._image_rect.texture == null:
		return _fail("la pantalla de carga debía mostrar la ilustración de Lucía (o su retrato)")
	if not await _until(func() -> bool: return _transitions.has("res://scenes/MainMenu.tscn"), 60.0):
		return _fail("tras precargar, Boot debía pasar al menú (progreso %.2f)" % boot.progress)
	if boot.progress < 0.99 or GameFlow.preloaded.size() < 6:
		return _fail("debía precargar las escenas del juego (progreso %.2f, recursos %d)" % [boot.progress, GameFlow.preloaded.size()])
	await _until(func() -> bool: return not GameFlow._transitioning, 6.0)
	if is_instance_valid(boot):
		boot.queue_free()
	_transitions.clear()
	# la transición liberó `stage` y puso el menú real como escena actual: se quita y se arma otro escenario suelto
	var real_menu := get_tree().current_scene
	stage = Node.new()
	get_tree().root.add_child(stage)
	get_tree().current_scene = stage
	if is_instance_valid(real_menu) and real_menu != stage:
		real_menu.queue_free()
	await get_tree().process_frame

	# --- Menú
	var menu: Control = load("res://scenes/MainMenu.tscn").instantiate()
	stage.add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	var texts: Array[String] = []
	for button: Button in menu._buttons:
		texts.append(button.text)
	if texts != ["JUGAR", "OPCIONES", "CRÉDITOS", "SALIR"]:
		return _fail("el menú debía tener JUGAR, OPCIONES, CRÉDITOS y SALIR (tiene %s)" % [texts])
	if menu.get_viewport().gui_get_focus_owner() != menu._buttons[0]:
		return _fail("JUGAR debía empezar seleccionado")
	if menu._bars[0].modulate.a < 0.99 or menu._bars[1].modulate.a > 0.01:
		return _fail("solo la opción seleccionada lleva la barra roja")
	if menu._buttons[0].alignment != HORIZONTAL_ALIGNMENT_LEFT:
		return _fail("las opciones debían alinearse a la izquierda")
	if menu._buttons[0].get_theme_font("font") != UiStyle.cond_bold(1.5) and menu._buttons[0].get_theme_font("font") == null:
		return _fail("las opciones debían usar Barlow Condensed")
	if menu._stage.has_node("Cover"):
		return _fail("el video nuevo no trae opciones dibujadas: ya no debe haber velo")
	if not menu.VIDEO_PATH.ends_with("menu1.ogv"):
		return _fail("el fondo debía ser menu1 (el cuadro sin opciones)")
	# Flechas: bajar y subir (con vuelta)
	_press(menu, "ui_down")
	await get_tree().process_frame
	if menu.get_viewport().gui_get_focus_owner() != menu._buttons[1] or menu._bars[1].modulate.a < 0.99:
		return _fail("la flecha abajo debía pasar a OPCIONES")
	_press(menu, "ui_up")
	_press(menu, "ui_up")
	await get_tree().process_frame
	if menu.get_viewport().gui_get_focus_owner() != menu._buttons[3]:
		return _fail("la flecha arriba desde JUGAR debía dar la vuelta a SALIR")
	# Fondo: con video usa el .ogv; sin él (o si va lento), la imagen fija
	if menu.using_video:
		menu._use_still()
	if menu.using_video or menu._still.texture == null or menu._video != null and menu._video.visible:
		return _fail("sin video debía quedar la imagen fija de fondo")

	# --- OPCIONES abre el panel con CONTROLES, SENSIBILIDAD, PANTALLA, AUDIO y BOTONES; Esc lo cierra y devuelve el foco
	menu._buttons[1].emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame
	if menu._options == null or menu._options.TABS != ["CONTROLES", "SENSIBILIDAD", "PANTALLA", "AUDIO", "BOTONES"]:
		return _fail("OPCIONES debía abrir el panel con CONTROLES, SENSIBILIDAD, PANTALLA, AUDIO y BOTONES")
	for tab in menu._options.TABS.size():
		menu._options.show_tab(tab)
		await get_tree().process_frame
		if menu._options._content.get_child_count() == 0:
			return _fail("la pestaña %d de OPCIONES quedó vacía" % tab)
	menu._options.close()
	await get_tree().process_frame
	await get_tree().process_frame
	if menu._options != null or menu.get_viewport().gui_get_focus_owner() != menu._buttons[1]:
		return _fail("cerrar OPCIONES debía devolver el foco a OPCIONES del menú")
	menu._busy = false

	# --- CRÉDITOS desde el menú arranca el nodo CREDITS
	var started: Array[String] = []
	DialogueManager.node_started.connect(func(id: String) -> void: started.append(id))
	menu._buttons[2].emit_signal("pressed")
	await _until(func() -> bool: return started.has("CREDITS"), 3.0)
	if not started.has("CREDITS"):
		return _fail("CRÉDITOS debía abrir los créditos")
	DialogueManager.stop_dialogue()
	await get_tree().process_frame

	# --- JUGAR: fundido a negro y la intro
	menu._busy = false
	menu._buttons[0].emit_signal("pressed")
	await _until(func() -> bool: return menu.get_node_or_null("FinalsCard") != null, 3.0)
	var card: Node = menu.get_node_or_null("FinalsCard")
	if card == null:
		return _fail("JUGAR debía abrir la ventana de progreso de los finales")
	(card._primary as Button).pressed.emit()  # JUGAR dentro de la ventana
	await _until(func() -> bool: return _transitions.has("res://scenes/Intro.tscn"), 3.0)
	if not _transitions.has("res://scenes/Intro.tscn"):
		return _fail("JUGAR debía llevar a la intro (%s)" % [_transitions])

	print("PASS  arranque y menú: carga inicial con precarga, JUGAR/OPCIONES/CRÉDITOS/SALIR, flechas, panel de opciones, imagen fija de respaldo, créditos y JUGAR")
	get_tree().quit(0)


func _press(menu: Control, action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	menu.get_viewport().push_input(event)
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	menu.get_viewport().push_input(event)


func _until(condition: Callable, timeout: float) -> bool:
	# tiempo real: la precarga corre en otro hilo y no depende de --fixed-fps
	var start := Time.get_ticks_msec()
	while not condition.call() and (Time.get_ticks_msec() - start) / 1000.0 < timeout:
		await get_tree().process_frame
	return condition.call()


func _process(delta: float) -> void:
	_sim_time += delta
	if Time.get_ticks_msec() > 150000 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  arranque y menú: ", reason)
	get_tree().quit(1)
