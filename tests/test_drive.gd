extends Node
## Tramo manejable del taxi: el jugador maneja a Wilmer. Controles arcade, rieles, choques con el tráfico,
## tráfico en bucle, HUD del tramo y reincorporación al spline para la cinemática del volquete.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestDrive.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _bumps := 0
var _started := false
var _ended := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(taxi)
	var car: CharacterBody3D = taxi.get_node("DriveTaxi")
	var mover: PathFollow3D = taxi.get_node("TaxiPath/TaxiFollow")
	var hud: CanvasLayer = taxi.get_node("DriveHud")
	taxi.drive_started.connect(func() -> void: _started = true)
	taxi.drive_ended.connect(func() -> void: _ended = true)
	car.bumped.connect(func() -> void: _bumps += 1)

	# 1. El jugador es Wilmer: el auto está parado en la salida y NO obedece mientras Wilmer dice "Agárrese, causa."
	if not car.visible or mover.running:
		return _fail("el taxi de Wilmer debía estar visible y parado en la salida")
	if absf(taxi.drive_seconds - 20.0) > 0.01:
		return _fail("el tramo manejable debía durar 20 s (drive_seconds = %.1f)" % taxi.drive_seconds)
	Input.action_press("move_forward")
	await _wait(0.6)
	if _started or car.speed > 0.5:
		return _fail("el auto no debía responder antes de que termine la frase de Wilmer (velocidad %.1f)" % car.speed)

	# 2. Al terminar "Agárrese, causa." (onFinish: start_drive) el jugador toma el volante
	var waited := 0.0
	while not _started and waited < 8.0:
		await _wait(0.25)
		waited += 0.25
	if not _started or not car.controllable or taxi.mode != taxi.Mode.DRIVE:
		return _fail("tras 'Agárrese, causa.' el jugador debía poder manejar")
	if not hud.visible:
		return _fail("el HUD del tramo (tiempo y velocidad) debía verse mientras se maneja")
	if str(DialogueManager.nodes["TAXI_AGARRESE"]["lines"][0]["text"]) != "Agárrese, causa.":
		return _fail("la frase de Wilmer debía ser 'Agárrese, causa.'")

	# 3. Acelerar
	var z0 := car.global_position.z
	await _wait(3.0)
	if car.speed < 15.0 or car.global_position.z > z0 - 20.0:
		return _fail("no aceleró: %.1f m/s, avanzó %.1f m" % [car.speed, z0 - car.global_position.z])
	var top: float = car.speed

	# 4. Girar a la izquierda sin soltar el acelerador: los rieles lo contienen (calle de 8.4 m)
	Input.action_press("move_left")
	await _wait(3.0)
	var yaw_changed := absf(car.rotation.y) > 0.05
	await _wait(3.0)
	Input.action_release("move_left")
	if absf(car.global_position.x) > 4.35:
		return _fail("se salió de la calle: x = %.2f" % car.global_position.x)
	if not yaw_changed and car.global_position.x > -0.5:
		return _fail("girar a la izquierda no hizo nada")

	# 5. Frenar
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await _wait(2.5)
	Input.action_release("move_back")
	if car.speed > top - 5.0:
		return _fail("frenar no redujo la velocidad (%.1f -> %.1f)" % [top, car.speed])

	# 6. Choque con el tráfico: pierde velocidad y avisa
	var traffic: Node3D = taxi.get_node("TrafficPath/Traffic00")
	car.global_position = traffic.global_position
	car.speed = 20.0
	await _wait(0.2)
	if _bumps < 1 or car.speed > 12.0:
		return _fail("el choque no frenó al auto (bumps=%d, speed=%.1f)" % [_bumps, car.speed])

	# 7. El tráfico da la vuelta en el bucle cerrado
	var loop_length: float = (traffic.get_parent() as Path3D).curve.get_baked_length()
	traffic.progress = loop_length - 1.0
	await _wait(0.3)
	if traffic.progress > 20.0:
		return _fail("el tráfico no dio la vuelta del bucle (progress=%.1f)" % traffic.progress)

	# 8. Se acaba el tramo: el piloto automático reincorpora el auto al spline y empieza la cinemática
	car.global_position = Vector3(2.0, 0.0, -300.0)
	car.rotation = Vector3(0, deg_to_rad(12.0), 0)
	car.speed = 12.0
	taxi.drive_seconds = 0.1
	waited = 0.0
	while not _ended and waited < 20.0:
		await _wait(0.5)
		waited += 0.5
	if not _ended:
		return _fail("el piloto automático no reincorporó el auto en 20 s")
	if car.visible or not mover.running or mover.progress < 280.0:
		return _fail("tras reincorporarse el taxi automático debía seguir (progress=%.1f)" % mover.progress)
	if hud.visible:
		return _fail("el HUD del tramo debía ocultarse al terminar")
	if not GameFlow.is_cinematic():
		return _fail("la cinemática del volquete debía poder saltarse (mantener ESPACIO)")

	print("PASS  tramo manejable: espera la frase, acelera (%.0f m/s), rieles, choque, tráfico en bucle y reincorporación" % top)
	_release_inputs()
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _release_inputs() -> void:
	for action in ["move_forward", "move_left", "move_back"]:
		Input.action_release(action)


func _fail(reason: String) -> void:
	_release_inputs()
	print("FAIL  tramo manejable: ", reason)
	get_tree().quit(1)
