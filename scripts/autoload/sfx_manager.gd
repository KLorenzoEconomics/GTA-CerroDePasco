extends Node
## Efectos de sonido de todo el juego (autoload `Sfx`). La música va aparte (MusicManager) y las voces las reproduce DialogueManager.
##
## DÓNDE BUSCA CADA EFECTO (por nombre, sin importar mayúsculas ni extensión: .ogg, .wav o .mp3):
##   1. assets/audio/efectos/   los archivos de Kevin. Un archivo con el nombre de un efecto REEMPLAZA al sintético.
##   2. assets/audio/sfx/       los efectos sintéticos de Tools/make_sfx.py.
## Si el efecto no existe en ninguna carpeta simplemente no suena (sin errores).
##
## Los de la carpeta efectos/ y cuándo suenan:
##   WALK / RUN         pasos de Nash; cada vez que EMPIEZA a caminar o a correr (o cambia de uno a otro) el sonido se reinicia
##                      desde el principio, y se corta al detenerse (`footsteps`, llamado por player.gd).
##   lluvia_recortada   la lluvia de fondo: suena en cada escena con lluvia, apagada (filtro paso-bajo) dentro del auto, del lobby
##                      y de la sala, y se va con fundido al epílogo (`_update_ambience`). `rain_strength` la baja cuando escampa.
##   protesta           los mineros: se oyen en el patio de la empresa y, más lejos y apagados, en el lobby, la sala y la llegada
##                      del taxi; suben cuando la protesta se agita (`set_protest`, lo maneja paragsha_level.gd).
##
## REGLA: cada vez que una acción EMPIEZA su sonido empieza de cero: `play()` reinicia el reproductor si esa misma clave todavía
## suena (no apila copias) y `loop(..., restart := true)` reinicia un bucle. `stack := true` permite que se superpongan.
##
## Las capas continuas (lluvia, ciudad, protesta) viven entre escenas; los bucles de una escena (motor del taxi, ruido del auto de
## la intro...) se cortan solos al cambiar de escena (`_stop_scene_loops`).

const AssetFolder := preload("res://scripts/asset_folder.gd")

const DIRS: Array[String] = ["res://assets/audio/efectos", "res://assets/audio/sfx"]
const BUS_SFX := "Sfx"
const BUS_AMBIENT := "Ambiente"
const BUS_RAIN := "Lluvia"
const BUS_PROTEST := "Protesta"
const BUS_INTERIOR := "Interior"
const POOL_SIZE := 14
const SILENT_DB := -60.0

## Volumen del ambiente por modo de lluvia (dB) y corte del filtro paso-bajo (Hz): 20 500 = sin filtro.
const RAIN_MODES := {
	"off": {"db": SILENT_DB, "cut": 20500.0},
	"menu": {"db": -9.0, "cut": 3500.0},
	"out": {"db": -3.0, "cut": 20500.0},
	"taxi": {"db": -6.0, "cut": 6500.0},
	"car": {"db": -10.0, "cut": 1500.0},
	"indoor": {"db": -16.0, "cut": 1100.0},
	"office": {"db": -12.0, "cut": 2600.0},  # en la sala se oye caer la lluvia contra el ventanal
}
## Cuánto sube y baja la lluvia y el ambiente entre modos (dB por segundo) y qué tan rápido cambia el filtro.
const AMBIENT_RATE := 28.0

## Pasos: de dónde empieza cada uno (los dos archivos tienen un silencio de ~0.2 s antes del primer paso).
const STEP_START := 0.19
const STEP_DB := {"walk": -3.0, "run": -4.0}

var enabled := true
## Cuánto llueve (1 = la lluvia de siempre, 0 = escampó): la lluvia baja de volumen y se oye más lejana (paragsha_level.gd la
## baja con el truco CAFECONLUCIA). Cada escena nueva vuelve a 1.
var rain_strength := 1.0
## Efectos cargados (clave -> AudioStream o null si no existe) y su versión con bucle.
var _streams: Dictionary = {}
var _looped: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _loops: Dictionary = {}
var _scene_id := 0

# capas de ambiente
var _rain_mode := "off"
var _rain_db := SILENT_DB
var _rain_cut := 20500.0
var _protest_db := SILENT_DB
var _protest_target := SILENT_DB
var _protest_cut := 20500.0
var _protest_cut_target := 20500.0
var _protest_started := false
var _ambience_timer := 0.0
var _city_target := SILENT_DB
var _room_target := SILENT_DB
var _gait := 0
var _step_counts := {}
var _last_step := {}
var _last_thermo := -1.0
var _call_node := ""
var _skip_last := 0.0
var _skip_player: AudioStreamPlayer
var _bird_timer := 0.0
var _dawn_ending := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Sin ventana (modo headless, las pruebas) arrancan apagados: no hay dónde oírlos y un playback vivo al cerrar hace que Godot avise
	# "resources still in use". `--sfx` los fuerza (TestSfx) y `--no-sfx` los apaga siempre.
	var args := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	enabled = DisplayServer.get_name() != "headless" or "--sfx" in args
	if "--no-sfx" in args:
		enabled = false
	_setup_buses()
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = BUS_SFX
		add_child(player)
		_pool.append(player)
	_connect_signals()


## Al cerrar, suelta los efectos guardados: si no, Godot avisa "resources still in use at exit" (y las pruebas fallan).
func _exit_tree() -> void:
	for player in _pool:
		player.stop()
	for channel: String in _loops:
		(_loops[channel]["player"] as AudioStreamPlayer).stop()
	if DisplayServer.get_name() == "headless":
		OS.delay_msec(150)  # el hilo de audio (dummy) borra los playbacks parados o terminados en su siguiente mezcla; sin esto quedan "en uso"
	_skip_player = null
	_streams.clear()
	_looped.clear()


# ---------- buses ----------

func _setup_buses() -> void:
	_make_bus(BUS_SFX, 0.0, -1.0)
	_make_bus(BUS_AMBIENT, 0.0, -1.0)
	_make_bus(BUS_RAIN, 0.0, 20500.0)
	_make_bus(BUS_PROTEST, 0.0, 20500.0)
	_make_bus(BUS_INTERIOR, 0.0, 1800.0)
	# Limitador al final de todo: una voz con "gain_db" sobre el motor y la lluvia pasaba de 0 dBFS y se oía rota (saturada).
	var master := AudioServer.get_bus_index("Master")
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(master):
		has_limiter = has_limiter or AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter
	if not has_limiter:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -0.5
		limiter.release = 0.12
		AudioServer.add_bus_effect(master, limiter)


## Mientras suena una voz, todo lo demás (efectos, ambiente, lluvia, protesta, el interior del auto) baja DUCK_DB: los diálogos se
## entienden sin tener que subirles el volumen. Entra rápido y vuelve despacio, sin bombeo entre frase y frase.
const DUCK_DB := -6.0
const DUCK_BUSES: Array[String] = [BUS_SFX, BUS_AMBIENT, BUS_RAIN, BUS_PROTEST, BUS_INTERIOR]
var _duck := 0.0


func _update_duck(delta: float) -> void:
	var talking := DialogueManager.voice_playing()
	_duck = move_toward(_duck, DUCK_DB if talking else 0.0, (36.0 if talking else 7.0) * delta)
	for bus_name in DUCK_BUSES:
		var index := AudioServer.get_bus_index(bus_name)
		if index != -1:
			AudioServer.set_bus_volume_db(index, _duck + GameSettings.audio_db("effects"))  # EFECTOS de OPCIONES > AUDIO


## Crea el bus (si no existe) enviado a Master; con `cutoff` > 0 le pone un filtro paso-bajo.
func _make_bus(bus_name: String, volume_db: float, cutoff: float) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
	AudioServer.set_bus_volume_db(index, volume_db)
	if cutoff > 0.0:
		var filter := AudioEffectLowPassFilter.new()
		filter.cutoff_hz = cutoff
		filter.resonance = 0.5
		AudioServer.add_bus_effect(index, filter)


func _set_cutoff(bus_name: String, cutoff: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1 or AudioServer.get_bus_effect_count(index) == 0:
		return
	(AudioServer.get_bus_effect(index, 0) as AudioEffectLowPassFilter).cutoff_hz = cutoff


# ---------- carga ----------

## Ruta del efecto (o "" si no existe): primero la carpeta de Kevin, después los sintéticos.
func find_path(key: String) -> String:
	for dir in DIRS:
		var path := AssetFolder.find_file(dir, key, AssetFolder.AUDIO_EXTS)
		if path != "":
			return path
	return ""


func has(key: String) -> bool:
	return get_stream(key) != null


func get_stream(key: String) -> AudioStream:
	if _streams.has(key):
		return _streams[key]
	var stream := AssetFolder.load_audio(find_path(key))
	_streams[key] = stream
	return stream


func get_looped(key: String) -> AudioStream:
	if _looped.has(key):
		return _looped[key]
	var stream := AssetFolder.looped(get_stream(key))
	_looped[key] = stream
	return stream


# ---------- efectos sueltos ----------

## Reproduce el efecto una vez. Si la misma clave todavía suena la reinicia (no apila copias) salvo `stack`.
func play(key: String, volume_db := 0.0, pitch := 1.0, from := 0.0, bus := BUS_SFX, stack := false) -> AudioStreamPlayer:
	if not enabled:
		return null
	var stream := get_stream(key)
	if stream == null:
		return null
	var player: AudioStreamPlayer = null
	if not stack:
		for candidate in _pool:
			if candidate.playing and candidate.get_meta("key", "") == key:
				player = candidate
				break
	if player == null:
		player = _free_player()
	player.stop()
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.set_meta("key", key)
	player.play(from)
	return player


func is_playing(key: String) -> bool:
	for player in _pool:
		if player.playing and player.get_meta("key", "") == key:
			return true
	return false


func stop(key: String) -> void:
	for player in _pool:
		if player.playing and player.get_meta("key", "") == key:
			player.stop()


func _free_player() -> AudioStreamPlayer:
	var oldest: AudioStreamPlayer = _pool[0]
	for player in _pool:
		if not player.playing:
			return player
		if player.get_playback_position() > oldest.get_playback_position():
			oldest = player
	return oldest


## Efecto con posición (se oye más fuerte cerca de la cámara). Se borra solo al terminar.
func play_3d(key: String, position: Vector3, volume_db := 0.0, pitch := 1.0, max_distance := 45.0, delay := 0.0) -> AudioStreamPlayer3D:
	if not enabled:
		return null
	var stream := get_stream(key)
	var scene := get_tree().current_scene
	if stream == null or scene == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = BUS_SFX
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.max_distance = max_distance
	player.unit_size = 6.0
	player.finished.connect(player.queue_free)
	scene.add_child(player)
	player.global_position = position
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			if is_instance_valid(player):
				player.play())
	else:
		player.play()
	return player


## Efecto con posición pegado a un nodo (un auto, una puerta): se mueve con él.
func play_on(node: Node3D, key: String, volume_db := 0.0, pitch := 1.0, max_distance := 45.0) -> AudioStreamPlayer3D:
	if not enabled or node == null:
		return null
	var stream := get_stream(key)
	if stream == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = BUS_SFX
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.max_distance = max_distance
	player.unit_size = 6.0
	player.finished.connect(player.queue_free)
	node.add_child(player)
	player.play()
	return player


## Bucle con posición pegado a un nodo (motor de un auto, chisporroteo de un puesto). Lo borra su dueño.
func attach_loop_3d(node: Node3D, key: String, volume_db := 0.0, pitch := 1.0, max_distance := 45.0, unit_size := 6.0, bus := BUS_SFX) -> AudioStreamPlayer3D:
	if not enabled or node == null:
		return null
	var stream := get_looped(key)
	if stream == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.name = "Sfx_" + key
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.max_distance = max_distance
	player.unit_size = unit_size
	node.add_child(player)
	player.play(randf() * stream.get_length() * 0.5)  # los autos no suenan todos en fase (nunca cerca del final: un WAV con bucle puede cortarse ahí)
	return player


# ---------- bucles por canal ----------

## Pone el bucle `key` en el canal. Si ese canal ya suena esa clave solo ajusta volumen y tono (sin reiniciar), salvo
## `restart`, que lo empieza otra vez desde `from`. `persist`: sigue sonando al cambiar de escena.
func loop(channel: String, key: String, volume_db := 0.0, pitch := 1.0, fade := 0.35, bus := BUS_SFX, from := 0.0,
		restart := false, persist := false) -> AudioStreamPlayer:
	if not enabled:
		return null
	var existing: Dictionary = _loops.get(channel, {})
	if not existing.is_empty() and existing["key"] == key and not existing["stopping"] and not restart \
			and (existing["player"] as AudioStreamPlayer).playing:
		existing["target"] = volume_db
		(existing["player"] as AudioStreamPlayer).pitch_scale = pitch
		return existing["player"]
	if not existing.is_empty():
		_free_loop(channel)
	var stream := get_looped(key)
	if stream == null:
		return null
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	player.pitch_scale = pitch
	player.volume_db = SILENT_DB if fade > 0.0 else volume_db
	add_child(player)
	player.play(from)
	_loops[channel] = {"player": player, "key": key, "target": volume_db, "rate": 60.0 / maxf(fade, 0.02),
			"stopping": false, "persist": persist}
	return player


## Volumen y tono de un bucle en marcha (el motor lo llama en cada fotograma).
func set_loop(channel: String, volume_db: float, pitch := -1.0) -> void:
	var info: Dictionary = _loops.get(channel, {})
	if info.is_empty() or info["stopping"]:
		return
	info["target"] = volume_db
	if pitch > 0.0:
		(info["player"] as AudioStreamPlayer).pitch_scale = pitch


func loop_active(channel: String) -> bool:
	var info: Dictionary = _loops.get(channel, {})
	return not info.is_empty() and not info["stopping"]


func loop_key(channel: String) -> String:
	var info: Dictionary = _loops.get(channel, {})
	return "" if info.is_empty() or info["stopping"] else str(info["key"])


func stop_loop(channel: String, fade := 0.35) -> void:
	var info: Dictionary = _loops.get(channel, {})
	if info.is_empty():
		return
	info["stopping"] = true
	info["target"] = SILENT_DB
	info["rate"] = 60.0 / maxf(fade, 0.02)


func _free_loop(channel: String) -> void:
	var info: Dictionary = _loops.get(channel, {})
	if info.is_empty():
		return
	(info["player"] as AudioStreamPlayer).stop()
	(info["player"] as AudioStreamPlayer).queue_free()
	_loops.erase(channel)


## Corta los bucles de la escena anterior (motor, ruido del auto...). Los `persist` siguen.
func stop_scene_loops(fade := 0.5) -> void:
	for channel: String in _loops.keys():
		if not _loops[channel]["persist"]:
			stop_loop(channel, fade)


# ---------- pasos (WALK / RUN) ----------

## 0 = quieto, 1 = camina, 2 = corre. Cada vez que cambia el estado el sonido nuevo empieza de cero; al detenerse se corta.
func footsteps(gait: int) -> void:
	if gait == _gait:
		return
	_gait = gait
	if gait == 0:
		stop_loop("steps", 0.1)
		return
	var key := "run" if gait == 2 else "walk"
	loop("steps", key, STEP_DB[key], 1.0, 0.04, BUS_SFX, STEP_START, true, false)


func footsteps_state() -> int:
	return _gait


## Un paso suelto (el pie tocó el suelo): al azar entre los pasos cortados de WALK o RUN, sin repetir el anterior, con un poco de variación de
## tono y volumen. Sin esos cortes (no se corrió Tools/slice_steps.py) suena el bucle por tiempo de siempre.
func step(running: bool) -> void:
	var prefix := "step_run_" if running else "step_walk_"
	var count := _step_count(prefix)
	if count == 0:
		return
	var index := randi() % count + 1
	if count > 1 and index == _last_step.get(prefix, 0):
		index = index % count + 1
	_last_step[prefix] = index
	var base: float = STEP_DB["run" if running else "walk"]
	play(prefix + str(index), base + randf_range(-1.5, 1.0), randf_range(0.95, 1.05), 0.0, BUS_SFX, true)


func has_steps() -> bool:
	return _step_count("step_walk_") > 0 and _step_count("step_run_") > 0


func _step_count(prefix: String) -> int:
	if _step_counts.has(prefix):
		return _step_counts[prefix]
	var n := 0
	while has(prefix + str(n + 1)):
		n += 1
	_step_counts[prefix] = n
	return n


## Quejido de esfuerzo de Nash al saltar (su voz de ElevenLabs: nash_jump_1..3; Tools/generate_sfx.py).
func jump_grunt() -> void:
	var count := 0
	while has("nash_jump_" + str(count + 1)):
		count += 1
	if count > 0:
		play("nash_jump_" + str(randi() % count + 1), -3.0, randf_range(0.97, 1.03))


# ---------- protesta y ambiente ----------

## La protesta que se oye (archivo "protesta"): volumen en dB y corte del filtro (Hz) de lo que se oye a través de las paredes.
## `SILENT_DB` la apaga.
func set_protest(volume_db: float, cutoff := 20500.0) -> void:
	_protest_target = volume_db
	_protest_cut_target = cutoff


func protest_db() -> float:
	return _protest_db


func rain_mode() -> String:
	return _rain_mode


## Modo de la lluvia según la escena: afuera (cae sobre el jugador), apagada dentro del auto o de un edificio, o nada.
func _compute_mode() -> String:
	var scene := get_tree().current_scene
	if scene == null:
		return "off"
	var path := scene.scene_file_path
	if path.ends_with("MainMenu.tscn"):
		return "menu"
	match GameFlow.state:
		GameFlow.State.INTRO:
			return "car" if path.ends_with("Intro.tscn") else "off"
		GameFlow.State.TERMINAL:
			return "out" if _player_rain_on(scene) else "car"
		GameFlow.State.TAXI, GameFlow.State.RACE:
			return "taxi"
		GameFlow.State.EPILOGUE:
			# Ciudad apagada: «en la plaza solo se escucha la lluvia… y la rabia» (llueve y la multitud se oye; ver start_dawn)
			return "out" if _dawn_ending == "END_APAGADA" else "off"
		GameFlow.State.PARAGSHA, GameFlow.State.NEGOTIATION, GameFlow.State.ENDING:
			if _player_rain_on(scene):
				return "out"
			return "office" if scene.get("in_sala") == true else "indoor"
	return "off"


func _player_rain_on(scene: Node) -> bool:
	var rain := scene.get_node_or_null("Player/Rain") as GPUParticles3D
	return rain != null and rain.emitting


func _update_ambience(delta: float) -> void:
	var mode := _compute_mode()
	if mode != _rain_mode:
		_rain_mode = mode
	var info: Dictionary = RAIN_MODES[mode]
	var rain_target := float(info["db"])
	var cut_target := float(info["cut"])
	if rain_strength < 1.0:  # escampando: más baja y sin el siseo agudo (la lluvia fina suena lejos)
		rain_target = maxf(rain_target + linear_to_db(maxf(rain_strength, 0.0005)), SILENT_DB)
		cut_target = minf(cut_target, lerpf(2200.0, 20500.0, rain_strength * rain_strength))
	_rain_db = move_toward(_rain_db, rain_target, AMBIENT_RATE * delta)
	_rain_cut = lerpf(_rain_cut, cut_target, 1.0 - exp(-3.0 * delta))
	_set_cutoff(BUS_RAIN, _rain_cut)
	if _rain_db > SILENT_DB + 1.0:
		if not loop_active("rain") and has("lluvia_recortada"):
			var rain_stream := get_stream("lluvia_recortada")
			var start := randf() * maxf(rain_stream.get_length() - 120.0, 1.0)  # no empieza siempre igual
			loop("rain", "lluvia_recortada", _rain_db, 1.0, 0.0, BUS_RAIN, start, false, true)
		set_loop("rain", _rain_db)
		(_loops["rain"]["player"] as AudioStreamPlayer).volume_db = _rain_db  # el volumen lo dan estas curvas, no el fundido genérico
	elif loop_active("rain"):
		stop_loop("rain", 0.3)

	# ciudad de noche afuera, aire acondicionado adentro
	var city := SILENT_DB
	var room := SILENT_DB
	match mode:
		"out":
			city = -24.0
		"taxi":
			city = -28.0
		"indoor":
			room = -27.0
	if GameFlow.state == GameFlow.State.EPILOGUE:
		city = SILENT_DB if _dawn_ending == "END_APAGADA" else -30.0  # en la plaza en paro no se oye la ciudad: solo la lluvia y la gente
	_city_target = move_toward(_city_target, city, AMBIENT_RATE * delta)
	_room_target = move_toward(_room_target, room, AMBIENT_RATE * delta)
	_drive_persistent("city", "city_night", _city_target, BUS_AMBIENT)
	_drive_persistent("room", "room_tone", _room_target, BUS_AMBIENT)

	# protesta
	_protest_db = move_toward(_protest_db, _protest_target, AMBIENT_RATE * delta)
	_protest_cut = lerpf(_protest_cut, _protest_cut_target, 1.0 - exp(-4.0 * delta))
	_set_cutoff(BUS_PROTEST, _protest_cut)
	_drive_persistent("protest", "protesta", _protest_db, BUS_PROTEST)

	# epílogo: viento, camiones y pájaros según el final
	_update_dawn(delta)


func _drive_persistent(channel: String, key: String, volume_db: float, bus: String) -> void:
	if volume_db > SILENT_DB + 1.0:
		if not loop_active(channel) and has(key):
			var stream := get_stream(key)
			loop(channel, key, volume_db, 1.0, 0.0, bus, randf() * stream.get_length() * 0.5 if stream.get_length() > 20.0 else 0.0, false, true)
		if loop_active(channel):
			var info: Dictionary = _loops[channel]
			info["target"] = volume_db
			(info["player"] as AudioStreamPlayer).volume_db = volume_db
	elif loop_active(channel):
		stop_loop(channel, 0.4)


## Epílogo "PASCO, 6:00 A.M.": suena a lo que dice el locutor. Viento de la mañana, motores de camiones si el tajo trabaja y pájaros solo en
## los amaneceres tranquilos; en "Ciudad apagada" («el tajo amaneció mudo, los camiones parados, y en la plaza solo se escucha la lluvia… y la
## rabia») ni viento ni camiones ni ciudad: llueve (modo "out", ver _compute_mode) y la multitud en paro se oye con rabia.
## Los bucles son persistentes (si no, el cambio de escena los cortaba al primer fotograma); _update_dawn los apaga al salir del epílogo.
func start_dawn(ending: String) -> void:
	_dawn_ending = ending
	_bird_timer = 2.0
	var working := ending == "END_VERDADERO" or ending == "END_PAZFRIA" or ending == "END_ORGULLO"
	if ending != "END_APAGADA":
		loop("dawn_wind", "wind_dawn", -17.0, 1.0, 1.5, BUS_AMBIENT, 0.0, false, true)
	if working and ending != "END_ORGULLO":
		loop("dawn_trucks", "engine_diesel", -26.0, 0.7, 2.0, BUS_AMBIENT, 0.0, false, true)
	# las luces del tajo se encienden o se apagan en cascada 1.5 s después de empezar (dawn.gd)
	if ending == "END_APAGADA" or ending == "END_VERDADERO":
		var key := "lights_off" if ending == "END_APAGADA" else "lights_on"
		get_tree().create_timer(1.3).timeout.connect(func() -> void:
			if GameFlow.state == GameFlow.State.EPILOGUE:
				play(key, -5.0))
	var crowd := {"END_VERDADERO": -13.0, "END_ORGULLO": -10.0, "END_PAZFRIA": -30.0, "END_APAGADA": -13.0}
	set_protest(float(crowd.get(ending, SILENT_DB)), 5500.0)


func _update_dawn(delta: float) -> void:
	if GameFlow.state != GameFlow.State.EPILOGUE:
		if _dawn_ending != "":
			_dawn_ending = ""
			set_protest(SILENT_DB)
			stop_loop("dawn_wind", 0.6)
			stop_loop("dawn_trucks", 0.6)
		return
	if _dawn_ending == "END_VERDADERO" or _dawn_ending == "END_PAZFRIA":
		_bird_timer -= delta
		if _bird_timer <= 0.0:
			_bird_timer = randf_range(2.5, 6.0)
			play("bird_1" if randf() < 0.5 else "bird_2", -17.0, randf_range(0.9, 1.15), 0.0, BUS_AMBIENT, true)


# ---------- ciclo ----------

## Pausa (menú de pausa): los efectos en marcha —bucles de lluvia, motor, ambiente— se detienen sin perder su sitio. Sfx sigue vivo con el
## árbol pausado (process_mode ALWAYS), así que sus reproductores se pausan a mano.
func set_paused(on: bool) -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			(child as AudioStreamPlayer).stream_paused = on


func _process(delta: float) -> void:
	if not enabled or get_tree().paused:
		return
	var scene := get_tree().current_scene
	var id := scene.get_instance_id() if scene != null else 0
	if id != _scene_id:
		_scene_id = id
		_gait = 0  # el jugador de la escena nueva vuelve a avisar si camina
		rain_strength = 1.0
		stop_scene_loops(0.3)
	_ambience_timer += delta
	_update_ambience(delta)
	_update_duck(delta)
	var done: Array[String] = []
	for channel: String in _loops:
		var info: Dictionary = _loops[channel]
		var player := info["player"] as AudioStreamPlayer
		if not info["stopping"] and info["key"] != "lluvia_recortada" and not _managed(channel):
			player.volume_db = move_toward(player.volume_db, float(info["target"]), float(info["rate"]) * delta)
		elif info["stopping"]:
			player.volume_db = move_toward(player.volume_db, SILENT_DB, float(info["rate"]) * delta)
		if info["stopping"] and player.volume_db <= SILENT_DB + 0.5:
			done.append(channel)
	for channel in done:
		_free_loop(channel)


## Canales cuyo volumen escribe _update_ambience directamente.
func _managed(channel: String) -> bool:
	return channel == "rain" or channel == "city" or channel == "room" or channel == "protest"


# ---------- señales del juego ----------

func _connect_signals() -> void:
	DialogueManager.choices_presented.connect(func(_c: Array, _t: float) -> void: play("ui_choices_in", -6.0))
	DialogueManager.choice_made.connect(func(_c: Dictionary, _n: String) -> void: play("ui_select", -5.0))
	DialogueManager.stakes_presented.connect(func(_s: Dictionary, _n: String) -> void: play("stakes_in", -6.0))
	DialogueManager.zoom_requested.connect(func(_t: String, _c: String, _n: String) -> void: play("paper_rustle", -6.0))
	DialogueManager.worth_it_requested.connect(func(_n: String) -> void: play("reveal_whoosh", -6.0))
	DialogueManager.call_started.connect(_on_call_started)
	DialogueManager.call_connected.connect(_on_call_connected)
	DialogueManager.node_started.connect(_on_node_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.dialogue_stopped.connect(func() -> void:
		stop_loop("ring", 0.1)
		stop_loop("radio", 0.2))
	GameFlow.vision_changed.connect(func(active: bool) -> void: play("vision_on" if active else "vision_off", -5.0))
	GameFlow.prompt_changed.connect(func(is_shown: bool, _text: String) -> void:
		if is_shown:
			play("prompt_show", -14.0))
	GameFlow.transition_started.connect(func(_p: String, _s: int) -> void:
		play("whoosh_soft", -12.0)
		set_protest(SILENT_DB)  # la escena nueva vuelve a pedir la suya al cargar
		stop_scene_loops(0.6))
	GameFlow.skip_progress.connect(_on_skip_progress)
	ConsequenceManager.memory_notice.connect(func(_t: String) -> void: play("memory_sting", -5.0))
	ConsequenceManager.thermometer_changed.connect(_on_thermometer)
	MissionClock.warning_started.connect(func() -> void: play("alarm_warn", -8.0))
	MissionClock.deadline_passed.connect(func() -> void: play("bell_toll", -6.0))
	MissionClock.midnight_passed.connect(_on_midnight)


func _on_call_started(_caller: String, node_id: String) -> void:
	_call_node = node_id
	loop("ring", "phone_ring", -7.0, 1.0, 0.02, BUS_SFX, 0.0, true)


func _on_call_connected(_node_id: String) -> void:
	stop_loop("ring", 0.05)
	play("phone_connect", -6.0)


func _on_node_started(node_id: String) -> void:
	match node_id:
		"INTRO_01":  # el locutor: sintonizar la radio y un siseo de fondo mientras habla
			play("radio_tune", -10.0)
			loop("radio", "radio_hiss", -34.0, 1.0, 0.8, BUS_SFX)
		"END_VERDADERO":
			play("stamp_thud", -3.0, 1.0, 0.0, BUS_SFX)


func _on_node_finished(node_id: String) -> void:
	if node_id == "INTRO_01":
		stop_loop("radio", 0.5)
	if node_id != "" and node_id == _call_node:
		_call_node = ""
		stop_loop("ring", 0.05)
		play("phone_hangup", -8.0)


func _on_skip_progress(progress: float) -> void:
	if progress > 0.0 and _skip_last <= 0.0:
		_skip_player = play("skip_charge", -10.0)
	elif progress <= 0.0 and _skip_last > 0.0:
		if _skip_last >= 0.9:
			play("skip_done", -6.0)
		elif _skip_player != null and _skip_player.playing and _skip_player.get_meta("key", "") == "skip_charge":
			_skip_player.stop()
	_skip_last = progress


func _on_thermometer(value: float) -> void:
	var previous := _last_thermo
	_last_thermo = value
	if previous < 0.0 or absf(value - previous) < 0.5:
		return
	if GameFlow.state == GameFlow.State.PARAGSHA or GameFlow.state == GameFlow.State.NEGOTIATION or GameFlow.state == GameFlow.State.ENDING:
		play("thermo_up" if value > previous else "thermo_down", -9.0)


func _on_midnight() -> void:
	for i in 4:  # las doce campanadas serían eternas: cuatro bastan
		get_tree().create_timer(1.4 * i).timeout.connect(func() -> void: play("bell_toll", -4.0, 1.0, 0.0, BUS_SFX, true))
