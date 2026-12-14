class_name GameSettings
extends RefCounted
## Ajustes del jugador (menú → OPCIONES), guardados en user://settings.cfg:
##  * sensibilidad del ratón (a pie y manejando),
##  * volumen (general, música, voces y efectos/ambiente; 0-1, 1 = el de fábrica),
##  * pantalla (modo, resolución y escala 3D),
##  * cambio de botones: una tecla por acción; ESPACIO es una sola acción para el juego ("Acción": pasar el diálogo, saltar, freno
##    de mano y el QTE usan la misma tecla) y por eso se reasigna junto.
## `apply_bindings()` lo llama GameFlow al crear el mapa de teclas; cambiar un botón en OPCIONES actualiza el InputMap al instante.
## (No se guardan Resource en `static var`: ver CLAUDE.md §0.2. Aquí solo hay números y diccionarios.)

const DEFAULT_PATH := "user://settings.cfg"
const LOOK_MIN := 0.25
const LOOK_MAX := 3.0
## Volúmenes del jugador (OPCIONES > AUDIO): general (bus Master), música (bus "Musica" y "IntroMusic"), voces (el reproductor de diálogos) y efectos y
## ambiente (los buses de Sfx). 1.0 es el nivel de fábrica; solo se puede bajar.
const AUDIO_IDS := ["master", "music", "voice", "effects"]
const MUSIC_BUS := "Musica"
const RADIO_BUS := "Radio"
## Buses de las radios (la del taxi y la de la carrera, la cumbia de la feria): la opción "Radio" los silencia para que el jugador ponga su música. La música
## de la historia (la intro, la sala, el final) no pasa por ellos: suena siempre y solo la mueve el volumen de MÚSICA.
const RADIO_BUSES := [RADIO_BUS, "Parlante"]
## Interruptores de OPCIONES > AUDIO. VUELTA AL TAJO guarda los suyos ("race_radio", "race_chatter"): lo que se apaga para correr no toca la historia.
const SWITCHES := ["radio", "chatter"]
## Grupo de los reproductores de radio que no pasan por esos buses (la radio de la boletería): se pausan con la opción.
const RADIO_GROUP := "game_radio"

## Modos de pantalla (OPCIONES > PANTALLA). "fullscreen" es el de fábrica. Ninguno cambia el modo de video del monitor (Godot no lo hace): en pantalla
## completa la ventana siempre mide lo que el monitor y la resolución elegida es la del mundo 3D (la interfaz queda nítida); en ventana, su tamaño.
const WINDOW_MODES := [
	{"id": "fullscreen", "label": "Pantalla completa", "mode": DisplayServer.WINDOW_MODE_FULLSCREEN},
	{"id": "exclusive", "label": "Pantalla completa exclusiva", "mode": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN},
	{"id": "windowed", "label": "Ventana", "mode": DisplayServer.WINDOW_MODE_WINDOWED},
]
const RESOLUTIONS: Array[Vector2i] = [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3840, 2160)]
const WINDOWED_DEFAULT := Vector2i(1280, 720)
const TITLE_BAR_MARGIN := 32  ## alto de la barra de título: tiene que quedar a la vista para poder mover o cerrar la ventana
const RENDER_SCALE_MIN := 0.5
const RENDER_SCALE_MAX := 1.0
const SCALE_3D_FLOOR := 0.25  ## lo mínimo que acepta el motor

## Acciones que se pueden reasignar: [grupo de acciones del InputMap, texto en pantalla, tecla de fábrica, teclas secundarias de fábrica].
## El primer elemento del grupo es el que se muestra.
const REBINDABLE := [
	{"id": "move_forward", "label": "Avanzar", "actions": ["move_forward"], "default": KEY_W, "extra": [KEY_UP]},
	{"id": "move_back", "label": "Retroceder", "actions": ["move_back"], "default": KEY_S, "extra": [KEY_DOWN]},
	{"id": "move_left", "label": "Izquierda", "actions": ["move_left"], "default": KEY_A, "extra": [KEY_LEFT]},
	{"id": "move_right", "label": "Derecha", "actions": ["move_right"], "default": KEY_D, "extra": [KEY_RIGHT]},
	{"id": "run", "label": "Correr", "actions": ["run"], "default": KEY_SHIFT, "extra": []},
	{"id": "interact", "label": "Interactuar", "actions": ["interact"], "default": KEY_E, "extra": []},
	{"id": "vision", "label": "Visión de Equilibrio", "actions": ["vision"], "default": KEY_Q, "extra": []},
	{"id": "map", "label": "Mapa", "actions": ["map"], "default": KEY_M, "extra": []},
	{"id": "attack", "label": "Golpear", "actions": ["attack"], "default": KEY_F, "extra": [], "mouse": {"attack": MOUSE_BUTTON_LEFT}},
	# el clic izquierdo también pasa el diálogo, salta cinemáticas (mantenido) y los créditos (solo "advance": no salta ni frena)
	{"id": "advance", "label": "Acción (diálogo, saltar, freno de mano)", "actions": ["advance", "jump", "qte_press", "handbrake"],
		"default": KEY_SPACE, "extra": [], "mouse": {"advance": MOUSE_BUTTON_LEFT}},
]

static var _cache := {}
static var _loaded := false
static var _path := DEFAULT_PATH
static var _session_mode := ""
static var race_scope := false  ## VUELTA AL TAJO abierta: los interruptores leen y guardan los de la carrera


## Cambia el archivo donde se guardan los ajustes (las pruebas usan otro para no pisar los del jugador) y vuelve a leerlo.
static func use_file(path: String) -> void:
	_path = path
	_loaded = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_cache = {"look": 1.0, "drive": 1.0, "keys": {}, "audio": {"master": 1.0, "music": 1.0, "voice": 1.0, "effects": 1.0},
		"radio": true, "chatter": true, "race_radio": true, "race_chatter": true, "window_mode": "fullscreen", "res_full": Vector2i.ZERO, "res_window": WINDOWED_DEFAULT,
		"render_scale": default_render_scale()}
	var file := ConfigFile.new()
	if file.load(_path) != OK:
		return
	_cache["look"] = clampf(float(file.get_value("mouse", "look", 1.0)), LOOK_MIN, LOOK_MAX)
	var saved_mode := str(file.get_value("display", "mode", "fullscreen"))
	if _mode_entry(saved_mode) != {}:
		_cache["window_mode"] = saved_mode
	var res_full: Variant = file.get_value("display", "res_full", Vector2i.ZERO)
	var res_window: Variant = file.get_value("display", "res_window", WINDOWED_DEFAULT)
	_cache["res_full"] = res_full if res_full is Vector2i else Vector2i.ZERO
	_cache["res_window"] = res_window if res_window is Vector2i else WINDOWED_DEFAULT
	_cache["render_scale"] = clampf(float(file.get_value("display", "render_scale", _cache["render_scale"])), RENDER_SCALE_MIN, RENDER_SCALE_MAX)
	_cache["drive"] = clampf(float(file.get_value("mouse", "drive", 1.0)), LOOK_MIN, LOOK_MAX)
	for audio_id: String in AUDIO_IDS:
		_cache["audio"][audio_id] = clampf(float(file.get_value("audio", audio_id, 1.0)), 0.0, 1.0)
	var shared_switches := not file.has_section_key("audio", "race_radio")  # guardado cuando la carrera y la historia compartían interruptores: lo apagado queda solo para la carrera
	for id: String in SWITCHES:
		var saved := bool(file.get_value("audio", id, true))
		_cache[id] = saved or shared_switches
		_cache["race_" + id] = bool(file.get_value("audio", "race_" + id, saved))
	if file.has_section("keys"):
		for id in file.get_section_keys("keys"):
			if _entry(id) != {}:
				_cache["keys"][id] = int(file.get_value("keys", id))


static func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("mouse", "look", _cache["look"])
	file.set_value("mouse", "drive", _cache["drive"])
	for audio_id: String in AUDIO_IDS:
		file.set_value("audio", audio_id, _cache["audio"][audio_id])
	for id: String in SWITCHES:
		file.set_value("audio", id, _cache[id])
		file.set_value("audio", "race_" + id, _cache["race_" + id])
	file.set_value("display", "mode", _cache["window_mode"])
	file.set_value("display", "res_full", _cache["res_full"])
	file.set_value("display", "res_window", _cache["res_window"])
	file.set_value("display", "render_scale", _cache["render_scale"])
	for id: String in _cache["keys"]:
		file.set_value("keys", id, _cache["keys"][id])
	file.save(_path)


static func _entry(id: String) -> Dictionary:
	for entry: Dictionary in REBINDABLE:
		if entry["id"] == id:
			return entry
	return {}


# ---------- sensibilidad ----------

## Multiplicador de la sensibilidad del ratón a pie (1 = la de fábrica).
static func look_scale() -> float:
	_ensure_loaded()
	return _cache["look"]


## Multiplicador de la cámara de persecución del taxi.
static func drive_scale() -> float:
	_ensure_loaded()
	return _cache["drive"]


static func set_look_scale(value: float) -> void:
	_ensure_loaded()
	_cache["look"] = clampf(value, LOOK_MIN, LOOK_MAX)
	_save()


static func set_drive_scale(value: float) -> void:
	_ensure_loaded()
	_cache["drive"] = clampf(value, LOOK_MIN, LOOK_MAX)
	_save()


# ---------- volumen ----------

## Nivel (0-1) de "master", "music", "voice" o "effects".
static func audio_level(id: String) -> float:
	_ensure_loaded()
	return float(_cache["audio"].get(id, 1.0))


## El nivel en decibelios (1 = 0 dB; 0 = silencio).
static func audio_db(id: String) -> float:
	var level := audio_level(id)
	return -80.0 if level <= 0.001 else linear_to_db(level)


static func set_audio_level(value: float, id: String) -> void:
	_ensure_loaded()
	if not AUDIO_IDS.has(id):
		return
	_cache["audio"][id] = clampf(value, 0.0, 1.0)
	_save()
	apply_audio()


static func reset_audio() -> void:
	_ensure_loaded()
	for id: String in AUDIO_IDS:
		_cache["audio"][id] = 1.0
	for id: String in SWITCHES:
		_cache[id] = true
		_cache["race_" + id] = true
	_save()
	apply_audio()


## VUELTA AL TAJO se abre o se cierra: los interruptores pasan a ser los suyos o vuelven a los de la historia.
static func set_race_scope(value: bool) -> void:
	race_scope = value
	sync_radio_mute()


static func _scoped(id: String) -> String:
	return "race_" + id if race_scope else id


## ¿Suenan las radios? (OPCIONES > AUDIO > "Radio"; apagada, el jugador pone la suya.)
static func radio_enabled() -> bool:
	_ensure_loaded()
	return bool(_cache[_scoped("radio")])


static func set_radio_enabled(value: bool) -> void:
	_ensure_loaded()
	_cache[_scoped("radio")] = value
	_save()
	apply_audio()


## ¿Hablan los comentarios opcionales al manejar? (OPCIONES > AUDIO > "Comentarios al manejar": las frases de Wilmer en el taxi y de los pilotos en VUELTA AL
## TAJO. Lo que cuenta la historia o es parte del juego —la llegada, el QTE— se dice siempre.)
static func chatter_enabled() -> bool:
	_ensure_loaded()
	return bool(_cache[_scoped("chatter")])


static func set_chatter_enabled(value: bool) -> void:
	_ensure_loaded()
	_cache[_scoped("chatter")] = value
	_save()


## Silencia (o no) los buses de radio y pausa las radios sueltas según la opción. Lo llaman `apply_audio` y quien crea uno de esos buses.
static func sync_radio_mute() -> void:
	var muted := not radio_enabled()
	for bus_name: String in RADIO_BUSES:
		var index := AudioServer.get_bus_index(bus_name)
		if index != -1:
			AudioServer.set_bus_mute(index, muted)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for node in tree.get_nodes_in_group(RADIO_GROUP):
			if node is AudioStreamPlayer3D:
				(node as AudioStreamPlayer3D).stream_paused = muted or tree.paused  # en la pausa todo calla; el menú la vuelve a mirar al reanudar


## Pone los volúmenes en los buses que ya existen (Master, música). Los demás se leen al sonar: la voz en cada línea y los efectos en cada fotograma
## (Sfx); los buses de música creados después arrancan con `audio_db("music")`.
static func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, audio_db("master"))
	for bus_name in [MUSIC_BUS, RADIO_BUS, "IntroMusic"]:
		var index := AudioServer.get_bus_index(bus_name)
		if index != -1:
			AudioServer.set_bus_volume_db(index, audio_db("music"))
	sync_radio_mute()


# ---------- pantalla ----------

static func _mode_entry(id: String) -> Dictionary:
	for entry: Dictionary in WINDOW_MODES:
		if entry["id"] == id:
			return entry
	return {}


## "fullscreen", "exclusive" o "windowed".
static func window_mode() -> String:
	_ensure_loaded()
	return _session_mode if _session_mode != "" else _cache["window_mode"]


## Arrancó sin aplicar lo guardado (el editor, --windowed): vale el modo real de la ventana hasta que el jugador elija otro, sin pisar el guardado.
static func adopt_window() -> void:
	var real := DisplayServer.window_get_mode()
	_session_mode = "windowed"
	for entry: Dictionary in WINDOW_MODES:
		if entry["mode"] == real:
			_session_mode = entry["id"]
	if Engine.get_write_movie_path() == "":  # el tráiler graba con su propia calidad
		(Engine.get_main_loop() as SceneTree).root.scaling_3d_scale = scale_3d()


static func is_fullscreen() -> bool:
	return window_mode() != "windowed"


## ¿Se puede tocar la ventana? No sin ventana (pruebas) ni con el juego incrustado en el editor de Godot: ahí la ventana es del editor.
static func can_change_window() -> bool:
	return DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor()


## Lo que cabe en este modo: el monitor entero o, en ventana, el monitor menos la barra de título (en una laptop de 1366×768 la de 1280×720 entra, aunque
## su borde de abajo quede bajo la barra de tareas). Sin monitor (pruebas), 1080p.
static func display_area(fullscreen := is_fullscreen()) -> Vector2i:
	var area := Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless":
		area = DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	return area if fullscreen else area - Vector2i(0, TITLE_BAR_MARGIN)


## Las resoluciones que caben en `area`, de menor a mayor; en pantalla completa se suma la del monitor (`native`) aunque no sea estándar.
static func fit_resolutions(area: Vector2i, native: bool) -> Array[Vector2i]:
	var list: Array[Vector2i] = []
	for size: Vector2i in RESOLUTIONS:
		if size.x <= area.x and size.y <= area.y:
			list.append(size)
	if native and not list.has(area):
		list.append(area)
		list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	if list.is_empty():
		list.append(RESOLUTIONS[0])
	return list


## La lista de OPCIONES > PANTALLA para el modo actual.
static func resolutions() -> Array[Vector2i]:
	return fit_resolutions(display_area(), is_fullscreen())


## La resolución vigente. Cada modo recuerda la suya; si ya no cabe (otro monitor) o nunca se eligió, la mayor de la lista: en pantalla completa, la nativa.
static func resolution() -> Vector2i:
	_ensure_loaded()
	var saved: Vector2i = _cache["res_full"] if is_fullscreen() else _cache["res_window"]
	var options := resolutions()
	return saved if options.has(saved) else options.back()


static func set_resolution(size: Vector2i) -> void:
	_ensure_loaded()
	if is_fullscreen():
		_cache["res_full"] = Vector2i.ZERO if size == display_area() else size  # la nativa se guarda como "la del monitor", sea cual sea
	else:
		_cache["res_window"] = size
	_save()
	apply_display()


static func set_window_mode(id: String) -> void:
	_ensure_loaded()
	if _mode_entry(id) == {}:
		return
	_session_mode = ""
	_cache["window_mode"] = id
	_save()
	apply_display()


## F11 / Alt+Enter.
static func toggle_fullscreen() -> void:
	if can_change_window():
		set_window_mode("windowed" if is_fullscreen() else "fullscreen")


## La escala 3D de fábrica: la de project.godot (el presupuesto de la Vega 11, §0.1 de CLAUDE.md).
static func default_render_scale() -> float:
	return clampf(float(ProjectSettings.get_setting("rendering/scaling_3d/scale", 0.75)), RENDER_SCALE_MIN, RENDER_SCALE_MAX)


## Qué parte de la resolución se dibuja de verdad en 3D (el resto lo reconstruye FSR).
static func render_scale() -> float:
	_ensure_loaded()
	return _cache["render_scale"]


static func set_render_scale(value: float) -> void:
	_ensure_loaded()
	_cache["render_scale"] = clampf(value, RENDER_SCALE_MIN, RENDER_SCALE_MAX)
	_save()
	_apply_scale_3d()  # solo la escala: la ventana se queda donde el jugador la dejó


## La escala que recibe el viewport. En pantalla completa la ventana mide lo que el monitor: una resolución menor se logra dibujando el 3D más chico.
static func scale_3d() -> float:
	var scale := render_scale()
	if is_fullscreen():
		scale *= minf(float(resolution().y) / float(display_area().y), 1.0)
	return clampf(scale, SCALE_3D_FLOOR, RENDER_SCALE_MAX)


## El tamaño real del mundo 3D con estos ajustes.
static func render_size() -> Vector2i:
	return Vector2i((Vector2(display_area() if is_fullscreen() else resolution()) * scale_3d()).round())


static func reset_display() -> void:
	_ensure_loaded()
	_session_mode = ""
	_cache["window_mode"] = "fullscreen"
	_cache["res_full"] = Vector2i.ZERO
	_cache["res_window"] = WINDOWED_DEFAULT
	_cache["render_scale"] = default_render_scale()
	_save()
	apply_display()


## Pone el modo, el tamaño de la ventana (centrada) y la escala 3D. La escala es del viewport raíz: sobrevive a los cambios de escena.
static func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if can_change_window():
		var target: int = _mode_entry(window_mode())["mode"]
		if DisplayServer.window_get_mode() != target:
			DisplayServer.window_set_mode(target as DisplayServer.WindowMode)
		if not is_fullscreen():
			var size := resolution()
			var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			var spot := usable.position + (usable.size - size) / 2
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(Vector2i(spot.x, maxi(spot.y, usable.position.y + TITLE_BAR_MARGIN)))
	_apply_scale_3d()


static func _apply_scale_3d() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and DisplayServer.get_name() != "headless":
		tree.root.scaling_3d_scale = scale_3d()


# ---------- botones ----------

## Tecla (physical_keycode) que usa ahora la acción `id`.
static func key_of(id: String) -> int:
	_ensure_loaded()
	var entry := _entry(id)
	if entry.is_empty():
		return KEY_NONE
	return int(_cache["keys"].get(id, entry["default"]))


## Texto de la tecla para mostrar ("W", "Shift", "Espacio").
static func key_text(keycode: int) -> String:
	match keycode:
		KEY_SPACE:
			return "Espacio"
		KEY_SHIFT:
			return "Shift"
		KEY_CTRL:
			return "Ctrl"
		KEY_ALT:
			return "Alt"
		KEY_TAB:
			return "Tab"
		KEY_ENTER:
			return "Enter"
		KEY_UP:
			return "↑"
		KEY_DOWN:
			return "↓"
		KEY_LEFT:
			return "←"
		KEY_RIGHT:
			return "→"
	return OS.get_keycode_string(keycode as Key).to_upper()


static func key_label(id: String) -> String:
	return key_text(key_of(id))


## ¿Se puede usar esta tecla? (Esc y Enter quedan reservadas para los menús.)
static func is_allowed(keycode: int) -> bool:
	return keycode != KEY_NONE and keycode != KEY_ESCAPE and keycode != KEY_ENTER and keycode != KEY_KP_ENTER


## Reasigna `id` a `keycode`. Si otra acción ya usaba esa tecla, las dos se intercambian. Devuelve el id de la acción que se movió ("" si ninguna).
static func rebind(id: String, keycode: int) -> String:
	_ensure_loaded()
	var entry := _entry(id)
	if entry.is_empty() or not is_allowed(keycode):
		return ""
	var old := key_of(id)
	var swapped := ""
	for other: Dictionary in REBINDABLE:
		if other["id"] != id and key_of(other["id"]) == keycode:
			swapped = other["id"]
			_cache["keys"][swapped] = old
	_cache["keys"][id] = keycode
	_save()
	apply_bindings()
	return swapped


## Vuelve a las teclas de fábrica.
static func reset_bindings() -> void:
	_ensure_loaded()
	_cache["keys"] = {}
	_save()
	apply_bindings()


## Escribe las teclas del jugador en el InputMap (las acciones deben existir: GameFlow las crea antes).
static func apply_bindings() -> void:
	_ensure_loaded()
	for entry: Dictionary in REBINDABLE:
		var main := key_of(entry["id"])
		for action: String in entry["actions"]:
			if not InputMap.has_action(action):
				InputMap.add_action(action)
			InputMap.action_erase_events(action)
			_add_key(action, main)
			# las flechas siguen valiendo para moverse mientras la tecla principal sea la de fábrica de esa acción
			if main == int(entry["default"]):
				for extra: int in entry["extra"]:
					_add_key(action, extra)
			var mouse: Dictionary = entry.get("mouse", {})
			if mouse.has(action):  # el clic va siempre, aunque se cambie la tecla
				var click := InputEventMouseButton.new()
				click.button_index = int(mouse[action]) as MouseButton
				InputMap.action_add_event(action, click)


static func _add_key(action: String, keycode: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode as Key
	InputMap.action_add_event(action, event)
