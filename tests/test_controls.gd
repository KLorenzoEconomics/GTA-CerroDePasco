extends Node
## Controles, sin carteles ni tutoriales:
##   SHIFT corre; ESPACIO pasa a la siguiente línea del diálogo y, sin diálogo, salta;
##   mantener ESPACIO 1 s durante una cinemática la acelera hasta saltarla (con anillo).
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestControls.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

## Palabras de tutorial que no pueden aparecer en prompts, HUD ni diálogos.
const TUTORIAL := "\\b(wasd|shift|tecla|teclas|presiona|pulsa|pulse)\\b|\\[e\\]|\\be\\s*[-–]\\s*interactuar"

var _lines_started := 0
var _max_ring := 0.0
var _fast_forwarded := false
var _finished_nodes: Array = []  # (una lambda copia las variables sueltas: por eso es un miembro)
var _sim_time := 0.0
var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	GameFlow.arrival_pending = false
	DialogueManager.line_started.connect(func(_s: String, _t: String, _d: float, _th: bool) -> void: _lines_started += 1)
	DialogueManager.fast_forward_changed.connect(func(active: bool) -> void: _fast_forwarded = _fast_forwarded or active)
	GameFlow.skip_progress.connect(func(p: float) -> void: _max_ring = maxf(_max_ring, p))

	# 0. Mapa de teclas
	for pair: Array in [["run", KEY_SHIFT], ["advance", KEY_SPACE], ["jump", KEY_SPACE], ["qte_press", KEY_SPACE],
			["interact", KEY_E], ["vision", KEY_Q], ["move_forward", KEY_W], ["move_back", KEY_S],
			["move_left", KEY_A], ["move_right", KEY_D]]:
		if not InputMap.action_has_event(pair[0], _key(pair[1], true)):
			return _fail("la acción '%s' debía responder a la tecla %s" % [pair[0], OS.get_keycode_string(pair[1])])

	var terminal: Node = (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(terminal)
	await get_tree().process_frame
	get_tree().current_scene = terminal
	var player: CharacterBody3D = terminal.get_node("Player")
	await _wait(0.5)
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	player.global_position = Vector3(0, 0.1, 6)
	await _wait(0.8)
	if not player.is_on_floor():
		return _fail("el jugador debía estar en el suelo")

	# 1. Caminar y correr (SHIFT)
	Input.action_press("move_forward")
	await _wait(0.4)
	var walk := Vector2(player.velocity.x, player.velocity.z).length()
	if absf(walk - player.speed) > 0.4 or player.is_running:
		return _fail("caminando debía ir a %.1f m/s sin correr (iba a %.2f)" % [player.speed, walk])
	Input.action_press("run")
	await _wait(0.3)
	var run := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("run")
	Input.action_release("move_forward")
	if not (run > walk * 1.15) or absf(run - player.speed * player.run_multiplier) > 0.5:
		return _fail("con SHIFT debía ir a %.1f m/s (iba a %.2f)" % [player.speed * player.run_multiplier, run])
	await _wait(0.6)
	player.global_position = Vector3(0, 0.1, 6)
	await _wait(0.6)

	# 2. Sin diálogo, ESPACIO salta
	var y0 := player.global_position.y
	_space(true)
	await _wait(0.15)
	var rise := player.global_position.y - y0
	var jump_anim: StringName = player.model.current() if player.model != null else &""
	_space(false)
	if player.model != null and player.model.has_animation(&"jump") and jump_anim != &"jump" and jump_anim != &"running_jump":
		return _fail("al saltar debía sonar la animación de salto (sonaba '%s')" % jump_anim)
	if rise < 0.2 or player.is_on_floor():
		return _fail("ESPACIO sin diálogo debía saltar (subió %.2f m)" % rise)
	await _wait(1.2)
	if not player.is_on_floor():
		return _fail("el jugador debía volver al suelo tras saltar")
	if player.model != null and player.model.is_jumping():
		return _fail("al caer la animación de salto debía terminar")

	# 3. Con diálogo, el clic pasa a la siguiente línea (ESPACIO no) y nada salta
	DialogueManager.play_node("TERM_JALADORES")  # 4 líneas
	await _wait(0.3)
	var before := _lines_started
	var y1 := player.global_position.y
	_space(true)
	_space(false)
	await _wait(0.15)
	if _lines_started - before != 0:
		return _fail("ESPACIO ya no pasa los diálogos: solo el clic (pasó %d líneas)" % (_lines_started - before))
	_click(true)
	_click(false)
	await _wait(0.1)
	_click(true)
	_click(false)
	await _wait(0.15)
	if _lines_started - before != 2:
		return _fail("dos clics debían pasar dos líneas (pasaron %d)" % (_lines_started - before))
	if absf(player.global_position.y - y1) > 0.05 or not player.is_on_floor():
		return _fail("con un diálogo en curso ESPACIO no debía hacer saltar al jugador")
	if player.model != null and player.model.is_jumping():
		return _fail("con un diálogo en curso no debía sonar la animación de salto")
	DialogueManager.stop_dialogue()

	# 4. Mantener ESPACIO 1 s en una cinemática: el anillo se llena y el diálogo se acelera hasta terminar
	_max_ring = 0.0
	DialogueManager.node_finished.connect(func(id: String) -> void: _finished_nodes.append(id))
	DialogueManager.play_node("TERM_JALADORES")
	await _wait(0.5)
	if not GameFlow.is_cinematic():
		return _fail("TERM_JALADORES (cinematic) debía poder saltarse")
	Input.action_press("advance")
	await _wait(0.6)
	if _fast_forwarded or _max_ring < 0.4 or _max_ring > 0.8:
		return _fail("a los 0.6 s el anillo debía ir a medias y no acelerar aún (anillo %.2f)" % _max_ring)
	await _wait(0.7)
	Input.action_release("advance")
	if _max_ring < 0.99 or not _fast_forwarded:
		return _fail("tras 1 s el anillo debía llegar a 1 y acelerar (anillo %.2f, acelerado %s)" % [_max_ring, _fast_forwarded])
	await _wait(2.0)
	if not _finished_nodes.has("TERM_JALADORES"):
		return _fail("la cinemática acelerada debía terminar en pocos segundos")

	# 5. Sin tutoriales: prompts, HUD y textos del juego no mencionan teclas
	var regex := RegEx.create_from_string(TUTORIAL)
	var shown := PackedStringArray()
	_collect_texts(terminal, shown)
	_collect_texts(GameFlow, shown)
	for node_id: String in DialogueManager.nodes:
		var node: Dictionary = DialogueManager.nodes[node_id]
		for line: Dictionary in node.get("lines", []):
			shown.append(str(line.get("text", "")))
		for card: Dictionary in node.get("cards", []):
			shown.append(str(card.get("text", "")))
		for choice: Dictionary in node.get("choices", []):
			shown.append(str(choice.get("text", "")))
	for text in shown:
		if regex.search(text.to_lower()) != null:
			return _fail("texto de tutorial encontrado: '%s'" % text)

	print("PASS  controles: SHIFT corre (%.1f -> %.1f m/s), ESPACIO salta o pasa línea, mantenerlo 1 s salta la cinemática; %d textos sin tutoriales" % [walk, run, shown.size()])
	get_tree().quit(0)


func _key(keycode: int, physical: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	if physical:
		ev.physical_keycode = keycode as Key
	else:
		ev.keycode = keycode as Key
	return ev


func _click(pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = Vector2(100, 100)
	Input.parse_input_event(ev)


func _space(pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.keycode = KEY_SPACE
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _collect_texts(root: Node, out: PackedStringArray) -> void:
	if "prompt_text" in root:
		out.append(str(root.get("prompt_text")))
	if root is Label or root is Button or root is RichTextLabel:
		out.append(str(root.get("text")))
	for child in root.get_children():
		_collect_texts(child, out)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 90.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	for action in ["move_forward", "run", "advance"]:
		Input.action_release(action)
	print("FAIL  controles: ", reason)
	get_tree().quit(1)
