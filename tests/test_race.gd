extends Node
## VUELTA AL TAJO (minijuego desbloqueable, scripts/race/). Con RaceSave.FEATURE_RACE apagado comprueba que NADA del minijuego se ve ni se
## puede iniciar; encendido comprueba el guardado de finales y el desbloqueo, el menú, el circuito, la carrera completa (cuenta regresiva,
## puertas en orden, tres vueltas, R, récord, medalla, fantasma, rival) y el paso por GameFlow.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestRace.tscn [-- --calibrate]
## Código de salida: 0 = PASS, 1 = FAIL.

const FinalsCard := preload("res://scripts/race/finals_card.gd")
const RaceSave := preload("res://scripts/race/race_save.gd")
const RaceTrack := preload("res://scripts/race/race_track.gd")
const TaxiBot := preload("res://tests/taxi_bot.gd")
const TEST_SAVE := "user://race_test_progress.cfg"

var _calibrate := false


func _ready() -> void:
	_calibrate = OS.get_cmdline_user_args().has("--calibrate")
	GameFlow.fade_seconds = 0.05
	GameFlow.loading_seconds = 0.1
	RaceSave.path = TEST_SAVE
	RaceSave.dev_unlocked = false
	_clean()
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage

	if not RaceSave.FEATURE_RACE:
		if await _test_feature_off(stage):
			_pass("FEATURE_RACE apagado: sin finales guardados, sin botón, sin entrada a la carrera")
		return

	if not await _test_save():
		return
	if not await _test_track():
		return
	if not await _test_menu(stage):
		return
	if _calibrate:
		await _calibrate_all()
		return _pass("calibración impresa")
	if not await _test_race():
		return
	if not await _test_flow(stage):
		return
	_pass("guardado y desbloqueo, menú, circuito, carrera de 3 vueltas, R, récord, medalla, fantasma, rival y entrada por GameFlow")


# ---------------------------------------------------------------- apagado

func _test_feature_off(stage: Node) -> bool:
	RaceSave.record_ending("END_VERDADERO")
	if RaceSave.seen_count() != 0 or RaceSave.is_unlocked():
		return _fail("con el minijuego apagado no debía registrarse nada ni desbloquearse")
	RaceSave.dev_unlocked = true
	if RaceSave.is_unlocked():
		return _fail("con el minijuego apagado ni siquiera el código de desarrollo debía desbloquear")
	GameFlow.start_race()
	await get_tree().create_timer(0.3).timeout
	if GameFlow.state == GameFlow.State.RACE or GameFlow.is_transitioning():
		return _fail("GameFlow.start_race debía ignorarse con el minijuego apagado")
	var menu: Control = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	stage.add_child(menu)
	await get_tree().process_frame
	if menu.find_child("Finals", true, false) != null:
		return _fail("el menú no debía mostrar 'Finales' con el minijuego apagado")
	if menu.get_node("Stage/Design/Options").get_child_count() != 4:
		return _fail("el menú debía tener solo sus 4 opciones de siempre")
	menu.queue_free()
	return true


# ---------------------------------------------------------------- guardado

func _test_save() -> bool:
	if RaceSave.seen_count() != 0 or RaceSave.is_unlocked():
		return _fail("sin finales vistos la carrera debía estar bloqueada")
	RaceSave.record_ending("END_VERDADERO")
	RaceSave.record_ending("END_VERDADERO")  # repetido: no suma
	RaceSave.record_ending("END_NO_EXISTE")
	RaceSave.record_ending("END_PAZFRIA")
	if RaceSave.seen_count() != 2 or not RaceSave.is_unlocked():
		return _fail("con 2 finales debía haber 2/4 y la carrera ya desbloqueada (hay %d)" % RaceSave.seen_count())
	# los vehículos llegan de a uno por final: taxi siempre; con 2 finales, el auto negro y la Toyota
	if not RaceSave.vehicle_unlocked("taxi") or not RaceSave.vehicle_unlocked("negro") or not RaceSave.vehicle_unlocked("toyota") 			or RaceSave.vehicle_unlocked("combi") or RaceSave.vehicle_unlocked("bus") or RaceSave.unlocked_vehicle_count() != 3:
		return _fail("con 2 finales debían estar el taxi, el auto negro y la Toyota (hay %d)" % RaceSave.unlocked_vehicle_count())
	if RaceSave.next_vehicle_to_unlock() != "combi":
		return _fail("el siguiente vehículo por desbloquear debía ser la combi")
	RaceSave.record_ending("END_APAGADA")
	if not RaceSave.vehicle_unlocked("combi") or RaceSave.vehicle_unlocked("bus"):
		return _fail("con 3 finales debía estar la combi pero no el bus")
	RaceSave.record_ending("END_ORGULLO")
	if RaceSave.seen_count() != 4 or not RaceSave.is_unlocked() or RaceSave.unlocked_vehicle_count() != RaceSave.vehicle_total() 			or RaceSave.next_vehicle_to_unlock() != "":
		return _fail("con los 4 finales debían estar los 5 vehículos")
	# el guardado persiste (se vuelve a leer del archivo)
	if not FileAccess.file_exists(TEST_SAVE):
		return _fail("el progreso debía quedar en el archivo de guardado")
	# código de desarrollo
	_clean()
	if RaceSave.is_unlocked():
		return _fail("tras borrar el guardado debía estar bloqueada otra vez")
	RaceSave.dev_unlocked = true
	if not RaceSave.is_unlocked():
		return _fail("el código de desarrollo debía desbloquear")
	RaceSave.dev_unlocked = false

	# tiempos: primer resultado es récord, uno peor no, uno mejor sí
	var first := RaceSave.submit("taxi", 110.0, [38.0, 36.0, 36.0])
	var worse := RaceSave.submit("taxi", 120.0, [41.0, 40.0, 39.0])
	var better := RaceSave.submit("taxi", 101.5, [34.0, 33.5, 34.0])
	if not first["record"] or worse["record"] or not better["record"]:
		return _fail("récords mal detectados: %s %s %s" % [first, worse, better])
	if absf(RaceSave.best_total("taxi") - 101.5) > 0.001 or absf(RaceSave.best_lap("taxi") - 33.5) > 0.001:
		return _fail("el mejor tiempo guardado no coincide (%.3f / %.3f)" % [RaceSave.best_total("taxi"), RaceSave.best_lap("taxi")])
	if RaceSave.best_total("bus") != 0.0:
		return _fail("cada vehículo guarda su propio récord")
	# medallas
	var gold: float = RaceSave.MEDALS["taxi"][0]
	var silver: float = RaceSave.MEDALS["taxi"][1]
	var bronze: float = RaceSave.MEDALS["taxi"][2]
	if RaceSave.medal_for("taxi", gold - 0.1) != "gold" or RaceSave.medal_for("taxi", silver - 0.1) != "silver" \
			or RaceSave.medal_for("taxi", bronze - 0.1) != "bronze" or RaceSave.medal_for("taxi", bronze + 5.0) != "":
		return _fail("los umbrales de medalla no responden")
	# fantasma: ida y vuelta por disco
	var frames := PackedFloat32Array([1.0, 2.0, 3.0, 0.5, 0.1, 4.0, 5.0, 6.0, 0.6, 0.2])
	RaceSave.save_ghost("taxi", frames)
	var loaded := RaceSave.load_ghost("taxi")
	if loaded != frames:
		return _fail("el fantasma debía guardarse y leerse igual (%s)" % loaded)
	_clean()
	return true


# ---------------------------------------------------------------- circuito

func _test_track() -> bool:
	var track: RefCounted = RaceTrack.new()
	if track.loop_length < 400.0 or track.loop_length > 800.0:
		return _fail("el circuito (un anillo que bordea el tajo) debía medir entre 400 y 800 m (mide %.0f)" % track.loop_length)
	var radius: float = 1.0 / track.tightest_curvature()
	if radius < 35.0:
		return _fail("la curva más cerrada (radio %.0f m) es demasiado para el auto" % radius)
	# cerrado: el fin de una vuelta coincide con el inicio
	var a: Vector3 = track.position_at_loop(0.0)
	var b: Vector3 = track.position_at_loop(track.loop_length)
	if a.distance_to(b) > 0.5:
		return _fail("el circuito no cierra (%.2f m de hueco)" % a.distance_to(b))
	# 8 puertas en orden creciente y la meta de cada vuelta después de la última
	var previous := -1.0
	for i in RaceTrack.CHECKPOINTS:
		var s: float = track.gate_s(0, i)
		if s <= previous:
			return _fail("las puertas deben estar en orden creciente")
		previous = s
	if track.gate_s(0, RaceTrack.CHECKPOINTS) <= previous or track.gate_s(1, 0) <= track.gate_s(0, RaceTrack.CHECKPOINTS):
		return _fail("la meta debía cerrar la vuelta antes de la siguiente puerta 1")
	if track.path_length() < track.gate_s(RaceTrack.LAPS - 1, RaceTrack.CHECKPOINTS) + 40.0:
		return _fail("tras la meta final debe quedar calle para frenar")
	# la escena trae su Path3D, 8 puertas, meta, rieles
	var scene: Node = (load("res://scenes/Race.tscn") as PackedScene).instantiate()
	for needed in ["RacePath", "FinishLine", "Asphalt", "Dressing", "Pit", "RaceCar", "Rival", "Ghost", "ChaseCamera"]:
		if scene.get_node_or_null(needed) == null:
			scene.free()
			return _fail("a Race.tscn le falta '%s'" % needed)
	for i in RaceTrack.CHECKPOINTS:
		if scene.get_node_or_null("Gates/Gate%d/Bar" % i) == null:
			scene.free()
			return _fail("falta la puerta %d" % i)
	if scene.get_node("RacePath").curve.get_baked_length() < track.path_length() - 5.0:
		scene.free()
		return _fail("la calle de la escena no cubre las tres vueltas")
	var lights := 0
	for light in scene.find_children("*", "Light3D", true, false):
		if (light as Light3D).shadow_enabled:
			lights += 1
	if lights > 1:
		scene.free()
		return _fail("solo la luz direccional puede tener sombras (hay %d)" % lights)
	scene.free()
	return true


# ---------------------------------------------------------------- menú

func _test_menu(stage: Node) -> bool:
	# 1. La primera vez (ningún final visto): menú de siempre, sin cuadro de finales ni botón de carrera; JUGAR abre la ventana de progreso 0/4
	var menu: Control = await _new_menu(stage)
	var design: Node = menu.get_node("Stage/Design")
	if menu.find_child("Finals", true, false) != null:
		return _fail("el menú ya no debe llevar el cuadro de finales en una esquina (van en la ventana de JUGAR)")
	if design.get_node("Options").get_child_count() != 4:
		return _fail("bloqueado, el menú no debía traer el botón de la carrera")
	if not menu._wants_progress_card() or menu.get_node_or_null("FinalsCard") != null:
		return _fail("JUGAR debía abrir la ventana de progreso (y no estar abierta antes de pulsarlo)")
	menu._on_pressed("play")
	await get_tree().create_timer(0.5).timeout
	var first_card := menu.get_node_or_null("FinalsCard")
	if first_card == null or first_card.mode != first_card.Mode.GATE:
		return _fail("JUGAR sin finales vistos también debía abrir la ventana de progreso")
	var first_texts := _texts(first_card)
	if not first_texts.has("FINALES COMPLETADOS 0/4") or first_texts.count("?  ?  ?") != 5:
		return _fail("con 0/4 la ventana debía decir 0/4 y traer los cinco trucos por revelar (dice %s)" % [first_texts])
	if not first_texts.any(func(t: String) -> bool: return t.contains("VEHÍCULOS 1/5")) or not first_texts.any(func(t: String) -> bool: return t.contains("primer final")):
		return _fail("con 0/4 la ventana debía decir que VUELTA AL TAJO se desbloquea con el primer final (dice %s)" % [first_texts])
	menu._on_card_finished(false, first_card.Mode.GATE)  # VOLVER
	await get_tree().process_frame
	if menu.get_node_or_null("FinalsCard") != null or GameFlow.is_transitioning():
		return _fail("VOLVER debía regresar al menú sin empezar la partida")
	for ending in RaceSave.ENDINGS:
		if not ResourceLoader.exists(RaceSave.COVERS[ending]):
			return _fail("no existe la portada %s" % RaceSave.COVERS[ending])

	# 2. El código VUELTAALTAJO escrito en el menú desbloquea la carrera de una y queda guardado
	_type(menu, "VUELTAALTAJO")
	await get_tree().process_frame
	if design.get_node("Options").get_child_count() != 5 or not RaceSave.cheat_unlocked():
		return _fail("tras VUELTAALTAJO el menú debía traer 5 opciones y quedar guardado")
	var texts: Array[String] = []
	for row in design.get_node("Options").get_children():
		texts.append((row.get_child(row.get_child_count() - 1) as Button).text)
	if texts[1] != "VUELTA AL TAJO":
		return _fail("VUELTA AL TAJO debía ir debajo de JUGAR (%s)" % [texts])
	menu.free()
	_clean()

	# 3. Primer final: al volver al menú sale "FINAL 1/4 DESBLOQUEADO" con el logro y el truco CARRONEGRO; JUGAR muestra el progreso
	RaceSave.record_ending("END_PAZFRIA")
	if RaceSave.pending_announcements() != ["END_PAZFRIA"]:
		return _fail("el final nuevo debía quedar pendiente de anunciar")
	menu = await _new_menu(stage)
	await get_tree().process_frame
	menu._on_pressed("play")  # pulsa JUGAR antes de que salga el logro: el logro no se pierde, sale primero
	await get_tree().process_frame
	var card := menu.get_node_or_null("FinalsCard")
	if card == null or card.mode != card.Mode.UNLOCKED:
		return _fail("al volver con un final nuevo debía salir la tarjeta de logro (aunque se pulse JUGAR enseguida)")
	await get_tree().create_timer(1.2).timeout
	if menu.get_child_count() == 0 or menu._card != card:
		return _fail("el logro no debía duplicarse al cumplirse su espera")
	if not RaceSave.pending_announcements().is_empty():
		return _fail("la tarjeta de logro debía anunciarse una sola vez")
	var on_card := _texts(card)
	if not on_card.has("FINAL 1/4 DESBLOQUEADO") or not on_card.has("CARRONEGRO") or not on_card.has("★  PAZ FRÍA"):
		return _fail("la tarjeta debía decir FINAL 1/4 DESBLOQUEADO, el logro y el truco CARRONEGRO (dice %s)" % [on_card])
	if not on_card.any(func(t: String) -> bool: return t.contains("VUELTA AL TAJO") and t.contains("3")):
		return _fail("la tarjeta debía avisar que con los 4 finales se activa VUELTA AL TAJO (faltan 3)")
	(card._primary as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	if menu.get_node_or_null("FinalsCard") != null:
		return _fail("CONTINUAR debía cerrar la tarjeta")
	design = menu.get_node("Stage/Design")
	if menu.find_child("Finals", true, false) != null:
		return _fail("con un final visto el menú tampoco debía llevar el cuadro de finales en la esquina")
	if design.get_node("Options").get_child_count() != 5:
		return _fail("con 1/4 la carrera ya debía estar en el menú (con el taxi)")
	# JUGAR otra vez: antes de empezar sale el progreso con los trucos revelados y los que faltan
	if not menu._wants_progress_card():
		return _fail("con 1/4 JUGAR debía mostrar primero el progreso")
	menu._on_pressed("play")
	await get_tree().create_timer(0.5).timeout
	card = menu.get_node_or_null("FinalsCard")
	if card == null or card.mode != card.Mode.GATE:
		return _fail("JUGAR con 1/4 debía abrir la tarjeta de finales completados")
	on_card = _texts(card)
	if not on_card.has("FINALES COMPLETADOS 1/4") or not on_card.has("CARRONEGRO") or on_card.count("?  ?  ?") != 4:  # tres trucos de finales + el extra de Lucía
		return _fail("el progreso debía decir 1/4, mostrar CARRONEGRO y tres trucos por revelar (dice %s)" % [on_card])
	if card.find_child("Cover_END_PAZFRIA", true, false) == null:
		return _fail("faltan las portadas en el progreso")
	# pistas opcionales: un clic en una portada por ver muestra su pista; en la vista, cómo se llegó
	var hint: Label = card.find_child("Hint", true, false)
	if hint == null or not hint.text.begins_with("Haz clic"):
		return _fail("la ventana debía invitar a hacer clic en una portada para ver su pista")
	card._select_hint("END_APAGADA")
	if not hint.text.begins_with("PISTA:") or hint.text.contains("farol"):
		return _fail("un final por ver debía mostrar una pista vaga, sin la solución (dice %s)" % hint.text)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	card._on_cover_input(click, "END_PAZFRIA")
	if not hint.text.begins_with("CÓMO LO CONSEGUISTE:"):
		return _fail("el clic en una portada vista debía mostrar cómo se llegó (dice %s)" % hint.text)
	card._on_cover_input(click, "END_PAZFRIA")  # otra vez: se oculta
	if not hint.text.begins_with("Haz clic"):
		return _fail("un segundo clic debía ocultar la pista")
	if on_card.count("EXTRA") != 1 or card.find_child("RewardCafe", true, false) == null:
		return _fail("faltaba el truco extra de Lucía en la lista de trucos")
	var progress: Label = card.find_child("RaceProgress", true, false)
	if progress == null or not progress.text.contains("VEHÍCULOS 2/5"):
		return _fail("la ventana debía decir cuántos vehículos de VUELTA AL TAJO hay desbloqueados (2/5 con un final)")
	var race_note: Label = card.find_child("RaceNote", true, false)
	if race_note == null or not race_note.text.contains("faltan 3 finales"):
		return _fail("la ventana debía decir cuántos finales faltan (dice %s)" % [race_note.text if race_note else null])
	menu._on_card_finished(false, card.Mode.GATE)  # VOLVER: sin jugar
	await get_tree().process_frame
	if menu.get_node_or_null("FinalsCard") != null or GameFlow.is_transitioning():
		return _fail("VOLVER debía regresar al menú sin empezar la partida")
	menu.free()

	# 4. Cada final revela su truco en orden; con el cuarto se activa la carrera y JUGAR ya no pasa por la tarjeta
	RaceSave.record_ending("END_APAGADA")
	RaceSave.record_ending("END_ORGULLO")
	RaceSave.record_ending("END_VERDADERO")
	var codes: Array[String] = []
	for ending in ["END_PAZFRIA", "END_APAGADA", "END_ORGULLO", "END_VERDADERO"]:
		codes.append(str(RaceSave.reward_for(ending)["code"]))
	if codes != ["CARRONEGRO", "TOYOTITA", "COMBIASESINA", "CAMIONAZO"]:
		return _fail("los trucos debían revelarse en orden (%s)" % [codes])
	for code: String in codes:
		if not Cheats.CODES.has(code):
			return _fail("el truco %s que revela un final no existe en cheats.gd" % code)
	if not RaceSave.is_unlocked():
		return _fail("con los 4 finales la carrera debía desbloquearse")
	menu = await _new_menu(stage)
	await get_tree().create_timer(1.2).timeout
	card = menu.get_node_or_null("FinalsCard")
	if card == null or card.mode != card.Mode.UNLOCKED:
		return _fail("los finales nuevos debían anunciarse")
	if not _texts(card).any(func(t: String) -> bool: return t.contains("DESBLOQUEADOS")):
		return _fail("con 4/4 la tarjeta debía anunciar todos los vehículos de VUELTA AL TAJO desbloqueados")
	var guard := 0
	while menu._card != null and guard < 6:  # (tres finales pendientes: salen uno tras otro)
		menu._on_card_finished(true, FinalsCard.Mode.UNLOCKED)  # (la tarjeta de la vuelta anterior ya se liberó)
		await get_tree().process_frame
		await get_tree().process_frame
		guard += 1
	design = menu.get_node("Stage/Design")
	if design.get_node("Options").get_child_count() != 5 or menu.find_child("Finals", true, false) != null:
		return _fail("con los 4 finales debía estar el botón de la carrera y ningún cuadro en la esquina")
	menu._on_pressed("play")
	await get_tree().create_timer(0.5).timeout
	card = menu.get_node_or_null("FinalsCard")
	if card == null or card.mode != card.Mode.GATE:
		return _fail("con los 4 finales JUGAR también debía abrir la ventana de progreso ")
	on_card = _texts(card)
	if not on_card.has("FINALES COMPLETADOS 4/4") or on_card.has("?  ?  ?") or not on_card.any(func(t: String) -> bool: return t.contains("VEHÍCULOS 5/5")):
		return _fail("con 4/4 la ventana debía mostrar todo revelado y los 5 vehículos (dice %s)" % [on_card])
	menu._on_card_finished(false, FinalsCard.Mode.GATE)
	await get_tree().process_frame
	menu.free()
	_clean()

	# 5. El código también vale en plena partida (cheats.gd)
	GameFlow.state = GameFlow.State.TERMINAL
	if Cheats.CODES["VUELTAALTAJO"][0] != "race" or Cheats.CODES["TAJOLIBRE"][0] != "race":
		return _fail("faltan los códigos de la carrera en cheats.gd")
	for letter in "VUELTAALTAJO":
		var press := InputEventKey.new()
		press.pressed = true
		press.unicode = letter.unicode_at(0)
		Cheats._input(press)
	if not RaceSave.cheat_unlocked() or not RaceSave.is_unlocked():
		return _fail("el código escrito en la partida debía desbloquear la carrera")
	GameFlow.state = GameFlow.State.INTRO
	_clean()
	return true


func _new_menu(stage: Node) -> Control:
	var menu: Control = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	stage.add_child(menu)
	await get_tree().process_frame
	return menu


func _type(menu: Control, letters: String) -> void:
	for letter in letters:
		var press := InputEventKey.new()
		press.pressed = true
		press.unicode = letter.unicode_at(0)
		menu._input(press)


## Todos los textos de Label y Button de una tarjeta.
func _texts(root: Node) -> Array[String]:
	var result: Array[String] = []
	for node in root.find_children("*", "Label", true, false):
		result.append((node as Label).text)
	for node in root.find_children("*", "Button", true, false):
		result.append((node as Button).text)
	return result


# ---------------------------------------------------------------- carrera

func _spawn_race() -> Node:
	var level: Node = (load("res://scenes/Race.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	return level


## Maneja con el piloto automático hasta que la carrera termina (o se acaba el tiempo). Devuelve los segundos simulados.
func _drive_until_finish(level: Node, bot: RefCounted, max_seconds: float) -> float:
	var elapsed := 0.0
	while level.phase != level.Phase.FINISHED and elapsed < max_seconds:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		if level.phase == level.Phase.RACING:
			bot.step(level.car)
	bot.release()
	return elapsed


func _make_bot(level: Node) -> RefCounted:
	var bot: RefCounted = TaxiBot.new()
	bot.cruise_speed = float(level.VEHICLES[level.vehicle]["max"]) - 0.5
	bot.lane_d = -1.8  # el rival va por el otro carril
	bot.cornering = 0.75
	return bot


func _test_race() -> bool:
	var level := _spawn_race()
	await get_tree().process_frame
	await get_tree().process_frame
	if level.phase != level.Phase.SELECT or GameFlow.state != GameFlow.State.RACE:
		return _fail("la carrera debía abrir en la selección de vehículo y en el estado RACE")
	if level.car.controllable:
		return _fail("en la selección el auto no se maneja")
	# sin finales vistos solo está el taxi de Wilmer: las flechas no cambian de vehículo (los demás los desbloquean los finales)
	level.cycle_vehicle(1)
	if level.vehicle != "taxi":
		return _fail("sin finales vistos solo debía poder elegirse el taxi (%s)" % level.vehicle)
	# con todo desbloqueado: se puede cambiar de vehículo y vuelve
	RaceSave.dev_unlocked = true
	level.cycle_vehicle(1)
	if level.vehicle != "bus":
		return _fail("la flecha derecha debía pasar al camión (%s)" % level.vehicle)
	level.cycle_vehicle(-2)
	if level.vehicle != "negro":
		return _fail("la selección debía dar la vuelta (%s)" % level.vehicle)
	# y el piloto: Lucía, Nash o Don Wilmer, cada uno con su modelo al volante
	for who: String in ["nash", "wilmer", "lucia"]:
		level.cycle_driver(1)
		if level.driver != who:
			return _fail("el piloto siguiente debía ser %s (%s)" % [who, level.driver])
		var model := level.car.get_node_or_null("Visual/RaceDriver") as Node3D
		if model == null or not model.has_method("play") or str(model.get("character_id")) != who:
			return _fail("el piloto %s debía estar al volante" % who)
	if level.radio == null:
		return _fail("la carrera debía tener su radio")
	for id in level.ORDER:
		level.apply_vehicle(id)
		if absf(level.car.max_speed - float(level.VEHICLES[id]["max"])) > 0.01:
			return _fail("%s no cambió su manejo" % id)
	level.apply_vehicle("taxi")
	level.car.set_meta("probe", true)

	# cuenta regresiva 3-2-1: el auto no se mueve hasta el "¡YA!"
	level.begin_countdown()
	if level.phase != level.Phase.COUNTDOWN:
		return _fail("debía empezar la cuenta regresiva")
	Input.action_press("move_forward")
	for i in 150:  # 2.5 s
		await get_tree().physics_frame
	if level.car.speed > 0.1 or level.race_time != 0.0:
		return _fail("durante la cuenta regresiva el auto no se mueve y el cronómetro no corre")
	var countdown := 0
	while level.phase == level.Phase.COUNTDOWN and countdown < 200:
		await get_tree().physics_frame
		countdown += 1
	Input.action_release("move_forward")
	if level.phase != level.Phase.RACING or not level.car.controllable:
		return _fail("tras el 3-2-1 debía empezar la carrera con el auto manejable")

	# puertas EN ORDEN: manejando, la primera en pasar es la 0; saltarse una no cuenta
	var passed: Array[int] = []
	level.gate_passed.connect(func(index: int, _lap: int) -> void: passed.append(index))
	var bot := _make_bot(level)
	for i in 600:
		await get_tree().physics_frame
		bot.step(level.car)
		if passed.size() >= 2:
			break
	if passed.size() < 2 or passed[0] != 0 or passed[1] != 1:
		return _fail("las puertas debían pasarse en orden 0, 1 (pasó %s)" % [passed])
	# teletransportarse más allá de la puerta 3 sin pasar por la 2: no suma, y vuelve al último punto válido
	var good_cp: int = level.next_cp
	level.car.s = level.track.gate_s(0, good_cp) + 60.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	if level.next_cp != good_cp:
		return _fail("saltarse una puerta no debía contar (siguiente %d → %d)" % [good_cp, level.next_cp])
	if level.car.s > level.track.gate_s(0, good_cp):
		return _fail("tras saltarse una puerta debía volver al último punto de control (s %.1f)" % level.car.s)

	# R: atorado fuera de camino vuelve al último punto de control, quieto y centrado
	level.car.d = 2.9
	level.car.psi = 1.2
	level.car.vel_angle = 1.2
	level.car.speed = 0.0
	var before_resp: int = level.respawns
	Input.action_press("race_respawn")
	await get_tree().physics_frame
	Input.action_release("race_respawn")
	await get_tree().physics_frame
	if level.respawns != before_resp + 1 or absf(level.car.d) > 0.01 or absf(level.car.psi) > 0.01 or level.car.speed > 0.5:
		return _fail("R debía devolver el auto centrado y quieto al último punto (d %.2f, psi %.2f, v %.2f)" % [level.car.d, level.car.psi, level.car.speed])

	# a correr las tres vueltas
	var laps_seen: Array[float] = []
	level.lap_finished.connect(func(_n: int, seconds: float) -> void: laps_seen.append(seconds))
	await _drive_until_finish(level, bot, 400.0)
	if level.phase != level.Phase.FINISHED:
		return _fail("el piloto no terminó la carrera (vuelta %d, puerta %d, s %.0f, t %.0f)" % [level.lap, level.next_cp, level.car.s, level.race_time])
	if laps_seen.size() != 3 or level.lap_times.size() != 3:
		return _fail("debían registrarse 3 vueltas (%d)" % laps_seen.size())
	var sum := 0.0
	for lap_time in level.lap_times:
		if lap_time < 15.0:
			return _fail("una vuelta de %.1f s es absurda" % lap_time)
		sum += lap_time
	if absf(sum - level.result["total"]) > 0.05:
		return _fail("la suma de vueltas (%.3f) no coincide con el total (%.3f)" % [sum, level.result["total"]])
	var result: Dictionary = level.result
	if not bool(result["record"]) or RaceSave.best_total("taxi") <= 0.0 or absf(RaceSave.best_total("taxi") - float(result["total"])) > 0.001:
		return _fail("la primera carrera debía quedar como récord guardado en disco")
	if not RaceSave.load_ghost("taxi").size() > 100:
		return _fail("el récord debía guardar el fantasma")
	print("  race: %s total %s (vueltas %s), medalla '%s', rival %s (%s)" % ["taxi", RaceSave.format_time(float(result["total"])),
		level.lap_times, result["medal"], RaceSave.format_time(float(result["rival_total"])), "ganado" if result["beat_rival"] else "perdido"])
	if level.car.controllable:
		return _fail("al terminar el auto ya no se maneja")

	# reiniciar: otra carrera con el fantasma de la anterior; la mitad de la vuelta uno es la misma que el fantasma
	level.restart()
	if level.phase != level.Phase.COUNTDOWN or level.lap != 0 or level.race_time != 0.0 or not level.lap_times.is_empty():
		return _fail("reiniciar debía volver a la cuenta regresiva con todo en cero")
	if not level.has_ghost():
		return _fail("el fantasma de la mejor carrera debía cargarse al reiniciar")
	while level.phase == level.Phase.COUNTDOWN:
		await get_tree().physics_frame
	for i in 600:  # 10 s
		await get_tree().physics_frame
		bot.step(level.car)
	bot.release()
	var ghost: Node3D = level.get_node("Ghost")
	if not ghost.visible:
		return _fail("el fantasma debía verse corriendo")
	var gap := ghost.global_position.distance_to(level.car.global_position)
	if gap > 40.0:
		return _fail("el fantasma (misma conducción) debía ir cerca del auto (%.0f m)" % gap)
	# volver a la selección y al menú
	level.back_to_select()
	if level.phase != level.Phase.SELECT:
		return _fail("CAMBIAR VEHÍCULO debía volver a la selección")
	level.free()
	await get_tree().process_frame
	_clean()
	return true


func _test_flow(stage: Node) -> bool:
	RaceSave.dev_unlocked = true
	GameFlow.start_race()
	var waited := 0.0
	while waited < 6.0 and not (get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("Race.tscn")):
		await get_tree().process_frame
		waited += get_process_delta_time()
	var scene := get_tree().current_scene
	if scene == null or not scene.scene_file_path.ends_with("Race.tscn"):
		return _fail("GameFlow.start_race debía cargar Race.tscn")
	await get_tree().create_timer(0.5).timeout
	if GameFlow.state != GameFlow.State.RACE or GameFlow.objective != "":
		return _fail("el estado debía ser RACE sin objetivo de misión (%d)" % GameFlow.state)
	if MissionClock.running:
		return _fail("el reloj de la misión no corre en la carrera")
	Cheats._buffer = ""
	if Cheats._codes_enabled():
		return _fail("los códigos secretos no valen en la carrera")
	GameFlow.go_main_menu()
	await get_tree().create_timer(0.6).timeout
	RaceSave.dev_unlocked = false
	_clean()
	return true


# ---------------------------------------------------------------- calibración de medallas

func _calibrate_all() -> void:
	for id in ["taxi", "bus", "toyota", "combi", "negro"]:
		var level := _spawn_race()
		await get_tree().process_frame
		level.rival_enabled = false
		level.apply_vehicle(id)
		level.begin_countdown()
		var bot := _make_bot(level)
		await _drive_until_finish(level, bot, 600.0)
		print("CALIBRACION %s total %.2f vueltas %s" % [id, level.result.get("total", -1.0), level.lap_times])
		level.free()
		await get_tree().process_frame
		_clean()


# ---------------------------------------------------------------- utilidades

func _clean() -> void:
	for file in [TEST_SAVE]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	for id in ["taxi", "bus", "toyota", "combi", "negro"]:
		var ghost := "user://tajo2_ghost_%s_test.bin" % id
		if FileAccess.file_exists(ghost):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ghost))


func _pass(message: String) -> void:
	print("PASS: " + message)
	_clean()
	get_tree().quit(0)


func _fail(message: String) -> bool:
	push_error("FAIL: " + message)
	print("FAIL: " + message)
	_clean()
	get_tree().quit(1)
	return false
