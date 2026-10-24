extends Node
## Wilmer reacciona al manejo y el tráfico tiene buses y autos chicos como el de Wilmer:
##  * tráfico en el camino -> "¡Malditos políticos, esta pista es un colador!" y "Estos buses llevan mineros al turno." (se alternan);
##  * frenada fuerte -> "¡Miércoles! ¡Despacio, joven…";
##  * choque -> "¡Carajo, mi carro!" / "¡Miércoles, mi carro!" y nada más (Nash nunca responde); el taxi no atraviesa al otro auto,
##    se abolla, y si ya hay una charla en curso el choque no la corta (como en GTA V);
##  * el QTE tiene prioridad: mientras está activo Wilmer no comenta nada.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestTaxiReactions.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _taxi: Node
var _car: Node3D
var _road: RefCounted
var _lines: Array = []  # [hablante, texto] en orden
var _sim_time := 0.0
var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	DialogueManager.voice_enabled = false
	DialogueManager.speed_scale = 30.0
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	DialogueManager.line_started.connect(func(speaker: String, text: String, _d: float, _t: bool) -> void: _lines.append([speaker, text]))
	_taxi = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_taxi)
	_car = _taxi.get_node("DriveTaxi")
	_road = _taxi.road
	var waited := 0.0
	while _taxi.mode != _taxi.Mode.DRIVE and waited < 10.0:
		await _wait(0.1)
		waited += 0.1
	if _taxi.mode != _taxi.Mode.DRIVE:
		return _fail("el taxi no empezó a manejarse")
	DialogueManager.stop_dialogue()
	# Que nada más interfiera: sin castillo, chicha, QTE ni reloj en rojo; el tráfico quieto
	_taxi.castle_trigger_s = 99999.0
	_taxi.qte_trigger_s = 99999.0
	_taxi._chicha_done = true
	_taxi._castle_done = true
	_taxi._hurry_done = true
	_taxi.traffic_cooldown = 0.4
	_taxi.crash_cooldown = 0.4
	_taxi.hard_brake_cooldown = 0.4
	var traffic: Array[Node] = _taxi.get_node("TrafficPath").get_children()
	for vehicle in traffic:
		vehicle.speed = 0.0

	# 1. Buses y autos chicos como el de Wilmer
	var buses := 0
	var cars := 0
	var bus_bump := 0.0
	var car_bump := 0.0
	for vehicle in traffic:
		var kind := str(vehicle.get_meta("kind", ""))
		var bump_size: Vector3 = (vehicle.get_node("Bump").get_child(0).shape as BoxShape3D).size
		var shell := vehicle.get_node_or_null("Body/Shell") as Node3D
		if shell == null or shell.get_node_or_null("Model/Body") == null:
			return _fail("el %s del tráfico debía ser un modelo de Meshy (Body/Shell/Model/Body)" % kind)
		var body_mesh := shell.get_node("Model/Body") as MeshInstance3D
		var length := ((shell.get_node("Model") as Node3D).transform * body_mesh.mesh.get_aabb()).size.z
		if kind == "bus":
			buses += 1
			bus_bump = bump_size.z
			if length < 8.0:
				return _fail("un bus debía ser largo (más de 8 m, mide %.1f)" % length)
		elif kind == "car":
			cars += 1
			car_bump = bump_size.z
			if length < 3.8 or length > 5.2:
				return _fail("un auto chico del tráfico debía medir como el taxi de Wilmer (mide %.1f m)" % length)
			if _car.get_node_or_null("Visual/TaxiModel") == null or _car.get_node_or_null("Visual/Driver") == null:
				return _fail("el taxi de Wilmer debía ser el modelo de Meshy con Wilmer al volante")
	if buses < 3 or cars < 3 or bus_bump <= car_bump * 1.8:
		return _fail("el tráfico debía tener buses (%d) y autos chicos (%d) y la zona de choque del bus mayor que la del auto" % [buses, cars])

	# 2. Tráfico en el camino: las dos quejas, alternadas
	_car.get_node("Hitbox").collision_mask = 0
	var blocker: PathFollow3D = _taxi.get_node("TrafficPath/Traffic01")
	blocker.set_process(false)
	var where := _put_on_road(blocker, 32.0, 2.6)  # en la recta de salida: sin curvas ni rieles de por medio
	_lines.clear()
	_place(where.x - 13.0, where.y, 15.0)
	await _wait(0.4)
	if _said() != ["TAXI_TRAFICO_1"]:
		return _fail("con un bus delante Wilmer debía decir TAXI_TRAFICO_1 (dijo %s)" % [_said()])
	DialogueManager.stop_dialogue()
	await _wait(0.6)
	_place(where.x - 13.0, where.y, 15.0)
	await _wait(0.4)
	if _said().slice(0, 2) != ["TAXI_TRAFICO_1", "TAXI_TRAFICO_2"]:
		return _fail("la segunda queja debía ser TAXI_TRAFICO_2 (dijo %s)" % [_said()])
	if _lines[0][1] != "¡Muévete, pe, cojudo! ¡La pista no es tuya!" or _lines[1][1] != "¡Ya pues, gil! ¡Maneja o bájate!":
		return _fail("las quejas del tráfico: %s" % [_lines])
	# a un auto lejos no le dice nada
	DialogueManager.stop_dialogue()
	await _wait(0.6)
	_lines.clear()
	_place(where.x - 60.0, where.y, 15.0)
	await _wait(0.3)
	if not _lines.is_empty() and _lines[0][1] != "¡Muévete, pe, cojudo! ¡La pista no es tuya!" and _lines[0][1] != "¡Ya pues, gil! ¡Maneja o bájate!":
		return _fail("dijo algo inesperado: %s" % [_lines])

	# 3. Frenada fuerte: ¡Miércoles! ¡Despacio, joven…
	DialogueManager.stop_dialogue()
	for vehicle in traffic:
		vehicle.visible = false  # que el tráfico no sea la causa del comentario
		vehicle.set_process(false)
	_lines.clear()
	_place(30.0, 0.0, 23.0)
	await _wait(0.2)
	Input.action_press("move_back")
	await _wait(0.5)
	Input.action_release("move_back")
	if not _lines.any(func(l: Array) -> bool: return l[1] == "¡Miércoles! ¡Despacio, joven, que esta bajada se ha comido más frenos que yo anticuchos!"):
		return _fail("al frenar fuerte Wilmer debía decir '¡Miércoles! ¡Despacio, joven…' (dijo %s)" % [_lines])
	# frenar suave no dice nada
	DialogueManager.stop_dialogue()
	await _wait(0.6)
	_lines.clear()
	_place(30.0, 0.0, 16.0)
	Input.action_press("move_back")
	await _wait(0.12)
	Input.action_release("move_back")
	await _wait(0.3)
	if _lines.any(func(l: Array) -> bool: return l[1] == "¡Miércoles! ¡Despacio, joven, que esta bajada se ha comido más frenos que yo anticuchos!"):
		return _fail("un toque de freno no debía arrancar el '¡Miércoles! ¡Despacio, joven…'")

	# 4. Choques: Wilmer protesta y Nash responde sin groserías; las dos versiones se alternan
	DialogueManager.stop_dialogue()
	_car.get_node("Hitbox").collision_mask = 16
	for vehicle in traffic:
		vehicle.visible = true
	await _wait(0.5)
	_lines.clear()
	var bumper: PathFollow3D = _taxi.get_node("TrafficPath/Traffic03")
	bumper.set_process(false)
	where = _put_on_road(bumper, 30.0, 2.6)
	_place(where.x - 5.0, where.y, 20.0)
	await _wait(0.8)
	if not _lines.has(["WILMER", "¡Miércoles! ¡Eso se lo descuento del billete, ah!"]) or _lines.any(func(l: Array) -> bool: return l[0] == "NASH"):
		return _fail("primer choque: solo Wilmer '¡Carajo, mi carro!', Nash nunca responde (hubo %s)" % [_lines])
	if _car.damage.hits.is_empty() or _car.damage.wear <= 0.0:
		return _fail("el choque debía abollar el taxi (abolladuras %d, desgaste %.2f)" % [_car.damage.hits.size(), _car.damage.wear])
	# el taxi no atraviesa al otro auto: queda por detrás de él
	var gap: float = _road.project(bumper.global_position).x - _car.s
	if gap < 1.5 or _car.speed > 12.0:
		return _fail("el taxi debía quedar detrás del auto chocado y perder velocidad (hueco %.1f m, velocidad %.1f)" % [gap, _car.speed])
	await _wait(0.8)  # que termine la queja
	_lines.clear()
	_place(where.x - 45.0, 0.0, 10.0)  # se aleja y vuelve a chocar
	await _wait(0.8)
	_place(where.x - 5.0, where.y, 20.0)
	await _wait(0.8)
	if not _lines.has(["WILMER", "¡Miércoles! ¡Eso se lo descuento del billete, ah!"]):
		return _fail("segundo choque: Wilmer '¡Miércoles, mi carro!' (hubo %s)" % [_lines])
	# el choque NO interrumpe la conversación (como en GTA V): sigue la charla y no hay queja encima
	DialogueManager.stop_dialogue()
	await _wait(0.6)
	_lines.clear()
	DialogueManager.speed_scale = 1.0
	DialogueManager.play_node("TAXI_CHICHA")
	await _wait(0.3)
	_place(where.x - 45.0, 0.0, 10.0)
	_car._crash_cooldown = 0.0
	_taxi.crash_cooldown = 0.0
	_taxi._last_said.clear()
	_taxi._on_bumped()
	await _wait(0.3)
	var still_chicha: bool = DialogueManager.current_node_id == "TAXI_CHICHA" and DialogueManager.is_playing()
	var complained: bool = _lines.any(func(l: Array) -> bool: return str(l[1]).contains("billete"))
	DialogueManager.speed_scale = 30.0
	DialogueManager.stop_dialogue()
	if not still_chicha or complained:
		return _fail("un choque no debía cortar la conversación en curso (siguió la charla %s, se quejó encima %s)" % [still_chicha, complained])
	await _wait(0.6)

	# 5. El QTE tiene prioridad: con el QTE activo Wilmer no comenta (ni un choque)
	_lines.clear()
	_taxi._qte.start()
	_taxi._on_bumped()
	await _wait(0.3)
	if not _lines.is_empty():
		return _fail("con el QTE activo Wilmer no debía comentar (dijo %s)" % [_lines])
	_taxi._qte.cancel()

	print("PASS  taxi: buses y autos chicos como el de Wilmer; quejas del tráfico alternadas, '¡Miércoles! ¡Despacio, joven…' al frenar fuerte, choques con Nash sin groserías y el QTE con prioridad")
	_done = true
	get_tree().quit(0)


## Coloca un auto del tráfico en la calle (s, d) y lo deja ahí; devuelve (s, d) tal como lo ve la calle.
func _put_on_road(vehicle: PathFollow3D, s: float, d: float) -> Vector2:
	var path: Path3D = vehicle.get_parent()
	vehicle.progress = path.curve.get_closest_offset(path.to_local(_road.world_position(s, d)))
	vehicle.visible = true
	return _road.project(vehicle.global_position)


func _said() -> Array:
	return _taxi.spoken.filter(func(id: String) -> bool: return id.begins_with("TAXI_TRAFICO"))


func _place(s: float, d: float, speed: float) -> void:
	_car.s = s
	_car.d = d
	_car.psi = 0.0
	_car.speed = speed


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 120.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	for action in ["move_forward", "move_left", "move_right", "move_back"]:
		Input.action_release(action)
	print("FAIL  taxi (reacciones): ", reason)
	get_tree().quit(1)
