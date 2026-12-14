extends Node
## Carga Content/Data/Dialogues.json y reproduce nodos de diálogo.
## Todo el guion vive en el JSON; aquí no hay líneas hardcodeadas.
##
## Campos de nodo que entiende (ver CLAUDE.md §5):
##   lines, next, choices, timeLimit, timeoutChoice, screenText, duration      (base)
##   call {caller, ring}   interfaz de llamada estilo GTA; ring = segundos de timbre antes de hablar
##   stakes {seconds, value, marker, subtitle}   panel "LO QUE ESTÁ EN JUEGO" antes de las opciones
##   translation           línea en lenguaje simple (se muestra mientras la Visión está activa)
##   info, infoTag         texto extra bajo el subtítulo (siempre visible, con el rótulo `infoTag`, "MÁS INFO:" por defecto); el subtítulo
##                         se queda hasta que termina el nodo (usar `duration` para dar tiempo a leerlo)
##   vision                activa la Visión de Equilibrio mientras dura el nodo
##   zoom {texture, caption, at}   muestra una imagen ampliada (at: "start" | "end")
##   worthIt               muestra la pantalla "¿VALIÓ LA PENA?"
##   cinematic             el nodo es una cinemática: se puede saltar manteniendo ESPACIO 1 s
##   lingerSeconds         pausa (s) tras las líneas y antes de las apuestas/opciones (el plano del vidrio)
##   credits {lines, secondsPerImage, fade, endCard}   créditos (la UI avisa cuando terminan)
##   cards [{text, style}] tarjetas de texto sobre negro (las reproduce el nivel de la intro)
##   onStart / onFinish    emiten node_event(nombre) al empezar / terminar el nodo
##   effects               {thermometer, flags, memory}: se aplican al empezar el nodo (ConsequenceManager)
##   focus                 false = la cámara no corta a quien habla en este nodo (DialogueCamera)
## Por línea, además de id/speaker/text: thought, dry, shout, inner (voz interior con efecto), gain_db (dB de más para esa voz), anim, pause.
##
## ESPACIO (lo lee GameFlow): skip_line() pasa a la siguiente línea; fast_forward_cinematic() salta
## la cinemática completa acelerando los temporizadores hasta que aparece un nodo que no es cinemática.

signal node_started(node_id: String)
signal line_started(speaker: String, text: String, duration: float, thought: bool)
## La línea terminó (se cumplió su duración o se saltó). Va ANTES de la siguiente line_started: quien muestra algo solo
## mientras dura la línea (los subtítulos) lo oculta aquí, y así dura exactamente lo que dura su audio.
signal line_ended(speaker: String)
signal choices_presented(choices: Array, time_limit: float)
signal choice_made(choice: Dictionary, node_id: String)
signal screen_text(lines: Array, node_id: String)
signal node_finished(node_id: String)
signal dialogue_stopped
## El diálogo en curso se está cortando con un fundido (`fade_out_dialogue`): la voz baja y el subtítulo se desvanece en `seconds`.
signal dialogue_fading(seconds: float)
signal call_started(caller: String, node_id: String)
signal call_connected(node_id: String)
signal stakes_presented(stakes: Dictionary, node_id: String)
## El panel de apuestas terminó de aparecer (la UI llama a stakes_appeared): desde aquí corren la pausa de lectura
## ("seconds") y, después, el tiempo de la decisión.
signal stakes_ready(node_id: String)
signal translation_changed(text: String, node_id: String)
signal info_changed(text: String, tag: String, node_id: String)
signal vision_requested(active: bool, node_id: String)
signal zoom_requested(texture_path: String, caption: String, node_id: String)
signal worth_it_requested(node_id: String)
signal credits_requested(credits: Dictionary, node_id: String)
signal node_event(event_name: String, node_id: String)
## Poses que mantienen los personajes mientras dura un nodo ({HABLANTE: animación}, campo "poses"); vacío al terminar el nodo.
signal poses_changed(poses: Dictionary, node_id: String)
signal fast_forward_changed(active: bool)

const DIALOGUES_PATH := "res://Content/Data/Dialogues.json"
const PORTRAIT_PATH := "res://assets/portraits/%s.png"
const AssetFolder := preload("res://scripts/asset_folder.gd")
## Carpetas con las voces (<LineId>.wav), en orden de preferencia. Si no hay archivo, se usa la duración por texto.
const VO_DIRS := ["res://Audio/VO", "res://Tools/out/VO"]
## Cada carpeta puede traer un manifest.json {LineId: sha1(texto)[:12]} que escribe Tools/generate_voices.py. Si el texto
## del guion cambió después de generar la voz, esa voz es de OTRO texto y no se reproduce (el subtítulo y el audio
## nunca se descuadran): la línea sale con la duración estimada hasta regenerarla.
const VOICE_MANIFEST := "manifest.json"
## Bus de audio de la voz interior (pensamientos): pasa-altos + pasa-bajos suaves, sin reverberación.
const THOUGHT_BUS := "Pensamiento"
const INNER_BUS := "VozInterior"
## Lo máximo (s) que se alarga una línea con voz para no cortarle la cola al audio (latencia de salida del dispositivo).
const MAX_OUTPUT_LATENCY := 0.12
## Cola extra (s) tras la voz de la última línea de un nodo, antes de que el nodo siguiente corte el reproductor.
const LAST_LINE_TAIL := 0.45
## Cuánto se aceleran los temporizadores al saltar una cinemática.
const FAST_FORWARD_FACTOR := 40.0
## Si ninguna UI avisa que el panel de apuestas apareció, las opciones salen igual pasado este tiempo (s).
const STAKES_APPEAR_FALLBACK := 3.0

## Con `-- --no-voice` no se carga ningún .wav de voz: los diálogos duran lo estimado por texto. Lo usan las pruebas, para que
## no dependan de las voces generadas (que no se versionan).
var voice_enabled := not OS.get_cmdline_user_args().has("--no-voice")
## Carpetas de voces (las pruebas agregan la suya).
var voice_dirs: Array = VO_DIRS.duplicate()
## Líneas cuya voz se descartó por ser de otro texto (se avisa una sola vez por línea).
var stale_voices: Array[String] = []
## Multiplicador de velocidad (las pruebas automáticas lo suben para no esperar).
var speed_scale := 1.0
var nodes: Dictionary = {}
var speakers: Dictionary = {}
## Pagos por final: fuente única para el panel de apuestas y "¿VALIÓ LA PENA?".
var endings: Dictionary = {}
var payoff_scale := {"company": 130, "workers": 100, "pasco": 200}
var game_title := "GRAND THEORY AUTO: CERRO DE PASCO"
## Carteles de la protesta: [{"id", "text"}] (las texturas están en assets/signs/SIGN_<ID>.png).
var protest_signs: Array = []
var current_node_id := ""
## Con quién se habla por teléfono mientras dura un nodo con "call" (vacío si no hay llamada).
var current_call_caller := ""
## Animación pedida por la línea en curso (campo "anim" de la línea; vacío = la de hablar). La leen los SpeakerActor.
var current_line_anim := ""
## false = esta línea no acerca la cámara a quien habla (campo `"focus": false` de la línea; la del nodo vale para todas).
var current_line_focus := true
## true mientras se salta una cinemática (la UI se oculta y los temporizadores van acelerados).
var fast_forward := false

var _line_index := -1
var _awaiting_choice := false
var _waiting_external := false
var _awaiting_stakes := false
var _portraits: Dictionary = {}
var _line_timer := Timer.new()
var _hold_timer := Timer.new()
var _choice_timer := Timer.new()
var _ring_timer := Timer.new()
var _stakes_timer := Timer.new()
var _stakes_appear_timer := Timer.new()
## Pausa antes de mostrar las apuestas y las opciones (`lingerSeconds`): la cámara se toma su tiempo.
var _linger_timer := Timer.new()
var _voice := AudioStreamPlayer.new()
## Voces pedidas por adelantado (carga en hilo): al cerrar se recogen, si no quedan "en uso" en el cargador.
var _prefetched: PackedStringArray = []
## Volumen de la voz por tramos de ENV_STEP s (de la línea que suena) y caché por línea; ver `voice_level()`.
const ENV_STEP := 0.02
var _env := PackedFloat32Array()
var _envelopes: Dictionary = {}
var _line_msec := 0
var _manifests: Dictionary = {}


func _ready() -> void:
	for t in [_line_timer, _hold_timer, _choice_timer, _ring_timer, _stakes_timer, _stakes_appear_timer, _linger_timer]:
		t.one_shot = true
		t.ignore_time_scale = true  # la cámara lenta del facto de Nash (Q) no estira las líneas: la voz suena a velocidad normal
		add_child(t)
	_line_timer.timeout.connect(_on_line_timer)
	_hold_timer.timeout.connect(_finish_current_node)
	_choice_timer.timeout.connect(_on_choice_timeout)
	_ring_timer.timeout.connect(_begin_lines)
	_stakes_timer.timeout.connect(_present_choices)
	_stakes_appear_timer.timeout.connect(func() -> void: stakes_appeared(current_node_id))
	_linger_timer.timeout.connect(func() -> void: _present_stakes_or_choices(nodes.get(current_node_id, {}), current_node_id))
	add_child(_voice)
	_setup_thought_bus()
	load_dialogues()


## (Re)lee el JSON. Útil para iterar el guion sin reiniciar el juego.
func load_dialogues() -> bool:
	nodes.clear()
	speakers.clear()
	endings.clear()
	protest_signs = []
	_portraits.clear()
	var file := FileAccess.open(DIALOGUES_PATH, FileAccess.READ)
	if file == null:
		push_error("DialogueManager: no se pudo leer %s" % DIALOGUES_PATH)
		return false
	var data: Variant = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or not data.has("nodes"):
		push_error("DialogueManager: JSON inválido en %s" % DIALOGUES_PATH)
		return false
	nodes = data["nodes"]
	speakers = data.get("speakers", {})
	endings = data.get("endings", {})
	payoff_scale = data.get("payoffScale", payoff_scale)
	game_title = str(data.get("gameTitle", game_title))
	protest_signs = data.get("protestSigns", [])
	return true


func has_node_id(node_id: String) -> bool:
	return nodes.has(node_id)


func is_playing() -> bool:
	return current_node_id != ""


## Tarjetas de texto de un nodo (la intro: "CERRO DE PASCO", "4,338 m.s.n.m."...).
func get_cards(node_id: String) -> Array:
	return nodes.get(node_id, {}).get("cards", [])


# ---------- Hablantes, retratos y finales ----------

## {"name": ..., "role": ...}. Acepta el formato antiguo (solo un String con el nombre).
func get_speaker_info(speaker: String) -> Dictionary:
	var info: Variant = speakers.get(speaker, null)
	if info is Dictionary:
		return info
	if info is String:
		return {"name": info, "role": ""}
	return {"name": speaker, "role": ""}


func get_speaker_name(speaker: String) -> String:
	return str(get_speaker_info(speaker).get("name", speaker))


func get_speaker_role(speaker: String) -> String:
	return str(get_speaker_info(speaker).get("role", ""))


## Nombre corto para el subtítulo ("Lucía"); si el JSON no trae `short`, el nombre completo.
func get_speaker_short(speaker: String) -> String:
	var info := get_speaker_info(speaker)
	return str(info.get("short", info.get("name", speaker)))


## Cargo abreviado de la tarjeta de llamada (`cardRole`); si falta, el cargo completo.
func get_speaker_card_role(speaker: String) -> String:
	var info := get_speaker_info(speaker)
	return str(info.get("cardRole", info.get("role", "")))


## Retrato 2D de res://assets/portraits/<SPEAKER>.png, o null si no existe.
func get_portrait(speaker: String) -> Texture2D:
	if speakers.get(speaker, {}).get("portrait", true) == false:
		return null  # los mineros hablan solo con texto, sin retrato
	if _portraits.has(speaker):
		return _portraits[speaker]
	var path := PORTRAIT_PATH % speaker
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_portraits[speaker] = tex
	return tex


func get_ending(ending_id: String) -> Dictionary:
	return endings.get(ending_id, {})


## Pasco = valor social = Empresa + Trabajadores.
static func ending_pasco(ending: Dictionary) -> int:
	return int(ending.get("company", 0)) + int(ending.get("workers", 0))


## Duración del audio si existe; si no, max(2.0, palabras x 0.38).
static func compute_line_duration(text: String, stream: AudioStream = null) -> float:
	if stream != null and stream.get_length() > 0.0:
		return stream.get_length()
	var words := text.split(" ", false).size()
	return maxf(2.0, words * 0.38)


# ---------- Reproducción ----------

func play_node(node_id: String) -> bool:
	if not nodes.has(node_id):
		push_warning("DialogueManager: nodo inexistente '%s'" % node_id)
		return false
	if current_node_id != "":
		_end_node_effects(current_node_id)  # un nodo nuevo reemplaza al que estaba en curso
	_stop_timers()
	_voice.stop()  # la voz del nodo anterior no se pisa con la del nuevo
	_waiting_external = false
	_awaiting_stakes = false
	var node: Dictionary = nodes[node_id]
	# El avance rápido solo atraviesa cinemáticas: al llegar a otra cosa, se detiene.
	if fast_forward and not bool(node.get("cinematic", false)):
		_set_fast_forward(false)
	current_node_id = node_id
	_line_index = -1
	_awaiting_choice = false
	node_started.emit(node_id)
	var ring := _start_node_effects(node, node_id)
	if current_node_id != node_id:
		return true  # un listener arrancó otro nodo
	if ring > 0.0:
		_ring_timer.start(maxf(_scaled(ring), 0.01))
	else:
		_begin_lines()
	return true


## Corta el diálogo en curso sin golpe: la voz baja y el subtítulo se desvanece en `seconds` y recién entonces se detiene. Sirve para pasar a
## otro momento (Lourdes recibe a Nash en cuanto entra a la oficina) sin dejar a los mineros hablando solos ni cortar una palabra de golpe.
## Si otro nodo toma la palabra durante el fundido no se detiene nada. Espera hasta que el diálogo quedó detenido.
func fade_out_dialogue(seconds := 0.45) -> void:
	var node_id := current_node_id
	if node_id == "":
		return
	var start_db := _voice.volume_db
	dialogue_fading.emit(seconds)
	var elapsed := 0.0
	while elapsed < seconds:
		await get_tree().process_frame
		if current_node_id != node_id:
			return
		elapsed += get_process_delta_time()
		_voice.volume_db = lerpf(start_db, -60.0, clampf(elapsed / seconds, 0.0, 1.0))
	stop_dialogue()
	_voice.volume_db = 0.0


func stop_dialogue() -> void:
	if current_node_id != "":
		_end_node_effects(current_node_id)
	_stop_timers()
	_voice.stop()
	_set_fast_forward(false)
	_waiting_external = false
	_awaiting_stakes = false
	current_node_id = ""
	_line_index = -1
	_awaiting_choice = false
	dialogue_stopped.emit()


## ¿Puede ESPACIO pasar a la siguiente línea? (no durante el panel de apuestas ni las opciones).
func can_advance() -> bool:
	return current_node_id != "" and not _awaiting_choice and not _waiting_external and not _awaiting_stakes \
		and _stakes_timer.is_stopped() and _linger_timer.is_stopped() \
		and (not _line_timer.is_stopped() or not _hold_timer.is_stopped() or not _ring_timer.is_stopped())


## Pasa a la siguiente línea ya (corta la voz). Si el nodo está en su pausa final, lo termina.
func skip_line() -> void:
	if not can_advance():
		return
	_voice.stop()
	if not _ring_timer.is_stopped():
		_ring_timer.stop()
		_begin_lines()
	elif not _line_timer.is_stopped():
		_line_timer.stop()
		_advance_line()
	elif not _hold_timer.is_stopped():
		_hold_timer.stop()
		_finish_current_node()


func current_node_is_cinematic() -> bool:
	return current_node_id != "" and bool(nodes.get(current_node_id, {}).get("cinematic", false))


## Salta la cinemática en curso: acelera los temporizadores hasta llegar a un nodo que no es cinemática
## (las opciones nunca se saltan). Los efectos de cada nodo (eventos, cambios de estado) se ejecutan igual.
func fast_forward_cinematic() -> void:
	if not current_node_is_cinematic():
		return
	_set_fast_forward(true)
	_voice.stop()
	if not _ring_timer.is_stopped():
		_ring_timer.stop()
		_begin_lines()
	elif not _line_timer.is_stopped():
		_line_timer.stop()
		_advance_line()
	elif not _hold_timer.is_stopped():
		_hold_timer.stop()
		_finish_current_node()


## La UI que tenía en espera al nodo (créditos) avisa que terminó.
func external_done(node_id := "") -> void:
	if _waiting_external and (node_id == "" or node_id == current_node_id):
		_waiting_external = false
		_finish_current_node()


## Llamado por la UI de opciones (base 0).
func choose(index: int) -> void:
	if not _awaiting_choice:
		return
	var node: Dictionary = nodes.get(current_node_id, {})
	var choices: Array = node.get("choices", [])
	if index < 0 or index >= choices.size():
		return
	var choice: Dictionary = choices[index]
	var done := current_node_id
	_awaiting_choice = false
	_choice_timer.stop()
	_end_node_effects(done)
	current_node_id = ""
	choice_made.emit(choice, done)
	if node.has("onFinish"):
		node_event.emit(str(node["onFinish"]), done)
	node_finished.emit(done)
	var next := str(choice.get("next", ""))
	if current_node_id == "" and next != "":
		play_node(next)


func _set_fast_forward(value: bool) -> void:
	if fast_forward != value:
		fast_forward = value
		fast_forward_changed.emit(value)


## Segundos reales para una duración del guion (velocidad de pruebas y avance rápido).
func _scaled(seconds: float) -> float:
	return seconds / (speed_scale * (FAST_FORWARD_FACTOR if fast_forward else 1.0))


func _stop_timers() -> void:
	for t in [_line_timer, _hold_timer, _choice_timer, _ring_timer, _stakes_timer, _stakes_appear_timer, _linger_timer]:
		t.stop()


## Efectos de presentación al empezar un nodo. Devuelve los segundos de timbre (0 si no es llamada).
func _start_node_effects(node: Dictionary, node_id: String) -> float:
	var ring := 0.0
	if node.has("onStart"):
		node_event.emit(str(node["onStart"]), node_id)
	var call: Dictionary = node.get("call", {})
	if not call.is_empty():
		current_call_caller = str(call.get("caller", ""))
		ring = float(call.get("ring", 0.0))
		call_started.emit(current_call_caller, node_id)
	ring = maxf(ring, float(node.get("lead", 0.0)))  # "lead": segundos de calma antes de la primera línea (una transición a negro, por ejemplo)
	if node.get("vision", false):
		vision_requested.emit(true, node_id)
	translation_changed.emit(str(node.get("translation", "")), node_id)  # "" limpia la línea anterior
	info_changed.emit(str(node.get("info", "")), str(node.get("infoTag", "MÁS INFO:")), node_id)
	if node.has("poses"):
		poses_changed.emit(node["poses"], node_id)
	var zoom: Dictionary = node.get("zoom", {})
	if not zoom.is_empty() and str(zoom.get("at", "end")) == "start":
		_emit_zoom(zoom, node_id)
	if node.get("worthIt", false):
		worth_it_requested.emit(node_id)
	return ring


func _end_node_effects(node_id: String) -> void:
	var node: Dictionary = nodes.get(node_id, {})
	if node.get("vision", false):
		vision_requested.emit(false, node_id)
	if node.has("call"):
		current_call_caller = ""
	if node.has("poses"):
		poses_changed.emit({}, node_id)


func _emit_zoom(zoom: Dictionary, node_id: String) -> void:
	zoom_requested.emit(str(zoom.get("texture", "")), str(zoom.get("caption", "")), node_id)


func _begin_lines() -> void:
	var node: Dictionary = nodes.get(current_node_id, {})
	if node.has("call"):
		call_connected.emit(current_node_id)
	_advance_line()


## Fin del tiempo de una línea. Un tirón del juego (cargar una escena grande justo al empezar, como el epílogo) gasta el temporizador de golpe
## mientras la voz apenas va por la mitad: si la voz sigue sonando se espera a que termine (nunca se le corta la frase al locutor).
## Solo a velocidad normal y con ventana: las pruebas (headless) simulan el tiempo más rápido que el audio y aceleran los diálogos a propósito; la que
## comprueba esto (TestVoiceHitch) enciende `wait_for_voice`.
var wait_for_voice := DisplayServer.get_name() != "headless"


func _on_line_timer() -> void:
	if wait_for_voice and speed_scale <= 1.0 and not fast_forward and _voice.playing and _voice.stream != null:
		var remaining := _voice.stream.get_length() - _voice.get_playback_position()
		if remaining > 0.08:
			_line_timer.start(remaining + 0.06)
			return
	_advance_line()


func _advance_line() -> void:
	var node: Dictionary = nodes.get(current_node_id, {})
	if node.is_empty():
		return
	var lines: Array = node.get("lines", [])
	var gap := 0.0
	var gap_node := current_node_id
	if _line_index >= 0 and _line_index < lines.size():
		line_ended.emit(str(lines[_line_index].get("speaker", "")))
		gap = float(lines[_line_index].get("pause", 0.0))  # silencio tras la línea (campo "pause" del JSON)
	_line_index += 1
	if gap > 0.0 and _line_index < lines.size():
		var waiting_index := _line_index
		await get_tree().create_timer(gap / maxf(speed_scale, 0.01), true, false, true).timeout
		if current_node_id != gap_node or _line_index != waiting_index:
			return  # el diálogo se paró o cambió durante el silencio
		_play_line(lines[_line_index])
		return
	if _line_index < lines.size():
		_play_line(lines[_line_index])
		return
	_finish_lines(node)


func _play_line(line: Dictionary) -> void:
	var text := str(line.get("text", ""))
	var thought := bool(line.get("thought", false))
	var stream := _load_voice(str(line.get("id", "")), text)
	var duration := compute_line_duration(text, stream)
	var hold := duration
	if stream != null and not fast_forward:
		_voice.bus = THOUGHT_BUS if thought and not bool(line.get("dry", false)) else "Master"  # "dry": pensamiento sin efecto en la voz
		_voice.volume_db = float(line.get("gain_db", 0.0)) + GameSettings.audio_db("voice")  # VOCES de OPCIONES > AUDIO; "gain_db": más volumen para una línea (los pensamientos de Nash manejando)
		if bool(line.get("inner", false)):  # "inner": la idea nace dentro de la cabeza (latido, soplo y voz con eco de cuarto chico)
			_voice.bus = INNER_BUS
			Sfx.play("inner_voice", -9.0)
		_voice.stream = stream
		_env = _envelope_of(str(line.get("id", "")), stream)
		_voice.play()
		# La cola del audio tarda en salir por el dispositivo: sin esta holgura la línea siguiente se la cortaría.
		hold += minf(AudioServer.get_output_latency(), MAX_OUTPUT_LATENCY)
		# La última línea de un nodo se corta con el `stop()` del nodo siguiente (la llamada, otra escena): se le da más cola
		# para que la última palabra ("...baja al tajo") salga entera.
		var node_lines: Array = nodes.get(current_node_id, {}).get("lines", [])
		if _line_index >= node_lines.size() - 1:
			hold += LAST_LINE_TAIL
	else:
		_voice.stop()
		_env = PackedFloat32Array()
	_line_msec = Time.get_ticks_msec()
	current_line_anim = str(line.get("anim", ""))
	current_line_focus = bool(line.get("focus", true))
	line_started.emit(str(line.get("speaker", "")), text, duration, thought)
	_line_timer.start(maxf(_scaled(hold), 0.01))
	_prefetch_next_voice()


## Volumen (0-1) de la voz de la línea en curso ahora mismo. Lo usan la cabeza del hablante y el retrato del subtítulo.
## Con el audio real sigue su envolvente; sin voz (o con --no-voice) simula el ritmo del habla para que la línea no quede inmóvil.
func voice_level() -> float:
	if _line_timer.is_stopped():
		return 0.0
	if _voice.playing and not _env.is_empty():
		var i := clampi(int(_voice.get_playback_position() / ENV_STEP), 0, _env.size() - 1)
		return _env[i]
	var t := float(Time.get_ticks_msec() - _line_msec) / 1000.0
	return clampf(absf(sin(t * 11.0)) * (0.55 + 0.45 * sin(t * 3.7)) , 0.0, 1.0) * 0.85


## Envolvente de volumen de un .wav de 16 bits (un valor por ENV_STEP s, normalizado y suavizado); vacía si no es un WAV de 16 bits.
func _envelope_of(line_id: String, stream: AudioStream) -> PackedFloat32Array:
	if _envelopes.has(line_id):
		return _envelopes[line_id]
	var env := PackedFloat32Array()
	var wav := stream as AudioStreamWAV
	if wav != null and wav.format == AudioStreamWAV.FORMAT_16_BITS and wav.data.size() > 4:
		var data := wav.data
		var channels := 2 if wav.stereo else 1
		var frames := data.size() / (2 * channels)
		var window := maxi(int(wav.mix_rate * ENV_STEP), 1)
		var peak := 0.001
		var at := 0
		while at < frames:
			var end := mini(at + window, frames)
			var sum := 0.0
			var count := 0
			var f := at
			while f < end:
				var s := float(data.decode_s16(f * 2 * channels)) / 32768.0
				sum += s * s
				count += 1
				f += 4  # una de cada cuatro muestras alcanza para el volumen
			var rms := sqrt(sum / maxf(count, 1))
			env.append(rms)
			peak = maxf(peak, rms)
			at = end
		var smooth := 0.0
		for k in env.size():
			var target := clampf(env[k] / (peak * 0.8), 0.0, 1.0)
			smooth = lerpf(smooth, target, 0.6)
			env[k] = smooth
	_envelopes[line_id] = env
	return env


## Pide cargar en segundo plano la voz de la línea que sigue: leer un .wav del disco duro justo al cambiar de línea
## congelaría un instante el cambio y descuadraría el audio del subtítulo.
func _prefetch_next_voice() -> void:
	var lines: Array = nodes.get(current_node_id, {}).get("lines", [])
	if not voice_enabled or fast_forward or _line_index + 1 >= lines.size():
		return
	var next_line: Dictionary = lines[_line_index + 1]
	for dir: String in voice_dirs:
		var path := dir.path_join(str(next_line.get("id", "")) + ".wav")
		if ResourceLoader.exists(path):
			if voice_matches_text(dir, str(next_line.get("id", "")), str(next_line.get("text", ""))):
				ResourceLoader.load_threaded_request(path)
				_prefetched.append(path)
			return


## La voz de una línea, o null si no hay archivo, las voces están apagadas o el archivo es de otro texto.
func _load_voice(line_id: String, text := "") -> AudioStream:
	if line_id == "" or not voice_enabled:
		return null
	for dir: String in voice_dirs:
		var path := dir.path_join(line_id + ".wav")
		if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
			continue
		if text != "" and not voice_matches_text(dir, line_id, text):
			if not stale_voices.has(line_id):
				stale_voices.append(line_id)
				push_warning("DialogueManager: la voz de %s es de otro texto (cambió el guion); regenerar con Tools/generate_voices.py" % line_id)
			continue
		return AssetFolder.load_audio(path)
	return null


## ¿La voz de `line_id` en `dir` se generó con este texto? Sin manifest (o sin entrada) se acepta.
func voice_matches_text(dir: String, line_id: String, text: String) -> bool:
	if not _manifests.has(dir):
		var manifest := {}
		var file := FileAccess.open(dir.path_join(VOICE_MANIFEST), FileAccess.READ)
		if file != null:
			var data: Variant = JSON.parse_string(file.get_as_text())
			if data is Dictionary:
				manifest = data
		_manifests[dir] = manifest
	var recorded: Variant = (_manifests[dir] as Dictionary).get(line_id, null)
	return recorded == null or str(recorded) == text_hash(text)


## Huella del texto de una línea (la misma que calcula Tools/generate_voices.py: sha1 del UTF-8, 12 caracteres).
static func text_hash(text: String) -> String:
	return text.sha1_text().substr(0, 12)


## Bus de la voz interior (pensamientos): voz seca y cercana (sin eco ni reverberación, que sonaban mal); solo se recortan un poco
## los graves y los agudos extremos para que se distinga de lo dicho en voz alta.
func _setup_thought_bus() -> void:
	_setup_inner_bus()
	if AudioServer.get_bus_index(THOUGHT_BUS) != -1:
		return
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, THOUGHT_BUS)
	AudioServer.set_bus_send(bus, "Master")
	var high := AudioEffectHighPassFilter.new()
	high.cutoff_hz = 140.0
	var low := AudioEffectLowPassFilter.new()
	low.cutoff_hz = 6500.0
	for effect: AudioEffect in [high, low]:
		AudioServer.add_bus_effect(bus, effect)
	AudioServer.set_bus_volume_db(bus, -1.0)


## Bus de la voz "dentro de la cabeza" (líneas con `"inner": true`): más cerrada que el pensamiento común (sin graves ni agudos) y con un
## eco corto y oscuro, como un recuerdo que se oye hueco. Solo lo usan los pensamientos que tienen que sentirse especiales.
func _setup_inner_bus() -> void:
	if AudioServer.get_bus_index(INNER_BUS) != -1:
		return
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, INNER_BUS)
	AudioServer.set_bus_send(bus, "Master")
	var high := AudioEffectHighPassFilter.new()
	high.cutoff_hz = 200.0
	var low := AudioEffectLowPassFilter.new()
	low.cutoff_hz = 4200.0
	var room := AudioEffectReverb.new()
	room.room_size = 0.4
	room.damping = 0.75
	room.wet = 0.3
	room.dry = 0.85
	var echo := AudioEffectDelay.new()
	echo.dry = 1.0
	echo.tap1_active = true
	echo.tap1_delay_ms = 190.0
	echo.tap1_level_db = -14.0
	echo.tap2_active = false
	echo.feedback_active = true
	echo.feedback_delay_ms = 260.0
	echo.feedback_level_db = -20.0
	for effect: AudioEffect in [high, low, echo, room]:
		AudioServer.add_bus_effect(bus, effect)
	AudioServer.set_bus_volume_db(bus, -1.0)


## Bus por el que suena ahora la voz (lo comprueban las pruebas).
func voice_bus() -> String:
	return str(_voice.bus)


## ¿Está sonando la voz de una línea? (Sfx baja el resto del sonido mientras tanto).
func voice_playing() -> bool:
	return _voice.playing


func _finish_lines(node: Dictionary) -> void:
	var node_id := current_node_id
	var screen: Array = node.get("screenText", [])
	if not screen.is_empty():
		screen_text.emit(screen, node_id)
	var zoom: Dictionary = node.get("zoom", {})
	if not zoom.is_empty() and str(zoom.get("at", "end")) == "end":
		_emit_zoom(zoom, node_id)

	# Los créditos los dirige su UI (imágenes + tarjeta de texto): aquí solo se espera a que avise.
	if node.has("credits"):
		_waiting_external = true
		credits_requested.emit(node["credits"], node_id)
		return

	var choices: Array = node.get("choices", [])
	if not choices.is_empty():
		# `lingerSeconds`: antes de mostrar nada, la cámara se toma su tiempo (el plano del vidrio con la matriz).
		var linger := float(node.get("lingerSeconds", 0.0))
		if linger > 0.0:
			_linger_timer.start(maxf(_scaled(linger), 0.01))
		else:
			_present_stakes_or_choices(node, node_id)
		return

	var hold := float(node.get("duration", 0.0))
	if hold > 0.0:
		_hold_timer.start(maxf(_scaled(hold), 0.01))
	else:
		_finish_current_node()


## El panel "LO QUE ESTÁ EN JUEGO" va antes de las opciones. La decisión no empieza hasta que el panel terminó de
## aparecer (stakes_appeared) y pasó la pausa de lectura ("seconds"): entonces salen las opciones y corre su tiempo.
func _present_stakes_or_choices(node: Dictionary, node_id: String) -> void:
	if node_id != current_node_id:
		return
	var stakes: Dictionary = node.get("stakes", {})
	if not stakes.is_empty():
		_awaiting_stakes = true
		stakes_presented.emit(stakes, node_id)
		if _awaiting_stakes:  # (un listener pudo detener el diálogo)
			_stakes_appear_timer.start(STAKES_APPEAR_FALLBACK / speed_scale)
	else:
		_present_choices()


## La UI avisa que el panel de apuestas terminó de aparecer: ahora empieza la pausa de lectura y luego las opciones.
func stakes_appeared(node_id: String) -> void:
	if not _awaiting_stakes or node_id != current_node_id:
		return
	_awaiting_stakes = false
	_stakes_appear_timer.stop()
	stakes_ready.emit(node_id)
	var delay := float(nodes.get(node_id, {}).get("stakes", {}).get("seconds", 0.0))
	if delay > 0.0:
		_stakes_timer.start(delay / speed_scale)
	else:
		_present_choices()


func _present_choices() -> void:
	var node: Dictionary = nodes.get(current_node_id, {})
	var choices: Array = node.get("choices", [])
	if choices.is_empty():
		return
	_awaiting_choice = true
	var limit := float(node.get("timeLimit", 0.0))
	choices_presented.emit(choices, limit)
	if limit > 0.0:
		_choice_timer.start(limit / speed_scale)


func _finish_current_node() -> void:
	var node: Dictionary = nodes.get(current_node_id, {})
	var done := current_node_id
	var next := str(node.get("next", ""))
	_end_node_effects(done)
	current_node_id = ""
	if node.has("onFinish"):
		node_event.emit(str(node["onFinish"]), done)
	node_finished.emit(done)
	# Si un listener ya arrancó otro nodo, no pisarlo con el encadenado.
	if current_node_id == "" and next != "":
		play_node(next)
	elif current_node_id == "":
		_set_fast_forward(false)  # fin de la cadena: ya no hay nada que saltar


func _on_choice_timeout() -> void:
	var node: Dictionary = nodes.get(current_node_id, {})
	var choices: Array = node.get("choices", [])
	if choices.is_empty():
		return
	choose(clampi(int(node.get("timeoutChoice", 0)), 0, choices.size() - 1))


## Al cerrar se suelta la voz en curso (si no, su .wav queda "en uso" al salir).
func _exit_tree() -> void:
	_voice.stop()
	_voice.stream = null
	if DisplayServer.get_name() == "headless":
		OS.delay_msec(150)  # como en Sfx: el hilo de audio (dummy) suelta los playbacks parados en su siguiente mezcla
	for path in _prefetched:
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)  # espera y suelta la carga pendiente
	_prefetched.clear()
