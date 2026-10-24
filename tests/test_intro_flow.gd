extends Node
## La intro completa al estilo Arkham Knight + la llegada estilo Resident Evil 4, sin saltarla:
##   negro -> 3 textos (4,338 m.s.n.m. / 9:20 p.m. / aviso del cierre a las 10:30 p.m. y la huelga) -> auto negro -> locutor
##   (INTRO_01) -> llamada de Lucía -> el auto llega -> terminal: un auto negro viejo entra, abre la puerta, Nash baja, el auto se
##   va, aparece el título y el jugador recibe el control. El reloj de la misión no corre durante la llegada.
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
var _car_close := false
var _door_open := false
var _nash_hidden_until_door := true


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
	_watch_arrival(terminal)
	if not _intro_finished or not is_instance_valid(terminal) or terminal == _intro or not "arrival_done" in terminal:
		return
	if not terminal.arrival_done:
		return
	_done = true
	_check(terminal)


## Mientras dura la llegada: el auto se acerca al andén, la puerta trasera se abre y Nash aparece recién entonces.
func _watch_arrival(terminal: Node) -> void:
	if not is_instance_valid(terminal) or terminal == _intro or not "arrival_running" in terminal or not terminal.arrival_running:
		return
	var car: Node3D = terminal.get_node("BlackCar")
	var door: Node3D = terminal.get_node("BlackCar/RearDoor")
	var player: Node3D = terminal.get_node("Player")
	if car.visible and car.position.z < 40.0:
		_car_close = true
	if absf(door.rotation_degrees.y) > 50.0:
		_door_open = true
	if player.visible and not _door_open and absf(door.rotation_degrees.y) < 1.0:
		_nash_hidden_until_door = false  # Nash apareció con la puerta cerrada
	if not MissionClock.hold:
		_nash_hidden_until_door = false  # el reloj corría durante la llegada


func _check(terminal: Node) -> void:
	if _was_skipped:
		return _fail("la intro no se saltó: no debía marcarse como saltada")
	var expected: Array = []
	for card: Dictionary in DialogueManager.get_cards("INTRO_00"):
		expected.append(str(card["text"]))
	if _cards != expected or expected.size() != 3:
		return _fail("tarjetas mostradas %s, esperadas %s" % [_cards, expected])
	var joined := " | ".join(PackedStringArray(_cards)).replace("\n", " ")
	for needle in ["4,338 m.s.n.m.", "9:20 p.m.",
			"A las 10:30 p.m. se cierra la negociación. A las 6:00 a.m., si no hay acuerdo, empieza la huelga minera."]:
		if not needle in joined:
			return _fail("faltó el texto '%s'" % needle)
	for banned in ["CERRO DE PASCO", "23:47"]:
		if banned in joined:
			return _fail("el texto '%s' ya no va en la intro" % banned)
	if _started != ["INTRO_01", "INTRO_LLAMADA_LUCIA"]:
		return _fail("orden de la intro inesperado: %s" % [_started])
	if _caller_during_call != "LUCIA":
		return _fail("la llamada del auto debía ser de LUCIA (llegó '%s')" % _caller_during_call)
	var has_file := AssetFolder.find_file("res://assets/audio", "intro", AssetFolder.AUDIO_EXTS) != "" \
			or AssetFolder.find_file("res://assets/audio/efectos", "INICIO", AssetFolder.AUDIO_EXTS) != ""
	if _audio_started != has_file:
		return _fail("intro.ogg %s, pero audio_started = %s" % ["existe" if has_file else "no existe", _audio_started])
	if GameFlow.state != GameFlow.State.TERMINAL or GameFlow.objective != "Toma un taxi a La Cruz":
		return _fail("tras la llegada debía quedar el estado TERMINAL (objetivo '%s')" % GameFlow.objective)
	if GameFlow.cinematic_lock or GameFlow.is_cinematic():
		return _fail("al terminar la llegada el jugador debía recuperar el control")
	var title: Node = GameFlow.title_cards
	if title.get_node("%CardLabel").text != "GRAND THEORY AUTO" or title.get_node("%CardSubLabel").text != "CERRO DE PASCO":
		return _fail("el título mostrado era '%s' / '%s'" % [title.get_node("%CardLabel").text, title.get_node("%CardSubLabel").text])
	var player: Node3D = terminal.get_node("Player")
	if player.global_position.distance_to(terminal.EXIT_POS) > 0.5:
		return _fail("Nash debía quedar en su lugar del terminal (%s)" % [player.global_position])
	if not _car_close or not _door_open:
		return _fail("el auto negro debía llegar al andén (cerca: %s) y abrir la puerta trasera (abierta: %s)" % [_car_close, _door_open])
	if not _nash_hidden_until_door:
		return _fail("Nash debía bajar recién con la puerta abierta y con el reloj de la misión detenido")
	if terminal.get_node("BlackCar").visible or not terminal.car_left:
		return _fail("el auto negro debía irse y quedar fuera de la escena")
	if not player.visible:
		return _fail("Nash debía estar a la vista al terminar la llegada")
	if MissionClock.hold or MissionClock.minutes - float(MissionClock.START_MINUTES) > 0.2:
		return _fail("el reloj de la misión debía arrancar recién al terminar la llegada (%s)" % MissionClock.clock_text())
	print("PASS  intro: 3 textos (9:20 p.m.) -> locutor -> llamada de Lucía -> llega el auto negro, Nash baja y el auto se va, título y control (objetivo: %s)" % GameFlow.objective)
	get_tree().quit(0)


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  intro: ", reason)
	get_tree().quit(1)
