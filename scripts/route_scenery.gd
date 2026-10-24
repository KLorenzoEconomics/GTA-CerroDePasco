extends Node3D
## Calzada, laderas y casas a lo largo de la ruta del taxi. Se generan al arrancar a partir del Path3D (no se guardan en la
## escena): así cambiar la ruta en route_builder.gd no obliga a rehacer nada a mano.
##  * Calzada: una cinta de asfalto que sigue la curva exacta (sin huecos en las horquillas).
##  * Laderas: a la derecha el valle baja y a la izquierda el cerro sube, como en las calles de Cerro de Pasco. En el lado
##    de adentro de una curva cerrada la ladera se acorta para no doblarse sobre sí misma. Tres zonas (ver route_builder.gd):
##    urbano (suelo plano, veredas), el tajo (a la izquierda no hay ladera: lo ocupa el tajo de pit_site.gd) y la avenida
##    El Minero (tierra con bermas bajas).
##  * Edificios de ladrillo con comercios en el tramo urbano y casas con ventanas encendidas en el resto, pegadas a la calle.
## Los MultiMesh de las casas se llenan aquí (ver la nota de route_dressing.gd).

const RouteBuilder := preload("res://scripts/route_builder.gd")
const RoadModel := preload("res://scripts/road_model.gd")

## Perfiles de la ladera: [distancia al eje (m), altura respecto a la calle (m)]. Izquierda = cerro, derecha = valle.
const BANK := [[4.45, -0.25], [5.4, -0.12], [9.0, 0.9], [16.0, 3.6], [30.0, 9.0]]
const VALLEY := [[4.45, -0.25], [5.4, -0.45], [9.0, -1.8], [16.0, -5.2], [30.0, -12.0]]
const ROAD_EDGE := 4.45
## Bermas de tierra de la avenida El Minero (mismas distancias que BANK/VALLEY): montículo bajo a unos 8 m de la calle.
const BERM := [[4.45, -0.15], [5.4, 0.05], [9.0, 0.55], [16.0, 0.15], [30.0, -0.25]]
## Cuánto de la altura de la ladera se conserva en cada tramo de la calle: [[s, factor]...]. En el tramo urbano el suelo es
## plano (veredas y edificios); a la izquierda del tajo casi no hay ladera y en la avenida todo se aplana.
const HEIGHT_LEFT := [[0.0, 0.0], [150.0, 0.0], [185.0, 0.3], [232.0, 0.3], [252.0, 0.15], [400.0, 0.15]]
const HEIGHT_RIGHT := [[0.0, 0.0], [72.0, 0.0], [100.0, 1.0], [226.0, 1.0], [250.0, 0.2], [400.0, 0.2]]
## Colores del suelo por zona (se mezclan en los bordes): vereda de concreto, cerro oscuro, tierra de la avenida.
const COLOR_URBAN := Color(0.19, 0.19, 0.21)
const COLOR_HILL := Color(0.14, 0.11, 0.085)  # tierra seca del cerro (de noche)
const COLOR_DIRT := Color(0.26, 0.18, 0.12)

@export var path: Path3D
@export var seed_value := 4338
@export var sample_step := 2.0
## Una casa no se pone si hay otro tramo de la calle más cerca que esto (m).
@export var house_clearance := 15.0
## Zona que se deja libre (la meseta del castillo): centro y radio.
@export var keep_out_center := Vector3.ZERO
@export var keep_out_radius := 0.0
## El tajo: centro y radio de la zona que se deja libre de casas (borde del tajo + terraplén).
@export var pit_center := Vector3.ZERO
@export var pit_clear_radius := 0.0

var road: RefCounted
var house_count := 0
## Edificios de ladrillo del tramo urbano (incluidos en house_count).
var urban_count := 0


func _ready() -> void:
	if path == null:
		push_error("RouteScenery: falta el Path3D")
		return
	road = RoadModel.new(path.curve, 1.0)
	_build_surfaces()
	_build_houses()


# ---------------------------------------------------------------- calzada y laderas

func _build_surfaces() -> void:
	# Calzada de concreto gris agrietado como la de la Av. El Minero (textura en el mundo, sin UV: no se estira en las curvas)
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color.WHITE
	asphalt.albedo_texture = load("res://assets/terminal/concrete_wet.png") as Texture2D
	asphalt.uv1_triplanar = true
	asphalt.uv1_world_triplanar = true
	asphalt.uv1_scale = Vector3(1.0 / 14.0, 1.0 / 14.0, 1.0 / 14.0)
	asphalt.vertex_color_use_as_albedo = true
	asphalt.roughness = 0.45
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color.WHITE
	ground.vertex_color_use_as_albedo = true
	ground.roughness = 0.95
	_add_mesh("RoadSurface", _strip(true, 0.0, [[-ROAD_EDGE, 0.0], [ROAD_EDGE, 0.0]]), asphalt)
	_add_mesh("BankLeft", _strip(false, -1.0, BANK), ground)
	_add_mesh("ValleyRight", _strip(false, 1.0, VALLEY), ground)


func _add_mesh(node_name: String, mesh: ArrayMesh, material: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Cinta a lo largo de la ruta. `profile` = [[distancia lateral, altura]...] (a partir del eje si `symmetric`, o de un lado).
## `side` = -1 izquierda, +1 derecha.
func _strip(symmetric: bool, side: float, profile: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := int(road.length / sample_step) + 1
	var rows: Array = []  # por muestra: Array[Vector3] de la sección transversal
	var colors: Array[Color] = []
	for i in count:
		var s := minf(i * sample_step, road.length)
		var pos: Vector3 = road.position_at(s)
		var right: Vector3 = road.right_at(s)
		var row: Array[Vector3] = []
		if symmetric:
			for p: Array in profile:
				row.append(pos + right * float(p[0]) + Vector3(0.0, float(p[1]), 0.0))
		else:
			var scale := _side_scale(s, side, profile)
			var factor := _height_factor(s, side)
			var berm := _berm_weight(s)
			for j in profile.size():
				var p: Array = profile[j]
				var offset: float = ROAD_EDGE + (float(p[0]) - ROAD_EDGE) * scale
				var height: float = float(p[1]) * (0.35 + 0.65 * scale) * factor + float(BERM[j][1]) * berm
				row.append(pos + right * side * offset + Vector3(0.0, height, 0.0))
		rows.append(row)
		colors.append(_ground_color(s, symmetric))
	for i in count - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for j in a.size() - 1:
			# sentido horario visto desde arriba: es la cara que se ve en Godot
			_quad(st, a[j], a[j + 1], b[j], b[j + 1], not (side < 0.0 and not symmetric), colors[i], colors[i + 1])
	st.generate_normals()
	return st.commit()


## Cuánto se acorta la ladera en el lado de adentro de una curva cerrada (1 = completa) y, a la izquierda, junto al tajo.
func _side_scale(s: float, side: float, profile: Array) -> float:
	var scale := 1.0
	if side == RouteBuilder.PIT_SIDE:  # junto al tajo no hay ladera: el terraplén del tajo ocupa ese lado
		scale = lerpf(1.0, 0.12, smoothstep(RouteBuilder.PIT_START - 14.0, RouteBuilder.PIT_START + 4.0, s)
			* (1.0 - smoothstep(150.0, 172.0, s)))
	var kappa: float = road.kappa_at(s)
	if side * kappa >= 0.0 or absf(kappa) < 0.004:
		return scale
	var inner_radius := 1.0 / absf(kappa) - ROAD_EDGE
	var reach := float(profile[profile.size() - 1][0]) - ROAD_EDGE
	return minf(scale, clampf(inner_radius * 0.85 / reach, 0.12, 1.0))


## Factor de altura de la ladera en el tramo `s` (ver HEIGHT_LEFT / HEIGHT_RIGHT).
func _height_factor(s: float, side: float) -> float:
	var keys: Array = HEIGHT_LEFT if side == RouteBuilder.PIT_SIDE else HEIGHT_RIGHT
	if s <= float(keys[0][0]):
		return float(keys[0][1])
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if s <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), smoothstep(0.0, 1.0, (s - float(a[0])) / (float(b[0]) - float(a[0]))))
	return float(keys[keys.size() - 1][1])


## 0..1: cuánto de la avenida El Minero (bermas de tierra) hay en este tramo.
func _berm_weight(s: float) -> float:
	return smoothstep(RouteBuilder.AVENUE_START - 8.0, RouteBuilder.AVENUE_START + 22.0, s)


## Color del suelo (veredas en el tramo urbano, cerro oscuro, tierra en la avenida); la calzada es más clara en la avenida.
func _ground_color(s: float, asphalt: bool) -> Color:
	var avenue := _berm_weight(s)
	if asphalt:
		return Color(0.85, 0.87, 0.92).lerp(Color(0.95, 0.95, 0.97), avenue)  # concreto claro (se ve gris a la luz de los faroles)
	var urban := 1.0 - smoothstep(RouteBuilder.URBAN_END, RouteBuilder.URBAN_END + 24.0, s)
	return COLOR_HILL.lerp(COLOR_URBAN, urban).lerp(COLOR_DIRT, avenue)


## Un cuadrilátero a (i, j), b (i, j+1), c (i+1, j), d (i+1, j+1) como dos triángulos.
## `ca` es el color de la fila i (vértices a y b) y `cc` el de la fila i+1 (c y d).
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, right_handed: bool, ca: Color, cc: Color) -> void:
	var order: Array = [[a, ca], [c, cc], [b, ca], [b, ca], [c, cc], [d, cc]] if right_handed \
		else [[a, ca], [b, ca], [c, cc], [b, ca], [d, cc], [c, cc]]
	for item: Array in order:
		st.set_color(item[1])
		st.add_vertex(item[0])


# ---------------------------------------------------------------- casas y edificios

func _build_houses() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bodies := MultiMesh.new()
	bodies.transform_format = MultiMesh.TRANSFORM_3D
	bodies.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	bodies.mesh = box
	var windows := MultiMesh.new()
	windows.transform_format = MultiMesh.TRANSFORM_3D
	windows.use_colors = true
	windows.mesh = box
	var house_transforms: Array[Transform3D] = []
	var house_colors: Array[Color] = []
	var window_transforms: Array[Transform3D] = []
	var window_colors: Array[Color] = []

	# Tramo urbano: edificios de ladrillo de 3 a 5 pisos pegados unos a otros, con comercios en la planta baja
	for side in [-1.0, 1.0]:
		var us := rng.randf_range(2.0, 6.0)
		var left_limit := 40.0  # a la izquierda el tajo empieza pronto (su borde queda a ~16 m de la calle en s=70)
		while us < RouteBuilder.URBAN_END - 3.0 and (side != RouteBuilder.PIT_SIDE or us < left_limit):
			var width := rng.randf_range(7.0, 11.0)
			var depth := rng.randf_range(8.0, 11.0)
			var height := rng.randf_range(9.5, 16.0)
			var offset := ROAD_EDGE + 2.6 + depth * 0.5  # deja una vereda de 2.6 m
			var s_mid := us + width * 0.5
			var yaw: float = road.yaw_at(s_mid)
			var center: Vector3 = road.position_at(s_mid) + road.right_at(s_mid) * side * offset
			center.y = road.position_at(s_mid).y + 0.15 + height * 0.5
			var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled_local(Vector3(depth, height, width))
			house_transforms.append(Transform3D(basis, center))
			house_colors.append(_brick_color(rng))
			_add_urban_facade(rng, center, yaw, side, depth, width, height)
			urban_count += 1
			us += width + rng.randf_range(0.0, 1.2)

	for side in [-1.0, 1.0]:
		var s := rng.randf_range(RouteBuilder.URBAN_END + 4.0, RouteBuilder.URBAN_END + 12.0)
		while s < road.length - 90.0:  # la llegada queda despejada (plano de la garita)
			var width := rng.randf_range(6.0, 10.0)
			var depth := rng.randf_range(6.0, 9.0)
			var height := rng.randf_range(3.8, 8.5)
			var gap := rng.randf_range(2.0, 5.0)
			var chance := 0.9 if side < 0.0 else 0.55
			if s > RouteBuilder.AVENUE_START:
				chance *= 0.3  # la avenida es abierta: pocas casas y lejos
				gap += 7.0
			var step := width + rng.randf_range(1.5, 5.0)
			var place := rng.randf() < chance
			var offset := ROAD_EDGE + 0.8 + gap + depth * 0.5
			var s_mid := s + width * 0.5
			if place and _house_fits(s_mid, side, offset, depth, width):
				var yaw: float = road.yaw_at(s_mid)
				var center: Vector3 = road.position_at(s_mid) + road.right_at(s_mid) * side * offset
				var ground_h := _ground_height(side, offset, s_mid)
				center.y = road.position_at(s_mid).y + ground_h + height * 0.5
				var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled_local(Vector3(depth, height, width))
				house_transforms.append(Transform3D(basis, center))
				house_colors.append(_house_color(rng))
				_add_windows(window_transforms, window_colors, rng, center, yaw, side, depth, width, height)
			s += step

	house_count = house_transforms.size()
	var aabb := AABB(Vector3(-300, -60, -800), Vector3(600, 120, 900))
	bodies.custom_aabb = aabb
	windows.custom_aabb = aabb
	bodies.instance_count = house_transforms.size()
	for i in house_transforms.size():
		bodies.set_instance_transform(i, house_transforms[i])
		bodies.set_instance_color(i, house_colors[i])
	windows.instance_count = window_transforms.size()
	for i in window_transforms.size():
		windows.set_instance_transform(i, window_transforms[i])
		windows.set_instance_color(i, window_colors[i])

	var body_material := StandardMaterial3D.new()
	body_material.vertex_color_use_as_albedo = true
	body_material.roughness = 0.9
	var body_node := MultiMeshInstance3D.new()
	body_node.name = "Houses"
	body_node.multimesh = bodies
	body_node.material_override = body_material
	add_child(body_node)
	var window_material := StandardMaterial3D.new()
	window_material.vertex_color_use_as_albedo = true
	window_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var window_node := MultiMeshInstance3D.new()
	window_node.name = "Windows"
	window_node.multimesh = windows
	window_node.material_override = window_material
	window_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(window_node)


## Altura de la ladera (respecto a la calle) a una distancia lateral, con el mismo perfil de la cinta.
func _ground_height(side: float, offset: float, s: float) -> float:
	var profile: Array = BANK if side < 0.0 else VALLEY
	var scale := _side_scale(s, side, profile)
	var factor := _height_factor(s, side)
	var local := ROAD_EDGE + (offset - ROAD_EDGE) / maxf(scale, 0.01)
	var last: Array = profile[profile.size() - 1]
	if local >= float(last[0]):
		return float(last[1]) * (0.35 + 0.65 * scale) * factor
	for i in profile.size() - 1:
		var a: Array = profile[i]
		var b: Array = profile[i + 1]
		if local <= float(b[0]):
			var t := (local - float(a[0])) / (float(b[0]) - float(a[0]))
			return lerpf(float(a[1]), float(b[1]), t) * (0.35 + 0.65 * scale) * factor
	return 0.0


## La casa cabe si la ladera de ese lado no quedó acortada y no hay otro tramo de calle, el tajo ni el castillo cerca.
func _house_fits(s: float, side: float, offset: float, depth: float, width: float) -> bool:
	if _side_scale(s, side, BANK if side < 0.0 else VALLEY) < 0.999:
		return false
	var center: Vector3 = road.position_at(s) + road.right_at(s) * side * offset
	if keep_out_radius > 0.0 and Vector2(center.x - keep_out_center.x, center.z - keep_out_center.z).length() < keep_out_radius:
		return false
	if pit_clear_radius > 0.0 and Vector2(center.x - pit_center.x, center.z - pit_center.z).length() < pit_clear_radius:
		return false
	var reach := maxf(depth, width) * 0.5 + 3.0
	var j := 0
	while j < road.sample_count():
		var js: float = j * road.step
		if absf(js - s) > 30.0:  # otro tramo de la calle (no el de al lado)
			var p: Vector3 = road.position_at(js)
			if Vector2(p.x - center.x, p.z - center.z).length() < house_clearance + reach:
				return false
		j += 2
	# cerca de las curvas cerradas del mismo tramo también falta sitio
	for k in [-width * 0.5, 0.0, width * 0.5]:
		if absf(road.kappa_at(s + k)) > 0.03:
			return false
	return true


func _house_color(rng: RandomNumberGenerator) -> Color:
	var palette := [Color(0.34, 0.25, 0.20), Color(0.26, 0.29, 0.31), Color(0.40, 0.33, 0.24), Color(0.30, 0.22, 0.24),
		Color(0.22, 0.27, 0.24), Color(0.36, 0.34, 0.30)]
	return palette[rng.randi() % palette.size()] * rng.randf_range(0.8, 1.15)


## Ladrillo (tonos rojizos y pardos, algunos encalados) de los edificios del tramo urbano.
func _brick_color(rng: RandomNumberGenerator) -> Color:
	var palette := [Color(0.42, 0.20, 0.14), Color(0.48, 0.24, 0.16), Color(0.36, 0.19, 0.15), Color(0.44, 0.30, 0.22),
		Color(0.50, 0.40, 0.32), Color(0.40, 0.17, 0.13)]
	return palette[rng.randi() % palette.size()] * rng.randf_range(0.85, 1.15)


## Ventanas en la pared que mira a la calle; más o menos la mitad está encendida.
func _add_windows(out_t: Array[Transform3D], out_c: Array[Color], rng: RandomNumberGenerator, center: Vector3, yaw: float,
		side: float, depth: float, width: float, height: float) -> void:
	var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0))
	var face := 1.0 if side < 0.0 else -1.0  # la pared que mira a la calle: +X local si la casa está a la izquierda
	var rows := maxi(int((height - 1.4) / 2.4), 1)
	var cols := maxi(int(width / 3.0), 1)
	for r in rows:
		for c in cols:
			if rng.randf() > 0.62:
				continue
			var local := Vector3(face * (depth * 0.5 + 0.03), -height * 0.5 + 1.9 + r * 2.4,
				-width * 0.5 + (c + 0.5) * width / cols)
			var win_basis := basis.scaled_local(Vector3(0.06, 1.0, 1.1))
			out_t.append(Transform3D(win_basis, center + basis * local))
			out_c.append(Color(1.0, 0.78, 0.42) * rng.randf_range(0.75, 1.15))


## Fachada pintada de un edificio urbano (texturas street_shops_N del terminal: comercios abajo, ventanas y balcones arriba).
func _add_urban_facade(rng: RandomNumberGenerator, center: Vector3, yaw: float, side: float, depth: float, width: float,
		height: float) -> void:
	var face := 1.0 if side < 0.0 else -1.0
	var tex := load("res://assets/terminal/street_shops_%d.png" % (1 + rng.randi() % 3)) as Texture2D
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.85
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.5
	mat.uv1_scale = Vector3(width / 16.0, height / 12.0, 1.0)
	mat.uv1_offset = Vector3(float(rng.randi() % 4) * 0.25, 1.0 - height / 12.0, 0.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	var mi := MeshInstance3D.new()
	mi.name = "Facade%d" % urban_count
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0))
	mi.transform = Transform3D(Basis.from_euler(Vector3(0.0, yaw + face * PI / 2.0, 0.0)),
		center + basis * Vector3(face * (depth * 0.5 + 0.03), 0.0, 0.0))
	add_child(mi)


## Fachada de un edificio urbano: vitrina encendida y letrero de colores en la planta baja, y filas de ventanas en los pisos.
func _add_urban_front(out_t: Array[Transform3D], out_c: Array[Color], rng: RandomNumberGenerator, center: Vector3, yaw: float,
		side: float, depth: float, width: float, height: float) -> void:
	var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0))
	var face := 1.0 if side < 0.0 else -1.0
	var base_y := -height * 0.5 + 0.15  # el suelo del edificio (la planta baja empieza aquí)
	# vitrinas (dos o tres por local) y el letrero encima
	var shops := maxi(int(width / 4.5), 1)
	var sign_colors := [Color(1.0, 0.25, 0.2), Color(0.2, 0.55, 1.0), Color(1.0, 0.85, 0.15), Color(0.25, 0.9, 0.45),
		Color(1.0, 0.45, 0.1), Color(0.9, 0.3, 0.9), Color(0.95, 0.95, 1.0)]
	var sign_color: Color = sign_colors[rng.randi() % sign_colors.size()]
	for c in shops:
		var z_local := -width * 0.5 + (c + 0.5) * width / shops
		var shop_w := width / shops
		var window_basis := basis.scaled_local(Vector3(0.06, 1.7, shop_w * 0.72))
		out_t.append(Transform3D(window_basis, center + basis * Vector3(face * (depth * 0.5 + 0.03), base_y + 1.5, z_local)))
		out_c.append(Color(1.0, 0.82, 0.5) * rng.randf_range(0.55, 0.85))
		var sign_basis := basis.scaled_local(Vector3(0.10, 0.65, shop_w * 0.7))
		out_t.append(Transform3D(sign_basis, center + basis * Vector3(face * (depth * 0.5 + 0.06), base_y + 3.05, z_local)))
		out_c.append(sign_color * 0.8)
		if rng.randf() < 0.5:
			sign_color = sign_colors[rng.randi() % sign_colors.size()]
	# pisos de arriba
	var floors := maxi(int((height - 3.8) / 3.0), 1)
	var cols := maxi(int(width / 2.8), 2)
	for r in floors:
		for c in cols:
			if rng.randf() > 0.55:
				continue
			var local := Vector3(face * (depth * 0.5 + 0.03), base_y + 4.3 + r * 3.0, -width * 0.5 + (c + 0.5) * width / cols)
			var win_basis := basis.scaled_local(Vector3(0.06, 1.3, 1.2))
			out_t.append(Transform3D(win_basis, center + basis * local))
			out_c.append(Color(1.0, 0.78, 0.42) * rng.randf_range(0.5, 0.85))
