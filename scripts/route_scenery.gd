extends Node3D
## Calzada, laderas y casas a lo largo de la ruta del taxi. Se generan al arrancar a partir del Path3D (no se guardan en la
## escena): así cambiar la ruta en route_builder.gd no obliga a rehacer nada a mano.
##  * Calzada: una cinta de asfalto que sigue la curva exacta (sin huecos en las horquillas).
##  * Laderas: a la izquierda el cerro sube y a la derecha el valle baja, como en las calles de Cerro de Pasco. En el lado
##    de adentro de una curva cerrada la ladera se acorta para no doblarse sobre sí misma.
##  * Casas: cajas con ventanas encendidas, pegadas a la calle y apoyadas en la ladera.
## Los MultiMesh de las casas se llenan aquí (ver la nota de route_dressing.gd).

const RouteBuilder := preload("res://scripts/route_builder.gd")
const RoadModel := preload("res://scripts/road_model.gd")

## Perfiles de la ladera: [distancia al eje (m), altura respecto a la calle (m)]. Izquierda = cerro, derecha = valle.
const BANK := [[4.45, -0.25], [5.4, -0.12], [9.0, 0.9], [16.0, 3.6], [30.0, 9.0]]
const VALLEY := [[4.45, -0.25], [5.4, -0.45], [9.0, -1.8], [16.0, -5.2], [30.0, -12.0]]
const ROAD_EDGE := 4.45

@export var path: Path3D
@export var seed_value := 4338
@export var sample_step := 2.0
## Una casa no se pone si hay otro tramo de la calle más cerca que esto (m).
@export var house_clearance := 15.0
## Zona que se deja libre (la meseta del castillo): centro y radio.
@export var keep_out_center := Vector3.ZERO
@export var keep_out_radius := 0.0

var road: RefCounted
var house_count := 0


func _ready() -> void:
	if path == null:
		push_error("RouteScenery: falta el Path3D")
		return
	road = RoadModel.new(path.curve, 1.0)
	_build_surfaces()
	_build_houses()


# ---------------------------------------------------------------- calzada y laderas

func _build_surfaces() -> void:
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color(0.15, 0.16, 0.19)
	asphalt.roughness = 0.4
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color(0.085, 0.09, 0.09)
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
			for p: Array in profile:
				var offset: float = ROAD_EDGE + (float(p[0]) - ROAD_EDGE) * scale
				var height: float = float(p[1]) * (0.35 + 0.65 * scale)
				row.append(pos + right * side * offset + Vector3(0.0, height, 0.0))
		rows.append(row)
	for i in count - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for j in a.size() - 1:
			# sentido horario visto desde arriba: es la cara que se ve en Godot
			if side < 0.0 and not symmetric:
				_quad(st, a[j], a[j + 1], b[j], b[j + 1], false)
			else:
				_quad(st, a[j], a[j + 1], b[j], b[j + 1], true)
	st.generate_normals()
	return st.commit()


## Cuánto se acorta la ladera en el lado de adentro de una curva cerrada (1 = completa).
func _side_scale(s: float, side: float, profile: Array) -> float:
	var kappa: float = road.kappa_at(s)
	if side * kappa >= 0.0 or absf(kappa) < 0.004:
		return 1.0
	var inner_radius := 1.0 / absf(kappa) - ROAD_EDGE
	var reach := float(profile[profile.size() - 1][0]) - ROAD_EDGE
	return clampf(inner_radius * 0.85 / reach, 0.12, 1.0)


## Un cuadrilátero a (i, j), b (i, j+1), c (i+1, j), d (i+1, j+1) como dos triángulos.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, right_handed: bool) -> void:
	if right_handed:
		for v: Vector3 in [a, c, b, b, c, d]:
			st.add_vertex(v)
	else:
		for v: Vector3 in [a, b, c, b, d, c]:
			st.add_vertex(v)


# ---------------------------------------------------------------- casas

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

	for side in [-1.0, 1.0]:
		var s := rng.randf_range(8.0, 16.0)
		while s < road.length - 12.0:
			var width := rng.randf_range(6.0, 10.0)
			var depth := rng.randf_range(6.0, 9.0)
			var height := rng.randf_range(3.8, 8.5)
			var gap := rng.randf_range(2.0, 5.0)
			var chance := 0.9 if side < 0.0 else 0.55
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
	var aabb := AABB(Vector3(-200, -60, -800), Vector3(400, 120, 900))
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
	var local := ROAD_EDGE + (offset - ROAD_EDGE) / maxf(scale, 0.01)
	var last: Array = profile[profile.size() - 1]
	if local >= float(last[0]):
		return float(last[1]) * (0.35 + 0.65 * scale)
	for i in profile.size() - 1:
		var a: Array = profile[i]
		var b: Array = profile[i + 1]
		if local <= float(b[0]):
			var t := (local - float(a[0])) / (float(b[0]) - float(a[0]))
			return lerpf(float(a[1]), float(b[1]), t) * (0.35 + 0.65 * scale)
	return 0.0


## La casa cabe si la ladera de ese lado no quedó acortada y no hay otro tramo de calle ni el castillo cerca.
func _house_fits(s: float, side: float, offset: float, depth: float, width: float) -> bool:
	if _side_scale(s, side, BANK if side < 0.0 else VALLEY) < 0.999:
		return false
	var center: Vector3 = road.position_at(s) + road.right_at(s) * side * offset
	if keep_out_radius > 0.0 and Vector2(center.x - keep_out_center.x, center.z - keep_out_center.z).length() < keep_out_radius:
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
