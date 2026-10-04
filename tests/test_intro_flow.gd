extends Node
## La intro completa al estilo Arkham Knight, sin saltarla:
##   negro -> 4 textos (CERRO DE PASCO / 4,338 m.s.n.m. / 23:47 / aviso de la huelga) -> bus -> locutor (INTRO_01)
##   -> llamada de Lucía -> el bus llega -> terminal: Nash baja, aparece el título y el jugador recibe el control.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestIntroFlow.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const AssetFolder := preload("res://scripts/asset_folder.gd")
const MAX_SECONDS := 240.0  # tiempo simulado

var _started: Array = []
var _caller_during_call := ""
var _intro: Node
var _cards: Array = []
var _audio_started := true
var _was_skipped := true
var _intro_finished := false
var _sim_time := 0.0
var _done := false


func _ready() -> void:
	DialogueManager.speed_scale = 10.0
	GameFlow.loading_seconds = 100.0
	DialogueManager.node_started.connect(func(id: String) -> void: _started.append(id))
	DialogueManager.call_connected.connect(func(_id: String) -> void: _caller_during_call = DialogueManager.current_call_caller)
	# La intro debe ser la escena actual (como en el juego); si no, GameFlow haría una transición de escena distinta.
	_intro = (load("res://scenes/Intro.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(_intro)
	await get_tree().process_frame
	get_tree().current_scene = _intro
	_intro.finished.connect(_on_intro_finished)


func _on_intro_finished(was_skipped: bool) -> void:
	_intro_finished = true
	_was_skipped = was_skipped
	_cards = _intro.cards_shown.duplicate()
	_audio_started = _intro.audio_started


func _process(delta: float) -> void:
	_sim_time += delta
	if _done:
		return
	if _sim_time > MAX_SECONDS:
		return _fail("timeout; nodos: %s, estado %d, tarjetas %s" % [_started, GameFlow.state, _cards])
	var terminal := get_tree().current_scene
	if not _intro_finished or not is_instance_valid(terminal) or terminal == _intro or not "arrival_done" in terminal:
		return
	if not terminal.arrival_done:
		return
	_done = true
	_check(terminal)


func _check(terminal: Node) -> void:
	if _was_skipped:
		return _fail("la intro no se saltó: no debía marcarse como saltada")
	var expected: Array = []
	for card: Dictionary in DialogueManager.get_cards("INTRO_00"):
		expected.append(str(card["text"]))
	if _cards != expected or expected.size() != 4:
		return _fail("tarjetas mostradas %s, esperadas %s" % [_cards, expected])
	var joined := " | ".join(PackedStringArray(_cards)).replace("\n", " ")
	for needle in ["CERRO DE PASCO", "4,338 m.s.n.m.", "23:47",
			"A las 6:00 a.m. empieza la huelga minera. A menos que alguien logre un acuerdo esta noche."]:
		if not needle in joined:
			return _fail("faltó el texto '%s'" % needle)
	if _started != ["INTRO_01", "INTRO_LLAMADA_LUCIA"]:
		return _fail("orden de la intro inesperado: %s" % [_started])
	if _caller_during_call != "LUCIA":
		return _fail("la llamada del bus debía ser de LUCIA (llegó '%s')" % _caller_during_call)
	var has_file := AssetFolder.find_file("res://assets/audio", "intro", AssetFolder.AUDIO_EXTS) != ""
	if _audio_started != has_file:
		return _fail("intro.ogg %s, pero audio_started = %s" % ["existe" if has_file else "no existe", _audio_started])
	if GameFlow.state != GameFlow.State.TERMINAL or GameFlow.objective != "Toma un taxi a Paragsha":
		return _fail("tras la llegada debía quedar el estado TERMINAL (objetivo '%s')" % GameFlow.objective)
	if GameFlow.cinematic_lock or GameFlow.is_cinematic():
		return _fail("al terminar la llegada el jugador debía recuperar el control")
	var title: Node = GameFlow.title_cards
	if title.get_node("%CardLabel").text != "GRAND THEORY AUTO" or title.get_node("%CardSubLabel").text != "CERRO DE PASCO":
		return _fail("el título mostrado era '%s' / '%s'" % [title.get_node("%CardLabel").text, title.get_node("%CardSubLabel").text])
	var player: Node3D = terminal.get_node("Player")
	if player.global_position.distance_to(terminal.EXIT_POS) > 0.5:
		return _fail("Nash debía quedar en el andén (%s)" % [player.global_position])
	print("PASS  intro: 4 textos -> locutor -> llamada de Lucía -> llegada, título y control (objetivo: %s)" % GameFlow.objective)
	get_tree().quit(0)


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  intro: ", reason)
	get_tree().quit(1)
