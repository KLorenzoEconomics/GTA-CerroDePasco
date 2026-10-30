class_name GameSettings
extends RefCounted
## Ajustes del jugador (menú → OPCIONES), guardados en user://settings.cfg:
##  * sensibilidad del ratón (a pie y manejando),
##  * volumen (general, música, voces y efectos/ambiente; 0-1, 1 = el de fábrica),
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


## Cambia el archivo donde se guardan los ajustes (las pruebas usan otro para no pisar los del jugador) y vuelve a leerlo.
static func use_file(path: String) -> void:
	_path = path
	_loaded = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_cache = {"look": 1.0, "drive": 1.0, "keys": {}, "audio": {"master": 1.0, "music": 1.0, "voice": 1.0, "effects": 1.0}}
	var file := ConfigFile.new()
	if file.load(_path) != OK:
		return
	_cache["look"] = clampf(float(file.get_value("mouse", "look", 1.0)), LOOK_MIN, LOOK_MAX)
	_cache["drive"] = clampf(float(file.get_value("mouse", "drive", 1.0)), LOOK_MIN, LOOK_MAX)
	for audio_id: String in AUDIO_IDS:
		_cache["audio"][audio_id] = clampf(float(file.get_value("audio", audio_id, 1.0)), 0.0, 1.0)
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
	_save()
	apply_audio()


## Pone los volúmenes en los buses que ya existen (Master, música). Los demás se leen al sonar: la voz en cada línea y los efectos en cada fotograma
## (Sfx); los buses de música creados después arrancan con `audio_db("music")`.
static func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, audio_db("master"))
	for bus_name in [MUSIC_BUS, "IntroMusic"]:
		var index := AudioServer.get_bus_index(bus_name)
		if index != -1:
			AudioServer.set_bus_volume_db(index, audio_db("music"))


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
