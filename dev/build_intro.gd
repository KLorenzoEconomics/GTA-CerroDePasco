extends RefCounted
## Constructor de la escena Intro (lo llama dev/build_scenes.gd; `b` es ese constructor con los helpers).
##
## Interior de un auto negro viejo, de noche, con Nash sentado en el asiento de atrás (la cámara lo enfoca a él, no al parabrisas):
## lluvia en el cristal (gotas 2D), limpiaparabrisas, luces de la ciudad que pasan (postes, edificios y faros que vienen
## de frente se desplazan hacia atrás con bus_scroller.gd, que sirve para cualquier vehículo), una radio en el tablero y un
## chofer de silueta. El auto avanza -Z.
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
	var vinyl := Color(0.09, 0.08, 0.085)
	# Piso, techo y puertas (la parte baja; arriba van las ventanillas)
	b._box(car, "Floor", Vector3(1.7, 0.1, 3.6), Vector3(0, -0.05, -0.1), Color(0.04, 0.04, 0.045), false, 0.0, 0.9)
	b._box(car, "DoorLowL", Vector3(0.08, 0.78, 3.4), Vector3(-0.85, 0.39, -0.1), vinyl, false)
	b._box(car, "DoorLowR", Vector3(0.08, 0.78, 3.4), Vector3(0.85, 0.39, -0.1), vinyl, false)
	b._box(car, "Roof", Vector3(1.7, 0.08, 3.4), Vector3(0, 1.42, -0.1), Color(0.11, 0.1, 0.1), false)
	b._box(car, "RoofLiner", Vector3(1.4, 0.02, 2.4), Vector3(0, 1.37, -0.1), Color(0.2, 0.17, 0.14), false)
	# Postes: A (parabrisas), B (entre puertas) y C (luneta)
	for x in [-0.85, 0.85]:
		var tag := "L" if x < 0.0 else "R"
		b._box(car, "PillarA" + tag, Vector3(0.09, 0.7, 0.12), Vector3(x, 1.07, -1.55), dark, false)
		b._box(car, "PillarB" + tag, Vector3(0.08, 0.7, 0.14), Vector3(x, 1.07, 0.15), dark, false)
		b._box(car, "PillarC" + tag, Vector3(0.09, 0.7, 0.16), Vector3(x, 1.07, 1.05), dark, false)
	# Parabrisas: marco superior y capó mojado que se ve afuera
	b._box(car, "WindshieldTop", Vector3(1.7, 0.1, 0.1), Vector3(0, 1.38, -1.7), dark, false)
	b._box(car, "Hood", Vector3(1.5, 0.12, 1.6), Vector3(0, 0.78, -2.5), Color(0.02, 0.022, 0.03), false, 0.0, 0.18)
	# Tablero con la radio (de ahí sale la voz del locutor)
	b._box(car, "Dashboard", Vector3(1.64, 0.3, 0.5), Vector3(0, 0.72, -1.45), Color(0.05, 0.045, 0.045), false, 0.0, 0.5)
	b._box(car, "DashTop", Vector3(1.6, 0.06, 0.4), Vector3(0, 0.89, -1.5), Color(0.03, 0.03, 0.035), false, 0.0, 0.4)
	b._box(car, "Radio", Vector3(0.3, 0.11, 0.1), Vector3(0.12, 0.8, -1.2), Color(0.08, 0.08, 0.09), false)
	b._box(car, "RadioDial", Vector3(0.2, 0.035, 0.02), Vector3(0.12, 0.8, -1.14), Color(1.0, 0.7, 0.2), false, 2.2)
	b._box(car, "RadioLed", Vector3(0.02, 0.02, 0.02), Vector3(0.25, 0.84, -1.14), Color(0.3, 1.0, 0.4), false, 3.0)
	# Retrovisor y un rosario colgado (auto viejo)
	b._box(car, "Mirror", Vector3(0.26, 0.07, 0.05), Vector3(0, 1.28, -1.62), dark, false)
	b._box(car, "Rosary", Vector3(0.02, 0.18, 0.02), Vector3(0.06, 1.15, -1.62), Color(0.6, 0.45, 0.2), false)
	# Asientos delanteros: el del chofer (izquierda) con su silueta y el del acompañante, vacío
	b._box(car, "SeatBackL", Vector3(0.5, 0.75, 0.14), Vector3(-0.4, 0.62, -0.5), fabric, false)
	b._box(car, "SeatBackR", Vector3(0.5, 0.75, 0.14), Vector3(0.4, 0.62, -0.5), fabric, false)
	b._box(car, "HeadrestL", Vector3(0.24, 0.2, 0.12), Vector3(-0.4, 1.12, -0.5), fabric, false)
	b._box(car, "HeadrestR", Vector3(0.24, 0.2, 0.12), Vector3(0.4, 1.12, -0.5), fabric, false)
	var torso := CapsuleMesh.new()
	torso.radius = 0.22
	torso.height = 0.85
	var driver: MeshInstance3D = b._mesh_node(torso, Color(0.02, 0.02, 0.025))
	driver.name = "Driver"
	driver.position = Vector3(-0.4, 0.95, -0.78)
	car.add_child(driver)
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.12
	head_mesh.height = 0.24
	var head: MeshInstance3D = b._mesh_node(head_mesh, Color(0.02, 0.02, 0.025))
	head.name = "DriverHead"
	head.position = Vector3(-0.4, 1.4, -0.78)
	car.add_child(head)
	b._box(car, "DriverCap", Vector3(0.28, 0.07, 0.3), Vector3(-0.4, 1.52, -0.8), Color(0.015, 0.015, 0.02), false)
	var wheel_mesh := TorusMesh.new()
	wheel_mesh.inner_radius = 0.16
	wheel_mesh.outer_radius = 0.2
	var wheel: MeshInstance3D = b._mesh_node(wheel_mesh, Color(0.03, 0.03, 0.035))
	wheel.name = "SteeringWheel"
	wheel.position = Vector3(-0.4, 0.98, -1.2)
	wheel.rotation_degrees = Vector3(-62, 0, 0)
	car.add_child(wheel)
	# Asiento de atrás (donde va Nash): banca y respaldo
	b._box(car, "RearSeatBase", Vector3(1.5, 0.14, 0.55), Vector3(0, 0.38, 0.65), fabric, false)
	b._box(car, "RearSeatBack", Vector3(1.5, 0.75, 0.14), Vector3(0, 0.75, 1.0), fabric, false)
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
	# Cámara: intro_level.gd la lleva de plano en plano alrededor de Nash
	var cam := Camera3D.new()
	cam.name = "CarCam"
	cam.position = Vector3(0.32, 1.12, 0.62)
	cam.basis = Basis.looking_at((Vector3(-0.1, 1.0, -2.0) - cam.position).normalized(), Vector3.UP)
	cam.fov = 66.0
	cam.current = true
	root.add_child(cam)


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
