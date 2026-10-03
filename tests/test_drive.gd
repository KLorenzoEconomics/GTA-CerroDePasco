extends Node
## Tramo manejable del taxi: controles arcade, rieles, choques con el tráfico, tráfico en bucle
## y reincorporación al spline.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestDrive.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _bumps := 0
var _ended := false


func _ready() -> void:
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(taxi)
	await _wait(1.5)  # deja que arranque el taxi automático
	var car: CharacterBody3D = taxi.get_node("DriveTaxi")
	var mover: PathFollow3D = taxi.get_node("TaxiPath/TaxiFollow")
	taxi.drive_ended.connect(func() -> void: _ended = true)
	car.bumped.connect(func() -> void: _bumps += 1)

	if car.visible:
		return _fail("el auto manejable debía estar oculto antes de la llamada")
	DialogueManager.stop_dialogue()

	# 1. Wilmer entrega el volante (lo decide Dialogues.json con "onFinish": "give_control")
	DialogueManager.node_event.emit("give_control", "TAXI_LLAMADA_WILMER")
	await _wait(0.1)
	if not car.visible or not car.controllable or mover.running:
		return _fail("give_control no activó el auto manejable")

	# 2. Acelerar
	var z0 := car.global_position.z
	Input.action_press("move_forward")
	await _wait(3.0)
	if car.speed < 15.0 or car.global_position.z > z0 - 20.0:
		return _fail("no aceleró: %.1f m/s, avanzó %.1f m" % [car.speed, z0 - car.global_position.z])
	var top: float = car.speed

	# 3. Girar a la izquierda sin soltar el acelerador: los rieles lo contienen (calle de 8.4 m)
	Input.action_press("move_left")
	await _wait(4.0)
	var yaw_changed := absf(car.rotation.y) > 0.05
	await _wait(5.0)
	Input.action_release("move_left")
	if absf(car.global_position.x) > 4.35:
		return _fail("se salió de la calle: x = %.2f" % car.global_position.x)
	if not yaw_changed and car.global_position.x > -0.5:
		return _fail("girar a la izquierda no hizo nada")

	# 4. Frenar
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await _wait(3.0)
	Input.action_release("move_back")
	if car.speed > top - 5.0:
		return _fail("frenar no redujo la velocidad (%.1f -> %.1f)" % [top, car.speed])

	# 5. Choque con el tráfico: pierde velocidad y avisa
	var traffic: Node3D = taxi.get_node("TrafficPath/Traffic00")
	car.global_position = traffic.global_position
	car.speed = 20.0
	await _wait(0.2)
	if _bumps < 1 or car.speed > 12.0:
		return _fail("el choque no frenó al auto (bumps=%d, speed=%.1f)" % [_bumps, car.speed])

	# 6. El tráfico da la vuelta en el bucle cerrado
	var loop_length: float = (traffic.get_parent() as Path3D).curve.get_baked_length()
	traffic.progress = loop_length - 1.0
	await _wait(0.3)
	if traffic.progress > 20.0:
		return _fail("el tráfico no dio la vuelta del bucle (progress=%.1f)" % traffic.progress)

	# 7. Wilmer lo recupera: el piloto automático lo reincorpora al spline
	car.global_position = Vector3(2.0, 0.0, -300.0)
	car.rotation = Vector3(0, deg_to_rad(12.0), 0)
	car.speed = 12.0
	DialogueManager.node_event.emit("take_control", "TAXI_LLAMADA_WILMER_FIN")
	var waited := 0.0
	while not _ended and waited < 20.0:
		await _wait(0.5)
		waited += 0.5
	if not _ended:
		return _fail("el piloto automático no reincorporó el auto en 20 s")
	if car.visible or not mover.running or mover.progress < 280.0:
		return _fail("tras reincorporarse el taxi automático debía seguir (progress=%.1f)" % mover.progress)

	print("PASS  tramo manejable: acelera (%.0f m/s), rieles, choque, tráfico en bucle y reincorporación" % top)
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _fail(reason: String) -> void:
	Input.action_release("move_forward")
	Input.action_release("move_left")
	Input.action_release("move_back")
	print("FAIL  tramo manejable: ", reason)
	get_tree().quit(1)
