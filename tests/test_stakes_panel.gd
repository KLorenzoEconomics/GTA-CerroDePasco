extends Node
## El panel "LO QUE ESTÁ EN JUEGO" de la Visión de Equilibrio en la sala:
##  * el tiempo de la decisión empieza solo cuando el panel terminó de aparecer (más la pausa de lectura);
##  * se queda en pantalla durante toda la elección, hasta que el jugador decide, y al menos 8 s desde que apareció;
##  * Q lo oculta o lo muestra a voluntad.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestStakesPanel.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _t := 0.0
var _times := {}
var _done := false
var _chosen := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	ConsequenceManager.reset()
	DialogueManager.speed_scale = 1.0
	# La prueba finge ser la escena de Paragsha (el estado ENDING vive ahí y no debe cambiar de escena)
	var stage := Node3D.new()
	stage.scene_file_path = "res://scenes/Paragsha.tscn"
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	var player: Node = (load("res://scenes/Player.tscn") as PackedScene).instantiate()
	stage.add_child(player)  # trae la Visión de Equilibrio (tecla Q)
	DialogueManager.stakes_presented.connect(func(_s: Dictionary, _n: String) -> void: _mark("presented"))
	DialogueManager.stakes_ready.connect(func(_n: String) -> void: _mark("ready"))
	DialogueManager.choices_presented.connect(func(_c: Array, _l: float) -> void: _mark("choices"))
	DialogueManager.choice_made.connect(func(_c: Dictionary, _n: String) -> void:
		_mark("chosen")
		_chosen = true)
	var ui: Node = GameFlow.get_node("Stakes")
	var panel: Control = ui.get_node("%StakesPanel")
	var choices_ui: Node = GameFlow.get_node("Choices")

	# --- Los datos
	for node_id in ["SALA_D1", "SALA_D2"]:
		if float(DialogueManager.nodes[node_id]["stakes"].get("minSeconds", 0.0)) < 8.0:
			return _fail("%s debía pedir que el panel dure al menos 8 s (stakes.minSeconds)" % node_id)

	# === Decisión 1: el jugador decide pronto ===
	_times.clear()
	_chosen = false
	DialogueManager.play_node("SALA_D1")
	await _until(func() -> bool: return _times.has("ready"), 4.0)
	if not _times.has("presented") or not _times.has("ready"):
		return _fail("el panel debía presentarse y terminar de aparecer")
	var appear: float = _times["ready"] - _times["presented"]
	if appear < 0.55 or appear > 0.95:
		return _fail("el panel debía tardar ~0.7 s en terminar de aparecer (tardó %.2f s)" % appear)
	if panel.modulate.a < 0.99 or not panel.visible:
		return _fail("al avisar que terminó de aparecer el panel debía verse completo (opacidad %.2f)" % panel.modulate.a)
	var bars := _bars(ui)
	var expected := DialogueManager.get_ending("END_PAZFRIA")
	var targets := [float(expected["company"]), float(expected["workers"]), float(DialogueManager.ending_pasco(expected))]
	for i in 3:
		if absf(bars[i].value - targets[i]) > 0.6:
			return _fail("la barra %d debía haber llegado a %.0f (va en %.1f)" % [i, targets[i], bars[i].value])
	if _times.has("choices"):
		return _fail("las opciones no podían salir antes de terminar de aparecer el panel y la pausa de lectura")

	await _until(func() -> bool: return _times.has("choices"), 6.0)
	var reading: float = _times["choices"] - _times["ready"]
	var wanted_reading := float(DialogueManager.nodes["SALA_D1"]["stakes"]["seconds"])
	if absf(reading - wanted_reading) > 0.12:
		return _fail("la pausa de lectura debía durar %.1f s tras terminar de aparecer (duró %.2f s)" % [wanted_reading, reading])
	var limit := float(DialogueManager.nodes["SALA_D1"]["timeLimit"])
	var time_bar: ProgressBar = choices_ui.get_node("%TimeBar")
	if absf(time_bar.max_value - limit) > 0.01 or time_bar.value < limit - 0.2:
		return _fail("el tiempo de la elección (%.0f s) debía empezar recién ahora (barra %.2f de %.2f)" % [limit, time_bar.value, time_bar.max_value])
	if not panel.visible:
		return _fail("el panel debía seguir en pantalla cuando salen las opciones")

	# Durante la elección sigue a la vista y Q lo oculta o lo muestra (sin tocar la Visión)
	await _wait(1.0)
	if not panel.visible:
		return _fail("el panel debía seguir a la vista durante la elección")
	_press_q()
	await _wait(0.1)
	if panel.visible or not ui.hidden_by_player:
		return _fail("Q debía ocultar el panel")
	await _wait(0.4)
	_press_q()
	await _wait(0.1)
	if not panel.visible or ui.hidden_by_player:
		return _fail("Q debía volver a mostrar el panel")
	if GameFlow.vision_active:
		return _fail("con el panel de apuestas, Q no debía activar la Visión")

	# El jugador decide pronto: el panel no se va (lleva ~5 s) hasta cumplir los 8 s
	var shown_at_choice: float = ui.seconds_shown
	DialogueManager.choose(2)
	await _wait(1.0)
	if not panel.visible:
		return _fail("tras decidir (a los %.1f s) el panel debía quedarse hasta cumplir 8 s" % shown_at_choice)
	var gone := -1.0
	var started: float = _times["presented"]
	while _t - started < 12.0 and gone < 0.0:
		await get_tree().process_frame
		if not panel.visible:
			gone = _t - started
	if gone < 8.0 or gone > 9.2:
		return _fail("el panel debía irse tras cumplir 8 s y su fundido (~8.4 s); se fue a los %.2f s" % gone)
	DialogueManager.stop_dialogue()
	await _wait(0.2)

	# Fuera de una decisión Q vuelve a ser la Visión de siempre
	_press_q()
	await _wait(0.1)
	if not GameFlow.vision_active:
		return _fail("sin panel de apuestas Q debía activar la Visión")
	_press_q()
	await _wait(0.6)

	# === Decisión 2: no decide y se agota el tiempo ===
	_times.clear()
	_chosen = false
	DialogueManager.play_node("SALA_D1")
	await _until(func() -> bool: return _times.has("choices"), 8.0)
	if not panel.visible or ui.hidden_by_player:
		return _fail("el panel nuevo debía empezar visible, aunque el anterior lo hubiera ocultado Q")
	var hidden_early := false
	while not _chosen and _t < 60.0:
		await get_tree().process_frame
		if not _chosen and not panel.visible:
			hidden_early = true
	if hidden_early:
		return _fail("el panel debía verse hasta que se agotó el tiempo de la elección")
	var total: float = ui.seconds_shown
	await _wait(0.7)
	if panel.visible:
		return _fail("tras decidir (y cumplidos los 8 s) el panel debía desvanecerse")
	if total < 8.0:
		return _fail("el panel debía durar al menos 8 s (%.2f s)" % total)

	# === Decisión 3: ocultado con Q hasta el final: no estorba y se retira solo ===
	DialogueManager.stop_dialogue()
	_times.clear()
	DialogueManager.play_node("SALA_D2")
	await _until(func() -> bool: return _times.has("ready"), 4.0)
	_press_q()
	await _wait(0.2)
	if panel.visible:
		return _fail("Q debía ocultarlo también mientras aparece")
	DialogueManager.stop_dialogue()
	await _wait(0.1)
	if panel.visible or ui.armed:
		return _fail("al detener el diálogo el panel debía quedar limpio")

	print("PASS  panel de la Visión: aparece en %.2f s, las opciones salen %.1f s después y su tiempo corre desde entonces; se queda toda la elección y ≥ 8 s (se fue a los %.1f s), Q lo oculta y lo muestra" % [appear, reading, gone])
	_done = true
	get_tree().quit(0)


func _mark(name: String) -> void:
	_times[name] = _t


func _bars(ui: Node) -> Array:
	var out := []
	for hbox in ui.get_node("%StakesRows").get_children():
		if hbox.is_queued_for_deletion():
			continue
		out.append(hbox.get_child(1))
	return out


func _press_q() -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_Q
		ev.keycode = KEY_Q
		ev.pressed = pressed
		Input.parse_input_event(ev)


func _until(condition: Callable, timeout: float) -> void:
	var waited := 0.0
	while not condition.call() and waited < timeout:
		await get_tree().process_frame
		waited += get_process_delta_time()


func _wait(seconds: float) -> void:
	var waited := 0.0
	while waited < seconds:
		await get_tree().process_frame
		waited += get_process_delta_time()


func _process(delta: float) -> void:
	_t += delta
	if _t > 120.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  panel de la Visión: ", reason)
	get_tree().quit(1)
