extends Node
## La avenida del terminal: tráfico VIVO por el carril correcto (se maneja por la derecha: la mitad norte va al oeste y la sur al
## este), autos que frenan ante Nash y que le son sólidos, y las zonas prohibidas que lo regresan donde Wilmer ("¡Así no llegará a la
## reunión!") en vez de dejarlo seguir de largo.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestAvenue.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _sim_time := 0.0
var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	GameFlow.arrival_pending = false
	DialogueManager.speed_scale = 1.0
	var terminal: Node = (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(terminal)
	await get_tree().process_frame
	get_tree().current_scene = terminal
	await _wait(0.5)
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	var player: CharacterBody3D = terminal.get_node("Player")

	# 1. Tráfico vivo: cada auto avanza en su carril y en el sentido correcto (norte -> oeste, sur -> este)
	var cars: Array = get_tree().get_nodes_in_group("traffic_cars")
	if cars.size() < 6:
		return _fail("la avenida debía tener al menos 6 autos en movimiento (hay %d)" % cars.size())
	var kinds := {}
	var before := {}
	for car: Node3D in cars:
		before[car] = car.global_position
		kinds[str(car.get_meta("kind", "car"))] = true
	var models := {}
	for car: Node3D in cars:
		for shell in car.find_children("Shell", "Node3D", true, false):
			for mi in shell.find_children("*", "MeshInstance3D", true, false):
				models[(mi as MeshInstance3D).mesh.resource_path] = true
	await _wait(1.5)
	var moved := 0
	for car: Node3D in cars:
		if not car.visible:
			continue
		var delta_x: float = car.global_position.x - (before[car] as Vector3).x
		if absf(delta_x) < 2.0:
			continue
		moved += 1
		var lane_z: float = car.global_position.z
		if lane_z < 58.5 and delta_x > 0.0:
			return _fail("un auto de la mitad norte (z=%.1f) iba al ESTE: se maneja por la derecha, ahí van al oeste" % lane_z)
		if lane_z > 58.5 and delta_x < 0.0:
			return _fail("un auto de la mitad sur (z=%.1f) iba al OESTE: ahí van al este" % lane_z)
	if moved < 3:
		return _fail("debían verse al menos 3 autos circulando (se movieron %d)" % moved)
	if not kinds.has("bus") or models.size() < 4:
		return _fail("el tráfico debía mezclar buses, taxis, combis, sedanes y la camioneta Toyota (%s, %d mallas)" % [kinds.keys(), models.size()])
	for parked in ["ParkedCar5", "ParkedCar6", "ParkedCar7"]:
		if absf(wrapf((terminal.get_node(parked) as Node3D).rotation_degrees.y, -180.0, 180.0) + 90.0) > 1.0:
			return _fail("%s (mitad sur) debía mirar al este" % parked)

	# 2. Un auto frena ante Nash (parado en su carril) y no lo atraviesa
	var lead: Node3D = null
	for car: Node3D in cars:
		if car.visible and car.global_position.z < 58.5:
			lead = car
			break
	if lead == null:
		return _fail("no había un auto del carril norte a la vista")
	var curve: Curve3D = (lead.get_parent() as Path3D).curve
	lead.set("progress", curve.get_closest_offset(Vector3(-4.0, 0.04, 56.0)))  # lo pone a pasar frente al arco
	lead.current_speed = lead.speed
	player.set_physics_process(false)
	player.global_position = Vector3(-34.0, 0.1, 56.0)  # 30 m más adelante, en su carril (va al oeste)
	await _wait(4.0)
	var gap := lead.global_position.distance_to(player.global_position)
	if lead.current_speed > 1.0 or gap < 1.5:
		return _fail("el auto debía frenar ante Nash (velocidad %.1f, distancia %.1f)" % [lead.current_speed, gap])
	if not lead.braking_for_obstacle:
		return _fail("el auto debía saber que frena por un obstáculo")
	player.global_position = Vector3(-20.0, 0.1, 44.0)
	await _wait(2.5)
	if lead.current_speed < 3.0:
		return _fail("al despejarse el camino el auto debía volver a acelerar (%.1f m/s)" % lead.current_speed)
	player.set_physics_process(true)

	# 2b. Un bus que avanza hacia Nash parado frente a su parachoques se detiene antes de tocarlo: no lo empuja ni lo arrastra
	var bus: Node3D = null
	for car: Node3D in cars:
		if str(car.get_meta("kind", "car")) == "bus" and car.visible:
			bus = car
	if bus == null:
		return _fail("no hay un bus visible en la avenida para la prueba de arrastre")
	var forward := -bus.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	player.set_physics_process(false)
	player.global_position = bus.global_position + forward * (5.3 + 9.0) + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	var stand := player.global_position
	player.set_physics_process(true)
	var bumper_gap := INF
	for i in 80:
		await _wait(0.1)
		var local := bus.global_transform.affine_inverse() * player.global_position
		bumper_gap = -local.z - 5.3
		if bus.current_speed < 0.05 and i > 10:
			break
	if _flat(player.global_position - stand) > 0.15:
		return _fail("el bus empujó/arrastró a Nash %.2f m" % _flat(player.global_position - stand))
	if bumper_gap < 0.8:
		return _fail("el bus debía detenerse antes de tocar a Nash (quedó a %.2f m del parachoques)" % bumper_gap)
	await _wait(0.5)
	if _flat(player.global_position - stand) > 0.15:
		return _fail("Nash se movió estando el bus detenido")

	# 3. Zonas prohibidas: seguir de largo (este, oeste) o cruzar al otro lado regresa a Nash junto a Wilmer
	var expected_text := "volver para encontrar un taxi"
	for spot: Array in [[Vector3(24.0, 0.1, 49.0), "este"], [Vector3(-62.0, 0.1, 48.0), "oeste"], [Vector3(-75.0, 14.0, 48.0), "oeste, subiendo por la rampa"], [Vector3(-20.0, 0.1, 71.0), "sur"]]:
		var count_before: int = terminal.returns
		player.set_physics_process(false)
		player.global_position = spot[0]
		player.velocity = Vector3.ZERO
		var tries := 0.0
		while (terminal.returns == count_before or not DialogueManager.current_node_id.begins_with("TERM_REGRESA_")) and tries < 8.0:
			await _wait(0.25)
			tries += 0.25
		if terminal.returns == count_before:
			return _fail("al pasarse de la raya por el %s debían regresarlo con Wilmer" % spot[1])
		if player.global_position.distance_to(terminal.RETURN_POS) > 1.0:
			return _fail("tras pasarse por el %s debía quedar junto a Wilmer (%s)" % [spot[1], player.global_position])
		var node_id := DialogueManager.current_node_id
		if not node_id.begins_with("TERM_REGRESA_"):
			return _fail("sobre pantalla negra debía sonar la voz de Nash sobre la reunión (suena '%s')" % node_id)
		var text := str(DialogueManager.nodes[node_id]["lines"][0]["text"])
		if not (expected_text in text) or DialogueManager.nodes[node_id]["lines"][0]["speaker"] != "NASH":
			return _fail("la línea debía ser de Nash y hablar de la reunión (%s)" % text)
		player.set_physics_process(true)
		DialogueManager.stop_dialogue()
		await _wait(6.0)  # enfriamiento
	if terminal.returns < 4:
		return _fail("se esperaban 4 regresos (hubo %d)" % terminal.returns)

	# 4. El mercado del norte (pasaje): entrar unos pasos lo regresa a la boca, de cara al patio, con Nash diciendo que por ahí no
	var passage_before: int = terminal.returns
	player.set_physics_process(false)
	player.global_position = Vector3(-1.0, 0.1, -30.0)
	player.velocity = Vector3.ZERO
	var waited := 0.0
	while (terminal.returns == passage_before or not DialogueManager.current_node_id.begins_with("TERM_PASAJE_")) and waited < 8.0:
		await _wait(0.25)
		waited += 0.25
	if terminal.returns == passage_before or not DialogueManager.current_node_id.begins_with("TERM_PASAJE_"):
		return _fail("al meterse al mercado del norte debían regresarlo (suena '%s')" % DialogueManager.current_node_id)
	if player.global_position.distance_to(terminal.PASSAGE_RETURN_POS) > 1.0:
		return _fail("tras el mercado debía quedar en la boca del pasaje (%s)" % player.global_position)
	var passage_line: Dictionary = DialogueManager.nodes[DialogueManager.current_node_id]["lines"][0]
	if passage_line["speaker"] != "NASH" or not ("Wilmer" in str(passage_line["text"]) or "taxi" in str(passage_line["text"])):
		return _fail("Nash debía decir que por ahí no (%s)" % passage_line["text"])
	player.set_physics_process(true)
	DialogueManager.stop_dialogue()

	print("PASS  avenida: %d autos vivos por el carril correcto (norte al oeste, sur al este), frenan ante Nash, mezcla de buses, taxis, combis y camioneta; las zonas prohibidas lo regresan con Wilmer y el mercado del norte lo devuelve a la boca (%d veces)" % [cars.size(), terminal.returns])
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 120.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  avenida: ", reason)
	get_tree().quit(1)


## Distancia en el plano (sin la altura: al colocar a Nash cae un poco hasta el suelo).
func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
