extends Node
## Saltar la intro: un toque corto de ESPACIO no hace nada (solo llena parte del anillo); mantenerlo 1 s salta toda la
## intro y deja al jugador en el terminal con el control, sin la llegada de Nash ni el título.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestIntroSkip.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _intro: Node
var _max_ring := 0.0
var _ring_hits := 0
var _sim_time := 0.0
var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	GameFlow.skip_progress.connect(func(p: float) -> void:
		_max_ring = maxf(_max_ring, p)
		_ring_hits += 1 if p > 0.0 else 0)
	_intro = (load("res://scenes/Intro.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(_intro)
	await get_tree().process_frame
	get_tree().current_scene = _intro
	await _wait(3.0)  # ya hay una tarjeta en pantalla
	if not GameFlow.is_cinematic():
		return _fail("la intro debía contar como cinemática saltable")

	# 1. Toque corto (0.5 s): el anillo avanza pero no salta
	Input.action_press("advance")
	await _wait(0.5)
	Input.action_release("advance")
	await _wait(0.3)
	if _intro.skipped:
		return _fail("0.5 s de ESPACIO no debían saltar la intro")
	if _max_ring < 0.35 or _max_ring > 0.7 or _ring_hits < 3:
		return _fail("el anillo debía llenarse a medias con 0.5 s (máximo %.2f, %d avisos)" % [_max_ring, _ring_hits])

	# 2. Mantener 1 s: salta
	Input.action_press("advance")
	await _wait(1.3)
	Input.action_release("advance")
	if _max_ring < 0.99:
		return _fail("el anillo debía llegar a 1.0 (máximo %.2f)" % _max_ring)
	if not _intro.skipped:
		return _fail("mantener ESPACIO 1 s debía saltar la intro")
	if GameFlow.arrival_pending:
		return _fail("saltar la intro no debía dejar pendiente la llegada de Nash")

	# 3. Termina en el terminal con el control del jugador
	var waited := 0.0
	var terminal := get_tree().current_scene
	while (terminal == _intro or not is_instance_valid(terminal) or GameFlow.state != GameFlow.State.TERMINAL) and waited < 10.0:
		await _wait(0.25)
		waited += 0.25
		terminal = get_tree().current_scene
	if GameFlow.state != GameFlow.State.TERMINAL or terminal.name != "Terminal":
		return _fail("tras saltar debía cargarse el terminal (estado %d, escena %s)" % [GameFlow.state, terminal.name])
	await _wait(2.0)  # el fundido de vuelta
	if terminal.arrival_running or GameFlow.cinematic_lock or GameFlow.is_cinematic():
		return _fail("el jugador debía tener el control inmediatamente")
	print("PASS  saltar la intro: toque corto no salta (anillo %.2f), 1 s sí; terminal sin llegada y con control" % 0.5)
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 120.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	Input.action_release("advance")
	print("FAIL  saltar la intro: ", reason)
	get_tree().quit(1)
