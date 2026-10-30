extends RefCounted
## Arma scenes/Race.tscn ("VUELTA AL TAJO"): un circuito cerrado en el borde del tajo. Se llama desde dev/build_scenes.gd
## (`-- --only=Race`); no hay nada hecho a mano en la escena. Reutiliza el auto arcade (arcade_car.gd), el taxi de Wilmer y la roca
## del tajo (PitSite.ROCK_SHADER). Todo es geometría simple sin sombras (presupuesto de la Vega 11, ver CLAUDE.md §0.1).
##
## Contenido: Path3D del circuito (3 vueltas seguidas, ver race_track.gd), calzada con rayas, barandas rojiblancas con postes,
## el tajo en terrazas, la meta con su pórtico, 8 puertas de control, torres de focos, el auto del jugador, el rival (Wilmer),
## el fantasma, la cámara de persecución y la lluvia.

const SCRIPT_DIR := "res://scripts/"
const RaceTrack := preload("res://scripts/race/race_track.gd")
const RouteBuilder := preload("res://scripts/route_builder.gd")
const PitSite := preload("res://scripts/pit_site.gd")

const PIT_RIM_RADIUS := 62.0
const PIT_TIERS := 14
const PIT_DEPTH := 56.0
const RAIL_HEIGHT := 0.95
const TOWER_COUNT := 8
const LIT_TOWERS := 4  # torres con luz de verdad (el resto solo paneles emisivos)


static func build(b: Node) -> void:
	var track: RefCounted = RaceTrack.new()
	var root := Node3D.new()
	root.name = "Race"
	root.set_script(load(SCRIPT_DIR + "race/race_level.gd"))
	root.set("default_state", 8)  # RACE
	root.set("show_hud", false)
	b._world(root)
	var env := (root.get_node("WorldEnvironment") as WorldEnvironment).environment as Environment
	env.fog_density = 0.008
	env.ambient_light_color = Color(0.2, 0.27, 0.36)  # la pista es todo lo que se juega: más clara que los niveles de historia
	env.ambient_light_energy = 1.5
	(root.get_node("Moon") as DirectionalLight3D).light_energy = 0.55

	# Circuito: tres vueltas seguidas para el modelo de calle del auto arcade
	var path := Path3D.new()
	path.name = "RacePath"
	path.curve = RouteBuilder.make_curve(track.path_points())
	root.add_child(path)

	# Una vuelta de muestras para dibujar (la calle de las tres vueltas se superpondría y parpadearía)
	var samples := _loop_samples(track, 2.0)
	_terrain(root, track)
	_ribbon_node(root, "Asphalt", samples, -RaceTrack.ROAD_HALF_WIDTH - 0.3, RaceTrack.ROAD_HALF_WIDTH + 0.3, 0.0, _asphalt_material(), Color.WHITE)
	_ribbon_node(root, "EdgeLineL", samples, -RaceTrack.ROAD_HALF_WIDTH + 0.35, -RaceTrack.ROAD_HALF_WIDTH + 0.6, 0.03, b._mat(Color(0.9, 0.9, 0.85), 0.25, 0.8), Color.WHITE)
	_ribbon_node(root, "EdgeLineR", samples, RaceTrack.ROAD_HALF_WIDTH - 0.6, RaceTrack.ROAD_HALF_WIDTH - 0.35, 0.03, b._mat(Color(0.9, 0.9, 0.85), 0.25, 0.8), Color.WHITE)
	_center_dashes(root, b, samples)
	_guardrails(root, samples)
	_pit(root, track)
	_towers(root, b, track)
	_gates(root, b, track)
	_finish_line(root, b, track)

	# Auto del jugador (se arma igual que el del taxi; race_level.gd le cambia el modelo según el vehículo elegido)
	var car := Node3D.new()
	car.name = "RaceCar"
	car.set_script(load(SCRIPT_DIR + "arcade_car.gd"))
	car.visible = false
	root.add_child(car)
	b._taxi_visual(car, "Visual", true, false)
	var hitbox := Area3D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = 0
	hitbox.collision_mask = 16
	var hit_shape := CollisionShape3D.new()
	var hit_box := BoxShape3D.new()
	hit_box.size = Vector3(1.95, 1.6, 4.8)
	hit_shape.shape = hit_box
	hit_shape.position.y = 0.9
	hitbox.add_child(hit_shape)
	car.add_child(hitbox)

	# Rival: el taxi de Wilmer a velocidad constante (race_level.gd lo mueve por la calle)
	var rival := Node3D.new()
	rival.name = "Rival"
	rival.set_script(load(SCRIPT_DIR + "race/race_rival.gd"))
	rival.visible = false
	root.add_child(rival)
	var rival_body := Node3D.new()
	rival_body.name = "Body"
	rival.add_child(rival_body)
	b._model(rival_body, "taxi", "TaxiModel")
	var rival_driver: Node3D = b._model(rival_body, "wilmer", "Driver")
	rival_driver.position = b.DRIVER_SEAT
	rival_driver.set("rest_anim", &"drive")
	rival_driver.set("talk_anim", &"drive")

	# Fantasma de la mejor carrera (race_level.gd le pone el modelo del vehículo guardado)
	var ghost := Node3D.new()
	ghost.name = "Ghost"
	ghost.visible = false
	root.add_child(ghost)

	var cam := Camera3D.new()
	cam.name = "ChaseCamera"
	cam.position = Vector3(0, 3.0, 9.0)
	cam.current = true
	root.add_child(cam)
	b._rain(root, Vector3(0, 12, 0))
	print("  race: circuito de %.0f m, curva más cerrada de radio %.0f m, calle de %.0f m" % [track.loop_length, 1.0 / track.tightest_curvature(), track.path_length()])
	b._save(root, "res://scenes/Race.tscn")


# ---------------------------------------------------------------- geometría

## Puntos del eje de una vuelta, cada `step` m, con su rumbo; el último repite al primero (cierra el anillo).
static func _loop_samples(track: RefCounted, step: float) -> Dictionary:
	var count := int(ceil(track.loop_length / step))
	var pos: Array[Vector3] = []
	var yaw := PackedFloat32Array()
	for i in count + 1:
		var d: float = track.loop_length * float(i) / count
		pos.append(track.position_at_loop(d))
		yaw.append(track.yaw_at_loop(d))
	return {"pos": pos, "yaw": yaw, "count": count}


static func _right(yaw: float) -> Vector3:
	return RouteBuilder.right_of(yaw)


## Cinta entre dos desplazamientos laterales del eje, a `lift` m sobre él.
static func _ribbon_node(parent: Node, node_name: String, samples: Dictionary, lat_a: float, lat_b: float, lift: float,
		material: Material, color: Color) -> MeshInstance3D:
	var pos: Array[Vector3] = samples["pos"]
	var yaw: PackedFloat32Array = samples["yaw"]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var run := 0.0
	for i in pos.size():
		if i > 0:
			run += pos[i].distance_to(pos[i - 1])
		var r := _right(yaw[i])
		vertices.append(pos[i] + r * lat_a + Vector3(0, lift, 0))
		vertices.append(pos[i] + r * lat_b + Vector3(0, lift, 0))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uvs.append(Vector2(0.0, run / 8.0))
		uvs.append(Vector2(1.0, run / 8.0))
		colors.append(color)
		colors.append(color)
		if i > 0:
			var k := (i - 1) * 2
			indices.append_array([k, k + 2, k + 1, k + 1, k + 2, k + 3])
	return _mesh_node(parent, node_name, vertices, normals, uvs, colors, indices, material)


static func _mesh_node(parent: Node, node_name: String, vertices: PackedVector3Array, normals: PackedVector3Array,
		uvs: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array, material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func _asphalt_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()  # el mismo concreto agrietado y mojado de la calzada del taxi, más oscuro
	mat.albedo_texture = load("res://assets/terminal/concrete_wet.png") as Texture2D
	mat.albedo_color = Color(0.95, 0.97, 1.05)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(1.0 / 10.0, 1.0 / 10.0, 1.0 / 10.0)
	mat.roughness = 0.45
	return mat


## Rayas discontinuas del centro: un solo mesh de cuadritos de 2 m cada 6 m.
static func _center_dashes(parent: Node, b: Node, samples: Dictionary) -> void:
	var pos: Array[Vector3] = samples["pos"]
	var yaw: PackedFloat32Array = samples["yaw"]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var i := 0
	while i + 1 < pos.size():
		var r := _right(yaw[i])
		var a := pos[i]
		var c := pos[i + 1]
		var base := vertices.size()
		for corner: Vector3 in [a - r * 0.12, a + r * 0.12, c - r * 0.12, c + r * 0.12]:
			vertices.append(corner + Vector3(0, 0.03, 0))
			normals.append(Vector3.UP)
			uvs.append(Vector2.ZERO)
			colors.append(Color.WHITE)
		indices.append_array([base, base + 2, base + 1, base + 1, base + 2, base + 3])
		i += 3
	_mesh_node(parent, "CenterDashes", vertices, normals, uvs, colors, indices, b._mat(Color(0.85, 0.82, 0.55), 0.15, 0.8))


## Barandas rojiblancas a los dos lados (cara interior, tapa y postes) en un solo mesh por lado.
static func _guardrails(parent: Node, samples: Dictionary) -> void:
	var pos: Array[Vector3] = samples["pos"]
	var yaw: PackedFloat32Array = samples["yaw"]
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # barandas reflectantes: se ven de noche sin depender de la luz
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: float in [-1.0, 1.0]:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		var x: float = side * (RaceTrack.ROAD_HALF_WIDTH + 0.15)
		for i in pos.size():
			var r := _right(yaw[i])
			var inward := -side * r
			var stripe := Color(0.5, 0.07, 0.08) if (i / 3) % 2 == 0 else Color(0.5, 0.5, 0.49)
			var foot := pos[i] + r * x
			# pared interior y tapa (0.3 m de ancho hacia afuera): cuatro vértices por muestra
			vertices.append(foot)
			vertices.append(foot + Vector3(0, RAIL_HEIGHT, 0))
			normals.append(inward)
			normals.append(inward)
			vertices.append(foot + Vector3(0, RAIL_HEIGHT, 0))
			vertices.append(foot + Vector3(0, RAIL_HEIGHT, 0) - inward * 0.3)
			normals.append(Vector3.UP)
			normals.append(Vector3.UP)
			for k in 4:
				uvs.append(Vector2.ZERO)
				colors.append(stripe)
			if i > 0:
				var k := (i - 1) * 4
				indices.append_array([k, k + 4, k + 1, k + 1, k + 4, k + 5])
				indices.append_array([k + 2, k + 6, k + 3, k + 3, k + 6, k + 7])
		# postes grises cada 8 m, tras la baranda
		var j := 0
		while j < pos.size() - 1:
			var r := _right(yaw[j])
			var foot := pos[j] + r * (x + side * 0.2)
			var base := vertices.size()
			var hx := 0.07
			for corner: Vector3 in [Vector3(-hx, 0, -hx), Vector3(hx, 0, -hx), Vector3(hx, 0, hx), Vector3(-hx, 0, hx)]:
				vertices.append(foot + corner)
				vertices.append(foot + corner + Vector3(0, RAIL_HEIGHT + 0.25, 0))
				normals.append(Vector3.UP)
				normals.append(Vector3.UP)
				uvs.append(Vector2.ZERO)
				uvs.append(Vector2.ZERO)
				colors.append(Color(0.3, 0.31, 0.34))
				colors.append(Color(0.3, 0.31, 0.34))
			for c in 4:
				var a0 := base + c * 2
				var a1 := base + ((c + 1) % 4) * 2
				indices.append_array([a0, a1, a0 + 1, a0 + 1, a1, a1 + 1])
			j += 4
		_mesh_node(parent, "Guardrail" + ("L" if side < 0.0 else "R"), vertices, normals, uvs, colors, indices, material)


## Altura del anillo del terreno a un ángulo (sigue a la calle para que no flote ni se hunda).
static func _ground_height(t: float) -> float:
	return RaceTrack.base_point(fposmod(t, TAU) / TAU).y - 0.45


## Terreno: un anillo de tierra desde el borde del tajo hasta lejos (baja al alejarse).
static func _terrain(root: Node3D, _track: RefCounted) -> void:
	var radii := [PIT_RIM_RADIUS - 6.0, 70.0, 96.0, 112.0, 130.0, 170.0, 260.0, 420.0]
	var segments := 144
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for j in segments + 1:
		var t := TAU * float(j) / segments
		var h := _ground_height(t)
		for k in radii.size():
			var radius: float = radii[k]
			var drop := 0.0
			if radius > 135.0:
				drop = (radius - 135.0) * 0.035
			vertices.append(Vector3(radius * cos(t), h - drop, -radius * sin(t)))
			normals.append(Vector3.UP)
			uvs.append(Vector2(radius * cos(t), -radius * sin(t)) / 12.0)
			var mud := 0.55 + 0.1 * sin(t * 7.0 + radius * 0.05)
			colors.append(Color(0.17, 0.12, 0.09) * mud * 1.6)
			if j > 0 and k > 0:
				var a := (j - 1) * radii.size() + (k - 1)
				var b2 := j * radii.size() + (k - 1)
				var c := (j - 1) * radii.size() + k
				var d := j * radii.size() + k
				indices.append_array([a, c, b2, b2, c, d])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95
	_mesh_node(root, "Terrain", vertices, normals, uvs, colors, indices, material)


## El tajo: terrazas concéntricas (pared + banco) con la roca del taxi (PitSite.ROCK_SHADER). Radio con irregularidades.
static func _pit(root: Node3D, _track: RefCounted) -> void:
	var shader := Shader.new()
	shader.code = PitSite.ROCK_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("glow", 0.8)
	var drop := PIT_DEPTH / PIT_TIERS
	var wall_run := 0.9
	var bench_run := 1.7
	var segments := 128
	# perfil de afuera hacia adentro: [recorrido radial acumulado, caída, es_pared]
	var profile: Array = [[0.0, 0.0, false]]
	var run := 0.0
	var fall := 0.0
	for tier in PIT_TIERS:
		run += wall_run
		fall += drop
		profile.append([run, fall, true])
		run += bench_run
		profile.append([run, fall, false])
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for j in segments + 1:
		var t := TAU * float(j) / segments
		var wobble := 1.0 + 0.05 * (sin(2.0 * t + 0.7) + 0.8 * sin(5.0 * t - 0.4) + 0.5 * sin(9.0 * t + 1.1))
		var rim := PIT_RIM_RADIUS * wobble
		var top := _ground_height(t) - 0.2
		for k in profile.size():
			var entry: Array = profile[k]
			var radius := maxf(rim - float(entry[0]) * wobble, 4.0)
			vertices.append(Vector3(radius * cos(t), top - float(entry[1]), -radius * sin(t)))
			normals.append(Vector3.UP)
			uvs.append(Vector2.ZERO)
			var shade := 0.34 + 0.05 * sin(t * 11.0 + k) + 0.02 * float(k % 5)
			if bool(entry[2]):
				colors.append(Color(0.26, 0.22, 0.2) * (0.85 + 0.12 * sin(t * 3.0 + k * 0.4)))
			else:
				colors.append(Color(shade, shade * 0.93, shade * 0.85))
			if j > 0 and k > 0:
				var a := (j - 1) * profile.size() + (k - 1)
				var b2 := j * profile.size() + (k - 1)
				var c := (j - 1) * profile.size() + k
				var d := j * profile.size() + k
				indices.append_array([a, c, b2, b2, c, d])
	_mesh_node(root, "Pit", vertices, normals, uvs, colors, indices, material)
	# piso del fondo
	var disk := CylinderMesh.new()
	disk.top_radius = 12.0
	disk.bottom_radius = 12.0
	disk.height = 0.2
	disk.radial_segments = 24
	var disk_node := MeshInstance3D.new()
	disk_node.name = "PitFloor"
	disk_node.mesh = disk
	disk_node.position = Vector3(0, _ground_height(0.0) - 0.2 - PIT_DEPTH - 0.1, 0)
	disk_node.material_override = material
	disk_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disk_node)


## Torres de focos fuera del anillo: mástil + panel emisivo; las primeras llevan una luz de verdad (sin sombras).
static func _towers(root: Node3D, b: Node, track: RefCounted) -> void:
	var towers := Node3D.new()
	towers.name = "Towers"
	root.add_child(towers)
	for i in TOWER_COUNT:
		var d: float = track.loop_length * (float(i) + 0.25) / TOWER_COUNT
		var p: Vector3 = track.position_at_loop(d)
		var yaw: float = track.yaw_at_loop(d)
		var base := p + _right(yaw) * (RaceTrack.ROAD_HALF_WIDTH + 9.0)  # a la derecha del avance = afuera del anillo (el tajo queda a la izquierda)
		var tower := Node3D.new()
		tower.name = "Tower%d" % i
		tower.position = Vector3(base.x, base.y - 0.4, base.z)
		tower.rotation.y = yaw
		towers.add_child(tower)
		b._box(tower, "Mast", Vector3(0.45, 15.0, 0.45), Vector3(0, 7.5, 0), Color(0.14, 0.14, 0.16), false)
		var panel: Node3D = b._box(tower, "Panel", Vector3(5.0, 1.8, 0.3), Vector3(0, 15.5, 0), Color(1.0, 0.92, 0.7), false, 3.0, 0.5)
		panel.rotation.x = deg_to_rad(-12.0)
		if i < LIT_TOWERS:
			b._lamp(tower, "Light", Vector3(0, 14.0, -2.0), 3.2, 60.0, Color(1.0, 0.86, 0.6), false)


## Las 8 puertas de control: dos postes y una barra con el número. race_level.gd les cambia el color de la barra (siguiente / pasada).
static func _gates(root: Node3D, b: Node, track: RefCounted) -> void:
	var gates := Node3D.new()
	gates.name = "Gates"
	root.add_child(gates)
	for i in RaceTrack.CHECKPOINTS:
		var d: float = track.checkpoint_loop_distance(i)
		var gate := Node3D.new()
		gate.name = "Gate%d" % i
		gate.position = track.position_at_loop(d)
		gate.rotation.y = track.yaw_at_loop(d)
		gates.add_child(gate)
		var edge := RaceTrack.ROAD_HALF_WIDTH + 0.6
		for side: float in [-1.0, 1.0]:
			b._box(gate, "Post" + ("L" if side < 0.0 else "R"), Vector3(0.35, 4.6, 0.35), Vector3(side * edge, 2.3, 0), Color(0.2, 0.22, 0.25), false)
		var bar := MeshInstance3D.new()
		bar.name = "Bar"
		var bar_mesh := BoxMesh.new()
		bar_mesh.size = Vector3(edge * 2.0 + 0.35, 0.55, 0.3)
		bar.mesh = bar_mesh
		bar.position = Vector3(0, 4.6, 0)
		var bar_mat := StandardMaterial3D.new()
		bar_mat.albedo_color = Color(0.1, 0.45, 0.7)
		bar_mat.emission_enabled = true
		bar_mat.emission = Color(0.1, 0.55, 0.9)
		bar_mat.emission_energy_multiplier = 1.2
		bar.material_override = bar_mat
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate.add_child(bar)
		var label := Label3D.new()
		label.name = "Number"
		label.text = str(i + 1)
		label.font_size = 96
		label.pixel_size = 0.006
		label.outline_size = 14
		label.modulate = Color(1, 1, 1)
		label.position = Vector3(0, 4.62, 0.17)
		gate.add_child(label)


## La meta: franja a cuadros sobre la calle y pórtico con el cartel.
static func _finish_line(root: Node3D, b: Node, track: RefCounted) -> void:
	var finish := Node3D.new()
	finish.name = "FinishLine"
	finish.position = track.position_at_loop(0.0)
	finish.rotation.y = track.yaw_at_loop(0.0)
	root.add_child(finish)
	var image := Image.create(32, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 32:
			var white := ((x / 4) + (y / 4)) % 2 == 0
			image.set_pixel(x, y, Color(0.93, 0.93, 0.9) if white else Color(0.06, 0.06, 0.07))
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 0.6
	var strip := MeshInstance3D.new()
	strip.name = "Checker"
	var quad := QuadMesh.new()
	quad.size = Vector2(RaceTrack.ROAD_HALF_WIDTH * 2.0, 2.0)
	strip.mesh = quad
	strip.material_override = material
	strip.position = Vector3(0, 0.05, 0)
	strip.rotation.x = -PI / 2.0
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	finish.add_child(strip)
	var edge := RaceTrack.ROAD_HALF_WIDTH + 0.9
	for side: float in [-1.0, 1.0]:
		b._box(finish, "Pylon" + ("L" if side < 0.0 else "R"), Vector3(0.6, 7.0, 0.6), Vector3(side * edge, 3.5, 0), Color(0.16, 0.17, 0.2), false)
	var banner: Node3D = b._box(finish, "Banner", Vector3(edge * 2.0 + 0.6, 1.6, 0.4), Vector3(0, 7.0, 0), Color(0.08, 0.08, 0.1), false, 0.0)
	var banner_label := Label3D.new()
	banner_label.name = "Title"
	banner_label.text = "META"
	banner_label.font_size = 128
	banner_label.pixel_size = 0.009
	banner_label.outline_size = 16
	banner_label.modulate = Color(1.0, 0.9, 0.4)
	banner_label.position = Vector3(0, 0, 0.22)
	banner.add_child(banner_label)
