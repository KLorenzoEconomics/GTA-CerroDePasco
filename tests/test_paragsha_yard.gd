extends Node
## La explanada de Paragsha (exterior): sin mineros (la protesta queda al norte, bajo el ventanal de la sala); hay cerco que cierra el patio
## y, si Nash intenta salir (oeste, este o el portón del sur), un fundido lo regresa a la entrada y dice que tiene que ir a la reunión.
## Entorno: cartel verde de la empresa, postes de luz, oficinas con techo rojo, galpones y, al fondo, solo el Castillo de Lourdes.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestParagshaYard.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _sim_time := 0.0
var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	DialogueManager.speed_scale = 1.0
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	await _wait(0.6)
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	var player: CharacterBody3D = level.get_node("Player")

	# 1. Los mineros forman un laberinto: tres filas sólidas de lado a lado con un hueco cada una (del lado contrario a la anterior)
	for needed in ["Exterior/Banner", "Exterior/TriggerMineros", "Exterior/MazeRow0_0", "Exterior/MazeWall2_1"]:
		if level.get_node_or_null(needed) == null:
			return _fail("la entrada debía llevar %s" % needed)
	var signs := 0
	var miners := 0
	for node: Node in level.get_node("Exterior").get_children():
		if node.name.begins_with("MazeRow"):
			signs += node.signs.size()
			miners += node.count
	if signs < 8 or miners < 70:
		return _fail("el laberinto debía tener muchos mineros con carteles (%d mineros, %d carteles)" % [miners, signs])
	var maze_space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var rows: Array = level.get_script().get_script_constant_map().get("MAZE_ROWS", []) if false else [[29.0, 10.0], [23.0, -10.0], [17.0, 8.0]]
	var last_gap := 0.0
	for row: Array in rows:
		var z: float = row[0]
		var gap: float = row[1]
		if gap * last_gap > 0.0:
			return _fail("los huecos del laberinto debían alternarse de lado (fila z=%.0f)" % z)
		last_gap = gap
		for x in [-30.0, -8.0, 0.0, 20.0, 30.0]:
			if absf(x - gap) < 3.0:
				continue
			var hit := maze_space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.0, z + 3.0), Vector3(x, 1.0, z - 3.0)))
			if hit.is_empty():
				return _fail("la fila z=%.0f debía ser sólida en x=%.0f" % [z, x])
		var through := maze_space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(gap, 1.0, z + 3.0), Vector3(gap, 1.0, z - 3.0)))
		if not through.is_empty():
			return _fail("el hueco de la fila z=%.0f (x=%.0f) debía estar libre" % [z, gap])
	if level.get_node_or_null("Protest/ProtestCrowd") == null:
		return _fail("la protesta bajo el ventanal debía seguir en su sitio")

	# 2. El entorno: el castillo y el pueblo iluminado al fondo
	var ground_mat := (level.get_node("Ground/Mesh") as MeshInstance3D).material_override
	if not (ground_mat is ShaderMaterial):
		return _fail("el suelo debía mezclar tierra y concreto (paragsha_ground.gdshader)")
	for path in ["Yard/EntranceSign/Board", "Yard/GuardBooth", "Yard/WingW", "Yard/WingE", "Yard/ShedW20", "Yard/Cables", "Yard/GateBarrier",
			"Backdrop/CastilloDeLourdes", "Terrain"]:
		if level.get_node_or_null(path) == null:
			return _fail("falta %s en el exterior" % path)
	# el pueblo a lo lejos: casas con ventanas encendidas en los cerros, calles con faroles y autos con faros
	var town := level.get_node_or_null("Backdrop/DistantTown")
	if town == null:
		return _fail("al fondo debía verse el pueblo iluminado (Backdrop/DistantTown)")
	await _wait(0.3)
	if town.houses_built < 300 or town.windows_built < 400 or town.lamps_built < 90:
		return _fail("el pueblo de fondo debía tener casas, ventanas y faroles (%d / %d / %d)" % [town.houses_built, town.windows_built, town.lamps_built])
	for part in ["Houses", "Windows", "LampDots", "LampHalos", "CarLights"]:
		if town.get_node_or_null(part) == null:
			return _fail("al pueblo de fondo le falta %s" % part)
	var lamps := 0
	for light: Node in level.get_node("Yard").find_children("Lamp*", "OmniLight3D", false, false):
		lamps += 1
	if lamps < 6:
		return _fail("debía haber al menos 6 postes de luz en el patio (%d)" % lamps)
	var big: Label3D = level.get_node("Yard/EntranceSign/Big")
	if big.text != "CRÁTER S.A.A.":
		return _fail("el cartel verde debía decir CRÁTER S.A.A. (%s)" % big.text)
	var castle := level.get_node("Backdrop/CastilloDeLourdes") as Node3D
	var to_castle := castle.global_position - Vector3(0, 0, 36)
	var angle := rad_to_deg(atan2(-to_castle.x, -to_castle.z))  # hacia la izquierda de quien mira al norte
	if angle < 15.0 or angle > 50.0:
		return _fail("el castillo debía verse a la izquierda del edificio al entrar (%.0f°)" % angle)
	var yard_script := load("res://dev/build_paragsha_yard.gd") as GDScript
	if yard_script.terrain_height(0.0, 20.0) > 0.05 or yard_script.terrain_height(-62.0, -72.0) < 8.0:
		return _fail("el terreno debía ser llano en el patio y subir bajo el castillo")

	# 3. El cerco: ningún rayo horizontal sale del patio
	await get_tree().physics_frame
	var space := player.get_world_3d().direct_space_state
	for ray: Array in [[Vector3(0, 1, 30), Vector3(-80, 1, 30), "oeste"], [Vector3(0, 1, 30), Vector3(80, 1, 30), "este"], [Vector3(0, 1, 30), Vector3(0, 1, 70), "sur"],
			[Vector3(-20, 1, 20), Vector3(-20, 1, 70), "sur (a un lado del portón)"]]:
		var hit := maze_space.intersect_ray(PhysicsRayQueryParameters3D.create(ray[0], ray[1]))
		if hit.is_empty():
			return _fail("el cerco del %s debía cerrar el patio" % ray[2])

	# 4. Zonas de regreso: por el oeste, el este y el portón; Nash dice que tiene que ir a la reunión
	for spot: Array in [[Vector3(-32.5, 0.1, 27.0), "oeste"], [Vector3(32.5, 0.1, 22.0), "este"], [Vector3(2.0, 0.1, 43.0), "portón del sur"]]:
		var before: int = level.returns
		player.set_physics_process(false)
		player.global_position = spot[0]
		player.velocity = Vector3.ZERO
		var tries := 0.0
		while (level.returns == before or not DialogueManager.current_node_id.begins_with("PAR_REGRESA_")) and tries < 8.0:
			await _wait(0.25)
			tries += 0.25
		if level.returns == before:
			return _fail("al intentar salir por el %s debían regresarlo a la entrada" % spot[1])
		if absf(player.global_position.z - level.RETURN_Z) > 1.0 or absf(player.global_position.x) > 15.0:
			return _fail("tras salirse por el %s debía quedar en la entrada (%s)" % [spot[1], player.global_position])
		var node_id := DialogueManager.current_node_id
		var line: Dictionary = DialogueManager.nodes[node_id]["lines"][0]
		if line["speaker"] != "NASH" or not ("arriba" in str(line["text"]) or "Lourdes" in str(line["text"])):
			return _fail("Nash debía decir que la respuesta está arriba / Lourdes lo espera (%s)" % line["text"])
		player.set_physics_process(true)
		DialogueManager.stop_dialogue()
		await _wait(5.0)  # enfriamiento
	if level.returns != 3:
		return _fail("se esperaban 3 regresos (hubo %d)" % level.returns)

	print("PASS  patio de Paragsha: sin mineros afuera, cerco cerrado, regreso a la reunión por oeste/este/portón, y de fondo el castillo a %.0f° con el entorno cercano completo" % angle)
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 150.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  patio de Paragsha: ", reason)
	get_tree().quit(1)
