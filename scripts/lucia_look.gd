extends RefCounted
## Qué Lucía ve el jugador. En la primera partida (hasta llegar a un final) es la del inicio del proyecto (chaleco reflectante naranja,
## `lucia_vieja.scn`); desde la segunda partida es la nueva (`lucia.scn`, suéter con diseños). La carrera (VUELTA AL TAJO) siempre usa la nueva.
## La decisión se toma al empezar la partida (`begin_run`): terminar la primera no le cambia la Lucía del epílogo, solo la de la siguiente.
## Comparte user://progress.cfg con los códigos secretos y el minijuego: cada uno lee, cambia lo suyo y guarda.
## Para probar: `-- --lucia=nueva` o `-- --lucia=vieja` fuerza una de las dos.

const OLD_SCENE := "res://scenes/models/lucia_vieja.scn"
const NEW_SCENE := "res://scenes/models/lucia.scn"
## Altura (m) del punto al que apunta la cámara de los diálogos (SpeakerActor.focus_height): la nueva es 7.6 cm más alta.
const FACE_HEIGHT_OLD := 1.52
const FACE_HEIGHT_NEW := 1.6
const DEFAULT_PATH := "user://progress.cfg"

## Archivo de guardado (las pruebas lo cambian para no tocar el progreso real).
static var path := DEFAULT_PATH
## -1 sin decidir, 0 la del inicio, 1 la nueva.
static var _choice := -1


## Las pruebas headless no leen ni escriben el progreso del jugador (salvo que cambien `path`): siempre ven la del inicio.
static func _can_use_file() -> bool:
	return DisplayServer.get_name() != "headless" or path != DEFAULT_PATH


static func completed_once() -> bool:
	if not _can_use_file():
		return false
	var config := ConfigFile.new()
	config.load(path)
	return bool(config.get_value("game", "completed", false))


## Anota que el jugador llegó a un final. Vale desde la próxima partida.
static func mark_completed() -> void:
	if not _can_use_file():
		return
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("game", "completed", true)
	config.save(path)


## Decide la Lucía de esta partida (lo llama GameFlow al empezar).
static func begin_run() -> void:
	_choice = -1
	_choice = 1 if _forced_or_stored() else 0


static func use_new() -> bool:
	if _choice < 0:
		_choice = 1 if _forced_or_stored() else 0
	return _choice == 1


static func scene_path() -> String:
	return NEW_SCENE if use_new() else OLD_SCENE


static func face_height() -> float:
	return FACE_HEIGHT_NEW if use_new() else FACE_HEIGHT_OLD


static func _forced_or_stored() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == "--lucia=nueva":
			return true
		if arg == "--lucia=vieja":
			return false
	return completed_once()
