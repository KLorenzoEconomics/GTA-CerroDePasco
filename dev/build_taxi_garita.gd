extends RefCounted
## La llegada a Cráter S.A.A. de la escena Taxi (la arma dev/build_taxi.gd; `b` es el constructor de dev/build_scenes.gd con
## sus helpers), según las fotos de reference/ruta/ (Av. El Minero, jul 2026): una explanada de tierra mojada, la valla de
## banderolas con el logo FICTICIO de Cráter (un cráter de anillos concéntricos; nunca el logo de la empresa real), casetas de
## techo rojo con la pluma, un paradero techado en primer plano, motos estacionadas y, al fondo, torres de alta tensión.
## La calle sigue libre adelante: la torre blanca del Castillo de Lourdes se reubica allí (taxi_level.gd).
##
## Marco local del nodo "Garita": +X = derecha de quien llega, -Z = hacia adelante, y = altura sobre el final de la calle. El final
## de la calle está en z = +10 y el taxi se detiene en z = +17 (STOP_MARGIN 7 m antes).

const Town := preload("res://dev/build_terminal_town.gd")
const ROOF_RED := Color(0.52, 0.1, 0.08)
const ORANGE := Color(1.0, 0.45, 0.08)
const CRATER_BLUE := Color(0.06, 0.22, 0.52)


static func build(b: Node, root: Node3D, end_pos: Vector3, fwd: Vector3, stop_margin: float) -> void:
	var gate := Node3D.new()
	gate.name = "Garita"
	gate.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), end_pos + fwd * 10.0)
	root.add_child(gate)

	# Explanada de tierra mojada (con charcos) que se abre pasado el final de la calle
	b._box(gate, "Esplanade", Vector3(130.0, 0.4, 110.0), Vector3(6.0, -0.27, -45.0), Color(0.3, 0.21, 0.14), false, 0.0, 0.5)
	var puddle_n := 0
	for spec: Array in [[-6.0, -10.0, 6.0, 3.0], [14.0, -24.0, 8.0, 3.5], [-18.0, -30.0, 9.0, 4.0], [2.0, -40.0, 7.0, 3.0]]:
		Town.puddle(b, gate, "Puddle%d" % puddle_n, Vector3(spec[0], 0.03, spec[1]), spec[2], spec[3], 0.0, puddle_n)
		puddle_n += 1

	_build_fence(b, gate)
	# Casetas de la entrada, pegadas a la calle junto a la pluma (a la derecha de quien llega)
	_booth(b, gate, "BoothA", Vector3(6.2, 0.0, 7.4), Vector3(2.6, 2.8, 2.4))
	_booth(b, gate, "BoothB", Vector3(6.6, 0.0, -5.0), Vector3(3.0, 2.8, 2.6))
	b._box(gate, "BoothWindow", Vector3(0.05, 0.9, 1.6), Vector3(4.85, 1.9, 7.4), Color(1.0, 0.85, 0.5), false, 1.8)
	b._box(gate, "BoothWindowB", Vector3(0.05, 0.9, 1.8), Vector3(5.05, 1.9, -5.0), Color(1.0, 0.85, 0.5), false, 1.8)
	# Edificio de oficinas detrás de la valla, con techo a dos aguas rojo
	b._box(gate, "Building", Vector3(14.0, 4.4, 8.0), Vector3(18.0, 2.2, -4.0), Color(0.84, 0.84, 0.82), false, 0.05)  # paredes blancas como en la foto
	b._box(gate, "BuildingStripe", Vector3(14.1, 0.9, 8.1), Vector3(18.0, 0.45, -4.0), Color(0.1, 0.3, 0.7), false, 0.05)  # franja azul al pie
	b._box(gate, "BuildingWindows", Vector3(0.05, 1.0, 9.0), Vector3(10.95, 2.6, -4.0), Color(1.0, 0.86, 0.55), false, 1.4)
	_gable_roof(b, gate, "OfficeRoof", Vector3(18.0, 4.4, -4.0), Vector3(14.0, 0.0, 8.0))
	# Cartel de la empresa sobre dos postes, de cara a quien se acerca por la calle (hacia +Z)
	# Cartel verde con letras blancas sobre dos postes de fierro (como el de la foto: "Empresa Administradora")
	b._box(gate, "SignPostA", Vector3(0.14, 4.6, 0.14), Vector3(10.2, 2.3, 5.0), Color(0.55, 0.57, 0.58), false)
	b._box(gate, "SignPostB", Vector3(0.14, 4.6, 0.14), Vector3(17.2, 2.3, 5.0), Color(0.55, 0.57, 0.58), false)
	b._box(gate, "SignBoard", Vector3(7.4, 2.6, 0.2), Vector3(13.7, 4.9, 5.0), Color(0.1, 0.45, 0.2), false, 0.1)
	b._box(gate, "SignFrame", Vector3(7.6, 2.8, 0.14), Vector3(13.7, 4.9, 4.93), Color(0.85, 0.88, 0.85), false)
	b._label3d(gate, "GaritaSignSmall", "EMPRESA ADMINISTRADORA", Vector3(13.7, 5.55, 5.15), 38, Color(0.97, 0.98, 0.97))
	b._label3d(gate, "GaritaSign", "CRÁTER S.A.A.", Vector3(13.7, 4.65, 5.15), 84, Color(0.97, 0.98, 0.97))
	_build_roadside(b, gate)
	_build_shelter(b, gate)
	_build_motorbikes(b, gate)
	_build_extras(b, gate)

	# Pluma baja y línea de parada (el taxi frena antes de la pluma)
	var barrier := Node3D.new()
	barrier.name = "Barrier"
	barrier.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), end_pos + fwd * 1.6 + Vector3(0, 1.1, 0))
	root.add_child(barrier)
	b._box(barrier, "Arm", Vector3(8.4, 0.16, 0.16), Vector3.ZERO, Color(0.9, 0.9, 0.92), false, 0.3)
	for i in 6:
		b._box(barrier, "Stripe%d" % i, Vector3(0.6, 0.18, 0.18), Vector3(-3.5 + i * 1.4, 0, 0), Color(0.85, 0.12, 0.1), false, 0.3)
	b._box(barrier, "PostL", Vector3(0.3, 1.3, 0.3), Vector3(-4.4, -0.55, 0), Color(0.2, 0.2, 0.22), false)
	b._box(barrier, "PostR", Vector3(0.3, 1.3, 0.3), Vector3(4.4, -0.55, 0), Color(0.2, 0.2, 0.22), false)
	var stop_pos := end_pos - fwd * stop_margin
	var stop_line := Node3D.new()
	stop_line.name = "StopLine"
	stop_line.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), stop_pos + fwd * 2.4 + Vector3(0, 0.04, 0))
	root.add_child(stop_line)
	b._box(stop_line, "Line", Vector3(8.0, 0.02, 0.35), Vector3.ZERO, Color(0.9, 0.9, 0.92), false, 0.5)

	# Luces: la caseta, un foco sobre la explanada y otro sobre el paradero
	for spec: Array in [["GaritaLight", Vector3(7.0, 5.2, 6.0), 3.2, 28.0], ["EsplanadeLight", Vector3(-6.0, 7.0, -14.0), 4.0, 38.0],
			["ShelterLight", Vector3(6.5, 3.4, 20.0), 1.6, 16.0], ["FenceLight", Vector3(8.5, 4.5, -18.0), 2.6, 26.0]]:
		var lamp := OmniLight3D.new()
		lamp.name = str(spec[0])
		lamp.position = spec[1]
		lamp.light_color = Color(1.0, 0.86, 0.58)
		lamp.light_energy = float(spec[2])
		lamp.omni_range = float(spec[3])
		lamp.shadow_enabled = false
		gate.add_child(lamp)


## Entorno de la Av. El Minero según las fotos reales: talud de pasto verde con cerco de malla y postes inclinados delante del edificio,
## árboles arbustivos, mural blanco con círculos azules a la izquierda, semáforo en poste amarillo, mototaxi rojo y blanco y autos.
static func _build_roadside(b: Node, gate: Node3D) -> void:
	# talud de pasto (una cuña baja) entre la explanada y el edificio
	b._box(gate, "GrassBank", Vector3(9.0, 0.7, 36.0), Vector3(14.5, 0.1, -6.0), Color(0.22, 0.34, 0.12), false, 0.0, 0.95)
	var bank: Node3D = b._box(gate, "GrassSlope", Vector3(4.0, 0.3, 36.0), Vector3(10.4, 0.5, -6.0), Color(0.2, 0.32, 0.11), false, 0.0, 0.95)
	bank.rotation_degrees.z = -25.0
	# cerco de malla ciclónica con postes de fierro doblados hacia afuera
	var chain := load("res://assets/route/chainlink.png") as Texture2D
	var fence_mat := StandardMaterial3D.new()
	fence_mat.albedo_texture = chain
	fence_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fence_mat.alpha_scissor_threshold = 0.4
	fence_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var z := 11.0
	var i := 0
	while z > -24.0:
		var post: Node3D = b._box(gate, "BentPost%d" % i, Vector3(0.1, 2.3, 0.1), Vector3(9.9, 1.0, z), Color(0.3, 0.32, 0.34), false)
		post.rotation_degrees.z = 12.0 if i % 3 == 0 else 0.0  # el extremo doblado hacia la calle
		var quad := QuadMesh.new()
		quad.size = Vector2(3.5, 1.7)
		var mesh := MeshInstance3D.new()
		mesh.name = "ChainPanel%d" % i
		mesh.mesh = quad
		mesh.material_override = fence_mat
		mesh.position = Vector3(9.95, 1.0, z - 1.75)
		mesh.rotation_degrees.y = 90.0
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate.add_child(mesh)
		z -= 3.5
		i += 1
	# árboles arbustivos (tronco delgado y copa irregular verde pardo) sobre el talud
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 1717
	for t in 9:
		var tz := 9.0 - t * 3.7 + rnd.randf_range(-0.6, 0.6)
		var tx := 11.6 + rnd.randf_range(-0.6, 1.2)
		b._box(gate, "TreeTrunk%d" % t, Vector3(0.18, 2.2, 0.18), Vector3(tx, 1.2, tz), Color(0.2, 0.14, 0.09), false)
		for k in 3:
			var crown := SphereMesh.new()
			crown.radius = rnd.randf_range(0.8, 1.25)
			crown.height = crown.radius * 1.7
			var crown_mi: MeshInstance3D = b._mesh_node(crown, Color(0.2, 0.3, 0.12).lerp(Color(0.32, 0.26, 0.12), rnd.randf()), 0.0, 0.95)
			crown_mi.name = "TreeCrown%d_%d" % [t, k]
			crown_mi.position = Vector3(tx + rnd.randf_range(-0.5, 0.5), 2.7 + k * 0.4, tz + rnd.randf_range(-0.5, 0.5))
			gate.add_child(crown_mi)
	# mural blanco con círculos azules (la pared del fondo a la izquierda)
	b._box(gate, "MuralWall", Vector3(0.3, 2.6, 34.0), Vector3(-27.0, 1.3, -22.0), Color(0.88, 0.9, 0.9), false, 0.06)
	b._box(gate, "MuralBase", Vector3(0.32, 0.7, 34.0), Vector3(-27.0, 0.35, -22.0), Color(0.1, 0.3, 0.65), false, 0.05)
	for m in 4:
		var disc := CylinderMesh.new()
		disc.top_radius = 0.85
		disc.bottom_radius = 0.85
		disc.height = 0.04
		var disc_mi: MeshInstance3D = b._mesh_node(disc, Color(0.12, 0.34, 0.7) if m % 2 == 0 else Color(0.2, 0.5, 0.8), 0.15)
		disc_mi.name = "MuralCircle%d" % m
		disc_mi.position = Vector3(-26.82, 1.6, -10.0 - m * 8.0)
		disc_mi.rotation_degrees.z = 90.0
		gate.add_child(disc_mi)
	# semáforo en poste amarillo con dos cabezas (como en la foto)
	b._box(gate, "TLPole", Vector3(0.2, 6.2, 0.2), Vector3(4.2, 3.1, 24.0), Color(0.82, 0.68, 0.18), false)
	b._box(gate, "TLArm", Vector3(2.6, 0.12, 0.12), Vector3(2.9, 6.1, 24.0), Color(0.82, 0.68, 0.18), false)
	for hx in [1.9, 3.4]:
		b._box(gate, "TLHead%d" % int(hx * 10.0), Vector3(0.38, 1.0, 0.34), Vector3(hx, 5.6, 24.0), Color(0.12, 0.12, 0.13), false)
		b._box(gate, "TLLamp%d" % int(hx * 10.0), Vector3(0.22, 0.22, 0.05), Vector3(hx, 5.35, 24.2), Color(0.2, 1.0, 0.35), false, 3.0)
	# mototaxi rojo y blanco con toldo (cuerpo, cabina, toldo, tres ruedas)
	var tuk := Node3D.new()
	tuk.name = "Mototaxi"
	tuk.position = Vector3(4.6, 0.0, 14.0)
	tuk.rotation_degrees.y = 200.0
	gate.add_child(tuk)
	b._box(tuk, "Body", Vector3(1.3, 0.7, 2.4), Vector3(0, 0.75, 0), Color(0.85, 0.12, 0.1), false, 0.0, 0.5)
	b._box(tuk, "Cabin", Vector3(1.2, 0.9, 1.4), Vector3(0, 1.45, 0.3), Color(0.95, 0.95, 0.95), false, 0.0, 0.5)
	b._box(tuk, "Canopy", Vector3(1.4, 0.08, 1.7), Vector3(0, 1.95, 0.2), Color(0.1, 0.25, 0.75), false)
	b._box(tuk, "Windshield", Vector3(1.1, 0.7, 0.05), Vector3(0, 1.45, -0.42), Color(0.35, 0.5, 0.6), false, 0.1)
	for wheel_pos in [Vector3(0, 0.28, -1.1), Vector3(-0.62, 0.28, 0.9), Vector3(0.62, 0.28, 0.9)]:
		var tire := CylinderMesh.new()
		tire.top_radius = 0.28
		tire.bottom_radius = 0.28
		tire.height = 0.14
		var tire_mi: MeshInstance3D = b._mesh_node(tire, Color(0.04, 0.04, 0.045))
		tire_mi.name = "Wheel"
		tire_mi.position = wheel_pos
		tire_mi.rotation_degrees.z = 90.0
		tuk.add_child(tire_mi)


## Valla de malla con paneles de vinil blancos y el logo ficticio de Cráter, banderas largas en postes y una guirnalda de banderines.
static func _build_fence(b: Node, gate: Node3D) -> void:
	var x := 9.5
	for k in range(-6, 7):
		var z := k * 5.0
		b._box(gate, "FencePost%d" % (k + 6), Vector3(0.12, 3.0, 0.12), Vector3(x, 1.5, z - 2.5), Color(0.25, 0.27, 0.3), false)
		b._box(gate, "FencePanel%d" % (k + 6), Vector3(0.05, 2.5, 4.8), Vector3(x - 0.02, 1.7, z), Color(0.86, 0.88, 0.9), false, 0.18)
		if k % 2 == 0:
			_emblem(b, gate, Vector3(x - 0.06, 1.8, z), 0.85)
			var text: Label3D = b._label3d(gate, "FenceText%d" % (k + 6), "CRÁTER", Vector3(x - 0.07, 0.62, z), 34, CRATER_BLUE, -PI * 0.5)
			text.outline_size = 0
	# mallas sobre los paneles
	b._box(gate, "FenceTopRail", Vector3(0.08, 0.08, 66.0), Vector3(x - 0.02, 3.0, 0.0), Color(0.3, 0.32, 0.35), false)
	# banderas largas en postes (las "banderolas") con el emblema
	for z in [22.0, 2.0, -18.0]:
		b._box(gate, "FlagPole", Vector3(0.1, 8.0, 0.1), Vector3(x - 0.9, 4.0, z), Color(0.72, 0.72, 0.74), false)
		b._box(gate, "FlagBanner", Vector3(0.04, 4.6, 1.3), Vector3(x - 1.0, 5.4, z + 0.7), ORANGE * 0.8, false, 0.3)
		_emblem(b, gate, Vector3(x - 1.05, 6.4, z + 0.7), 0.42)
	# guirnalda de banderines naranja y blanco
	var i := 0
	var zf := -30.0
	while zf < 30.0:
		var flag: Node3D = b._box(gate, "Pennant%d" % i, Vector3(0.02, 0.45, 0.36), Vector3(x - 0.3, 3.45 - 0.12 * sin(zf * 0.2), zf),
			ORANGE if i % 2 == 0 else Color(0.95, 0.95, 0.95), false, 0.4)
		flag.rotation.x = 0.3
		i += 1
		zf += 1.4


## Logo ficticio de Cráter: anillos concéntricos azul / blanco / azul / blanco vistos de frente (el eje del cilindro es X).
static func _emblem(b: Node, gate: Node3D, pos: Vector3, radius: float) -> void:
	var rings := [[1.0, CRATER_BLUE], [0.78, Color(0.95, 0.95, 0.95)], [0.58, CRATER_BLUE], [0.34, ORANGE], [0.16, Color(0.95, 0.95, 0.95)]]
	for i in rings.size():
		var disc := CylinderMesh.new()
		disc.top_radius = radius * float(rings[i][0])
		disc.bottom_radius = disc.top_radius
		disc.height = 0.03
		var mi: MeshInstance3D = b._mesh_node(disc, rings[i][1], 0.12)
		mi.name = "Emblem%d" % i
		mi.position = pos - Vector3(0.02 * i, 0.0, 0.0)
		mi.rotation_degrees.z = 90.0
		gate.add_child(mi)


## Caseta con techo rojo a un agua; `pos` es el centro del suelo.
static func _booth(b: Node, gate: Node3D, node_name: String, pos: Vector3, size: Vector3) -> void:
	b._box(gate, node_name, size, pos + Vector3(0, size.y * 0.5, 0), Color(0.78, 0.78, 0.76), false, 0.1)
	var roof: Node3D = b._box(gate, node_name + "Roof", Vector3(size.x + 0.9, 0.18, size.z + 0.9),
		pos + Vector3(0, size.y + 0.2, 0), ROOF_RED, false, 0.05)
	roof.rotation.z = deg_to_rad(7.0)


## Techo a dos aguas de teja roja sobre un edificio (la cumbrera corre a lo largo de Z).
static func _gable_roof(b: Node, gate: Node3D, node_name: String, top_center: Vector3, size: Vector3) -> void:
	var angle := deg_to_rad(24.0)
	var half := size.x * 0.5
	var slab_w := half / cos(angle) + 0.5
	for side in [-1.0, 1.0]:
		var slab: Node3D = b._box(gate, "%s%s" % [node_name, "L" if side < 0.0 else "R"], Vector3(slab_w, 0.2, size.z + 1.0),
			top_center + Vector3(side * half * 0.5, half * 0.5 * tan(angle) + 0.1, 0), ROOF_RED, false, 0.04)
		slab.rotation.z = -side * angle


## Paradero techado en primer plano a la derecha (como en la foto): losa, cuatro postes, techo de teja y una banca.
static func _build_shelter(b: Node, gate: Node3D) -> void:
	var c := Vector3(7.6, 0.0, 21.0)
	b._box(gate, "ShelterSlab", Vector3(5.0, 0.2, 2.6), c + Vector3(0, 0.1, 0), Color(0.5, 0.5, 0.5), false)
	for sx in [-2.2, 2.2]:
		for sz in [-1.0, 1.0]:
			b._box(gate, "ShelterPost", Vector3(0.2, 2.7, 0.2), c + Vector3(sx, 1.55, sz), Color(0.58, 0.5, 0.36), false)
	var roof: Node3D = b._box(gate, "ShelterRoof", Vector3(5.6, 0.18, 3.2), c + Vector3(0, 3.0, 0), Color(0.55, 0.28, 0.16), false, 0.05)  # teja terracota
	roof.rotation.z = deg_to_rad(6.0)
	b._box(gate, "ShelterBackWall", Vector3(4.6, 1.5, 0.12), c + Vector3(0, 1.0, 1.1), Color(0.6, 0.6, 0.58), false)
	b._box(gate, "ShelterBench", Vector3(2.8, 0.18, 0.55), c + Vector3(0, 0.55, 0.65), Color(0.66, 0.66, 0.62), false)
	b._box(gate, "ShelterBenchLegs", Vector3(2.6, 0.45, 0.4), c + Vector3(0, 0.3, 0.65), Color(0.5, 0.5, 0.5), false)


## Motos estacionadas junto a la valla (cada una: chasis, asiento, dos ruedas, manubrio y luz trasera roja).
static func _build_motorbikes(b: Node, gate: Node3D) -> void:
	var colors := [Color(0.65, 0.08, 0.06), Color(0.08, 0.08, 0.1), Color(0.1, 0.25, 0.55), Color(0.75, 0.75, 0.78), Color(0.9, 0.5, 0.1)]
	var i := 0
	for spec: Array in [[8.0, 13.0, 25.0], [8.2, 11.0, -20.0], [7.8, 9.2, 15.0], [8.4, 3.0, 70.0], [8.0, 0.8, 80.0], [8.3, -1.4, 65.0], [7.9, -9.0, 100.0]]:
		var moto := Node3D.new()
		moto.name = "Moto%d" % i
		moto.position = Vector3(float(spec[0]), 0.0, float(spec[1]))
		moto.rotation_degrees.y = float(spec[2])
		gate.add_child(moto)
		var paint: Color = colors[i % colors.size()]
		b._box(moto, "Frame", Vector3(0.28, 0.4, 1.3), Vector3(0, 0.55, 0), paint, false, 0.0, 0.4)
		b._box(moto, "Tank", Vector3(0.34, 0.24, 0.5), Vector3(0, 0.82, -0.2), paint, false, 0.0, 0.3)
		b._box(moto, "Seat", Vector3(0.3, 0.12, 0.6), Vector3(0, 0.82, 0.3), Color(0.06, 0.06, 0.07), false)
		b._box(moto, "Handlebar", Vector3(0.7, 0.06, 0.06), Vector3(0, 1.05, -0.6), Color(0.15, 0.15, 0.16), false)
		for z in [-0.62, 0.62]:
			var tire := CylinderMesh.new()
			tire.top_radius = 0.3
			tire.bottom_radius = 0.3
			tire.height = 0.12
			var wheel: MeshInstance3D = b._mesh_node(tire, Color(0.03, 0.03, 0.035))
			wheel.name = "Wheel"
			wheel.position = Vector3(0, 0.3, z)
			wheel.rotation_degrees.z = 90.0
			moto.add_child(wheel)
		b._box(moto, "TailLight", Vector3(0.14, 0.1, 0.04), Vector3(0, 0.78, 0.72), Color(1.0, 0.1, 0.06), false, 4.0)
		i += 1


## Conos, vigilantes con chaleco y casco, un volquete, autos estacionados al fondo y una torre de alta tensión.
static func _build_extras(b: Node, gate: Node3D) -> void:
	for spec: Array in [[2.6, 5.5], [-2.4, 5.8], [3.2, 9.5], [-3.6, 9.2]]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.03
		cone.bottom_radius = 0.22
		cone.height = 0.6
		var cone_mi: MeshInstance3D = b._mesh_node(cone, ORANGE, 0.35)
		cone_mi.name = "Cone"
		cone_mi.position = Vector3(spec[0], 0.3, spec[1])
		gate.add_child(cone_mi)
	for spec: Array in []:  # (sin vigilantes: los muñecos de cápsula naranja se quitaron)
		var guard := Node3D.new()
		guard.name = "Guard"
		guard.position = Vector3(spec[0], 0.0, spec[1])
		gate.add_child(guard)
		var body := CapsuleMesh.new()
		body.radius = 0.24
		body.height = 1.5
		var body_mi: MeshInstance3D = b._mesh_node(body, ORANGE, 0.5)
		body_mi.position = Vector3(0, 0.85, 0)
		guard.add_child(body_mi)
		var helmet := SphereMesh.new()
		helmet.radius = 0.2
		helmet.height = 0.34
		var helmet_mi: MeshInstance3D = b._mesh_node(helmet, Color(0.95, 0.95, 0.9))
		helmet_mi.position = Vector3(0, 1.72, 0)
		guard.add_child(helmet_mi)
	# volquete amarillo parado al fondo, con los faros encendidos
	var truck := Node3D.new()
	truck.name = "DumpTruck"
	truck.position = Vector3(-16.0, 0.0, -34.0)
	truck.rotation_degrees.y = 160.0
	gate.add_child(truck)
	b._box(truck, "Bed", Vector3(3.4, 1.8, 6.0), Vector3(0, 2.6, 1.2), Color(0.9, 0.7, 0.1), false)
	b._box(truck, "Cab", Vector3(3.0, 2.0, 2.2), Vector3(0, 2.6, -3.0), Color(0.9, 0.7, 0.1), false)
	b._box(truck, "Wheels", Vector3(3.8, 2.0, 4.8), Vector3(0, 1.0, 0.0), Color(0.08, 0.08, 0.09), false)
	for x in [-1.0, 1.0]:
		b._box(truck, "Headlight", Vector3(0.5, 0.3, 0.1), Vector3(x, 2.1, -4.15), Color(1.0, 0.95, 0.8), false, 4.0)
	# autos estacionados a lo lejos, a la izquierda
	var n := 0
	for spec: Array in [[-24.0, -12.0, 80.0, Color(0.55, 0.57, 0.6)], [-27.0, -17.0, 100.0, Color(0.6, 0.12, 0.1)], [-22.0, -25.0, 75.0, Color(0.8, 0.8, 0.82)]]:
		var car := Node3D.new()
		car.name = "ParkedCar%d" % n
		car.position = Vector3(spec[0], 0.0, spec[1])
		car.rotation_degrees.y = float(spec[2])
		gate.add_child(car)
		var parked: Node3D = b._model(car, ["auto_trafico", "taxi", "auto_negro"][n % 3], "Model")
		b._tint_vehicle(parked, spec[3])
		b._lamp_pairs(car, 4.5, 0.7, 0.62)
		n += 1
	# torre de alta tensión al fondo a la derecha (la silueta de las fotos)
	var pylon := Node3D.new()
	pylon.name = "ArrivalPylon"
	pylon.position = Vector3(38.0, 0.0, -38.0)
	gate.add_child(pylon)
	var steel := Color(0.22, 0.24, 0.27)
	var h := 30.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var leg: Node3D = b._box(pylon, "Leg", Vector3(0.3, h, 0.3), Vector3(sx * 2.4, h * 0.5, sz * 2.4), steel, false)
			leg.rotation = Vector3(-sz * 0.085, 0.0, sx * 0.085)
	for level in [0.22, 0.5, 0.74]:
		var w := lerpf(2.6, 0.9, level)
		b._box(pylon, "Brace", Vector3(w * 2.0, 0.18, w * 2.0), Vector3(0, h * level, 0), steel, false)
	b._box(pylon, "CrossArm", Vector3(15.0, 0.3, 0.3), Vector3(0, h * 0.8, 0), steel, false)
	b._box(pylon, "Beacon", Vector3(0.4, 0.4, 0.4), Vector3(0, h + 0.4, 0), Color(1.0, 0.1, 0.08), false, 5.0)
