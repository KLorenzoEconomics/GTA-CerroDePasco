extends Node
## Genera las escenas base (.tscn) por código: Player, UI, MainMenu, Terminal, Taxi y Paragsha.
## Ejecutar:  Godot --headless --path . res://dev/Builder.tscn
## ADVERTENCIA: sobrescribe scenes/*.tscn. Si editaste una escena a mano en el editor, no lo corras.

const SCRIPT_DIR := "res://scripts/"

var _mats: Dictionary = {}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/ui")
	_build_ui_subtitles()
	_build_ui_hud()
	_build_ui_choices()
	_build_player()
	_build_main_menu()
	_build_terminal()
	_build_taxi()
	_build_paragsha()
	print("build_scenes: listo")
	get_tree().quit()


# ======================================================================
# Utilidades
# ======================================================================

func _save(root: Node, path: String) -> void:
	_own(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	if err != OK:
		push_error("No se pudo guardar %s (error %d)" % [path, err])
		get_tree().quit(1)
	else:
		print("  guardado ", path)
	root.free()


func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		if child.scene_file_path == "":  # los hijos de una escena instanciada no se tocan
			_own(child, root)


func _mat(color: Color, emission := 0.0, roughness := 0.7, unshaded := false) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [color, emission, roughness, unshaded]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emission
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


func _mesh_node(mesh: Mesh, color: Color, emission := 0.0, roughness := 0.7) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.material_override = _mat(color, emission, roughness)
	return mi


func _box(parent: Node, node_name: String, size: Vector3, pos: Vector3, color: Color,
		solid := true, emission := 0.0, roughness := 0.7) -> Node3D:
	var body: Node3D = StaticBody3D.new() if solid else Node3D.new()
	body.name = node_name
	body.position = pos
	var mesh := BoxMesh.new()
	mesh.size = size
	body.add_child(_mesh_node(mesh, color, emission, roughness))
	if solid:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
	parent.add_child(body)
	return body


func _wall(parent: Node, node_name: String, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)


func _npc(parent: Node, node_name: String, pos: Vector3, color: Color, payoff_text := "") -> Node3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	var mi := _mesh_node(capsule, color)
	mi.position.y = 0.85
	body.add_child(mi)
	var head := SphereMesh.new()
	head.radius = 0.2
	head.height = 0.4
	var head_mi := _mesh_node(head, Color(0.75, 0.55, 0.42))
	head_mi.name = "Head"
	head_mi.position.y = 1.85
	body.add_child(head_mi)
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	cs.shape = shape
	cs.position.y = 0.85
	body.add_child(cs)
	if payoff_text != "":
		body.set_meta("payoff_text", payoff_text)
		body.add_to_group("payoffs", true)
	parent.add_child(body)
	return body


func _label3d(parent: Node, node_name: String, text: String, pos: Vector3, size := 64,
		color := Color.WHITE, rot_y := 0.0) -> Label3D:
	var l := Label3D.new()
	l.name = node_name
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_size = 12
	parent.add_child(l)
	return l


func _interactable(parent: Node, node_name: String, node_id: String, pos: Vector3, size: Vector3,
		prompt := "E – Interactuar", auto := false, single := false) -> Area3D:
	var area := Area3D.new()
	area.name = node_name
	area.set_script(load(SCRIPT_DIR + "interactable.gd"))
	area.set("dialogue_node", node_id)
	area.set("prompt_text", prompt)
	area.set("auto_trigger", auto)
	area.set("single_use", single)
	area.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	area.add_child(cs)
	parent.add_child(area)
	return area


func _lamp(parent: Node, node_name: String, pos: Vector3, energy := 2.0, rng := 16.0,
		color := Color(1.0, 0.62, 0.25)) -> void:
	var post := CylinderMesh.new()
	post.top_radius = 0.08
	post.bottom_radius = 0.1
	post.height = pos.y
	var post_mi := _mesh_node(post, Color(0.12, 0.12, 0.13))
	post_mi.name = node_name + "Post"
	post_mi.position = Vector3(pos.x, pos.y / 2.0, pos.z)
	parent.add_child(post_mi)
	var light := OmniLight3D.new()  # sin sombras: presupuesto para GPU integrada
	light.name = node_name
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = rng
	light.shadow_enabled = false
	parent.add_child(light)


func _world(parent: Node) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.035, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.10, 0.16, 0.20)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true  # niebla exponencial simple, no volumétrica
	env.fog_light_color = Color(0.10, 0.18, 0.20)
	env.fog_density = 0.022
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	parent.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.45, 0.6, 0.9)
	moon.light_energy = 0.25
	moon.rotation_degrees = Vector3(-55, 30, 0)
	moon.shadow_enabled = true  # única luz con sombra
	parent.add_child(moon)


func _rain(parent: Node, pos: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.name = "Rain"
	p.amount = 800
	p.lifetime = 1.0
	p.preprocess = 1.0
	p.local_coords = false
	p.position = pos
	p.visibility_aabb = AABB(Vector3(-22, -30, -22), Vector3(44, 34, 44))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18, 0.5, 18)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 2.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3(0, -6, 0)
	p.process_material = pm
	var streak := BoxMesh.new()
	streak.size = Vector3(0.015, 0.5, 0.015)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.7, 0.8, 0.95, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = m
	p.draw_pass_1 = streak
	p.add_to_group("rain", true)
	parent.add_child(p)


func _ctl_full(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)


## Ancla un control abajo al centro con ancho fijo.
func _anchor_bottom_center(c: Control, width: float, top: float, bottom: float) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = -width / 2.0
	c.offset_right = width / 2.0
	c.offset_top = top
	c.offset_bottom = bottom
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _style_label(l: Label, size: int, color := Color.WHITE, outline := 6) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", outline)


func _unique(n: Node) -> void:
	n.unique_name_in_owner = true


# ======================================================================
# UI
# ======================================================================

func _build_ui_subtitles() -> void:
	var root := CanvasLayer.new()
	root.name = "Subtitles"
	root.layer = 10
	root.set_script(load(SCRIPT_DIR + "ui/subtitles.gd"))
	var ctl := Control.new()
	ctl.name = "Root"
	_ctl_full(ctl)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctl)

	var box := VBoxContainer.new()
	box.name = "SubtitleBox"
	_unique(box)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_bottom_center(box, 1000.0, -170.0, -50.0)
	ctl.add_child(box)
	var speaker := Label.new()
	speaker.name = "SpeakerLabel"
	_unique(speaker)
	speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(speaker, 22, Color(1.0, 0.85, 0.3))
	box.add_child(speaker)
	var line := Label.new()
	line.name = "LineLabel"
	_unique(line)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(line, 28)
	box.add_child(line)

	var screen := Label.new()
	screen.name = "ScreenTextLabel"
	_unique(screen)
	_ctl_full(screen)
	screen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	screen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(screen, 44, Color.WHITE, 10)
	ctl.add_child(screen)
	_save(root, "res://scenes/ui/Subtitles.tscn")


func _build_ui_hud() -> void:
	var root := CanvasLayer.new()
	root.name = "HUD"
	root.layer = 5
	root.set_script(load(SCRIPT_DIR + "ui/hud.gd"))
	var ctl := Control.new()
	ctl.name = "Root"
	_ctl_full(ctl)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctl)

	var top_left := VBoxContainer.new()
	top_left.name = "TopLeft"
	top_left.position = Vector2(24, 20)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(top_left)
	var caption := Label.new()
	caption.name = "ObjectiveCaption"
	caption.text = "OBJETIVO"
	_style_label(caption, 14, Color(0.7, 0.75, 0.8), 4)
	top_left.add_child(caption)
	var objective := Label.new()
	objective.name = "ObjectiveLabel"
	_unique(objective)
	_style_label(objective, 26, Color(1.0, 0.85, 0.3))
	top_left.add_child(objective)
	var memory := Label.new()
	memory.name = "MemoryLabel"
	_unique(memory)
	memory.position = Vector2(24, 110)
	_style_label(memory, 22, Color(0.9, 0.9, 0.9))
	ctl.add_child(memory)

	var prompt := Label.new()
	prompt.name = "PromptLabel"
	_unique(prompt)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_bottom_center(prompt, 600.0, -250.0, -210.0)
	_style_label(prompt, 30, Color.WHITE, 8)
	ctl.add_child(prompt)

	var thermo_box := VBoxContainer.new()
	thermo_box.name = "ThermoBox"
	thermo_box.anchor_left = 1.0
	thermo_box.anchor_right = 1.0
	thermo_box.offset_left = -284.0
	thermo_box.offset_right = -24.0
	thermo_box.offset_top = 20.0
	thermo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(thermo_box)
	var thermo_caption := Label.new()
	thermo_caption.name = "ThermoCaption"
	thermo_caption.text = "TERMÓMETRO SOCIAL"
	thermo_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(thermo_caption, 14, Color(0.7, 0.75, 0.8), 4)
	thermo_box.add_child(thermo_caption)
	var bar := ProgressBar.new()
	bar.name = "ThermoBar"
	_unique(bar)
	bar.custom_minimum_size = Vector2(260, 16)
	bar.max_value = 100.0
	bar.show_percentage = false
	thermo_box.add_child(bar)
	_save(root, "res://scenes/ui/HUD.tscn")


func _build_ui_choices() -> void:
	var root := CanvasLayer.new()
	root.name = "Choices"
	root.layer = 20
	root.set_script(load(SCRIPT_DIR + "ui/choices.gd"))
	var ctl := Control.new()
	ctl.name = "Root"
	_ctl_full(ctl)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctl)

	var panel := PanelContainer.new()
	panel.name = "ChoicesPanel"
	_unique(panel)
	_anchor_bottom_center(panel, 900.0, -360.0, -150.0)
	ctl.add_child(panel)
	var inner := VBoxContainer.new()
	inner.name = "Inner"
	inner.add_theme_constant_override("separation", 10)
	panel.add_child(inner)
	var time_bar := ProgressBar.new()
	time_bar.name = "TimeBar"
	_unique(time_bar)
	time_bar.custom_minimum_size = Vector2(0, 14)
	time_bar.show_percentage = false
	inner.add_child(time_bar)
	var buttons := VBoxContainer.new()
	buttons.name = "ButtonBox"
	_unique(buttons)
	buttons.add_theme_constant_override("separation", 8)
	inner.add_child(buttons)
	_save(root, "res://scenes/ui/Choices.tscn")


# ======================================================================
# Jugador
# ======================================================================

func _build_player() -> void:
	var root := CharacterBody3D.new()
	root.name = "Player"
	root.set_script(load(SCRIPT_DIR + "player.gd"))
	root.collision_layer = 2  # el jugador vive en la capa 2; el mundo en la 1
	root.collision_mask = 1

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	cs.shape = shape
	cs.position.y = 0.9
	root.add_child(cs)

	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.34
	body_mesh.height = 1.6
	var body := _mesh_node(body_mesh, Color(0.10, 0.10, 0.13))  # gabardina oscura
	body.name = "Coat"
	body.position.y = 0.8
	visual.add_child(body)
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.2
	head_mesh.height = 0.4
	var head := _mesh_node(head_mesh, Color(0.78, 0.6, 0.48))
	head.name = "Head"
	head.position.y = 1.78
	visual.add_child(head)
	var nose := _box(visual, "FacingMarker", Vector3(0.1, 0.1, 0.15), Vector3(0, 1.78, -0.22),
		Color(0.9, 0.7, 0.2), false)
	nose.name = "FacingMarker"

	var yaw := Node3D.new()
	yaw.name = "CameraYaw"
	yaw.position.y = 1.5
	root.add_child(yaw)
	var pitch := Node3D.new()
	pitch.name = "CameraPitch"
	pitch.rotation.x = -0.25
	yaw.add_child(pitch)
	var arm := SpringArm3D.new()
	arm.name = "Arm"
	arm.spring_length = 3.5
	arm.margin = 0.2
	arm.collision_mask = 1
	pitch.add_child(arm)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	cam.fov = 70.0
	arm.add_child(cam)

	var vision := Node.new()
	vision.name = "EquilibriumVision"
	vision.set_script(load(SCRIPT_DIR + "equilibrium_vision.gd"))
	root.add_child(vision)
	_rain(root, Vector3(0, 12, 0))
	_save(root, "res://scenes/Player.tscn")


func _spawn_player(parent: Node, pos: Vector3) -> void:
	var player: Node3D = (load("res://scenes/Player.tscn") as PackedScene).instantiate()
	player.name = "Player"
	player.position = pos
	parent.add_child(player)


# ======================================================================
# Menú principal
# ======================================================================

func _build_main_menu() -> void:
	var root := Control.new()
	root.name = "MainMenu"
	_ctl_full(root)
	root.set_script(load(SCRIPT_DIR + "main_menu.gd"))

	var bg := ColorRect.new()
	bg.name = "Background"
	_ctl_full(bg)
	bg.color = Color(0.03, 0.05, 0.07)
	root.add_child(bg)

	var rain := CPUParticles2D.new()
	rain.name = "Rain"
	rain.position = Vector2(640, -20)
	rain.amount = 220
	rain.lifetime = 1.0
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(720, 4)
	rain.direction = Vector2(0.15, 1)
	rain.spread = 2.0
	rain.gravity = Vector2.ZERO
	rain.initial_velocity_min = 750.0
	rain.initial_velocity_max = 950.0
	rain.particle_flag_align_y = true
	rain.color = Color(0.6, 0.75, 0.95, 0.45)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE])
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.width = 2
	tex.height = 26
	rain.texture = tex
	root.add_child(rain)

	var title := Label.new()
	title.name = "Title"
	title.text = "GRAND THEORY AUTO"
	title.position = Vector2(0, 110)
	title.size = Vector2(1280, 90)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 72, Color(1.0, 0.85, 0.3), 12)
	title.anchor_right = 1.0
	title.offset_right = 0.0
	root.add_child(title)
	var subtitle := Label.new()
	subtitle.name = "Subtitle"
	subtitle.text = "CERRO DE PASCO"
	subtitle.position = Vector2(0, 200)
	subtitle.size = Vector2(1280, 70)
	subtitle.anchor_right = 1.0
	subtitle.offset_right = 0.0
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(subtitle, 52, Color.WHITE, 10)
	root.add_child(subtitle)
	var tagline := Label.new()
	tagline.name = "Tagline"
	tagline.text = "Misión única: Equilibrio a 4,338 metros"
	tagline.position = Vector2(0, 275)
	tagline.size = Vector2(1280, 30)
	tagline.anchor_right = 1.0
	tagline.offset_right = 0.0
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(tagline, 22, Color(0.7, 0.8, 0.9), 4)
	root.add_child(tagline)

	var buttons := VBoxContainer.new()
	buttons.name = "Buttons"
	buttons.anchor_left = 0.5
	buttons.anchor_right = 0.5
	buttons.anchor_top = 0.5
	buttons.anchor_bottom = 0.5
	buttons.offset_left = -130.0
	buttons.offset_right = 130.0
	buttons.offset_top = 40.0
	buttons.offset_bottom = 170.0
	buttons.add_theme_constant_override("separation", 14)
	root.add_child(buttons)
	var play := Button.new()
	play.name = "PlayButton"
	_unique(play)
	play.text = "JUGAR"
	play.custom_minimum_size = Vector2(260, 56)
	play.add_theme_font_size_override("font_size", 28)
	buttons.add_child(play)
	var quit := Button.new()
	quit.name = "QuitButton"
	_unique(quit)
	quit.text = "SALIR"
	quit.custom_minimum_size = Vector2(260, 48)
	quit.add_theme_font_size_override("font_size", 22)
	buttons.add_child(quit)

	var credit := Label.new()
	credit.name = "Credit"
	credit.text = "Un juego de Kevin Adolfo Lorenzo Condor"
	credit.anchor_left = 0.0
	credit.anchor_right = 1.0
	credit.anchor_top = 1.0
	credit.anchor_bottom = 1.0
	credit.offset_top = -50.0
	credit.offset_bottom = -16.0
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(credit, 18, Color(0.7, 0.75, 0.8), 4)
	root.add_child(credit)
	_save(root, "res://scenes/MainMenu.tscn")


# ======================================================================
# L_Terminal
# ======================================================================

func _build_terminal() -> void:
	var root := Node3D.new()
	root.name = "Terminal"
	root.set_script(load(SCRIPT_DIR + "level.gd"))
	root.set("default_state", 0)  # INTRO
	_world(root)

	var asphalt := Color(0.07, 0.09, 0.11)
	_box(root, "Ground", Vector3(60, 0.4, 80), Vector3(0, -0.2, 0), asphalt, true, 0.0, 0.25)
	_box(root, "Platform", Vector3(14, 0.3, 50), Vector3(-17, 0.15, 0), Color(0.18, 0.2, 0.22))
	# Límites invisibles del área jugable (~60 x 80 m)
	_wall(root, "WallN", Vector3(60, 6, 1), Vector3(0, 3, -40.5))
	_wall(root, "WallS", Vector3(60, 6, 1), Vector3(0, 3, 40.5))
	_wall(root, "WallE", Vector3(1, 6, 80), Vector3(30.5, 3, 0))
	_wall(root, "WallW", Vector3(1, 6, 80), Vector3(-30.5, 3, 0))

	# Dos buses en el andén
	_box(root, "Bus1", Vector3(3.2, 3.2, 12), Vector3(-17, 1.9, -12), Color(0.15, 0.25, 0.5))
	_box(root, "Bus2", Vector3(3.2, 3.2, 12), Vector3(-17, 1.9, 10), Color(0.6, 0.15, 0.12))
	_label3d(root, "Bus1Sign", "LIMA", Vector3(-15.3, 3.0, -12), 60, Color.WHITE, PI / 2.0)
	_label3d(root, "Bus2Sign", "HUANCAYO", Vector3(-15.3, 3.0, 10), 60, Color.WHITE, PI / 2.0)

	# Carpas amarillas de comida
	var tents := [Vector3(10, 1.5, 18), Vector3(10, 1.5, 10), Vector3(10, 1.5, 2), Vector3(18, 1.5, 14)]
	for i in tents.size():
		_box(root, "Tent%d" % (i + 1), Vector3(5, 3, 4), tents[i], Color(0.95, 0.75, 0.1), true, 0.15)

	# Puesto de anticuchos + anticuchera
	_box(root, "AnticuchoStand", Vector3(2.4, 1.0, 1.0), Vector3(5.5, 0.5, 26), Color(0.35, 0.2, 0.12), true, 0.1)
	_npc(root, "Anticuchera", Vector3(5.5, 0, 27.4), Color(0.8, 0.3, 0.3))
	_interactable(root, "InteractAnticuchera", "TERM_ANTICUCHERA", Vector3(5.5, 1.5, 26), Vector3(5, 3, 5), "E – Hablar")

	# Quiosco de periódicos
	_box(root, "Kiosk", Vector3(2.5, 2.5, 2.0), Vector3(-3, 1.25, 22), Color(0.2, 0.45, 0.35))
	_box(root, "KioskHeadline1", Vector3(0.9, 0.6, 0.05), Vector3(-3.7, 1.7, 20.95), Color(0.9, 0.9, 0.8), false, 0.2)
	_label3d(root, "KioskTitle", "¡PARAN A LAS 6!", Vector3(-3, 3.0, 20.9), 40)
	_interactable(root, "InteractQuiosco", "TERM_QUIOSCO", Vector3(-3, 1.5, 21), Vector3(5, 3, 5), "E – Mirar")

	# Tres jaladores + trigger automático
	_npc(root, "Jalador1", Vector3(-2, 0, 6), Color(0.85, 0.5, 0.1), "Lima = ?")
	_npc(root, "Jalador2", Vector3(0, 0, 5), Color(0.2, 0.55, 0.3), "Huancayo = ?")
	_npc(root, "Jalador3", Vector3(2, 0, 6), Color(0.3, 0.35, 0.8), "Yanahuanca = ?")
	_interactable(root, "TriggerJaladores", "TERM_JALADORES", Vector3(0, 1.5, 10), Vector3(14, 3, 3),
		"", true, true)

	# Taxi + salida a la calle
	_box(root, "TaxiBody", Vector3(1.9, 0.9, 4.4), Vector3(0, 0.75, -34), Color(0.9, 0.9, 0.92))
	_box(root, "TaxiCabin", Vector3(1.7, 0.8, 2.4), Vector3(0, 1.55, -34.3), Color(0.85, 0.88, 0.9), false)
	_box(root, "TaxiSign", Vector3(0.7, 0.25, 0.3), Vector3(0, 2.1, -34.3), Color(1.0, 0.85, 0.2), false, 1.0)
	_label3d(root, "TaxiLabel", "TAXI", Vector3(0, 2.7, -34.3), 50, Color(1.0, 0.85, 0.2))
	_interactable(root, "InteractTaxi", "TERM_TAXI", Vector3(0, 1.5, -31), Vector3(6, 3, 5), "E – Tomar el taxi", false, true)

	# Farolas sodio
	_lamp(root, "Lamp1", Vector3(-5, 5, 24))
	_lamp(root, "Lamp2", Vector3(5, 5, 4))
	_lamp(root, "Lamp3", Vector3(-5, 5, -16))
	_lamp(root, "Lamp4", Vector3(2, 5, -30))

	_spawn_player(root, Vector3(0, 0.1, 33))
	_save(root, "res://scenes/Terminal.tscn")


# ======================================================================
# L_Taxi
# ======================================================================

func _build_taxi() -> void:
	var root := Node3D.new()
	root.name = "Taxi"
	root.set_script(load(SCRIPT_DIR + "taxi_level.gd"))
	root.set("default_state", 2)  # TAXI
	_world(root)

	var pts: Array[Vector3] = [
		Vector3(0, 0, 0), Vector3(0, 0, -90), Vector3(-25, 3, -170), Vector3(-30, 8, -250),
		Vector3(10, 14, -330), Vector3(60, 16, -390), Vector3(110, 12, -430), Vector3(150, 10, -500),
	]
	var curve := Curve3D.new()
	for i in pts.size():
		var tangent: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) * 0.25
		curve.add_point(pts[i], -tangent, tangent)
	var length := curve.get_baked_length()

	_box(root, "Ground", Vector3(900, 1, 1100), Vector3(80, -14, -250), Color(0.04, 0.05, 0.06), false)

	# Carretera: solo a lo largo del spline (MultiMesh = pocos draw calls)
	var step := 6.0
	var count := int(length / step)
	var road := MultiMesh.new()
	road.transform_format = MultiMesh.TRANSFORM_3D
	var road_mesh := BoxMesh.new()
	road_mesh.size = Vector3(8, 0.3, 6.4)
	road.mesh = road_mesh
	road.instance_count = count
	var rails := MultiMesh.new()
	rails.transform_format = MultiMesh.TRANSFORM_3D
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.3, 0.9, 6.0)
	rails.mesh = rail_mesh
	rails.instance_count = count * 2
	for i in count:
		var p0 := curve.sample_baked(i * step)
		var p1 := curve.sample_baked(i * step + 3.0)
		var basis := Basis.looking_at((p1 - p0).normalized(), Vector3.UP)
		road.set_instance_transform(i, Transform3D(basis, p0 - Vector3(0, 0.15, 0)))
		rails.set_instance_transform(i * 2, Transform3D(basis, p0 + basis.x * 4.2 + Vector3(0, 0.45, 0)))
		rails.set_instance_transform(i * 2 + 1, Transform3D(basis, p0 - basis.x * 4.2 + Vector3(0, 0.45, 0)))
	var road_node := MultiMeshInstance3D.new()
	road_node.name = "Road"
	road_node.multimesh = road
	road_node.material_override = _mat(Color(0.07, 0.08, 0.1), 0.0, 0.2)
	root.add_child(road_node)
	var rail_node := MultiMeshInstance3D.new()
	rail_node.name = "Rails"
	rail_node.multimesh = rails
	rail_node.material_override = _mat(Color(0.8, 0.8, 0.82), 0.1)
	root.add_child(rail_node)

	# Castillo de Lourdes (a ~22 % del recorrido)
	var castle_at := length * 0.22
	var cp := curve.sample_baked(castle_at)
	var cdir := (curve.sample_baked(castle_at + 3.0) - cp).normalized()
	var cright := cdir.cross(Vector3.UP).normalized()
	var castle := Node3D.new()
	castle.name = "CastilloDeLourdes"
	castle.position = cp + cright * 48.0
	root.add_child(castle)
	_box(castle, "Keep", Vector3(16, 26, 16), Vector3(0, 13, 0), Color(0.22, 0.2, 0.2), false, 0.0)
	_box(castle, "TowerA", Vector3(7, 34, 7), Vector3(-11, 17, -6), Color(0.25, 0.22, 0.22), false)
	_box(castle, "TowerB", Vector3(7, 30, 7), Vector3(11, 15, 5), Color(0.25, 0.22, 0.22), false)
	_box(castle, "Windows", Vector3(10, 3, 0.2), Vector3(0, 14, 8.1), Color(1.0, 0.7, 0.3), false, 1.2)
	_label3d(castle, "CastleLabel", "CASTILLO DE LOURDES", Vector3(0, 36, 0), 90, Color(1, 0.8, 0.4))

	# Paso elevado con el volquete (a ~62 %)
	var over_at := length * 0.62
	var op := curve.sample_baked(over_at)
	var odir := (curve.sample_baked(over_at + 3.0) - op).normalized()
	var obasis := Basis.looking_at(odir, Vector3.UP)
	var over := Node3D.new()
	over.name = "VolquetePass"
	over.transform = Transform3D(obasis, op)
	root.add_child(over)
	_box(over, "PillarL", Vector3(1.6, 9, 1.6), Vector3(-8, 4.5, 0), Color(0.3, 0.3, 0.32), false)
	_box(over, "PillarR", Vector3(1.6, 9, 1.6), Vector3(8, 4.5, 0), Color(0.3, 0.3, 0.32), false)
	_box(over, "Deck", Vector3(20, 0.8, 12), Vector3(0, 9.4, 0), Color(0.3, 0.3, 0.32), false)
	var truck := _box(over, "Volquete", Vector3(3.6, 3.4, 9), Vector3(0, 11.5, 0), Color(0.9, 0.5, 0.1), false, 0.3)
	truck.rotation.y = PI / 2.0

	# Garita de Cráter (final del recorrido)
	var ep := curve.sample_baked(length)
	var edir := (ep - curve.sample_baked(length - 3.0)).normalized()
	var gate := Node3D.new()
	gate.name = "Garita"
	gate.transform = Transform3D(Basis.looking_at(edir, Vector3.UP), ep + edir * 14.0)
	root.add_child(gate)
	_box(gate, "Building", Vector3(14, 5, 8), Vector3(0, 2.5, 0), Color(0.25, 0.3, 0.32), false, 0.05)
	_box(gate, "SignBoard", Vector3(12, 1.4, 0.3), Vector3(0, 5.8, 4.2), Color(0.1, 0.1, 0.12), false)
	_label3d(gate, "GaritaSign", "CÍA. MINERA CRÁTER S.A.A.", Vector3(0, 5.8, 4.5), 60, Color(1, 0.85, 0.3))

	# Taxi sobre el spline
	var path := Path3D.new()
	path.name = "TaxiPath"
	path.curve = curve
	root.add_child(path)
	var follow := PathFollow3D.new()
	follow.name = "TaxiFollow"
	follow.set_script(load(SCRIPT_DIR + "taxi_mover.gd"))
	follow.loop = false
	var speed_curve := Curve.new()
	speed_curve.add_point(Vector2(0.0, 0.5))
	speed_curve.add_point(Vector2(0.1, 1.0))
	speed_curve.add_point(Vector2(0.3, 0.7))
	speed_curve.add_point(Vector2(0.55, 1.0))
	speed_curve.add_point(Vector2(0.9, 0.8))
	speed_curve.add_point(Vector2(1.0, 0.3))
	follow.set("speed_curve", speed_curve)
	path.add_child(follow)
	_box(follow, "TaxiBody", Vector3(1.9, 0.9, 4.4), Vector3(0, 0.75, 0), Color(0.92, 0.92, 0.94), false)
	_box(follow, "TaxiCabin", Vector3(1.7, 0.8, 2.4), Vector3(0, 1.55, 0.3), Color(0.85, 0.88, 0.9), false)
	_box(follow, "TaxiSign", Vector3(0.7, 0.25, 0.3), Vector3(0, 2.1, 0.3), Color(1.0, 0.85, 0.2), false, 1.0)
	var headlight := SpotLight3D.new()
	headlight.name = "Headlights"
	headlight.position = Vector3(0, 0.8, -2.3)
	headlight.spot_range = 35.0
	headlight.spot_angle = 35.0
	headlight.light_energy = 3.0
	headlight.light_color = Color(1.0, 0.95, 0.8)
	headlight.shadow_enabled = false
	follow.add_child(headlight)
	var cam := Camera3D.new()
	cam.name = "ChaseCamera"
	cam.position = Vector3(0, 3.0, 9.0)
	cam.rotation_degrees = Vector3(-10, 0, 0)
	cam.current = true
	follow.add_child(cam)
	_rain(follow, Vector3(0, 12, 0))

	# Farolas a lo largo del camino
	for i in 6:
		var lp := curve.sample_baked(length * (0.08 + i * 0.16))
		var ld := (curve.sample_baked(length * (0.08 + i * 0.16) + 3.0) - lp).normalized()
		_lamp(root, "Lamp%d" % (i + 1), lp + ld.cross(Vector3.UP).normalized() * 6.0 + Vector3(0, 6, 0), 2.5, 28.0)

	# QTE "¡MÁS RÁPIDO!"
	var qte := CanvasLayer.new()
	qte.name = "Qte"
	qte.layer = 15
	qte.set_script(load(SCRIPT_DIR + "qte.gd"))
	var qctl := Control.new()
	qctl.name = "Root"
	_ctl_full(qctl)
	qctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qte.add_child(qctl)
	var qlabel := Label.new()
	qlabel.name = "QteLabel"
	qlabel.text = "¡MÁS RÁPIDO!\n[ ESPACIO ]"
	qlabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ctl_full(qlabel)
	qlabel.offset_bottom = -80.0
	qlabel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(qlabel, 56, Color(1.0, 0.85, 0.2), 10)
	qctl.add_child(qlabel)
	var qbar := ProgressBar.new()
	qbar.name = "QteBar"
	_unique(qbar)
	qbar.show_percentage = false
	qbar.anchor_left = 0.5
	qbar.anchor_right = 0.5
	qbar.anchor_top = 0.5
	qbar.anchor_bottom = 0.5
	qbar.offset_left = -250.0
	qbar.offset_right = 250.0
	qbar.offset_top = 90.0
	qbar.offset_bottom = 120.0
	qctl.add_child(qbar)
	root.add_child(qte)
	_save(root, "res://scenes/Taxi.tscn")


# ======================================================================
# L_Paragsha
# ======================================================================

func _build_paragsha() -> void:
	var root := Node3D.new()
	root.name = "Paragsha"
	root.set_script(load(SCRIPT_DIR + "paragsha_level.gd"))
	root.set("default_state", 3)  # PARAGSHA
	_world(root)

	_box(root, "Ground", Vector3(80, 0.4, 100), Vector3(0, -0.2, -10), Color(0.07, 0.09, 0.11), true, 0.0, 0.25)
	_wall(root, "WallS", Vector3(80, 6, 1), Vector3(0, 3, 40.5))
	_wall(root, "WallE", Vector3(1, 6, 100), Vector3(40.5, 3, -10))
	_wall(root, "WallW", Vector3(1, 6, 100), Vector3(-40.5, 3, -10))
	_wall(root, "WallN", Vector3(80, 6, 1), Vector3(0, 3, -40.5))

	# --- Exterior: garita, banderola y decenas de mineros ---
	var ext := Node3D.new()
	ext.name = "Exterior"
	root.add_child(ext)
	_box(ext, "GatePillarL", Vector3(1.5, 6, 1.5), Vector3(-7, 3, 10), Color(0.2, 0.22, 0.25))
	_box(ext, "GatePillarR", Vector3(1.5, 6, 1.5), Vector3(7, 3, 10), Color(0.2, 0.22, 0.25))
	_box(ext, "GateSign", Vector3(16, 1.4, 0.5), Vector3(0, 6.3, 10), Color(0.08, 0.08, 0.1), false)
	_label3d(ext, "GateLabel", "CÍA. MINERA CRÁTER S.A.A.", Vector3(0, 6.3, 10.4), 64, Color(1.0, 0.85, 0.3))
	_box(ext, "Banner", Vector3(9, 1.8, 0.15), Vector3(0, 3.4, 27), Color(0.75, 0.12, 0.1), false, 0.2)
	_label3d(ext, "BannerLabel", "8 % O PARAMOS", Vector3(0, 3.4, 27.15), 90, Color.WHITE)
	_wall(ext, "GateBarrier", Vector3(6, 3, 0.5), Vector3(-4.5, 1.5, 9.5))
	_wall(ext, "GateBarrier2", Vector3(6, 3, 0.5), Vector3(4.5, 1.5, 9.5))

	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 1.7
	crowd.mesh = cap
	crowd.instance_count = 48
	var rng := RandomNumberGenerator.new()
	rng.seed = 4338
	for i in 48:
		var x := rng.randf_range(-15.0, 15.0)
		var z := rng.randf_range(15.0, 30.0)
		if absf(x) < 2.0:  # deja libre el pasillo central del jugador
			x += 4.0 * signf(x if x != 0.0 else 1.0)
		crowd.set_instance_transform(i, Transform3D(Basis(), Vector3(x, 0.85, z)))
	var crowd_node := MultiMeshInstance3D.new()
	crowd_node.name = "MinersCrowd"
	crowd_node.multimesh = crowd
	crowd_node.material_override = _mat(Color(0.95, 0.5, 0.1), 0.35)  # chalecos reflectivos
	ext.add_child(crowd_node)
	_interactable(ext, "TriggerMineros", "PAR_MINEROS", Vector3(0, 1.5, 24), Vector3(16, 3, 6), "", true, true)
	_npc(ext, "Lourdes", Vector3(3, 0, 6), Color(0.5, 0.52, 0.56))
	_interactable(ext, "InteractLourdes", "PAR_LOURDES", Vector3(3, 1.5, 6), Vector3(5, 3, 5), "E – Hablar", false, true)

	# --- Lobby de mármol ---
	var lobby := Node3D.new()
	lobby.name = "Lobby"
	root.add_child(lobby)
	_box(lobby, "Floor", Vector3(22, 0.1, 24), Vector3(0, 0.05, -4), Color(0.85, 0.85, 0.88), true, 0.0, 0.15)
	_box(lobby, "WallL", Vector3(0.5, 6, 24), Vector3(-11, 3, -4), Color(0.55, 0.55, 0.6))
	_box(lobby, "WallR", Vector3(0.5, 6, 24), Vector3(11, 3, -4), Color(0.55, 0.55, 0.6))
	_box(lobby, "WallBack", Vector3(22, 6, 0.5), Vector3(0, 3, -16), Color(0.55, 0.55, 0.6))
	_label3d(lobby, "LobbyLogo", "COMPAÑÍA MINERA CRÁTER S.A.A.", Vector3(-6, 4.5, -15.6), 70, Color(1.0, 0.85, 0.3))
	_box(lobby, "ModelBase", Vector3(5, 0.8, 5), Vector3(-6, 0.4, -2), Color(0.3, 0.25, 0.2))
	_box(lobby, "ModelPitL1", Vector3(3.6, 0.3, 3.6), Vector3(-6, 0.9, -2), Color(0.4, 0.33, 0.27), false)
	_box(lobby, "ModelPitL2", Vector3(2.2, 0.3, 2.2), Vector3(-6, 1.2, -2), Color(0.5, 0.42, 0.34), false)
	_box(lobby, "ElevatorGlass", Vector3(3.2, 3.4, 3.2), Vector3(5, 1.7, -12), Color(0.5, 0.75, 0.9, 0.25), false, 0.1)
	_interactable(lobby, "ElevatorTrigger", "", Vector3(5, 1.5, -9.5), Vector3(4, 3, 3), "E – Subir", false, true)
	_box(lobby, "Ceiling", Vector3(22, 0.3, 24), Vector3(0, 6.15, -4), Color(0.3, 0.3, 0.34), false)
	var lobby_light := OmniLight3D.new()
	lobby_light.name = "LobbyLight"
	lobby_light.position = Vector3(0, 5, -4)
	lobby_light.light_color = Color(1.0, 0.9, 0.75)
	lobby_light.light_energy = 1.6
	lobby_light.omni_range = 22.0
	lobby.add_child(lobby_light)

	# --- Sala de directorio (piso alto, ventanal hacia la protesta y el tajo) ---
	var sala := Node3D.new()
	sala.name = "Sala"
	root.add_child(sala)
	_box(sala, "Floor", Vector3(18, 0.4, 12), Vector3(0, 11.8, -32), Color(0.3, 0.22, 0.16))
	_box(sala, "WallL", Vector3(0.4, 5, 12), Vector3(-9, 14.5, -32), Color(0.5, 0.5, 0.55))
	_box(sala, "WallR", Vector3(0.4, 5, 12), Vector3(9, 14.5, -32), Color(0.5, 0.5, 0.55))
	_box(sala, "WallEntry", Vector3(18, 5, 0.4), Vector3(0, 14.5, -26), Color(0.5, 0.5, 0.55))
	_box(sala, "WindowGlass", Vector3(18, 5, 0.2), Vector3(0, 14.5, -38), Color(0.4, 0.6, 0.8, 0.18))
	_wall(sala, "WindowCollision", Vector3(18, 5, 0.4), Vector3(0, 14.5, -38.3))
	_box(sala, "Ceiling", Vector3(18, 0.3, 12), Vector3(0, 17.15, -32), Color(0.3, 0.3, 0.34), false)
	_box(sala, "Table", Vector3(6, 0.8, 2.2), Vector3(0, 12.4, -32), Color(0.35, 0.2, 0.1))
	_npc(sala, "Valdivia", Vector3(-4, 12, -32), Color(0.08, 0.08, 0.1), "4 % = 120 · 8 % = 100")
	_npc(sala, "Lucia", Vector3(4, 12, -32), Color(0.95, 0.5, 0.1), "Huelga = 55 · Negociar = 70")
	_npc(sala, "LourdesSala", Vector3(0, 12, -29.2), Color(0.5, 0.52, 0.56))
	var board := Node3D.new()
	board.name = "MatrixBoard"
	board.set_script(load(SCRIPT_DIR + "matrix_board.gd"))
	board.position = Vector3(0, 14.8, -37.8)
	sala.add_child(board)
	var sala_light := OmniLight3D.new()
	sala_light.name = "SalaLight"
	sala_light.position = Vector3(0, 16, -32)
	sala_light.light_color = Color(1.0, 0.85, 0.6)
	sala_light.light_energy = 1.5
	sala_light.omni_range = 20.0
	sala.add_child(sala_light)

	_lamp(root, "Lamp1", Vector3(-8, 5, 22))
	_lamp(root, "Lamp2", Vector3(8, 5, 14))

	_spawn_player(root, Vector3(0, 0.1, 36))
	_save(root, "res://scenes/Paragsha.tscn")
