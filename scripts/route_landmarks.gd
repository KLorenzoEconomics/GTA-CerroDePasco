extends Node3D
## Elementos sueltos a lo largo de la ruta del taxi, colocados por distancia de la calle (m) sobre el Path3D (no se guardan en
## la escena: así cambiar la ruta en route_builder.gd no obliga a rehacer nada):
##  * Tramo urbano: veredas elevadas a los dos lados (los edificios los pone route_scenery.gd).
##  * Avenida El Minero (a partir de RouteBuilder.AVENUE_START): árboles secos, postes con cables, torres de alta tensión,
##    un semáforo sobre la calle, la torre minera marrón a la izquierda y el rótulo "Av. EL MINERO" pintado en la calzada
##    (fotos de reference/ruta/).
## Los árboles van en dos MultiMesh (se rellenan aquí: ver la nota de route_dressing.gd); lo demás son pocas mallas.

const RouteBuilder := preload("res://scripts/route_builder.gd")
const RoadModel := preload("res://scripts/road_model.gd")

@export var path: Path3D
@export var seed_value := 2026

var road: RefCounted
var tree_count := 0
var pylon_count := 0
## Nodos que la prueba busca: la torre minera y el semáforo.
var mining_tower: Node3D
var traffic_light: Node3D

var _rng := RandomNumberGenerator.new()
var _mats: Dictionary = {}


func _ready() -> void:
	if path == null:
		push_error("RouteLandmarks: falta el Path3D")
		return
	road = RoadModel.new(path.curve, 1.0)
	_rng.seed = seed_value
	_build_sidewalks()
	_build_trees()
	_build_poles()
	_build_pylons()
	_build_traffic_light()
	_build_mining_tower()
	_build_road_text()


func _mat(color: Color, emission := 0.0, unshaded := false) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [color, emission, unshaded]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
		m.disable_fog = emission > 3.0
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, color: Color, emission := 0.0, yaw := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = _mat(color, emission)
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Punto a la derecha (+) o izquierda (-) de la calle a la distancia `s`, a `offset` m del eje y con la altura de la calle.
func _at(s: float, offset: float) -> Vector3:
	return road.position_at(s) + road.right_at(s) * offset


# ---------------------------------------------------------------- tramo urbano

func _build_sidewalks() -> void:
	var length := RouteBuilder.URBAN_END + 4.0
	for side in [-1.0, 1.0]:
		var mid := length * 0.5
		var pos := _at(mid, side * (4.45 + 1.3))
		var node := _box(self, "Sidewalk%s" % ("L" if side < 0.0 else "R"), Vector3(2.6, 0.18, length),
			Vector3(pos.x, pos.y + 0.09, pos.z), Color(0.27, 0.27, 0.29))
		node.rotation.y = road.yaw_at(mid)


# ---------------------------------------------------------------- avenida El Minero

func _build_trees() -> void:
	var trunks := MultiMesh.new()
	trunks.transform_format = MultiMesh.TRANSFORM_3D
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.1
	trunk_mesh.bottom_radius = 0.18
	trunk_mesh.height = 2.0
	trunks.mesh = trunk_mesh
	var crowns := MultiMesh.new()
	crowns.transform_format = MultiMesh.TRANSFORM_3D
	crowns.use_colors = true
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.0
	crown_mesh.height = 2.0
	crown_mesh.radial_segments = 8
	crown_mesh.rings = 5
	crowns.mesh = crown_mesh
	var trunk_t: Array[Transform3D] = []
	var crown_t: Array[Transform3D] = []
	var crown_c: Array[Color] = []
	for side in [-1.0, 1.0]:
		var s := RouteBuilder.AVENUE_START - 4.0 + _rng.randf_range(0.0, 8.0)
		while s < road.length - 80.0:  # la llegada queda despejada para el plano de la garita
			if absf(road.kappa_at(s)) < 0.05 and _rng.randf() < 0.85:
				var offset: float = side * _rng.randf_range(8.6, 12.5)
				var base := _at(s, offset)
				var height := _rng.randf_range(3.2, 5.2)
				trunk_t.append(Transform3D(Basis().scaled(Vector3(1, height / 2.0, 1)), base + Vector3(0, height * 0.25, 0)))
				for k in 4:  # copa de varias masas irregulares (árbol seco de la puna)
					var spread := height * 0.28
					var c := base + Vector3(_rng.randf_range(-spread, spread), height * _rng.randf_range(0.55, 0.95), _rng.randf_range(-spread, spread))
					var sc := Vector3(_rng.randf_range(0.8, 1.3), _rng.randf_range(0.9, 1.6), _rng.randf_range(0.8, 1.3)) * height * 0.22
					crown_t.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(sc), c))
					crown_c.append(Color(0.2, 0.19, 0.1).lerp(Color(0.3, 0.25, 0.12), _rng.randf()))
				tree_count += 1
			s += _rng.randf_range(11.0, 19.0)
	_fill(trunks, trunk_t, [])
	_fill(crowns, crown_t, crown_c)
	_add_multimesh("TreeTrunks", trunks, _mat(Color(0.12, 0.09, 0.07)))
	var crown_mat := StandardMaterial3D.new()
	crown_mat.vertex_color_use_as_albedo = true
	crown_mat.roughness = 1.0
	_add_multimesh("TreeCrowns", crowns, crown_mat)


func _fill(mm: MultiMesh, transforms: Array[Transform3D], colors: Array[Color]) -> void:
	if not colors.is_empty():
		mm.use_colors = true
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i])
	mm.custom_aabb = AABB(Vector3(-300, -60, -800), Vector3(500, 160, 900))


func _add_multimesh(node_name: String, mm: MultiMesh, material: Material) -> void:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Postes de madera con travesaños y cables que cuelgan entre ellos (líneas finas, sin luz).
func _build_poles() -> void:
	var wood := Color(0.17, 0.12, 0.09)
	var wire_st := SurfaceTool.new()
	wire_st.begin(Mesh.PRIMITIVE_LINES)
	var previous: Array = []  # los extremos de los cables del poste anterior
	var i := 0
	var s := RouteBuilder.AVENUE_START - 18.0
	while s < road.length - 60.0:  # sin postes cerca del plano de llegada
		var side := -1.0
		var base := _at(s, side * 7.8)
		var pole := _box(self, "Pole%d" % i, Vector3(0.28, 9.0, 0.28), base + Vector3(0, 4.5, 0), wood)
		pole.rotation.y = road.yaw_at(s)
		var arm_yaw: float = road.yaw_at(s)
		_box(self, "PoleArm%d" % i, Vector3(0.14, 0.14, 3.2), base + Vector3(0, 8.4, 0), wood, 0.0, arm_yaw)
		var right: Vector3 = road.right_at(s)
		var forward := Vector3(-sin(arm_yaw), 0.0, -cos(arm_yaw))
		var tips: Array = []
		for k in 3:
			tips.append(base + Vector3(0, 8.5, 0) + forward * (-1.4 + k * 1.4))
		if not previous.is_empty():
			for k in 3:
				_wire(wire_st, previous[k], tips[k], 0.7)
		previous = tips
		# cable que cruza la calle hacia el otro lado de vez en cuando
		if i % 3 == 1:
			var across := _at(s, 7.0) + Vector3(0, 8.0, 0)
			_wire(wire_st, tips[1], across, 1.0)
			_box(self, "PoleFar%d" % i, Vector3(0.24, 8.4, 0.24), _at(s, 7.0) + Vector3(0, 4.2, 0), wood)
		i += 1
		s += 24.0
	var mi := MeshInstance3D.new()
	mi.name = "Wires"
	mi.mesh = wire_st.commit()
	mi.material_override = _mat(Color(0.03, 0.03, 0.035), 0.0, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Un cable entre dos puntos con una caída suave al medio (`sag` m).
func _wire(st: SurfaceTool, a: Vector3, b: Vector3, sag: float) -> void:
	var last := a
	for k in range(1, 7):
		var t := float(k) / 6.0
		var p := a.lerp(b, t) - Vector3(0, sag * sin(t * PI), 0)
		st.add_vertex(last)
		st.add_vertex(p)
		last = p


## Torres de alta tensión de reticulado (cuatro patas que se afinan, travesaños y diagonales), lejos, a la derecha.
func _build_pylons() -> void:
	for spec: Array in [[262.0, 52.0], [338.0, 46.0]]:
		var base := _at(float(spec[0]), float(spec[1]))
		var tower := Node3D.new()
		tower.name = "Pylon%d" % pylon_count
		tower.position = Vector3(base.x, base.y - 0.5, base.z)
		add_child(tower)
		var steel := Color(0.2, 0.22, 0.25)
		var h := 30.0
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var leg := _box(tower, "Leg", Vector3(0.3, h, 0.3), Vector3(sx * 2.4, h * 0.5, sz * 2.4), steel)
				leg.rotation = Vector3(-sz * 0.085, 0.0, sx * 0.085)  # las patas se inclinan hacia adentro
		for level in [0.22, 0.5, 0.74]:
			var w := lerpf(2.6, 0.9, level)
			for sz in [-1.0, 1.0]:
				_box(tower, "BraceX", Vector3(w * 2.0, 0.18, 0.18), Vector3(0, h * level, sz * w), steel)
			for sx in [-1.0, 1.0]:
				_box(tower, "BraceZ", Vector3(0.18, 0.18, w * 2.0), Vector3(sx * w, h * level, 0), steel)
		for arm in [[0.8, 7.5], [0.9, 6.0]]:
			_box(tower, "CrossArm", Vector3(arm[1] * 2.0, 0.3, 0.3), Vector3(0, h * float(arm[0]), 0), steel)
		_box(tower, "Beacon", Vector3(0.4, 0.4, 0.4), Vector3(0, h + 0.4, 0), Color(1.0, 0.1, 0.08), 5.0)
		pylon_count += 1


func _build_traffic_light() -> void:
	var s := 302.0
	var base := _at(s, 6.0)
	var light := Node3D.new()
	light.name = "TrafficLight"
	light.position = base
	light.rotation.y = road.yaw_at(s)
	add_child(light)
	traffic_light = light
	var pole_color := Color(0.75, 0.6, 0.12)  # el poste amarillo de las fotos
	_box(light, "Pole", Vector3(0.22, 6.2, 0.22), Vector3(0, 3.1, 0), pole_color)
	_box(light, "Base", Vector3(0.7, 0.7, 0.7), Vector3(0, 0.35, 0), Color(0.45, 0.43, 0.4))
	_box(light, "Arm", Vector3(6.4, 0.16, 0.16), Vector3(-3.0, 6.0, 0), pole_color)  # sale hacia la calle (a la izquierda del poste)
	_box(light, "Housing", Vector3(0.45, 1.25, 0.4), Vector3(-5.4, 5.3, 0), Color(0.1, 0.1, 0.11))
	_box(light, "LampRed", Vector3(0.3, 0.3, 0.06), Vector3(-5.4, 5.65, 0.21), Color(0.35, 0.05, 0.05))
	_box(light, "LampAmber", Vector3(0.3, 0.3, 0.06), Vector3(-5.4, 5.3, 0.21), Color(0.35, 0.25, 0.04))
	_box(light, "LampGreen", Vector3(0.3, 0.3, 0.06), Vector3(-5.4, 4.95, 0.21), Color(0.3, 1.0, 0.45), 6.0)
	var glow := OmniLight3D.new()
	glow.name = "TrafficGlow"
	glow.position = Vector3(-5.4, 5.0, 0.8)
	glow.light_color = Color(0.4, 1.0, 0.55)
	glow.light_energy = 1.6
	glow.omni_range = 9.0
	glow.shadow_enabled = false
	light.add_child(glow)


## Torre minera marrón (castillete): cuerpo de reticulado, plataforma con barandas arriba, polea y focos que la alumbran.
func _build_mining_tower() -> void:
	var s := 276.0
	var base := _at(s, -30.0)
	var tower := Node3D.new()
	tower.name = "MiningTower"
	tower.position = base
	add_child(tower)
	mining_tower = tower
	var brown := Color(0.34, 0.2, 0.11)
	var dark := Color(0.2, 0.12, 0.08)
	var h := 26.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(tower, "Leg", Vector3(0.6, h, 0.6), Vector3(sx * 3.4, h * 0.5, sz * 3.4), brown)
	for level in [0.2, 0.42, 0.64, 0.84]:
		for sz in [-1.0, 1.0]:
			_box(tower, "BraceX", Vector3(7.2, 0.35, 0.35), Vector3(0, h * level, sz * 3.4), dark)
		for sx in [-1.0, 1.0]:
			_box(tower, "BraceZ", Vector3(0.35, 0.35, 7.2), Vector3(sx * 3.4, h * level, 0), dark)
	_box(tower, "Cage", Vector3(6.6, 6.0, 6.6), Vector3(0, h * 0.3, 0), Color(0.24, 0.14, 0.09))
	_box(tower, "Platform", Vector3(9.0, 0.5, 9.0), Vector3(0, h, 0), brown)
	_box(tower, "Cabin", Vector3(5.0, 3.0, 5.0), Vector3(0, h + 1.75, 0), Color(0.3, 0.18, 0.1))
	for sx in [-1.0, 1.0]:  # barandas
		_box(tower, "Rail", Vector3(0.12, 1.0, 9.0), Vector3(sx * 4.4, h + 0.75, 0), dark)
	for sz in [-1.0, 1.0]:
		_box(tower, "RailFront", Vector3(9.0, 1.0, 0.12), Vector3(0, h + 0.75, sz * 4.4), dark)
	_box(tower, "Sheave", Vector3(1.0, 4.0, 4.0), Vector3(0, h + 5.0, 0), dark)
	_box(tower, "Mast", Vector3(0.5, 5.0, 0.5), Vector3(0, h + 3.5, 0), dark)
	_box(tower, "Beacon", Vector3(0.5, 0.5, 0.5), Vector3(0, h + 7.6, 0), Color(1.0, 0.1, 0.08), 5.0)
	for k in 3:  # focos que la alumbran desde arriba
		_box(tower, "Flood%d" % k, Vector3(0.9, 0.5, 0.2), Vector3(-3.0 + k * 3.0, h + 0.9, 4.6), Color(1.0, 0.95, 0.8), 5.0)
	var lamp := OmniLight3D.new()
	lamp.name = "TowerGlow"
	lamp.position = Vector3(0, h * 0.6, 7.0)
	lamp.light_color = Color(1.0, 0.9, 0.7)
	lamp.light_energy = 6.0
	lamp.omni_range = 46.0
	lamp.shadow_enabled = false
	tower.add_child(lamp)


## Rótulo "Av. EL MINERO" pintado en la calzada, legible para quien viene manejando.
func _build_road_text() -> void:
	var s := 250.0
	var pos: Vector3 = road.position_at(s) + Vector3(0, 0.07, 0)
	var label := Label3D.new()
	label.name = "RoadText"
	label.text = "Av. EL MINERO"
	label.font_size = 96
	label.pixel_size = 0.01
	label.modulate = Color(0.86, 0.86, 0.82, 0.85)
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.no_depth_test = false
	var yaw: float = road.yaw_at(s)
	# tumbado sobre la calzada: la parte de arriba del texto apunta hacia donde va el auto
	label.transform = Transform3D(Basis.from_euler(Vector3(0, yaw, 0)) * Basis(Vector3.RIGHT, -PI * 0.5), pos)
	add_child(label)
