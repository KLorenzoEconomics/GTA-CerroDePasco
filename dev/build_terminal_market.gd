extends RefCounted
## El pasaje del norte del terminal (jirón Amazonas) convertido en una calle de mercado, como en las fotos de reference/terminal/mercado/:
## edificios de cuatro pisos a los dos lados (vidrio espejado verde azulado, ladrillo naranja, pared crema; texturas pintadas con
## Tools/make_terminal_video_textures.py), puestos al pie con mesas, canastas de papas, sacos y ropa colgada, toldos inclinados amarillos y
## blancos sobre la calle, tela y cables cruzados a todas las alturas y el piso de concreto mojado. De noche: focos de sodio bajo los
## toldos y letreros verticales de neón azul (sin texto). Lo llama `TerminalTown._north_passage`; es solo escenografía (la entrada está
## cerrada por una zona de regreso: Nash no pasa de la boca, ver `ReturnPassage` en dev/build_scenes.gd).
##
## Ejes: el pasaje va de la boca (z = -18.7) al fondo (z = -57.5); su eje es x = -1; las paredes interiores están en x = -6.5 y 4.5.

const TOWN_PATH := "res://dev/build_terminal_town.gd"
const AXIS_X := -1.0
const WALL_W := -6.5  # cara interior de la pared oeste
const WALL_E := 4.5  # cara interior de la pared este
const Z_START := -17.5
const Z_END := -57.5

const TARP_YELLOW := Color(0.93, 0.74, 0.1)
const TARP_WHITE := Color(0.86, 0.86, 0.82)
const TARP_BLUE := Color(0.15, 0.32, 0.72)
const GOODS := [Color(0.78, 0.62, 0.4), Color(0.86, 0.55, 0.16), Color(0.45, 0.6, 0.28), Color(0.7, 0.2, 0.18), Color(0.82, 0.76, 0.5)]
const SACKS := [Color(0.2, 0.55, 0.3), Color(0.25, 0.4, 0.78), Color(0.88, 0.86, 0.8), Color(0.85, 0.7, 0.2)]
const GARMENTS := [Color(0.9, 0.47, 0.16), Color(0.78, 0.2, 0.2), Color(0.24, 0.6, 0.33), Color(0.9, 0.87, 0.74), Color(0.93, 0.77, 0.15),
	Color(0.84, 0.47, 0.67), Color(0.24, 0.43, 0.78)]


static func build(b: Node, root: Node3D) -> void:
	var town: GDScript = load(TOWN_PATH)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 1920
	var market := Node3D.new()
	market.name = "Market"
	root.add_child(market)
	_ground(b, market, town)
	_buildings(b, market, town)
	for side in [-1.0, 1.0]:
		_stalls(b, market, town, rnd, side)
	_people(b, market)
	_signs(b, market)
	_cables(b, market, town, rnd)
	_lights(b, market, town)


# ----------------------------------------------------------------------

static func _ground(b: Node, market: Node3D, town: GDScript) -> void:
	var road: Node3D = b._box(market, "PassageRoad", Vector3(11.0, 0.08, 40.0), Vector3(AXIS_X, 0.0, (Z_START + Z_END) / 2.0), Color.WHITE, false, 0.0, 0.2)
	(road.get_child(0) as MeshInstance3D).material_override = town.wet_concrete(b)  # el mismo concreto agrietado del patio (antes la textura estirada a toda la calle se veía lisa)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 515
	for i in 7:  # charcos
		var pos := Vector3(AXIS_X + rnd.randf_range(-2.0, 2.0), 0.06, rnd.randf_range(Z_END + 4.0, Z_START - 4.0))
		var sx := rnd.randf_range(0.9, 2.0)
		var sz := rnd.randf_range(0.8, 1.9)
		town.puddle(b, market, "MarketPuddle%d" % i, pos, sx, sz, rnd.randf() * PI, i)


## Tres edificios por lado (cada uno ocupa un tercio del largo), de distinta altura y fachada, y el edificio del fondo que cierra la calle.
static func _buildings(b: Node, market: Node3D, town: GDScript) -> void:
	var length := (Z_START - Z_END) / 3.0
	var west := [["market_glass", 13.5], ["market_brick", 15.5], ["market_white", 12.5]]
	var east := [["market_white", 14.5], ["market_glass", 12.5], ["market_brick", 16.0]]
	for i in 3:
		var z := Z_START - length * (i + 0.5)
		var w: Array = west[i]
		town.building(b, market, "MarketWest%d" % i, Vector3(6.0, w[1], length), Vector2(WALL_W - 3.0, z), ["+x"], w[0], length, false, Color(0.25, 0.22, 0.2), 0.2)
		var e: Array = east[i]
		town.building(b, market, "MarketEast%d" % i, Vector3(6.0, e[1], length), Vector2(WALL_E + 3.0, z), ["-x"], e[0], length, false, Color(0.25, 0.22, 0.2), 0.2)
	town.building(b, market, "MarketEnd", Vector3(14.0, 14.0, 4.0), Vector2(AXIS_X, Z_END - 2.0), ["+z"], "market_white", 14.0, false, Color(0.25, 0.22, 0.2), 0.2)


## Puestos pegados a una pared (`side` -1 = oeste, 1 = este): mesa con canastas, sacos y cajas, ropa colgada del toldo y el toldo inclinado.
static func _stalls(b: Node, market: Node3D, town: GDScript, rnd: RandomNumberGenerator, side: float) -> void:
	var wall_x := WALL_W if side < 0.0 else WALL_E
	var inward := -side  # hacia el centro de la calle
	var z := Z_START - 3.0
	var n := 0
	while z > Z_END + 4.0:
		var length := rnd.randf_range(4.0, 5.6)
		var zc := z - length / 2.0
		var stall := Node3D.new()
		stall.name = "Stall%s%d" % ["W" if side < 0.0 else "E", n]
		stall.position = Vector3(wall_x + inward * 1.9, 0.0, zc)
		market.add_child(stall)
		# mesa de madera o de plástico azul
		var table_color := Color(0.5, 0.34, 0.18) if (n + int(side)) % 2 == 0 else Color(0.14, 0.3, 0.7)
		b._box(stall, "Table", Vector3(1.5, 0.08, length - 0.4), Vector3(0, 0.82, 0), table_color, true, 0.0, 0.8)
		for lz in [-length / 2.0 + 0.4, length / 2.0 - 0.4]:
			b._box(stall, "Leg", Vector3(1.3, 0.8, 0.06), Vector3(0, 0.4, lz), table_color.darkened(0.3), false, 0.0, 0.8)
		# mercadería: canastas de papas y frutas, sacos y cajas
		var count := int((length - 0.6) / 0.62)
		for k in count:
			var kz := -length / 2.0 + 0.5 + k * 0.62
			var kind := rnd.randi_range(0, 3)
			if kind == 0:  # canasta con papas (cilindro bajo y montículo)
				town.cyl(b, stall, "Basket", 0.27, 0.2, Vector3(0, 0.99, kz), Color(0.55, 0.4, 0.22))
				town.cyl(b, stall, "Goods", 0.22, 0.12, Vector3(0, 1.12, kz), GOODS[rnd.randi() % GOODS.size()])
			elif kind == 1:  # saco apoyado
				var sack: Node3D = b._box(stall, "Sack", Vector3(0.5, 0.12, 0.8), Vector3(0.1, 0.98, kz), SACKS[rnd.randi() % SACKS.size()], false, 0.0, 0.9)
				sack.rotation_degrees.x = rnd.randf_range(-10.0, 10.0)
			elif kind == 2:  # cajón de plástico con frutas
				b._box(stall, "Crate", Vector3(0.5, 0.22, 0.5), Vector3(0, 1.0, kz), Color(0.2, 0.28, 0.5), false, 0.0, 0.8)
				b._box(stall, "Fruit", Vector3(0.44, 0.08, 0.44), Vector3(0, 1.14, kz), GOODS[rnd.randi() % GOODS.size()], false, 0.1, 0.8)
			else:  # bolsas de papa en el piso, junto a la mesa
				b._box(stall, "Bag", Vector3(0.55, 0.7, 0.4), Vector3(inward * 1.15, 0.35, kz), SACKS[rnd.randi() % SACKS.size()], false, 0.0, 0.9)
		# taburete de plástico azul
		b._box(stall, "Stool", Vector3(0.34, 0.4, 0.34), Vector3(-inward * 0.9, 0.2, rnd.randf_range(-length / 3.0, length / 3.0)), Color(0.14, 0.34, 0.8), false)
		# toldo: sale de la pared, inclinado hacia la calle (amarillo, blanco o azul)
		var tarp_color := TARP_YELLOW if (n + (0 if side < 0.0 else 1)) % 3 != 1 else TARP_WHITE
		if n % 5 == 4:
			tarp_color = TARP_BLUE
		var tilt := deg_to_rad(rnd.randf_range(14.0, 22.0))
		var span := 3.7
		var tarp: Node3D = b._box(market, "Tarp%s%d" % ["W" if side < 0.0 else "E", n], Vector3(span, 0.05, length + rnd.randf_range(-0.2, 0.5)),
			Vector3(wall_x + inward * (span / 2.0) * cos(tilt), 3.95 - (span / 2.0) * sin(tilt), zc), tarp_color, false, 0.22, 0.85)
		tarp.rotation.z = tilt if side > 0.0 else -tilt
		var tarp_mi := tarp.get_child(0) as MeshInstance3D
		if tarp_mi != null and tarp_mi.material_override is StandardMaterial3D:
			(tarp_mi.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		# ropa colgada del borde del toldo (como en la foto): tiras de colores
		if n % 2 == 0:
			var hang_x := wall_x + inward * (span * cos(tilt) - 0.1)
			var hang_y := 3.95 - span * sin(tilt)
			var kz2 := -length / 2.0 + 0.3
			while kz2 < length / 2.0 - 0.2:
				var h := rnd.randf_range(0.9, 1.5)
				b._box(market, "Garment", Vector3(0.05, h, 0.3), Vector3(hang_x, hang_y - h / 2.0, zc + kz2), GARMENTS[rnd.randi() % GARMENTS.size()], false, 0.25, 0.9)
				kz2 += rnd.randf_range(0.34, 0.6)
		# foco colgado bajo el toldo
		b._box(market, "StallBulb", Vector3(0.18, 0.12, 0.18), Vector3(wall_x + inward * 1.5, 3.2 - 0.1 * float(n % 3), zc), Color(1.0, 0.82, 0.5), false, 3.2)
		z -= length + rnd.randf_range(0.2, 0.9)
		n += 1


## Gente del mercado: vendedoras detrás de sus mesas (casi quietas, miran alrededor o el celular) y algunos compradores que recorren la calle.
static func _people(b: Node, market: Node3D) -> void:
	var people := Node3D.new()
	people.name = "MarketPeople"
	market.add_child(people)
	var look := [&"idle"]  # sin "look" (Nervously Look Around): cruzaba los brazos de forma rara
	var phone := [&"phone", &"idle"]
	var vendors := [["Vendedora1", "npc_senorita", WALL_W + 0.55, -24.5, 1], ["Vendedor1", "npc_joven", WALL_E - 0.55, -29.5, 2],
		["Vendedora2", "npc_senorita", WALL_E - 0.55, -37.0, 0], ["Vendedora3", "npc_senorita", WALL_W + 0.55, -45.0, 2],
		["Vendedor2", "npc_joven", WALL_W + 0.55, -52.0, 1]]
	for v: Array in vendors:
		var vendor: Node3D = b._walker(people, v[0], v[1], [Vector3(v[2], 0.0, v[3]), Vector3(v[2], 0.0, v[3] - 0.6)], v[4], 0.3, look if v[1] == "npc_senorita" else phone, 1.0)
		vendor.set("pause_chance", 0.95)
		vendor.set("pause_seconds", Vector2(6.0, 12.0))
	var shoppers := [["Comprador1", "npc_joven", 2, 0.1, -27.0, -50.0], ["Compradora1", "npc_senorita", 1, 0.5, -52.0, -28.0],
		["Comprador2", "npc_joven", 0, 0.8, -33.0, -55.0]]
	for sh: Array in shoppers:
		var lane_x := AXIS_X + (0.8 if sh[0] != "Compradora1" else -0.8)
		b._walker(people, sh[0], sh[1], [Vector3(lane_x, 0.0, sh[4]), Vector3(lane_x + 0.5, 0.0, sh[5])], sh[2], sh[3], look, 0.9)


## Letreros verticales de neón azul perpendiculares a las paredes (los de las fotos), sin texto.
static func _signs(b: Node, market: Node3D) -> void:
	for spec: Array in [[WALL_W, 1.0, -26.0, 5.6], [WALL_E, -1.0, -33.0, 6.2], [WALL_W, 1.0, -41.0, 5.8], [WALL_E, -1.0, -49.0, 5.5]]:
		var wall_x: float = spec[0]
		var dir: float = spec[1]
		b._box(market, "VerticalSign", Vector3(0.14, 1.9, 0.7), Vector3(wall_x + dir * 0.5, spec[3], spec[2]), Color(0.1, 0.3, 0.85), false, 1.4, 0.5)
		b._box(market, "VerticalSignBar", Vector3(0.16, 1.5, 0.12), Vector3(wall_x + dir * 0.5, spec[3], spec[2]), Color(0.92, 0.94, 1.0), false, 1.8, 0.5)


## Maraña de cables: tendidos de pared a pared a distintas alturas y tres líneas a lo largo de la calle.
static func _cables(b: Node, market: Node3D, town: GDScript, rnd: RandomNumberGenerator) -> void:
	var z := Z_START - 2.0
	var i := 0
	while z > Z_END + 1.0:
		var y := 8.2 + (i % 4) * 1.15 + rnd.randf_range(-0.2, 0.2)
		for k in rnd.randi_range(1, 3):
			var dz := rnd.randf_range(-0.5, 0.5)
			town.cable(b, market, Vector3(WALL_W - 0.05, y + rnd.randf_range(-0.3, 0.3), z + dz), Vector3(WALL_E + 0.05, y + rnd.randf_range(-0.3, 0.3), z + dz + rnd.randf_range(-1.0, 1.0)), rnd.randf_range(0.4, 1.0))
		z -= rnd.randf_range(2.2, 3.6)
		i += 1
	for dx in [-3.2, -0.6, 2.2]:  # líneas a lo largo
		for seg in 3:
			var z0 := Z_START - 13.0 * seg
			town.cable(b, market, Vector3(AXIS_X + dx, 9.6 + dx * 0.1, z0), Vector3(AXIS_X + dx + rnd.randf_range(-0.3, 0.3), 9.6 + dx * 0.1, z0 - 13.0), 0.7)


## Luz del mercado de noche: dos farolas colgadas (como antes) y cuatro luces cálidas bajo los toldos (sin sombras).
static func _lights(b: Node, market: Node3D, town: GDScript) -> void:
	town.hung_lamp(b, market, "PassageLamp1", Vector3(AXIS_X, 5.6, -26.5), 7.0, 2.4, 18.0)
	town.hung_lamp(b, market, "PassageLamp2", Vector3(AXIS_X, 5.6, -44.5), 7.0, 2.2, 18.0)
	var index := 0
	for z in [-24.0, -33.0, -42.0, -51.0]:
		var light := OmniLight3D.new()
		light.name = "MarketLight%d" % index
		light.position = Vector3(AXIS_X + (-2.6 if index % 2 == 0 else 2.6), 3.0, z)
		light.light_color = Color(1.0, 0.78, 0.42)
		light.light_energy = 2.0
		light.omni_range = 10.0
		light.shadow_enabled = false
		market.add_child(light)
		index += 1
