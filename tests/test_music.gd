extends Node
## Audio opcional: sin archivos el juego queda en silencio (sin errores); con archivos suena.
##  - MusicManager lee assets/audio/music/<clave>.<ogg|wav|mp3> por nombre, con fundido cruzado y bucle;
##    "sala" cae a "paragsha" y los epílogos a "epilogue" si falta la clave exacta;
##  - la intro usa assets/audio/intro.<ogg|wav|mp3> aparte (no la carpeta de música) y la radio la corta con un fundido.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestMusic.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const MUSIC_DIR := "user://test_music"
const INTRO_DIR := "user://test_intro_audio"
const EMPTY_DIR := "user://test_music_empty"

var _sim_time := 0.0
var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	var music := MusicManager
	# Un nodo suelto hace de "escena actual": así un cambio de escena de GameFlow no se lleva esta prueba.
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage

	# --- Clave de cada estado del juego
	var expected := {
		GameFlow.State.INTRO: "", GameFlow.State.TERMINAL: "terminal", GameFlow.State.TAXI: "taxi",
		GameFlow.State.PARAGSHA: "paragsha", GameFlow.State.NEGOTIATION: "sala", GameFlow.State.ENDING: "sala",
		GameFlow.State.CREDITS: "credits",
	}
	if ConsequenceManager.get_ending_or_default() == "END_VERDADERO" and music.resolve("ending_verdadero") != "":
		expected[GameFlow.State.CREDITS] = "ending_verdadero"  # en el final verdadero la canción sigue durante los créditos
	for state: int in expected:
		if music.key_for_state(state) != expected[state]:
			return _fail("clave de música del estado %d: '%s' (esperada '%s')" % [state, music.key_for_state(state), expected[state]])
	ConsequenceManager.ending = "END_APAGADA"
	if music.key_for_state(GameFlow.State.EPILOGUE) != "epilogue_apagada":
		return _fail("el epílogo debía pedir la música de su final (%s)" % music.key_for_state(GameFlow.State.EPILOGUE))

	# --- Sin carpeta o sin archivos: silencio y sin errores
	music.fade_in = 0.3
	music.fade_out_seconds = 0.3
	music.music_dir = "user://no_existe_esta_carpeta"
	for key in ["menu", "terminal", "taxi", "paragsha", "sala", "epilogue_verdadero", "credits", ""]:
		music.play_for(key)
	if music.is_playing() or music.current_path != "":
		return _fail("sin carpeta de música no debía sonar nada")
	DirAccess.make_dir_recursive_absolute(EMPTY_DIR)
	music.music_dir = EMPTY_DIR
	music.play_for("terminal")
	if music.is_playing() or music.resolve("terminal") != "":
		return _fail("con la carpeta vacía no debía sonar nada")

	# --- Con archivos: se elige por nombre, con respaldo para sala y epílogos
	_make_wav(MUSIC_DIR + "/terminal.wav")
	_make_wav(MUSIC_DIR + "/paragsha.wav")
	_make_wav(MUSIC_DIR + "/epilogue.wav")
	_make_wav(MUSIC_DIR + "/epilogue_pazfria.wav")
	music.music_dir = MUSIC_DIR
	var checks := {
		"terminal": "terminal.wav", "taxi": "", "paragsha": "paragsha.wav", "sala": "paragsha.wav",
		"epilogue_verdadero": "epilogue.wav", "epilogue_pazfria": "epilogue_pazfria.wav", "menu": "", "": "",
	}
	for key: String in checks:
		var found: String = music.resolve(key)
		if found.get_file() != checks[key]:
			return _fail("clave '%s' resolvió '%s' (esperado '%s')" % [key, found.get_file(), checks[key]])

	# --- Suena con fundido de entrada, no se reinicia si resuelve al mismo archivo y se apaga con fundido
	music.play_for("terminal")
	var player: AudioStreamPlayer = music.active_player()
	await _wait(0.1)
	if not music.is_playing() or player.volume_db > music.volume_db - 1.0:
		return _fail("la música debía empezar con fundido de entrada (volumen %.1f dB)" % player.volume_db)
	await _wait(0.5)
	if absf(player.volume_db - music.volume_db) > 0.5:
		return _fail("tras el fundido el volumen debía ser %.1f dB (era %.1f)" % [music.volume_db, player.volume_db])
	music.play_for("paragsha")  # cruce: entra el otro reproductor
	var other: AudioStreamPlayer = music.active_player()
	if other == player:
		return _fail("el cambio de escena debía usar el otro reproductor (fundido cruzado)")
	music.play_for("sala")  # no existe sala.wav: sigue paragsha sin reiniciarse
	if music.active_player() != other or music.current_key != "sala":
		return _fail("'sala' sin archivo propio debía seguir con paragsha sin cortarla")
	await _wait(0.6)
	if player.playing:
		return _fail("el tema anterior debía apagarse tras el fundido de salida")
	music.play_for("taxi")  # sin archivo: se apaga lo que suene
	await _wait(0.6)
	if music.is_playing():
		return _fail("una clave sin archivo debía dejar la escena en silencio")
	music.play_for("terminal")
	music.fade_out(0.2)
	await _wait(0.4)
	if music.is_playing():
		return _fail("fade_out debía apagar la música")

	# --- El audio de la intro es aparte y opcional
	var silent: Node = (load("res://scenes/Intro.tscn") as PackedScene).instantiate()
	silent.audio_dir = EMPTY_DIR
	add_child(silent)
	await _wait(0.2)
	if silent.audio_started:
		return _fail("sin intro.ogg la intro debía seguir en silencio")
	silent.queue_free()
	await _wait(0.1)

	_make_wav(INTRO_DIR + "/intro.wav")
	var loud: Node = (load("res://scenes/Intro.tscn") as PackedScene).instantiate()
	loud.audio_dir = INTRO_DIR
	add_child(loud)
	await _wait(0.3)
	if not loud.audio_started or not loud._audio.playing:
		return _fail("con intro.* en la carpeta la intro debía reproducirlo")
	await _wait(loud.timings.intro_audio_swell + 0.3)  # el tema entra con un efecto de entrada (sube y se abre)
	if absf(loud._audio.volume_db - loud.timings.intro_audio_volume_db) > 0.5:
		return _fail("el volumen de la intro debía venir de intro_timings.tres")
	loud._fade_audio(0.2)
	await _wait(0.5)
	if loud._audio.playing:
		return _fail("la radio debía cortar el audio de la intro con un fundido")
	loud.queue_free()
	print("PASS  audio opcional: silencio sin archivos, música por nombre con fundido cruzado y respaldos, intro.* aparte")
	get_tree().quit(0)


## WAV de 1 s en silencio (16 bits, mono) para probar la carga de audio.
func _make_wav(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	var data := PackedByteArray()
	data.resize(22050 * 2)
	wav.data = data
	wav.save_to_wav(path)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 60.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  audio: ", reason)
	get_tree().quit(1)
