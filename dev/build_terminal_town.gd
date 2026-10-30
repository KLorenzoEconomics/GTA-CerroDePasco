extends RefCounted
## El Terminal Terrestre de Cerro de Pasco, armado con blockout y texturas recortadas de las fotos de reference/terminal/
## (Tools/make_terminal_textures.py -> assets/terminal/). Lo llama dev/build_scenes.gd (`b` es ese constructor con sus helpers).
##
## Orientación: norte = -Z, este = +X. El patio mide 75 x 52.5 m (x -30..45, z -17.5..35; antes 90 x 70: se quitaron 15 m del lado oeste y 17.5 del norte) y lo rodean edificios de dos pisos de
## paredes crema, barandas rojas y techo de calamina roja. Al norte, el pasaje (jirón Amazonas) con la línea de carpas amarillas;
## al sur, el arco azul de salida (x = -20) y, afuera, la avenida de doble vía con su baranda al centro, la botica de la
## esquina y el hotel de enfrente. Los rótulos de comercios son ficticios.
##
## La zona de arribo (`_arrival_zone`) es lo primero que ve el jugador al recibir el control (mira al sur, hacia el arco): cinco autos
## (negros y taxis) estacionados de frente contra el muro sur, los tres cobradores delante de ellos, unos pasajeros a los que llaman,
## el quiosco con la portada de Lucía, su afiche en el muro y la boletería con la ventana al patio. Sin postes sueltos en el patio:
## la luz pública del patio son postes de alumbrado en las cuatro esquinas (`street_pole`); las farolas del pasaje cuelgan de cables.

const TEX := "res://assets/terminal/"
const H2 := 7.5  # altura de los edificios de dos pisos
const ARCH_X := -20.0
const AVENUE_Z0 := 43.0  # fachada sur del terminal / vereda
const MEDIAN_Z := 58.5  # baranda central de la avenida
const FAR_Z := 75.0  # fachada de enfrente
const TICKET_X := 32.0  # boletería contra el muro sur (ventana al norte)

## Cuánto se acercó el norte (+Z) y el oeste (+X) del patio al resto del terminal respecto al plano original (el sur, con el arco y la
## avenida, no se movió). Todo lo que está al norte o al oeste se corrió esa distancia, así sus distancias entre sí no cambiaron.
const NORTH_SHIFT := 17.5
const WEST_SHIFT := 15.0

const CREAM := Color(0.62, 0.55, 0.42)
const RED_ROOF := Color(0.36, 0.17, 0.1)  # calamina oxidada
const H_HALL := 8.2  # edificio azul de arcos (dos pisos), lado sur
const H_KIOSK := 3.6  # hileras de quioscos amarillos (norte y este) y muro azul del oeste
const SODIUM := Color(1.0, 0.74, 0.34)  # luz pública amarillenta
const BLUE_METAL := Color(0.08, 0.2, 0.62)


# ----------------------------------------------------------------------
# Materiales y piezas sueltas
# ----------------------------------------------------------------------

## Las fachadas se leían como pantallas encendidas: la emisión de su textura se baja a esta fracción (pueblo andino de noche, apagado).
const FACADE_GLOW_SCALE := 0.3


static func tex_mat(b: Node, tex_name: String, repeat := Vector3.ONE, offset := Vector3.ZERO, glow := 0.3,
		rough := 0.85, triplanar := false) -> StandardMaterial3D:
	var key := "tt|%s|%s|%s|%s|%s|%s" % [tex_name, repeat, offset, glow, rough, triplanar]
	if b._mats.has(key):
		return b._mats[key]
	var tex := load(TEX + tex_name + ".png") as Texture2D
	if tex == null:
		push_error("Falta la textura %s (corre Tools/make_terminal_textures.py y luego --import)" % tex_name)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = rough
	m.uv1_scale = repeat
	m.uv1_offset = offset
	m.uv1_triplanar = triplanar
	if glow > 0.0:
		m.emission_enabled = true  # que las fachadas se lean de noche
		m.emission_texture = tex
		m.emission_energy_multiplier = glow * FACADE_GLOW_SCALE
	b._mats[key] = m
	return m


## Material de un charco (textura `puddle_1..3`, de Tools/make_puddle_textures.py): agua oscura y muy lisa, con el borde que se funde
## con el piso (alfa) y un poco de emisión para que se vean los reflejos cálidos de las farolas de noche (no hay reflejos en tiempo real).
static func puddle_mat(b: Node, variant: int) -> StandardMaterial3D:
	var key := "puddle|%d" % (variant % 3)
	if b._mats.has(key):
		return b._mats[key]
	var tex := load("res://assets/terminal/puddle_%d.png" % (variant % 3 + 1)) as Texture2D
	if tex == null:
		push_error("Falta la textura del charco (corre Tools/make_puddle_textures.py y luego --import)")
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.roughness = 0.3
	m.metallic = 0.0
	m.metallic_specular = 0.25
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission_energy_multiplier = 0.25
	b._mats[key] = m
	return m


## Charco: cuadrado de 2x2 m, plano sobre el suelo, escalado a (sx, sz) m de semieje (igual que el disco que reemplaza).
static func puddle(b: Node, parent: Node, node_name: String, pos: Vector3, sx: float, sz: float, yaw: float, variant: int) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	q.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = q
	mi.material_override = puddle_mat(b, variant)
	mi.position = pos
	mi.scale = Vector3(sx, 1.0, sz)
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func wet_concrete(b: Node) -> StandardMaterial3D:
	# Concreto empistado (losas de 3 m con juntas), agrietado y mojado por la lluvia (Tools/make_concrete_slab.py): brillo medio-alto.
	var m := tex_mat(b, "concrete_slab", Vector3(1.0 / 12.0, 1, 1.0 / 12.0), Vector3.ZERO, 0.0, 0.55, true)
	m.albedo_color = Color(0.95, 0.97, 1.0)
	m.metallic_specular = 0.3  # el reflejo de la farola es un brillo suave y ancho, no una raya quemada
	return m


## Vereda de losetas de concreto (textura `sidewalk`, de Tools/make_sidewalk_texture.py): 3 m por repetición, triplanar para que sirva
## en cualquier caja.
static func sidewalk_mat(b: Node) -> StandardMaterial3D:
	var m := tex_mat(b, "sidewalk", Vector3(1.0 / 3.0, 1, 1.0 / 3.0), Vector3.ZERO, 0.0, 0.6, true)
	m.metallic_specular = 0.3
	return m


static func quad(b: Node, parent: Node, node_name: String, size: Vector2, pos: Vector3, yaw: float,
		mat: Material) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func cyl(b: Node, parent: Node, node_name: String, radius: float, height: float, pos: Vector3, color: Color,
		emission := 0.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 8
	var mi: MeshInstance3D = b._mesh_node(c, color, emission)
	mi.name = node_name
	mi.position = pos
	parent.add_child(mi)
	return mi


## Un edificio de pared lisa con su techo de calamina. `faces`: lados que llevan la fachada texturada ("+x", "-x", "+z", "-z").
static func building(b: Node, parent: Node, node_name: String, size: Vector3, center: Vector2, faces: Array,
		tex_name := "facade_cream", tile_w := 32.0, roof := true, wall := CREAM, glow := 0.3) -> Node3D:
	var body: Node3D = b._box(parent, node_name, size, Vector3(center.x, size.y / 2.0, center.y), wall, true, 0.0, 0.9)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash(node_name)
	for face: String in faces:
		var along := size.z if face.ends_with("x") else size.x
		var mat := tex_mat(b, tex_name, Vector3(along / tile_w, 1, 1), Vector3(rnd.randf(), 0, 0), glow)
		var half: Vector3 = size / 2.0
		var pos := Vector3.ZERO
		var yaw := 0.0
		match face:
			"+z":
				pos = Vector3(0, 0, half.z + 0.03)
			"-z":
				pos = Vector3(0, 0, -half.z - 0.03)
				yaw = PI
			"+x":
				pos = Vector3(half.x + 0.03, 0, 0)
				yaw = PI / 2.0
			"-x":
				pos = Vector3(-half.x - 0.03, 0, 0)
				yaw = -PI / 2.0
		quad(b, body, "Facade%s" % face, Vector2(along, size.y), pos, yaw, mat)
	if roof:
		b._box(body, "Roof", Vector3(size.x + 0.9, 0.22, size.z + 0.9), Vector3(0, half_y(size) + 0.11, 0), RED_ROOF, false, 0.0, 0.6)
	return body


static func half_y(size: Vector3) -> float:
	return size.y / 2.0


static func cable(b: Node, parent: Node, a: Vector3, c: Vector3, sag := 0.5) -> void:
	var mid := (a + c) / 2.0 - Vector3(0, sag, 0)
	var dir := c - a
	var m := BoxMesh.new()
	m.size = Vector3(0.03, 0.03, dir.length())
	var mi: MeshInstance3D = b._mesh_node(m, Color(0.02, 0.02, 0.02))
	mi.name = "Cable"
	mi.transform = Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP), mid)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Farola colgada de un cable (sin poste): cordón, pantalla oscura con el foco encendido, luz de sodio y halo. `pos` es donde queda
## el foco; `cable_y` la altura del cable del que cuelga. Sin sombras (presupuesto para GPU integrada).
static func hung_lamp(b: Node, parent: Node, node_name: String, pos: Vector3, cable_y: float, energy := 1.7, rng := 20.0,
		halo := 3.2) -> void:
	var cord_len := maxf(cable_y - pos.y, 0.2)
	b._box(parent, node_name + "Cord", Vector3(0.03, cord_len, 0.03), Vector3(pos.x, pos.y + cord_len / 2.0, pos.z), Color(0.03, 0.03, 0.03), false)
	b._box(parent, node_name + "Shade", Vector3(0.55, 0.16, 0.55), Vector3(pos.x, pos.y + 0.12, pos.z), Color(0.1, 0.1, 0.11), false)
	b._box(parent, node_name + "Bulb", Vector3(0.28, 0.1, 0.28), Vector3(pos.x, pos.y + 0.02, pos.z), Color(1.0, 0.8, 0.5), false, 3.0)
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = pos
	light.light_color = SODIUM
	light.light_energy = energy
	light.omni_range = rng
	light.shadow_enabled = false
	parent.add_child(light)
	b._glow(parent, node_name.replace("Lamp", "Halo"), pos, halo, Color(1.0, 0.72, 0.3, 0.7))


static func pole(b: Node, parent: Node, pos: Vector3, height := 9.0) -> void:
	b._box(parent, "Pole", Vector3(0.25, height, 0.25), Vector3(pos.x, height / 2.0, pos.z), Color(0.16, 0.13, 0.1), false, 0.0, 0.9)
	b._box(parent, "PoleArm", Vector3(2.2, 0.12, 0.12), Vector3(pos.x, height - 0.7, pos.z), Color(0.16, 0.13, 0.1), false, 0.0, 0.9)


## Fierros que salen de las azoteas, tanque de agua y antena con luz roja.
static func roof_clutter(b: Node, parent: Node, rnd: RandomNumberGenerator, top: Vector3, width: float) -> void:
	for i in rnd.randi_range(2, 5):
		var rebar := cyl(b, parent, "Rebar", 0.035, rnd.randf_range(1.2, 2.4),
			top + Vector3(rnd.randf_range(-width, width) / 2.2, 1.0, rnd.randf_range(-2.0, 2.0)), Color(0.28, 0.14, 0.08))
		rebar.rotation_degrees = Vector3(rnd.randf_range(-6, 6), 0, rnd.randf_range(-6, 6))
	if rnd.randf() < 0.65:
		cyl(b, parent, "WaterTank", 0.85, 1.4, top + Vector3(rnd.randf_range(-width, width) / 3.0, 0.7, 0.0), Color(0.04, 0.05, 0.08))
	if rnd.randf() < 0.45:
		var ax := rnd.randf_range(-width, width) / 3.0
		b._box(parent, "Antenna", Vector3(0.07, 7.0, 0.07), top + Vector3(ax, 3.5, 1.2), Color(0.1, 0.1, 0.11), false)
		b._box(parent, "AntennaLight", Vector3(0.18, 0.18, 0.18), top + Vector3(ax, 7.0, 1.2), Color(1.0, 0.1, 0.05), false, 3.0)


# ----------------------------------------------------------------------
# Vehículos
# ----------------------------------------------------------------------

## Tintes de los buses y las combis del terminal (se multiplican sobre la textura del modelo: el blanco la deja igual).
const BUS_TINTS := [Color(1.0, 1.0, 1.0), Color(0.8, 1.0, 0.85), Color(1.0, 0.85, 0.85), Color(0.9, 0.95, 1.0), Color(1.0, 0.97, 0.8)]
const COMBI_TINTS := [Color(1.0, 1.0, 1.0), Color(1.0, 0.9, 0.85), Color(0.88, 0.95, 1.0)]


static func bus(b: Node, parent: Node, node_name: String, pos: Vector3, yaw_deg: float, label: String) -> void:
	var root := StaticBody3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 3.4, 11.5)
	cs.shape = shape
	cs.position.y = 1.9
	root.add_child(cs)
	parent.add_child(root)
	var model: Node3D = b._model(root, "bus", "Model")
	b._tint_vehicle(model, BUS_TINTS[(int(pos.x) + int(pos.z)) % BUS_TINTS.size()])
	b._lamp_pairs(root, 10.4, 0.8, 0.95)


static func combi(b: Node, parent: Node, node_name: String, pos: Vector3, yaw_deg: float) -> void:
	var root := StaticBody3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.95, 2.1, 4.9)
	cs.shape = shape
	cs.position.y = 1.15
	root.add_child(cs)
	parent.add_child(root)
	var model: Node3D = b._model(root, "combi", "Model")
	b._tint_vehicle(model, COMBI_TINTS[(int(pos.x) + int(pos.z)) % COMBI_TINTS.size()])
	b._lamp_pairs(root, 4.9, 0.7, 0.62)


static func small_car(b: Node, parent: Node, node_name: String, pos: Vector3, yaw_deg: float, color: Color) -> void:
	var root := StaticBody3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.7, 4.7)
	cs.shape = shape
	cs.position.y = 0.85
	root.add_child(cs)
	parent.add_child(root)
	var variants := ["auto_trafico", "taxi", "auto_negro"]
	var model: Node3D = b._model(root, variants[absi(int(pos.x) + int(pos.z)) % variants.size()], "Model")
	b._tint_vehicle(model, color)
	b._lamp_pairs(root, 4.6, 0.7, 0.62)


## Auto estacionado con el modelo que se pida (`auto_negro`, `taxi`, `auto_trafico`). Mira a -Z con `yaw_deg` 0.
static func parked_car(b: Node, parent: Node, node_name: String, pos: Vector3, yaw_deg: float, model_id: String,
		tint := Color.WHITE) -> void:
	var root := StaticBody3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.7, 4.7)
	cs.shape = shape
	cs.position.y = 0.85
	root.add_child(cs)
	parent.add_child(root)
	var model: Node3D = b._model(root, model_id, "Model")
	if tint != Color.WHITE:
		b._tint_vehicle(model, tint)
	b._lamp_pairs(root, 4.6, 0.7, 0.62)


## Triciclo de carga (moto-carguero de tres ruedas).
## (Ya no se usa en el patio: los triciclos se quitaron.)
static func tricycle(b: Node, parent: Node, node_name: String, pos: Vector3, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)
	b._box(root, "Bed", Vector3(1.0, 0.1, 1.4), Vector3(0, 0.55, 0.6), Color(0.3, 0.2, 0.12), true)
	b._box(root, "Frame", Vector3(0.12, 0.5, 1.6), Vector3(0, 0.8, -0.5), Color(0.1, 0.1, 0.12), false)
	b._box(root, "Seat", Vector3(0.4, 0.15, 0.4), Vector3(0, 1.0, -0.1), Color(0.05, 0.05, 0.05), false)
	b._box(root, "Load", Vector3(0.8, 0.5, 1.0), Vector3(0, 0.9, 0.6), Color(0.8, 0.2, 0.18), false)
	for p in [Vector3(0, 0.3, -1.1), Vector3(-0.55, 0.3, 1.1), Vector3(0.55, 0.3, 1.1)]:
		var wheel := cyl(b, root, "Wheel", 0.3, 0.08, p, Color(0.02, 0.02, 0.02))
		wheel.rotation_degrees.z = 90.0


## El taxi de Wilmer: station wagon blanca tipo Nissan AD con letrero TAXI. Mira al oeste (-X).
static func taxi(b: Node, parent: Node, pos: Vector3) -> Node3D:
	var t := StaticBody3D.new()
	t.name = "TaxiBody"
	t.position = pos
	t.rotation_degrees.y = 90.0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.7, 4.4)
	cs.shape = shape
	cs.position.y = 0.95
	t.add_child(cs)
	parent.add_child(t)
	b._model(t, "taxi", "Model")
	b._lamp_pairs(t, 4.4, 0.75, 0.62)
	return t


# ----------------------------------------------------------------------
# El conjunto
# ----------------------------------------------------------------------

static func build(b: Node, root: Node3D) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 4338
	_ground(b, root)
	_perimeter(b, root)
	_arch(b, root)
	_exit_fences(b, root)
	_avenue(b, root, rnd)
	_backdrop(b, root, rnd)
	_north_passage(b, root)
	_passage_mouth(b, root)
	_patio_props(b, root)
	_arrival_zone(b, root)
	_avenue_traffic(b, root)
	_wires(b, root)
	_lights(b, root)
	# Límites invisibles del área jugable
	b._wall(root, "WallN", Vector3(30, 8, 1), Vector3(-1, 4, -57.0))
	b._wall(root, "WallS", Vector3(60, 8, 1), Vector3(-20, 4, 112))
	b._wall(root, "WallE", Vector3(1, 8, 200), Vector3(88, 4, 20))
	b._wall(root, "WallW", Vector3(1, 8, 200), Vector3(-88, 4, 20))


static func _ground(b: Node, root: Node3D) -> void:
	b._box(root, "Ground", Vector3(420, 0.4, 230), Vector3(0, -0.2, 20), Color(0.07, 0.09, 0.11), true, 0.0, 0.25)
	# Patio: concreto mojado, irregular (la textura sale de la foto)
	var patio: Node3D = b._box(root, "Patio", Vector3(75, 0.06, 52.5), Vector3(7.5, 0.02, 8.75), Color.WHITE, false, 0.0, 0.2)
	(patio.get_child(0) as MeshInstance3D).material_override = wet_concrete(b)
	# Parches más oscuros (charcos) para que se vea mojado
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 77
	for i in 7:
		var pos := Vector3(rnd.randf_range(-24, 36), 0.055, rnd.randf_range(-8, 28))
		var sx := rnd.randf_range(1.0, 2.6)
		var sz := rnd.randf_range(0.7, 1.6)
		puddle(b, root, "Puddle%d" % i, pos, sx, sz, rnd.randf() * PI, i)


static func _perimeter(b: Node, root: Node3D) -> void:
	var ring := Node3D.new()
	ring.name = "Buildings"
	root.add_child(ring)
	# Oeste: muro azul bajo con franja amarilla y alero de calamina (detrás de los buses); este: hilera de quioscos amarillos con
	# persianas azules y, en la esquina sureste, el edificio amarillo de vidrio (lo que se ve en el video del terminal)
	building(b, ring, "WestBuilding", Vector3(3, H_KIOSK, 68.5), Vector2(-31.5, 8.75), ["+x"], "blue_wall_low", 10.0, true, BLUE_METAL, 0.4)
	building(b, ring, "EastBuilding", Vector3(5, H_KIOSK, 40.5), Vector2(47.5, 14.75), ["-x"], "kiosk_row", 16.0, true, Color(0.8, 0.65, 0.15), 0.45)
	building(b, ring, "EastCorner", Vector3(7, 10.0, 12), Vector2(41.5, -11.5), ["-x", "+z"], "yellow_corner", 10.0, true, Color(0.8, 0.65, 0.15), 0.4)
	# Norte, con el pasaje (jirón Amazonas) entre x = -6 y 4: hileras de quioscos amarillos de cara al patio
	building(b, ring, "NorthWest", Vector3(27, H_KIOSK, 4), Vector2(-19.5, -19.5), ["+z", "+x"], "kiosk_row", 16.0, true, Color(0.8, 0.65, 0.15), 0.45)
	building(b, ring, "NorthEast", Vector3(44, H_HALL, 5), Vector2(26, -20.0), ["+z", "-x"], "blue_hall", 16.0, true, BLUE_METAL, 0.38)
	# Sur, con el arco entre x = -24 y -16: el edificio azul de arcos y planta alta de vidrio da al patio y a la avenida
	var south_west := building(b, ring, "SouthWest", Vector3(9, H_KIOSK, 8), Vector2(-28.5, 39), ["-z", "+z"], "kiosk_row", 16.0, true, Color(0.8, 0.65, 0.15), 0.45)
	var south_east := building(b, ring, "SouthEast", Vector3(61, H_KIOSK, 8), Vector2(14.5, 39), ["-z", "+z"], "kiosk_row", 16.0, true, Color(0.8, 0.65, 0.15), 0.45)
	# Las paredes de la salida (los costados del arco, entre las rejas): muro azul liso con su franja amarilla, de una sola pieza, en vez de
	# una fachada de quioscos cortada a la mitad
	var gap_mat := tex_mat(b, "blue_wall_low", Vector3(8.0 / 9.0, 1, 1), Vector3.ZERO, 0.4)
	quad(b, south_west, "FacadeGap", Vector2(8.0, H_KIOSK), Vector3(4.5 + 0.03, 0, 0), PI / 2.0, gap_mat)
	quad(b, south_east, "FacadeGap", Vector2(8.0, H_KIOSK), Vector3(-30.5 - 0.03, 0, 0), -PI / 2.0, gap_mat)
	# Pancarta amarilla sobre la planta alta (texto ficticio)
	b._box(root, "WelcomeBanner", Vector3(20, 1.2, 0.08), Vector3(26, 6.7, -17.34), Color(0.93, 0.76, 0.14), false, 0.5, 0.8)
	b._label3d(root, "WelcomeBannerText", "BIENVENIDOS AL TERMINAL TERRESTRE", Vector3(26, 6.7, -17.28), 46, Color(0.12, 0.1, 0.05))
	# Boletería contra el muro sur, junto a los autos, con la ventana y el rótulo mirando al patio (norte, -Z)
	var ticket: Node3D = b._box(root, "TicketOffice", Vector3(5, 3.2, 3), Vector3(TICKET_X, 1.6, -15.7), Color(0.62, 0.52, 0.24), true, 0.0, 0.9)
	ticket.rotation_degrees.y = 0.0  # la ventana mira al patio (sur, +Z)
	b._box(ticket, "Roof", Vector3(5.6, 0.2, 3.6), Vector3(0, 1.7, 0), RED_ROOF, false, 0.0, 0.6)
	b._box(ticket, "Window", Vector3(2.4, 1.0, 0.06), Vector3(0, 0.2, 1.52), Color(1.0, 0.85, 0.5), false, 1.5)
	b._label3d(ticket, "Label", "BOLETERÍA", Vector3(0, 1.1, 1.55), 40, Color(0.1, 0.1, 0.1))
	b._lamp(ticket, "TicketGlow", Vector3(0, 2.6, 2.4), 0.9, 6.0, Color(1.0, 0.8, 0.5), false)


static func _arch(b: Node, root: Node3D) -> void:
	var arch := Node3D.new()
	arch.name = "Arch"
	arch.position = Vector3(ARCH_X, 0, 39)
	root.add_child(arch)
	for x in [-4.3, 4.3]:
		b._box(arch, "Pillar", Vector3(0.55, 7.2, 0.55), Vector3(x, 3.6, 0), BLUE_METAL, true, 0.0, 0.5)
	b._box(arch, "Header", Vector3(9.2, 1.5, 0.7), Vector3(0, 7.5, 0), Color(0.05, 0.05, 0.07), false, 0.0, 0.5)
	b._box(arch, "TopBeam", Vector3(8.6, 0.25, 0.4), Vector3(0, 6.8, 0), BLUE_METAL, false, 0.0, 0.5)
	var banner := tex_mat(b, "arch_banner", Vector3.ONE, Vector3.ZERO, 0.45)
	var shield := tex_mat(b, "arch_shield", Vector3.ONE, Vector3.ZERO, 0.45)
	# Letrero y escudo por las dos caras (la de atrás va girada 180°: se lee igual)
	for side in [1.0, -1.0]:
		var yaw := 0.0 if side > 0.0 else PI
		quad(b, arch, "Banner%s" % ("N" if side < 0.0 else "S"), Vector2(8.2, 1.55), Vector3(0, 6.0, 0.4 * side), yaw, banner)
		quad(b, arch, "Shield%s" % ("N" if side < 0.0 else "S"), Vector2(1.5, 2.0), Vector3(0, 8.9, 0.38 * side), yaw, shield)
	b._lamp(arch, "ArchLamp", Vector3(0, 6.2, -3.0), 2.4, 16.0, Color(1.0, 0.62, 0.25), false)  # sin poste: estorbaba la salida
	# Puestos de toldo azul y amarillo con cajas de plástico, a los costados del arco, por la parte de la avenida
	_stall(b, root, "StallW", Vector3(-26.9, 0, 46.2), Color(0.1, 0.2, 0.66))
	_stall(b, root, "StallE", Vector3(-12.6, 0, 46.2), Color(0.12, 0.26, 0.7))
	# Garita amarilla con techo rojo, a un costado del arco por el lado del patio
	var booth: Node3D = b._box(root, "GuardBooth", Vector3(3.2, 3.0, 3.0), Vector3(-13.8, 1.5, 33.0), Color(0.82, 0.7, 0.2), true, 0.0, 0.8)
	booth.rotation_degrees.y = 180.0  # la ventana mira al norte, hacia el patio y hacia donde aparece Nash (antes -90°, al arco; luego 0°, al sur)
	b._box(booth, "Roof", Vector3(3.8, 0.2, 3.6), Vector3(0, 1.6, 0), RED_ROOF, false, 0.0, 0.6)
	b._box(booth, "Window", Vector3(1.4, 1.2, 0.06), Vector3(0, 0.3, 1.52), Color(1.0, 0.85, 0.5), false, 1.2)


## Rejas a los dos lados de la salida (el arco azul), como en la foto de referencia: dos alas pegadas a los costados de la salida (a ras de las caras laterales de los quioscos del sur, x = -24 y -16) que recorren todo el fondo de la salida (z 35 a 43, entre el patio y la avenida), de
## calamina azul acanalada abajo y barrotes con pasamanos arriba, con postes azules (sin conos). Sólidas; dejan el ancho de la
## salida (8 m) (el auto negro de la llegada pasa por el medio).
static func _exit_fences(b: Node, root: Node3D) -> void:
	var fences := Node3D.new()
	fences.name = "ExitFences"
	root.add_child(fences)
	for side in [-1.0, 1.0]:
		_fence_wing(b, fences, "Fence%s" % ("W" if side < 0.0 else "E"), Vector3(ARCH_X + side * 3.92, 0.0, 43.0), 8.0)


## Un ala de reja de `length` m que va hacia el norte (-Z) desde `base`.
static func _fence_wing(b: Node, parent: Node3D, node_name: String, base: Vector3, length: float) -> void:
	var wing := Node3D.new()
	wing.name = node_name
	wing.position = base
	parent.add_child(wing)
	var zc := -length / 2.0
	var panel_mat := tex_mat(b, "corrugated_blue", Vector3(length / 3.0, 1, 1), Vector3.ZERO, 0.12, 0.6)
	b._box(wing, "Core", Vector3(0.06, 1.3, length), Vector3(0, 0.65, zc), Color(0.1, 0.25, 0.55), false, 0.0, 0.7)
	b._wall(wing, "FenceWall", Vector3(0.2, 2.5, length), Vector3(0, 1.25, zc))  # sólida de arriba a abajo, aunque se vea a través de los barrotes
	for face in [1.0, -1.0]:  # la calamina se ve por las dos caras
		quad(b, wing, "Panel%s" % ("A" if face > 0.0 else "B"), Vector2(length, 1.3), Vector3(face * 0.04, 0.65, zc), face * PI / 2.0, panel_mat)
	var bars := int(length / 0.14)
	for i in bars:  # barrotes entre los dos pasamanos
		b._box(wing, "Bar", Vector3(0.025, 1.0, 0.025), Vector3(0, 1.85, -0.1 - i * (length - 0.2) / float(bars)), Color(0.82, 0.85, 0.88), false, 0.08, 0.5)
	for rail_y in [1.33, 2.38]:
		b._box(wing, "Rail", Vector3(0.07, 0.06, length), Vector3(0, rail_y, zc), Color(0.16, 0.34, 0.74), false, 0.0, 0.5)
	for pz in [0.0, -length]:  # postes azules en los extremos
		b._box(wing, "Post", Vector3(0.14, 2.5, 0.14), Vector3(0, 1.25, pz), BLUE_METAL, false, 0.0, 0.5)


static func _stall(b: Node, root: Node3D, node_name: String, pos: Vector3, awning: Color) -> void:
	var s := Node3D.new()
	s.name = node_name
	s.position = pos
	root.add_child(s)
	# Carpa de mercado como la de la foto de referencia: techo azul a dos aguas con alero, paredes de lona amarilla caídas con pliegues,
	# el frente cerrado con una cortina amarilla (sin gente, nadie atiende a esa hora), cuerdas y unas cajas de cartón al lado.
	var yellow := Color(0.93, 0.76, 0.12)
	var yellow_dark := Color(0.78, 0.6, 0.06)
	var blue := awning
	b._box(s, "Cloth", Vector3(3.0, 2.2, 2.2), Vector3(0, 1.1, -0.2), yellow, true, 0.0, 0.9)  # el cuerpo sólido (la lona va encima)
	# lona: fondo y laterales algo inclinados hacia afuera abajo, como cuando cuelgan
	var back: Node3D = b._box(s, "TarpBack", Vector3(3.2, 2.3, 0.05), Vector3(0, 1.2, -1.34), yellow, false, 0.08, 0.95)
	back.rotation_degrees.x = -3.0
	for side in [-1.0, 1.0]:
		var wall: Node3D = b._box(s, "TarpSide%s" % ("L" if side < 0.0 else "R"), Vector3(0.05, 2.3, 2.5), Vector3(side * 1.58, 1.18, -0.1), yellow, false, 0.08, 0.95)
		wall.rotation_degrees.z = side * -4.0
		b._box(s, "SideHem%s" % ("L" if side < 0.0 else "R"), Vector3(0.07, 0.22, 2.5), Vector3(side * 1.63, 0.16, -0.1), yellow_dark, false, 0.0, 0.95)
	var curtain: Node3D = b._box(s, "TarpFront", Vector3(3.2, 2.1, 0.05), Vector3(0, 1.1, 1.0), yellow, false, 0.1, 0.95)  # cortina cerrada
	curtain.rotation_degrees.x = 5.0
	b._box(s, "FrontHem", Vector3(3.2, 0.2, 0.07), Vector3(0, 0.1, 1.12), yellow_dark, false, 0.0, 0.95)
	for i in 5:  # pliegues verticales de la cortina
		var fold: Node3D = b._box(s, "Fold%d" % i, Vector3(0.07, 2.0, 0.07), Vector3(-1.2 + 0.6 * i, 1.12, 1.06 + 0.02 * (i % 2)), yellow_dark if i % 2 == 0 else yellow.lightened(0.08), false, 0.0, 0.95)
		fold.rotation_degrees.x = 5.0
	# techo azul a dos aguas, con alero al frente (la lona azul de la foto)
	for side in [-1.0, 1.0]:
		var pitch: Node3D = b._box(s, "Roof%s" % ("L" if side < 0.0 else "R"), Vector3(1.95, 0.05, 3.1), Vector3(side * 0.9, 2.55, -0.05), blue, false, 0.12, 0.85)
		pitch.rotation_degrees.z = side * 13.0
		(pitch.get_child(0) as MeshInstance3D).material_override = (pitch.get_child(0) as MeshInstance3D).material_override.duplicate()
		((pitch.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	b._box(s, "RoofFront", Vector3(3.6, 0.28, 0.04), Vector3(0, 2.28, 1.5), blue.darkened(0.15), false, 0.0, 0.85)  # faldón del alero
	for px in [-1.55, 1.55]:  # parantes y cuerdas
		b._box(s, "Pole%d" % int(px * 10.0), Vector3(0.05, 2.5, 0.05), Vector3(px, 1.25, 1.35), Color(0.25, 0.25, 0.27), false, 0.0, 0.6)
		var rope: Node3D = b._box(s, "Rope%d" % int(px * 10.0), Vector3(0.015, 1.4, 0.015), Vector3(px * 1.4, 0.9, 1.7), Color(0.2, 0.2, 0.22), false)
		rope.rotation_degrees.z = -px * 20.0
		rope.rotation_degrees.x = 18.0
	# cajas de cartón apiladas a un costado (como las de la foto) y un foco colgado bajo el alero
	for i in 3:
		var box: Node3D = b._box(s, "Cardboard%d" % i, Vector3(0.55, 0.36 + 0.04 * i, 0.42), Vector3(1.95 + 0.1 * (i % 2), 0.2 + 0.38 * (i % 2), 1.05 - 0.2 * i), Color(0.55, 0.38, 0.2), false, 0.0, 0.9)
		box.rotation_degrees.y = 12.0 * (i - 1)
	b._box(s, "Glow", Vector3(0.14, 0.14, 0.14), Vector3(0, 2.1, 1.35), Color(1.0, 0.85, 0.5), false, 3.0)


static func _avenue(b: Node, root: Node3D, rnd: RandomNumberGenerator) -> void:
	var asphalt := Color(0.05, 0.065, 0.08)
	# La avenida es de concreto gris agrietado como en la foto (la misma textura del patio, algo más oscura de noche)
	var avenue: Node3D = b._box(root, "Avenue", Vector3(80, 0.08, 29), Vector3(0, 0.0, 59.0), asphalt, false, 0.0, 0.2)
	var road_mat := wet_concrete(b).duplicate() as StandardMaterial3D
	road_mat.albedo_color = Color(0.72, 0.77, 0.82)
	(avenue.get_child(0) as MeshInstance3D).material_override = road_mat
	# Calle que sube por el arco (la de la llegada del auto negro)
	var access: Node3D = b._box(root, "AccessRoad", Vector3(12, 0.1, 80), Vector3(ARCH_X, 0.0, 112.0), asphalt, false, 0.0, 0.2)
	(access.get_child(0) as MeshInstance3D).material_override = road_mat  # la calle de acceso también es de concreto
	# El piso de la salida es el mismo concreto agrietado y mojado del patio (textura `concrete_wet`), con charcos
	var apron: Node3D = b._box(root, "ArchApron", Vector3(10, 0.1, 8), Vector3(ARCH_X, 0.03, 39), Color.WHITE, false, 0.0, 0.2)
	(apron.get_child(0) as MeshInstance3D).material_override = wet_concrete(b)
	var puddle_rnd := RandomNumberGenerator.new()
	puddle_rnd.seed = 4039
	for i in 4:
		var pos := Vector3(ARCH_X + puddle_rnd.randf_range(-2.6, 2.6), 0.09, 36.2 + i * 1.7 + puddle_rnd.randf_range(-0.4, 0.4))
		var sx := puddle_rnd.randf_range(0.9, 1.7)
		var sz := puddle_rnd.randf_range(0.6, 1.2)
		puddle(b, root, "ArchPuddle%d" % i, pos, sx, sz, puddle_rnd.randf() * PI, i)

	# Veredas
	var walk := Color(0.2, 0.21, 0.22)
	var walk_mat := sidewalk_mat(b)
	for sw in [b._box(root, "SidewalkN", Vector3(80, 0.07, 3.0), Vector3(0, 0.0, 44.5), walk, false, 0.0, 0.4),
			b._box(root, "SidewalkS", Vector3(80, 0.07, 3.0), Vector3(0, 0.0, 73.5), walk, false, 0.0, 0.4)]:
		(sw.get_child(0) as MeshInstance3D).material_override = walk_mat
	# Rampas a los dos extremos: calzada y veredas inclinadas (con colisión) que suben ~16 m
	for side in [-1.0, 1.0]:
		var tilt: float = atan(GRADE_SLOPE) if side < 0.0 else 0.0  # el lado este queda plano
		var ramp_len := (GRADE_END - GRADE_START) / cos(tilt)
		var ramp_cx: float = side * (GRADE_START + GRADE_END) / 2.0
		var pivot := Node3D.new()
		pivot.name = "AvenueRamp%s" % ("W" if side < 0.0 else "E")
		pivot.position = Vector3(ramp_cx, grade(ramp_cx) + (0.04 if side > 0.0 else 0.0), 0.0)
		pivot.rotation.z = side * tilt
		root.add_child(pivot)
		var deck: Node3D = b._box(pivot, "Deck", Vector3(ramp_len, 0.3, 29), Vector3(0, -0.15, 59.0), asphalt, true, 0.0, 0.2)
		(deck.get_child(0) as MeshInstance3D).material_override = road_mat
		for sw in [b._box(pivot, "SidewalkN", Vector3(ramp_len, 0.3, 3.0), Vector3(0, -0.12, 44.5), walk, true, 0.0, 0.4),
				b._box(pivot, "SidewalkS", Vector3(ramp_len, 0.3, 3.0), Vector3(0, -0.12, 73.5), walk, true, 0.0, 0.4)]:
			(sw.get_child(0) as MeshInstance3D).material_override = walk_mat
	# Mediana al centro de la avenida (doble vía): base de concreto baja con baranda de tubo blanco encima, como en la foto, con un
	# hueco frente a la calle de acceso
	var concrete := Color(0.42, 0.43, 0.44)
	var pipe := Color(0.82, 0.83, 0.82)
	for seg in [Vector2(-GRADE_START, -28), Vector2(-12, GRADE_START), Vector2(-GRADE_END, -GRADE_START), Vector2(GRADE_START, GRADE_END)]:
		var len: float = seg.y - seg.x
		var cx: float = (seg.x + seg.y) / 2.0
		var med := Node3D.new()  # marco local: x a lo largo de la baranda, y = 0 sobre la calzada
		med.name = "Median"
		root.add_child(med)
		if cx < -GRADE_START:
			len /= cos(atan(GRADE_SLOPE))
			med.position = Vector3(cx, grade(cx), MEDIAN_Z)
			med.rotation.z = -atan(GRADE_SLOPE)
		else:
			med.position = Vector3(cx, 0.0, MEDIAN_Z)
		b._box(med, "MedianBase", Vector3(len, 0.5, 0.6), Vector3(0, 0.25, 0), concrete, true, 0.0, 0.9)
		b._wall(med, "MedianWall", Vector3(len, 1.4, 0.3), Vector3(0, 0.7, 0))
		b._box(med, "MedianRail", Vector3(len, 0.07, 0.07), Vector3(0, 1.4, 0), pipe, false, 0.1, 0.5)
		b._box(med, "MedianRailLow", Vector3(len, 0.06, 0.06), Vector3(0, 0.95, 0), pipe, false, 0.1, 0.5)
		var x: float = -len / 2.0 + 1.0
		while x < len / 2.0:
			b._box(med, "MedianPost", Vector3(0.08, 0.95, 0.08), Vector3(x, 0.97, 0), pipe, false, 0.1, 0.5)
			x += 2.5
	# Autos estacionados y combis
	small_car(b, root, "ParkedCar1", Vector3(-6, 0, 49.0), 90, Color(0.8, 0.8, 0.82))
	small_car(b, root, "ParkedCar2", Vector3(8, 0, 49.0), 90, Color(0.55, 0.1, 0.1))
	small_car(b, root, "ParkedCar3", Vector3(21, 0, 49.0), 90, Color(0.1, 0.12, 0.16))
	# (sin ParkedCar4: un auto pegado a la trompa del taxi de Wilmer estorbaba el primer encuentro; ese tramo queda despejado)
	# Se maneja por la derecha: en la mitad norte de la avenida los autos van al OESTE y en la mitad sur, al ESTE (estacionados igual)
	small_car(b, root, "ParkedCar5", Vector3(-33, 0, 69.5), -90, Color(0.1, 0.1, 0.13))  # en lo plano: en x = -40 empieza la rampa y quedaba medio en el aire
	small_car(b, root, "ParkedCar6", Vector3(-12, 0, 69.5), -90, Color(0.8, 0.8, 0.82))
	small_car(b, root, "ParkedCar7", Vector3(30, 0, 69.5), -90, Color(0.5, 0.5, 0.55))
	combi(b, root, "Combi2", Vector3(36, 0, 49.0), 90)
	# Enfrente y detrás de las hileras bajas del terminal: la cuadra de edificios angostos de 3 y 4 pisos con comercios abajo
	_street_row(b, root, rnd)
	# Los dos extremos de la avenida no acaban en negro: un cerro de casas con ventanas encendidas cierra cada lado
	for side in [-1.0, 1.0]:
		var cap_lift: float = grade(side * (GRADE_END + 6.0))
		var cap_x: float = side * (GRADE_END + 14.0)
		var cap := building(b, root, "AvenueEnd%s" % ("W" if side < 0.0 else "E"), Vector3(14, 22, 70), Vector2(cap_x, 62.0),
			["+x" if side < 0.0 else "-x"], "block_brick", 14.0, false, Color(0.3, 0.17, 0.12), 0.6)
		cap.position.y += cap_lift
		b._box(root, "AvenueEndBase%s" % ("W" if side < 0.0 else "E"), Vector3(14, cap_lift + 1.0, 70), Vector3(cap_x, cap_lift / 2.0 - 0.5, 62.0), Color(0.3, 0.29, 0.27), true, 0.0, 0.9)
		roof_clutter(b, root, rnd, Vector3(cap_x, cap_lift + 22.0, 62.0), 40.0)
		b._glow(root, "AvenueEndGlow%s" % ("W" if side < 0.0 else "E"), Vector3(side * (GRADE_END + 4.0), cap_lift + 6.0, 62.0), 14.0, Color(1.0, 0.72, 0.3, 0.45))
	# Casas a los lados de la calle de acceso
	_lane_rows(b, root, rnd)
	# Faroles y postes de la avenida
	for x in [-62.0, -48.0, -6.0, 22.0, 50.0]:
		b._lamp(root, "AvenueLamp%d" % int(x), Vector3(x, 6.5, 45.4), 2.4, 22.0, SODIUM)
		b._glow(root, "AvenueHalo%d" % int(x), Vector3(x, 6.5, 45.4), 3.0, Color(1.0, 0.72, 0.3, 0.7))
	# Postes de alumbrado en la vereda de enfrente con el brazo sobre la avenida (como en la foto)
	for x in [-76.0, -58.0, -38.0, -2.0, 30.0, 62.0, 76.0]:
		street_pole(b, root, "AvenuePole%d" % int(x), Vector3(x, grade(x), 74.1), Vector2(0.0, -1.0))
	for x in [-70.0, -44.0, 16.0, 44.0]:
		pole(b, root, Vector3(x, grade(x), 73.4), 9.5)


## La cuadra de la avenida (como en la foto de referencia): edificios angostos pegados de 3 a 4 pisos, cada uno de otro color, con
## vitrinas y rótulos abajo (texturas `street_shops_N`), cartelitos que sobresalen, azoteas con fierros y cables cruzando la calle.
## Enfrente (z 75..87, de cara al norte) y, más allá del terminal, a la espalda de la vereda norte (z 35.5..43, de cara al sur).
static func _street_row(b: Node, root: Node3D, rnd: RandomNumberGenerator) -> void:
	var row := Node3D.new()
	row.name = "StreetRow"
	root.add_child(row)
	var colors := [Color(0.9, 0.35, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.8, 0.2), Color(0.3, 0.75, 0.4), Color(0.9, 0.9, 0.9)]
	var n := 0
	# [x0, x1, z0, z1, mira al norte (-Z)]
	for run: Array in [[-80.0, -27.0, 75.0, 87.0, true], [-13.0, 80.0, 75.0, 87.0, true], [-80.0, -33.0, 35.0, 43.0, false], [45.0, 80.0, 35.5, 43.0, false]]:
		var x: float = run[0]
		while run[1] - x > 0.5:
			# en la subida los edificios son angostos (8 m) y van en escalones; en lo plano, de 16 m
			var w := minf(16.0 if absf(x + 8.0) < GRADE_START - 8.0 else 8.0, run[1] - x)
			var h: float = [9.0, 10.5, 12.0][rnd.randi() % 3]
			var depth: float = run[3] - run[2]
			var north: bool = run[4]
			var cz: float = (run[2] + run[3]) / 2.0
			# En la subida cada edificio se apoya a la altura de su lado de arriba y su base baja hasta la calle del lado de abajo
			# (un zócalo de concreto, como en una calle de cerro); la fachada conserva su tamaño
			var uphill := minf(x, x + w) if x + w / 2.0 < 0.0 else maxf(x, x + w)  # el lado más alto (hacia el oeste)
			var downhill := maxf(x, x + w) if x + w / 2.0 < 0.0 else minf(x, x + w)
			var lift := grade(uphill)
			var low := grade(downhill) - 0.8
			var top := lift + h
			var body_h := top - low
			var yc := (top + low) / 2.0
			var fy := lift + h / 2.0 - yc
			var body: Node3D = b._box(row, "ShopRow%d" % n, Vector3(w, body_h, depth), Vector3(x + w / 2.0, yc, cz), Color(0.3, 0.29, 0.27), true, 0.0, 0.9)
			var mat := tex_mat(b, "street_shops_%d" % (n % 3 + 1), Vector3(w / 16.0, h / 12.0, 1), Vector3(float(rnd.randi() % 4) * 0.25, 1.0 - h / 12.0, 0), 0.5)
			var face_z := (-depth / 2.0 - 0.03) if north else (depth / 2.0 + 0.03)
			quad(b, body, "Facade", Vector2(w, h), Vector3(0, fy, face_z), PI if north else 0.0, mat)
			# Los costados que dan a la calle de acceso (x = -27 y x = -13) llevan ladrillo, no una pared lisa
			var side_mat := tex_mat(b, "street_shops_2", Vector3(depth / 16.0, h / 12.0, 1), Vector3(0.25, 1.0 - h / 12.0, 0), 0.5)
			if run[1] in [-27.0, -33.0] and x + w >= run[1]:
				quad(b, body, "SideFace", Vector2(depth, h), Vector3(w / 2.0 + 0.03, fy, 0), PI / 2.0, side_mat)
			if run[0] in [-13.0, 45.0] and x == run[0]:
				quad(b, body, "SideFace", Vector2(depth, h), Vector3(-w / 2.0 - 0.03, fy, 0), -PI / 2.0, side_mat)
			b._box(body, "Parapet", Vector3(w + 0.1, 0.5, depth + 0.1), Vector3(0, top - yc + 0.25, 0), Color(0.2, 0.17, 0.15), false, 0.0, 0.9)
			roof_clutter(b, row, rnd, Vector3(x + w / 2.0, lift + h + 0.5, cz), w)
			# Cartelito vertical que sobresale de la fachada (sin texto)
			if rnd.randf() < 0.65:
				var sign_x := x + rnd.randf_range(2.0, w - 2.0)
				var sign_z: float = (run[2] - 0.45) if north else (run[3] + 0.45)
				b._box(row, "BladeSign%d" % n, Vector3(0.14, 1.7, 0.7), Vector3(sign_x, 4.6 + lift, sign_z), colors[rnd.randi() % colors.size()], false, 1.2, 0.6)
			x += w
			n += 1
	# Cables cruzando la avenida entre las dos cuadras (altos, con caída)
	var wires := Node3D.new()
	wires.name = "AvenueWires"
	root.add_child(wires)
	for wx in [-76.0, -62.0, -48.0, -36.0, 4.0, 26.0, 48.0, 62.0, 74.0]:
		for dz in [0.0, 0.5]:
			cable(b, wires, Vector3(wx + dz, 8.6 + grade(wx), 74.7), Vector3(wx + 2.0 + dz, 7.8 + grade(wx), 43.2), 1.6)


## La calle de acceso al sur de la avenida (x -27..-13), como en la foto de referencia: edificios angostos de 3 y 4 pisos con comercios
## a los dos lados, un cerro de casas con ventanas encendidas al fondo, una maraña de cables sobre la calle, una combi estacionada,
## postes de alumbrado y gente en las veredas. Empieza donde acaba la cuadra de la avenida (z = 87).
static func _lane_rows(b: Node, root: Node3D, rnd: RandomNumberGenerator) -> void:
	var lane := Node3D.new()
	lane.name = "Lane"
	root.add_child(lane)
	var colors := [Color(0.9, 0.35, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.8, 0.2), Color(0.3, 0.75, 0.4), Color(0.9, 0.9, 0.9)]
	var n := 0
	for side in [-1.0, 1.0]:  # -1 = lado oeste (la fachada mira al este, +x), 1 = lado este (mira al oeste, -x)
		var z := 87.0
		while z < 150.0:
			var w := 16.0 if (rnd.randf() < 0.3 and z + 16.0 <= 151.0) else 8.0
			var h: float = [9.0, 10.5, 12.0, 13.5][rnd.randi() % 4]
			var depth := 14.0
			var cx: float = -34.0 if side < 0.0 else -6.0
			var cz := z + w / 2.0
			var body: Node3D = b._box(lane, "LaneBuilding%d" % n, Vector3(depth, h, w), Vector3(cx, h / 2.0, cz), Color(0.3, 0.29, 0.27), true, 0.0, 0.9)
			var mat := tex_mat(b, "street_shops_%d" % (n % 3 + 1), Vector3(w / 16.0, h / 12.0, 1), Vector3(float(rnd.randi() % 4) * 0.25, 1.0 - h / 12.0, 0), 0.5)
			quad(b, body, "Facade", Vector2(w, h), Vector3((depth / 2.0 + 0.03) * -side, 0, 0), (PI / 2.0) if side < 0.0 else (-PI / 2.0), mat)
			b._box(body, "Parapet", Vector3(depth + 0.1, 0.5, w + 0.1), Vector3(0, h / 2.0 + 0.25, 0), Color(0.2, 0.17, 0.15), false, 0.0, 0.9)
			roof_clutter(b, lane, rnd, Vector3(cx, h + 0.5, cz), w)
			if rnd.randf() < 0.6:
				var sign_x := -26.55 if side < 0.0 else -13.45
				b._box(lane, "BladeSign%d" % n, Vector3(0.7, 1.7, 0.14), Vector3(sign_x, 4.6, z + rnd.randf_range(1.5, w - 1.5)), colors[rnd.randi() % colors.size()], false, 1.2, 0.6)
			z += w
			n += 1
	# Veredas angostas a los pies de las fachadas
	b._box(lane, "LaneSidewalkW", Vector3(1.0, 0.15, 64.0), Vector3(-26.5, 0.07, 119.0), Color(0.2, 0.21, 0.22), false, 0.0, 0.4)
	b._box(lane, "LaneSidewalkE", Vector3(1.0, 0.15, 64.0), Vector3(-13.5, 0.07, 119.0), Color(0.2, 0.21, 0.22), false, 0.0, 0.4)
	# Al fondo, un cerro de casas apiladas con ventanas encendidas
	var hill_tex := ["block_brick", "block_gray", "block_brick"]
	for i in 3:
		var hh := 16.0 + 13.0 * i
		building(b, lane, "LaneHill%d" % i, Vector3(70, hh, 12), Vector2(-20, 157.0 + 12.0 * i), ["-z"], hill_tex[i], 14.0, false, Color(0.3, 0.17, 0.12), 0.6)
		roof_clutter(b, lane, rnd, Vector3(-20, hh, 157.0 + 12.0 * i), 50.0)
	b._glow(lane, "LaneHillGlow", Vector3(-20, 6.0, 146.0), 16.0, Color(1.0, 0.72, 0.3, 0.4))
	# Maraña de cables sobre la calle: cruces de lado a lado y tres haces a lo largo
	var wires := Node3D.new()
	wires.name = "LaneWires"
	root.add_child(wires)
	var wz := 80.0
	while wz < 148.0:
		for k in 2:
			cable(b, wires, Vector3(-27.0, rnd.randf_range(8.2, 10.8), wz + k * 0.6), Vector3(-13.0, rnd.randf_range(8.2, 10.8), wz + rnd.randf_range(-1.5, 1.5)), 0.7)
		wz += 5.5
	for lx in [-25.5, -20.0, -14.5]:
		for ly in [9.0, 10.2]:
			cable(b, wires, Vector3(lx, ly, 78.0), Vector3(lx + rnd.randf_range(-0.6, 0.6), ly + 0.4, 148.0), 1.6)
	# Alumbrado, una combi estacionada y gente
	street_pole(b, lane, "LanePoleW", Vector3(-26.3, 0.0, 100.0), Vector2(1.0, 0.0))
	street_pole(b, lane, "LanePoleE", Vector3(-13.7, 0.0, 130.0), Vector2(-1.0, 0.0))
	combi(b, lane, "LaneCombi", Vector3(-15.8, 0.0, 112.0), 180.0)


## Edificios de 4 a 6 pisos detrás de los dos pisos del perímetro: ladrillo, fierros, tanques y antenas.
static func _backdrop(b: Node, root: Node3D, rnd: RandomNumberGenerator) -> void:
	var back := Node3D.new()
	back.name = "Backdrop"
	root.add_child(back)
	var textures := ["block_brick", "block_gray", "block_brick", "block_gray"]
	var n := 0
	# Norte: de lado a lado, salvo el pasaje
	var x := -51.0
	while x < 66.0:
		var w := rnd.randf_range(9.0, 16.0)
		if x + w > -7.0 and x < 5.0:
			x = 5.0
			continue
		_back_block(b, back, rnd, "BackN%d" % n, Vector2(x + w / 2.0, -29.5), w, "+z", textures[n % textures.size()])
		x += w + rnd.randf_range(0.0, 1.5)
		n += 1
	# Oeste y este
	for side in [-1.0, 1.0]:
		var z := -28.5
		while z < 33.0:
			var w := minf(rnd.randf_range(9.0, 15.0), 35.0 - z)  # no pasan de z = 35: lo demás son las hileras bajas de la avenida
			# el último bloque de cada lado queda a la vista desde la avenida: lleva fachada también por el sur
			_back_block(b, back, rnd, "BackSide%d" % n, Vector2(-41.0 if side < 0.0 else 56.0, z + w / 2.0), w, "+x" if side < 0.0 else "-x", textures[n % textures.size()],
				"+z" if z + w >= 34.5 else "")
			z += w + rnd.randf_range(0.0, 1.5)
			n += 1


static func _back_block(b: Node, parent: Node, rnd: RandomNumberGenerator, node_name: String, center: Vector2, width: float,
		face: String, tex_name: String, extra_face := "") -> void:
	var height := rnd.randf_range(15.0, 26.0)
	var depth := 12.0
	var size := Vector3(width, height, depth) if face.ends_with("z") else Vector3(depth, height, width)
	var wall := Color(rnd.randf_range(0.25, 0.4), rnd.randf_range(0.15, 0.25), rnd.randf_range(0.1, 0.18))
	building(b, parent, node_name, size, center, [face] if extra_face == "" else [face, extra_face], tex_name, 14.0, false, wall, 0.22)
	var top := Vector3(center.x, height, center.y)
	roof_clutter(b, parent, rnd, top, width)


static func _north_passage(b: Node, root: Node3D) -> void:
	# Pasaje (jirón Amazonas) convertido en mercado: edificios de cuatro pisos, puestos con toldos, mercadería, cables (ver
	# dev/build_terminal_market.gd). Cierra en z = -57.5.
	const Market := preload("res://dev/build_terminal_market.gd")
	Market.build(b, root)


## Boca del pasaje (norte, jirón Amazonas): una calle abierta entre dos edificios, sin arco ni letreros; solo las dos hojas de reja abiertas contra las paredes (sin conos).
static func _passage_mouth(b: Node, root: Node3D) -> void:
	var mouth := Node3D.new()
	mouth.name = "PassageMouth"
	mouth.position = Vector3(-1.0, 0.0, -18.7)
	root.add_child(mouth)
	# Reja blanca de rombos, ABIERTA: las dos hojas giradas contra las paredes del pasaje (como en la foto de referencia)
	var tex := load(TEX + "iron_gate.png") as Texture2D
	var gate_mat := StandardMaterial3D.new()
	gate_mat.albedo_texture = tex
	gate_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	gate_mat.alpha_scissor_threshold = 0.5
	gate_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gate_mat.roughness = 0.6
	gate_mat.emission_enabled = true
	gate_mat.emission_texture = tex
	gate_mat.emission_energy_multiplier = 0.35
	var leaf := Vector2(3.0, 2.4)
	for side in [-1.0, 1.0]:  # -1 = hoja izquierda (oeste), 1 = derecha (este)
		var hinge_x := -4.85 if side < 0.0 else 4.85  # relativo al centro del pasaje (x = -1)
		b._box(mouth, "GatePost", Vector3(0.16, 2.7, 0.16), Vector3(hinge_x, 1.35, 0.0), Color(0.9, 0.9, 0.88), false, 0.1, 0.6)
		var angle := deg_to_rad(62.0)
		var along := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, side * (PI / 2.0 - angle))  # casi paralela a la pared, abierta hacia el norte
		var center := Vector3(hinge_x, leaf.y / 2.0, 0.0) + along * (leaf.x / 2.0)
		quad(b, mouth, "GateLeaf%s" % ("W" if side < 0.0 else "E"), leaf, center, atan2(-along.x, -along.z) + PI / 2.0, gate_mat)


## Lo que hay en el patio: los buses de la izquierda (oeste), estacionados de frente contra el edificio (la trompa al patio, para
## que se vean los faros y el frente), y dos triciclos. El lado este ya no tiene buses ni combis; tampoco hay carpa de comida ni afiche
## sobre el muro oeste (el afiche, el quiosco y la boletería están en la zona de arribo).
static func _patio_props(b: Node, root: Node3D) -> void:
	# Yaw -90 = la trompa mira a +X (el patio); la cola queda a 0.2 m del muro (x = -30)
	bus(b, root, "BusNW1", Vector3(-24.0, 0, -13.5), -90, "EXPRESO CUMBRES")
	bus(b, root, "BusNW2", Vector3(-24.0, 0, -7.0), -90, "EXPRESO CUMBRES")
	bus(b, root, "BusW3", Vector3(-24.0, 0, 6.5), -90, "TURISMO ANDINO")
	_people(b, root)


## Lo primero que ve el jugador (mira al sur, hacia el arco): autos negros y taxis estacionados de frente (la trompa al norte) contra el
## muro sur, los tres cobradores delante (los pone build_scenes.gd), unos pasajeros que esperan a los que llaman, el quiosco de
## periódicos con la portada de Lucía y su afiche en la fachada.
const CAR_ROW_Z := -13.9
const CAR_ROW_X := [12.6, 15.8, 19.0, 22.2]
const CAR_ROW_MODELS := ["auto_negro", "taxi", "auto_negro", "taxi"]
const SOUTH_ROW_Z := 32.3  # la cola a ~0.3 m del muro sur (z = 35)
const SOUTH_ROW_X := [-2.0, 1.4, 4.8]
const SOUTH_ROW_MODELS := ["auto_trafico", "auto_negro", "taxi"]
const KIOSK_POS := Vector3(-9.5, 0.0, -14.5)  # junto a la reja oeste
const KIOSK2_POS := Vector3(7.5, 0.0, -14.5)  # junto a la reja este (simétrico respecto al pasaje, x = -1)
const ANTICUCHO_POS := Vector3(-7.0, 0.0, -15.3)  # a la derecha del quiosco oeste (entre él y la reja), de frente al patio
## Hacia dónde mira el quiosco (el lado del mostrador y la portada): hacia donde aparece Nash (x, z).
const KIOSK_FACING := Vector2(0.25, 1.0)
const KIOSK2_FACING := Vector2(-0.25, 1.0)
const POSTER_X := 26.0


static func _arrival_zone(b: Node, root: Node3D) -> void:
	var zone := Node3D.new()
	zone.name = "ArrivalZone"
	root.add_child(zone)
	var jitter := RandomNumberGenerator.new()
	jitter.seed = 920
	for i in CAR_ROW_X.size():
		parked_car(b, zone, "RowCar%d" % (i + 1), Vector3(CAR_ROW_X[i] + jitter.randf_range(-0.12, 0.12), 0, CAR_ROW_Z + jitter.randf_range(-0.25, 0.25)),
			180.0 + jitter.randf_range(-3.0, 3.0), CAR_ROW_MODELS[i])
	# Autos en fila contra el edificio este (como en el satélite: el centro y el este del patio, no el sur)
	for i in 3:
		parked_car(b, zone, "EastCar%d" % (i + 1), Vector3(41.6 + jitter.randf_range(-0.1, 0.1), 0, 0.5 + 5.5 * i + jitter.randf_range(-0.3, 0.3)),
			90.0 + jitter.randf_range(-3.0, 3.0), CAR_ROW_MODELS[(i + 1) % CAR_ROW_MODELS.size()])
	# Tres autos estacionados contra la hilera de quioscos del sur, junto a la garita (de frente al patio, como la fila del noreste):
	# una camioneta Toyota, un auto negro y un taxi
	for i in 3:
		parked_car(b, zone, "SouthCar%d" % (i + 1), Vector3(SOUTH_ROW_X[i] + jitter.randf_range(-0.12, 0.12), 0, SOUTH_ROW_Z + jitter.randf_range(-0.2, 0.2)),
			jitter.randf_range(-4.0, 4.0), SOUTH_ROW_MODELS[i])
	_kiosk(b, root, "Kiosk", KIOSK_POS, KIOSK_FACING, Color(0.2, 0.45, 0.35), Color(0.72, 0.14, 0.1), "KioskCover", "InteractQuiosco")
	_kiosk(b, root, "Kiosk2", KIOSK2_POS, KIOSK2_FACING, Color(0.14, 0.32, 0.72), Color(0.93, 0.76, 0.14), "KioskCover2", "InteractQuiosco2")
	_anticucho_stand(b, root)
	# Afiche de Lucía directo en la fachada sur, sobre los autos (ya no hay un muro suelto con el afiche)
	b._textured_quad(root, "PosterLucia", "res://assets/posters/POSTER_LUCIA.png", Vector2(2.7, 3.6),
		Vector3(POSTER_X, 3.5, -17.4), 0.0)


## Tráfico VIVO en la avenida (NPC, como en un GTA): se maneja por la derecha, así que la mitad norte (junto al terminal) va hacia el
## OESTE y la mitad sur, hacia el ESTE. Un bucle cerrado con retornos en U fuera de la vista; los autos (buses, taxis, camionetas
## Toyota, combis y sedanes) frenan si hay otro delante o si Nash se les cruza (ver traffic_car.gd) y son sólidos para Nash a pie.
const AVENUE_LANE_WEST_Z := 56.0
const AVENUE_LANE_EAST_Z := 61.0
const AVENUE_END_X := 76.0
## La avenida sube suavemente hacia los dos extremos (como en la foto de referencia): plana hasta |x| = GRADE_START y luego con
## (solo hacia el OESTE; el este es plano) una subida de ~22° (tan = 0.625), como una calle de cerro. Lo que pisa Nash (|x| < 40) es plano; lo demás se ve a lo lejos.
const GRADE_START := 40.0
const GRADE_SLOPE := 0.404
const GRADE_END := 80.0  # donde termina la rampa


static func grade(x: float) -> float:
	return GRADE_SLOPE * maxf(0.0, -x - GRADE_START) if x < 0.0 else 0.0  # solo sube hacia el OESTE; el este es plano


static func _avenue_traffic(b: Node, root: Node3D) -> void:
	var y := 0.04
	var mid := (AVENUE_LANE_WEST_Z + AVENUE_LANE_EAST_Z) / 2.0
	var r := (AVENUE_LANE_EAST_Z - AVENUE_LANE_WEST_Z) / 2.0
	var loop: Array[Vector3] = []
	var x := AVENUE_END_X
	while x >= -AVENUE_END_X:  # carril norte, hacia el oeste
		loop.append(Vector3(x, y + grade(x), AVENUE_LANE_WEST_Z))
		x -= 8.0
	for i in range(1, 8):  # retorno en U del extremo oeste (fuera de la vista)
		var phi := PI * i / 8.0
		loop.append(Vector3(-AVENUE_END_X - r * sin(phi), y + grade(-AVENUE_END_X), mid - r * cos(phi)))
	x = -AVENUE_END_X
	while x <= AVENUE_END_X:  # carril sur, hacia el este
		loop.append(Vector3(x, y + grade(x), AVENUE_LANE_EAST_Z))
		x += 8.0
	for i in range(1, 8):  # retorno en U del extremo este
		var phi := PI * i / 8.0
		loop.append(Vector3(AVENUE_END_X + r * sin(phi), y + grade(AVENUE_END_X), mid + r * cos(phi)))
	var curve := Curve3D.new()
	curve.bake_interval = 0.5
	var n := loop.size()
	var first_handle := Vector3.ZERO
	for i in n:
		var handle := (loop[(i + 1) % n] - loop[(i - 1 + n) % n]) / 6.0
		if i == 0:
			first_handle = handle
		curve.add_point(loop[i], -handle, handle)
	curve.add_point(loop[0], -first_handle, first_handle)
	var path := Path3D.new()
	path.name = "AvenueTraffic"
	path.curve = curve
	root.add_child(path)
	# Tramos donde los autos se ven (la calle de verdad); los retornos en U quedan ocultos
	var shown := AVENUE_END_X - 6.0
	var ranges: Array[Vector2] = [
		Vector2(curve.get_closest_offset(Vector3(shown, y + grade(shown), AVENUE_LANE_WEST_Z)), curve.get_closest_offset(Vector3(-shown, y + grade(-shown), AVENUE_LANE_WEST_Z))),
		Vector2(curve.get_closest_offset(Vector3(-shown, y + grade(-shown), AVENUE_LANE_EAST_Z)), curve.get_closest_offset(Vector3(shown, y + grade(shown), AVENUE_LANE_EAST_Z)))]
	var lane_west_len := ranges[0].y - ranges[0].x
	var east_start := ranges[1].x
	# [inicio (m desde el comienzo del carril), tipo, modelo, velocidad de crucero (m/s), tinte]
	var specs := [
		[ranges[0].x + 0.50 * lane_west_len, "car", "auto_trafico", 10.5, Color(0.55, 0.58, 0.62)],
		[ranges[0].x + 0.12 * lane_west_len, "bus", "", 8.5, Color(1.0, 1.0, 1.0)],
		[ranges[0].x + 0.82 * lane_west_len, "car", "taxi", 11.5, Color(1.0, 1.0, 1.0)],
		[east_start + 0.30 * lane_west_len, "car", "auto_negro", 11.0, Color(1.0, 1.0, 1.0)],
		[east_start + 0.58 * lane_west_len, "car", "auto_trafico", 9.5, Color(0.7, 0.2, 0.18)],
		[east_start + 0.80 * lane_west_len, "car", "combi", 10.0, Color(1.0, 0.9, 0.85)],
	]
	var n_cars := 0
	for spec: Array in specs:
		b._add_traffic_car(path, "AvenueCar%02d" % n_cars, spec[1], spec[4], float(spec[0]), float(spec[3]), false, spec[2], true)
		n_cars += 1
	for traffic_car in path.get_children():
		traffic_car.set("visible_ranges", ranges)


## Quioscos de periódicos (canillitas), uno junto a cada reja del pasaje: cabina con mostrador, toldo, periódicos y la portada con la foto
## de Lucía de frente al patio, bien grande para leerla. Cada uno deja en la raíz su portada (`KioskCover`, `KioskCover2`) y su
## interacción (`InteractQuiosco`, `InteractQuiosco2`, las dos con el diálogo TERM_QUIOSCO; los lee TestSceneAssets).
static func _kiosk(b: Node, root: Node3D, node_name: String, pos: Vector3, facing: Vector2, cabin: Color, awning_color: Color,
		cover_name: String, interact_name: String) -> void:
	var yaw := atan2(facing.x, facing.y)  # el +Z local del quiosco apunta a `facing`
	var kiosk := Node3D.new()
	kiosk.name = node_name
	kiosk.position = pos
	kiosk.rotation.y = yaw
	root.add_child(kiosk)
	# Con textura (tablones, mostrador de madera, techo de calamina) y sólido: la cabina, el mostrador y su base no se atraviesan
	var cabin_box: Node3D = b._box(kiosk, "Cabin", Vector3(2.4, 2.5, 1.6), Vector3(0, 1.25, -0.3), cabin, true, 0.0, 0.8)
	var cabin_mat := tex_mat(b, "kiosk_wood", Vector3(1.0 / 2.0, 1, 1.0 / 2.0), Vector3.ZERO, 0.0, 0.85, true)
	cabin_mat.albedo_color = cabin.lerp(Color.WHITE, 0.55)  # conserva el tinte de cada quiosco
	(cabin_box.get_child(0) as MeshInstance3D).material_override = cabin_mat
	var counter: Node3D = b._box(kiosk, "Counter", Vector3(2.4, 1.1, 0.7), Vector3(0, 0.55, 0.85), Color(0.36, 0.26, 0.16), true, 0.0, 0.6)
	(counter.get_child(0) as MeshInstance3D).material_override = tex_mat(b, "kiosk_counter", Vector3(1.0 / 1.5, 1, 1.0 / 1.5), Vector3.ZERO, 0.0, 0.6, true)
	var top: Node3D = b._box(kiosk, "CounterTop", Vector3(2.5, 0.08, 0.8), Vector3(0, 1.1, 0.85), Color(0.36, 0.26, 0.16), false, 0.0, 0.6)
	(top.get_child(0) as MeshInstance3D).material_override = tex_mat(b, "kiosk_counter", Vector3(1.0 / 1.5, 1, 1.0 / 1.5), Vector3.ZERO, 0.0, 0.6, true)
	var awning: Node3D = b._box(kiosk, "Awning", Vector3(3.0, 0.1, 1.5), Vector3(0, 2.55, 0.55), awning_color, false, 0.0, 0.8)
	awning.rotation_degrees.x = 10.0
	(awning.get_child(0) as MeshInstance3D).material_override = tex_mat(b, "kiosk_roof", Vector3(1.0 / 2.0, 1, 1.0 / 2.0), Vector3.ZERO, 0.0, 0.7, true)
	# Periódicos sobre el mostrador
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 31 + int(absf(pos.x))
	for i in 7:
		var color := Color(0.82, 0.8, 0.74).lerp(Color(0.6, 0.62, 0.7), rnd.randf())
		var paper: Node3D = b._box(kiosk, "Paper%d" % i, Vector3(0.3, 0.02, 0.4), Vector3(-0.9 + 0.3 * i, 1.16, 0.82 + rnd.randf_range(-0.08, 0.08)), color, false, 0.15)
		paper.rotation.y = rnd.randf_range(-0.3, 0.3)
	b._box(kiosk, "Strip", Vector3(2.2, 0.06, 0.06), Vector3(0, 2.4, 1.15), Color(1.0, 0.85, 0.5), false, 2.5)
	b._lamp(kiosk, "KioskLamp", Vector3(0, 2.1, 1.5), 1.1, 7.0, Color(1.0, 0.82, 0.55), false)
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	# La portada (de frente, a la altura de la vista, iluminada) y el punto desde donde se puede mirar
	var cover: MeshInstance3D = b._textured_quad(root, cover_name, "res://assets/newspapers/FRONT_KIOSCO.png", Vector2(1.15, 1.53),
		pos + Vector3(0, 1.8, 0) + fwd * 0.56, yaw)
	var cover_mat := cover.material_override as StandardMaterial3D
	if cover_mat != null:
		cover_mat.emission_enabled = true
		cover_mat.emission_texture = cover_mat.albedo_texture
		cover_mat.emission_energy_multiplier = 0.55
	b._interactable(root, interact_name, "TERM_QUIOSCO", pos + Vector3(0, 1.5, 0) + fwd * 2.0, Vector3(3, 3, 4), "Mirar")


## Puesto de la anticuchera, como en la ilustración: una parrilla de fierro sobre cuatro patas con las brasas encendidas y los palitos
## de anticucho (cada uno con sus tres trozos), dos canastas con anticuchos y papas, el letrero colgado al frente y, encima, una carpita
## amarilla para la lluvia. Ella se para detrás (build_scenes.gd). Solo la tapa de la mesa tiene colisión.
static func _anticucho_stand(b: Node, root: Node3D) -> void:
	var stand := Node3D.new()
	stand.name = "AnticuchoStandGroup"
	stand.position = ANTICUCHO_POS
	root.add_child(stand)
	var iron := Color(0.09, 0.09, 0.1)
	# Mesa: patas, travesaños y la tapa (lo único sólido)
	for lx in [-0.95, 0.95]:
		for lz in [-0.38, 0.38]:
			b._box(stand, "Leg", Vector3(0.05, 0.88, 0.05), Vector3(lx, 0.44, lz), iron, false, 0.0, 0.6)
	for lz in [-0.38, 0.38]:
		b._box(stand, "Brace", Vector3(1.9, 0.03, 0.03), Vector3(0, 0.3, lz), iron, false, 0.0, 0.6)
	b._box(stand, "AnticuchoStand", Vector3(2.0, 0.1, 0.84), Vector3(0, 0.9, 0), Color(0.16, 0.12, 0.09), true, 0.0, 0.7)
	# Parrilla (a la izquierda): caja de fierro, brasas y la rejilla
	b._box(stand, "Grill", Vector3(1.2, 0.14, 0.7), Vector3(-0.35, 1.02, 0), iron, false, 0.0, 0.5)
	b._box(stand, "AnticuchoGlow", Vector3(1.08, 0.02, 0.58), Vector3(-0.35, 1.095, 0), Color(1.0, 0.42, 0.08), false, 2.2)
	for i in 6:
		b._box(stand, "GrillBar", Vector3(0.02, 0.02, 0.7), Vector3(-0.85 + i * 0.1, 1.11, 0), iron, false, 0.0, 0.5)
	# Palitos de anticucho: tres trozos de corazón cada uno
	for i in 8:
		var x := -0.8 + i * 0.1
		b._box(stand, "Stick", Vector3(0.012, 0.012, 0.56), Vector3(x, 1.135, 0), Color(0.75, 0.62, 0.4), false, 0.0, 0.8)
		for k in 3:
			b._box(stand, "Meat", Vector3(0.07, 0.05, 0.075), Vector3(x, 1.16, -0.16 + k * 0.16), Color(0.36, 0.16, 0.07), false, 0.15, 0.7)
	# Canastas con anticuchos y papas (a la derecha de la mesa)
	b._box(stand, "BasketPlank", Vector3(0.62, 0.03, 0.6), Vector3(0.66, 0.96, 0.0), Color(0.3, 0.2, 0.12), false, 0.0, 0.8)
	for bx in [0.5, 0.82]:
		cyl(b, stand, "Basket", 0.15, 0.09, Vector3(bx, 1.03, 0.0), Color(0.55, 0.34, 0.14))
		for j in 4:
			b._box(stand, "BasketMeat", Vector3(0.05, 0.04, 0.05), Vector3(bx - 0.06 + (j % 2) * 0.1, 1.1, -0.05 + (j / 2) * 0.1), Color(0.4, 0.18, 0.08) if bx < 0.6 else Color(0.85, 0.7, 0.3), false, 0.1)
	# Letrero de madera colgado al frente
	b._box(stand, "SignBoard", Vector3(1.0, 0.34, 0.04), Vector3(0.45, 0.58, 0.46), Color(0.72, 0.55, 0.34), false, 0.1, 0.8)
	b._label3d(stand, "SignText", "ANTICUCHOS", Vector3(0.45, 0.58, 0.49), 15, Color(0.18, 0.1, 0.05))
	# Carpita amarilla para la lluvia: cuatro palos y un techo inclinado hacia el frente (el patio)
	for px in [-1.2, 1.2]:
		for pz in [-1.5, 0.85]:
			b._box(stand, "TentPole", Vector3(0.05, 2.4, 0.05), Vector3(px, 1.2, pz), Color(0.25, 0.25, 0.27), true, 0.0, 0.6)
	var roof: Node3D = b._box(stand, "TentRoof", Vector3(2.8, 0.06, 2.7), Vector3(0, 2.42, -0.32), Color(0.95, 0.75, 0.1), false, 0.35, 0.8)
	roof.rotation_degrees.x = 7.0
	b._box(stand, "TentValance", Vector3(2.8, 0.22, 0.04), Vector3(0, 2.2, 1.0), Color(0.82, 0.62, 0.08), false, 0.25, 0.8)
	b._lamp(stand, "AnticuchoLamp", Vector3(0, 1.9, 0.5), 0.9, 6.0, Color(1.0, 0.5, 0.15), false)


## Poca gente a las 9:20 p.m. (el joven y la señorita, de Meshy/Mixamo, con la ropa de distintos colores): en el patio y por las
## veredas de la avenida. Caminan por rutas fijas y a veces se detienen a mirar el celular o alrededor; sin colisión.
## Rutas: puntos (x, z) sobre el piso, evitando buses, puestos, quiosco, carpa y postes. variante 0 = ropa original.
static func _people(b: Node, root: Node3D) -> void:
	var people := Node3D.new()
	people.name = "People"
	root.add_child(people)
	var phone := [&"phone", &"idle"]
	var look := [&"idle"]  # sin "look" (Nervously Look Around): cruzaba los brazos de forma rara
	# Patio
	b._walker(people, "Joven1", "npc_joven", _flat([[20, 16], [16, 2], [24, -10]]), 0, 0.2, phone)
	b._walker(people, "Senorita1", "npc_senorita", _flat([[-20, -2], [-10, -8], [2, -2]]), 0, 0.5, look)
	b._walker(people, "Joven2", "npc_joven", _flat([[32, 8], [27, 18], [35, -2]]), 1, 0.7, phone)
	b._walker(people, "Senorita2", "npc_senorita", _flat([[-8, -2.5], [6, -4.5], [12, -9.5]]), 1, 0.1, look)
	b._walker(people, "Joven3", "npc_joven", _flat([[2, -6.5], [2, 5.5]]), 2, 0.4, phone)
	# Noroeste: los pasajeros a los que llaman los cobradores, delante de los buses (casi no caminan: esperan, miran el celular o alrededor)
	for p: Array in [
			["Pasajero1", "npc_joven", [[-11.5, -4.7], [-10.6, -3.9]], 1, 0.0, phone],
			["Pasajera1", "npc_senorita", [[-12.0, 1.1], [-10.8, 1.7]], 2, 0.5, look],
			["Pasajero2", "npc_joven", [[-11.4, 4.9], [-10.2, 5.7]], 0, 0.3, phone],
			["Pasajera2", "npc_senorita", [[-16.5, -1.1], [-15.6, -0.3]], 0, 0.8, look]]:
		var waiting: Node3D = b._walker(people, p[0], p[1], _flat(p[2]), p[3], p[4], p[5], 1.2)
		waiting.set("pause_chance", 0.95)
		waiting.set("pause_seconds", Vector2(6.0, 12.0))
	# Avenida: veredas norte (z = 44.5) y sur (z = 73.5)
	b._walker(people, "AvenidaSenorita", "npc_senorita", _flat([[-8, 44.4], [40, 44.4]]), 2, 0.3, look)
	b._walker(people, "AvenidaJoven1", "npc_joven", _flat([[-40, 74.4], [-14, 74.4]]), 0, 0.6, phone)
	b._walker(people, "AvenidaSenorita2", "npc_senorita", _flat([[10, 74.4], [40, 74.4]]), 0, 0.8, look)
	b._walker(people, "CalleJoven", "npc_joven", _flat([[-26.5, 92], [-26.5, 126]]), 2, 0.2, phone)
	b._walker(people, "CalleSenorita", "npc_senorita", _flat([[-13.5, 128], [-13.5, 96]]), 1, 0.6, look)
	b._walker(people, "AvenidaJoven2", "npc_joven", _flat([[-40, 44.4], [-36, 44.4]]), 1, 0.5, phone)


static func _flat(points: Array) -> Array:
	var out: Array = []
	for p in points:
		out.append(Vector3(p[0], 0.0, p[1]))
	return out


static func _wires(b: Node, root: Node3D) -> void:
	var wires := Node3D.new()
	wires.name = "Wires"
	root.add_child(wires)
	var poles: Array[Vector3] = [Vector3(-44, 9.5, 73.4), Vector3(-70, 9.5, 73.4), Vector3(16, 9.5, 73.4), Vector3(44, 9.5, 73.4)]
	for i in range(poles.size() - 1):
		if absf(poles[i].x - poles[i + 1].x) < 90.0:
			for dz in [-0.7, 0.0, 0.7]:
				cable(b, wires, poles[i] + Vector3(0, -0.6, dz), poles[i + 1] + Vector3(0, -0.6, dz), 0.9)
	# Cables cruzando la avenida y el patio entre los edificios
	cable(b, wires, Vector3(-44, 9.0, 73.4), Vector3(-40, 11.0, 44.0), 1.2)
	cable(b, wires, Vector3(16, 9.0, 73.4), Vector3(12, 10.0, 44.0), 1.2)
	cable(b, wires, Vector3(-34, 9.0, -12.5), Vector3(52, 9.0, -12.5), 2.6)
	cable(b, wires, Vector3(-34, 8.8, 23.5), Vector3(52, 8.8, 23.5), 3.0)
	cable(b, wires, Vector3(-15, 8.4, -17.5), Vector3(-15, 8.4, 35), 2.4)
	cable(b, wires, Vector3(18, 8.4, -17.5), Vector3(18, 8.4, 35), 2.4)


static func _lights(b: Node, root: Node3D) -> void:
	# Luz pública del patio: un poste de alumbrado en cada esquina, con el brazo y la luminaria de sodio hacia el centro y los
	# cables atados a su cima (sin sombras: presupuesto para GPU integrada). [x, z] de la base, a ~1.5 m de los muros.
	var corners: Array = [[-28.4, -16.0], [43.2, -16.0], [-28.4, 33.4], [43.2, 33.4]]
	var center := Vector2(7.5, 8.75)
	var tops: Array[Vector3] = []
	for i in corners.size():
		var c: Array = corners[i]
		var base := Vector3(c[0], 0.0, c[1])
		street_pole(b, root, "StreetPole%d" % (i + 1), base, center - Vector2(base.x, base.z), 38.0, 14.0, 50.0)  # patio: más luz
		tops.append(Vector3(base.x, POLE_HEIGHT - 0.25, base.z))
	var wires := root.get_node_or_null("Wires") as Node3D
	if wires != null:  # los cables del patio ahora se atan a los postes (anillo en la cima)
		for edge: Array in [[0, 1], [1, 3], [3, 2], [2, 0]]:  # NO-NE, NE-SE, SE-SO, SO-NO
			cable(b, wires, tops[edge[0]], tops[edge[1]], 2.0)


const POLE_HEIGHT := 8.8
const POLE_ARM := 2.5


## Poste de alumbrado: fuste, base de concreto, brazo hacia `toward` (plano XZ), luminaria de sodio con foco, luz y halo.
## `pool_energy`/`fill_energy`/`fill_range`: la avenida y el pasaje van tenues (pueblo andino de noche); el patio del terminal, donde camina
## Nash, lleva más luz (con la tenue quedaba negro entre poste y poste).
static func street_pole(b: Node, parent: Node, node_name: String, base: Vector3, toward: Vector2, pool_energy := 24.0,
		fill_energy := 6.0, fill_range := 36.0) -> void:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = base
	pivot.rotation.y = atan2(-toward.y, toward.x)  # +X local apunta hacia `toward`
	parent.add_child(pivot)
	var metal := Color(0.2, 0.2, 0.21)
	b._box(pivot, "Base", Vector3(0.7, 0.9, 0.7), Vector3(0, 0.45, 0), Color(0.34, 0.33, 0.31), true, 0.0, 0.95)
	b._box(pivot, "Shaft", Vector3(0.24, POLE_HEIGHT, 0.24), Vector3(0, POLE_HEIGHT / 2.0, 0), metal, true, 0.0, 0.7)
	b._box(pivot, "Arm", Vector3(POLE_ARM, 0.12, 0.12), Vector3(POLE_ARM / 2.0, POLE_HEIGHT - 0.35, 0), metal, false, 0.0, 0.7)
	var brace: Node3D = b._box(pivot, "Brace", Vector3(1.5, 0.08, 0.08), Vector3(0.6, POLE_HEIGHT - 0.95, 0), metal, false, 0.0, 0.7)
	brace.rotation_degrees.z = 35.0
	b._box(pivot, "Head", Vector3(1.0, 0.16, 0.38), Vector3(POLE_ARM, POLE_HEIGHT - 0.4, 0), Color(0.09, 0.09, 0.1), false, 0.0, 0.6)
	b._box(pivot, "Bulb", Vector3(0.7, 0.05, 0.26), Vector3(POLE_ARM, POLE_HEIGHT - 0.5, 0), Color(1.0, 0.8, 0.5), false, 3.0)
	var lamp_pos := Vector3(POLE_ARM, POLE_HEIGHT - 0.6, 0)
	# Luminaria de calle real: un cono ancho hacia el piso (charco de luz con borde suave que cae con la distancia, sin punto quemado
	# bajo el poste) y un relleno tenue para que las fachadas y los buses reciban algo de luz.
	var pool := SpotLight3D.new()
	pool.name = "Light"
	pool.position = lamp_pos
	pool.basis = Basis.looking_at(Vector3(0.34, -0.94, 0.0), Vector3.BACK)  # hacia abajo y un poco hacia donde apunta el brazo (el patio)
	pool.light_color = SODIUM
	pool.light_energy = pool_energy  # antes 55 en todos: todo quedaba como de día
	pool.spot_range = 48.0 + (pool_energy - 24.0) * 0.6
	pool.spot_angle = 75.0
	pool.spot_angle_attenuation = 1.5
	pool.spot_attenuation = 1.1
	pool.shadow_enabled = false
	pivot.add_child(pool)
	var fill := OmniLight3D.new()
	fill.name = "Fill"
	fill.position = lamp_pos
	fill.light_color = SODIUM
	fill.light_energy = fill_energy
	fill.omni_range = fill_range
	fill.omni_attenuation = 1.0
	fill.shadow_enabled = false
	pivot.add_child(fill)
	b._glow(pivot, "Halo", lamp_pos, 3.6, Color(1.0, 0.72, 0.3, 0.7))