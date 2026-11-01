extends Node3D
## Lo que rodea la calle de "VUELTA AL TAJO", copiado del viaje en taxi (route_dressing.gd, route_landmarks.gd y route_scenery.gd): veredas de concreto agrietado a los dos
## lados, cerco de malla ciclónica con postes de madera del lado del tajo (a la derecha), muros de revoque gris del lado del cerro (a la izquierda) con sus postes,
## postes de madera con cables, árboles secos de la puna y casas encendidas sobre la ladera, y torres de alta tensión al fondo. Mismas texturas, medidas y colores.
## Todo son MultiMesh (y un solo mesh de cables) que se llenan en `_ready`: un MultiMesh guardado desde Godot en modo headless pierde sus instancias.

const RaceTrack := preload("res://scripts/race/race_track.gd")

## Medidas del viaje en taxi: la vereda va de 4.2 a 5.9 m del eje, el cerco a 4.7 m, el muro del cerro a 6.5 m y sus postes a 6.4 m.
const RAIL_OFFSET := 4.2
const FENCE_STEP := 4.0
const SIDEWALK_STEP := 3.0
## Afiches chicha del muro: cuántos diseños hay (assets/race/chicha_N.png), tamaño (m), dónde empiezan y cada cuántos metros aparece uno.
const POSTER_DESIGNS := 5
const POSTER_SIZE := Vector2(1.1, 0.825)
const POSTER_FIRST := 40.0
const POSTER_GAP := Vector2(34.0, 70.0)
const BOX_AABB := AABB(Vector3(-300, -60, -300), Vector3(600, 160, 600))

## Cuántas cosas se armaron (las pruebas lo piden: un MultiMesh no se puede leer en headless).
var counts := {}

var _track: RefCounted
var _loop := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_track = RaceTrack.new()
	_loop = _track.loop_length
	_rng.seed = 4338
	_sidewalks()
	_fence()
	_hill_walls()
	_poles()
	_trees()
	_houses()
	_pylons()


# ---------------------------------------------------------------- el borde de la calle

## Pose (a `dist` m de la vuelta): origen en el eje de la calle y base con -Z hacia donde se avanza (con la pendiente).
func _pose(dist: float) -> Transform3D:
	var p: Vector3 = _track.position_at_loop(dist)
	var q: Vector3 = _track.position_at_loop(dist + 1.5)
	return Transform3D(Basis.looking_at((q - p).normalized(), Vector3.UP), p)


func _multimesh(node_name: String, mesh: Mesh, material: Material, transforms: Array[Transform3D], colors: Array[Color] = [], shadow := false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i])
	mm.custom_aabb = BOX_AABB
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = material
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	counts[node_name] = transforms.size()


func _flat(color: Color, roughness := 0.9) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


## Veredas de concreto a los dos lados, pegadas a la calzada: losas de 1.7 × 0.2 × 3.25 m, cada una de un tono (como route_dressing.gd).
func _sidewalks() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/terminal/concrete_wet.png") as Texture2D
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(1.0 / 6.0, 1.0 / 6.0, 1.0 / 6.0)
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.6
	var box := BoxMesh.new()
	box.size = Vector3(1.7, 0.2, 3.25)
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var d := 0.0
	var i := 0
	while d < _loop:
		var pose := _pose(d + SIDEWALK_STEP * 0.5)
		for side: float in [-1.0, 1.0]:
			transforms.append(Transform3D(pose.basis, pose.origin + pose.basis.x * side * (RAIL_OFFSET + 0.85) + Vector3(0, 0.1, 0)))
			var tone := 0.62 + 0.1 * float((i / 2) % 3)
			colors.append(Color(tone, tone, tone * 0.97))
		d += SIDEWALK_STEP
		i += 1
	_multimesh("Sidewalks", box, mat, transforms, colors, true)


## Del lado del tajo (derecha): postes de madera y paños de malla ciclónica con transparencia (assets/route/chainlink.png).
func _fence() -> void:
	var post := BoxMesh.new()
	post.size = Vector3(0.1, 1.7, 0.1)
	var posts: Array[Transform3D] = []
	var panels: Array[Transform3D] = []
	var offset := RAIL_OFFSET + 0.5
	var d := 0.0
	while d < _loop:
		var pose := _pose(d)
		posts.append(Transform3D(pose.basis, pose.origin + pose.basis.x * offset + Vector3(0, 1.7 * 0.5 - 0.1, 0)))
		var mid := _pose(d + FENCE_STEP * 0.5)
		panels.append(Transform3D(mid.basis * Basis(Vector3.UP, PI / 2.0), mid.origin + mid.basis.x * offset + Vector3(0, 1.7 * 0.5 - 0.1, 0)))
		d += FENCE_STEP
	_multimesh("FencePosts", post, _flat(Color(0.2, 0.15, 0.1), 0.05), posts)
	var quad := QuadMesh.new()
	quad.size = Vector2(FENCE_STEP, 1.7)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/route/chainlink.png") as Texture2D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.5
	mat.metallic = 0.3
	_multimesh("FenceMesh", quad, mat, panels)


## Del lado del cerro (izquierda): muros de cerco de revoque gris desgastado (dos texturas que se alternan) y sus postes.
func _hill_walls() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(4.0, 1.6)
	var sets: Array = [[], []]
	var d := 0.0
	var i := 0
	while d < _loop:
		var mid := _pose(d + 2.0)
		var t := Transform3D(mid.basis * Basis(Vector3.UP, PI / 2.0), mid.origin - mid.basis.x * (RAIL_OFFSET + 2.3) + Vector3(0, 1.6 * 0.5 - 0.1, 0))
		(sets[0] if i % 3 != 1 else sets[1]).append(t)
		d += 4.0
		i += 1
	for variant in 2:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/route/wall_stucco_%d.png" % variant) as Texture2D
		mat.roughness = 0.9
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var transforms: Array[Transform3D] = []
		transforms.assign(sets[variant])
		_multimesh("HillWall%s" % ("A" if variant == 0 else "B"), quad, mat, transforms)
	var post := BoxMesh.new()
	post.size = Vector3(0.12, 1.2, 0.12)
	var posts: Array[Transform3D] = []
	d = 0.0
	while d < _loop:
		var pose := _pose(d)
		posts.append(Transform3D(pose.basis, pose.origin - pose.basis.x * (RAIL_OFFSET + 2.2) + Vector3(0, 1.2 * 0.5 - 0.1, 0)))
		d += 6.0
	_multimesh("HillPosts", post, _flat(Color(0.22, 0.16, 0.1), 0.05), posts)
	_chicha_posters()


## Uno que otro afiche chicha pegado en el muro del cerro (mira a la calle): cartulas fosforescentes de conciertos, pollos a la brasa y saludos, a veces dos juntos
## y algo torcidos, desteñidos, sucios y con esquinas rotas, sin brillo propio (los alumbra la calle como al muro). Usa su propio generador de azar: el del entorno no se toca (los árboles y las
## casas siguen donde estaban).
func _chicha_posters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var sets: Array = []
	for design in POSTER_DESIGNS:
		sets.append([])
	var d := POSTER_FIRST
	while d < _loop:
		var mid := _pose(floorf(d / 6.0) * 6.0 + 3.0)  # a mitad de camino entre dos postes del muro (cada 6 m): ninguno tapa el afiche
		var design := rng.randi() % POSTER_DESIGNS
		_add_poster(sets, mid, design, 0.0, rng)
		if rng.randf() < 0.4:  # un segundo pegado al lado, de otro diseño, algo más alto o más bajo
			_add_poster(sets, mid, (design + 1 + rng.randi() % (POSTER_DESIGNS - 1)) % POSTER_DESIGNS, rng.randf_range(0.8, 1.05), rng)
		d += rng.randf_range(POSTER_GAP.x, POSTER_GAP.y)
	var quad := QuadMesh.new()
	quad.size = POSTER_SIZE
	var total := 0
	for design in POSTER_DESIGNS:
		var texture := load("res://assets/race/chicha_%d.png" % (design + 1)) as Texture2D
		if texture == null:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = texture
		mat.albedo_color = Color(0.88, 0.86, 0.84)  # sin brillo propio: se alumbra como el muro, desteñido y apagado
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR  # las esquinas rotas
		mat.alpha_scissor_threshold = 0.5
		mat.roughness = 0.95
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var transforms: Array[Transform3D] = []
		transforms.assign(sets[design])
		if transforms.is_empty():
			continue
		_multimesh("Poster%d" % (design + 1), quad, mat, transforms)
		total += transforms.size()
	counts["Posters"] = total


func _add_poster(sets: Array, mid: Transform3D, design: int, along: float, rng: RandomNumberGenerator) -> void:
	var face := mid.basis * Basis(Vector3.UP, PI / 2.0)  # mira a la calle (el muro está a la izquierda)
	face = face * Basis(Vector3.BACK, rng.randf_range(-0.07, 0.07))
	face = face.scaled_local(Vector3.ONE * rng.randf_range(0.85, 1.15))
	var origin := mid.origin - mid.basis.x * (RAIL_OFFSET + 2.3 - 0.04) + mid.basis.z * (along + rng.randf_range(-0.5, 0.5)) + Vector3(0.0, rng.randf_range(0.5, 0.72), 0.0)
	(sets[design] as Array).append(Transform3D(face, origin))


# ---------------------------------------------------------------- tendido eléctrico, árboles y casas

## Postes de madera con travesaños y cables que cuelgan entre ellos (como route_landmarks.gd), tras el muro del cerro.
func _poles() -> void:
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.28, 9.0, 0.28)
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.14, 0.14, 3.2)
	var pole_t: Array[Transform3D] = []
	var arm_t: Array[Transform3D] = []
	var wire := SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_LINES)
	var first_tips: Array = []
	var previous: Array = []
	var d := 6.0
	while d < _loop:
		var pose := _pose(d)
		var base := pose.origin - pose.basis.x * 8.2
		base.y = RaceTrack.terrain_height(base.x, base.z)
		pole_t.append(Transform3D(pose.basis, base + Vector3(0, 4.5, 0)))
		arm_t.append(Transform3D(pose.basis, base + Vector3(0, 8.4, 0)))
		var forward := -pose.basis.z
		var tips: Array = []
		for k in 3:
			tips.append(base + Vector3(0, 8.5, 0) + forward * (-1.4 + k * 1.4))
		if previous.is_empty():
			first_tips = tips
		else:
			for k in 3:
				_wire(wire, previous[k], tips[k], 0.7)
		previous = tips
		d += 26.0
	if not first_tips.is_empty() and pole_t.size() > 1:  # cierra el anillo: del último poste al primero
		for k in 3:
			_wire(wire, previous[k], first_tips[k], 0.7)
	var wood := _flat(Color(0.17, 0.12, 0.09), 0.9)
	_multimesh("Poles", pole_mesh, wood, pole_t)
	_multimesh("PoleArms", arm_mesh, wood, arm_t)
	var wires := MeshInstance3D.new()
	wires.name = "Wires"
	wires.mesh = wire.commit()
	var wire_mat := StandardMaterial3D.new()
	wire_mat.albedo_color = Color(0.03, 0.03, 0.035)
	wire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wires.material_override = wire_mat
	wires.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wires.custom_aabb = BOX_AABB
	add_child(wires)


func _wire(st: SurfaceTool, a: Vector3, b: Vector3, sag: float) -> void:
	var last := a
	for k in range(1, 7):
		var t := float(k) / 6.0
		var p := a.lerp(b, t) - Vector3(0, sag * sin(t * PI), 0)
		st.add_vertex(last)
		st.add_vertex(p)
		last = p


## Árboles secos de la puna sobre la ladera (tronco y copa de varias masas irregulares), como los de la Av. El Minero.
func _trees() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.1
	trunk_mesh.bottom_radius = 0.18
	trunk_mesh.height = 2.0
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.0
	crown_mesh.height = 2.0
	crown_mesh.radial_segments = 8
	crown_mesh.rings = 5
	var trunk_t: Array[Transform3D] = []
	var crown_t: Array[Transform3D] = []
	var crown_c: Array[Color] = []
	var d := _rng.randf_range(0.0, 8.0)
	while d < _loop:
		var pose := _pose(d)
		var base := pose.origin - pose.basis.x * _rng.randf_range(10.4, 15.0)
		base.y = RaceTrack.terrain_height(base.x, base.z)
		var height := _rng.randf_range(3.2, 5.2)
		trunk_t.append(Transform3D(Basis().scaled(Vector3(1, height / 2.0, 1)), base + Vector3(0, height * 0.25, 0)))
		for k in 4:
			var spread := height * 0.28
			var c := base + Vector3(_rng.randf_range(-spread, spread), height * _rng.randf_range(0.55, 0.95), _rng.randf_range(-spread, spread))
			var sc := Vector3(_rng.randf_range(0.8, 1.3), _rng.randf_range(0.9, 1.6), _rng.randf_range(0.8, 1.3)) * height * 0.22
			crown_t.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(sc), c))
			crown_c.append(Color(0.2, 0.19, 0.1).lerp(Color(0.3, 0.25, 0.12), _rng.randf()))
		d += _rng.randf_range(12.0, 22.0)
	_multimesh("TreeTrunks", trunk_mesh, _flat(Color(0.12, 0.09, 0.07)), trunk_t)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.vertex_color_use_as_albedo = true
	crown_mat.roughness = 1.0
	_multimesh("TreeCrowns", crown_mesh, crown_mat, crown_t, crown_c)


## Casas de la ladera, con sus ventanas encendidas hacia la calle (los colores y las ventanas de route_scenery.gd).
func _houses() -> void:
	var palette := [Color(0.34, 0.25, 0.20), Color(0.26, 0.29, 0.31), Color(0.40, 0.33, 0.24), Color(0.30, 0.22, 0.24),
		Color(0.22, 0.27, 0.24), Color(0.36, 0.34, 0.30)]
	var box := BoxMesh.new()
	var house_t: Array[Transform3D] = []
	var house_c: Array[Color] = []
	var window_t: Array[Transform3D] = []
	var window_c: Array[Color] = []
	var d := 3.0
	while d < _loop:
		var width := _rng.randf_range(6.0, 10.0)
		var depth := _rng.randf_range(6.0, 9.0)
		var height := _rng.randf_range(3.8, 8.5)
		if _rng.randf() < 0.85:
			var pose := _pose(d + width * 0.5)
			var offset := RaceTrack.ROAD_HALF_WIDTH + _rng.randf_range(19.0, 34.0) + depth * 0.5  # tras la hilera de árboles, sobre la ladera
			var center := pose.origin - pose.basis.x * offset
			center.y = RaceTrack.terrain_height(center.x, center.z) + height * 0.5 - 0.3
			var forward := -pose.basis.z
			var yaw := atan2(-forward.x, -forward.z)
			var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(depth, height, width))
			house_t.append(Transform3D(basis, center))
			house_c.append(palette[_rng.randi() % palette.size()] * _rng.randf_range(0.8, 1.15))
			var plain := Basis(Vector3.UP, yaw)
			var rows := maxi(int((height - 1.4) / 2.4), 1)
			var cols := maxi(int(width / 3.0), 1)
			for r in rows:
				for c in cols:
					if _rng.randf() > 0.62:
						continue
					var local := Vector3(depth * 0.5 + 0.03, -height * 0.5 + 1.9 + r * 2.4, -width * 0.5 + (c + 0.5) * width / cols)  # la pared que mira a la calle
					window_t.append(Transform3D(plain.scaled_local(Vector3(0.06, 1.0, 1.1)), center + plain * local))
					window_c.append(Color(1.0, 0.78, 0.42) * _rng.randf_range(0.75, 1.15))
		d += width + _rng.randf_range(2.0, 7.0)
	var body := StandardMaterial3D.new()
	body.vertex_color_use_as_albedo = true
	body.roughness = 0.9
	_multimesh("Houses", box, body, house_t, house_c, true)
	var glass := StandardMaterial3D.new()
	glass.vertex_color_use_as_albedo = true
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_multimesh("Windows", box, glass, window_t, window_c)


## Torres de alta tensión de reticulado en las lomas del fondo (las de la avenida El Minero).
func _pylons() -> void:
	var steel := Color(0.2, 0.22, 0.25)
	for spec: Array in [[0.18, 70.0], [0.58, 76.0], [0.86, 72.0]]:
		var pose := _pose(_loop * float(spec[0]))
		var base := pose.origin - pose.basis.x * float(spec[1])
		var tower := Node3D.new()
		tower.name = "Pylon%d" % int(float(spec[0]) * 100.0)
		tower.position = Vector3(base.x, RaceTrack.terrain_height(base.x, base.z) - 0.5, base.z)
		add_child(tower)
		var h := 30.0
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var leg := _box(tower, Vector3(0.3, h, 0.3), Vector3(sx * 2.4, h * 0.5, sz * 2.4), steel)
				leg.rotation = Vector3(-sz * 0.085, 0.0, sx * 0.085)
		for level in [0.22, 0.5, 0.74]:
			var w := lerpf(2.6, 0.9, level)
			for sz in [-1.0, 1.0]:
				_box(tower, Vector3(w * 2.0, 0.18, 0.18), Vector3(0, h * level, sz * w), steel)
			for sx in [-1.0, 1.0]:
				_box(tower, Vector3(0.18, 0.18, w * 2.0), Vector3(sx * w, h * level, 0), steel)
		for arm in [[0.8, 7.5], [0.9, 6.0]]:
			_box(tower, Vector3(float(arm[1]) * 2.0, 0.3, 0.3), Vector3(0, h * float(arm[0]), 0), steel)
		var beacon := _box(tower, Vector3(0.4, 0.4, 0.4), Vector3(0, h + 0.4, 0), Color(1.0, 0.1, 0.08))
		var mat := beacon.material_override as StandardMaterial3D
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.1, 0.08)
		mat.emission_energy_multiplier = 5.0
		counts["Pylons"] = int(counts.get("Pylons", 0)) + 1


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _flat(color, 0.7)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
