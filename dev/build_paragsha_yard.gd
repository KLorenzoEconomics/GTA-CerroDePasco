extends RefCounted
## Exterior de Paragsha: la explanada de tierra y concreto frente a las oficinas de Cráter S.A.A. y todo lo que la rodea (lo arma
## dev/build_paragsha.gd; `b` es el constructor de dev/build_scenes.gd con sus helpers). Se parece a la foto de referencia: barro
## con huellas de llantas y charcos, concreto en la entrada, oficinas de techo rojo a los lados del lobby, galpones y un tanque
## de agua, cerco de malla, postes de luz y de madera con cables, el cartel verde "EMPRESA ADMINISTRADORA – CRÁTER S.A.A." y, al
## fondo el Castillo de Lourdes sobre su loma y, a lo lejos, el pueblo iluminado en los cerros (casas, calles con faroles y autos).
##
## Orientación: norte = -Z. El jugador entra por el sur (z = 36) mirando al norte, hacia el edificio (frente en z = 8).
## El patio útil es x en [-34, 34], z en [10.6, 44]; el cerco lo cierra y zonas de regreso devuelven a Nash a la misión.

const Garita := preload("res://dev/build_taxi_garita.gd")
const BuildTaxi := preload("res://dev/build_taxi.gd")
const Town := preload("res://dev/build_terminal_town.gd")
const TEX := "res://assets/paragsha/"

const ROOF_RED := Color(0.5, 0.1, 0.08)
const SODIUM := Color(1.0, 0.7, 0.36)
const CRATER_BLUE := Color(0.08, 0.22, 0.5)
const ORANGE := Color(0.95, 0.5, 0.1)

## Límites del patio y el cerco.
const YARD_X := 34.0
const YARD_Z_FRONT := 8.0    # el frente de las oficinas
const YARD_Z_NORTH := 10.6   # hasta aquí llega el patio (la banqueta)
const YARD_Z_SOUTH := 44.0   # el portón de entrada
## Zona plana alrededor del patio (el resto del terreno sube formando cerros).
const FLAT_X := 66.0
const FLAT_Z_SOUTH := 62.0
const FLAT_Z_NORTH := -135.0
const CASTLE_XZ := Vector2(-62.0, -72.0)  # a ~30° a la izquierda del edificio visto desde la entrada: se ve de una vez
const CASTLE_HILL := 14.0                  # altura de su loma


# ----------------------------------------------------------------------
# Entrada
# ----------------------------------------------------------------------

static func build(b: Node, root: Node3D) -> void:
	var ground_mat := ground_material()
	var ground := root.get_node("Ground/Mesh") as MeshInstance3D
	ground.material_override = ground_mat
	var env := (root.get_node("WorldEnvironment") as WorldEnvironment).environment
	env.fog_density = 0.016  # la niebla de antes se comía el fondo: que se vean los cerros y las luces
	_terrain(root, ground_mat)

	var yard := Node3D.new()
	yard.name = "Yard"
	root.add_child(yard)
	_fences(b, yard)
	_gate(b, yard)
	_wings(b, yard)
	_entrance_sign(b, yard)
	_streetlights(b, yard)
	_sheds(b, yard)
	_ground_details(b, yard)
	_utility_poles(b, yard)
	_trees(b, yard)

	var backdrop := Node3D.new()
	backdrop.name = "Backdrop"
	root.add_child(backdrop)
	_castle(b, backdrop)
	_town(backdrop)

	_return_zones(root)


# ----------------------------------------------------------------------
# Terreno
# ----------------------------------------------------------------------

## Altura del terreno en (x, z): plano alrededor del patio y la plaza, y cerros que suben más allá.
static func terrain_height(x: float, z: float) -> float:
	return ParagshaTerrain.height(x, z)


static func ground_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/paragsha_ground.gdshader") as Shader
	m.set_shader_parameter("mud_tex", load(TEX + "mud.png"))
	m.set_shader_parameter("concrete_tex", load("res://assets/terminal/concrete_slab.png"))
	m.set_shader_parameter("hill_tex", load(TEX + "hill.png"))
	return m


## Malla de terreno (sin colisión) que rodea el mundo: llana junto al patio y con cerros más lejos.
static func _terrain(root: Node3D, mat: Material) -> void:
	var step := 7.0
	var x0 := -430.0
	var x1 := 430.0
	var z0 := -430.0
	var z1 := 240.0
	var nx := int((x1 - x0) / step)
	var nz := int((z1 - z0) / step)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in nz:
		for ix in nx:
			var x := x0 + ix * step
			var z := z0 + iz * step
			var p00 := Vector3(x, terrain_height(x, z), z)
			var p10 := Vector3(x + step, terrain_height(x + step, z), z)
			var p01 := Vector3(x, terrain_height(x, z + step), z + step)
			var p11 := Vector3(x + step, terrain_height(x + step, z + step), z + step)
			for tri: Array in [[p00, p10, p01], [p10, p11, p01]]:  # en sentido horario visto desde arriba (la cara visible en Godot)
				for p: Vector3 in tri:
					st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


# ----------------------------------------------------------------------
# Materiales y piezas
# ----------------------------------------------------------------------

static func _mat(color: Color, rough := 0.8, emission := 0.0, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emission
	return m


## Material con textura pegada al mundo (la caja puede tener cualquier medida sin que se estire).
static func _world_tex(path: String, per_meter: float, rough: float, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path) as Texture2D
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * per_meter
	return m


static func _piece(b: Node, parent: Node, node_name: String, size: Vector3, pos: Vector3, mat: Material, solid := false) -> Node3D:
	var body: Node3D = b._box(parent, node_name, size, pos, Color.WHITE, solid)
	(body.get_node("Mesh") as MeshInstance3D).material_override = mat
	return body


static func _chainlink_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/route/chainlink.png") as Texture2D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _quad(parent: Node, node_name: String, size: Vector2, pos: Vector3, yaw_deg: float, mat: Material) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Techo a dos aguas de calamina roja; la cumbrera corre a lo largo de X (`along_x`) o de Z. `top` = centro de la parte alta del muro.
static func _gable(b: Node, parent: Node, node_name: String, top: Vector3, size_x: float, size_z: float, along_x: bool) -> void:
	var angle := deg_to_rad(22.0)
	var span := size_z if along_x else size_x
	var half := span * 0.5
	var slab := half / cos(angle) + 0.4
	var length := (size_x if along_x else size_z) + 0.8
	var roof_mat := _mat(ROOF_RED, 0.55, 0.0, 0.35)
	for side in [-1.0, 1.0]:
		var off: float = side * half * 0.5
		var lift: float = half * 0.5 * tan(angle) + 0.1
		var piece: Node3D
		if along_x:
			piece = _piece(b, parent, "%s%d" % [node_name, int(side)], Vector3(length, 0.18, slab), top + Vector3(0, lift, off), roof_mat)
			piece.rotation.x = side * angle
		else:
			piece = _piece(b, parent, "%s%d" % [node_name, int(side)], Vector3(slab, 0.18, length), top + Vector3(off, lift, 0), roof_mat)
			piece.rotation.z = -side * angle
	# cumbrera
	var ridge_size := Vector3(length, 0.14, 0.25) if along_x else Vector3(0.25, 0.14, length)
	_piece(b, parent, node_name + "Ridge", ridge_size, top + Vector3(0, half * tan(angle) + 0.2, 0), _mat(Color(0.3, 0.07, 0.06), 0.5, 0.0, 0.4))


## Poste de alumbrado público: poste, brazo hacia `arm_dir`, cabezal encendido, halo y una luz de sodio sin sombras.
static func _streetlight(b: Node, parent: Node, node_name: String, base: Vector3, arm_dir: Vector3, energy := 3.0, real_light := true) -> void:
	var height := 8.6
	var steel := _mat(Color(0.2, 0.21, 0.23), 0.55, 0.0, 0.6)
	_piece(b, parent, node_name + "Pole", Vector3(0.2, height, 0.2), base + Vector3(0, height * 0.5, 0), steel)
	var head := base + Vector3(0, height, 0) + arm_dir.normalized() * 2.2
	var arm := _piece(b, parent, node_name + "Arm", Vector3(2.4, 0.12, 0.12), base + Vector3(0, height, 0) + arm_dir.normalized() * 1.1, steel)
	arm.rotation.y = atan2(-arm_dir.z, arm_dir.x)
	_piece(b, parent, node_name + "Head", Vector3(0.9, 0.18, 0.35), head + Vector3(0, 0.0, 0), _mat(Color(0.25, 0.25, 0.27), 0.5)).rotation.y = arm.rotation.y
	_piece(b, parent, node_name + "Bulb", Vector3(0.7, 0.05, 0.25), head - Vector3(0, 0.12, 0), _mat(Color(1.0, 0.85, 0.55), 0.5, 4.0)).rotation.y = arm.rotation.y
	b._glow(parent, node_name + "Halo", head - Vector3(0, 0.3, 0), 1.7, Color(1.0, 0.7, 0.32, 0.4))
	if real_light:
		b._lamp(parent, node_name + "Light", head - Vector3(0, 0.6, 0), energy, 26.0, SODIUM, false)


# ----------------------------------------------------------------------
# Cerco, portón y oficinas
# ----------------------------------------------------------------------

static func _fences(b: Node, yard: Node3D) -> void:
	var chain := _chainlink_material()
	var post_mat := _mat(Color(0.3, 0.32, 0.34), 0.6, 0.0, 0.5)
	var wire_mat := _mat(Color(0.35, 0.35, 0.37), 0.5, 0.0, 0.7)
	var n := 0
	# oeste y este: de la banqueta al portón
	for side in [-1.0, 1.0]:
		var x: float = side * YARD_X
		var z := YARD_Z_SOUTH
		while z > YARD_Z_NORTH + 0.5:
			_piece(b, yard, "FencePost%d" % n, Vector3(0.1, 2.5, 0.1), Vector3(x, 1.25, z), post_mat)
			_quad(yard, "FencePanel%d" % n, Vector2(3.5, 2.1), Vector3(x, 1.2, z - 1.75), 90.0, chain)
			z -= 3.5
			n += 1
		_piece(b, yard, "FenceRail%d" % int(side), Vector3(0.06, 0.06, YARD_Z_SOUTH - YARD_Z_NORTH), Vector3(x, 2.4, (YARD_Z_SOUTH + YARD_Z_NORTH) * 0.5), wire_mat)
		_piece(b, yard, "FenceWire%d" % int(side), Vector3(0.04, 0.04, YARD_Z_SOUTH - YARD_Z_NORTH), Vector3(x, 2.65, (YARD_Z_SOUTH + YARD_Z_NORTH) * 0.5), wire_mat)
		b._wall(yard, "FenceWall%d" % int(side), Vector3(1.0, 3.0, YARD_Z_SOUTH - YARD_Z_NORTH + 1.0), Vector3(x + side * 0.55, 1.5, (YARD_Z_SOUTH + YARD_Z_NORTH) * 0.5))
	# sur: a los lados del portón (el portón está abierto en x entre -5.4 y 5.4)
	for side in [-1.0, 1.0]:
		var x := 5.7
		while x < YARD_X:
			var cx: float = side * (x + 1.75)
			_piece(b, yard, "FencePostS%d" % n, Vector3(0.1, 2.5, 0.1), Vector3(side * x, 1.25, YARD_Z_SOUTH), post_mat)
			_quad(yard, "FencePanelS%d" % n, Vector2(3.5, 2.1), Vector3(cx, 1.2, YARD_Z_SOUTH), 0.0, chain)
			x += 3.5
			n += 1
		var x_mid: float = side * (5.7 + YARD_X) * 0.5
		_piece(b, yard, "FenceRailS%d" % int(side), Vector3(YARD_X - 5.7, 0.06, 0.06), Vector3(x_mid, 2.4, YARD_Z_SOUTH), wire_mat)
		_piece(b, yard, "FenceWireS%d" % int(side), Vector3(YARD_X - 5.7, 0.04, 0.04), Vector3(x_mid, 2.65, YARD_Z_SOUTH), wire_mat)
	b._wall(yard, "FenceWallS", Vector3(2.0 * YARD_X + 2.0, 3.0, 1.0), Vector3(0, 1.5, YARD_Z_SOUTH + 0.55))


static func _gate(b: Node, yard: Node3D) -> void:
	var concrete := _world_tex("res://assets/terminal/concrete_slab.png", 0.4, 0.85, Color(0.72, 0.72, 0.72))
	for side in [-1.0, 1.0]:
		_piece(b, yard, "GatePillar%d" % int(side), Vector3(0.7, 3.4, 0.7), Vector3(side * 5.7, 1.7, YARD_Z_SOUTH), concrete, true)
		_piece(b, yard, "GateCap%d" % int(side), Vector3(0.9, 0.18, 0.9), Vector3(side * 5.7, 3.45, YARD_Z_SOUTH), _mat(Color(0.36, 0.37, 0.38), 0.8))
		# hoja del portón corrida hacia el cerco (abierta)
		_quad(yard, "GateLeaf%d" % int(side), Vector2(3.2, 2.2), Vector3(side * 7.6, 1.25, YARD_Z_SOUTH - 0.2), 0.0, _chainlink_material())
	# pluma bajada con franjas rojas y blancas, y su letrero
	var arm := Node3D.new()
	arm.name = "GateBarrier"
	arm.position = Vector3(0, 1.1, YARD_Z_SOUTH - 0.5)
	yard.add_child(arm)
	_piece(b, arm, "Arm", Vector3(10.6, 0.16, 0.16), Vector3.ZERO, _mat(Color(0.92, 0.92, 0.94), 0.5))
	for i in 7:
		_piece(b, arm, "Stripe%d" % i, Vector3(0.7, 0.18, 0.18), Vector3(-4.5 + i * 1.5, 0, 0), _mat(Color(0.85, 0.12, 0.1), 0.5))
	b._label3d(yard, "GateNotice", "ACCESO RESTRINGIDO", Vector3(0, 2.7, YARD_Z_SOUTH - 0.6), 40, Color(1.0, 0.82, 0.3), PI)
	_guard_booth(b, yard, Vector3(9.4, 0.0, YARD_Z_SOUTH - 3.2))


## La caseta del vigilante junto al portón: revoque con zócalo de concreto y franja azul, calamina roja, ventana hacia el portón y puerta hacia el patio. Es sólida.
static func _guard_booth(b: Node, yard: Node3D, c: Vector3) -> void:
	var size := Vector3(2.6, 2.7, 2.4)
	var west := c.x - size.x * 0.5
	var north := c.z - size.z * 0.5
	var frame := _mat(Color(0.2, 0.21, 0.23), 0.5, 0.0, 0.6)
	_piece(b, yard, "GuardBooth", size, c + Vector3(0, size.y * 0.5, 0), _world_tex("res://assets/lobby/TEX_WALL.png", 0.6, 0.92, Color(0.92, 0.9, 0.84)), true)
	_piece(b, yard, "GuardPlinth", Vector3(size.x + 0.08, 0.42, size.z + 0.08), c + Vector3(0, 0.21, 0), _world_tex("res://assets/terminal/concrete_slab.png", 0.5, 0.9, Color(0.58, 0.58, 0.58)))
	_piece(b, yard, "GuardStripe", Vector3(size.x + 0.03, 0.14, size.z + 0.03), c + Vector3(0, 0.86, 0), _mat(Color(0.1, 0.3, 0.68), 0.7))
	# Calamina inclinada hacia atrás, con su borde pintado
	var roof_tilt := deg_to_rad(6.0)
	var fascia := _piece(b, yard, "GuardFascia", Vector3(size.x + 0.9, 0.16, size.z + 0.9), c + Vector3(0, size.y + 0.12, 0), _mat(Color(0.42, 0.09, 0.07), 0.7))
	fascia.rotation.z = -roof_tilt
	var roof := _piece(b, yard, "GuardRoof", Vector3(size.x + 1.0, 0.05, size.z + 1.0), c + Vector3(0, size.y + 0.22, 0), _world_tex("res://assets/terminal/roof_rust.png", 0.5, 0.75, Color(1.0, 0.68, 0.62)))
	roof.rotation.z = -roof_tilt
	# Ventana hacia el portón, encendida por dentro pero sin encandilar
	var window := Vector3(west - 0.02, 1.72, c.z)
	_piece(b, yard, "GuardWindow", Vector3(0.04, 1.0, 1.5), window, _mat(Color(0.8, 0.56, 0.3), 0.2, 0.5))
	for dy in [-0.53, 0.53]:
		_piece(b, yard, "GuardWindowH%d" % int(dy * 10.0), Vector3(0.08, 0.06, 1.62), window + Vector3(-0.02, dy, 0), frame)
	for dz in [-0.78, 0.0, 0.78]:
		_piece(b, yard, "GuardWindowV%d" % int(dz * 10.0), Vector3(0.08, 1.1, 0.06), window + Vector3(-0.02, 0, dz), frame)
	_piece(b, yard, "GuardSill", Vector3(0.2, 0.06, 1.76), window + Vector3(-0.08, -0.6, 0), _world_tex("res://assets/terminal/concrete_slab.png", 0.5, 0.9, Color(0.66, 0.66, 0.66)))
	# Puerta hacia el patio, con su marco, manija y rótulo
	var door := Vector3(c.x + 0.3, 1.12, north - 0.02)
	_piece(b, yard, "GuardDoor", Vector3(0.92, 2.04, 0.05), door, _mat(Color(0.14, 0.22, 0.32), 0.55, 0.0, 0.35))
	_piece(b, yard, "GuardDoorTop", Vector3(1.06, 0.07, 0.09), door + Vector3(0, 1.05, -0.02), frame)
	for side in [-1.0, 1.0]:
		_piece(b, yard, "GuardDoorJamb%d" % int(side), Vector3(0.07, 2.1, 0.09), door + Vector3(side * 0.5, 0, -0.02), frame)
	_piece(b, yard, "GuardHandle", Vector3(0.05, 0.16, 0.05), door + Vector3(-0.34, -0.1, -0.05), _mat(Color(0.75, 0.68, 0.45), 0.35, 0.0, 0.9))
	_piece(b, yard, "GuardStep", Vector3(1.3, 0.14, 0.55), Vector3(door.x, 0.07, north - 0.3), _world_tex("res://assets/terminal/concrete_slab.png", 0.5, 0.9, Color(0.6, 0.6, 0.6)))
	_piece(b, yard, "GuardSignBoard", Vector3(1.3, 0.3, 0.03), Vector3(door.x, 2.42, north - 0.03), _mat(Color(0.07, 0.17, 0.38), 0.6))
	b._label3d(yard, "GuardSign", "VIGILANCIA", Vector3(door.x, 2.42, north - 0.06), 26, Color(0.95, 0.95, 0.92), PI)
	# Tablero de luz y su tubo, y el foco de pared que alumbra la puerta y la ventana
	_piece(b, yard, "GuardMeter", Vector3(0.3, 0.42, 0.1), Vector3(c.x - 0.8, 1.55, north - 0.05), _mat(Color(0.42, 0.44, 0.46), 0.6, 0.0, 0.4))
	_piece(b, yard, "GuardConduit", Vector3(0.04, 0.95, 0.04), Vector3(c.x - 0.8, 2.22, north - 0.03), frame)
	_piece(b, yard, "GuardLamp", Vector3(0.3, 0.12, 0.18), Vector3(west - 0.09, 2.5, north + 0.25), _mat(Color(1.0, 0.82, 0.5), 0.4, 2.2))
	b._lamp(yard, "GuardLight", Vector3(west - 0.5, 2.5, north - 0.3), 1.1, 8.0, Color(1.0, 0.85, 0.55), false)


## Las oficinas a los lados del lobby: edificios bajos de paredes blancas con franja azul, ventanas encendidas y techo rojo.
static func _wings(b: Node, yard: Node3D) -> void:
	var wall := _mat(Color(0.82, 0.83, 0.8), 0.85)
	var stripe := _mat(Color(0.1, 0.3, 0.68), 0.7)
	var window_mat := _mat(Color(1.0, 0.82, 0.5), 0.5, 1.5)
	var dark_glass := _mat(Color(0.1, 0.14, 0.2), 0.2, 0.0, 0.3)
	var depth := 12.0
	var width := 23.0
	var height := 4.4
	for side in [-1.0, 1.0]:
		var cx: float = side * (11.0 + width * 0.5)
		var cz := YARD_Z_FRONT - depth * 0.5
		var tag := "W" if side < 0.0 else "E"
		var body := _piece(b, yard, "Wing" + tag, Vector3(width, height, depth), Vector3(cx, height * 0.5, cz), wall, true)
		_piece(b, body, "Stripe", Vector3(width + 0.1, 0.9, depth + 0.1), Vector3(0, -height * 0.5 + 0.45, 0), stripe)
		# ventanas al patio: unas encendidas y otras oscuras
		for k in 5:
			var wx := -width * 0.5 + 2.2 + k * 4.6
			var lit := (k + (0 if side < 0.0 else 1)) % 3 != 1
			_piece(b, body, "Win%d" % k, Vector3(1.9, 1.25, 0.08), Vector3(wx, 0.15, depth * 0.5 + 0.02), window_mat if lit else dark_glass)
			_piece(b, body, "WinFrame%d" % k, Vector3(2.1, 1.45, 0.05), Vector3(wx, 0.15, depth * 0.5 - 0.0), _mat(Color(0.12, 0.12, 0.14), 0.6))
		# puerta lateral con luz
		_piece(b, body, "Door", Vector3(1.1, 2.1, 0.1), Vector3(side * (width * 0.5 - 1.3), -height * 0.5 + 1.05, depth * 0.5 + 0.03), _mat(Color(0.22, 0.17, 0.12), 0.7))
		_piece(b, body, "DoorLamp", Vector3(0.35, 0.18, 0.2), Vector3(side * (width * 0.5 - 1.3), 0.55, depth * 0.5 + 0.14), _mat(Color(1.0, 0.85, 0.5), 0.4, 3.0))
		var roof_parent := Node3D.new()
		roof_parent.name = "Roof" + tag
		yard.add_child(roof_parent)
		_gable(b, roof_parent, "Gable", Vector3(cx, height, cz), width, depth, true)
		b._label3d(body, "WingSign", "ADMINISTRACIÓN" if side < 0.0 else "SEGURIDAD Y SALUD", Vector3(0, 1.75, depth * 0.5 + 0.1), 32, Color(0.96, 0.96, 0.94))
	b._lamp(yard, "WingLightW", Vector3(-20.0, 3.5, YARD_Z_FRONT + 1.2), 1.4, 11.0, Color(1.0, 0.85, 0.55), false)
	b._lamp(yard, "WingLightE", Vector3(20.0, 3.5, YARD_Z_FRONT + 1.2), 1.4, 11.0, Color(1.0, 0.85, 0.55), false)


## El cartel verde de la foto, sobre dos postes y de cara al sur (a quien llega).
static func _entrance_sign(b: Node, yard: Node3D) -> void:
	var sign_root := Node3D.new()
	sign_root.name = "EntranceSign"
	sign_root.position = Vector3(-19.0, 0.0, 13.2)
	yard.add_child(sign_root)
	var post := _mat(Color(0.55, 0.57, 0.58), 0.5, 0.0, 0.6)
	_piece(b, sign_root, "PostA", Vector3(0.14, 6.2, 0.14), Vector3(-2.5, 3.1, 0.0), post)
	_piece(b, sign_root, "PostB", Vector3(0.14, 6.2, 0.14), Vector3(2.5, 3.1, 0.0), post)
	_piece(b, sign_root, "Frame", Vector3(6.1, 2.6, 0.12), Vector3(0, 5.4, -0.02), _mat(Color(0.86, 0.89, 0.86), 0.6))
	_piece(b, sign_root, "Board", Vector3(5.9, 2.4, 0.14), Vector3(0, 5.4, 0.0), _mat(Color(0.08, 0.42, 0.2), 0.5, 0.35))
	b._label3d(sign_root, "Small", "EMPRESA ADMINISTRADORA", Vector3(0, 6.1, 0.1), 40, Color(0.97, 0.98, 0.97))
	b._label3d(sign_root, "Big", "CRÁTER S.A.A.", Vector3(0, 5.15, 0.1), 84, Color(0.97, 0.98, 0.97))
	b._lamp(sign_root, "SignLight", Vector3(0, 7.5, 3.0), 1.6, 10.0, Color(1.0, 0.9, 0.7), false)
	# detrás del cartel, el reverso liso
	_piece(b, sign_root, "BoardBack", Vector3(5.7, 2.2, 0.02), Vector3(0, 5.4, -0.09), _mat(Color(0.35, 0.37, 0.36), 0.7))


static func _streetlights(b: Node, yard: Node3D) -> void:
	# a los lados del patio, con el brazo hacia el centro; los del sur alumbran la espalda de la multitud (de frente a las oficinas)
	for spec: Array in [[-30.0, 15.0], [30.0, 15.0], [-30.0, 29.0], [30.0, 29.0], [-17.0, 39.0], [17.0, 39.0]]:
		var side := 1.0 if float(spec[0]) < 0.0 else -1.0
		_streetlight(b, yard, "Lamp%d" % yard.get_child_count(), Vector3(float(spec[0]), 0.0, float(spec[1])), Vector3(side, 0.0, 0.0), 4.2)
	# un reflector bajo, oculto, que da algo de luz al suelo y a la multitud (sin sombras)
	b._lamp(yard, "CrowdFill", Vector3(0.0, 5.5, 33.0), 1.4, 24.0, Color(1.0, 0.82, 0.55), false)


# ----------------------------------------------------------------------
# Galpones y entorno cercano
# ----------------------------------------------------------------------

static func _sheds(b: Node, yard: Node3D) -> void:
	var wall := _mat(Color(0.78, 0.78, 0.74), 0.85)
	var stripe := _mat(Color(0.1, 0.3, 0.68), 0.7)
	var lit := _mat(Color(1.0, 0.8, 0.45), 0.5, 1.4)
	var door := _mat(Color(0.2, 0.22, 0.26), 0.6, 0.0, 0.4)
	# (centro x, centro z, ancho en x, largo en z, alto, hacia dónde mira la fachada: +1 = este, -1 = oeste, rótulo)
	for spec: Array in [[-50.0, 20.0, 16.0, 22.0, 4.6, 1.0, "CRÁTER S.A.A."], [-50.0, 41.0, 13.0, 12.0, 3.8, 1.0, "ALMACÉN"],
			[50.0, 18.0, 16.0, 24.0, 4.8, -1.0, "LOGÍSTICA"], [50.0, 42.0, 12.0, 12.0, 3.6, -1.0, "TALLER"]]:
		var tag := "%s%d" % ["W" if float(spec[0]) < 0.0 else "E", int(spec[1])]
		var cx := float(spec[0])
		var cz := float(spec[1])
		var sx := float(spec[2])
		var sz := float(spec[3])
		var sh := float(spec[4])
		var face := float(spec[5])
		var shed := _piece(b, yard, "Shed" + tag, Vector3(sx, sh, sz), Vector3(cx, sh * 0.5, cz), wall)
		_piece(b, shed, "Stripe", Vector3(sx + 0.1, 0.9, sz + 0.1), Vector3(0, -sh * 0.5 + 0.45, 0), stripe)
		var fx := face * (sx * 0.5 + 0.03)  # la cara que mira al patio
		for k in int(sz / 6.0):
			var zz := -sz * 0.5 + 3.0 + k * 6.0
			_piece(b, shed, "Win%d" % k, Vector3(0.08, 1.1, 2.0), Vector3(fx, 0.5, zz), lit if (k + int(cx)) % 3 != 0 else door)
		_piece(b, shed, "Gate", Vector3(0.1, 3.0, 4.2), Vector3(fx, -sh * 0.5 + 1.5, sz * 0.5 - 3.2), door)
		var sign_label: Label3D = b._label3d(shed, "Sign", str(spec[6]), Vector3(fx + face * 0.12, sh * 0.5 - 0.7, 0.0), 50, Color(0.95, 0.95, 0.92), face * PI * 0.5)
		sign_label.outline_size = 6
		var roof := Node3D.new()
		roof.name = "Roof" + tag
		yard.add_child(roof)
		_gable(b, roof, "Gable", Vector3(cx, sh, cz), sx, sz, false)
		b._lamp(yard, "ShedLight" + tag, Vector3(cx + face * (sx * 0.5 + 1.2), sh - 0.6, cz), 1.5, 12.0, Color(1.0, 0.85, 0.55), false)
	# contenedores apilados junto al galpón este y un par de camionetas estacionadas afuera del cerco
	var container_colors := [Color(0.62, 0.16, 0.12), Color(0.12, 0.28, 0.55), Color(0.78, 0.55, 0.12)]
	for spec: Array in [[46.0, 1.3], [46.0, 3.9], [51.5, 1.3]]:  # dos apilados y uno al lado, en el hueco entre los galpones
		_piece(b, yard, "Container%d" % yard.get_child_count(), Vector3(2.5, 2.6, 6.0), Vector3(float(spec[0]), float(spec[1]), 33.0),
			_mat(container_colors[yard.get_child_count() % 3], 0.6, 0.0, 0.4))
	var n := 0
	for spec: Array in [[40.5, 6.0, 180.0, Color(0.75, 0.75, 0.78)], [-40.5, 33.0, 95.0, Color(0.45, 0.1, 0.1)], [40.8, 24.0, 5.0, Color(0.1, 0.1, 0.12)]]:
		_parked(b, yard, "ParkedCar%d" % n, ["auto_trafico", "taxi", "auto_trafico"][n], Vector3(float(spec[0]), 0.0, float(spec[1])), float(spec[2]), spec[3])
		n += 1
	_outside_parking(b, yard)


## Vehículo estacionado (cuerpo estático sin forma: VehicleLights no le pone luces a lo estacionado).
static func _parked(b: Node, parent: Node, node_name: String, model_id: String, pos: Vector3, yaw_deg: float, tint: Color) -> void:
	var car := StaticBody3D.new()
	car.name = node_name
	car.position = Vector3(pos.x, terrain_height(pos.x, pos.z) if pos.y == 0.0 else pos.y, pos.z)
	car.rotation_degrees.y = yaw_deg
	parent.add_child(car)
	var model: Node3D = b._model(car, model_id, "Model")
	if tint != Color.WHITE:
		b._tint_vehicle(model, tint)


## Afuera del portón, frente a la huelga: los que vinieron a ver, los dirigentes y los de la empresa dejaron sus carros. Sobre todo
## camionetas Hilux (la camioneta de la sierra), y de todo un poco: una combi, un taxi, el sedán viejo. Dos filas a cada lado del
## camino del portón (|x| > 7), de trompa hacia el cerco, un poco desordenadas.
static func _outside_parking(b: Node, yard: Node3D) -> void:
	var white := Color.WHITE
	var silver := Color(0.78, 0.79, 0.82)
	var red := Color(0.62, 0.1, 0.08)
	var black := Color(0.12, 0.12, 0.14)
	var navy := Color(0.2, 0.26, 0.42)
	var specs := [  # [modelo, x, z, giro, tinte]
		["auto_trafico", -9.5, 49.5, 4.0, white], ["auto_trafico", -12.6, 49.8, -3.0, silver], ["combi", -15.9, 50.0, 2.0, white],
		["auto_trafico", -19.3, 49.6, 6.0, red], ["taxi", -22.4, 49.9, -2.0, white], ["auto_trafico", -25.6, 49.7, 3.0, black],
		["auto_trafico", 9.6, 49.6, -5.0, silver], ["auto_negro", 12.7, 49.9, 2.0, white], ["auto_trafico", 15.9, 49.5, -2.0, white],
		["auto_trafico", 19.2, 49.8, 4.0, navy], ["combi", 22.6, 50.1, -3.0, Color(1.0, 0.92, 0.82)], ["auto_trafico", 26.0, 49.6, 1.0, red],
		["auto_trafico", -11.0, 56.0, 178.0, black], ["auto_trafico", -17.5, 56.4, 184.0, white], ["auto_trafico", 13.5, 56.2, 176.0, silver],
		["taxi", 20.0, 56.5, 182.0, white],
	]
	var n := 0
	for spec: Array in specs:
		_parked(b, yard, "OutsideCar%d" % n, spec[0], Vector3(float(spec[1]), 0.0, float(spec[2])), float(spec[3]), spec[4])
		n += 1


## Huellas de llantas, charcos y matas de pasto en los bordes.
static func _ground_details(b: Node, yard: Node3D) -> void:
	var tracks := StandardMaterial3D.new()
	tracks.albedo_texture = load(TEX + "mud_tracks.png") as Texture2D
	tracks.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tracks.roughness = 0.35
	tracks.metallic_specular = 0.7
	var n := 0
	for spec: Array in [[-10.0, 36.0, 12.0, 16.0], [12.0, 31.0, -20.0, 18.0], [-24.0, 24.0, 70.0, 18.0], [22.0, 20.0, 110.0, 16.0],
			[-6.0, 44.5, 5.0, 14.0], [26.0, 38.0, 80.0, 14.0], [-26.0, 38.0, 100.0, 14.0]]:
		var q := QuadMesh.new()
		q.size = Vector2(float(spec[3]), float(spec[3]) * 0.5)
		q.orientation = PlaneMesh.FACE_Y
		var mi := MeshInstance3D.new()
		mi.name = "Tracks%d" % n
		mi.mesh = q
		mi.material_override = tracks
		mi.position = Vector3(float(spec[0]), 0.012, float(spec[1]))
		mi.rotation_degrees.y = float(spec[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		yard.add_child(mi)
		n += 1
	n = 0
	for spec: Array in [[-22.0, 36.0, 4.0, 2.6, 0.2], [20.0, 36.5, 3.4, 2.2, 1.1], [-11.0, 26.0, 2.6, 1.6, 0.4], [14.0, 21.0, 3.0, 1.8, 0.8],
			[-26.0, 20.0, 3.5, 2.4, 0.3], [27.0, 26.0, 3.0, 2.0, 1.4], [0.0, 22.0, 2.4, 1.4, 0.9], [-8.0, 40.0, 3.0, 1.6, 0.0]]:
		Town.puddle(b, yard, "Puddle%d" % n, Vector3(float(spec[0]), 0.02, float(spec[1])), float(spec[2]), float(spec[3]), float(spec[4]), n)
		n += 1
	# taludes de pasto húmedo fuera del cerco
	var grass := StandardMaterial3D.new()
	grass.albedo_texture = load(TEX + "grass.png") as Texture2D
	grass.uv1_triplanar = true
	grass.uv1_scale = Vector3(0.25, 0.25, 0.25)
	grass.roughness = 0.9
	for side in [-1.0, 1.0]:
		var bank := _piece(b, yard, "GrassBank%d" % int(side), Vector3(5.0, 0.8, 34.0), Vector3(side * (YARD_X + 3.2), 0.1, 27.0), grass)
		bank.rotation_degrees.z = -side * 14.0
	var south := _piece(b, yard, "GrassBankS", Vector3(70.0, 0.8, 5.0), Vector3(0, 0.1, YARD_Z_SOUTH + 3.2), grass)
	south.rotation_degrees.x = 10.0


## Postes de madera con travesaños y cables a lo largo de los dos costados (por fuera del cerco).
static func _utility_poles(b: Node, yard: Node3D) -> void:
	var wood := _mat(Color(0.2, 0.15, 0.1), 0.9)
	var insulator := _mat(Color(0.5, 0.55, 0.52), 0.4)
	var cable_mat := StandardMaterial3D.new()
	cable_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cable_mat.albedo_color = Color(0.1, 0.11, 0.12)
	cable_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var tops: Array[Vector3] = []
		var x: float = side * 41.5
		var z := 48.0
		var i := 0
		while z > -42.0:
			var height := 9.2
			var tilt := 0.02 * float((i * 7) % 5 - 2)
			var pole := _piece(b, yard, "UtilityPole%d_%d" % [int(side), i], Vector3(0.28, height, 0.28), Vector3(x, height * 0.5, z), wood)
			pole.rotation.z = tilt
			var arm := _piece(b, yard, "CrossArm%d_%d" % [int(side), i], Vector3(2.6, 0.14, 0.14), Vector3(x, height - 0.5, z), wood)
			arm.rotation.z = tilt
			for k in [-1.0, 0.0, 1.0]:
				_piece(b, yard, "Insul%d_%d_%d" % [int(side), i, int(k)], Vector3(0.1, 0.22, 0.1), Vector3(x + k * 1.1, height - 0.3, z), insulator)
			tops.append(Vector3(x, height - 0.2, z))
			if i % 2 == 1:  # algunos con luminaria de sodio y halo
				var head := Vector3(x - side * 1.4, height - 0.1, z)
				_piece(b, yard, "UtilLamp%d_%d" % [int(side), i], Vector3(0.6, 0.12, 0.3), head, _mat(Color(1.0, 0.85, 0.55), 0.5, 3.0))
				b._glow(yard, "UtilHalo%d_%d" % [int(side), i], head - Vector3(0, 0.4, 0), 2.0, Color(1.0, 0.7, 0.32, 0.4))
			z -= 15.0
			i += 1
		for k in [-1.0, 0.0, 1.0]:
			for j in range(tops.size() - 1):
				_cable(st, tops[j] + Vector3(k * 1.1, 0, 0), tops[j + 1] + Vector3(k * 1.1, 0, 0), 0.7)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Cables"
	mi.mesh = st.commit()
	mi.material_override = cable_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	yard.add_child(mi)
	# cables que cruzan el patio entre los postes más cercanos del oeste al este, altos sobre las farolas
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zz in [33.0, 3.0]:
		for dz in [-0.9, 0.9]:
			_cable(st2, Vector3(-41.5, 9.0, zz + dz), Vector3(41.5, 9.0, zz + dz), 1.8)
	st2.generate_normals()
	var cross_mi := MeshInstance3D.new()
	cross_mi.name = "CablesAcross"
	cross_mi.mesh = st2.commit()
	cross_mi.material_override = cable_mat
	cross_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	yard.add_child(cross_mi)


## Un cable que cuelga entre `a` y `b_pos` (parábola con `sag` m de flecha), como dos cintas en cruz muy delgadas.
static func _cable(st: SurfaceTool, a: Vector3, b_pos: Vector3, sag: float, width := 0.05, steps := 8) -> void:
	var prev := a
	for s in range(1, steps + 1):
		var t := float(s) / steps
		var p := a.lerp(b_pos, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		for ribbon: Vector3 in [Vector3(0, width, 0), Vector3(width, 0, 0)]:
			var q := [prev - ribbon, prev + ribbon, p + ribbon, p - ribbon]
			st.add_vertex(q[0])
			st.add_vertex(q[1])
			st.add_vertex(q[2])
			st.add_vertex(q[0])
			st.add_vertex(q[2])
			st.add_vertex(q[3])
		prev = p


## Arbustos secos fuera del cerco (tronco delgado y copas irregulares verde pardo).
static func _trees(b: Node, yard: Node3D) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 2026
	for i in 14:
		var side := -1.0 if i % 2 == 0 else 1.0
		var tx := side * (rnd.randf_range(37.0, 40.0))
		var tz := rnd.randf_range(12.0, 46.0)
		var th := rnd.randf_range(1.8, 3.2)
		_piece(b, yard, "TreeTrunk%d" % i, Vector3(0.16, th, 0.16), Vector3(tx, th * 0.5 + 0.5, tz), _mat(Color(0.2, 0.14, 0.09), 0.9))
		for k in 3:
			var crown := SphereMesh.new()
			crown.radius = rnd.randf_range(0.7, 1.2)
			crown.height = crown.radius * 1.7
			crown.radial_segments = 8
			crown.rings = 4
			var mi: MeshInstance3D = b._mesh_node(crown, Color(0.17, 0.26, 0.1).lerp(Color(0.3, 0.24, 0.1), rnd.randf()), 0.0, 0.95)
			mi.name = "TreeCrown%d_%d" % [i, k]
			mi.position = Vector3(tx + rnd.randf_range(-0.5, 0.5), th + 0.9 + k * 0.35, tz + rnd.randf_range(-0.5, 0.5))
			yard.add_child(mi)


# ----------------------------------------------------------------------
# Fondo: solo el Castillo de Lourdes sobre su loma
# ----------------------------------------------------------------------

## El Castillo de Lourdes sobre su cerro, a la izquierda del edificio visto desde la entrada (la misma torre del taxi, sin su meseta).
static func _castle(b: Node, backdrop: Node3D) -> void:
	var base_y := terrain_height(CASTLE_XZ.x, CASTLE_XZ.y)
	var castle: Node3D = BuildTaxi._build_castle(b, backdrop, Vector3(CASTLE_XZ.x, 0.0, CASTLE_XZ.y), base_y, 0.0, Vector3.ZERO, false, Vector2(0.0, 36.0))
	castle.scale = Vector3.ONE * 1.25  # algo más grande: está más lejos que desde el camino del taxi


## El pueblo a lo lejos: barrios en los cerros con ventanas encendidas, calles con faroles y autos con los faros prendidos
## (scripts/distant_town.gd; se llena al arrancar).
static func _town(backdrop: Node3D) -> void:
	var town := Node3D.new()
	town.name = "DistantTown"
	town.set_script(load("res://scripts/distant_town.gd"))
	backdrop.add_child(town)


# ----------------------------------------------------------------------
# Zonas de regreso
# ----------------------------------------------------------------------

## Franjas pegadas al cerco (oeste, este y portón): si Nash las pisa, el nivel lo devuelve al patio y dice que tiene que ir a la reunión.
static func _return_zones(root: Node3D) -> void:
	for zone: Array in [["ReturnWest", Vector3(-YARD_X + 1.5, 20.0, 27.0), Vector3(3.0, 40.0, 36.0)],
			["ReturnEast", Vector3(YARD_X - 1.5, 20.0, 27.0), Vector3(3.0, 40.0, 36.0)],
			["ReturnSouth", Vector3(0.0, 20.0, YARD_Z_SOUTH - 1.5), Vector3(2.0 * YARD_X, 40.0, 3.0)]]:
		var area := Area3D.new()
		area.name = zone[0]
		area.set_script(load("res://scripts/return_zone.gd"))
		area.set("kind", "yard")
		area.position = zone[1]
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = zone[2]
		shape_node.shape = shape
		area.add_child(shape_node)
		root.add_child(area)
