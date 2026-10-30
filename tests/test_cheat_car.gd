extends Node
## Con un truco de vehículo el auto elegido aparece afuera del terminal, a un lado de la avenida (sin tocar los carriles ni a Wilmer),
## con su propio "E": pasa directo al taxi manejable, sin charla con Wilmer. WILMERVUELVE lo quita y devuelve a Wilmer.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestCheatCar.tscn
## Código de salida: 0 = PASS, 1 = FAIL.


func _ready() -> void:
	Cheats.reset()
	var stage := Node.new()  # el cambio de escena de GameFlow libera la escena actual: la prueba sobrevive con un nodo suelto
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	var terminal: Node = (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(terminal)
	await get_tree().process_frame
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	if terminal.get_node_or_null("CheatCar") != null:
		return _fail("sin truco no debía haber auto extra")
	if not (terminal.get_node("InteractTaxi") as Area3D).monitoring:
		return _fail("sin truco se habla con Wilmer")
	_type("CAMIONAZO")
	await get_tree().process_frame
	await get_tree().process_frame
	var car := terminal.get_node_or_null("CheatCar") as Node3D
	if car == null:
		return _fail("CAMIONAZO debía hacer aparecer el bus afuera del terminal")
	# a un lado: en la orilla norte de la avenida, lejos de los carriles (z 56 y 61) y del taxi de Wilmer (x -33.5)
	if car.global_position.z > 52.0 or absf(car.global_position.x - (-33.5)) < 8.0:
		return _fail("el auto debía quedar en la orilla, no sobre los carriles ni encima del taxi (%s)" % car.global_position)
	# el bus (10.6 m) no se mete en las carpas de la vereda (ni el alero ni las cuerdas)
	var bus_box := _world_aabb(car.get_child(0) as Node3D)
	for stall_name in ["StallW", "StallE"]:
		var stall_box := _world_aabb(terminal.get_node(stall_name) as Node3D)
		if bus_box.intersects(stall_box):
			return _fail("el bus atraviesa la carpa %s (bus %s, carpa %s)" % [stall_name, bus_box, stall_box])
	if (terminal.get_node("InteractTaxi") as Area3D).monitoring:
		return _fail("con el truco ya no se habla con Wilmer")
	var zone := car.get_node("InteractCheatCar") as Area3D
	var went := {"state": -1}
	GameFlow.state_changed.connect(func(state: int, _old: int) -> void: went["state"] = state)
	zone.emit_signal("interacted", null)
	var waited := 0.0
	while went["state"] != GameFlow.State.TAXI and waited < 5.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if went["state"] != GameFlow.State.TAXI:
		return _fail("con E debía pasar directo al taxi manejable")
	if DialogueManager.current_node_id.begins_with("TERM_TAXI"):
		return _fail("no debía sonar la charla con Wilmer")
	print("PASS  truco en el terminal: el vehículo aparece en la orilla de la avenida, E lleva directo a manejar y no hay charla con Wilmer")
	Cheats.reset()
	get_tree().quit(0)


## La caja (en el mundo) que encierra todas las mallas visibles de `root`.
func _world_aabb(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var world := mesh.global_transform * mesh.get_aabb()
		box = world if first else box.merge(world)
		first = false
	return box


func _type(text: String) -> void:
	for ch in text:
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.unicode = ch.unicode_at(0)
		ev.keycode = OS.find_keycode_from_string(ch.to_upper())
		Cheats._input(ev)


func _fail(message: String) -> void:
	push_error("FAIL  " + message)
	print("FAIL  " + message)
	get_tree().quit(1)
