extends Node
## El reloj de la misión: empieza a las 8:00 p.m., avanza en tiempo de juego, se pone rojo cerca del límite (10:30 p.m.),
## Wilmer apura con el reloj en rojo y, si el jugador llega tarde a Lourdes, no se reinicia la misión: cambia el
## recibimiento (PAR_LOURDES_TARDE) y el termómetro social empieza 15 puntos más alto.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestMissionClock.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _warnings := 0
var _late_signals := 0
var _memory: Array[String] = []
var _done := false
var _sim_time := 0.0


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	DialogueManager.voice_enabled = false
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	MissionClock.warning_started.connect(func() -> void: _warnings += 1)
	MissionClock.deadline_passed.connect(func() -> void: _late_signals += 1)
	ConsequenceManager.memory_notice.connect(func(text: String) -> void: _memory.append(text))
	var hud: CanvasLayer = GameFlow.get_node("HUD")

	# 1. Hora de partida y formato
	MissionClock.reset()
	if MissionClock.clock_text() != "8:00 p.m." or MissionClock.running:
		return _fail("el reloj debía partir a las 8:00 p.m. y detenido (marca '%s')" % MissionClock.clock_text())
	for pair: Array in [[20 * 60, "8:00 p.m."], [22 * 60 + 30, "10:30 p.m."], [23 * 60 + 5, "11:05 p.m."], [24 * 60, "12:00 a.m."], [12 * 60, "12:00 p.m."]]:
		if MissionClock.format_minutes(float(pair[0])) != pair[1]:
			return _fail("formato de %d min: '%s' (esperado '%s')" % [pair[0], MissionClock.format_minutes(float(pair[0])), pair[1]])
	if hud.get_node("ClockBox/Row/ClockLabel").text != "8:00 p.m.":
		return _fail("el HUD debía mostrar la hora (muestra '%s')" % hud.get_node("ClockBox/Row/ClockLabel").text)

	# 2. Corre solo con el jugador en control: terminal, taxi y empresa; no en la intro ni sentado a negociar
	GameFlow._enter_state(GameFlow.State.INTRO)
	await _wait(0.5)
	if MissionClock.minutes != float(MissionClock.START_MINUTES):
		return _fail("en la intro el reloj no debía correr (%s)" % MissionClock.clock_text())
	GameFlow._enter_state(GameFlow.State.TERMINAL)
	MissionClock.hold = true
	await _wait(0.5)
	if MissionClock.minutes != float(MissionClock.START_MINUTES):
		return _fail("con la llegada en curso (hold) el reloj no debía correr")
	MissionClock.hold = false
	await _wait(1.0)
	var expected := 1.0 * MissionClock.time_scale / 60.0
	var elapsed := MissionClock.minutes - float(MissionClock.START_MINUTES)
	if absf(elapsed - expected) > 0.1:
		return _fail("en 1 s de juego el reloj debía avanzar %.2f min (avanzó %.2f)" % [expected, elapsed])

	# 2b. Lourdes sube sola: el reloj gana unos minutos de a poco (no salta) y nunca llega solo a las 10:30
	MissionClock.reset()
	MissionClock.running = true  # (reset() lo detiene)
	MissionClock.set_minutes(20 * 60 + 5.0)
	var before := MissionClock.minutes
	MissionClock.catch_up(25.0, 5.0)
	await _wait(2.0)
	var partial := MissionClock.minutes - before
	var normal_flow := 2.0 * MissionClock.time_scale / 60.0
	if partial < normal_flow + 5.0 or partial > normal_flow + 15.0:
		return _fail("a los 2 s de ponerse al día el reloj debía llevar ~10 min de más, de a poco (llevó %.1f de más)" % (partial - normal_flow))
	await _wait(4.0)
	if MissionClock.minutes - before < 25.0 or MissionClock.is_late():
		return _fail("tras ponerse al día el reloj debía llevar 25 min de más y no estar en las 10:30 (%s)" % MissionClock.clock_text())
	MissionClock.reset()
	MissionClock.running = true
	MissionClock.set_minutes(22 * 60 + 20.0)
	MissionClock.catch_up(25.0, 5.0)
	await _wait(1.0)
	if MissionClock.is_late() or MissionClock.minutes >= float(MissionClock.DEADLINE_MINUTES) - 0.5:
		return _fail("ponerse al día nunca debía llevar solo hasta el límite (marca %s)" % MissionClock.clock_text())
	MissionClock.reset()
	MissionClock.running = true
	MissionClock.set_minutes(20 * 60 + 5.0)
	MissionClock.catch_up(25.0, 10.0)
	MissionClock._on_state_changed(GameFlow.State.NEGOTIATION, GameFlow.State.PARAGSHA)
	var at_meeting := MissionClock.minutes
	MissionClock.running = true  # lo que hace ENDING: el reloj vuelve a correr tras la reunión
	await _wait(1.0)
	if MissionClock.minutes - at_meeting > MissionClock.time_scale / 60.0 + 0.5:
		return _fail("tras la reunión el reloj no debía saltar con lo que faltaba por ponerse al día")

	_warnings = 0
	_late_signals = 0
	# 3. Zona roja (desde las 10:20 p.m.) y límite (10:30 p.m.)
	MissionClock.reset()
	MissionClock.set_minutes(22 * 60 + 19.5)
	if MissionClock.is_warning() or hud.clock_is_red():
		return _fail("a las 10:19 p.m. el reloj aún no debía estar en rojo")
	MissionClock.set_minutes(22 * 60 + 20)
	if not MissionClock.is_warning() or not hud.clock_is_red() or _warnings != 1:
		return _fail("a las 10:20 p.m. el reloj debía ponerse rojo (aviso x%d)" % _warnings)
	MissionClock.set_minutes(22 * 60 + 25)
	if _warnings != 1:
		return _fail("el aviso de la zona roja debía darse una sola vez")
	if MissionClock.is_late():
		return _fail("a las 10:25 p.m. todavía no es tarde")
	MissionClock.set_minutes(22 * 60 + 31)
	if not MissionClock.is_late() or _late_signals != 1 or not "TARDE" in hud.get_node("ClockBox/Row/ClockCaption").text:
		return _fail("pasadas las 10:30 p.m. debía marcar tarde (señal x%d)" % _late_signals)

	# 4. Wilmer apura con el reloj en rojo y no apura con tiempo de sobra
	var spoken_red := await _drive_and_collect(22 * 60 + 24.0)
	if not spoken_red.has("TAXI_APURA"):
		return _fail("con el reloj en rojo Wilmer debía apurar (TAXI_APURA); dijo %s" % [spoken_red])
	var spoken_calm := await _drive_and_collect(21 * 60 + 30.0)
	if spoken_calm.has("TAXI_APURA"):
		return _fail("con tiempo de sobra Wilmer no debía apurar; dijo %s" % [spoken_calm])

	# 5. Llegar a tiempo: recibimiento normal, termómetro intacto
	ConsequenceManager.reset()
	DialogueManager.stop_dialogue()
	MissionClock.reset()
	MissionClock.set_minutes(22 * 60 + 12)
	var lourdes := _lourdes()
	lourdes._fire()
	if DialogueManager.current_node_id != "PAR_LOURDES":
		return _fail("a las 10:12 p.m. debía sonar PAR_LOURDES (suena '%s')" % DialogueManager.current_node_id)
	if ConsequenceManager.thermometer != ConsequenceManager.START_THERMOMETER or ConsequenceManager.has_flag("LlegoTarde"):
		return _fail("llegando a tiempo el termómetro debía quedar en %d" % int(ConsequenceManager.START_THERMOMETER))

	# 6. Llegar tarde: la misión sigue; Lourdes comenta la demora y el termómetro empieza 15 puntos más alto
	DialogueManager.stop_dialogue()
	MissionClock.set_minutes(22 * 60 + 33)
	var late_lourdes := _lourdes()
	late_lourdes._fire()
	if DialogueManager.current_node_id != "PAR_LOURDES_TARDE":
		return _fail("después de las 10:30 p.m. debía sonar PAR_LOURDES_TARDE (suena '%s')" % DialogueManager.current_node_id)
	var want := minf(ConsequenceManager.START_THERMOMETER + 15.0, 100.0)
	if ConsequenceManager.thermometer != want or not ConsequenceManager.has_flag("LlegoTarde"):
		return _fail("llegando tarde el termómetro debía empezar en %.0f (está en %.0f)" % [want, ConsequenceManager.thermometer])
	if _memory.is_empty():
		return _fail("llegar tarde debía mostrar un aviso en el HUD")
	if GameFlow.NODE_TRANSITIONS.get("PAR_LOURDES_TARDE", -1) != GameFlow.State.NEGOTIATION:
		return _fail("el recibimiento tarde también debía llevar a la sala")
	DialogueManager.stop_dialogue()

	# 6b. Tarde en la parada del taxi: Wilmer pregunta "Ya es tarde, mister. ¿Aún quiere ir?"
	var taxi_stop := Area3D.new()
	taxi_stop.set_script(load("res://scripts/interactable.gd"))
	taxi_stop.set("dialogue_node", "TERM_TAXI")
	add_child(taxi_stop)
	MissionClock.set_minutes(22 * 60 + 40)
	taxi_stop._fire()
	if DialogueManager.current_node_id != "TERM_TAXI_TARDE" or str(DialogueManager.nodes["TERM_TAXI_TARDE"]["lines"][0]["text"]) != "Uy, joven, parece que ya va tarde. A esta hora es tarifa de noche, ah: treinta soles.":
		return _fail("después de las 10:30 p.m. Wilmer debía decir 'tarifa de noche' (suena '%s')" % DialogueManager.current_node_id)
	DialogueManager.stop_dialogue()

	# 6c. A las 12:00 a.m. ya no hay forma de resolverlo: aviso y final sin acuerdo
	MissionClock.reset()
	GameFlow._enter_state(GameFlow.State.TERMINAL)
	MissionClock.set_minutes(float(MissionClock.MIDNIGHT_MINUTES) - 0.05)
	await _wait(2.0)
	if DialogueManager.current_node_id != "TIEMPO_AGOTADO" or ConsequenceManager.ending != "END_APAGADA":
		return _fail("a medianoche debía sonar TIEMPO_AGOTADO y quedar el final sin acuerdo (suena '%s', final '%s', estado %d, transición %s, minutos %.2f)" % [
			DialogueManager.current_node_id, ConsequenceManager.ending, GameFlow.state, GameFlow._transitioning, MissionClock.minutes])
	if GameFlow.NODE_TRANSITIONS.get("TIEMPO_AGOTADO", -1) != GameFlow.State.EPILOGUE:
		return _fail("TIEMPO_AGOTADO debía llevar al epílogo")
	DialogueManager.stop_dialogue()
	await GameFlow.screen_from_black(0.05)

	# 7. Sentado a negociar el reloj se detiene
	GameFlow._enter_state(GameFlow.State.NEGOTIATION)
	var frozen := MissionClock.minutes
	await _wait(0.5)
	if MissionClock.minutes != frozen or MissionClock.running:
		return _fail("en la negociación el reloj debía quedar detenido")

	print("PASS  reloj: 8:00 p.m., corre con el jugador en control (%.1f min por segundo), rojo desde las 10:20, Wilmer apura, tarde -> Lourdes lo comenta y el termómetro empieza en %.0f" % [
		MissionClock.time_scale / 60.0, want])
	_done = true
	get_tree().quit(0)


## Un taxi nuevo manejado 7 s con el reloj en `start_minutes`; devuelve lo que Wilmer dijo.
func _drive_and_collect(start_minutes: float) -> Array[String]:
	DialogueManager.stop_dialogue()
	MissionClock.reset()
	MissionClock.set_minutes(start_minutes)
	GameFlow.focus_lock = false
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(taxi)
	taxi.get_node("DriveTaxi").get_node("Hitbox").collision_mask = 0
	var waited := 0.0
	while taxi.mode != taxi.Mode.DRIVE and waited < 8.0:
		await _wait(0.25)
		waited += 0.25
	Input.action_press("move_forward")
	await _wait(7.0)
	Input.action_release("move_forward")
	var said: Array[String] = []
	said.assign(taxi.spoken)
	DialogueManager.stop_dialogue()
	taxi.queue_free()
	await get_tree().process_frame
	return said


func _lourdes() -> Area3D:
	var area := Area3D.new()
	area.set_script(load("res://scripts/interactable.gd"))
	area.set("dialogue_node", "PAR_LOURDES")
	add_child(area)
	return area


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
	for action in ["move_forward", "move_left", "move_right", "move_back"]:
		Input.action_release(action)
	print("FAIL  reloj: ", reason)
	get_tree().quit(1)
