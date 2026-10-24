extends Node
## Sincronía entre voz y subtítulos, y la voz interior de los pensamientos:
##  * cada subtítulo dura exactamente lo que dura su audio (la duración que anuncia DialogueManager es la del .wav y la línea
##    termina a esa hora, salvo la holgura de la latencia de salida), y la siguiente línea arranca en el mismo fotograma;
##  * una voz generada con OTRO texto (el guion cambió; ver manifest.json de Tools/generate_voices.py) no se reproduce: la línea
##    sale con la duración estimada en vez de descuadrarse;
##  * un pensamiento suena por el bus "Pensamiento" (voz interior) y se ve en cursiva, con otro color y "piensa" junto al nombre;
##  * saltar una línea corta su voz.
## Los .wav de la prueba se escriben en user:// (no dependen de las voces reales).
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestVoiceSync.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const DIR := "user://test_vo"
const NODE_ID := "ZZ_SYNC"
const LINES := [
	{"id": "ZZ_SYNC_01", "speaker": "WILMER", "text": "Primera línea con voz.", "seconds": 0.8},
	{"id": "ZZ_SYNC_02", "speaker": "WILMER", "text": "Esto es un pensamiento.", "seconds": 1.3, "thought": true},
	{"id": "ZZ_SYNC_03", "speaker": "NASH", "text": "El guion cambió después de grabar esta voz.", "seconds": 0.55},
	{"id": "ZZ_SYNC_04", "speaker": "NASH", "text": "Esta línea no tiene archivo de voz.", "seconds": 0.0},
]

var _events: Array = []  # [tipo, índice, tiempo]
var _bus_at_start: Array[String] = []
var _playing_at_start: Array[bool] = []
var _box_visible_at_start: Array[bool] = []
var _sim_time := 0.0
var _index := -1
var _done := false


func _ready() -> void:
	DialogueManager.voice_enabled = true
	DialogueManager.speed_scale = 1.0
	_write_voices()
	DialogueManager.voice_dirs.push_front(DIR)
	var lines: Array = []
	for spec: Dictionary in LINES:
		var line := {"id": spec["id"], "speaker": spec["speaker"], "text": spec["text"]}
		if spec.get("thought", false):
			line["thought"] = true
		lines.append(line)
	DialogueManager.nodes[NODE_ID] = {"lines": lines}
	var subtitles: CanvasLayer = GameFlow.get_node("Subtitles")
	var box: Control = subtitles.get_node("%SubtitleBox")
	var line_label: Label = subtitles.get_node("%LineLabel")
	var speaker_label: Label = subtitles.get_node("%SpeakerLabel")

	DialogueManager.line_started.connect(func(_s: String, _t: String, duration: float, thought: bool) -> void:
		_index += 1
		_events.append(["start", _index, _sim_time, duration])
		_bus_at_start.append(DialogueManager.voice_bus())
		_playing_at_start.append(DialogueManager._voice.playing)
		_box_visible_at_start.append(box.visible)
		if _index == 1:  # el pensamiento: cursiva, otro color y "piensa" junto al nombre
			await get_tree().process_frame
			_thought_style = [line_label.has_theme_font_override("font"), line_label.get_theme_color("font_color"), speaker_label.text + (" piensa" if subtitles.get_node("%SubtitleBox/TextBox/NameRow/ThinkLabel").visible else "")])
	DialogueManager.line_ended.connect(func(_s: String) -> void:
		_events.append(["end", _index, _sim_time, 0.0])
		_box_after_end = box.visible)
	DialogueManager.node_finished.connect(func(id: String) -> void:
		if id == NODE_ID:
			_finished_at = _sim_time
			_box_at_finish = box.visible)

	DialogueManager.play_node(NODE_ID)
	var waited := 0.0
	while _finished_at < 0.0 and waited < 12.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	_check(line_label)


var _thought_style: Array = []
var _box_after_end := true
var _box_at_finish := true
var _finished_at := -1.0


func _check(line_label: Label) -> void:
	if _finished_at < 0.0:
		return _fail("el nodo no terminó; eventos %s" % [_events])
	var frame := 1.0 / 60.0 + 0.001
	var starts: Array = _events.filter(func(e: Array) -> bool: return e[0] == "start")
	var ends: Array = _events.filter(func(e: Array) -> bool: return e[0] == "end")
	if starts.size() != 4 or ends.size() != 4:
		return _fail("debían ser 4 líneas con su inicio y fin (%d / %d)" % [starts.size(), ends.size()])

	# 1. Cada línea con voz dura lo que dura su audio, y la siguiente arranca en el mismo fotograma en que termina
	var max_hold: float = DialogueManager.MAX_OUTPUT_LATENCY + frame
	for i in 4:
		var spec: Dictionary = LINES[i]
		var announced: float = starts[i][3]
		var real: float = float(ends[i][2]) - float(starts[i][2])
		var want: float = float(spec["seconds"])
		if i >= 2:  # voz vieja (no se reproduce) o sin archivo: vale la estimación por palabras
			want = DialogueManager.compute_line_duration(str(spec["text"]))
		if absf(announced - want) > 0.01:
			return _fail("línea %d: duración anunciada %.3f s, esperada %.3f s" % [i + 1, announced, want])
		if real < announced - frame or real > announced + max_hold:
			return _fail("línea %d: duró %.3f s en pantalla y su audio dura %.3f s (holgura máx. %.3f)" % [i + 1, real, announced, max_hold])
		if i < 3 and absf(float(starts[i + 1][2]) - float(ends[i][2])) > frame:
			return _fail("la línea %d debía arrancar al terminar la %d (hueco %.3f s)" % [i + 2, i + 1, float(starts[i + 1][2]) - float(ends[i][2])])

	# 2. Voz vieja (otro texto): se descarta y se avisa; la que no tiene archivo usa la estimación
	if not DialogueManager.stale_voices.has("ZZ_SYNC_03") or DialogueManager.stale_voices.has("ZZ_SYNC_01"):
		return _fail("solo ZZ_SYNC_03 debía descartarse por ser de otro texto (descartadas: %s)" % [DialogueManager.stale_voices])
	if _playing_at_start != [true, true, false, false]:
		return _fail("debían sonar solo las líneas con voz vigente (sonando al empezar: %s)" % [_playing_at_start])

	# 3. Voz interior: el pensamiento sale por el bus "Pensamiento"; lo demás por Master
	if _bus_at_start[1] != DialogueManager.THOUGHT_BUS or _bus_at_start[0] != "Master":
		return _fail("el pensamiento debía sonar por el bus '%s' y lo dicho por Master (buses: %s)" % [DialogueManager.THOUGHT_BUS, _bus_at_start])
	var bus := AudioServer.get_bus_index(DialogueManager.THOUGHT_BUS)
	if bus < 0 or AudioServer.get_bus_effect_count(bus) < 2:
		return _fail("el bus de la voz interior debía tener filtros (pasa-altos, pasa-bajos y reverberación)")
	# 4. Subtítulo del pensamiento: cursiva, color distinto y "piensa"
	if _thought_style.is_empty() or not bool(_thought_style[0]):
		return _fail("el pensamiento debía verse en cursiva")
	if (_thought_style[1] as Color).is_equal_approx(Color.WHITE) or not "piensa" in str(_thought_style[2]):
		return _fail("el pensamiento debía tener otro color y 'piensa' junto al nombre (%s)" % [_thought_style])
	# 5. El subtítulo se oculta al terminar la línea, no después
	if _box_after_end or _box_at_finish:
		return _fail("el subtítulo debía ocultarse apenas termina la línea (tras la última: %s)" % _box_after_end)
	if not _box_visible_at_start[1] or not _box_visible_at_start[2]:
		return _fail("el subtítulo debía estar a la vista al empezar cada línea")

	# 6. Saltar una línea corta su voz
	DialogueManager.play_node(NODE_ID)
	await get_tree().create_timer(0.2).timeout
	if not DialogueManager._voice.playing:
		return _fail("la voz de la primera línea debía estar sonando")
	DialogueManager.skip_line()
	await get_tree().process_frame
	if DialogueManager.voice_bus() != DialogueManager.THOUGHT_BUS or not DialogueManager._voice.playing:
		return _fail("al saltar debía empezar la voz de la línea siguiente (el pensamiento)")
	DialogueManager.skip_line()
	await get_tree().process_frame
	if DialogueManager._voice.playing and DialogueManager.voice_bus() == DialogueManager.THOUGHT_BUS:
		return _fail("al saltar el pensamiento debía callar su voz")
	DialogueManager.stop_dialogue()
	if DialogueManager._voice.playing:
		return _fail("al detener el diálogo no debía quedar voz sonando")
	line_label.queue_redraw()

	print("PASS  voz y subtítulos: cada línea dura lo que su audio (±1 fotograma), voz de otro texto descartada, pensamiento por el bus '%s' en cursiva" % DialogueManager.THOUGHT_BUS)
	_done = true
	get_tree().quit(0)


## Escribe los .wav de prueba (silencio PCM 16 bits, mono, 24 kHz) y el manifest (una voz con el texto cambiado).
func _write_voices() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var manifest := {}
	for spec: Dictionary in LINES:
		if float(spec["seconds"]) <= 0.0:
			continue
		_write_wav("%s/%s.wav" % [DIR, spec["id"]], float(spec["seconds"]))
		var recorded: String = str(spec["text"])
		if spec["id"] == "ZZ_SYNC_03":
			recorded = "El guion decía otra cosa cuando se grabó esta voz."
		manifest[spec["id"]] = DialogueManager.text_hash(recorded)
	var file := FileAccess.open("%s/%s" % [DIR, DialogueManager.VOICE_MANIFEST], FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest))
	file.close()


func _write_wav(path: String, seconds: float) -> void:
	var rate := 24000
	var samples := int(round(seconds * rate))
	var data := PackedByteArray()
	data.resize(samples * 2)  # silencio
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data.size())
	file.store_buffer("WAVEfmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1)  # PCM
	file.store_16(1)  # mono
	file.store_32(rate)
	file.store_32(rate * 2)
	file.store_16(2)
	file.store_16(16)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data.size())
	file.store_buffer(data)
	file.close()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 60.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  voz y subtítulos: ", reason)
	get_tree().quit(1)
