extends Node
## El laberinto de mineros de la entrada de Paragsha: lo que se ve es lo que se toca. Cada fila es sólida exactamente donde hay mineros (nadie se cuela
## entre dos mineros pegados y no hay paredes invisibles), cada hueco está libre en todo su ancho visible y el camino hueco a hueco hasta la puerta
## se puede caminar de un tirón con la cápsula del jugador. Entre filas no hay nada que estorbe.
## (Los mineros están desordenados, fuera de línea: por eso el sellado se prueba cruzando la fila en cada x y no mirando un punto fijo.)
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestMinerMaze.tscn      Código de salida: 0 = PASS, 1 = FAIL.

const ROWS := [[29.0, 8.0], [23.0, -6.0], [17.0, 4.0]]
const GAP_HALF := 2.0
const PLAYER_RADIUS := 0.35
const PLAYER_HEIGHT := 1.8


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	await get_tree().process_frame  # (la raíz aún está armando sus hijos)
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	DialogueManager.stop_dialogue()
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = PLAYER_RADIUS
	shape.height = PLAYER_HEIGHT

	# 1. cada fila: sólida de cerco a cerco menos su hueco (en tres z de su grosor) y libre en el ancho del hueco
	for row: Array in ROWS:
		var z: float = row[0]
		var gap: float = row[1]
		var x := -33.6
		while x <= 33.6:
			var from_gap := absf(x - gap)
			for dz in [-0.6, -0.3, 0.0, 0.3, 0.6]:
				if from_gap <= GAP_HALF - 0.3 - PLAYER_RADIUS - 0.02 and _hits(space, shape, Vector3(x, 0.95, z + dz)):
					return _fail("fila z=%.0f: en x=%.1f (dentro del hueco, centro x=%.0f) hay algo invisible que estorba" % [z, x, gap])
			x += 0.1

	# 2. el hueco de cada fila se cruza de punta a punta (de sur a norte) por todo su ancho libre
	for row: Array in ROWS:
		var z: float = row[0]
		var gap: float = row[1]
		for dx in [-1.2, 0.0, 1.2]:
			if not _walks(space, shape, Vector3(gap + dx, 0.95, z + 2.0), Vector3(gap + dx, 0.95, z - 2.0)):
				return _fail("el hueco de la fila z=%.0f no se cruza en x=%.1f" % [z, gap + dx])

	# 3. fuera del hueco la fila no se cruza: ni entre dos mineros, ni de frente
	for row: Array in ROWS:
		var z: float = row[0]
		var gap: float = row[1]
		var x := -33.0
		while x <= 33.0:
			if absf(x - gap) >= GAP_HALF + 0.1 and _walks(space, shape, Vector3(x, 0.95, z + 2.0), Vector3(x, 0.95, z - 2.0)):
				return _fail("fila z=%.0f: se cruza en x=%.1f, y ahí no hay hueco" % [z, x])
			x += 0.1

	# 4. el recorrido entero: de la entrada al portón de las oficinas, hueco por hueco, con la cápsula del jugador
	var path: Array[Vector3] = [Vector3(0.0, 0.95, 38.0)]
	for row: Array in ROWS:
		var z: float = row[0]
		var gap: float = row[1]
		path.append(Vector3(gap, 0.95, z + 2.5))
		path.append(Vector3(gap, 0.95, z - 2.5))
	path.append(Vector3(0.0, 0.95, 11.0))
	for i in path.size() - 1:
		if not _walks(space, shape, path[i], path[i + 1]):
			return _fail("el camino por los huecos se corta entre %s y %s" % [path[i], path[i + 1]])

	# 5. entre filas no hay nada sólido a la altura de una persona (solo los cercos de los lados)
	for z in [26.0, 20.0]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-33.4, 1.0, z), Vector3(33.4, 1.0, z)))
		if not hit.is_empty():
			return _fail("entre las filas, a z=%.0f hay algo sólido en %s" % [z, hit["position"]])

	# 6. cada minero quieto tiene su cápsula justo donde se ve
	var checked := 0
	for crowd in level.find_children("MazeRow*", "MultiMeshInstance3D", true, false):
		var body := crowd.get_node_or_null("MazeBody") as StaticBody3D
		if body == null:
			return _fail("%s debía ser sólido" % crowd.name)
		if body.get_child_count() != crowd.count:
			return _fail("%s: %d mineros y %d cápsulas" % [crowd.name, crowd.count, body.get_child_count()])
		for i in crowd.count:
			var seen: Vector3 = (crowd.body_transform(i) as Transform3D).origin
			var solid: Vector3 = (body.get_child(i) as CollisionShape3D).position
			if absf(seen.x - solid.x) > 0.1 or absf(seen.z - solid.z) > 0.1:
				return _fail("%s: el minero %d se ve en (%.2f, %.2f) y es sólido en (%.2f, %.2f)" % [crowd.name, i, seen.x, seen.z, solid.x, solid.z])
			checked += 1
	print("PASS  laberinto de mineros: %d mineros, cada uno sólido donde se ve; huecos libres en todo su ancho, filas selladas fuera de ellos y camino completo a la puerta" % checked)
	get_tree().quit(0)


func _hits(space: PhysicsDirectSpaceState3D, shape: Shape3D, at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = 0xFFFFFFFF
	return not space.intersect_shape(query, 1).is_empty()


## ¿Se camina en línea recta de `a` a `b` sin chocar con nada?
func _walks(space: PhysicsDirectSpaceState3D, shape: Shape3D, a: Vector3, b: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, a)
	query.motion = b - a
	query.collision_mask = 0xFFFFFFFF
	if _hits(space, shape, a):
		return false
	var result := space.cast_motion(query)
	return result.size() >= 2 and result[0] >= 0.999


func _fail(reason: String) -> void:
	push_error("FAIL  " + reason)
	print("FAIL  " + reason)
	get_tree().quit(1)
