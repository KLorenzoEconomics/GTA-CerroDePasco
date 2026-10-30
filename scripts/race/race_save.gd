extends RefCounted
## Guardado del minijuego "VUELTA AL TAJO": qué finales vio el jugador (desbloquean la carrera), mejores tiempos y fantasma.
## Comparte user://progress.cfg con los códigos secretos (cheats.gd); cada uno lee, cambia lo suyo y guarda.
##
## FEATURE_RACE es el interruptor del minijuego: en false el menú no muestra nada, no se registran finales y GameFlow no
## puede entrar a la carrera. El juego principal no depende de nada de scripts/race/.

const FEATURE_RACE := true

const ENDINGS := ["END_VERDADERO", "END_PAZFRIA", "END_APAGADA", "END_ORGULLO"]
const ENDING_NAMES := {
	"END_VERDADERO": "Equilibrio",
	"END_PAZFRIA": "Paz fría",
	"END_APAGADA": "Ciudad apagada",
	"END_ORGULLO": "Orgullo",
}
const COVERS := {
	"END_VERDADERO": "res://assets/newspapers/FRONT_END_VERDADERO.png",
	"END_PAZFRIA": "res://assets/newspapers/FRONT_END_PAZFRIA.png",
	"END_APAGADA": "res://assets/newspapers/FRONT_END_APAGADA.png",
	"END_ORGULLO": "res://assets/newspapers/FRONT_END_ORGULLO.png",
}
## Qué logro es cada final y qué dice la tarjeta "FINAL X/4 DESBLOQUEADO": [nombre, descripción].
const ACHIEVEMENTS := {
	"END_VERDADERO": ["EQUILIBRIO ALCANZADO", "Cerraste el acuerdo que mejora a los dos lados: 8 % más cláusula de productividad (122 / 73)."],
	"END_PAZFRIA": ["PAZ FRÍA", "Firmaste con 4 %: el equilibrio de Nash. Estable, pero se perdieron 5 de valor social."],
	"END_APAGADA": ["CIUDAD APAGADA", "Humillar a Lucía convirtió un farol en una huelga de verdad."],
	"END_ORGULLO": ["ORGULLO", "El 8 % estuvo sobre la mesa toda la noche y nadie estiró la mano: venció el plazo."],
}
## Cada final que el jugador alcanza por primera vez le revela un truco, en este orden (el primero siempre es el auto negro): ver cheats.gd.
## Con el cuarto final se activa además VUELTA AL TAJO. [código, nombre, qué hace].
const REWARDS := [
	["CARRONEGRO", "EL AUTO NEGRO", "En el viaje a La Cruz manejas tú el auto negro de la intro."],
	["TOYOTITA", "CAMIONETA TOYOTA", "En el viaje a La Cruz manejas la camioneta Toyota."],
	["COMBIASESINA", "COMBI ASESINA", "En el viaje a La Cruz manejas la combi."],
	["CAMIONAZO", "BUS INTERPROVINCIAL", "Manejas el bus. Y se activa VUELTA AL TAJO."],
]
## Código que desbloquea VUELTA AL TAJO de una (menú o durante la partida) sin ver los 4 finales; queda guardado.
const CHEAT_CODES := ["VUELTAALTAJO", "TAJOLIBRE"]
const DEFAULT_PATH := "user://progress.cfg"
const GHOST_DIR := "user://"

## Archivo de guardado (las pruebas lo cambian para no tocar el progreso real).
static var path := DEFAULT_PATH
## Desbloqueo de desarrollo (código TAJOLIBRE en el menú o --race-unlock): dura la sesión, no se guarda.
static var dev_unlocked := false


static func enabled() -> bool:
	return FEATURE_RACE


## Las pruebas headless no escriben el progreso del jugador (salvo que cambien `path`).
static func _can_write() -> bool:
	return DisplayServer.get_name() != "headless" or path != DEFAULT_PATH


static func _load() -> ConfigFile:
	var config := ConfigFile.new()
	if _can_write():  # las pruebas headless no leen el progreso real del jugador (un guardado con los 4 finales les cambiaría el menú)
		config.load(path)
	return config


static func _save(config: ConfigFile) -> void:
	if _can_write():
		config.save(path)


# ---------- finales vistos ----------

static func seen_endings() -> Array[String]:
	var result: Array[String] = []
	var stored: Variant = _load().get_value("race", "endings", [])
	if stored is Array:
		for id: Variant in stored:
			if ENDINGS.has(str(id)) and not result.has(str(id)):
				result.append(str(id))
	return result


static func has_seen(ending: String) -> bool:
	return seen_endings().has(ending)


static func seen_count() -> int:
	return seen_endings().size()


## Registra un final alcanzado (lo llama GameFlow al llegar al epílogo o a la cartela del final verdadero).
static func record_ending(ending: String) -> void:
	if not FEATURE_RACE or not ENDINGS.has(ending):
		return
	var seen := seen_endings()
	if seen.has(ending):
		return
	seen.append(ending)
	var config := _load()
	config.set_value("race", "endings", seen)
	var pending := pending_announcements()  # la tarjeta "FINAL X/4 DESBLOQUEADO" sale al volver al menú
	pending.append(ending)
	config.set_value("race", "pending", pending)
	_save(config)


## Finales nuevos que todavía no se le anunciaron al jugador (la tarjeta de logro sale en el menú, tras los créditos).
static func pending_announcements() -> Array[String]:
	var result: Array[String] = []
	var stored: Variant = _load().get_value("race", "pending", [])
	if stored is Array:
		for id: Variant in stored:
			if ENDINGS.has(str(id)) and not result.has(str(id)):
				result.append(str(id))
	return result


static func clear_pending() -> void:
	var config := _load()
	config.set_value("race", "pending", [])
	_save(config)


## El truco que reveló un final (por el orden en que el jugador los fue alcanzando): {"code", "name", "text", "index"}; vacío si no lo ha visto.
static func reward_for(ending: String) -> Dictionary:
	var index := seen_endings().find(ending)
	if index < 0 or index >= REWARDS.size():
		return {}
	var reward: Array = REWARDS[index]
	return {"code": reward[0], "name": reward[1], "text": reward[2], "index": index}


## VUELTAALTAJO / TAJOLIBRE: desbloquea la carrera de una y queda guardado.
static func unlock_by_cheat() -> void:
	if not FEATURE_RACE:
		return
	var config := _load()
	config.set_value("race", "cheat", true)
	_save(config)


static func cheat_unlocked() -> bool:
	return bool(_load().get_value("race", "cheat", false))


static func is_unlocked() -> bool:
	return FEATURE_RACE and (dev_unlocked or OS.get_cmdline_user_args().has("--race-unlock") or cheat_unlocked() or seen_count() >= ENDINGS.size())


# ---------- tiempos ----------

## Mejor tiempo total (s) de un vehículo; 0 = sin récord.
static func best_total(vehicle: String) -> float:
	return float(_load().get_value("race_best", vehicle + "_total", 0.0))


static func best_lap(vehicle: String) -> float:
	return float(_load().get_value("race_best", vehicle + "_lap", 0.0))


## Guarda el resultado de una carrera. Devuelve {"record": bool (mejor total), "lap_record": bool (mejor vuelta)}.
static func submit(vehicle: String, total: float, laps: Array) -> Dictionary:
	var config := _load()
	var old_total := float(config.get_value("race_best", vehicle + "_total", 0.0))
	var old_lap := float(config.get_value("race_best", vehicle + "_lap", 0.0))
	var fastest := 0.0
	for lap_time: Variant in laps:
		fastest = float(lap_time) if fastest <= 0.0 else minf(fastest, float(lap_time))
	var record := old_total <= 0.0 or total < old_total
	var lap_record := fastest > 0.0 and (old_lap <= 0.0 or fastest < old_lap)
	if record:
		config.set_value("race_best", vehicle + "_total", total)
	if lap_record:
		config.set_value("race_best", vehicle + "_lap", fastest)
	if record or lap_record:
		_save(config)
	return {"record": record, "lap_record": lap_record, "previous": old_total}


# ---------- fantasma (la mejor carrera de cada vehículo: x, y, z, rumbo, cabeceo a 30 Hz) ----------

static func _ghost_file(vehicle: String) -> String:
	var base := path.get_base_dir() if path != DEFAULT_PATH else "user://"
	return base.path_join("tajo_ghost_%s%s.bin" % [vehicle, "" if path == DEFAULT_PATH else "_test"])


static func save_ghost(vehicle: String, frames: PackedFloat32Array) -> void:
	if not _can_write() or frames.is_empty():
		return
	var file := FileAccess.open(_ghost_file(vehicle), FileAccess.WRITE)
	if file != null:
		file.store_buffer(frames.to_byte_array())
		file.close()


static func load_ghost(vehicle: String) -> PackedFloat32Array:
	var file := FileAccess.open(_ghost_file(vehicle), FileAccess.READ)
	if file == null:
		return PackedFloat32Array()
	var bytes := file.get_buffer(file.get_length())
	file.close()
	return bytes.to_float32_array()


# ---------- medallas ----------

## Umbrales de la carrera completa (3 vueltas, s) por vehículo: [oro, plata, bronce]. Calibrados con el piloto automático de
## tests/taxi_bot.gd (`TestRace -- --calibrate`: una conducción limpia pegada al carril izquierdo, sin rival): taxi 69.8 s, bus 80.5,
## Toyota 66.6, combi 73.9, auto negro 67.7. Oro = ×1.03 del piloto (hay que cortar curvas por el interior y no rozar las barandas),
## plata = ×1.15 y bronce = ×1.35 (terminar sin grandes errores).
const MEDALS := {
	"taxi": [72.0, 80.5, 94.0],
	"bus": [83.0, 92.5, 109.0],
	"toyota": [68.5, 76.5, 90.0],
	"combi": [76.0, 85.0, 100.0],
	"negro": [70.0, 78.0, 91.5],
}


## "gold" / "silver" / "bronze" / "" para un tiempo total.
static func medal_for(vehicle: String, total: float) -> String:
	var limits: Array = MEDALS.get(vehicle, MEDALS["taxi"])
	if total <= 0.0:
		return ""
	if total <= float(limits[0]):
		return "gold"
	if total <= float(limits[1]):
		return "silver"
	if total <= float(limits[2]):
		return "bronze"
	return ""


static func format_time(seconds: float) -> String:
	if seconds <= 0.0:
		return "--:--.---"
	var minutes := int(seconds / 60.0)
	return "%d:%06.3f" % [minutes, seconds - minutes * 60.0]
