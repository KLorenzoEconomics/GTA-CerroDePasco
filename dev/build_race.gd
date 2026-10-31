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

const BuildTaxi := preload("res://dev/build_taxi.gd")

const RAIL_HEIGHT := 0.8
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
	env.fog_density = 0.0055  # más ligera que en los niveles de historia: se ven los cerros, el pueblo y el castillo del fondo
	env.fog_light_color = Color(0.12, 0.18, 0.25)  # la bruma del fondo, más clara que el cielo: los cerros se recortan contra él
	env.ambient_light_color = Color(0.24, 0.27, 0.32)  # la pista es todo lo que se juega: más clara que los niveles de historia, pero sin teñir de azul los autos blancos
	env.ambient_light_energy = 1.35
	# El cielo es el nocturno de las otras escenas (night_sky.gdshader: estrellas, nubes y luna; CinematicGrade lo pone por estar en SKY_SCENES).
	# La luna queda alta hacia el noroeste: se ve al mirar hacia el castillo y el pueblo, y de ella sale la luz "Moon".
	var moon_dir := Vector3(-0.55, 0.52, -0.65).normalized()
	root.set_meta("moon_dir", moon_dir)
	var moon := root.get_node("Moon") as DirectionalLight3D
	moon.light_energy = 1.2
	moon.basis = Basis.looking_at(-moon_dir, Vector3.UP)

	# Circuito: tres vueltas seguidas para el modelo de calle del auto arcade
	var path := Path3D.new()
	path.name = "RacePath"
	path.curve = RouteBuilder.make_curve(track.path_points())
	root.add_child(path)

	# Una vuelta de muestras para dibujar (la calle de las tres vueltas se superpondría y parpadearía)
	var samples := _loop_samples(track, 2.0)
	_terrain(root)
	_ribbon_node(root, "Asphalt", samples, -RaceTrack.ROAD_HALF_WIDTH - 0.3, RaceTrack.ROAD_HALF_WIDTH + 0.3, 0.0, _asphalt_material(), Color.WHITE)
	_center_dashes(root, b, samples)
	_dressing(root)
	_pit(root)
	_towers(root, b, track)
	_gates(root, b, track)
	_finish_line(root, b, track)
	_scenery(root)
	_backdrop(root, b)
	_traffic(root, b)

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
	mat.albedo_color = Color.WHITE
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(1.0 / 14.0, 1.0 / 14.0, 1.0 / 14.0)  # igual que la calzada del viaje en taxi (route_scenery.gd)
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


## Terreno: entre el borde del tajo y la calle, llano; del lado del cerro, la ladera pegada a la calle (la misma de la Av. El Minero) y, más allá, un cuenco de
## cerros alrededor del circuito (RaceTrack.terrain_height). Las estaciones del anillo se miden desde la calle (`c` = radio del eje en ese ángulo): finas
## junto a ella, donde la ladera sube de golpe, y absolutas al fondo. El color es el de la tierra seca del cerro del viaje en taxi (vertex color).
static func _terrain(root: Node3D) -> void:
	var far_radii := [160.0, 176.0, 196.0, 220.0, 248.0, 280.0, 316.0, 356.0, 400.0, 450.0, 504.0, 560.0]
	var near_offsets := [-3.7, 3.3, 4.7, 5.6, 7.0, 9.0, 11.5, 14.5, 18.0, 22.0, 27.0, 33.0, 41.0, 52.0, 66.0]
	var segments := 288
	var stations := 1 + near_offsets.size() + far_radii.size()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var e := 1.5
	var dry := Color(0.15, 0.115, 0.085)  # COLOR_HILL de route_scenery.gd
	var dirt := Color(0.26, 0.18, 0.12)  # COLOR_DIRT
	var noise := FastNoiseLite.new()
	noise.seed = 4338
	noise.frequency = 0.045
	for j in segments + 1:
		var t := TAU * float(j) / segments
		var road_r := RaceTrack.road_radius(t)
		var last := 0.0
		for k in stations:
			var radius: float
			if k == 0:
				radius = RaceTrack.rim_radius(t)  # el borde del tajo (el pozo lleva su propio faldón debajo)
			elif k <= near_offsets.size():
				radius = road_r + float(near_offsets[k - 1])
			else:
				radius = maxf(float(far_radii[k - 1 - near_offsets.size()]), last + 8.0)
			last = radius
			var x := radius * cos(t)
			var z := -radius * sin(t)
			var h := RaceTrack.terrain_height(x, z)
			vertices.append(Vector3(x, h, z))
			var dhdx := (RaceTrack.terrain_height(x + e, z) - RaceTrack.terrain_height(x - e, z)) / (2.0 * e)
			var dhdz := (RaceTrack.terrain_height(x, z + e) - RaceTrack.terrain_height(x, z - e)) / (2.0 * e)
			normals.append(Vector3(-dhdx, 1.0, -dhdz).normalized())
			uvs.append(Vector2(x, z) / 12.0)
			var patch := 0.5 + 0.5 * noise.get_noise_2d(x, z)
			var soil := dry.lerp(dirt, smoothstep(0.35, 0.9, patch) * 0.8)
			soil = soil.lerp(Color(0.24, 0.2, 0.17), smoothstep(25.0, 80.0, h))  # los cerros altos, más pedregosos
			colors.append(soil * lerpf(1.0, 0.75, smoothstep(300.0, 560.0, radius)))
			if j > 0 and k > 0:
				var a := (j - 1) * stations + (k - 1)
				var b2 := j * stations + (k - 1)
				var c := (j - 1) * stations + k
				var d := j * stations + k
				indices.append_array([a, b2, c, b2, d, c])  # sentido horario visto desde arriba: si no, Godot descarta el suelo y queda un vacío negro
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95  # como el suelo del viaje en taxi
	_mesh_node(root, "Terrain", vertices, normals, uvs, colors, indices, material)


const STRETCH := RaceTrack.STRETCH  # cuánto se alarga el óvalo del tajo (el mismo en PitSite, el terreno y la calle)


## El tajo: el mismo del viaje en taxi (scripts/pit_site.gd: 22 bancos, roca con óxido, rampa de acarreo, torres de focos, luces en los bancos y camiones
## parados), en modo independiente en el centro del circuito. Se genera al arrancar.
static func _pit(root: Node3D) -> void:
	var pit := Node3D.new()
	pit.name = "Pit"
	pit.set_script(load(SCRIPT_DIR + "pit_site.gd"))
	pit.set("standalone", true)
	pit.set("stretch_amount", STRETCH)
	root.add_child(pit)


## Veredas, cerco de malla del lado del tajo, muros del lado del cerro, postes con cables, árboles secos, casas de la ladera y torres de alta tensión: todo lo que
## rodea la calle en el viaje en taxi (scripts/race/race_dressing.gd; MultiMesh que se llenan en `_ready`).
static func _dressing(root: Node3D) -> void:
	var dressing := Node3D.new()
	dressing.name = "Dressing"
	dressing.set_script(load(SCRIPT_DIR + "race/race_dressing.gd"))
	root.add_child(dressing)


## Postes de alumbrado por fuera de la baranda (scripts/race/race_scenery.gd).
static func _scenery(root: Node3D) -> void:
	var scenery := Node3D.new()
	scenery.name = "Scenery"
	scenery.set_script(load(SCRIPT_DIR + "race/race_scenery.gd"))
	root.add_child(scenery)


## Lo que se ve de fondo: el pueblo en los cerros con sus luces y sus calles (scripts/race/race_town.gd) y el Castillo de Lourdes sobre su loma.
static func _backdrop(root: Node3D, b: Node) -> void:
	var backdrop := Node3D.new()
	backdrop.name = "Backdrop"
	root.add_child(backdrop)
	var town := Node3D.new()
	town.name = "DistantTown"
	town.set_script(load(SCRIPT_DIR + "race/race_town.gd"))
	town.set("house_count", 2000)
	town.set("car_count", 34)
	town.set("center", Vector2.ZERO)
	backdrop.add_child(town)
	var spot := RaceTrack.CASTLE_XZ
	var castle: Node3D = BuildTaxi._build_castle(b, backdrop, Vector3(spot.x, 0.0, spot.y), RaceTrack.terrain_height(spot.x, spot.y), 0.0, Vector3.ZERO, false, Vector2.ZERO)
	castle.scale = Vector3.ONE * 1.5  # está lejos: más grande que en el viaje en taxi


## El tráfico del circuito: buses, combis, taxis y camionetas que dan vueltas por la derecha a la velocidad del rival (scripts/race/race_traffic.gd),
## repartidos por el anillo lejos unos de otros. [modelo, tinte, metros de vuelta donde arrancan, carril (+ = derecha)].
const TRAFFIC := [
	["bus", Color(1.0, 1.0, 1.0), 66.0, 2.6], ["combi", Color(1.0, 1.0, 1.0), 104.0, 2.1], ["taxi", Color(1.0, 0.82, 0.2), 140.0, 2.3],
	["bus", Color(0.9, 0.55, 0.55), 214.0, 2.6], ["auto_negro", Color(1.0, 1.0, 1.0), 250.0, 2.2],
	["taxi", Color(1.0, 0.82, 0.2), 284.0, 2.0], ["combi", Color(0.75, 0.85, 1.0), 318.0, 2.4], ["auto_trafico", Color(0.7, 0.75, 0.85), 352.0, 2.2],
	["bus", Color(0.65, 0.85, 0.7), 392.0, 2.6], ["taxi", Color(1.0, 0.82, 0.2), 430.0, 2.1], ["auto_negro", Color(1.0, 1.0, 1.0), 462.0, 2.4],
	["auto_trafico", Color(1.0, 1.0, 1.0), 532.0, 2.3],
]


static func _traffic(root: Node3D, b: Node) -> void:
	var group := Node3D.new()
	group.name = "Traffic"
	root.add_child(group)
	for i in TRAFFIC.size():
		var spec: Array = TRAFFIC[i]
		var node := Node3D.new()
		node.name = "Traffic%d" % i
		node.set_script(load(SCRIPT_DIR + "race/race_traffic.gd"))
		node.set_meta("kind", "bus" if str(spec[0]) == "bus" else "car")
		var loop_length: float = RaceTrack.new().loop_length
		node.set_meta("lap_start", 45.0 + float(i) * (loop_length - 105.0) / float(TRAFFIC.size() - 1))  # repartidos parejo (~31 m) y lejos de la parrilla y la meta
		node.set_meta("lane", float(spec[3]))
		node.visible = false
		group.add_child(node)
		var body := Node3D.new()
		body.name = "Body"
		node.add_child(body)
		var model: Node3D = b._model(body, str(spec[0]), "Shell")
		if spec[1] != Color.WHITE:
			b._tint_vehicle(model, spec[1])


## Torres de focos fuera del anillo: mástil + panel emisivo; las primeras llevan una luz de verdad (sin sombras).
static func _towers(root: Node3D, b: Node, track: RefCounted) -> void:
	var towers := Node3D.new()
	towers.name = "Towers"
	root.add_child(towers)
	for i in TOWER_COUNT:
		var d: float = track.loop_length * (float(i) + 0.25) / TOWER_COUNT
		var p: Vector3 = track.position_at_loop(d)
		var yaw: float = track.yaw_at_loop(d)
		var base := p - _right(yaw) * (RaceTrack.ROAD_HALF_WIDTH + 12.0)  # a la izquierda del avance = afuera del anillo (el tajo queda a la derecha), sobre la ladera
		var tower := Node3D.new()
		tower.name = "Tower%d" % i
		tower.position = Vector3(base.x, RaceTrack.terrain_height(base.x, base.z) - 0.3, base.z)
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
