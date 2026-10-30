extends Node
## Manejar el taxi (el jugador es Wilmer): espera a que termine "Agárrese nomás, joven.", controles arcade, rieles que lo
## contienen, cuestas, choques con el tráfico, tráfico en bucle y el frenado automático en la garita.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestDrive.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _bumps := 0
var _started := false
var _arrived := false
var _sim_time := 0.0
var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	# El nodo suelto hace de "escena actual": al llegar a la garita GameFlow cambia de escena y no debe llevarse la prueba
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(taxi)
	var car: Node3D = taxi.get_node("DriveTaxi")
	var hud: CanvasLayer = taxi.get_node("DriveHud")
	taxi.drive_started.connect(func() -> void: _started = true)
	taxi.arrived.connect(func() -> void: _arrived = true)
	car.bumped.connect(func() -> void: _bumps += 1)
	var road: RefCounted = taxi.road

	# 1. El viaje empieza ya manejando: sin espera ni plano de cambio; Wilmer dice "Agárrese nomás, joven." mientras tanto
	if not car.visible or car.s != 0.0 or taxi.mode != taxi.Mode.DRIVE or not car.controllable or not hud.visible:
		return _fail("el taxi debía arrancar ya manejable, con el HUD a la vista")
	# 2. No se puede volver atrás de la salida: en reversa se queda en s = 0
	Input.action_press("move_back")
	await _wait(1.0)
	if car.s > 0.01:
		return _fail("el taxi no debía poder retroceder más allá de la salida (s = %.2f)" % car.s)
	Input.action_release("move_back")
	Input.action_press("move_forward")
	_started = true
	var waited := 0.0
	if str(DialogueManager.nodes["TAXI_AGARRESE"]["lines"][0]["text"]) != "¡Agárrese nomás, joven, que acá las pistas tienen más huecos que promesas de alcalde!":
		return _fail("la frase de Wilmer debía ser '¡Agárrese nomás, joven, que acá…'")
	if GameFlow.is_cinematic():
		return _fail("manejando no debe haber cinemáticas")

	# 3. Acelerar en la recta de salida
	await _wait(1.6)
	if car.speed < 15.0 or car.s < 14.0:
		return _fail("no aceleró: %.1f m/s, recorrió %.1f m" % [car.speed, car.s])
	Input.action_release("move_forward")
	DialogueManager.stop_dialogue()

	# 4. Girar: con el auto en marcha el rumbo cambia y se desplaza hacia el lado; parado no gira
	_place(car, 5.0, 0.0, 15.0)
	Input.action_press("move_left")
	await _wait(0.5)
	Input.action_release("move_left")
	if car.psi < 0.15 or car.d > -0.2:
		return _fail("girar a la izquierda debía cambiar el rumbo (psi %.2f) y moverlo (d %.2f)" % [car.psi, car.d])
	_place(car, 5.0, 0.0, 0.0)
	Input.action_press("move_right")
	await _wait(0.5)
	Input.action_release("move_right")
	if absf(car.psi) > 0.02:
		return _fail("parado el auto no debía girar (psi %.3f)" % car.psi)

	# 5. Rieles: pegado a la derecha sin soltar el acelerador no se sale de la calle, pierde velocidad y avisa
	_place(car, 8.0, 0.0, 20.0)
	_bumps = 0
	Input.action_press("move_right")
	Input.action_press("move_forward")
	var worst_d := 0.0
	for i in 150:
		await get_tree().physics_frame
		worst_d = maxf(worst_d, absf(car.d))
		if car.s > 30.0:  # no pasar a la curva
			_place(car, 8.0, car.d, car.speed)
	Input.action_release("move_right")
	Input.action_release("move_forward")
	if worst_d > car.lateral_limit + 0.01:
		return _fail("se salió de la calle: d = %.2f (límite %.2f)" % [worst_d, car.lateral_limit])
	if worst_d < car.lateral_limit - 0.1 or _bumps < 1:
		return _fail("debía llegar al riel y avisar (d máx %.2f, golpes %d)" % [worst_d, _bumps])

	# 6. Cuestas: sigue la altura y el cabeceo de la calle, y la cuesta arriba frena más que la cuesta abajo
	var up_s := _find_grade(road, 0.08, 1.0)
	var down_s := _find_grade(road, -0.08, -1.0)
	_place(car, up_s, 0.0, 18.0)
	await get_tree().physics_frame
	if absf(car.global_position.y - road.position_at(car.s).y) > 0.05 or car.rotation.x < 0.04:
		return _fail("en la subida el auto debía seguir la altura (y %.2f) y levantar el morro (%.3f rad)" % [car.global_position.y, car.rotation.x])
	var speed_up := await _coast(car, up_s, 18.0)
	_place(car, down_s, 0.0, 18.0)
	await get_tree().physics_frame
	if car.rotation.x > -0.04:
		return _fail("en la bajada el auto debía bajar el morro (%.3f rad)" % car.rotation.x)
	var speed_down := await _coast(car, down_s, 18.0)
	if speed_down - speed_up < 1.0:
		return _fail("la cuesta debía frenar o empujar (subiendo %.1f m/s, bajando %.1f m/s)" % [speed_up, speed_down])

	# 7. Choque con el tráfico: pierde velocidad, se desplaza de lado y avisa
	var traffic: PathFollow3D = taxi.get_node("TrafficPath/Traffic01")
	var where: Vector2 = road.project(traffic.global_position)
	var cruise: float = traffic.speed
	traffic.speed = 0.0
	traffic.current_speed = 0.0
	_place(car, where.x - 5.0, where.y, 20.0)  # viene de atrás y choca de frente contra el auto parado
	_bumps = 0
	await _wait(0.5)
	if _bumps < 1 or car.speed > 12.0:
		return _fail("el choque no frenó al auto (golpes=%d, velocidad=%.1f)" % [_bumps, car.speed])
	var gap: float = road.project(traffic.global_position).x - car.s
	if gap < 1.0:
		return _fail("el taxi no debía atravesar al auto chocado (hueco %.1f m)" % gap)
	traffic.speed = cruise

	# 8. El tráfico da la vuelta en el bucle cerrado
	var loop_length: float = (traffic.get_parent() as Path3D).curve.get_baked_length()
	traffic.yields = false  # sin esperar a los que van delante: solo se mira que el bucle cierre
	traffic.current_speed = traffic.speed
	traffic.progress = loop_length - 1.0
	await _wait(0.3)
	if traffic.progress > 20.0:
		return _fail("el tráfico no dio la vuelta del bucle (progress=%.1f)" % traffic.progress)

	# 9. Llegando a la garita el jugador sigue manejando: aparece el aviso, ÉL frena y al detenerse en la zona de parada empieza la
	# llegada (el taxi ya no se maneja solo)
	for car_node in taxi.get_node("TrafficPath").get_children():
		car_node.speed = 0.0  # que el tráfico no estorbe esta parte
	car.get_node("Hitbox").collision_mask = 0
	var start_s: float = taxi.brake_start_s() - 6.0
	_place(car, start_s, 1.2, 20.0)
	car.controllable = true
	taxi.mode = taxi.Mode.DRIVE
	Input.action_press("move_forward")
	waited = 0.0
	var still_driving := true
	while not _arrived and waited < 25.0:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
		if car.s > taxi.brake_start_s() + 2.0 and not car.controllable and not _arrived:
			still_driving = false
		if car.s >= taxi.stop_s() - 10.0:  # el jugador suelta el acelerador y frena frente a la garita
			Input.action_release("move_forward")
			Input.action_press("move_back")
	Input.action_release("move_forward")
	Input.action_release("move_back")
	if not still_driving:
		return _fail("en la zona de la garita el jugador debía seguir manejando hasta detenerse")
	if not _arrived or taxi.mode != taxi.Mode.ARRIVED:
		return _fail("al frenar en la garita debía empezar la llegada (s=%.1f, velocidad %.1f)" % [car.s, car.speed])
	if car.controllable:
		return _fail("en la garita el jugador ya no debía manejar")
	if car.s < taxi.stop_s() - taxi.PARK_BEFORE or car.s > taxi.stop_s() + taxi.PARK_AFTER or absf(car.speed) > 0.01:
		return _fail("debía quedar en la zona de parada (s=%.2f, parada %.2f, velocidad %.2f)" % [car.s, taxi.stop_s(), car.speed])
	if DialogueManager.current_node_id != "TAXI_LLEGADA":
		return _fail("al detenerse debía empezar TAXI_LLEGADA (suena '%s')" % DialogueManager.current_node_id)
	if absf(car.global_position.y - road.position_at(car.s).y) > 0.05:
		return _fail("el taxi debía quedar sobre la calle")

	print("PASS  manejar el taxi: espera la frase, acelera, gira, rieles (d máx %.1f), cuestas (%.1f vs %.1f m/s), choque, tráfico en bucle y el jugador frena en la garita (s=%.1f)" % [
		worst_d, speed_up, speed_down, car.s])
	_release_inputs()
	_done = true
	get_tree().quit(0)


## Pone el auto en (s, d) con una velocidad y sin giro.
func _place(car: Node3D, s: float, d: float, speed: float) -> void:
	car.s = s
	car.d = d
	car.psi = 0.0
	car.speed = speed


## Primera distancia de la calle cuya pendiente pasa de `grade` (con el signo de `direction`).
func _find_grade(road: RefCounted, grade: float, direction: float) -> float:
	var s := 20.0
	while s < road.length - 60.0:
		if road.grade_at(s) * direction >= absf(grade) and road.grade_at(s + 10.0) * direction >= absf(grade) * 0.9:
			return s
		s += 1.0
	return 100.0


## Suelta el acelerador y deja rodar 1 s sin giro; devuelve la velocidad final (la pendiente la frena o la empuja).
func _coast(car: Node3D, s: float, speed: float) -> float:
	car.controllable = true
	for i in 60:
		await get_tree().physics_frame
		car.psi = 0.0
		car.d = 0.0
	var result: float = car.speed
	car.controllable = false
	return result


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 120.0 and not _done:
		_fail("timeout")


func _release_inputs() -> void:
	for action in ["move_forward", "move_left", "move_right", "move_back"]:
		Input.action_release(action)


func _fail(reason: String) -> void:
	_done = true
	_release_inputs()
	print("FAIL  manejar el taxi: ", reason)
	get_tree().quit(1)
