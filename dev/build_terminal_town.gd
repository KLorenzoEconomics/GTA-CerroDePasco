extends RefCounted
## El Terminal Terrestre de Cerro de Pasco, armado con blockout y texturas recortadas de las fotos de reference/terminal/
## (Tools/make_terminal_textures.py -> assets/terminal/). Lo llama dev/build_scenes.gd (`b` es ese constructor con sus helpers).
##
## Orientación: norte = -Z, este = +X. El patio mide 90 x 70 m (x -45..45, z -35..35) y lo rodean edificios de dos pisos de
## paredes crema, barandas rojas y techo de calamina roja. Al norte, el pasaje (jirón Amazonas) con la línea de carpas amarillas;
## al sur, el arco azul de salida (x = -20) y, afuera, la avenida de doble vía con su baranda al centro, la botica de la
## esquina y el hotel de enfrente. Los rótulos de comercios son ficticios.

const TEX := "res://assets/terminal/"
const H2 := 7.5  # altura de los edificios de dos pisos
const ARCH_X := -20.0
const AVENUE_Z0 := 43.0  # fachada sur del terminal / vereda
const MEDIAN_Z := 58.5  # baranda central de la avenida
const FAR_Z := 75.0  # fachada de enfrente

const CREAM := Color(0.62, 0.55, 0.42)
const RED_ROOF := Color(0.42, 0.1, 0.07)
const BLUE_METAL := Color(0.08, 0.2, 0.62)


# ----------------------------------------------------------------------
# Materiales y piezas sueltas
# ----------------------------------------------------------------------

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
		m.emission_energy_multiplier = glow
	b._mats[key] = m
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
	b._box(root, "Lower", Vector3(3.0, 1.6, 11.5), Vector3(0, 1.1, 0), Color(0.07, 0.34, 0.17), false, 0.0, 0.5)
	b._box(root, "Upper", Vector3(3.0, 1.5, 11.5), Vector3(0, 2.65, 0), Color(0.82, 0.84, 0.82), false, 0.0, 0.5)
	b._box(root, "Windows", Vector3(3.04, 0.8, 10.2), Vector3(0, 2.45, 0), Color(0.05, 0.07, 0.09), false, 0.0, 0.2)
	b._box(root, "Windshield", Vector3(2.6, 1.0, 0.06), Vector3(0, 2.4, -5.76), Color(0.05, 0.07, 0.09), false, 0.0, 0.2)
	for z in [-3.6, 3.6]:
		for x in [-1.5, 1.5]:
			var wheel := cyl(b, root, "Wheel", 0.5, 0.3, Vector3(x, 0.5, z), Color(0.02, 0.02, 0.02))
			wheel.rotation_degrees.z = 90.0
	for side in [-1.0, 1.0]:
		var l: Label3D = b._label3d(root, "Sign", label, Vector3(1.53 * side, 1.15, 0), 36, Color(0.95, 0.95, 0.9), PI / 2.0 * side)
		l.pixel_size = 0.008
	b._box(root, "InteriorGlow", Vector3(2.2, 0.15, 6.0), Vector3(0, 3.05, 0), Color(1.0, 0.92, 0.7), false, 1.2)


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
	b._box(root, "Body", Vector3(1.95, 1.9, 4.9), Vector3(0, 1.05, 0), Color(0.82, 0.84, 0.86), false, 0.0, 0.4)
	b._box(root, "Windows", Vector3(1.97, 0.6, 3.6), Vector3(0, 1.45, 0.3), Color(0.05, 0.07, 0.09), false, 0.0, 0.2)
	b._box(root, "Stripe", Vector3(1.97, 0.18, 4.92), Vector3(0, 0.45, 0), Color(0.75, 0.1, 0.08), false, 0.0, 0.5)
	for z in [-1.5, 1.6]:
		for x in [-0.95, 0.95]:
			var wheel := cyl(b, root, "Wheel", 0.34, 0.22, Vector3(x, 0.34, z), Color(0.02, 0.02, 0.02))
			wheel.rotation_degrees.z = 90.0


static func small_car(b: Node, parent: Node, node_name: String, pos: Vector3, yaw_deg: float, color: Color) -> void:
	var root := StaticBody3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.7, 1.4, 4.0)
	cs.shape = shape
	cs.position.y = 0.8
	root.add_child(cs)
	parent.add_child(root)
	b._box(root, "Body", Vector3(1.7, 0.7, 4.0), Vector3(0, 0.6, 0), color, false, 0.0, 0.3)
	b._box(root, "Cabin", Vector3(1.5, 0.6, 2.1), Vector3(0, 1.2, 0.1), color.darkened(0.15), false, 0.0, 0.3)
	b._box(root, "Glass", Vector3(1.52, 0.4, 1.9), Vector3(0, 1.22, 0.1), Color(0.05, 0.07, 0.09), false, 0.0, 0.1)
	for z in [-1.2, 1.3]:
		for x in [-0.82, 0.82]:
			var wheel := cyl(b, root, "Wheel", 0.3, 0.2, Vector3(x, 0.3, z), Color(0.02, 0.02, 0.02))
			wheel.rotation_degrees.z = 90.0


## Triciclo de carga (moto-carguero de tres ruedas).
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
	b._box(t, "Body", Vector3(1.9, 0.9, 4.4), Vector3(0, 0.75, 0), Color(0.92, 0.92, 0.94), false, 0.0, 0.35)
	b._box(t, "Cabin", Vector3(1.7, 0.8, 2.6), Vector3(0, 1.55, 0.35), Color(0.85, 0.88, 0.9), false, 0.0, 0.35)
	b._box(t, "Glass", Vector3(1.72, 0.45, 2.4), Vector3(0, 1.6, 0.35), Color(0.05, 0.07, 0.09), false, 0.0, 0.1)
	b._box(t, "Sign", Vector3(0.7, 0.25, 0.3), Vector3(0, 2.1, 0.3), Color(1.0, 0.85, 0.2), false, 1.2)
	for z in [-1.4, 1.5]:
		for x in [-0.95, 0.95]:
			var wheel := cyl(b, t, "Wheel", 0.32, 0.22, Vector3(x, 0.32, z), Color(0.02, 0.02, 0.02))
			wheel.rotation_degrees.z = 90.0
	for x in [-0.65, 0.65]:
		b._box(t, "Headlight%d" % int(x * 10), Vector3(0.3, 0.16, 0.06), Vector3(x, 0.85, -2.21), Color(1.0, 0.95, 0.8), false, 2.0)
	var label: Label3D = b._label3d(t, "TaxiLabel", "TAXI", Vector3(0, 2.7, 0.3), 50, Color(1.0, 0.85, 0.2))
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y  # se lee desde cualquier lado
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
	_avenue(b, root, rnd)
	_backdrop(b, root, rnd)
	_north_passage(b, root)
	_patio_props(b, root)
	_wires(b, root)
	_lights(b, root)
	# Límites invisibles del área jugable
	b._wall(root, "WallN", Vector3(30, 8, 1), Vector3(-1, 4, -74.5))
	b._wall(root, "WallS", Vector3(60, 8, 1), Vector3(-20, 4, 112))
	b._wall(root, "WallE", Vector3(1, 8, 200), Vector3(88, 4, 20))
	b._wall(root, "WallW", Vector3(1, 8, 200), Vector3(-88, 4, 20))


static func _ground(b: Node, root: Node3D) -> void:
	b._box(root, "Ground", Vector3(220, 0.4, 230), Vector3(0, -0.2, 20), Color(0.07, 0.09, 0.11), true, 0.0, 0.25)
	# Patio: concreto mojado, irregular (la textura sale de la foto)
	var patio: Node3D = b._box(root, "Patio", Vector3(90, 0.06, 70), Vector3(0, 0.02, 0), Color.WHITE, false, 0.0, 0.2)
	(patio.get_child(0) as MeshInstance3D).material_override = tex_mat(b, "concrete_wet", Vector3(1.0 / 18.0, 1, 1.0 / 6.6), Vector3.ZERO, 0.0, 0.22, true)
	# Parches más oscuros (charcos) para que se vea mojado
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 77
	for i in 9:
		var puddle := CylinderMesh.new()
		puddle.top_radius = 1.0
		puddle.bottom_radius = 1.0
		puddle.height = 0.02
		puddle.radial_segments = 20
		var mi: MeshInstance3D = b._mesh_node(puddle, Color(0.16, 0.2, 0.26), 0.0, 0.03)
		mi.name = "Puddle%d" % i
		mi.position = Vector3(rnd.randf_range(-36, 36), 0.055, rnd.randf_range(-26, 28))
		mi.scale = Vector3(rnd.randf_range(1.0, 2.6), 1.0, rnd.randf_range(0.7, 1.6))
		mi.rotation.y = rnd.randf() * PI
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


static func _perimeter(b: Node, root: Node3D) -> void:
	var ring := Node3D.new()
	ring.name = "Buildings"
	root.add_child(ring)
	# Oeste y este: cierran el patio de punta a punta
	building(b, ring, "WestBuilding", Vector3(8, H2, 86), Vector2(-49, 0), ["+x"])
	building(b, ring, "EastBuilding", Vector3(8, H2, 86), Vector2(49, 0), ["-x"])
	# Norte, con el pasaje (jirón Amazonas) entre x = -6 y 4
	building(b, ring, "NorthWest", Vector3(42, H2, 8), Vector2(-27, -39), ["+z"])
	building(b, ring, "NorthEast", Vector3(44, H2, 8), Vector2(26, -39), ["+z"])
	# Sur, con el arco entre x = -24 y -16: la fachada da al patio y también a la avenida
	building(b, ring, "SouthWest", Vector3(21, H2, 8), Vector2(-34.5, 39), ["-z", "+z"])
	building(b, ring, "SouthEast", Vector3(61, H2, 8), Vector2(14.5, 39), ["-z", "+z"])
	# Boletería, pegada al muro suroeste
	var ticket: Node3D = b._box(root, "TicketOffice", Vector3(5, 3.2, 3), Vector3(-41, 1.6, 31), Color(0.7, 0.62, 0.45), true, 0.0, 0.9)
	b._box(ticket, "Roof", Vector3(5.6, 0.2, 3.6), Vector3(0, 1.7, 0), RED_ROOF, false, 0.0, 0.6)
	b._box(ticket, "Window", Vector3(2.4, 1.0, 0.06), Vector3(0, 0.2, 1.52), Color(1.0, 0.85, 0.5), false, 1.5)
	b._label3d(ticket, "Label", "BOLETERÍA", Vector3(0, 1.1, 1.55), 40, Color(0.1, 0.1, 0.1))
	# Rótulo de la agencia de buses (ficticia) sobre el edificio sur
	b._label3d(root, "AgencySign", "AGENCIA LOS ANDES", Vector3(24, 5.2, 34.9), 70, Color(1.0, 0.95, 0.7), PI)
	b._label3d(root, "AgencySign2", "TRANSPORTES SELVA ALTA", Vector3(-8, 5.2, 34.9), 55, Color(0.8, 0.95, 1.0), PI)
	b._label3d(root, "EastSign", "TURISMO ANDINO", Vector3(44.9, 5.2, 12), 70, Color(1.0, 0.95, 0.7), -PI / 2.0)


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
	b._lamp(arch, "ArchLamp", Vector3(0, 6.2, -3.0), 2.4, 16.0)
	# Puestos de toldo azul y amarillo con cajas de plástico, a los costados del arco, por la parte de la avenida
	_stall(b, root, "StallW", Vector3(-26.9, 0, 46.2), Color(0.1, 0.18, 0.62))
	_stall(b, root, "StallE", Vector3(-12.6, 0, 46.2), Color(0.92, 0.72, 0.15))
	# Garita amarilla con techo rojo, a un costado del arco por el lado del patio
	var booth: Node3D = b._box(root, "GuardBooth", Vector3(3.2, 3.0, 3.0), Vector3(-13.8, 1.5, 33.0), Color(0.82, 0.7, 0.2), true, 0.0, 0.8)
	b._box(booth, "Roof", Vector3(3.8, 0.2, 3.6), Vector3(0, 1.6, 0), RED_ROOF, false, 0.0, 0.6)
	b._box(booth, "Window", Vector3(1.4, 1.2, 0.06), Vector3(0, 0.3, 1.52), Color(1.0, 0.85, 0.5), false, 1.2)


static func _stall(b: Node, root: Node3D, node_name: String, pos: Vector3, awning: Color) -> void:
	var s := Node3D.new()
	s.name = node_name
	s.position = pos
	root.add_child(s)
	b._box(s, "Cloth", Vector3(3.0, 2.2, 2.2), Vector3(0, 1.1, -0.2), Color(0.88, 0.7, 0.18), true, 0.0, 0.9)
	var top: Node3D = b._box(s, "Awning", Vector3(3.6, 0.1, 2.8), Vector3(0, 2.45, 0.1), awning, false, 0.0, 0.8)
	top.rotation_degrees.x = -9.0
	for i in 4:
		var color := Color(0.88, 0.88, 0.9) if i % 2 == 0 else Color(0.75, 0.15, 0.12)
		b._box(s, "Crate%d" % i, Vector3(0.7, 0.45, 0.5), Vector3(-1.0 + 0.7 * i, 0.3, 1.2), color, false)
		if i < 3:
			b._box(s, "CrateTop%d" % i, Vector3(0.7, 0.45, 0.5), Vector3(-0.65 + 0.7 * i, 0.75, 1.2), color.darkened(0.1), false)
	b._box(s, "Glow", Vector3(1.2, 0.1, 0.1), Vector3(0, 2.2, 0.9), Color(1.0, 0.85, 0.5), false, 2.5)


static func _avenue(b: Node, root: Node3D, rnd: RandomNumberGenerator) -> void:
	var asphalt := Color(0.05, 0.065, 0.08)
	b._box(root, "Avenue", Vector3(200, 0.08, 29), Vector3(0, 0.0, 59.0), asphalt, false, 0.0, 0.2)
	# Calle que sube por el arco (la de la llegada del auto negro)
	b._box(root, "AccessRoad", Vector3(12, 0.1, 80), Vector3(ARCH_X, 0.0, 112.0), asphalt, false, 0.0, 0.2)
	b._box(root, "ArchApron", Vector3(10, 0.1, 8), Vector3(ARCH_X, 0.03, 39), asphalt, false, 0.0, 0.2)
	# Veredas
	var walk := Color(0.2, 0.21, 0.22)
	b._box(root, "SidewalkN", Vector3(200, 0.07, 3.0), Vector3(0, 0.0, 44.5), walk, false, 0.0, 0.4)
	b._box(root, "SidewalkS", Vector3(200, 0.07, 3.0), Vector3(0, 0.0, 73.5), walk, false, 0.0, 0.4)
	# Baranda metálica al centro de la avenida (doble vía), con un hueco frente a la calle de acceso
	for seg in [Vector2(-88, -28), Vector2(-12, 88)]:
		var len: float = seg.y - seg.x
		var cx: float = (seg.x + seg.y) / 2.0
		b._box(root, "MedianRail", Vector3(len, 0.08, 0.1), Vector3(cx, 0.95, MEDIAN_Z), Color(0.35, 0.37, 0.4), true, 0.0, 0.4)
		b._box(root, "MedianRailLow", Vector3(len, 0.08, 0.1), Vector3(cx, 0.45, MEDIAN_Z), Color(0.35, 0.37, 0.4), false, 0.0, 0.4)
		var x: float = seg.x + 1.0
		while x < seg.y:
			b._box(root, "MedianPost", Vector3(0.1, 1.0, 0.1), Vector3(x, 0.5, MEDIAN_Z), Color(0.35, 0.37, 0.4), false, 0.0, 0.4)
			x += 4.0
	# Autos estacionados y combis
	small_car(b, root, "ParkedCar1", Vector3(-6, 0, 49.0), 90, Color(0.8, 0.8, 0.82))
	small_car(b, root, "ParkedCar2", Vector3(8, 0, 49.0), 90, Color(0.55, 0.1, 0.1))
	small_car(b, root, "ParkedCar3", Vector3(21, 0, 49.0), 90, Color(0.1, 0.12, 0.16))
	small_car(b, root, "ParkedCar4", Vector3(-48, 0, 49.0), 90, Color(0.75, 0.76, 0.78))
	small_car(b, root, "ParkedCar5", Vector3(-40, 0, 69.5), 90, Color(0.1, 0.1, 0.13))
	small_car(b, root, "ParkedCar6", Vector3(-12, 0, 69.5), 90, Color(0.8, 0.8, 0.82))
	small_car(b, root, "ParkedCar7", Vector3(30, 0, 69.5), 90, Color(0.5, 0.5, 0.55))
	combi(b, root, "Combi1", Vector3(-16, 0, 52.5), 90)
	combi(b, root, "Combi2", Vector3(36, 0, 49.0), 90)
	# Enfrente: el hotel de ladrillo con fachada de vidrio, la botica de la esquina y el resto de la cuadra
	var hotel := building(b, root, "Hotel", Vector3(31, 21, 13), Vector2(-42.5, 82), ["-z"], "facade_hotel", 24.0, false, Color(0.4, 0.14, 0.1), 0.35)
	var glass: Node3D = b._box(hotel, "GlassFront", Vector3(12, 12, 0.1), Vector3(-6, 3.5, -6.58), Color(0.12, 0.2, 0.3), false, 0.5, 0.05)
	glass.rotation_degrees.y = 0.0
	b._label3d(root, "HotelSign", "HOTEL CERRO REAL", Vector3(-42.5, 4.4, FAR_Z + 0.4), 70, Color(1.0, 0.95, 0.85), PI)
	var farma: Node3D = b._box(root, "Pharmacy", Vector3(32, 11, 13), Vector3(3, 5.5, 81.5), Color(0.9, 0.78, 0.15), true, 0.0, 0.8)
	b._box(farma, "Storefront", Vector3(22, 3.2, 0.1), Vector3(-3, -1.8, -6.55), Color(0.92, 0.98, 0.9), false, 0.9)
	b._box(farma, "Fascia", Vector3(30, 1.4, 0.2), Vector3(0, 0.6, -6.6), Color(0.2, 0.62, 0.3), false, 0.5)
	b._label3d(farma, "Label", "BOTICA SALUD ANDINA", Vector3(0, 0.6, -6.75), 90, Color.WHITE, PI)
	b._box(farma, "Roof", Vector3(32.8, 0.25, 13.8), Vector3(0, 5.6, 0), Color(0.15, 0.15, 0.16), false)
	building(b, root, "FarBlock1", Vector3(31, 13, 12), Vector2(34.5, 81), ["-z"], "facade_brick", 40.0, false, Color(0.35, 0.18, 0.12))
	building(b, root, "FarBlock2", Vector3(38, 15, 12), Vector2(69, 81), ["-z"], "facade_tall", 20.0, false, Color(0.4, 0.4, 0.4))
	building(b, root, "FarBlock3", Vector3(30, 14, 12), Vector2(-75, 81), ["-z"], "facade_brick", 40.0, false, Color(0.35, 0.18, 0.12))
	# Casas a los lados de la calle de acceso
	building(b, root, "StreetW", Vector3(14, 11, 50), Vector2(-34, 112), ["+x"], "facade_brick", 40.0, false, Color(0.35, 0.18, 0.12))
	building(b, root, "StreetE", Vector3(14, 12, 50), Vector2(-6, 112), ["-x"], "facade_tall", 20.0, false, Color(0.4, 0.4, 0.4))
	# Faroles y postes de la avenida
	for x in [-62.0, -34.0, -6.0, 22.0, 50.0]:
		b._lamp(root, "AvenueLamp%d" % int(x), Vector3(x, 6.5, 45.4), 2.2, 20.0)
		b._glow(root, "AvenueHalo%d" % int(x), Vector3(x, 6.5, 45.4), 3.0, Color(1.0, 0.6, 0.25, 0.7))
	for x in [-70.0, -44.0, 16.0, 44.0]:
		pole(b, root, Vector3(x, 0, 73.4), 9.5)


## Edificios de 4 a 6 pisos detrás de los dos pisos del perímetro: ladrillo, fierros, tanques y antenas.
static func _backdrop(b: Node, root: Node3D, rnd: RandomNumberGenerator) -> void:
	var back := Node3D.new()
	back.name = "Backdrop"
	root.add_child(back)
	var textures := ["facade_brick", "facade_tall", "facade_brick", "facade_hotel"]
	var n := 0
	# Norte: de lado a lado, salvo el pasaje
	var x := -66.0
	while x < 66.0:
		var w := rnd.randf_range(9.0, 16.0)
		if x + w > -7.0 and x < 5.0:
			x = 5.0
			continue
		_back_block(b, back, rnd, "BackN%d" % n, Vector2(x + w / 2.0, -52.0), w, "+z", textures[n % textures.size()])
		x += w + rnd.randf_range(0.0, 1.5)
		n += 1
	# Oeste y este
	for side in [-1.0, 1.0]:
		var z := -46.0
		while z < 36.0:
			var w := rnd.randf_range(9.0, 15.0)
			_back_block(b, back, rnd, "BackSide%d" % n, Vector2(side * 63.0, z + w / 2.0), w, "-x" if side < 0.0 else "+x", textures[n % textures.size()])
			z += w + rnd.randf_range(0.0, 1.5)
			n += 1


static func _back_block(b: Node, parent: Node, rnd: RandomNumberGenerator, node_name: String, center: Vector2, width: float,
		face: String, tex_name: String) -> void:
	var height := rnd.randf_range(13.0, 21.0)
	var depth := 12.0
	var size := Vector3(width, height, depth) if face.ends_with("z") else Vector3(depth, height, width)
	var wall := Color(rnd.randf_range(0.25, 0.4), rnd.randf_range(0.15, 0.25), rnd.randf_range(0.1, 0.18))
	var tile := 44.0 if tex_name == "facade_brick" else (22.0 if tex_name == "facade_tall" else 30.0)
	building(b, parent, node_name, size, center, [face], tex_name, tile, false, wall, 0.3)
	var top := Vector3(center.x, height, center.y)
	roof_clutter(b, parent, rnd, top, width)


static func _north_passage(b: Node, root: Node3D) -> void:
	# Pasaje (jirón Amazonas): calle angosta con la línea de carpas amarillas a los dos lados; cierra en z = -72
	b._box(root, "PassageRoad", Vector3(10, 0.08, 40), Vector3(-1, 0.0, -55), Color(0.06, 0.075, 0.09), false, 0.0, 0.2)
	b._box(root, "PassageEnd", Vector3(14, 12, 2), Vector3(-1, 6, -73), Color(0.3, 0.2, 0.15), true, 0.0, 0.9)
	building(b, root, "PassageWallW", Vector3(2, 9, 40), Vector2(-7.5, -55), ["+x"], "facade_brick", 44.0, false, Color(0.32, 0.2, 0.15))
	building(b, root, "PassageWallE", Vector3(2, 9, 40), Vector2(5.5, -55), ["-x"], "facade_tall", 22.0, false, Color(0.35, 0.3, 0.28))
	for i in 7:
		var z := -38.0 - i * 4.6
		for x in [-5.0, 3.0]:
			var tent := Node3D.new()
			tent.name = "YellowTent%d_%d" % [i, int(x)]
			tent.position = Vector3(x, 0, z)
			root.add_child(tent)
			b._box(tent, "Canopy", Vector3(2.6, 0.12, 3.6), Vector3(0, 2.4, 0), Color(0.95, 0.75, 0.1), false, 0.35, 0.8)
			b._box(tent, "Counter", Vector3(1.6, 1.0, 3.2), Vector3(-0.4 * signf(x), 0.5, 0), Color(0.55, 0.4, 0.2), true, 0.0, 0.9)
			for pz in [-1.7, 1.7]:
				b._box(tent, "Post", Vector3(0.08, 2.4, 0.08), Vector3(1.2 * signf(-x), 1.2, pz), Color(0.3, 0.3, 0.3), false)
		if i % 2 == 0:
			b._box(root, "TentLight%d" % i, Vector3(0.8, 0.1, 0.1), Vector3(-1, 2.3, z), Color(1.0, 0.82, 0.5), false, 2.5)
	b._lamp(root, "PassageLamp1", Vector3(-1, 5.5, -44), 2.2, 18.0)
	b._lamp(root, "PassageLamp2", Vector3(-1, 5.5, -62), 2.0, 18.0)


## Lo que hay en el patio: buses verdes y blancos junto a los edificios, combis, triciclo, carpa de comida y las pocas personas.
static func _patio_props(b: Node, root: Node3D) -> void:
	bus(b, root, "BusNW1", Vector3(-39.5, 0, -25), 0, "EXPRESO CUMBRES")
	bus(b, root, "BusNW2", Vector3(-39.5, 0, -11), 0, "EXPRESO CUMBRES")
	bus(b, root, "BusW3", Vector3(-39.5, 0, 5), 0, "TURISMO ANDINO")
	bus(b, root, "BusE1", Vector3(39.5, 0, -22), 180, "EXPRESO CUMBRES")
	bus(b, root, "BusE2", Vector3(39.5, 0, -8), 180, "SELVA CENTRAL")
	combi(b, root, "PatioCombi1", Vector3(30, 0, 29), 0)
	combi(b, root, "PatioCombi2", Vector3(24, 0, 29), 8)
	combi(b, root, "PatioCombi3", Vector3(-30, 0, -31), 90)
	tricycle(b, root, "Tricycle1", Vector3(14, 0, -12), 30)
	tricycle(b, root, "Tricycle2", Vector3(-12, 0, -28), -20)
	# Carpa de comida al suroeste, cerca de la boletería
	var tent := Node3D.new()
	tent.name = "FoodTent"
	tent.position = Vector3(-33, 0, 22)
	root.add_child(tent)
	b._box(tent, "Canopy", Vector3(6.0, 0.14, 4.4), Vector3(0, 2.7, 0), Color(0.95, 0.75, 0.1), false, 0.3, 0.8)
	for p in [Vector2(-2.8, -2.0), Vector2(2.8, -2.0), Vector2(-2.8, 2.0), Vector2(2.8, 2.0)]:
		b._box(tent, "Post", Vector3(0.09, 2.7, 0.09), Vector3(p.x, 1.35, p.y), Color(0.3, 0.3, 0.3), false)
	b._box(tent, "Table", Vector3(4.2, 0.9, 1.0), Vector3(0, 0.45, -1.2), Color(0.55, 0.42, 0.28), true)
	b._box(tent, "Bench", Vector3(4.0, 0.45, 0.5), Vector3(0, 0.22, 0.5), Color(0.4, 0.3, 0.2), false)
	b._box(tent, "FoodLight", Vector3(1.4, 0.1, 0.1), Vector3(0, 2.55, 0), Color(1.0, 0.85, 0.5), false, 3.0)
	b._lamp(tent, "FoodLamp", Vector3(0, 3.4, 0), 2.0, 12.0, Color(1.0, 0.8, 0.5))
	# Poca gente a las 9:20 p.m. (de lejos, con paraguas de colores)
	var folks := [
		[Vector3(18, 0, 14), Color(0.25, 0.25, 0.3)], [Vector3(-20, 0, -8), Color(0.5, 0.2, 0.2)],
		[Vector3(32, 0, 4), Color(0.2, 0.3, 0.25)], [Vector3(-8, 0, -20), Color(0.35, 0.3, 0.2)],
		[Vector3(8, 0, -30), Color(0.3, 0.2, 0.35)],
	]
	for i in folks.size():
		b._npc(root, "Passerby%d" % (i + 1), folks[i][0], folks[i][1], "", "", 40.0 * i)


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
	cable(b, wires, Vector3(-52, 9.0, -30), Vector3(52, 9.0, -30), 2.6)
	cable(b, wires, Vector3(-52, 8.8, 20), Vector3(52, 8.8, 18), 3.0)
	cable(b, wires, Vector3(-30, 8.4, -35), Vector3(-30, 8.4, 35), 2.4)


static func _lights(b: Node, root: Node3D) -> void:
	# Farolas de sodio del patio (sin sombras: presupuesto para GPU integrada)
	var spots: Array[Vector3] = [Vector3(-26, 6.5, 6), Vector3(-8, 6.5, -12), Vector3(14, 6.5, 8), Vector3(30, 6.5, -14),
		Vector3(2, 6.5, 26), Vector3(-30, 6.5, -24), Vector3(20, 6.5, -28)]
	for i in spots.size():
		b._lamp(root, "PatioLamp%d" % (i + 1), spots[i], 3.2, 26.0)
		b._glow(root, "PatioHalo%d" % (i + 1), spots[i], 3.2, Color(1.0, 0.6, 0.25, 0.7))
