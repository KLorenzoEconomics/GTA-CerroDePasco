extends RefCounted
## Constructor de la escena Intro (lo llama dev/build_scenes.gd; `b` es ese constructor con los helpers).
##
## Interior de un auto negro viejo, de noche, con Nash sentado en el asiento de atrás (la cámara lo enfoca a él, no al parabrisas):
## lluvia en el cristal (gotas 2D), limpiaparabrisas, luces de la ciudad que pasan (postes, edificios y faros que vienen
## de frente se desplazan hacia atrás con bus_scroller.gd, que sirve para cualquier vehículo), una radio en el tablero y un
## chofer que no se ve (los respaldos delanteros lo tapan). El auto avanza -Z.
## Sobre todo va un velo negro (%Black) que intro_level.gd funde para revelar el auto.

const SCRIPT_DIR := "res://scripts/"
const SPAN := 168.0  # largo del tramo de calle que se repite (bus_scroller.span)


static func build(b: Node) -> void:
	var root := Node3D.new()
	root.name = "Intro"
	root.set_script(load(SCRIPT_DIR + "intro_level.gd"))
	root.set("default_state", 0)  # INTRO
	root.set("show_hud", false)

	_environment(root)
	_car(b, root)
	var outside := Node3D.new()
	outside.name = "Outside"
	outside.set_script(load(SCRIPT_DIR + "bus_scroller.gd"))
	outside.set("span", SPAN)
	root.add_child(outside)
	_street(b, outside)
	_backdrop(b, root)

	var rain: GPUParticles3D = b._rain(root, Vector3(0, 9, -6))
	rain.amount = 700
	(rain.process_material as ParticleProcessMaterial).direction = Vector3(0.0, -1.0, 0.55)  # el auto avanza: llueve inclinado

	# Cristal con gotas (2D) y velo negro encima
	var glass := CanvasLayer.new()
	glass.name = "RainGlass"
	glass.layer = 2
	glass.set_script(load(SCRIPT_DIR + "rain_glass.gd"))
	var vignette := TextureRect.new()
	vignette.name = "Vignette"
	b._ctl_full(vignette)
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.65)])
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	vignette.texture = tex
	glass.add_child(vignette)
	root.add_child(glass)

	var overlay := CanvasLayer.new()
	overlay.name = "Overlay"
	overlay.layer = 3
	var black := ColorRect.new()
	black.name = "Black"
	b._unique(black)
	b._ctl_full(black)
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(black)
	root.add_child(overlay)
	b._save(root, "res://scenes/Intro.tscn")


static func _environment(root: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.015, 0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.10, 0.13, 0.18)
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.035, 0.05, 0.07)
	env.fog_density = 0.016
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	root.add_child(we)


## Interior de un auto negro viejo, con Nash sentado en el asiento de atrás (la cámara lo enfoca a él: rostro, manos y la
## ventana lluviosa; ver intro_level.gd). Un chofer de silueta maneja; la radio del tablero es de donde sale la voz del locutor.
static func _car(b: Node, root: Node3D) -> void:
	var car := Node3D.new()
	car.name = "Car"
	root.add_child(car)
	var dark := Color(0.06, 0.065, 0.075)
	var fabric := Color(0.16, 0.12, 0.1)
	var vinyl_color := Color(0.09, 0.08, 0.085)
	# Materiales de un Toyota Corolla AE92 por dentro, todo en negro y carbón (Tools/make_car_interior_textures.py): terciopelo de los
	# asientos con rombos cosidos en hilo plateado, vinilo de puertas con costura, techo de tela gris oscuro, tablero de plástico con
	# poro, alfombra y rejilla de parlante, con su mapa de normales.
	var mats := {}
	var velour := _tex(mats, "ae92_velour", 2.4, 0.9, Color(0.75, 0.62, 0.55))  # negro con un dejo marrón
	var vinyl := _tex(mats, "ae92_vinyl", 1.3, 0.45, Color(0.8, 0.68, 0.6))
	var liner := _tex(mats, "ae92_headliner", 1.0, 0.95, Color(0.55, 0.5, 0.46), false)
	var plastic := _tex(mats, "ae92_dash", 2.4, 0.4, Color(0.8, 0.72, 0.66))
	var carpet := _tex(mats, "ae92_carpet", 1.6, 0.97, Color(0.7, 0.64, 0.6))
	var grille := _tex(mats, "ae92_grille", 3.0, 0.7, Color.WHITE, false)
	var chrome := StandardMaterial3D.new()  # cromo gastado de las manijas y los marcos
	chrome.albedo_color = Color(0.62, 0.62, 0.66)
	chrome.metallic = 0.85
	chrome.roughness = 0.3
	# Piso, techo y puertas (la parte baja; arriba van las ventanillas)
	_tbox(b, car, "Floor", Vector3(1.7, 0.1, 3.6), Vector3(0, -0.05, -0.1), carpet)
	_tbox(b, car, "Tunnel", Vector3(0.3, 0.14, 3.0), Vector3(0, 0.07, -0.3), carpet)  # túnel de la transmisión
	_tbox(b, car, "DoorLowL", Vector3(0.08, 0.78, 3.4), Vector3(-0.85, 0.39, -0.1), vinyl)
	_tbox(b, car, "DoorLowR", Vector3(0.08, 0.78, 3.4), Vector3(0.85, 0.39, -0.1), vinyl)
	_tbox(b, car, "Roof", Vector3(1.7, 0.08, 3.4), Vector3(0, 1.42, -0.1), liner)
	_tbox(b, car, "RoofLiner", Vector3(1.4, 0.02, 2.4), Vector3(0, 1.37, -0.1), liner)
	_tbox(b, car, "DomeHousing", Vector3(0.22, 0.03, 0.13), Vector3(0, 1.355, -0.1), plastic)
	b._box(car, "DomeLens", Vector3(0.17, 0.012, 0.09), Vector3(0, 1.338, -0.1), Color(1.0, 0.9, 0.7), false, 1.4)
	for x in [-0.4, 0.4]:  # parasoles
		_tbox(b, car, "Visor%s" % ("L" if x < 0.0 else "R"), Vector3(0.36, 0.025, 0.17), Vector3(x, 1.345, -1.52), liner)
	# Puertas por dentro: moldura cromada en la cintura, descansabrazos, manija, manivela del vidrio, bolsillo y parlante
	for x in [-0.8, 0.8]:
		var tag := "L" if x < 0.0 else "R"
		var inward := 1.0 if x < 0.0 else -1.0  # hacia el centro del auto
		_tbox(b, car, "Beltline" + tag, Vector3(0.025, 0.025, 3.3), Vector3(x * 1.05, 0.795, -0.1), chrome)
		_tbox(b, car, "ArmrestFront" + tag, Vector3(0.1, 0.07, 0.5), Vector3(x + inward * 0.03, 0.64, -0.85), vinyl)
		_tbox(b, car, "ArmrestRear" + tag, Vector3(0.1, 0.07, 0.5), Vector3(x + inward * 0.03, 0.64, 0.7), vinyl)
		_tbox(b, car, "DoorPull" + tag, Vector3(0.05, 0.03, 0.15), Vector3(x + inward * 0.04, 0.72, 0.95), chrome)
		_tbox(b, car, "Crank" + tag, Vector3(0.05, 0.035, 0.1), Vector3(x + inward * 0.04, 0.55, 0.3), chrome)
		_tbox(b, car, "CrankKnob" + tag, Vector3(0.04, 0.04, 0.04), Vector3(x + inward * 0.04, 0.55, 0.25), plastic)
		_tbox(b, car, "DoorPocket" + tag, Vector3(0.025, 0.2, 0.55), Vector3(x + inward * 0.045, 0.3, 0.7), carpet)
		_tbox(b, car, "DoorSpeaker" + tag, Vector3(0.02, 0.2, 0.2), Vector3(x + inward * 0.045, 0.2, -0.85), grille)
	# Postes: A (parabrisas), B (entre puertas) y C (luneta), forrados de plástico
	for x in [-0.85, 0.85]:
		var tag := "L" if x < 0.0 else "R"
		_tbox(b, car, "PillarA" + tag, Vector3(0.09, 0.7, 0.12), Vector3(x, 1.07, -1.55), plastic)
		_tbox(b, car, "PillarB" + tag, Vector3(0.08, 0.7, 0.14), Vector3(x, 1.07, 0.15), plastic)
		_tbox(b, car, "PillarC" + tag, Vector3(0.09, 0.7, 0.16), Vector3(x, 1.07, 1.05), plastic)
	# Parabrisas: marco superior y capó mojado que se ve afuera
	_tbox(b, car, "WindshieldTop", Vector3(1.7, 0.1, 0.1), Vector3(0, 1.38, -1.7), plastic)
	b._box(car, "Hood", Vector3(1.5, 0.12, 1.6), Vector3(0, 0.78, -2.5), Color(0.02, 0.022, 0.03), false, 0.0, 0.18)
	# Tablero con la radio (de ahí sale la voz del locutor), el panel de instrumentos, las rejillas y la palanca de cambios
	_tbox(b, car, "Dashboard", Vector3(1.64, 0.3, 0.5), Vector3(0, 0.72, -1.45), plastic)
	_tbox(b, car, "DashTop", Vector3(1.6, 0.06, 0.4), Vector3(0, 0.89, -1.5), plastic)
	_tbox(b, car, "ClusterHood", Vector3(0.46, 0.13, 0.2), Vector3(-0.4, 0.97, -1.38), plastic)
	b._box(car, "ClusterGlow", Vector3(0.34, 0.07, 0.01), Vector3(-0.4, 0.95, -1.27), Color(0.9, 0.5, 0.15), false, 1.2)
	for vx in [-0.1, 0.55, 0.78]:  # rejillas de ventilación
		_tbox(b, car, "Vent%d" % int(vx * 100.0), Vector3(0.14, 0.05, 0.02), Vector3(vx, 0.86, -1.2), grille)
	_tbox(b, car, "Glovebox", Vector3(0.5, 0.02, 0.02), Vector3(0.45, 0.66, -1.2), chrome)
	_tbox(b, car, "Console", Vector3(0.24, 0.3, 0.55), Vector3(0, 0.34, -0.95), plastic)
	_tbox(b, car, "ShifterBoot", Vector3(0.1, 0.06, 0.1), Vector3(0, 0.52, -1.0), carpet)
	_tbox(b, car, "ShifterStick", Vector3(0.02, 0.2, 0.02), Vector3(0, 0.62, -1.0), chrome)
	_tbox(b, car, "ShifterKnob", Vector3(0.045, 0.06, 0.045), Vector3(0, 0.74, -1.0), plastic)
	_tbox(b, car, "Handbrake", Vector3(0.03, 0.03, 0.26), Vector3(0.08, 0.52, -0.65), plastic)
	b._box(car, "Radio", Vector3(0.3, 0.11, 0.1), Vector3(0.12, 0.8, -1.2), Color(0.08, 0.08, 0.09), false)
	_tbox(b, car, "RadioTrim", Vector3(0.34, 0.015, 0.105), Vector3(0.12, 0.865, -1.2), chrome)
	b._box(car, "RadioDial", Vector3(0.2, 0.035, 0.02), Vector3(0.12, 0.8, -1.14), Color(1.0, 0.7, 0.2), false, 2.2)
	b._box(car, "RadioLed", Vector3(0.02, 0.02, 0.02), Vector3(0.25, 0.84, -1.14), Color(0.3, 1.0, 0.4), false, 3.0)
	# Retrovisor y un rosario colgado (auto viejo)
	b._box(car, "Mirror", Vector3(0.26, 0.07, 0.05), Vector3(0, 1.28, -1.62), dark, false)
	b._box(car, "Rosary", Vector3(0.02, 0.18, 0.02), Vector3(0.06, 1.15, -1.62), Color(0.6, 0.45, 0.2), false)
	# Asientos delanteros: dos respaldos altos y anchos que tapan por completo al chofer (el de la izquierda) y sugieren que
	# hay alguien ahí sin enseñarlo (una cabeza de siluetas se leía como un domo). Del techo casi al asiento.
	for x in [-0.4, 0.4]:
		var tag := "L" if x < 0.0 else "R"
		_tbox(b, car, "SeatBack" + tag, Vector3(0.62, 1.12, 0.17), Vector3(x, 0.82, -0.5), velour)
		_tbox(b, car, "SeatBolsterA" + tag, Vector3(0.1, 0.9, 0.2), Vector3(x - 0.3, 0.76, -0.5), velour)  # alas del respaldo
		_tbox(b, car, "SeatBolsterB" + tag, Vector3(0.1, 0.9, 0.2), Vector3(x + 0.3, 0.76, -0.5), velour)
		_tbox(b, car, "Headrest" + tag, Vector3(0.34, 0.26, 0.2), Vector3(x, 1.28, -0.5), velour)
		_tbox(b, car, "SeatCushion" + tag, Vector3(0.62, 0.14, 0.6), Vector3(x, 0.4, -0.85), velour)
		_tbox(b, car, "SeatRail" + tag, Vector3(0.05, 0.05, 0.5), Vector3(x, 0.1, -0.85), chrome)
	_tbox(b, car, "SeatCenterGap", Vector3(0.22, 0.5, 0.12), Vector3(0, 0.55, -0.5), plastic)  # consola entre los asientos
	var wheel_mesh := TorusMesh.new()
	wheel_mesh.inner_radius = 0.16
	wheel_mesh.outer_radius = 0.2
	var wheel: MeshInstance3D = b._mesh_node(wheel_mesh, Color(0.03, 0.03, 0.035))
	wheel.name = "SteeringWheel"
	wheel.position = Vector3(-0.4, 0.98, -1.2)
	wheel.rotation_degrees = Vector3(-62, 0, 0)
	car.add_child(wheel)
	# Asiento de atrás (donde va Nash): banca y respaldo
	_tbox(b, car, "RearSeatBase", Vector3(1.5, 0.14, 0.55), Vector3(0, 0.38, 0.65), velour)
	_tbox(b, car, "RearSeatBack", Vector3(1.5, 0.75, 0.14), Vector3(0, 0.75, 1.0), velour)
	for x in [-0.72, 0.72]:  # alas de la banca (el cuerpo queda "metido" en el asiento)
		_tbox(b, car, "RearBolster%s" % ("L" if x < 0.0 else "R"), Vector3(0.14, 0.62, 0.24), Vector3(x, 0.68, 0.9), velour)
		_tbox(b, car, "RearCushionBolster%s" % ("L" if x < 0.0 else "R"), Vector3(0.14, 0.2, 0.55), Vector3(x, 0.45, 0.65), velour)
	for x in [-0.42, 0.42]:  # reposacabezas de atrás
		_tbox(b, car, "RearHeadrest%s" % ("L" if x < 0.0 else "R"), Vector3(0.3, 0.2, 0.12), Vector3(x, 1.2, 1.0), velour)
	_tbox(b, car, "ParcelShelf", Vector3(1.4, 0.04, 0.4), Vector3(0, 1.02, 1.3), carpet)  # repisa de la luneta con sus parlantes
	for x in [-0.4, 0.4]:
		_tbox(b, car, "ShelfSpeaker%s" % ("L" if x < 0.0 else "R"), Vector3(0.3, 0.012, 0.22), Vector3(x, 1.045, 1.3), grille)
	var belt := _tbox(b, car, "SeatBelt", Vector3(0.07, 0.95, 0.014), Vector3(-0.6, 0.85, 0.92), carpet)  # cinturón cruzado en el asiento de Nash
	belt.rotation_degrees.z = 24.0
	_tbox(b, car, "BeltBuckle", Vector3(0.05, 0.1, 0.03), Vector3(-0.25, 0.46, 0.8), chrome)
	# Nash, sentado atrás junto a la ventanilla izquierda (la cámara de la intro lo enfoca a él, no al parabrisas)
	var nash: Node3D = b._model(car, "nash", "Nash")
	nash.position = Vector3(-0.42, 0.03, 0.7)
	nash.rotation_degrees.y = 10.0  # un poco girado hacia la ventana
	nash.set("rest_anim", &"sit")
	var face_fill := OmniLight3D.new()  # luz fría suave para que el rostro no se pierda en la sombra
	face_fill.name = "FaceFill"
	face_fill.position = Vector3(0.45, 1.3, 0.05)
	face_fill.light_color = Color(0.72, 0.82, 1.0)
	face_fill.light_energy = 0.7
	face_fill.omni_range = 2.2
	car.add_child(face_fill)
	# Luces interiores
	var dome := OmniLight3D.new()
	dome.name = "DomeLight"
	dome.position = Vector3(0, 1.3, -0.1)
	dome.light_color = Color(1.0, 0.85, 0.6)
	dome.light_energy = 0.9
	dome.omni_range = 3.2
	car.add_child(dome)
	var dash_glow := OmniLight3D.new()
	dash_glow.name = "DashGlow"
	dash_glow.position = Vector3(0.1, 0.95, -1.1)
	dash_glow.light_color = Color(1.0, 0.65, 0.25)
	dash_glow.light_energy = 1.0
	dash_glow.omni_range = 2.0
	car.add_child(dash_glow)
	# Limpiaparabrisas: dos brazos que barren el cristal
	var wipers := Node3D.new()
	wipers.name = "Wipers"
	wipers.set_script(load(SCRIPT_DIR + "wipers.gd"))
	car.add_child(wipers)
	for i in 2:
		var pivot := Node3D.new()
		pivot.name = "Wiper%d" % i
		pivot.position = Vector3(-0.5 + i * 0.55, 0.93, -1.66)
		wipers.add_child(pivot)
		b._box(pivot, "Arm", Vector3(0.04, 0.6, 0.025), Vector3(0, 0.3, 0), Color(0.03, 0.03, 0.03), false)
	# Cámara: intro_level.gd la lleva de plano en plano alrededor de Nash, siempre a la altura de sus ojos
	var cam := Camera3D.new()
	cam.name = "CarCam"
	cam.position = Vector3(0.55, 1.16, -0.1)
	cam.basis = Basis.looking_at((Vector3(-0.42, 1.16, 0.65) - cam.position).normalized(), Vector3.UP)
	cam.fov = 66.0
	cam.current = true
	root.add_child(cam)


## Caja con material propio (sin colisión): los materiales con textura se comparten por clave en `mats`.
static func _tbox(b: Node, parent: Node, node_name: String, size: Vector3, pos: Vector3, material: Material) -> Node3D:
	var box: Node3D = b._box(parent, node_name, size, pos, Color.WHITE, false)
	(box.get_node("Mesh") as MeshInstance3D).material_override = material
	return box


## Material con textura de assets/intro/<name>.png (y <name>_n.png si existe), con mapeo triplanar: `tiling` repeticiones por metro.
static func _tex(mats: Dictionary, name: String, tiling: float, roughness: float, tint := Color.WHITE, with_normal := true) -> StandardMaterial3D:
	if mats.has(name):
		return mats[name]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/intro/%s.png" % name) as Texture2D
	m.albedo_color = tint
	m.roughness = roughness
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * tiling
	if with_normal and ResourceLoader.exists("res://assets/intro/%s_n.png" % name):
		m.normal_enabled = true
		m.normal_texture = load("res://assets/intro/%s_n.png" % name) as Texture2D
		m.normal_scale = 0.7
	mats[name] = m
	return m


## Lo que pasa afuera y se desplaza hacia atrás: raya central, postes con farola, edificios, faros de frente y luz que barre.
static func _street(b: Node, outside: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4338
	for i in 24:  # rayas de la calle
		b._box(outside, "Dash%02d" % i, Vector3(0.14, 0.02, 2.2), Vector3(-3.6, -0.78, 10.0 - i * 7.0), Color(0.9, 0.85, 0.6), false, 0.6)
	var lamp_color := Color(1.0, 0.62, 0.28)
	for side in [-1.0, 1.0]:
		var tag := "L" if side < 0.0 else "R"
		for i in 8:  # postes con farola
			var lamp := Node3D.new()
			lamp.name = "Lamp%s%d" % [tag, i]
			lamp.position = Vector3(side * 5.6, 0.0, (12.0 if side < 0.0 else 1.5) - i * 21.0)
			outside.add_child(lamp)
			b._box(lamp, "Pole", Vector3(0.14, 7.4, 0.14), Vector3(0, 2.9, 0), Color(0.05, 0.05, 0.06), false)
			b._box(lamp, "Arm", Vector3(1.2, 0.1, 0.1), Vector3(-side * 0.55, 6.55, 0), Color(0.05, 0.05, 0.06), false)
			b._box(lamp, "Head", Vector3(0.5, 0.14, 0.3), Vector3(-side * 1.1, 6.45, 0), lamp_color, false, 5.0)
			b._glow(lamp, "Glow", Vector3(-side * 1.1, 6.35, 0), 2.4, lamp_color)
			b._streak(lamp, "Reflection", Vector3(-side * 2.6, -0.77, 0), Vector2(1.4, 14.0), lamp_color)
		for i in 10:  # edificios
			var building := Node3D.new()
			building.name = "Building%s%d" % [tag, i]
			var width := rng.randf_range(6.0, 10.0)
			var height := rng.randf_range(5.0, 18.0)
			var depth := rng.randf_range(8.0, 13.0)
			building.position = Vector3(side * (10.0 + width / 2.0 + rng.randf_range(0.0, 5.0)), 0.0, 14.0 - i * 16.8)
			outside.add_child(building)
			var shade := rng.randf_range(0.07, 0.15)
			b._box(building, "Body", Vector3(width, height, depth), Vector3(0, height / 2.0 - 0.8, 0), Color(shade, shade * 0.95, shade * 0.9), false)
			for w in 3:  # ventanas encendidas hacia la calle
				if rng.randf() < 0.75:
					b._box(building, "Window%d" % w, Vector3(0.05, 0.9, 1.1),
						Vector3(-side * (width / 2.0 + 0.03), rng.randf_range(0.8, maxf(height - 1.5, 1.0)), rng.randf_range(-depth / 2.5, depth / 2.5)),
						Color(1.0, 0.85, 0.55), false, rng.randf_range(0.8, 2.0))
	# luces de la ciudad desenfocadas al otro lado de las ventanillas: pasan por la cara de Nash (más a la izquierda, su ventana)
	var bokeh_colors := [Color(1.0, 0.72, 0.4), Color(1.0, 0.9, 0.7), Color(1.0, 0.5, 0.3), Color(0.6, 0.8, 1.0), Color(0.5, 1.0, 0.7)]
	for i in 46:
		var side := -1.0 if i % 3 != 0 else 1.0
		var color: Color = bokeh_colors[rng.randi() % bokeh_colors.size()]
		color.a = 0.45
		b._glow(outside, "Bokeh%02d" % i, Vector3(side * rng.randf_range(5.0, 14.0), rng.randf_range(0.6, 4.2), rng.randf_range(-SPAN, 10.0)),
			rng.randf_range(0.5, 1.4), color)
	for i in 4:  # faros que vienen de frente (más rápidos que el resto del paisaje)
		var car := Node3D.new()
		car.name = "Oncoming%d" % i
		car.position = Vector3(-3.0, -0.2, -10.0 - i * 42.0)
		car.set_meta("extra_speed", 18.0)
		outside.add_child(car)
		for eye in [-0.7, 0.7]:
			b._box(car, "Lamp%d" % int(eye * 10), Vector3(0.28, 0.2, 0.1), Vector3(eye, 0, 0), Color(1, 1, 0.95), false, 9.0)
			b._glow(car, "Glow%d" % int(eye * 10), Vector3(eye, 0, 0.1), 1.8, Color(1.0, 0.97, 0.9))
	for i in 3:  # farolas que barren el interior al pasar
		var light := OmniLight3D.new()
		light.name = "Sweep%d" % i
		light.position = Vector3(-3.4, 3.4, -4.0 - i * 56.0)
		light.light_color = lamp_color
		light.light_energy = 3.0
		light.omni_range = 9.0
		outside.add_child(light)


## Calle mojada, aceras y la ciudad lejana en la ladera (luces fijas).
static func _backdrop(b: Node, root: Node3D) -> void:
	var back := Node3D.new()
	back.name = "Backdrop"
	root.add_child(back)
	b._box(back, "Road", Vector3(16, 0.2, 280), Vector3(0, -0.9, -110), Color(0.035, 0.04, 0.05), false, 0.0, 0.18)
	b._box(back, "SidewalkL", Vector3(7, 0.3, 280), Vector3(-11.5, -0.75, -110), Color(0.05, 0.05, 0.06), false)
	b._box(back, "SidewalkR", Vector3(7, 0.3, 280), Vector3(11.5, -0.75, -110), Color(0.05, 0.05, 0.06), false)
	b._box(back, "Hill", Vector3(340, 46, 14), Vector3(0, 12, -246), Color(0.015, 0.016, 0.02), false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2338
	var colors := [Color(1.0, 0.8, 0.5), Color(1.0, 0.95, 0.85), Color(1.0, 0.45, 0.3), Color(0.6, 0.8, 1.0)]
	for i in 90:
		var color: Color = colors[rng.randi() % colors.size()]
		var pos := Vector3(rng.randf_range(-140.0, 140.0), rng.randf_range(0.5, 28.0), -238.0)
		b._box(back, "City%02d" % i, Vector3(0.8, 0.8, 0.3), pos, color, false, 4.0)
		if i % 3 == 0:
			b._glow(back, "CityGlow%02d" % i, pos + Vector3(0, 0, 0.3), 5.0, color)
