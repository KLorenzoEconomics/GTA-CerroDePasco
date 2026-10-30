extends Node
## La sensación de manejo estilo GTA V: el volante tiene inercia, la marcha patina respecto a la nariz al girar fuerte, ESPACIO es el
## freno de mano (derrape con humo y pérdida de velocidad), la carrocería se inclina, los rieles sacan chispas, el tráfico NPC sale
## empujado al chocarlo y la cámara de persecución (detrás y arriba, con retraso, campo de visión que crece con la velocidad, C mira
## hacia atrás) se comporta como la de un GTA.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestDriveFeel.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _sim_time := 0.0
var _done := false
var _taxi: Node
var _car: Node3D


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	DialogueManager.speed_scale = 30.0
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	_taxi = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_taxi)
	_car = _taxi.get_node("DriveTaxi")
	var waited := 0.0
	while _taxi.mode != _taxi.Mode.DRIVE and waited < 12.0:
		await _wait(0.25)
		waited += 0.25
	if _taxi.mode != _taxi.Mode.DRIVE:
		return _fail("el jugador no llegó a manejar")
	DialogueManager.stop_dialogue()
	for vehicle: Node in get_tree().get_nodes_in_group("traffic_cars"):
		vehicle.yields = false
		vehicle.speed = 0.0
		vehicle.current_speed = 0.0
		(vehicle as Node3D).visible = false  # que el tráfico no estorbe (salvo en la prueba del choque)
	_taxi._qte_done = true
	_taxi._castle_done = true
	_taxi._chicha_done = true
	_taxi._hurry_done = true

	# 1. El volante tiene inercia: tarda ~0.2 s en llegar al tope y vuelve solo al soltarlo
	_place(5.0, 0.0, 20.0)
	Input.action_press("move_left")
	await _wait(0.08)
	if _car.steer < 0.15 or _car.steer > 0.7:
		return _fail("el volante debía ir girando poco a poco (a los 0.08 s va en %.2f)" % _car.steer)
	await _wait(0.4)
	if _car.steer < 0.98:
		return _fail("el volante debía llegar al tope en ~0.3 s (va en %.2f)" % _car.steer)
	# 2. Girando fuerte la marcha patina respecto a la nariz (sin derrapar) y la carrocería se inclina hacia afuera
	var slip: float = absf(_car.slip())
	if slip < 0.03 or slip > 0.45:
		return _fail("al girar fuerte debía patinar un poco (patinada %.3f rad)" % slip)
	if _car.is_drifting():
		return _fail("girar fuerte sin freno de mano no debía ser un derrape (patinada %.3f)" % slip)
	var roll: float = (_car.get_node("Visual") as Node3D).rotation.z
	if roll > -0.01:
		return _fail("girando a la izquierda la carrocería debía inclinarse hacia la derecha (roll %.3f)" % roll)
	Input.action_release("move_left")
	await _wait(0.5)
	if absf(_car.steer) > 0.2:
		return _fail("al soltar la tecla el volante debía volver solo al centro (%.2f)" % _car.steer)

	# 3. Freno de mano (ESPACIO): derrape con humo y pérdida de velocidad
	_place(5.0, 0.0, 20.0)
	Input.action_press("move_forward")
	Input.action_press("move_left")
	await _wait(0.7)
	var plain_speed: float = _car.speed
	Input.action_release("move_left")
	_place(5.0, 0.0, 20.0)
	Input.action_press("move_left")
	Input.action_press("handbrake")
	await _wait(0.7)
	if _car.speed > plain_speed - 1.0:
		return _fail("el freno de mano debía frenar al auto (%.1f m/s con él, %.1f sin él)" % [_car.speed, plain_speed])
	if absf(_car.slip()) < 0.3 or not _car.is_drifting():
		return _fail("con el freno de mano debía derrapar (patinada %.2f)" % _car.slip())
	if not (_car.get_node("TireSmokeL") as GPUParticles3D).emitting:
		return _fail("al derrapar debía salir humo de las llantas")
	Input.action_release("handbrake")
	Input.action_release("move_left")
	Input.action_release("move_forward")

	# 4. Cámara de persecución estilo GTA: detrás y arriba, con retraso, campo de visión que crece con la velocidad
	var camera: Camera3D = _taxi.get_node("ChaseCamera")
	_place(5.0, 0.0, 25.0)
	Input.action_press("move_forward")
	await _wait(1.2)
	var behind: Vector3 = camera.global_position - _car.global_position
	var forward: Vector3 = -_car.global_transform.basis.z
	var back_distance: float = -behind.dot(forward)
	if back_distance < 4.5 or back_distance > 10.0 or behind.y < 1.3 or behind.y > 4.0:
		return _fail("la cámara debía ir detrás (%.1f m) y arriba (%.1f m) del taxi" % [back_distance, behind.y])
	if camera.fov < _taxi.cam_base_fov + 6.0:
		return _fail("a velocidad alta el campo de visión debía abrirse (fov %.1f)" % camera.fov)
	Input.action_press("move_left")
	await _wait(0.45)
	var lag: float = absf(angle_difference(_taxi._cam_yaw, _car.nose_yaw()))
	if lag < 0.03:
		return _fail("al girar la cámara debía ir un poco detrás del auto (retraso %.3f rad)" % lag)
	Input.action_release("move_left")
	# C ya no mira hacia atrás: no se puede ver lo que queda detrás de la salida
	Input.action_press("look_back")
	await _wait(0.8)
	behind = camera.global_position - _car.global_position
	forward = -_car.global_transform.basis.z
	if behind.dot(forward) > -2.0:
		return _fail("con C la cámara debía seguir detrás del taxi (no se puede mirar hacia atrás)")
	Input.action_release("look_back")
	Input.action_release("move_forward")
	await _wait(1.6)
	behind = camera.global_position - _car.global_position
	if behind.dot(-_car.global_transform.basis.z) > -2.0:
		return _fail("al soltar C la cámara debía volver detrás del taxi")

	# 5. Chispas al rozar el riel
	_place(8.0, 0.0, 20.0)
	Input.action_press("move_right")
	Input.action_press("move_forward")
	var scraped := false
	var sparks := _car.get_node("Sparks/RailSparks") as GPUParticles3D
	for i in 100:
		await get_tree().physics_frame
		scraped = scraped or sparks.emitting
	Input.action_release("move_right")
	Input.action_release("move_forward")
	if not scraped:
		return _fail("al rozar el riel debían salir chispas (d %.2f)" % _car.d)

	# 6. El tráfico NPC sale empujado y girando al chocarlo, y después se endereza
	_place(40.0, 0.0, 0.0)
	var npc: Node3D = get_tree().get_nodes_in_group("traffic_cars")[0]
	npc.visible = true
	npc.yields = false
	npc.speed = 0.0
	npc.current_speed = 8.0
	npc.shove(Vector3(1.0, 0.0, 0.0), 15.0)
	await _wait(0.12)
	var body := npc.get_node("Body") as Node3D
	var shoved: float = absf(body.position.x) + absf(body.rotation.y)
	if shoved < 0.02 or npc.current_speed > 5.0:
		return _fail("al chocarlo el auto NPC debía salir empujado de lado y girando (desvío %.3f, velocidad %.1f)" % [shoved, npc.current_speed])
	await _wait(3.0)
	var settled: float = absf(body.position.x) + absf(body.rotation.y)
	if settled > 0.08:
		return _fail("el auto NPC debía enderezarse solo (desvío %.3f)" % settled)

	_release()
	print("PASS  manejo estilo GTA V: volante con inercia, patinada al girar, derrape con freno de mano (humo), cámara detrás/arriba con retraso y fov que crece, C mira atrás, chispas en el riel y NPC empujado")
	get_tree().quit(0)


func _place(s: float, d: float, speed: float) -> void:
	_car.s = s
	_car.d = d
	_car.psi = 0.0
	_car.vel_angle = 0.0
	_car.speed = speed
	_car.steer = 0.0
	_car._place()


func _release() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "handbrake", "look_back"]:
		Input.action_release(action)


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
	_release()
	print("FAIL  manejo: ", reason)
	get_tree().quit(1)
