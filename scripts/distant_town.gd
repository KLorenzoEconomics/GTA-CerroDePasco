extends Node3D
## El pueblo a lo lejos: barrios de casas que trepan los cerros que rodean Paragsha, con sus ventanas encendidas, calles con
## filas de faroles de sodio y autos que van y vienen con los faros prendidos. Es la "sociedad" que vive de la mina: de noche,
## desde la explanada y por el ventanal de la sala, se ve como un mar de luces en la lluvia.
## Todo son `MultiMesh` que se llenan aquí, en `_ready` (un MultiMesh guardado desde Godot en modo headless pierde sus instancias).
## Las luces no son luces reales (no cuestan nada): son cuadritos emisivos que ignoran la niebla (`disable_fog`), más un halo
## aditivo en los faroles, para que la niebla de la explanada no se los coma.

@export var house_count := 1300
@export var seed_value := 4338
@export var car_count := 22
@export var center := Vector2(0.0, -40.0)
## Dónde caben los mineros del cálculo: el cubo (en el espacio de la escena) que contiene todo lo que se dibuja, para que el MultiMesh no se recorte mal.
@export var bounds := AABB(Vector3(-340, -20, -320), Vector3(680, 160, 640))
## Barrios, calles, castillo, y cuánta distancia al centro se deja libre y a qué altura mínima del suelo empiezan las casas (Paragsha por defecto;
## VUELTA AL TAJO los reemplaza en su propio script: scripts/race/race_town.gd).
var clusters: Array = CLUSTERS
var roads: Array = ROADS
var castle_xz: Vector2 = ParagshaTerrain.CASTLE_XZ
var keep_clear := 140.0
var min_ground := 2.0

## Barrios: [x, z, radio]. Se evitan el castillo y el tajo (la plaza del norte); rodean la explanada por el este, el oeste y el sur.
const CLUSTERS := [
	[150.0, 55.0, 38.0], [185.0, -10.0, 42.0], [165.0, -85.0, 40.0], [210.0, -150.0, 38.0], [135.0, 120.0, 36.0], [235.0, 60.0, 40.0],
	[-150.0, 60.0, 38.0], [-190.0, -5.0, 42.0], [-175.0, -90.0, 40.0], [-215.0, -155.0, 38.0], [-125.0, 125.0, 36.0], [-240.0, 70.0, 40.0],
	[-60.0, 150.0, 40.0], [60.0, 155.0, 40.0], [0.0, 190.0, 45.0], [-170.0, 170.0, 40.0], [175.0, 170.0, 40.0],
	[-150.0, -230.0, 40.0], [160.0, -235.0, 40.0],
]
## Calles con faroles: polilíneas (x, z) sobre los cerros.
const ROADS := [
	[[112.0, 78.0], [128.0, 25.0], [145.0, -35.0], [158.0, -105.0], [140.0, -170.0], [128.0, -235.0]],
	[[-112.0, 80.0], [-132.0, 18.0], [-150.0, -48.0], [-146.0, -118.0], [-152.0, -190.0], [-140.0, -250.0]],
	[[-210.0, 150.0], [-120.0, 128.0], [-30.0, 118.0], [60.0, 122.0], [150.0, 130.0], [235.0, 150.0]],
	[[225.0, 90.0], [252.0, 10.0], [262.0, -70.0], [246.0, -150.0]],
	[[-228.0, 95.0], [-256.0, 15.0], [-262.0, -65.0], [-248.0, -150.0]],
]
const LAMP_SPACING := 15.0
const LAMP_HEIGHT := 5.5
const SODIUM := Color(1.0, 0.68, 0.32)

var _cars: Array[Dictionary] = []
var _lights: MultiMesh
var _road_paths: Array[PackedVector2Array] = []
var _road_lengths: Array[float] = []
var _time := 0.0
## Cuántos elementos se armaron (un MultiMesh no se puede leer en headless: las pruebas lo piden aquí).
var houses_built := 0
var windows_built := 0
var lamps_built := 0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_build_houses(rng)
	_build_lamps()
	_build_cars(rng)
	set_process(true)


func _ground(x: float, z: float) -> float:
	return ParagshaTerrain.height(x, z)


static func _emissive_material(billboard := false, additive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
	if billboard:  # puntos y halos redondos y suaves (un cuadrado liso se vería como un bloque)
		m.albedo_texture = _soft_dot()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = false
	return m


static func _soft_dot() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex


func _multimesh(node_name: String, mesh: Mesh, material: Material, transforms: Array[Transform3D], colors: Array[Color]) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.custom_aabb = bounds
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm


## Casas: cajas bajas de colores apagados (se pierden en la noche) y, en la cara que mira a la explanada, ventanas encendidas.
func _build_houses(rng: RandomNumberGenerator) -> void:
	var body_t: Array[Transform3D] = []
	var body_c: Array[Color] = []
	var roof_t: Array[Transform3D] = []
	var roof_c: Array[Color] = []
	var win_t: Array[Transform3D] = []
	var win_c: Array[Color] = []
	var palette := [Color(0.22, 0.16, 0.13), Color(0.2, 0.2, 0.22), Color(0.26, 0.2, 0.14), Color(0.16, 0.2, 0.26), Color(0.24, 0.12, 0.1)]
	var per_cluster := int(ceil(float(house_count) / clusters.size()))
	for cluster: Array in clusters:
		var cc := Vector2(cluster[0], cluster[1])
		var radius: float = cluster[2]
		for _i in per_cluster:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * radius
			var pos := cc + Vector2(cos(a), sin(a)) * r
			var ground := _ground(pos.x, pos.y)
			if ground < min_ground or pos.distance_to(castle_xz) < 44.0 or pos.distance_to(center) < keep_clear:
				continue  # solo sobre los cerros (no en el llano) y lejos del castillo
			var width := rng.randf_range(4.0, 7.5)
			var depth := rng.randf_range(4.0, 6.5)
			var height := rng.randf_range(2.8, 5.5)
			var yaw := atan2(center.x - pos.x, center.y - pos.y) + rng.randf_range(-0.5, 0.5)  # la fachada mira a la explanada
			var basis := Basis(Vector3.UP, yaw)
			var origin := Vector3(pos.x, ground + height * 0.5 - 0.3, pos.y)
			body_t.append(Transform3D(basis * Basis.from_scale(Vector3(width, height, depth)), origin))
			body_c.append(palette[rng.randi() % palette.size()] * rng.randf_range(0.8, 1.3))
			# techo plano más oscuro (una calamina)
			roof_t.append(Transform3D(basis * Basis.from_scale(Vector3(width + 0.4, 0.25, depth + 0.4)), origin + Vector3(0, height * 0.5 + 0.1, 0)))
			roof_c.append(Color(0.12, 0.1, 0.1) * rng.randf_range(0.8, 1.3))
			# ventanas en la fachada que mira al patio: casi siempre alguna encendida (cálida o, a veces, blanca de tubo)
			var front := basis * Vector3(0, 0, 1)
			var side := basis * Vector3(1, 0, 0)
			var windows := rng.randi_range(1, 3)
			for w in windows:
				if rng.randf() < 0.22:
					continue  # apagada
				var offset := (float(w) - float(windows - 1) / 2.0) * (width / maxf(float(windows), 2.0))
				var wp := origin + front * (depth * 0.5 + 0.05) + side * offset + Vector3(0, height * 0.12, 0)
				var wb := basis * Basis.from_scale(Vector3(rng.randf_range(0.5, 0.85), rng.randf_range(0.45, 0.7), 1.0))
				win_t.append(Transform3D(wb, wp))
				var warm := Color(1.0, 0.6, 0.24) if rng.randf() < 0.82 else Color(0.7, 0.82, 1.0)  # luz cálida o de tubo
				win_c.append(warm * rng.randf_range(0.9, 1.4))
	houses_built = body_t.size()
	windows_built = win_t.size()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var body_mat := StandardMaterial3D.new()
	body_mat.vertex_color_use_as_albedo = true
	body_mat.roughness = 1.0
	_multimesh("Houses", box, body_mat, body_t, body_c)
	_multimesh("Roofs", box, body_mat, roof_t, roof_c)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_multimesh("Windows", quad, _emissive_material(), win_t, win_c)


func _sample_road(road: PackedVector2Array, d: float) -> Vector2:
	var left := d
	for i in range(1, road.size()):
		var leg := road[i].distance_to(road[i - 1])
		if left <= leg or i == road.size() - 1:
			return road[i - 1].lerp(road[i], clampf(left / maxf(leg, 0.001), 0.0, 1.0))
		left -= leg
	return road[road.size() - 1]


## Faroles de sodio a lo largo de las calles: un punto de luz y un halo aditivo grande, a media altura de la niebla.
func _build_lamps() -> void:
	var dot_t: Array[Transform3D] = []
	var dot_c: Array[Color] = []
	var halo_t: Array[Transform3D] = []
	var halo_c: Array[Color] = []
	for road_points: Array in roads:
		var road := PackedVector2Array()
		for p: Array in road_points:
			road.append(Vector2(p[0], p[1]))
		var length := 0.0
		for i in range(1, road.size()):
			length += road[i].distance_to(road[i - 1])
		_road_paths.append(road)
		_road_lengths.append(length)
		var d := 0.0
		var flip := 1.0
		while d < length:
			var p := _sample_road(road, d)
			var ahead := _sample_road(road, minf(d + 2.0, length))
			var dir := (ahead - p).normalized()
			var side := Vector2(-dir.y, dir.x) * 4.0 * flip  # los faroles se alternan a los lados de la calle
			var q := p + side
			var top := Vector3(q.x, _ground(q.x, q.y) + LAMP_HEIGHT, q.y)
			dot_t.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.9, 0.9, 0.9)), top))
			dot_c.append(SODIUM * 1.4)
			halo_t.append(Transform3D(Basis.IDENTITY.scaled(Vector3(6.0, 6.0, 6.0)), top))
			halo_c.append(Color(SODIUM.r, SODIUM.g, SODIUM.b, 0.22))
			flip = -flip
			d += LAMP_SPACING
	lamps_built = dot_t.size()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_multimesh("LampDots", quad, _emissive_material(true), dot_t, dot_c)
	_multimesh("LampHalos", quad, _emissive_material(true, true), halo_t, halo_c)


## Autos con los faros prendidos (blancos de frente, rojos de espaldas) que recorren las calles de ida y vuelta.
func _build_cars(rng: RandomNumberGenerator) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in car_count:
		var road := rng.randi() % _road_paths.size()
		_cars.append({"road": road, "d": rng.randf() * _road_lengths[road], "speed": rng.randf_range(5.0, 11.0) * (1.0 if rng.randf() < 0.5 else -1.0),
				"lane": rng.randf_range(1.0, 2.0)})
		for _k in 2:  # dos faros por auto
			transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.8, 0.8, 0.8)), Vector3.ZERO))
			colors.append(Color(1, 1, 1))
	_lights = _multimesh("CarLights", quad, _emissive_material(true), transforms, colors)
	_update_cars(0.0)


func _update_cars(delta: float) -> void:
	for i in _cars.size():
		var car: Dictionary = _cars[i]
		var road: PackedVector2Array = _road_paths[car["road"]]
		var length: float = _road_lengths[car["road"]]
		car["d"] = fposmod(float(car["d"]) + float(car["speed"]) * delta, length)
		var p := _sample_road(road, float(car["d"]))
		var ahead := _sample_road(road, minf(float(car["d"]) + 2.0, length))
		var dir := (ahead - p).normalized()
		if float(car["speed"]) < 0.0:
			dir = -dir
		var side := Vector2(-dir.y, dir.x)
		var forward_white := float(car["speed"]) > 0.0
		var lane := side * float(car["lane"]) * (1.0 if forward_white else -1.0)  # se maneja por la derecha
		var base := p + lane
		var y := _ground(base.x, base.y) + 0.9
		for k in 2:
			var lamp := base + side * (0.5 if k == 0 else -0.5) * 1.0
			_lights.set_instance_transform(i * 2 + k, Transform3D(Basis.IDENTITY.scaled(Vector3(0.7, 0.7, 0.7)), Vector3(lamp.x, y, lamp.y)))
			_lights.set_instance_color(i * 2 + k, Color(1.0, 0.96, 0.85) * 1.5 if forward_white else Color(1.0, 0.1, 0.06) * 1.2)


func _process(delta: float) -> void:
	_time += delta
	_update_cars(delta)
