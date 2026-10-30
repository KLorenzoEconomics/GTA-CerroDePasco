extends Node
## Recorrido encadenado con las transiciones reales de GameFlow (nadie las probaba de punta a punta, solo cada escena suelta):
##   terminal -> TERM_TAXI -> fundido -> Taxi.tscn (ya manejable) -> la garita frena el taxi -> TAXI_LLEGADA -> Paragsha.tscn
##   (estado PARAGSHA, sin soft-lock: el jugador tiene control y el reloj corre).
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestFullRun.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const TaxiBot := preload("res://tests/taxi_bot.gd")
const MAX_SECONDS := 180.0  # tiempo simulado

var _transitions: Array = []
var _sim_time := 0.0
var _done := false
var _bot := TaxiBot.new()
var _driving := false


func _ready() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	GameFlow.fade_seconds = 0.1
	GameFlow.loading_seconds = 0.2
	DialogueManager.speed_scale = 20.0
	GameFlow.transition_started.connect(func(path: String, _s: int) -> void: _transitions.append(path))
	# un nodo suelto hace de "escena actual" para que la prueba sobreviva a los cambios de escena
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage

	# --- Terminal: se arranca como lo hace GameFlow (estado TERMINAL, sin la llegada animada)
	GameFlow.arrival_pending = false
	GameFlow.set_state(GameFlow.State.TERMINAL)
	if not await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == "Terminal" and GameFlow.state == GameFlow.State.TERMINAL, 10.0):
		return _fail("no cargó el terminal (escena %s, estado %d)" % [get_tree().current_scene, GameFlow.state])
	await get_tree().create_timer(0.5).timeout
	if GameFlow.is_player_locked():
		return _fail("en el terminal el jugador debía tener el control")
	

	# --- TERM_TAXI al terminar lleva solo al taxi
	DialogueManager.play_node("TERM_TAXI")
	if not await _until(func() -> bool: return _transitions.has("res://scenes/Taxi.tscn"), 30.0):
		return _fail("al terminar TERM_TAXI debía pasar a Taxi.tscn (transiciones: %s)" % [_transitions])
	if not await _until(func() -> bool: return GameFlow.state == GameFlow.State.TAXI and get_tree().current_scene != null and get_tree().current_scene.name == "Taxi", 15.0):
		return _fail("no cargó el taxi (estado %d)" % GameFlow.state)
	var taxi := get_tree().current_scene
	var car: Node3D = taxi.get_node("DriveTaxi")
	car.get_node("Hitbox").collision_mask = 0  # el tráfico se prueba aparte
	if not await _until(func() -> bool: return car.controllable, 10.0):
		return _fail("al entrar al taxi el jugador debía poder manejar")
	_driving = true

	# --- la garita lo frena y la llegada lleva a la empresa
	if not await _until(func() -> bool: return _transitions.has("res://scenes/Paragsha.tscn"), 120.0):
		return _fail("tras manejar hasta la garita debía pasar a Paragsha.tscn (s=%.0f/%.0f, transiciones: %s)" % [car.s, 501.0, _transitions])
	_driving = false
	if not await _until(func() -> bool: return GameFlow.state == GameFlow.State.PARAGSHA and get_tree().current_scene != null and get_tree().current_scene.name == "Paragsha", 15.0):
		return _fail("no cargó la empresa (estado %d)" % GameFlow.state)
	await get_tree().create_timer(0.5).timeout
	if GameFlow.is_player_locked() and DialogueManager.current_node_id == "":
		return _fail("en la empresa el jugador debía tener el control (bloqueado sin diálogo)")
	if not MissionClock.running:
		return _fail("el reloj de la misión debía correr en la empresa")
	print("PASS  recorrido encadenado: terminal -> TERM_TAXI -> taxi manejable -> garita -> TAXI_LLEGADA -> empresa con control y reloj corriendo")
	_done = true
	get_tree().quit(0)


func _physics_process(_delta: float) -> void:
	if not _driving:
		return
	var taxi := get_tree().current_scene
	if taxi == null or taxi.name != "Taxi":
		return
	var car: Node3D = taxi.get_node_or_null("DriveTaxi")
	if car != null and car.controllable:
		_bot.step(car)


func _process(delta: float) -> void:
	_sim_time += delta
	if _driving and GameFlow.qte_active:
		var press := InputEventAction.new()
		press.action = "qte_press"
		press.pressed = true
		Input.parse_input_event(press)
	if _sim_time > MAX_SECONDS and not _done:
		_fail("timeout (transiciones: %s, estado %d)" % [_transitions, GameFlow.state])


func _until(condition: Callable, timeout: float) -> bool:
	var t := 0.0
	while not condition.call() and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
	return condition.call()


func _fail(reason: String) -> void:
	if _done:
		return
	_done = true
	push_error("FAIL  " + reason)
	print("FAIL  " + reason)
	get_tree().quit(1)
