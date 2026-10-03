extends Node
## Carga Content/Data/Dialogues.json y reproduce nodos de diálogo.
## Todo el guion vive en el JSON; aquí no hay líneas hardcodeadas.

signal node_started(node_id: String)
signal line_started(speaker: String, text: String, duration: float, thought: bool)
signal choices_presented(choices: Array, time_limit: float)
signal choice_made(choice: Dictionary, node_id: String)
signal screen_text(lines: Array, node_id: String)
signal node_finished(node_id: String)

const DIALOGUES_PATH := "res://Content/Data/Dialogues.json"
## Audio opcional por línea. Se busca en orden; si no existe, se usa la duración por texto.
const VO_PATHS := ["res://Audio/VO/%s.wav", "res://Tools/out/VO/%s.wav"]

## Multiplicador de velocidad (las pruebas automáticas lo suben para no esperar).
var speed_scale := 1.0
var nodes: Dictionary = {}
var speakers: Dictionary = {}
var current_node_id := ""

var _line_index := -1
var _awaiting_choice := false
var _line_timer := Timer.new()
var _hold_timer := Timer.new()
var _choice_timer := Timer.new()
var _voice := AudioStreamPlayer.new()


func _ready() -> void:
	for t in [_line_timer, _hold_timer, _choice_timer]:
		t.one_shot = true
		add_child(t)
	_line_timer.timeout.connect(_advance_line)
	_hold_timer.timeout.connect(_finish_current_node)
	_choice_timer.timeout.connect(_on_choice_timeout)
	add_child(_voice)
	load_dialogues()


## (Re)lee el JSON. Útil para iterar el guion sin reiniciar el juego.
func load_dialogues() -> bool:
	nodes.clear()
	speakers.clear()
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
	return true


func has_node_id(node_id: String) -> bool:
	return nodes.has(node_id)


func is_playing() -> bool:
	return current_node_id != ""


func get_speaker_name(speaker: String) -> String:
	return speakers.get(speaker, speaker)


## Duración del audio si existe; si no, max(2.0, palabras x 0.38).
static func compute_line_duration(text: String, stream: AudioStream = null) -> float:
	if stream != null and stream.get_length() > 0.0:
		return stream.get_length()
	var words := text.split(" ", false).size()
	return maxf(2.0, words * 0.38)


func play_node(node_id: String) -> bool:
	if not nodes.has(node_id):
		push_warning("DialogueManager: nodo inexistente '%s'" % node_id)
		return false
	_stop_timers()
	current_node_id = node_id
	_line_index = -1
	_awaiting_choice = false
	node_started.emit(node_id)
	_advance_line()
	return true


func stop_dialogue() -> void:
	_stop_timers()
	_voice.stop()
	current_node_id = ""
	_line_index = -1
	_awaiting_choice = false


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
	current_node_id = ""
	choice_made.emit(choice, done)
	node_finished.emit(done)
	var next := str(choice.get("next", ""))
	if current_node_id == "" and next != "":
		play_node(next)


func _stop_timers() -> void:
	_line_timer.stop()
	_hold_timer.stop()
	_choice_timer.stop()


func _advance_line() -> void:
	var node: Dictionary = nodes.get(current_node_id, {})
	if node.is_empty():
		return
	_line_index += 1
	var lines: Array = node.get("lines", [])
	if _line_index < lines.size():
		_play_line(lines[_line_index])
		return
	_finish_lines(node)


func _play_line(line: Dictionary) -> void:
	var stream := _load_voice(str(line.get("id", "")))
	var text := str(line.get("text", ""))
	var duration := compute_line_duration(text, stream)
	if stream != null:
		_voice.stream = stream
		_voice.play()
	else:
		_voice.stop()
	line_started.emit(str(line.get("speaker", "")), text, duration, bool(line.get("thought", false)))
	_line_timer.start(maxf(duration / speed_scale, 0.01))


func _load_voice(line_id: String) -> AudioStream:
	if line_id == "":
		return null
	for pattern in VO_PATHS:
		var path: String = pattern % line_id
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null


func _finish_lines(node: Dictionary) -> void:
	var screen: Array = node.get("screenText", [])
	if not screen.is_empty():
		screen_text.emit(screen, current_node_id)

	var choices: Array = node.get("choices", [])
	if not choices.is_empty():
		_awaiting_choice = true
		var limit := float(node.get("timeLimit", 0.0))
		choices_presented.emit(choices, limit)
		if limit > 0.0:
			_choice_timer.start(limit / speed_scale)
		return

	var hold := float(node.get("duration", 0.0))
	if hold > 0.0:
		_hold_timer.start(hold / speed_scale)
	else:
		_finish_current_node()


func _finish_current_node() -> void:
	var node: Dictionary = nodes.get(current_node_id, {})
	var done := current_node_id
	var next := str(node.get("next", ""))
	current_node_id = ""
	node_finished.emit(done)
	# Si un listener ya arrancó otro nodo, no pisarlo con el encadenado.
	if current_node_id == "" and next != "":
		play_node(next)


func _on_choice_timeout() -> void:
	var node: Dictionary = nodes.get(current_node_id, {})
	var choices: Array = node.get("choices", [])
	if choices.is_empty():
		return
	choose(clampi(int(node.get("timeoutChoice", 0)), 0, choices.size() - 1))
