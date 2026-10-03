extends Node
## Prueba automática de TERM_JALADORES (solo diálogo, sin escena de juego).
## Verifica que el nodo emite las 4 líneas con los hablantes y textos del JSON, que cada duración
## respeta max(2.0, palabras x 0.38) y que el nodo termina.
## Ejecutar:  Godot --headless --path . res://tests/TestJaladores.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const NODE_ID := "TERM_JALADORES"
const TIMEOUT_SECONDS := 10.0

var _lines: Array = []
var _finished := false


func _ready() -> void:
	DialogueManager.speed_scale = 50.0  # no esperar los ~17 s reales
	DialogueManager.line_started.connect(_on_line_started)
	DialogueManager.node_finished.connect(_on_node_finished)
	if not DialogueManager.play_node(NODE_ID):
		_fail("el nodo %s no existe en Dialogues.json" % NODE_ID)
		return
	await get_tree().create_timer(TIMEOUT_SECONDS).timeout
	_fail("timeout: el nodo no terminó en %s s" % TIMEOUT_SECONDS)


func _on_line_started(speaker: String, text: String, duration: float, thought: bool) -> void:
	_lines.append({"speaker": speaker, "text": text, "duration": duration, "thought": thought})


func _on_node_finished(node_id: String) -> void:
	if node_id != NODE_ID or _finished:
		return
	_finished = true
	var expected: Array = DialogueManager.nodes[NODE_ID]["lines"]
	if _lines.size() != expected.size():
		_fail("se esperaban %d líneas y llegaron %d" % [expected.size(), _lines.size()])
		return
	for i in expected.size():
		var want: Dictionary = expected[i]
		var got: Dictionary = _lines[i]
		if got["speaker"] != want["speaker"] or got["text"] != want["text"]:
			_fail("línea %d distinta: %s / %s" % [i + 1, got["speaker"], got["text"]])
			return
		var min_duration := DialogueManager.compute_line_duration(want["text"])
		if absf(got["duration"] - min_duration) > 0.001:
			_fail("línea %d: duración %.2f, esperada %.2f" % [i + 1, got["duration"], min_duration])
			return
	var order := ", ".join(_lines.map(func(l: Dictionary) -> String: return l["speaker"]))
	print("PASS  %s: %d líneas (%s)" % [NODE_ID, _lines.size(), order])
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("FAIL  %s: %s" % [NODE_ID, reason])
	print("FAIL  %s: %s" % [NODE_ID, reason])
	get_tree().quit(1)
