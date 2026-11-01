extends Node
## Flujo de la misión: INTRO -> TERMINAL -> TAXI -> PARAGSHA -> NEGOTIATION -> ENDING -> EPILOGUE -> CREDITS.
## Sobrevive a los cambios de escena. Mantiene objetivo, prompt, bloqueos del jugador, mapa de input,
## las cinemáticas saltables (ESPACIO mantenido 1 s) y las transiciones con pantalla de carga.

const AssetFolder := preload("res://scripts/asset_folder.gd")
const RaceSave := preload("res://scripts/race/race_save.gd")
const LuciaLook := preload("res://scripts/lucia_look.gd")

## RACE (minijuego VUELTA AL TAJO, scripts/race/) va al final para no mover los valores de los demás estados.
enum State { INTRO, TERMINAL, TAXI, PARAGSHA, NEGOTIATION, ENDING, EPILOGUE, CREDITS, RACE }

signal state_changed(new_state: int, old_state: int)
signal objective_changed(text: String)
signal prompt_changed(is_shown: bool, text: String)
signal transition_started(scene_path: String, target_state: int)
signal vision_changed(active: bool)
## Avance (0-1) del ESPACIO mantenido durante una cinemática; 0 = no se está manteniendo. Lo dibuja SkipIndicator.
signal skip_progress(progress: float)
signal cinematic_changed(active: bool)

const MAIN_MENU := "res://scenes/MainMenu.tscn"
## Escena donde vive cada estado. CREDITS se queda donde esté.
const STATE_SCENES := {
	State.INTRO: "res://scenes/Intro.tscn",
	State.TERMINAL: "res://scenes/Terminal.tscn",
	State.TAXI: "res://scenes/Taxi.tscn",
	State.PARAGSHA: "res://scenes/Paragsha.tscn",
	State.NEGOTIATION: "res://scenes/Paragsha.tscn",
	State.ENDING: "res://scenes/Paragsha.tscn",
	State.EPILOGUE: "res://scenes/Dawn.tscn",
	State.RACE: "res://scenes/Race.tscn",
}
const OBJECTIVES := {
	State.TERMINAL: "Toma un taxi a La Cruz",
	State.TAXI: "Lleva al pasajero a La Cruz",
	State.PARAGSHA: "Reúnete con Lourdes Ccanto",
	State.NEGOTIATION: "Logra un acuerdo antes de la huelga",
}
## Al terminar el nodo (clave) se pasa al estado (valor). La intro la maneja su propio nivel.
const NODE_TRANSITIONS := {
	"TAXI_LLEGADA": State.PARAGSHA,
	"NASH_MANEJA_LLEGADA": State.PARAGSHA,  # la llegada cuando maneja Nash (códigos secretos)
	"PAR_LOURDES": State.NEGOTIATION,
	"PAR_LOURDES_TARDE": State.NEGOTIATION,
	# El final verdadero no tiene amanecer: termina en la escena de la empresa (portada, cartel final y créditos).
	"END_VERDADERO_FIN": State.CREDITS,
	"END_PAZFRIA": State.EPILOGUE,
	"END_APAGADA": State.EPILOGUE,
	"END_ORGULLO": State.EPILOGUE,
	"TIEMPO_AGOTADO": State.EPILOGUE,  # medianoche sin acuerdo
	"VALIO_LA_PENA": State.CREDITS,
}
## Niveles con pantalla de carga (imágenes de assets/ui/loading/). Ninguno: la pantalla de carga con la ilustración de Lucía es solo la del
## ARRANQUE del juego (boot.gd); entre niveles (terminal -> taxi, taxi -> empresa, epílogo...) solo hay fundido a negro.
## Para volver a tener carga en un nivel, ponerlo aquí (el código de imágenes y carteles sigue en `_show_loading`).
const LOADING_STATES := []
## Cartel de ubicación de la pantalla de carga cuando no hay imagen (con imagen, la imagen lleva su propio texto).
const LOADING_TITLES := {State.PARAGSHA: "EMPRESA ADMINISTRADORA – CRÁTER S.A.A.", State.EPILOGUE: "PASCO, 6:00 A.M."}
## Imágenes de assets/ui/loading/ reservadas para el arranque del juego (Boot): no entran en las cargas de nivel.
const BOOT_IMAGE_PREFIXES := ["boot", "lucia"]
const LOADING_KEYS := {State.TAXI: "taxi", State.PARAGSHA: "paragsha", State.EPILOGUE: "epilogue"}
const UI_SCENES := [
	"res://scenes/ui/Subtitles.tscn",
	"res://scenes/ui/PhoneCall.tscn",
	"res://scenes/ui/ZoomView.tscn",
	"res://scenes/ui/Stakes.tscn",
	"res://scenes/ui/Choices.tscn",
	"res://scenes/ui/HUD.tscn",
	"res://scenes/ui/TitleCards.tscn",
	"res://scenes/ui/WorthIt.tscn",
	"res://scenes/ui/Credits.tscn",
	"res://scenes/ui/SkipIndicator.tscn",
]
## ESPACIO mantenido: segundos para saltar la cinemática y desde cuándo se ve el anillo.
const SKIP_HOLD_SECONDS := 1.0
const SKIP_SHOW_AFTER := 0.2

var state: int = State.INTRO
var objective := ""
var loading_seconds := 3.0
## Duración del fundido a negro y de vuelta entre escenas.
var fade_seconds := 0.8
var loading_dir := "res://assets/ui/loading"
## Escenas precargadas por Boot: se guardan aquí para que sigan en memoria y los cambios de escena no lean del disco.
var preloaded: Array[Resource] = []
## Si es >= 0, el próximo fundido de vuelta (de negro a la escena) dura esto (lo fija la intro).
var next_fade_in_seconds := -1.0
## La intro terminó sin saltarse: el terminal reproduce "Nash baja del bus" y el título.
var arrival_pending := false
## La Visión de Equilibrio está activa (la pone EquilibriumVision).
var vision_active := false
## El QTE usa ESPACIO: mientras está activo no se avanza el diálogo ni se salta.
var qte_active := false
## Bloqueos del jugador: cinemática, opciones en pantalla y plano de cámara sobre quien habla (DialogueCamera).
var cinematic_lock := false
## Pasó la medianoche (on_midnight): ningún fundido de un nivel debe volver a abrir la imagen.
var time_up := false
var choice_lock := false
## En la sala el jugador sigue caminando mientras decide (la opción sigue en pantalla): anula `choice_lock` para el movimiento.
var choice_walk := false
var focus_lock := false
var title_cards: Node

var _pending_state := -1
var _transitioning := false

## Hay un cambio de escena en curso (fundido, carga): quien tenga sonido propio no debe volver a pedirlo.
func is_transitioning() -> bool:
	return _transitioning

var _hud: Node
## Menú de pausa (Esc): scripts/ui/pause_menu.gd.
var _pause_menu: CanvasLayer
var _fade: ColorRect
var _loading_image: TextureRect
var _loading_label: Label
var _cinematic_skip := Callable()
var _hold := 0.0
var _hold_spent := false
var _loading_counter: Dictionary = {}
## La imagen de la carga es la general (la ilustración de Lucía del arranque, que no trae texto): lleva encima el cartel del nivel.
var _loading_generic := false


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		if OS.has_feature("template") and not OS.get_cmdline_user_args().has("--windowed"):  # `-- --windowed`: sin el `--` el motor se queda con el argumento
			GameSettings.apply_display()  # el juego exportado arranca como lo dejó el jugador (de fábrica, a pantalla completa; F11 la quita)
		else:
			GameSettings.adopt_window()
	# Interpolación de física (project.godot): solo lo que se mueve en `_physics_process` y lo pide (el auto del taxi y de la carrera, el tráfico,
	# el rival y el fantasma: `physics_interpolation_mode = ON`) se dibuja suave entre un paso de física y el otro. Todo lo demás (cámaras,
	# personajes, cinemáticas, que se mueven por fotograma) queda como siempre.
	get_tree().root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_setup_input()
	_setup_loading_layer()
	for path in UI_SCENES:
		if ResourceLoader.exists(path):
			var ui: Node = (load(path) as PackedScene).instantiate()
			add_child(ui)
			if path.ends_with("HUD.tscn"):
				_hud = ui
			elif path.ends_with("TitleCards.tscn"):
				title_cards = ui
	_pause_menu = (load("res://scripts/ui/pause_menu.gd") as GDScript).new() as CanvasLayer
	add_child(_pause_menu)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.node_started.connect(_on_node_started_for_race)
	DialogueManager.choice_made.connect(_on_choice_made)
	DialogueManager.choices_presented.connect(func(_c: Array, _t: float) -> void: choice_lock = true)
	DialogueManager.choice_made.connect(func(_c: Dictionary, _n: String) -> void: choice_lock = false)
	set_hud_visible(false)


func is_player_locked() -> bool:
	return cinematic_lock or (choice_lock and not choice_walk) or focus_lock or _transitioning


# ---------- ESPACIO y cinemáticas ----------

## ESPACIO: pasa a la siguiente línea del diálogo (si el diálogo no lo usa, el jugador salta; ver player.gd).
func _input(event: InputEvent) -> void:
	if is_fullscreen_shortcut(event):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if _transitioning or qte_active:
		return
	# los diálogos se pasan solo con el clic (ESPACIO queda para saltar cinemáticas, el freno de mano y el QTE)
	if event.is_action_pressed("advance") and not (event is InputEventKey) and DialogueManager.can_advance():
		Sfx.play("ui_advance", -10.0)
		DialogueManager.skip_line()
		get_viewport().set_input_as_handled()


## Esc durante la partida abre el menú de pausa (lo que ya consumió otro —el mapa, las opciones— no llega aquí).
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _pause_menu != null and _pause_menu.can_open():
		get_viewport().set_input_as_handled()
		_pause_menu.open()


## El juego exportado se pausa solo al perder el foco (Alt+Tab, otra ventana): sin esto la partida seguiría corriendo con el sonido puesto.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("template") and _pause_menu != null and _pause_menu.can_open():
		_pause_menu.open()


## ¿Esc abriría ahora el menú de pausa? (el jugador solo suelta el ratón con Esc cuando no)
func can_open_pause() -> bool:
	return _pause_menu != null and _pause_menu.can_open()


## ¿El menú de pausa está abierto? (el juego, la música y los efectos están detenidos)
func is_pause_menu_open() -> bool:
	return _pause_menu != null and _pause_menu.is_open


## F11 o Alt+Enter: pantalla completa / ventana (con la pausa abierta lo atiende el menú de pausa: este nodo se detiene con el árbol).
func is_fullscreen_shortcut(event: InputEvent) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed))


func toggle_fullscreen() -> void:
	GameSettings.toggle_fullscreen()


## ESPACIO mantenido 1 s durante una cinemática la salta completa (con un anillo que se va llenando).
func _process(delta: float) -> void:
	if not Input.is_action_pressed("advance"):
		if _hold > 0.0 or _hold_spent:
			skip_progress.emit(0.0)
		_hold = 0.0
		_hold_spent = false
		return
	if _hold_spent or _transitioning or qte_active or not is_cinematic():
		if _hold > 0.0:
			_hold = 0.0
			skip_progress.emit(0.0)
		return
	_hold += delta
	if _hold >= SKIP_SHOW_AFTER:
		skip_progress.emit(clampf(_hold / SKIP_HOLD_SECONDS, 0.0, 1.0))
	if _hold >= SKIP_HOLD_SECONDS:
		_hold_spent = true  # hasta que se suelte la tecla
		_hold = 0.0
		skip_progress.emit(0.0)
		skip_cinematic()


## Un nivel con una cinemática propia (intro, llegada al terminal) registra aquí cómo saltarla.
func begin_cinematic(skip_callable: Callable) -> void:
	_cinematic_skip = skip_callable
	cinematic_changed.emit(true)


func end_cinematic() -> void:
	_cinematic_skip = Callable()
	_hold = 0.0
	skip_progress.emit(0.0)
	cinematic_changed.emit(is_cinematic())


## ¿Hay una cinemática saltable? (un nivel la registró, o el nodo de diálogo actual es "cinematic").
func is_cinematic() -> bool:
	return _cinematic_skip.is_valid() or DialogueManager.current_node_is_cinematic()


func skip_cinematic() -> void:
	if _transitioning:
		return
	if _cinematic_skip.is_valid():
		_cinematic_skip.call()  # el nivel decide qué significa saltar y llama a end_cinematic()
	elif DialogueManager.current_node_is_cinematic():
		DialogueManager.fast_forward_cinematic()


# ---------- HUD ----------

func set_objective(text: String) -> void:
	objective = text
	objective_changed.emit(text)


func show_prompt(text: String) -> void:
	prompt_changed.emit(true, text)


func hide_prompt() -> void:
	prompt_changed.emit(false, "")


func set_hud_visible(value: bool) -> void:
	if _hud != null:
		_hud.visible = value


## El mapa (M) está abierto: el ratón es del mapa, el jugador no debe capturarlo.
func is_map_open() -> bool:
	return _hud != null and _hud.has_method("is_map_open") and _hud.is_map_open()


func set_vision_active(value: bool) -> void:
	if vision_active != value:
		vision_active = value
		vision_changed.emit(value)


# ---------- Flujo ----------

## Medianoche: si nadie negoció (el jugador aún tiene control en terminal, taxi o empresa) ya no hay forma de resolver el problema:
## fundido a negro, un aviso y el final sin acuerdo ("Nadie firmó", epílogo de END_APAGADA).
func on_midnight() -> void:
	if _transitioning or not (state == State.TERMINAL or state == State.TAXI or state == State.PARAGSHA):
		return
	ConsequenceManager.ending = "END_APAGADA"
	time_up = true
	cinematic_lock = true
	set_hud_visible(false)
	DialogueManager.stop_dialogue()
	await _fade_black(1.0, 0.8)
	DialogueManager.play_node("TIEMPO_AGOTADO")


## Deja los bloqueos y banderas de una partida como al arrancar (se vuelve al menú a mitad de una partida desde la pausa: nada de eso debe
## llegar a la siguiente: un QTE, una cinemática, la Visión de Equilibrio, un plano de diálogo o la cámara lenta del facto sin terminar).
func reset_session() -> void:
	choice_lock = false
	choice_walk = false
	focus_lock = false
	cinematic_lock = false
	qte_active = false
	time_up = false
	arrival_pending = false
	next_fade_in_seconds = -1.0
	Engine.time_scale = 1.0
	_cinematic_skip = Callable()
	_hold = 0.0
	_hold_spent = false
	set_vision_active(false)
	DialogueCamera.release(true)
	hide_prompt()


func start_new_game() -> void:
	while _transitioning:  # un clic en JUGAR durante el fundido del menú no se pierde: espera a que termine
		await get_tree().process_frame
	reset_session()
	ConsequenceManager.reset()
	MissionClock.reset()
	Cheats.reset()  # los códigos duran una partida
	LuciaLook.begin_run()  # la Lucía de esta partida: la del inicio hasta que el jugador llega a un final
	time_up = false
	arrival_pending = false
	_transition(STATE_SCENES[State.INTRO], State.INTRO)


## VUELTA AL TAJO (minijuego desbloqueable, scripts/race/): carrera contrarreloj sin misión, reloj ni diálogos.
func start_race() -> void:
	if not RaceSave.FEATURE_RACE:
		return
	while _transitioning:
		await get_tree().process_frame
	reset_session()
	ConsequenceManager.reset()
	MissionClock.reset()
	Cheats.reset()
	time_up = false
	arrival_pending = false
	_transition(STATE_SCENES[State.RACE], State.RACE)


## El final verdadero se anota en su cartela final (no tiene epílogo); los demás, al llegar a su epílogo (_enter_state).
func _on_node_started_for_race(node_id: String) -> void:
	if node_id == "END_VERDADERO_FIN":
		LuciaLook.mark_completed()  # el final verdadero no tiene epílogo: se cuenta aquí, con o sin el minijuego
		RaceSave.record_ending("END_VERDADERO")


func go_main_menu() -> void:
	reset_session()
	_pending_state = -1
	_transition(MAIN_MENU, State.INTRO)


## true una sola vez tras una intro que no se saltó: el terminal muestra la llegada del bus.
func consume_arrival() -> bool:
	var pending := arrival_pending
	arrival_pending = false
	return pending


## Cambia de estado. Si el estado vive en otra escena, hace la transición (con pantalla de carga si corresponde).
func set_state(new_state: int) -> void:
	if new_state == state:
		return
	var path: String = STATE_SCENES.get(new_state, "")
	var scene := get_tree().current_scene
	var current_path := scene.scene_file_path if scene != null else ""
	if path != "" and path != current_path:
		_transition(path, new_state)
	else:
		_enter_state(new_state)


## Lo llama cada nivel en su _ready. Aplica el estado pendiente de una transición,
## o el estado por defecto del nivel (para ejecutar la escena sola desde el editor).
func level_loaded(default_state: int, show_hud := true) -> void:
	var target := default_state
	if _pending_state >= 0:
		target = _pending_state
		_pending_state = -1
	var test_node := _get_test_node()
	if test_node != "":
		target = State.TERMINAL
	set_vision_active(false)
	set_hud_visible(show_hud)
	_enter_state(target)
	if test_node != "":
		await get_tree().create_timer(0.5).timeout
		print("GameFlow: prueba de nodo '%s'" % test_node)
		DialogueManager.play_node(test_node)


func _enter_state(new_state: int) -> void:
	var old := state
	state = new_state
	cinematic_lock = false
	set_objective(OBJECTIVES.get(new_state, ""))
	state_changed.emit(new_state, old)
	# El epílogo arranca el nodo de su final: "END_APAGADA" -> "PASCO_APAGADA".
	if new_state == State.EPILOGUE:
		LuciaLook.mark_completed()
		RaceSave.record_ending(ConsequenceManager.ending)
		DialogueManager.play_node("PASCO_" + ConsequenceManager.get_ending_or_default().trim_prefix("END_"))


func _on_node_finished(node_id: String) -> void:
	if node_id == "CREDITS":
		go_main_menu()
	elif NODE_TRANSITIONS.has(node_id):
		set_state(NODE_TRANSITIONS[node_id])


func _on_choice_made(choice: Dictionary, _node_id: String) -> void:
	# Cualquier elección que lleve a un final entra al estado ENDING.
	if str(choice.get("next", "")).begins_with("END_"):
		set_state(State.ENDING)


func _transition(scene_path: String, target_state: int) -> void:
	if _transitioning:
		return
	_transitioning = true
	transition_started.emit(scene_path, target_state)
	DialogueManager.stop_dialogue()
	end_cinematic()
	hide_prompt()
	var to_menu := scene_path == MAIN_MENU
	var with_loading := (not to_menu) and LOADING_STATES.has(target_state)
	var image: Texture2D = null
	if with_loading:
		image = _pick_loading_image(target_state)
	MusicManager.fade_out(fade_seconds)

	await _fade_black(1.0, fade_seconds)
	if with_loading:
		await _show_loading(image, LOADING_TITLES.get(target_state, ""))

	_pending_state = -1 if to_menu else target_state
	choice_lock = false
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	await get_tree().process_frame

	var fade_in := next_fade_in_seconds if next_fade_in_seconds >= 0.0 else fade_seconds
	next_fade_in_seconds = -1.0
	await _fade_black(0.0, fade_in)
	_transitioning = false


## Fundido a negro y de vuelta con la capa de transiciones (lo usan los niveles para un corte rápido: `await GameFlow.screen_to_black(0.25)`).
func screen_to_black(seconds: float) -> void:
	await _fade_black(1.0, seconds)


func screen_from_black(seconds: float) -> void:
	await _fade_black(0.0, seconds)


func _fade_black(alpha: float, seconds: float) -> void:
	if seconds <= 0.0:
		_fade.color.a = alpha
		return
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, seconds)
	await tween.finished


## Pantalla de carga: la imagen de assets/ui/loading/ (si hay) o el título del nivel sobre negro.
func _show_loading(image: Texture2D, title: String) -> void:
	_loading_image.texture = image
	_loading_image.visible = image != null
	_loading_label.text = title if (image == null or _loading_generic) else ""
	var fade_in := create_tween().set_parallel(true)
	fade_in.tween_property(_loading_image, "modulate:a", 1.0, 0.5)
	fade_in.tween_property(_loading_label, "modulate:a", 1.0, 0.5)
	await fade_in.finished
	await get_tree().create_timer(loading_seconds).timeout
	var fade_out := create_tween().set_parallel(true)
	fade_out.tween_property(_loading_image, "modulate:a", 0.0, 0.4)
	fade_out.tween_property(_loading_label, "modulate:a", 0.0, 0.4)
	await fade_out.finished
	_loading_image.visible = false


## Imagen de carga para un estado: archivo que empiece con su clave (taxi*, paragsha*, epilogue*), si no
## "default*", si no cualquiera; se alternan en orden. null = pantalla negra con título.
func _pick_loading_image(target_state: int) -> Texture2D:
	var key: String = LOADING_KEYS.get(target_state, "")
	var candidates := AssetFolder.find_prefixed(loading_dir, key, AssetFolder.IMAGE_EXTS)
	if candidates.is_empty():
		candidates = AssetFolder.find_prefixed(loading_dir, "default", AssetFolder.IMAGE_EXTS)
	if candidates.is_empty():
		for file in AssetFolder.list_files(loading_dir, AssetFolder.IMAGE_EXTS):
			if not _is_boot_image(file):  # la de Lucía es solo del arranque
				candidates.append(loading_dir.path_join(file))
	if candidates.is_empty():
		return null
	var shown: int = _loading_counter.get(key, 0)
	_loading_counter[key] = shown + 1
	return AssetFolder.load_texture(candidates[shown % candidates.size()])


func _is_boot_image(file: String) -> bool:
	var base := file.get_basename().to_lower()
	for prefix: String in BOOT_IMAGE_PREFIXES:
		if base.begins_with(prefix):
			return true
	return false


func _get_test_node() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test-node="):
			return arg.get_slice("=", 1)
	return ""


# ---------- Setup ----------

func _setup_loading_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_loading_image = TextureRect.new()
	_loading_image.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_loading_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_loading_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_image.modulate.a = 0.0
	_loading_image.visible = false
	layer.add_child(_loading_image)
	_loading_label = Label.new()
	# Cartel de ubicación (reference/ui/ "10 · Ubicación"): abajo a la derecha, alineado a la derecha, fuente de títulos
	# blanca con contorno negro grueso; los nombres largos ("EMPRESA ADMINISTRADORA – CRÁTER S.A.A.") bajan a una segunda línea.
	_loading_label.anchor_left = 1.0
	_loading_label.anchor_right = 1.0
	_loading_label.anchor_top = 1.0
	_loading_label.anchor_bottom = 1.0
	_loading_label.offset_right = -54.0
	_loading_label.offset_left = -54.0 - 350.0
	_loading_label.offset_bottom = -62.0
	_loading_label.offset_top = -63.0
	_loading_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_loading_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_loading_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	UiStyle.style(_loading_label, UiStyle.title(), UiStyle.title_px(UiStyle.px(46)), UiStyle.WHITE, 9, Color.BLACK)
	_loading_label.add_theme_constant_override("line_spacing", -4)
	_loading_label.modulate.a = 0.0
	_loading_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_loading_label)


func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E], "vision": [KEY_Q], "run": [KEY_SHIFT], "map": [KEY_M],
		# ESPACIO tiene tres lecturas según el contexto: avanzar el diálogo, saltar, o machacarlo en el QTE.
		"advance": [KEY_SPACE], "jump": [KEY_SPACE], "qte_press": [KEY_SPACE],
		# Al manejar (como en GTA V con teclado): ESPACIO = freno de mano (derrape), C = mirar hacia atrás
		"handbrake": [KEY_SPACE], "look_back": [KEY_C],
		# Golpear (como en GTA): F o clic izquierdo (el clic lo agrega GameSettings); Nash se niega si hay alguien cerca (player.gd)
		"attack": [KEY_F],
	}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for keycode: int in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode as Key
			InputMap.action_add_event(action, ev)
	GameSettings.apply_bindings()  # las teclas que el jugador cambió en OPCIONES pisan las de fábrica
	GameSettings.apply_audio()  # y el volumen general que dejó
