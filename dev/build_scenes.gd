extends Node
## Genera las escenas base (.tscn) por código: Player, UI, MainMenu, Terminal, Taxi y Paragsha.
## Ejecutar:  Godot --headless --path . res://dev/Builder.tscn
## ADVERTENCIA: sobrescribe scenes/*.tscn. Si editaste una escena a mano en el editor, no lo corras.

const SCRIPT_DIR := "res://scripts/"

var _mats: Dictionary = {}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/ui")
	_build_ui_subtitles()
	_build_ui_phone_call()
	_build_ui_zoom()
	_build_ui_stakes()
	_build_ui_hud()
	_build_ui_choices()
	_build_ui_worth_it()
	_build_player()
	_build_main_menu()
	_build_terminal()
	_build_taxi()
	_build_paragsha()
	_build_dawn()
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


func _panel_style(bg: Color, border: Color, border_width := 2, radius := 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(8)
	return sb


## Quad con una textura PNG (afiche, portada). Mira hacia +Z; rot_y lo gira.
func _textured_quad(parent: Node, node_name: String, texture_path: String, size: Vector2, pos: Vector3,
		rot_y := 0.0) -> MeshInstance3D:
	var tex := load(texture_path) as Texture2D
	if tex == null:
		push_error("Falta la textura %s (corre Tools/make_placeholders.py y luego --import)" % texture_path)
	var quad := QuadMesh.new()
	quad.size = size
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.9
	m.emission_enabled = true  # que se lea de noche
	m.emission_texture = tex
	m.emission_energy_multiplier = 0.35
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = quad
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi


## El taxi de Wilmer (blockout). Lo usan el taxi automático y el auto manejable.
func _taxi_visual(parent: Node, node_name: String) -> Node3D:
	var visual := Node3D.new()
	visual.name = node_name
	_box(visual, "TaxiBody", Vector3(1.9, 0.9, 4.4), Vector3(0, 0.75, 0), Color(0.92, 0.92, 0.94), false)
	_box(visual, "TaxiCabin", Vector3(1.7, 0.8, 2.4), Vector3(0, 1.55, 0.3), Color(0.85, 0.88, 0.9), false)
	_box(visual, "TaxiSign", Vector3(0.7, 0.25, 0.3), Vector3(0, 2.1, 0.3), Color(1.0, 0.85, 0.2), false, 1.0)
	var headlight := SpotLight3D.new()
	headlight.name = "Headlights"
	headlight.position = Vector3(0, 0.8, -2.3)
	headlight.spot_range = 35.0
	headlight.spot_angle = 35.0
	headlight.light_energy = 3.0
	headlight.light_color = Color(1.0, 0.95, 0.8)
	headlight.shadow_enabled = false
	visual.add_child(headlight)
	parent.add_child(visual)
	return visual


## Bucle cerrado de tráfico: carril de ida (+X, hacia -Z), retorno en U lejos, carril de vuelta
## (-X, hacia +Z) y retorno en U detrás del inicio. El primer y el último punto coinciden.
func _traffic_loop(parent: Node, cx: float, y: float, z_near: float, z_far: float) -> Path3D:
	var lane := 2.3  # centros de carril a +-2.3 m: queda un pasillo de 2.5 m al centro para el auto del jugador
	var k := lane * 0.5523  # asa de Bézier para un cuarto de círculo de radio `lane`
	var curve := Curve3D.new()
	curve.add_point(Vector3(cx + lane, y, z_near), Vector3.ZERO, Vector3(0, 0, -60))
	curve.add_point(Vector3(cx + lane, y, z_far), Vector3(0, 0, 60), Vector3(0, 0, -k))
	curve.add_point(Vector3(cx, y, z_far - lane), Vector3(k, 0, 0), Vector3(-k, 0, 0))
	curve.add_point(Vector3(cx - lane, y, z_far), Vector3(0, 0, -k), Vector3(0, 0, 60))
	curve.add_point(Vector3(cx - lane, y, z_near), Vector3(0, 0, -60), Vector3(0, 0, k))
	curve.add_point(Vector3(cx, y, z_near + lane), Vector3(-k, 0, 0), Vector3(k, 0, 0))
	curve.add_point(Vector3(cx + lane, y, z_near), Vector3(0, 0, k), Vector3(0, 0, -60))
	var path := Path3D.new()
	path.name = "TrafficPath"
	path.curve = curve
	parent.add_child(path)
	return path


func _add_traffic_car(path: Path3D, node_name: String, combi: bool, color: Color, start_offset: float,
		speed: float) -> void:
	var follow := PathFollow3D.new()
	follow.name = node_name
	follow.set_script(load(SCRIPT_DIR + "traffic_car.gd"))
	follow.set("speed", speed)
	path.add_child(follow)
	follow.loop = true
	follow.progress = start_offset
	var body := Node3D.new()
	body.name = "Body"
	follow.add_child(body)
	if combi:
		_box(body, "Shell", Vector3(2.0, 2.0, 5.6), Vector3(0, 1.4, 0), color, false)
		_box(body, "Windows", Vector3(2.04, 0.7, 4.6), Vector3(0, 1.95, -0.1), Color(0.08, 0.1, 0.13), false)
		_box(body, "Stripe", Vector3(2.04, 0.2, 5.6), Vector3(0, 0.9, 0), Color(0.9, 0.7, 0.1), false)
	else:
		_box(body, "Shell", Vector3(1.9, 0.9, 4.4), Vector3(0, 0.75, 0), color, false)
		_box(body, "Cabin", Vector3(1.7, 0.8, 2.4), Vector3(0, 1.55, 0.3), Color(0.8, 0.84, 0.88), false)
		_box(body, "Sign", Vector3(0.7, 0.25, 0.3), Vector3(0, 2.1, 0.3), Color(1.0, 0.85, 0.2), false, 1.0)
	var bump := Area3D.new()  # zona de choque: el auto del jugador la detecta (capa 16)
	bump.name = "Bump"
	bump.collision_layer = 16
	bump.collision_mask = 0
	bump.monitoring = false
	bump.add_to_group("traffic_bump", true)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.1, 1.8, 5.8) if combi else Vector3(2.0, 1.6, 4.6)
	cs.shape = shape
	cs.position.y = 1.0
	bump.add_child(cs)
	follow.add_child(bump)


## Foco del tajo con material propio (para encenderlo/apagarlo uno por uno).
func _dawn_lamp(parent: Node, node_name: String, pos: Vector3, level: int) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.7, 0.7, 0.7)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.82, 0.45)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.78, 0.35)
	m.emission_energy_multiplier = 3.0
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.set_meta("level", level)
	mi.add_to_group("dawn_lamps", true)
	parent.add_child(mi)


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

	# Retrato a la izquierda, texto a la derecha
	var box := HBoxContainer.new()
	box.name = "SubtitleBox"
	_unique(box)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 16)
	_anchor_bottom_center(box, 1040.0, -190.0, -40.0)
	ctl.add_child(box)

	var frame := PanelContainer.new()
	frame.name = "PortraitFrame"
	_unique(frame)
	frame.custom_minimum_size = Vector2(116, 116)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", _panel_style(Color(0, 0, 0, 0.65), Color(1.0, 0.85, 0.3), 3, 6))
	box.add_child(frame)
	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	_unique(portrait)
	portrait.custom_minimum_size = Vector2(100, 100)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(portrait)

	var text_box := VBoxContainer.new()
	text_box.name = "TextBox"
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(text_box)
	var speaker := Label.new()
	speaker.name = "SpeakerLabel"
	_unique(speaker)
	_style_label(speaker, 22, Color(1.0, 0.85, 0.3))
	text_box.add_child(speaker)
	var line := Label.new()
	line.name = "LineLabel"
	_unique(line)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(line, 28)
	text_box.add_child(line)
	var translation := Label.new()  # traducción en lenguaje simple (solo durante la Visión)
	translation.name = "TranslationLabel"
	_unique(translation)
	translation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(translation, 21, Color(0.62, 0.86, 1.0), 5)
	text_box.add_child(translation)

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


func _build_ui_phone_call() -> void:
	var root := CanvasLayer.new()
	root.name = "PhoneCall"
	root.layer = 12
	root.set_script(load(SCRIPT_DIR + "ui/phone_call.gd"))
	var ctl := Control.new()
	ctl.name = "Root"
	_ctl_full(ctl)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctl)

	# Tarjeta abajo a la izquierda, sobre los subtítulos (estilo llamada de GTA)
	var panel := PanelContainer.new()
	panel.name = "CallPanel"
	_unique(panel)
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 24.0
	panel.offset_right = 404.0
	panel.offset_top = -350.0
	panel.offset_bottom = -216.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.06, 0.08, 0.93), Color(0.45, 0.95, 0.55), 2, 8))
	ctl.add_child(panel)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	panel.add_child(hbox)

	var frame := PanelContainer.new()
	frame.name = "CallPortraitFrame"
	_unique(frame)
	frame.custom_minimum_size = Vector2(108, 108)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", _panel_style(Color(0, 0, 0, 0.5), Color(0.45, 0.95, 0.55), 3, 54))
	hbox.add_child(frame)
	var portrait := TextureRect.new()
	portrait.name = "CallPortrait"
	_unique(portrait)
	portrait.custom_minimum_size = Vector2(92, 92)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(portrait)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(vbox)
	var status := Label.new()
	status.name = "CallStatus"
	_unique(status)
	_style_label(status, 16, Color(1.0, 0.85, 0.3), 3)
	vbox.add_child(status)
	var caller := Label.new()
	caller.name = "CallName"
	_unique(caller)
	_style_label(caller, 28, Color.WHITE, 4)
	vbox.add_child(caller)
	var role := Label.new()
	role.name = "CallRole"
	_unique(role)
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(role, 17, Color(0.75, 0.78, 0.84), 3)
	vbox.add_child(role)
	var clock := Label.new()
	clock.name = "CallTimer"
	_unique(clock)
	_style_label(clock, 17, Color(0.75, 0.78, 0.84), 3)
	vbox.add_child(clock)
	_save(root, "res://scenes/ui/PhoneCall.tscn")


func _build_ui_zoom() -> void:
	var root := CanvasLayer.new()
	root.name = "ZoomView"
	root.layer = 9  # debajo de los subtítulos: la voz en off sigue leyéndose
	root.set_script(load(SCRIPT_DIR + "ui/zoom_view.gd"))
	var ctl := Control.new()
	ctl.name = "Root"
	_ctl_full(ctl)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctl)
	var dim := ColorRect.new()
	dim.name = "ZoomDim"
	_ctl_full(dim)
	dim.color = Color(0, 0, 0, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(dim)

	var frame := VBoxContainer.new()
	frame.name = "ZoomFrame"
	_unique(frame)
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -240.0
	frame.offset_right = 240.0
	frame.offset_top = -350.0
	frame.offset_bottom = 350.0
	frame.custom_minimum_size = Vector2(480, 700)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(frame)
	var tex := TextureRect.new()
	tex.name = "ZoomTexture"
	_unique(tex)
	tex.custom_minimum_size = Vector2(480, 640)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(tex)
	var caption := Label.new()
	caption.name = "ZoomCaption"
	_unique(caption)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(caption, 22, Color(0.9, 0.9, 0.9), 6)
	frame.add_child(caption)
	_save(root, "res://scenes/ui/ZoomView.tscn")


func _build_ui_stakes() -> void:
	var root := CanvasLayer.new()
	root.name = "Stakes"
	root.layer = 18
	root.set_script(load(SCRIPT_DIR + "ui/stakes.gd"))
	var ctl := Control.new()
	ctl.name = "Root"
	_ctl_full(ctl)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctl)

	var panel := PanelContainer.new()
	panel.name = "StakesPanel"
	_unique(panel)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -400.0
	panel.offset_right = 400.0
	panel.offset_top = 100.0
	panel.offset_bottom = 100.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.06, 0.09, 0.94), Color(1.0, 0.85, 0.3), 3, 8))
	ctl.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	var title := Label.new()
	title.name = "StakesTitle"
	title.text = "LO QUE ESTÁ EN JUEGO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 34, Color(1.0, 0.85, 0.3), 6)
	vbox.add_child(title)
	var subtitle := Label.new()
	subtitle.name = "StakesSubtitle"
	_unique(subtitle)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(subtitle, 19, Color(0.75, 0.78, 0.84), 3)
	vbox.add_child(subtitle)
	var rows := VBoxContainer.new()
	rows.name = "StakesRows"
	_unique(rows)
	rows.add_theme_constant_override("separation", 10)
	vbox.add_child(rows)
	_save(root, "res://scenes/ui/Stakes.tscn")


func _build_ui_worth_it() -> void:
	var root := CanvasLayer.new()
	root.name = "WorthIt"
	root.layer = 30
	root.set_script(load(SCRIPT_DIR + "ui/worth_it.gd"))
	var ctl := Control.new()
	ctl.name = "WorthRoot"
	_unique(ctl)
	_ctl_full(ctl)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ctl)
	var dim := ColorRect.new()
	dim.name = "Dim"
	_ctl_full(dim)
	dim.color = Color(0, 0, 0, 0.9)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(dim)

	var vbox := VBoxContainer.new()
	vbox.name = "Center"
	vbox.anchor_left = 0.5
	vbox.anchor_right = 0.5
	vbox.anchor_top = 0.5
	vbox.anchor_bottom = 0.5
	vbox.offset_left = -520.0
	vbox.offset_right = 520.0
	vbox.offset_top = -310.0
	vbox.offset_bottom = 310.0
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(vbox)
	var title := Label.new()
	title.name = "WorthTitle"
	title.text = "¿VALIÓ LA PENA?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 60, Color(1.0, 0.85, 0.3), 10)
	vbox.add_child(title)
	var yours := Label.new()
	yours.name = "WorthYours"
	_unique(yours)
	yours.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(yours, 24, Color.WHITE, 5)
	vbox.add_child(yours)
	var grid := GridContainer.new()
	grid.name = "WorthGrid"
	_unique(grid)
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(grid)
	var verdict := Label.new()
	verdict.name = "WorthVerdict"
	_unique(verdict)
	verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	verdict.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(verdict, 26, Color(0.9, 0.92, 0.96), 5)
	vbox.add_child(verdict)
	_save(root, "res://scenes/ui/WorthIt.tscn")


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
	# Portada del periódico con la foto de Lucía en el frente del quiosco (textura placeholder)
	_textured_quad(root, "KioskCover", "res://assets/newspapers/FRONT_KIOSCO.png", Vector2(0.95, 1.27),
		Vector3(-3, 1.5, 23.03))
	# Pared del terminal con el afiche de Lucía (textura placeholder)
	_box(root, "PosterWall", Vector3(8, 5, 0.5), Vector3(-8, 2.5, 17), Color(0.28, 0.27, 0.26))
	_textured_quad(root, "PosterLucia", "res://assets/posters/POSTER_LUCIA.png", Vector2(2.7, 3.6),
		Vector3(-8, 2.4, 17.27))
	_interactable(root, "InteractQuiosco", "TERM_QUIOSCO", Vector3(-3, 1.5, 21), Vector3(5, 3, 5), "E – Mirar")

	# Tres jaladores + trigger automático
	_npc(root, "Jalador1", Vector3(-2, 0, 6), Color(0.85, 0.5, 0.1), "Mismo: 0\nSuyo: 1")
	_npc(root, "Jalador2", Vector3(0, 0, 5), Color(0.2, 0.55, 0.3), "Mismo: 0\nSuyo: 1")
	_npc(root, "Jalador3", Vector3(2, 0, 6), Color(0.3, 0.35, 0.8), "Mismo: 0\nSuyo: 1")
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

	# Ruta: recta de 700 m (aquí está el tramo manejable) y luego curvas hasta la garita.
	var pts: Array[Vector3] = [
		Vector3(0, 0, 0), Vector3(0, 0, -700), Vector3(-45, 3, -790), Vector3(-120, 9, -860),
		Vector3(-175, 15, -950), Vector3(-160, 19, -1050), Vector3(-100, 17, -1140), Vector3(-40, 14, -1200),
	]
	var curve := Curve3D.new()
	for i in pts.size():
		var tangent: Vector3
		if i == 0:
			curve.add_point(pts[i], Vector3.ZERO, Vector3(0, 0, -60))  # la recta sale derecha
		elif i == 1:
			curve.add_point(pts[i], Vector3(0, 0, 60), Vector3(0, 0, -60))  # y llega derecha
		else:
			tangent = (pts[mini(i + 1, pts.size() - 1)] - pts[i - 1]) * 0.25
			curve.add_point(pts[i], -tangent, tangent)
	var length := curve.get_baked_length()
	var off_s2 := curve.get_closest_offset(pts[2])
	var off_s3 := curve.get_closest_offset(pts[3])
	var off_s4 := curve.get_closest_offset(pts[4])
	# Eventos por distancia (m) sobre el spline. La "llamada de Wilmer" abre el tramo manejable.
	var events := {"llamada": 45.0, "castillo": off_s2 + 10.0, "qte": off_s3 + 30.0, "volquete": off_s4 + 40.0}
	print("  taxi: ruta %.0f m, eventos %s" % [length, events])

	_box(root, "Ground", Vector3(900, 1, 1500), Vector3(0, -14, -600), Color(0.04, 0.05, 0.06), false)
	_box(root, "StraightGround", Vector3(90, 0.2, 900), Vector3(0, -0.4, -330), Color(0.08, 0.1, 0.11), false, 0.0, 0.3)

	# Calle detrás del inicio (por ahí pasa el tráfico antes de dar la vuelta)
	_box(root, "RoadBehind", Vector3(8, 0.3, 110), Vector3(0, -0.15, 55), Color(0.17, 0.18, 0.21), false, 0.0, 0.4)
	_box(root, "RailBehindL", Vector3(0.3, 0.9, 110), Vector3(-4.2, 0.45, 55), Color(0.8, 0.8, 0.82), false, 0.1)
	_box(root, "RailBehindR", Vector3(0.3, 0.9, 110), Vector3(4.2, 0.45, 55), Color(0.8, 0.8, 0.82), false, 0.1)
	# Rieles sólidos de la recta: contienen al auto manejable (z de +105 a -700)
	_wall(root, "RailColliderL", Vector3(0.5, 1.4, 805), Vector3(-4.45, 0.7, -297.5))  # solo colisión
	_wall(root, "RailColliderR", Vector3(0.5, 1.4, 805), Vector3(4.45, 0.7, -297.5))

	# Castillo de Lourdes (junto al primer tramo de curva)
	var castle_at := off_s2 + 10.0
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

	# Paso elevado con el volquete (justo después del evento "volquete")
	var over_at := off_s4 + 85.0
	var op := curve.sample_baked(over_at)
	var odir := (curve.sample_baked(over_at + 3.0) - op).normalized()
	var over := Node3D.new()
	over.name = "VolquetePass"
	over.transform = Transform3D(Basis.looking_at(odir, Vector3.UP), op)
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

	# Taxi automático sobre el spline
	var path := Path3D.new()
	path.name = "TaxiPath"
	path.curve = curve
	root.add_child(path)

	# Calzada, rieles y rayas centrales: los MultiMesh se rellenan al arrancar (route_dressing.gd)
	var dressing := Node3D.new()
	dressing.name = "RouteDressing"
	dressing.set_script(load(SCRIPT_DIR + "route_dressing.gd"))
	root.add_child(dressing)
	dressing.set("path", path)
	var route_box := AABB(Vector3(-500, -30, -1600), Vector3(1000, 100, 1800))
	var parts := [
		["Road", Vector3(8, 0.3, 6.4), _mat(Color(0.17, 0.18, 0.21), 0.0, 0.4)],
		["Rails", Vector3(0.3, 0.9, 6.0), _mat(Color(0.55, 0.57, 0.62), 0.25)],
		["CenterDashes", Vector3(0.18, 0.02, 3.2), _mat(Color(1.0, 0.85, 0.3), 0.9)],
	]
	for part: Array in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var part_mesh := BoxMesh.new()
		part_mesh.size = part[1]
		mm.mesh = part_mesh
		mm.custom_aabb = route_box
		var mmi := MultiMeshInstance3D.new()
		mmi.name = part[0]
		mmi.multimesh = mm
		mmi.material_override = part[2]
		dressing.add_child(mmi)
	var follow := PathFollow3D.new()
	follow.name = "TaxiFollow"
	follow.set_script(load(SCRIPT_DIR + "taxi_mover.gd"))
	follow.loop = false
	follow.set("events", events)
	var speed_curve := Curve.new()
	speed_curve.add_point(Vector2(0.0, 0.5))
	speed_curve.add_point(Vector2(0.08, 0.9))
	speed_curve.add_point(Vector2(0.55, 0.9))
	speed_curve.add_point(Vector2(0.7, 0.75))
	speed_curve.add_point(Vector2(0.9, 0.9))
	speed_curve.add_point(Vector2(1.0, 0.4))
	follow.set("speed_curve", speed_curve)
	path.add_child(follow)
	_taxi_visual(follow, "TaxiVisual")

	# Auto arcade manejable (oculto hasta que Wilmer entrega el volante)
	var car := CharacterBody3D.new()
	car.name = "DriveTaxi"
	car.set_script(load(SCRIPT_DIR + "arcade_car.gd"))
	car.collision_layer = 4
	car.collision_mask = 1
	car.visible = false
	root.add_child(car)
	var car_shape := CollisionShape3D.new()
	car_shape.name = "CollisionShape3D"
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.9, 1.4, 4.4)
	car_shape.shape = box_shape
	car_shape.position.y = 0.8
	car.add_child(car_shape)
	_taxi_visual(car, "Visual")
	var hitbox := Area3D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = 0
	hitbox.collision_mask = 16  # detecta las zonas de choque del tráfico
	var hit_shape := CollisionShape3D.new()
	var hit_box := BoxShape3D.new()
	hit_box.size = Vector3(1.95, 1.6, 4.8)
	hit_shape.shape = hit_box
	hit_shape.position.y = 0.9
	hitbox.add_child(hit_shape)
	car.add_child(hitbox)

	# Tráfico de combis y taxis en bucle cerrado sobre la recta (todos a la misma velocidad: no se atraviesan)
	var traffic := _traffic_loop(root, 0.0, 0.0, 100.0, -760.0)
	var combi_colors := [Color(0.9, 0.9, 0.92), Color(0.2, 0.45, 0.8), Color(0.8, 0.2, 0.2), Color(0.2, 0.6, 0.35)]
	var taxi_colors := [Color(0.95, 0.8, 0.15), Color(0.92, 0.92, 0.94)]
	var n := 0
	for lane_start in [40.0, 910.0]:  # carril de ida y carril de vuelta
		for k in 9:
			var is_combi := (k + n) % 2 == 0
			var color: Color = combi_colors[(k + n) % combi_colors.size()] if is_combi else taxi_colors[k % taxi_colors.size()]
			_add_traffic_car(traffic, "Traffic%02d" % n, is_combi, color, lane_start + k * 90.0, 12.0)
			n += 1

	# Cámara de persecución única (la mueve taxi_level.gd) y lluvia que la acompaña
	var cam := Camera3D.new()
	cam.name = "ChaseCamera"
	cam.position = Vector3(0, 3.0, 9.0)
	cam.current = true
	root.add_child(cam)
	_rain(root, Vector3(0, 12, 0))

	# Farolas: recta (cada 90 m) y curvas
	for i in 7:
		_lamp(root, "StraightLamp%d" % (i + 1), Vector3(6.5, 6, -40.0 - i * 100.0), 2.5, 30.0)
	for i in 3:
		var lp := curve.sample_baked(off_s2 + 60.0 + i * 170.0)
		_lamp(root, "CurveLamp%d" % (i + 1), lp + Vector3(5, 6, 0), 2.5, 28.0)

	# Tiempo restante y velocímetro del tramo manejable
	var hud := CanvasLayer.new()
	hud.name = "DriveHud"
	hud.layer = 14
	var hctl := Control.new()
	hctl.name = "Root"
	_ctl_full(hctl)
	hctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hctl)
	var banner := Label.new()
	banner.name = "DriveBanner"
	banner.text = "¡MANEJAS TÚ!"
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.anchor_left = 0.0
	banner.anchor_right = 1.0
	banner.offset_top = 70.0
	banner.offset_bottom = 120.0
	_style_label(banner, 40, Color(1.0, 0.85, 0.2), 8)
	hctl.add_child(banner)
	var time_bar := ProgressBar.new()
	time_bar.name = "DriveTimeBar"
	_unique(time_bar)
	time_bar.show_percentage = false
	time_bar.max_value = 20.0
	time_bar.value = 20.0
	time_bar.anchor_left = 0.5
	time_bar.anchor_right = 0.5
	time_bar.offset_left = -180.0
	time_bar.offset_right = 180.0
	time_bar.offset_top = 124.0
	time_bar.offset_bottom = 142.0
	hctl.add_child(time_bar)
	var speed_label := Label.new()
	speed_label.name = "DriveSpeedLabel"
	_unique(speed_label)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.anchor_left = 1.0
	speed_label.anchor_right = 1.0
	speed_label.anchor_top = 1.0
	speed_label.anchor_bottom = 1.0
	speed_label.offset_left = -260.0
	speed_label.offset_right = -30.0
	speed_label.offset_top = -100.0
	speed_label.offset_bottom = -40.0
	_style_label(speed_label, 44, Color.WHITE, 8)
	hctl.add_child(speed_label)
	root.add_child(hud)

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

	# Multitud de mineros: crowd_fill.gd reparte las instancias al arrancar (ver nota en el script)
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 1.7
	crowd.mesh = cap
	crowd.custom_aabb = AABB(Vector3(-40, -1, 0), Vector3(80, 4, 60))
	var crowd_node := MultiMeshInstance3D.new()
	crowd_node.name = "MinersCrowd"
	crowd_node.set_script(load(SCRIPT_DIR + "crowd_fill.gd"))
	crowd_node.multimesh = crowd
	crowd_node.material_override = _mat(Color(0.95, 0.5, 0.1), 0.35)  # chalecos reflectivos
	crowd_node.set("count", 48)
	crowd_node.set("x_range", Vector2(-15, 15))
	crowd_node.set("z_range", Vector2(15, 30))
	crowd_node.set("seed_value", 4338)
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


# ======================================================================
# Dawn: epílogo "PASCO, 6:00 A.M." (dawn.gd cambia cielo, luces, multitud y cámara por final)
# ======================================================================

func _build_dawn() -> void:
	var root := Node3D.new()
	root.name = "Dawn"
	root.set_script(load(SCRIPT_DIR + "dawn.gd"))
	root.set("default_state", 6)  # EPILOGUE
	root.set("show_hud", false)

	var env := Environment.new()  # dawn.gd anima estos colores
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.007
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()  # sol bajo, desde detrás del tajo hacia la cámara
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-9, 180, 0)
	sun.shadow_enabled = false
	root.add_child(sun)

	# Terreno: la plaza llega hasta el borde del tajo (z = -45); más allá hay un pozo
	_box(root, "Ground", Vector3(260, 0.4, 135), Vector3(0, -0.2, 22.5), Color(0.09, 0.1, 0.11), false, 0.0, 0.5)
	_box(root, "Plaza", Vector3(70, 0.12, 40), Vector3(0, 0.06, 14), Color(0.34, 0.34, 0.36), false)

	# Tajo: pozo con la pared del fondo en 7 terrazas y una fila de focos por terraza
	# (nivel 0 = la más alta, 6 = la del fondo; dawn.gd las prende o apaga por niveles)
	var tajo := Node3D.new()
	tajo.name = "Tajo"
	root.add_child(tajo)
	_box(tajo, "Floor", Vector3(150, 1, 90), Vector3(0, -18.5, -90), Color(0.15, 0.13, 0.12), false)
	_box(tajo, "NearWall", Vector3(260, 18, 1), Vector3(0, -9, -45.5), Color(0.12, 0.1, 0.09), false)
	for k in 7:
		var top := -14.0 + 3.6 * k
		var front_z := -135.0 - 12.0 * k
		var height := top + 18.0
		_box(tajo, "Step%d" % k, Vector3(150, height, 12), Vector3(0, top - height / 2.0, front_z - 6.0),
			Color(0.24, 0.2, 0.17), false)
		for j in 9:
			_dawn_lamp(tajo, "Lamp%d_%d" % [k, j], Vector3(-60.0 + j * 15.0, top + 0.4, front_z - 1.0), 6 - k)
	var trucks := Node3D.new()  # camiones sobre las terrazas (dawn.gd los mueve en x, o los deja parados)
	trucks.name = "Trucks"
	tajo.add_child(trucks)
	_box(trucks, "TruckA", Vector3(9, 3.5, 6), Vector3(-30, -6.8 + 1.8, -163), Color(0.9, 0.7, 0.1), false, 0.15)
	_box(trucks, "TruckB", Vector3(9, 3.5, 6), Vector3(20, -3.2 + 1.8, -175), Color(0.9, 0.7, 0.1), false, 0.15)
	_box(trucks, "TruckC", Vector3(9, 3.5, 6), Vector3(-10, 0.4 + 1.8, -187), Color(0.9, 0.7, 0.1), false, 0.15)

	# Ciudad: edificios a los lados de la plaza
	var town := Node3D.new()
	town.name = "Town"
	root.add_child(town)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4338
	for i in 14:
		var h := rng.randf_range(8.0, 22.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		_box(town, "Building%02d" % i, Vector3(rng.randf_range(7.0, 10.0), h, rng.randf_range(7.0, 10.0)),
			Vector3(side * rng.randf_range(46.0, 72.0), h / 2.0, rng.randf_range(-30.0, 40.0)),
			Color(0.2 + rng.randf() * 0.1, 0.18 + rng.randf() * 0.08, 0.17), false)

	# Multitud (dawn.gd anima cada instancia según el final)
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 1.7
	crowd.mesh = cap
	crowd.instance_count = 90
	crowd.custom_aabb = AABB(Vector3(-120, -1, -40), Vector3(240, 6, 160))
	var crowd_node := MultiMeshInstance3D.new()
	crowd_node.name = "Crowd"
	crowd_node.multimesh = crowd
	crowd_node.material_override = _mat(Color(0.95, 0.5, 0.1), 0.25)
	root.add_child(crowd_node)

	# Banderola "8 % O PARAMOS" (solo en algunos finales)
	var banner := Node3D.new()
	banner.name = "Banner"
	root.add_child(banner)
	_box(banner, "Cloth", Vector3(10, 2, 0.2), Vector3(0, 4, -4), Color(0.75, 0.12, 0.1), false, 0.2)
	_box(banner, "PoleL", Vector3(0.2, 5, 0.2), Vector3(-5.2, 2.5, -4), Color(0.2, 0.2, 0.22), false)
	_box(banner, "PoleR", Vector3(0.2, 5, 0.2), Vector3(5.2, 2.5, -4), Color(0.2, 0.2, 0.22), false)
	_label3d(banner, "Text", "8 % O PARAMOS", Vector3(0, 4, -3.85), 90, Color.WHITE)

	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.position = Vector3(0, 3, 42)
	cam.fov = 62.0
	cam.current = true
	root.add_child(cam)

	# Cartela inferior "PASCO, 6:00 A.M."
	var tag_layer := CanvasLayer.new()
	tag_layer.name = "Tag"
	tag_layer.layer = 8
	var tag := Label.new()
	tag.name = "DawnTag"
	_unique(tag)
	tag.text = "PASCO, 6:00 A.M."
	tag.offset_left = 36.0
	tag.offset_right = 600.0
	tag.offset_top = 28.0
	tag.offset_bottom = 84.0
	_style_label(tag, 38, Color.WHITE, 8)
	tag_layer.add_child(tag)
	root.add_child(tag_layer)
	_save(root, "res://scenes/Dawn.tscn")
