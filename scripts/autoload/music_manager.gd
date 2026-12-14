extends Node
## Música por escena. Lee assets/audio/music/<clave>.ogg (también .wav y .mp3), con fundidos al entrar y al salir
## y bucle. Sin archivos no hace nada (silencio, sin errores): el audio final se agrega después.
##
## Claves: menu, terminal, taxi, paragsha, sala (si falta, paragsha), epilogue_verdadero / _pazfria / _apagada /
## _orgullo (si falta, epilogue) y credits. La intro NO usa esta carpeta: usa assets/audio/intro.ogg (intro_level.gd).
## Fundidos y volumen: Content/Data/music_settings.tres.

const AssetFolder := preload("res://scripts/asset_folder.gd")
const SETTINGS_PATH := "res://Content/Data/music_settings.tres"

var music_dir := "res://assets/audio/music"
var fade_in := 1.5
var fade_out_seconds := 1.2
var volume_db := -6.0
## Clave pedida y archivo que realmente suena ("" = silencio).
var current_key := ""
var current_path := ""

var _players: Array[AudioStreamPlayer] = []
var _tweens: Array = [null, null]
var _active := 0


func _ready() -> void:
	if ResourceLoader.exists(SETTINGS_PATH):
		var settings: Resource = load(SETTINGS_PATH)
		fade_in = settings.fade_in
		fade_out_seconds = settings.fade_out
		volume_db = settings.volume_db
	for bus_name: String in [GameSettings.MUSIC_BUS, GameSettings.RADIO_BUS]:  # buses propios: el volumen de MÚSICA de OPCIONES > AUDIO los mueve enteros
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var bus := AudioServer.bus_count - 1
			AudioServer.set_bus_name(bus, bus_name)
			AudioServer.set_bus_send(bus, "Master")
			AudioServer.set_bus_volume_db(bus, GameSettings.audio_db("music"))
	GameSettings.sync_radio_mute()
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = GameSettings.MUSIC_BUS
		player.volume_db = -80.0
		add_child(player)
		_players.append(player)
	GameFlow.state_changed.connect(func(new_state: int, _old: int) -> void: play_for(key_for_state(new_state)))


func key_for_state(state: int) -> String:
	match state:
		GameFlow.State.TERMINAL:
			return "terminal"
		GameFlow.State.TAXI:
			return "taxi"
		GameFlow.State.PARAGSHA:
			return "paragsha"
		GameFlow.State.NEGOTIATION, GameFlow.State.ENDING:
			return "sala"
		GameFlow.State.EPILOGUE:
			return "epilogue_" + ConsequenceManager.get_ending_or_default().trim_prefix("END_").to_lower()
		GameFlow.State.CREDITS:
			# en el final verdadero la canción del final sigue sonando durante los créditos
			if ConsequenceManager.get_ending_or_default() == "END_VERDADERO" and resolve("ending_verdadero") != "":
				return "ending_verdadero"
			return "credits"
	return ""  # INTRO: lleva su propio audio


## Claves a probar, en orden, para una clave pedida.
func candidates(key: String) -> Array[String]:
	if key.begins_with("epilogue_"):
		return [key, "epilogue"]
	if key == "sala":
		return ["sala", "paragsha"]
	if key.begins_with("ending_"):  # la canción del final (ending_verdadero.*): la pone paragsha_level.gd al salir Nash
		return [key]
	return [key] if key != "" else []


## Ruta del primer archivo que exista para la clave (o sus alternativas); "" si no hay ninguno.
func resolve(key: String) -> String:
	for candidate in candidates(key):
		var path := AssetFolder.find_file(music_dir, candidate, AssetFolder.AUDIO_EXTS)
		if path != "":
			return path
	return ""


## Pone la música de la clave con fundido cruzado. Si resuelve al mismo archivo que ya suena no lo reinicia. `start_at` (s, >= 0)
## la arranca por ese punto (vuelta al principio si pasa del largo): la radio del taxi suena "en vivo".
func play_for(key: String, start_at := -1.0) -> void:
	current_key = key
	var path := resolve(key)
	if path == current_path:
		return
	current_path = path
	_fade(_active, -80.0, fade_out_seconds, true)
	if path == "":
		return
	var stream := AssetFolder.looped(AssetFolder.load_audio(path))
	if stream == null:
		current_path = ""
		return
	var next := 1 - _active
	_players[next].stream = stream
	_players[next].bus = GameSettings.RADIO_BUS if key.begins_with("radio") else GameSettings.MUSIC_BUS  # la radio se puede apagar; la música de la historia, no
	_players[next].volume_db = -80.0
	var length := stream.get_length()
	_players[next].play(fmod(start_at, length) if start_at >= 0.0 and length > 0.0 else 0.0)
	_fade(next, volume_db, fade_in if start_at < 0.0 else 0.35, false)
	_active = next


## Apaga la música actual con fundido (al cambiar de nivel); la escena nueva pide la suya al cargar.
func fade_out(seconds := -1.0) -> void:
	current_path = ""
	_fade(_active, -80.0, fade_out_seconds if seconds < 0.0 else seconds, true)


## Baja la música que suena `amount_db` dB (negativo) por debajo de su volumen normal, con fundido: bajo una llamada o un momento íntimo. `unduck` la devuelve.
func duck(amount_db: float, seconds := 0.8) -> void:
	_fade(_active, volume_db + amount_db, seconds, false)


func unduck(seconds := 2.0) -> void:
	_fade(_active, volume_db, seconds, false)


func is_playing() -> bool:
	return _players.size() == 2 and _players[_active].playing


func active_player() -> AudioStreamPlayer:
	return _players[_active]


func _fade(index: int, target_db: float, seconds: float, stop_when_done: bool) -> void:
	if _tweens[index] != null:
		(_tweens[index] as Tween).kill()
	var player := _players[index]
	if not player.playing:
		return
	var tween := create_tween()
	_tweens[index] = tween
	tween.tween_property(player, "volume_db", target_db, maxf(seconds, 0.01))
	if stop_when_done:
		tween.tween_callback(player.stop)


## Al cerrar se paran los temas y se sueltan sus streams (un .ogg sonando al salir quedaba "en uso" y Godot lo avisaba como error).
func _exit_tree() -> void:
	for player in _players:
		player.stop()
		player.stream = null
	if DisplayServer.get_name() == "headless":
		OS.delay_msec(150)  # el hilo de audio (dummy) suelta los playbacks parados en su siguiente mezcla
