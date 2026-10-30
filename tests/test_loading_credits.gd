extends Node
## Pantallas de carga y créditos con las imágenes de assets/ui/ (aquí con carpetas de prueba en user://):
##  - la imagen de carga se elige por clave (taxi*, paragsha*, epilogue*), si no "default*", si no cualquiera;
##    las imágenes de una misma clave se alternan; sin imágenes (o sin carpeta) es negro con el título;
##  - solo TAXI, PARAGSHA y EPILOGUE llevan pantalla de carga (la intro y el terminal solo hacen fundido);
##  - los créditos pasan las imágenes en orden alfabético y luego muestran la tarjeta; ESPACIO mantenido los salta;
##    sin imágenes solo se ve la tarjeta. Al terminar el juego vuelve al menú.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestLoadingCredits.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const LOADING_DIR := "user://test_loading"
const CREDITS_DIR := "user://test_credits"
const EMPTY_DIR := "user://test_empty"
const RED := Color(1, 0, 0)
const GREEN := Color(0, 1, 0)
const BLUE := Color(0, 0, 1)
const WHITE := Color(1, 1, 1)

var _transitions: Array = []
var _finished: Array = []
var _sim_time := 0.0
var _done := false


func _ready() -> void:
	GameFlow.fade_seconds = 0.1
	GameFlow.loading_seconds = 0.4
	GameFlow.transition_started.connect(func(path: String, _s: int) -> void: _transitions.append(path))
	DialogueManager.node_finished.connect(func(id: String) -> void: _finished.append(id))
	# Así la prueba sobrevive a los cambios de escena de GameFlow (un nodo suelto hace de "escena actual").
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage

	# --- Qué niveles llevan pantalla de carga
	var states: Array = GameFlow.LOADING_STATES
	if not states.is_empty():
		return _fail("entre niveles (terminal -> taxi...) solo hay fundido a negro: la pantalla de carga es la del arranque (%s)" % [states])

	# --- El cartel de ubicación al llegar a la empresa
	if GameFlow.LOADING_TITLES.get(GameFlow.State.PARAGSHA, "") != "EMPRESA ADMINISTRADORA – CRÁTER S.A.A.":
		return _fail("el cartel de llegada debía decir 'EMPRESA ADMINISTRADORA – CRÁTER S.A.A.' (dice '%s')" % GameFlow.LOADING_TITLES.get(GameFlow.State.PARAGSHA, ""))
	if GameFlow.LOADING_TITLES.get(GameFlow.State.EPILOGUE, "") != "PASCO, 6:00 A.M.":
		return _fail("el cartel del epílogo debía seguir diciendo 'PASCO, 6:00 A.M.'")

	# --- Elegir la imagen de carga
	_make_images(LOADING_DIR, {"taxi.png": RED, "taxi_2.png": GREEN, "paragsha.png": BLUE, "default.png": WHITE})
	DirAccess.make_dir_recursive_absolute(EMPTY_DIR)
	GameFlow.loading_dir = LOADING_DIR
	GameFlow._loading_counter.clear()
	var picks := [GameFlow.State.TAXI, GameFlow.State.TAXI, GameFlow.State.TAXI, GameFlow.State.PARAGSHA, GameFlow.State.EPILOGUE]
	var expected := [RED, GREEN, RED, BLUE, WHITE]  # taxi se alterna; epilogue no tiene imagen propia: usa default
	for i in picks.size():
		var tex: Texture2D = GameFlow._pick_loading_image(picks[i])
		if tex == null or not tex.get_image().get_pixel(0, 0).is_equal_approx(expected[i]):
			return _fail("imagen de carga #%d: se esperaba %s" % [i, expected[i]])
	GameFlow.loading_dir = EMPTY_DIR
	if GameFlow._pick_loading_image(GameFlow.State.TAXI) != null:
		return _fail("con la carpeta vacía no debía haber imagen (pantalla negra con título)")
	GameFlow.loading_dir = "user://no_existe_esta_carpeta"
	if GameFlow._pick_loading_image(GameFlow.State.PARAGSHA) != null:
		return _fail("con la carpeta inexistente tampoco debía haber imagen ni errores")

	# --- Mostrar la pantalla de carga: con imagen, y sin imagen (título sobre negro)
	GameFlow.loading_dir = LOADING_DIR
	var image: Texture2D = GameFlow._pick_loading_image(GameFlow.State.PARAGSHA)
	GameFlow._show_loading(image, "PARAGSHA")  # corrutina: se deja correr
	await _wait(0.9)
	if not GameFlow._loading_image.visible or GameFlow._loading_image.texture != image or GameFlow._loading_image.modulate.a < 0.99:
		return _fail("la imagen de carga debía verse a pantalla completa")
	if GameFlow._loading_label.text != "":
		return _fail("con imagen no debía escribirse el título encima")
	await _wait(0.8)
	if GameFlow._loading_image.visible:
		return _fail("la imagen de carga debía ocultarse al terminar")
	GameFlow._show_loading(null, "PASCO, 6:00 A.M.")
	await _wait(0.9)
	if GameFlow._loading_image.visible or GameFlow._loading_label.text != "PASCO, 6:00 A.M." or GameFlow._loading_label.modulate.a < 0.99:
		return _fail("sin imagen debía verse el título sobre negro")
	await _wait(0.8)
	# el cartel de la empresa (hoja de estilo "Ubicación"): abajo a la derecha, alineado a la derecha, en una o dos líneas y dentro de la pantalla
	var company: String = GameFlow.LOADING_TITLES[GameFlow.State.PARAGSHA]
	GameFlow._show_loading(null, company)
	await _wait(0.9)
	var label: Label = GameFlow._loading_label
	var screen := Rect2(Vector2.ZERO, label.get_viewport_rect().size)
	if label.text != company or label.horizontal_alignment != HORIZONTAL_ALIGNMENT_RIGHT or label.get_line_count() > 2 			or not screen.encloses(label.get_global_rect()) or label.get_theme_font_size("font_size") >= 64:
		return _fail("el cartel largo debía quedar abajo a la derecha, en máximo dos líneas y dentro de la pantalla (líneas %d, rect %s)" % [label.get_line_count(), label.get_global_rect()])
	await _wait(0.8)

	# --- Créditos construidos en Godot (sin video): se aceleran los tiempos del nodo CREDITS para la prueba
	var spec: Dictionary = DialogueManager.nodes["CREDITS"]["credits"]
	spec["scrollSpeed"] = 12000.0  # (en headless el texto mide de más: el servidor de texto es de mentira)
	spec["castSeconds"] = 0.3
	spec["fade"] = 0.1
	spec["endCard"] = 0.4
	var credits: Node = GameFlow.get_node("Credits")
	credits.video_dir = EMPTY_DIR
	credits.end_card_path = "user://no_hay_cartela.png"
	if credits._find_video() != null:
		return _fail("sin .ogv en la carpeta no debía haber video de créditos")
	credits.video_dir = "res://assets/ui/menu"  # ahí vive menu_bg.ogv: sirve para comprobar que se detecta un video
	if credits._find_video() == null:
		return _fail("con un .ogv en la carpeta debía usarse como video de créditos")
	credits.video_dir = EMPTY_DIR
	_finished.clear()
	DialogueManager.play_node("CREDITS")
	await _wait(0.5)
	if not credits.visible or credits.mode != "built":
		return _fail("los créditos debían construirse en Godot cuando no hay video")
	if credits._content.get_child_count() < 10 or credits.cast_shown < 1:
		return _fail("debían verse el texto que sube y al menos un personaje del reparto (hijos %d, personajes %d)" % [credits._content.get_child_count(), credits.cast_shown])
	var name_first: String = credits._name_label.text
	await _wait(0.5)
	if credits._name_label.text == name_first or credits.cast_shown < 2:
		return _fail("las ilustraciones del reparto debían alternarse (sigue '%s')" % name_first)
	if credits._role_label.text == "":
		return _fail("cada ilustración debía llevar nombre y cargo")
	if not await _until(func() -> bool: return _finished.has("CREDITS"), 8.0):
		return _fail("los créditos no terminaron (y=%s h=%s clip=%s mode=%s scrolling=%s)" % [credits._content.position, credits._content.size, credits._clip.size, credits.mode, credits._scrolling])
	if credits.visible and credits._fader.color.a < 0.99:
		return _fail("los créditos no debían dejar ver la escena de abajo al cerrar: su capa debía quedar negra hasta ocultarse")
	if not await _until(func() -> bool: return not credits.visible, 3.0):
		return _fail("los créditos debían ocultarse después del fundido")
	if credits.end_card_kind != "title" or credits._end_title.text != "EQUILIBRIO ALCANZADO":
		return _fail("sin end_card.png debía cerrar con 'EQUILIBRIO ALCANZADO' (%s)" % credits.end_card_kind)
	if _transitions.back() != "res://scenes/MainMenu.tscn":
		return _fail("al terminar los créditos debía volver al menú (%s)" % [_transitions])
	await _idle()

	# --- Con cartela de imagen (assets/ui/end_card.png)
	_make_images("user://test_endcard", {"end_card.png": GREEN})
	credits.end_card_path = "user://test_endcard/end_card.png"
	_finished.clear()
	DialogueManager.play_node("CREDITS")
	if not await _until(func() -> bool: return _finished.has("CREDITS"), 8.0):
		return _fail("los créditos con cartela no terminaron")
	if credits.end_card_kind != "image":
		return _fail("con end_card.png debía mostrarse la imagen en lugar del título")
	await _idle()

	# --- Saltar los créditos manteniendo ESPACIO 1 s
	spec["scrollSpeed"] = 20.0
	spec["endCard"] = 5.0
	_finished.clear()
	DialogueManager.play_node("CREDITS")
	await _wait(0.5)
	if not GameFlow.is_cinematic():
		return _fail("los créditos debían poder saltarse")
	Input.action_press("advance")
	await _wait(1.3)
	Input.action_release("advance")
	if not _finished.has("CREDITS"):
		return _fail("mantener ESPACIO 1 s debía saltar los créditos")
	if credits.visible and credits._fader.color.a < 0.99:
		return _fail("al saltar los créditos asomó la escena de abajo: la capa debía quedar negra hasta el fundido de la transición")
	if not await _until(func() -> bool: return not credits.visible, 3.0):
		return _fail("los créditos saltados debían ocultarse después del fundido")
	await _idle()

	print("PASS  carga y créditos: imagen por clave con alternancia, negro con título sin imágenes, créditos con reparto y texto que sube, cartela, saltables y vuelta al menú")
	get_tree().quit(0)


func _make_images(dir: String, colors: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in colors:
		var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		image.fill(colors[file])
		image.save_png("%s/%s" % [dir, file])


func _idle() -> void:
	# espera a que termine la transición al menú que dispara el fin de los créditos
	await _until(func() -> bool: return not GameFlow._transitioning, 6.0)
	await _wait(0.2)


func _until(condition: Callable, timeout: float) -> bool:
	var waited := 0.0
	while not condition.call() and waited < timeout:
		await get_tree().process_frame
		waited += get_process_delta_time()
	return condition.call()


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 120.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	Input.action_release("advance")
	print("FAIL  carga y créditos: ", reason)
	get_tree().quit(1)
