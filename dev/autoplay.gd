extends Node
## Partida automática de punta a punta en ventana real, con las transiciones de GameFlow y las voces: JUGAR → intro → terminal → taxi (lo maneja el
## piloto automático) → empresa → Lourdes → escalera → sala → decisiones → final → créditos → menú. Sirve para encontrar lo que las pruebas headless
## no ven (shaders, render) y lo que se rompe entre dos escenas. Todo lo que imprime "AUTOPLAY FAIL" es un fallo.
## Ejecutar:  Godot --path . --resolution 1280x720 res://dev/Autoplay.tscn -- --route=verdadero|pazfria|apagada|orgullo --out=<carpeta> [--speed=6]
## OJO: escribe en user://progress.cfg (finales vistos): respaldar ese archivo antes.

const TaxiBot := preload("res://tests/taxi_bot.gd")
const ROUTES := {  # decisión 1, decisión 2 (índices de las opciones)
	"verdadero": [2, 0], "pazfria": [1, -1], "apagada": [0, -1], "orgullo": [2, 1],
}

var _route := "verdadero"
var _out := "user://autoplay"
var _bot := TaxiBot.new()
var _driving := false
var _decision := 0
var _started := 0
var _nodes: Array[String] = []


func _ready() -> void:
	var speed := 6.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--route="):
			_route = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--speed="):
			speed = float(arg.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(_out)
	_started = Time.get_ticks_msec()
	DialogueManager.speed_scale = speed
	DialogueManager.node_started.connect(func(id: String) -> void:
		_nodes.append(id)
		print("  nodo ", id))
	DialogueManager.choices_presented.connect(_on_choices)
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	await _play()


func _play() -> void:
	# --- intro
	GameFlow.start_new_game()
	if not await _scene("Intro", 20.0):
		return _fail("no cargó la intro")
	await _seconds(3.0)
	_shot("01_intro")
	if not await _skip_until_terminal():
		return _fail("saltar la intro no llevó al terminal (estado %d)" % GameFlow.state)
	# --- terminal
	await _seconds(1.5)
	_shot("02_terminal")
	if GameFlow.is_player_locked():
		return _fail("en el terminal el jugador debía tener el control")
	DialogueManager.play_node("TERM_TAXI")
	if not await _scene("Taxi", 90.0):
		return _fail("TERM_TAXI no llevó al taxi")
	# --- taxi
	var taxi := get_tree().current_scene
	var car: Node3D = taxi.get_node("DriveTaxi")
	if not await _until(func() -> bool: return car.controllable, 20.0):
		return _fail("el taxi debía ser manejable")
	_driving = true
	await _seconds(6.0)
	_shot("03_taxi")
	if not await _scene("Paragsha", 240.0):
		return _fail("el taxi no llegó a la empresa (s=%.0f, nodo %s)" % [car.s if is_instance_valid(car) else -1.0, DialogueManager.current_node_id])
	_driving = false
	# --- empresa
	await _seconds(1.5)
	_shot("04_empresa")
	var level := get_tree().current_scene
	var nash: Node3D = level.get_node("Player")
	var trigger: Node3D = level.get_node("Lobby/TriggerLourdes")
	nash.global_position = trigger.global_position
	if not await _until(func() -> bool: return level.lourdes_met, 60.0):
		return _fail("Lourdes no recibió a Nash")
	await _seconds(1.0)
	_shot("05_lobby")
	if not await _until(func() -> bool: return not DialogueManager.is_playing() or DialogueManager.current_node_id.begins_with("PAR_LOURDES_ESPERA"), 40.0):
		return _fail("la charla con Lourdes no terminó (nodo %s)" % DialogueManager.current_node_id)
	var z: float = level.STAIRS_AUTO_CLIMB_Z - 0.4
	nash.global_position = Vector3(level.STAIRS_X, level.stair_y(z) + 0.2, z)  # pisa los primeros escalones: pasa solo a la reunión
	if not await _until(func() -> bool: return level.in_sala, 20.0):
		return _fail("subir la escalera no llevó a la sala")
	await _seconds(4.0)
	_shot("06_sala")
	# --- sala y final
	if _route == "verdadero":
		await _true_ending(level, nash)
	else:
		if not await _scene("Dawn", 260.0):
			return _fail("la sala no llevó al epílogo (nodo %s, estado %d)" % [DialogueManager.current_node_id, GameFlow.state])
		await _seconds(3.0)
		_shot("08_epilogo")
		if not await _until(func() -> bool: return DialogueManager.current_node_id == "VALIO_LA_PENA" or GameFlow.state == GameFlow.State.CREDITS, 120.0):
			return _fail("el epílogo no llegó a ¿VALIÓ LA PENA? (nodo %s)" % DialogueManager.current_node_id)
		await _seconds(1.5)
		_shot("09_valio")
	# --- créditos y menú
	if not await _scene("MainMenu", 200.0):
		return _fail("los créditos no volvieron al menú (nodo %s, estado %d)" % [DialogueManager.current_node_id, GameFlow.state])
	await _seconds(2.2)
	_shot("10_menu")
	print("AUTOPLAY PASS %s en %.0f s; final %s; nodos: %d" % [_route, (Time.get_ticks_msec() - _started) / 1000.0, ConsequenceManager.ending, _nodes.size()])
	get_tree().quit(0)


func _true_ending(level: Node, nash: Node3D) -> void:
	if not await _until(func() -> bool: return level.ending_phase == "stairs", 200.0):
		return _fail("el final verdadero no llegó a la escalera (fase '%s', nodo %s)" % [level.ending_phase, DialogueManager.current_node_id])
	_shot("07_despedida")
	# Input.action_press no mueve a Nash en ventana (get_vector da cero): se le lleva por los tres tramos que el jugador camina
	await _seconds(1.0)
	nash.global_position = Vector3(level.STAIRS_X, 0.3, level.STAIRS_FOOT_Z + 1.5)
	if not await _until(func() -> bool: return level.ending_phase == "lobby", 10.0):
		return _fail("Nash no llegó al lobby (fase '%s')" % level.ending_phase)
	await _seconds(0.5)
	nash.global_position = Vector3(0.0, 0.3, 9.0)
	if not await _until(func() -> bool: return level.ending_outside, 10.0):
		return _fail("Nash no salió del edificio")
	await _seconds(2.0)
	_shot("08_afuera")
	if not await _until(func() -> bool: return get_viewport().get_camera_3d() != null and get_viewport().get_camera_3d().name == "FinaleCam", 30.0):
		return _fail("el paseo libre no llevó al plano final (cámara %s)" % get_viewport().get_camera_3d())
	await _seconds(1.6)
	_shot("08b_plano_final")
	if not await _until(func() -> bool: return level.ending_reached_cover, 30.0):
		return _fail("el plano final no llevó a la portada")
	await _seconds(1.0)
	_shot("08c_portada")


func _on_choices(_choices: Array, _time_limit: float) -> void:
	var pick: int = ROUTES[_route][mini(_decision, 1)]
	_decision += 1
	if pick < 0:
		return
	await _seconds(0.4)
	_shot("decision_%d" % _decision)
	DialogueManager.choose(pick)


func _skip_until_terminal() -> bool:
	var waited := 0.0
	while waited < 60.0:
		if GameFlow.state == GameFlow.State.TERMINAL and not GameFlow.is_transitioning() and not GameFlow.is_cinematic():
			return true
		if GameFlow.is_cinematic():
			GameFlow.skip_cinematic()
		await _seconds(0.5)
		waited += 0.5
	return false


func _physics_process(_delta: float) -> void:
	if not _driving:
		return
	var scene := get_tree().current_scene
	var car: Node3D = scene.get_node_or_null("DriveTaxi") if scene != null and scene.name == "Taxi" else null
	if car != null and car.controllable:
		_bot.step(car)


func _process(_delta: float) -> void:
	if _driving and GameFlow.qte_active:
		var press := InputEventAction.new()
		press.action = "qte_press"
		press.pressed = true
		Input.parse_input_event(press)


func _scene(scene_name: String, timeout: float) -> bool:
	return await _until(func() -> bool:
		return get_tree().current_scene != null and get_tree().current_scene.name == scene_name and not GameFlow.is_transitioning(), timeout)


func _until(condition: Callable, timeout: float) -> bool:
	var left := timeout
	while left > 0.0:
		if condition.call():
			return true
		await get_tree().process_frame
		left -= get_process_delta_time()
	return condition.call()


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _route, shot_name])


func _fail(reason: String) -> void:
	print("AUTOPLAY FAIL %s: %s (nodos: %s)" % [_route, reason, _nodes.slice(-6)])
	push_error("AUTOPLAY FAIL " + reason)
	get_tree().quit(1)
