extends Node
## Carga Content/Data/Dialogues.json y reproduce nodos de diálogo.
## Todo el guion vive en el JSON; aquí no hay líneas hardcodeadas.
##
## Campos de nodo que entiende (ver CLAUDE.md §5):
##   lines, next, choices, timeLimit, timeoutChoice, screenText, duration      (base)
##   call {caller, ring}   interfaz de llamada estilo GTA; ring = segundos de timbre antes de hablar
##   stakes {seconds, value, marker, subtitle}   panel "LO QUE ESTÁ EN JUEGO" antes de las opciones
##   translation           línea en lenguaje simple (se muestra mientras la Visión está activa)
##   vision                activa la Visión de Equilibrio mientras dura el nodo
##   zoom {texture, caption, at}   muestra una imagen ampliada (at: "start" | "end")
##   worthIt               muestra la pantalla "¿VALIÓ LA PENA?"
##   onStart / onFinish    emiten node_event(nombre) al empezar / terminar el nodo

signal node_started(node_id: String)
signal line_started(speaker: String, text: String, duration: float, thought: bool)
signal choices_presented(choices: Array, time_limit: float)
signal choice_made(choice: Dictionary, node_id: String)
signal screen_text(lines: Array, node_id: String)
signal node_finished(node_id: String)
signal dialogue_stopped
signal call_started(caller: String, node_id: String)
signal call_connected(node_id: String)
signal stakes_presented(stakes: Dictionary, node_id: String)
signal translation_changed(text: String, node_id: String)
signal vision_requested(active: bool, node_id: String)
signal zoom_requested(texture_path: String, caption: String, node_id: String)
signal worth_it_requested(node_id: String)
signal node_event(event_name: String, node_id: String)

const DIALOGUES_PATH := "res://Content/Data/Dialogues.json"
const PORTRAIT_PATH := "res://assets/portraits/%s.png"
## Audio opcional por línea. Se busca en orden; si no existe, se usa la duración por texto.
const VO_PATHS := ["res://Audio/VO/%s.wav", "res://Tools/out/VO/%s.wav"]

## Multiplicador de velocidad (las pruebas automáticas lo suben para no esperar).
var speed_scale := 1.0
var nodes: Dictionary = {}
var speakers: Dictionary = {}
## Pagos por final: fuente única para el panel de apuestas y "¿VALIÓ LA PENA?".
var endings: Dictionary = {}
var payoff_scale := {"company": 130, "workers": 100, "pasco": 200}
var current_node_id := ""
## Con quién se habla por teléfono mientras dura un nodo con "call" (vacío si no hay llamada).
var current_call_caller := ""

var _line_index := -1
var _awaiting_choice := false
var _portraits: Dictionary = {}
var _line_timer := Timer.new()
var _hold_timer := Timer.new()
var _choice_timer := Timer.new()
var _ring_timer := Timer.new()
var _stakes_timer := Timer.new()
var _voice := AudioStreamPlayer.new()


func _ready() -> void:
	for t in [_line_timer, _hold_timer, _choice_timer, _ring_timer, _stakes_timer]:
		t.one_shot = true
		add_child(t)
	_line_timer.timeout.connect(_advance_line)
	_hold_timer.timeout.connect(_finish_current_node)
	_choice_timer.timeout.connect(_on_choice_timeout)
	_ring_timer.timeout.connect(_begin_lines)
	_stakes_timer.timeout.connect(_present_choices)
	add_child(_voice)
	load_dialogues()


## (Re)lee el JSON. Útil para iterar el guion sin reiniciar el juego.
func load_dialogues() -> bool:
	nodes.clear()
	speakers.clear()
	endings.clear()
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
	return true


func has_node_id(node_id: String) -> bool:
	return nodes.has(node_id)


func is_playing() -> bool:
	return current_node_id != ""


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


## Retrato 2D de res://assets/portraits/<SPEAKER>.png, o null si no existe.
func get_portrait(speaker: String) -> Texture2D:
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
	current_node_id = node_id
	_line_index = -1
	_awaiting_choice = false
	var node: Dictionary = nodes[node_id]
	node_started.emit(node_id)
	var ring := _start_node_effects(node, node_id)
	if current_node_id != node_id:
		return true  # un listener arrancó otro nodo
	if ring > 0.0:
		_ring_timer.start(ring / speed_scale)
	else:
		_begin_lines()
	return true


func stop_dialogue() -> void:
	if current_node_id != "":
		_end_node_effects(current_node_id)
	_stop_timers()
	_voice.stop()
	current_node_id = ""
	_line_index = -1
	_awaiting_choice = false
	dialogue_stopped.emit()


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


func _stop_timers() -> void:
	for t in [_line_timer, _hold_timer, _choice_timer, _ring_timer, _stakes_timer]:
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
	if node.get("vision", false):
		vision_requested.emit(true, node_id)
	translation_changed.emit(str(node.get("translation", "")), node_id)  # "" limpia la línea anterior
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


func _emit_zoom(zoom: Dictionary, node_id: String) -> void:
	zoom_requested.emit(str(zoom.get("texture", "")), str(zoom.get("caption", "")), node_id)


func _begin_lines() -> void:
	var node: Dictionary = nodes.get(current_node_id, {})
	if node.has("call"):
		call_connected.emit(current_node_id)
	_advance_line()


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
	var node_id := current_node_id
	var screen: Array = node.get("screenText", [])
	if not screen.is_empty():
		screen_text.emit(screen, node_id)
	var zoom: Dictionary = node.get("zoom", {})
	if not zoom.is_empty() and str(zoom.get("at", "end")) == "end":
		_emit_zoom(zoom, node_id)

	var choices: Array = node.get("choices", [])
	if not choices.is_empty():
		# El panel "LO QUE ESTÁ EN JUEGO" va antes de las opciones y no gasta el tiempo de la decisión.
		var stakes: Dictionary = node.get("stakes", {})
		var delay := float(stakes.get("seconds", 0.0))
		if not stakes.is_empty() and delay > 0.0:
			stakes_presented.emit(stakes, node_id)
			_stakes_timer.start(delay / speed_scale)
		else:
			_present_choices()
		return

	var hold := float(node.get("duration", 0.0))
	if hold > 0.0:
		_hold_timer.start(hold / speed_scale)
	else:
		_finish_current_node()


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


func _on_choice_timeout() -> void:
	var node: Dictionary = nodes.get(current_node_id, {})
	var choices: Array = node.get("choices", [])
	if choices.is_empty():
		return
	choose(clampi(int(node.get("timeoutChoice", 0)), 0, choices.size() - 1))
