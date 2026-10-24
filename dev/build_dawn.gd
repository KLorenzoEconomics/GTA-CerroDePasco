extends RefCounted
## Constructor de la escena Dawn, el epílogo "PASCO, 6:00 A.M." (lo llama dev/build_scenes.gd; `b` es ese constructor con los helpers).
## Usa los mismos recursos que el resto del juego: concreto agrietado y fachadas del terminal (assets/terminal/), tierra y cerros de
## Paragsha (assets/paragsha/), estuco y cerco de malla de la ruta (assets/route/), los mineros de Meshy (assets/characters/npc/mineros/),
## los carteles hechos a mano (assets/signs/), la roca del tajo del taxi (PitSite.ROCK_SHADER) y el Castillo de Lourdes.
## dawn.gd anima cielo, luces del tajo (grupo "dawn_lamps"), camiones, multitud y cámara según el final.
##
## Orientación: norte = -Z. El tajo está al norte de la plaza; la cámara mira hacia él.

const SCRIPT_DIR := "res://scripts/"
const PitSite := preload("res://scripts/pit_site.gd")
const TerminalTown := preload("res://dev/build_terminal_town.gd")
const BuildTaxi := preload("res://dev/build_taxi.gd")
const HILL_TEX := "res://assets/paragsha/hill.png"
const MUD_TEX := "res://assets/paragsha/mud.png"
const STUCCO := ["res://assets/route/wall_stucco_0.png", "res://assets/route/wall_stucco_1.png"]
const CHAINLINK := "res://assets/route/chainlink.png"
const CROWD_COUNT := 140
const PLAZA_Z := Vector2(-6.0, 34.0)  # extremo norte y sur de la plaza
const TAJO_EDGE_Z := -45.0


static func build(b: Node) -> void:
	var root := Node3D.new()
	root.name = "Dawn"
	root.set_script(load(SCRIPT_DIR + "dawn.gd"))
	root.set("default_state", 6)  # EPILOGUE
	root.set("show_hud", false)

	_world(root)
	_ground(b, root)
	_tajo(b, root)
	_town(b, root)
	_hills(b, root)
	_crowd(b, root)
	BuildTaxi._build_castle(b, root, Vector3(78.0, 0.0, -78.0), 0.0, 0.0, Vector3.ZERO, false, Vector2(0.0, 60.0))
	_banner(b, root)

	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.position = Vector3(0, 3, 42)
	cam.fov = 62.0
	cam.current = true
	root.add_child(cam)

	# Cartela superior "PASCO, 6:00 A.M."
	var tag_layer := CanvasLayer.new()
	tag_layer.name = "Tag"
	tag_layer.layer = 8
	var tag := Label.new()
	tag.name = "DawnTag"
	b._unique(tag)
	tag.text = "PASCO, 6:00 A.M."
	tag.offset_left = 36.0
	tag.offset_right = 600.0
	tag.offset_top = 28.0
	tag.offset_bottom = 84.0
	b._style_label(tag, 38, Color.WHITE, 8)
	tag_layer.add_child(tag)
	root.add_child(tag_layer)
	b._save(root, "res://scenes/Dawn.tscn")


# ----------------------------------------------------------------------
# Cielo, sol y materiales
# ----------------------------------------------------------------------

static func _world(root: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()  # dawn.gd anima los colores según el final
	sky_mat.sky_curve = 0.18
	sky_mat.ground_curve = 0.05
	sky_mat.sun_angle_max = 25.0
	sky_mat.sun_curve = 0.12
	sky_mat.use_debanding = true
	var clouds := NoiseTexture2D.new()  # capa de nubes (la hace visible `cover_modulate` del final)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.55
	clouds.noise = noise
	clouds.width = 512
	clouds.height = 512
	clouds.seamless = true
	clouds.as_normal_map = false
	sky_mat.sky_cover = clouds
	sky_mat.sky_cover_modulate = Color(1, 1, 1, 0)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.0065
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()  # sol bajo, desde detrás del tajo hacia la cámara
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-9, 180, 0)
	sun.shadow_enabled = false
	root.add_child(sun)
	var fill := DirectionalLight3D.new()  # luz de relleno desde la cámara: que los mineros a contraluz no sean siluetas negras
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-25, 0, 0)
	fill.light_energy = 0.0
	fill.light_color = Color(0.75, 0.82, 1.0)
	fill.shadow_enabled = false
	root.add_child(fill)


static func _tex(path: String, repeat: Vector3, glow := 0.1, rough := 0.9, triplanar := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path) as Texture2D
	m.roughness = rough
	m.uv1_scale = repeat
	m.uv1_triplanar = triplanar
	m.texture_repeat = true
	if glow > 0.0:
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = glow
	return m


static func _plain(parent: Node, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_y := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ----------------------------------------------------------------------
# Suelo: tierra, plaza de concreto, charcos, cerco y barreras del borde del tajo
# ----------------------------------------------------------------------

static func _ground(b: Node, root: Node3D) -> void:
	var ground := Node3D.new()
	ground.name = "GroundSet"
	root.add_child(ground)
	var mud := _tex(MUD_TEX, Vector3(1.0 / 7.0, 1.0 / 7.0, 1.0 / 7.0), 0.0, 0.95)
	mud.albedo_color = Color(0.8, 0.8, 0.82)
	_plain(ground, "Ground", Vector3(300, 0.4, 150), Vector3(0, -0.2, 30), mud)
	for sx in [-1.0, 1.0]:  # tierra a los lados del pozo, hasta los cerros del fondo
		_plain(ground, "SideGround%d" % int(sx), Vector3(230, 0.4, 360), Vector3(sx * 190.0, -0.2, -225), mud)
	var slab := TerminalTown.tex_mat(b, "concrete_slab", Vector3(1.0 / 8.0, 1.0 / 8.0, 1.0 / 8.0), Vector3.ZERO, 0.0, 0.8, true)
	_plain(ground, "Plaza", Vector3(70, 0.12, 40), Vector3(0, 0.06, 14), slab)
	# acera con borde alrededor de la plaza
	var kerb := TerminalTown.tex_mat(b, "sidewalk", Vector3(1.0 / 6.0, 1.0 / 6.0, 1.0 / 6.0), Vector3.ZERO, 0.0, 0.85, true)
	_plain(ground, "KerbN", Vector3(72, 0.2, 0.8), Vector3(0, 0.1, PLAZA_Z.x - 0.4), kerb)
	_plain(ground, "KerbS", Vector3(72, 0.2, 0.8), Vector3(0, 0.1, PLAZA_Z.y + 0.4), kerb)
	_plain(ground, "KerbW", Vector3(0.8, 0.2, 41.6), Vector3(-35.4, 0.1, 14), kerb)
	_plain(ground, "KerbE", Vector3(0.8, 0.2, 41.6), Vector3(35.4, 0.1, 14), kerb)
	# camino de tierra con huellas hacia el tajo (la misma textura de huellas de la garita)
	var tracks := _tex("res://assets/paragsha/mud_tracks.png", Vector3(1.0 / 6.0, 1.0 / 6.0, 1.0 / 6.0), 0.0, 0.95)
	_plain(ground, "HaulRoad", Vector3(11, 0.04, 40), Vector3(0, 0.02, -26), tracks)
	# charcos (los del terminal)
	for i in 9:
		var p := Vector3(-28.0 + i * 7.1 + (i % 3) * 1.3, 0.14, 2.0 + float((i * 7) % 28))
		var pud := TerminalTown.puddle(b, ground, "Puddle%d" % i, p, 1.4 + (i % 3) * 0.7, 1.0 + (i % 2) * 0.8, i * 0.9, i)
		var pmat := pud.material_override.duplicate() as StandardMaterial3D  # menos brillo: con el sol de frente no sale una raya blanca
		pmat.roughness = 0.6
		pmat.metallic_specular = 0.05
		pud.material_override = pmat
	# borde del tajo: cerco de malla con postes y bloques de concreto con balizas rojas
	var fence := Node3D.new()
	fence.name = "RimFence"
	root.add_child(fence)
	var chain := StandardMaterial3D.new()
	chain.albedo_texture = load(CHAINLINK) as Texture2D
	chain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	chain.alpha_scissor_threshold = 0.4
	chain.cull_mode = BaseMaterial3D.CULL_DISABLED
	chain.roughness = 0.6
	chain.uv1_scale = Vector3(1.0, 1.0, 1.0)
	var post_mat = b._mat(Color(0.28, 0.29, 0.3), 0.0, 0.5)
	var seg := 8.0
	var x := -60.0
	while x < 60.0:
		var quad := QuadMesh.new()
		quad.size = Vector2(seg, 2.2)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh_%d" % int(x)
		mi.mesh = quad
		mi.material_override = chain
		mi.position = Vector3(x + seg * 0.5, 1.2, TAJO_EDGE_Z + 4.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fence.add_child(mi)
		_plain(fence, "Post_%d" % int(x), Vector3(0.12, 2.4, 0.12), Vector3(x, 1.2, TAJO_EDGE_Z + 4.5), post_mat)
		x += seg
	var concrete := TerminalTown.tex_mat(b, "concrete_slab", Vector3(1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0), Vector3.ZERO, 0.0, 0.8, true)
	var beacon = b._mat(Color(1.0, 0.12, 0.08), 2.5, 0.4)
	x = -57.0
	while x < 60.0:
		_plain(fence, "Block_%d" % int(x), Vector3(2.4, 0.9, 0.7), Vector3(x, 0.45, TAJO_EDGE_Z + 2.2), concrete)
		_plain(fence, "Beacon_%d" % int(x), Vector3(0.18, 0.18, 0.18), Vector3(x, 1.0, TAJO_EDGE_Z + 2.2), beacon)
		x += 9.0


# ----------------------------------------------------------------------
# Tajo: pozo en terrazas de roca (el shader del taxi), focos, camiones y rocas sueltas
# ----------------------------------------------------------------------

static func _rock(base: Color, glow := 0.1) -> ShaderMaterial:
	var code: String = PitSite.ROCK_SHADER
	code = code.replace("vec3 c = COLOR.rgb;", "vec3 c = base;")
	code = code.replace("uniform float glow", "uniform vec3 base = vec3(0.3);\nuniform float glow")
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("base", Vector3(base.r, base.g, base.b))
	m.set_shader_parameter("glow", glow)
	return m


static func _tajo(b: Node, root: Node3D) -> void:
	var tajo := Node3D.new()
	tajo.name = "Tajo"
	root.add_child(tajo)
	_plain(tajo, "Floor", Vector3(150, 1, 90), Vector3(0, -18.5, -90), _rock(Color(0.2, 0.17, 0.15)))
	_plain(tajo, "NearWall", Vector3(260, 18, 1), Vector3(0, -9, -45.5), _rock(Color(0.17, 0.14, 0.12)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 6001
	for k in 7:
		var top := -14.0 + 3.6 * k
		var front_z := -135.0 - 12.0 * k
		var height := top + 18.0
		var tint := 0.2 + 0.018 * (6 - k)
		for seg in 6:  # cada terraza en tramos desiguales: el borde del banco no es una regla
			var extra := rng.randf_range(0.0, 2.6)
			var jitter := rng.randf_range(-2.5, 2.5)
			_plain(tajo, "Step%d_%d" % [k, seg], Vector3(25.5, height + extra, 12), Vector3(-62.5 + seg * 25.0, top + extra - (height + extra) / 2.0, front_z - 6.0 + jitter),
				_rock(Color(tint + 0.04 + rng.randf_range(-0.02, 0.03), tint, tint - 0.03)))
		for j in 9:
			b._dawn_lamp(tajo, "Lamp%d_%d" % [k, j], Vector3(-60.0 + j * 15.0, top + 0.4, front_z - 1.0), 6 - k)
		# rocas sueltas en cada banco
		for r in 7:
			var s := Vector3(rng.randf_range(0.8, 2.6), rng.randf_range(0.5, 1.6), rng.randf_range(0.8, 2.4))
			var rp := Vector3(rng.randf_range(-70.0, 70.0), top + s.y * 0.4, front_z + rng.randf_range(-1.0, 4.0))
			_plain(tajo, "Rock%d_%d" % [k, r], s, rp, _rock(Color(tint + 0.08, tint + 0.03, tint)), rng.randf() * TAU)
	# rocas grandes del frente del pozo (de la plaza se ve el borde y la caída)
	for r in 18:
		var s := Vector3(rng.randf_range(2.0, 6.0), rng.randf_range(1.0, 3.0), rng.randf_range(2.0, 5.0))
		_plain(tajo, "RimRock%d" % r, s, Vector3(rng.randf_range(-85.0, 85.0), -s.y * 0.25 - rng.randf_range(0, 6.0), TAJO_EDGE_Z - rng.randf_range(0.0, 4.0)),
			_rock(Color(0.26, 0.2, 0.16)), rng.randf() * TAU)
	var trucks := Node3D.new()  # dawn.gd los mueve en x, o los deja parados
	trucks.name = "Trucks"
	tajo.add_child(trucks)
	_truck(b, trucks, "TruckA", Vector3(-30, -6.8, -163), 0.0)
	_truck(b, trucks, "TruckB", Vector3(20, -3.2, -175), PI)
	_truck(b, trucks, "TruckC", Vector3(-10, 0.4, -187), 0.0)


## Camión minero amarillo: tolva inclinada, cabina con vidrio, ruedas de cilindro y faros.
static func _truck(b: Node, parent: Node3D, node_name: String, pos: Vector3, yaw: float) -> void:
	var truck := Node3D.new()
	truck.name = node_name
	truck.position = pos
	truck.rotation.y = yaw
	truck.scale = Vector3.ONE * 1.6
	parent.add_child(truck)
	var yellow = b._mat(Color(0.92, 0.7, 0.08), 0.0, 0.55)
	var dark = b._mat(Color(0.07, 0.07, 0.08), 0.0, 0.9)
	var glass = b._mat(Color(0.18, 0.26, 0.3), 0.0, 0.15)
	var glow = b._mat(Color(1.0, 0.95, 0.75), 3.0, 0.4)
	var bed := _plain(truck, "Bed", Vector3(3.6, 1.5, 5.6), Vector3(0, 2.4, 0.9), yellow)
	bed.rotation_degrees.x = -7.0
	_plain(truck, "BedFloor", Vector3(3.2, 0.2, 5.0), Vector3(0, 1.6, 0.9), dark)
	_plain(truck, "Cab", Vector3(2.8, 1.6, 2.0), Vector3(0, 2.3, -3.1), yellow)
	_plain(truck, "Windshield", Vector3(2.5, 0.8, 0.08), Vector3(0, 2.6, -4.12), glass)
	_plain(truck, "Roof", Vector3(3.2, 0.12, 2.6), Vector3(0, 3.2, -3.0), yellow)
	_plain(truck, "Chassis", Vector3(2.6, 0.7, 7.0), Vector3(0, 1.0, 0.0), dark)
	for z in [-2.8, 2.6]:
		for x in [-1.7, 1.7]:
			var wheel := MeshInstance3D.new()
			wheel.name = "Wheel_%d_%d" % [int(x * 10), int(z * 10)]
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.95
			cyl.bottom_radius = 0.95
			cyl.height = 0.9
			wheel.mesh = cyl
			wheel.material_override = dark
			wheel.rotation_degrees.z = 90.0
			wheel.position = Vector3(x, 0.95, z)
			wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			truck.add_child(wheel)
	for x in [-1.0, 1.0]:
		_plain(truck, "Head_%d" % int(x), Vector3(0.5, 0.25, 0.1), Vector3(x, 1.5, -4.15), glow)


# ----------------------------------------------------------------------
# Ciudad: edificios con las fachadas del terminal a los lados de la plaza
# ----------------------------------------------------------------------

static func _town(b: Node, root: Node3D) -> void:
	var town := Node3D.new()
	town.name = "Town"
	root.add_child(town)
	var faces := [
		["street_shops_1", Vector3(1.0 / 12.0, 1.0 / 9.0, 1.0 / 12.0)],
		["street_shops_2", Vector3(1.0 / 12.0, 1.0 / 9.0, 1.0 / 12.0)],
		["street_shops_3", Vector3(1.0 / 12.0, 1.0 / 9.0, 1.0 / 12.0)],
		["block_brick", Vector3(1.0 / 14.0, 1.0 / 20.0, 1.0 / 14.0)],
		["block_gray", Vector3(1.0 / 14.0, 1.0 / 20.0, 1.0 / 14.0)],
	]
	var roof := TerminalTown.tex_mat(b, "roof_rust", Vector3(1.0 / 4.0, 1.0 / 4.0, 1.0 / 4.0), Vector3.ZERO, 0.0, 0.8, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4338
	for i in 16:
		var h := rng.randf_range(9.0, 24.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var f: Array = faces[i % faces.size()]
		var mat := TerminalTown.tex_mat(b, f[0], f[1], Vector3.ZERO, 0.12, 0.88, true)
		var w := rng.randf_range(8.0, 12.0)
		var d := rng.randf_range(9.0, 13.0)
		var pos := Vector3(side * (48.0 + (i / 2) * 3.4 + rng.randf_range(0.0, 3.0)), h * 0.5, -30.0 + (i / 2) * 9.0 + rng.randf_range(-2.0, 2.0))
		_plain(town, "Building%02d" % i, Vector3(w, h, d), pos, mat)
		_plain(town, "Roof%02d" % i, Vector3(w + 0.4, 0.4, d + 0.4), Vector3(pos.x, h + 0.2, pos.z), roof)
		if i % 3 == 0:  # tanque de agua en la azotea
			var tank := MeshInstance3D.new()
			tank.name = "Tank%02d" % i
			var cyl := CylinderMesh.new()
			cyl.top_radius = 1.0
			cyl.bottom_radius = 1.0
			cyl.height = 1.8
			tank.mesh = cyl
			tank.material_override = b._mat(Color(0.16, 0.2, 0.3), 0.0, 0.6)
			tank.position = Vector3(pos.x + 1.5, h + 1.3, pos.z - 1.0)
			town.add_child(tank)
	# quioscos bajos amarillos al fondo de la plaza (la misma hilera del terminal)
	var kiosk := TerminalTown.tex_mat(b, "kiosk_row", Vector3(1.0 / 16.0, 1.0 / 3.6, 1.0 / 16.0), Vector3.ZERO, 0.14, 0.85, true)
	for sx in [-1.0, 1.0]:
		_plain(town, "KioskRow%d" % int(sx), Vector3(2.4, 3.6, 40.0), Vector3(sx * 38.5, 1.8, 14.0), kiosk)
		_plain(town, "KioskRoof%d" % int(sx), Vector3(3.2, 0.25, 41.0), Vector3(sx * 38.5, 3.7, 14.0), roof)


# ----------------------------------------------------------------------
# Cerros con casas y el Castillo de Lourdes
# ----------------------------------------------------------------------

static func _hills(b: Node, root: Node3D) -> void:
	var hills := Node3D.new()
	hills.name = "Hills"
	root.add_child(hills)
	var hill_mat := _tex(HILL_TEX, Vector3(1.0 / 30.0, 1.0 / 30.0, 1.0 / 30.0), 0.05, 0.95)
	hill_mat.albedo_color = Color(0.7, 0.68, 0.66)
	var stucco: Array[StandardMaterial3D] = []
	for p: String in STUCCO:
		stucco.append(_tex(p, Vector3(1.0 / 5.0, 1.0 / 3.5, 1.0 / 5.0), 0.08, 0.9))
	var roof = b._mat(Color(0.3, 0.2, 0.15), 0.0, 0.85)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2210
	# [x, z, radio, alto]
	# [x, z, radio, alto, estiramiento en x, con casas]
	for spec: Array in [[-165.0, -40.0, 95.0, 42.0, 1.0, true], [175.0, -55.0, 100.0, 48.0, 1.0, true], [-60.0, 130.0, 80.0, 24.0, 1.0, true],
			[80.0, 140.0, 80.0, 28.0, 1.0, true], [-20.0, -420.0, 150.0, 34.0, 2.6, false], [-210.0, -330.0, 110.0, 52.0, 1.4, false],
			[200.0, -350.0, 110.0, 46.0, 1.5, false], [120.0, -430.0, 120.0, 62.0, 1.6, false]]:
		var cx: float = spec[0]
		var cz: float = spec[1]
		var r: float = spec[2]
		var h: float = spec[3]
		var hill := MeshInstance3D.new()
		hill.name = "Hill_%d" % int(cx)
		var sphere := SphereMesh.new()
		sphere.radius = r
		sphere.height = r * 2.0
		sphere.radial_segments = 40
		sphere.rings = 20
		hill.mesh = sphere
		hill.scale = Vector3(float(spec[4]), h / r, 1.0)
		hill.position = Vector3(cx, -h * 0.0, cz)
		hill.material_override = hill_mat
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hills.add_child(hill)
		if spec[5]:
			var houses := Node3D.new()
			houses.name = "Houses_%d" % int(cx)
			hills.add_child(houses)
			for n in 70:
				var ang := rng.randf() * TAU
				var dist := r * sqrt(rng.randf()) * 0.88
				var hx := cx + cos(ang) * dist
				var hz := cz + sin(ang) * dist
				if absf(hx) < 80.0 and hz < 60.0:  # no sobre la plaza ni el camino
					continue
				var gy := h * sqrt(maxf(1.0 - (dist / r) * (dist / r), 0.0))
				var s := Vector3(rng.randf_range(4.0, 7.0), rng.randf_range(3.0, 5.0), rng.randf_range(4.0, 7.0))
				var yaw := rng.randf() * 0.6
				_plain(houses, "H%d" % n, s, Vector3(hx, gy + s.y * 0.35, hz), stucco[n % stucco.size()], yaw)
				_plain(houses, "R%d" % n, Vector3(s.x + 0.3, 0.25, s.z + 0.3), Vector3(hx, gy + s.y * 0.35 + s.y * 0.5 + 0.1, hz), roof, yaw)


# ----------------------------------------------------------------------
# Multitud (mineros de Meshy) y banderola
# ----------------------------------------------------------------------

static func _crowd(b: Node, root: Node3D) -> void:
	var dir := "res://assets/characters/npc/mineros/"
	for n in 2:  # dawn.gd elige la pose de cada mitad según el final y anima cada instancia
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = load(dir + ("minero_relaxed_mesh.res" if n == 0 else "minero_fist_mesh.res")) as Mesh
		multi.instance_count = CROWD_COUNT / 2
		multi.custom_aabb = AABB(Vector3(-120, -1, -40), Vector3(240, 6, 160))
		var node := MultiMeshInstance3D.new()
		node.name = "Crowd" if n == 0 else "Crowd2"
		node.multimesh = multi
		root.add_child(node)


static func _banner(b: Node, root: Node3D) -> void:
	var banner := Node3D.new()
	banner.name = "Banner"
	root.add_child(banner)
	var cloth: Node3D = b._box(banner, "Cloth", Vector3(12, 2.2, 0.12), Vector3(0, 5.2, -4), Color(0.72, 0.1, 0.09), false, 0.12, 0.85)
	b._box(banner, "HemTop", Vector3(12.1, 0.12, 0.16), Vector3(0, 6.35, -4), Color(0.95, 0.93, 0.88), false, 0.0, 0.8)
	b._box(banner, "HemBottom", Vector3(12.1, 0.12, 0.16), Vector3(0, 4.05, -4), Color(0.95, 0.93, 0.88), false, 0.0, 0.8)
	for sx in [-1.0, 1.0]:
		b._box(banner, "Pole%d" % int(sx), Vector3(0.16, 6.6, 0.16), Vector3(sx * 6.2, 3.3, -4), Color(0.2, 0.2, 0.22), false, 0.0, 0.5)
		for k in 2:  # tirantes de soga a la tierra
			var rope: Node3D = b._box(banner, "Rope%d_%d" % [int(sx), k], Vector3(0.04, 6.2, 0.04), Vector3(sx * (6.2 + 1.6), 3.0, -4 - 2.6 - k * 0.1), Color(0.55, 0.45, 0.3), false, 0.0, 0.9)
			rope.rotation_degrees = Vector3(-24.0, 0.0, sx * 15.0)
	b._label3d(banner, "Text", "8 % O PARAMOS", Vector3(0, 5.2, -3.92), 110, Color(1, 1, 1))
	cloth.name = "Cloth"
