extends Node
## Genera las escenas base (.tscn) por código: Player, UI, MainMenu, Intro, Terminal, Taxi, Paragsha y Dawn.
## Ejecutar:  Godot --headless --path . res://dev/Builder.tscn                       (todas)
##            Godot --headless --path . res://dev/Builder.tscn -- --only=Taxi,Paragsha   (solo esas)
## Nombres para --only: ui, Player, MainMenu, Intro, Terminal, Taxi, Paragsha, Dawn, Race (esta última solo si se pide).
## ADVERTENCIA: sobrescribe scenes/*.tscn. Si editaste una escena a mano en el editor (p. ej. el menú), no la regeneres:
## usa --only con las escenas que sí cambiaron. Cada corrida reasigna ids al azar, así que el diff de git de una escena
## regenerada trae ruido aunque no haya cambiado nada.

const SCRIPT_DIR := "res://scripts/"
const BuildIntro := preload("res://dev/build_intro.gd")
const TerminalExtras := preload("res://dev/build_terminal_extras.gd")
const TerminalTown := preload("res://dev/build_terminal_town.gd")
const BuildTaxi := preload("res://dev/build_taxi.gd")
const BuildParagsha := preload("res://dev/build_paragsha.gd")
const BuildDawn := preload("res://dev/build_dawn.gd")
const BuildRace := preload("res://dev/build_race.gd")
const BuildUiExtra := preload("res://dev/build_ui_extra.gd")
## Modelos de personajes y vehículos (los arma dev/build_models.gd a partir de Meshy/Mixamo).
## Contador para repartir los modelos entre los autos del tráfico.
var _car_variant := 0
const MODEL_DIR := "res://scenes/models/"
## Altura (m) de la cara de cada personaje (para los planos de cámara de los diálogos).
## Dónde queda sentado Wilmer en el taxi (volante a la izquierda).
const DRIVER_SEAT := Vector3(-0.42, 0.18, 0.05)
const PASSENGER_SEAT := Vector3(0.4, 0.14, 0.75)
const FACE_HEIGHT := {"nash": 1.74, "wilmer": 1.6, "lucia": 1.52, "valdivia": 1.78, "lourdes": 1.63,
	"npc_cobrador_1": 1.6, "npc_cobrador_2": 1.68, "npc_cobrador_3": 1.77, "npc_anticuchera": 1.5}

var _mats: Dictionary = {}
var _only := PackedStringArray()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.get_slice("=", 1).split(",", false)
	DirAccess.make_dir_recursive_absolute("res://scenes/ui")
	if _wants("ui"):
		_build_ui_subtitles()
		_build_ui_phone_call()
		_build_ui_zoom()
		_build_ui_stakes()
		_build_ui_hud()
		_build_ui_choices()
		_build_ui_worth_it()
		BuildUiExtra.build(self)
	if _wants("Player"):
		_build_player()
	if _wants("MainMenu"):
		_build_main_menu()
	if _wants("Intro"):
		BuildIntro.build(self)
	if _wants("Terminal"):
		_build_terminal()
	if _wants("Taxi"):
		BuildTaxi.build(self)
	if _wants("Paragsha"):
		BuildParagsha.build(self)
	if _wants("Dawn"):
		_build_dawn()
	if _only.has("Race"):  # el minijuego VUELTA AL TAJO solo se arma pidiéndolo (no entra en el "todas")
		BuildRace.build(self)
	print("build_scenes: listo" + ("" if _only.is_empty() else " (solo %s)" % ", ".join(_only)))
	get_tree().quit()


## ¿Hay que construir esta escena? (sin --only se construyen todas)
func _wants(scene_name: String) -> bool:
	return _only.is_empty() or _only.has(scene_name)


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


## Instancia un modelo de personaje o vehículo de scenes/models/.
func _model(parent: Node, id: String, node_name := "Model") -> Node3D:
	var m: Node3D = (load(MODEL_DIR + id + ".scn") as PackedScene).instantiate()
	m.name = node_name
	parent.add_child(m)
	return m


## Pinta un vehículo: tinte multiplicado sobre su textura (un material nuevo por color; las texturas se comparten).
func _tint_vehicle(model: Node, color: Color) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Glass":
			continue  # los vidrios del taxi no se pintan
		var original := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if original != null:
			var tinted := original.duplicate() as StandardMaterial3D
			tinted.albedo_color = color
			(mi as MeshInstance3D).material_override = tinted


## Faros delanteros (blancos) y luces traseras (rojas) de un vehículo de largo `length` (la malla no emite luz).
func _lamp_pairs(parent: Node, length: float, y: float, half_width: float) -> void:
	return  # las cajitas de luz no coincidían con las mallas y flotaban fuera del auto (level.gd las quita de lo ya generado)
	for x in [-half_width, half_width]:
		_box(parent, "Headlight%d" % int(x * 10), Vector3(0.22, 0.1, 0.05), Vector3(x, y, -length * 0.5 + 0.01), Color(1.0, 0.95, 0.8), false, 2.5)
		_box(parent, "Taillight%d" % int(x * 10), Vector3(0.2, 0.07, 0.04), Vector3(x, y + 0.05, length * 0.5 - 0.01), Color(1.0, 0.1, 0.06), false, 1.2)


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


## NPC de blockout. `speaker` (clave de Dialogues.json) lo vuelve un hablante: la cámara de los diálogos le hace planos
## cerrados y le mueve la boca al hablar (speaker_actor.gd). `yaw_degrees`: 0 mira a -Z, 180 a +Z, -90 a +X, 90 a -X.
func _npc(parent: Node, node_name: String, pos: Vector3, color: Color, payoff_text := "", speaker := "",
		yaw_degrees := 0.0, model := "", solid := true) -> Node3D:
	# solid = false: sin colisión (no le cierra el paso a Nash); cobradores y peatones se mueven
	var body: Node3D = StaticBody3D.new() if solid else Node3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees.y = yaw_degrees
	if model != "":
		_model(body, model)  # personaje de Meshy/Mixamo animado (idle, talk...); si no, el blockout de abajo
	else:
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
	if solid:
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
	if speaker != "":
		_speaker_actor(body, speaker, FACE_HEIGHT.get(model, 1.82))
	parent.add_child(body)
	return body


## Marca a `body` como el personaje `speaker` (plano de cámara + boca). `front_node`: nodo cuyo -Z es su frente.
func _speaker_actor(body: Node, speaker: String, focus_height := 1.82, front_node := "") -> Node:
	var actor := Node.new()
	actor.name = "SpeakerActor"
	actor.set_script(load(SCRIPT_DIR + "speaker_actor.gd"))
	actor.set("speaker_id", speaker)
	actor.set("focus_height", focus_height)
	if front_node != "":
		actor.set("front_node", NodePath(front_node))
	body.add_child(actor)
	return actor


## Peatón de fondo (scripts/pedestrian.gd): camina por `route` (puntos en el espacio de `parent`) y a veces se detiene
## (`pauses`: celular, mirar alrededor). Sin colisión. `variant` = color de la ropa (ver _apply_variant).
func _walker(parent: Node, node_name: String, model_id: String, route: Array, variant := 0, phase := 0.0,
		pauses: Array = [&"phone", &"idle"], speed := 1.3, ping_pong := true) -> Node3D:
	var walker := Node3D.new()
	walker.name = node_name
	walker.set_script(load(SCRIPT_DIR + "pedestrian.gd"))
	var points := PackedVector3Array()
	for p in route:
		points.append(p)
	var anims: Array[StringName] = []
	anims.assign(pauses)
	walker.set("route", points)
	walker.set("pause_anims", anims)
	walker.set("phase", phase)
	walker.set("speed", speed)
	walker.set("ping_pong", ping_pong)
	walker.set("model_id", model_id)
	walker.set("variant", variant)  # la ropa de color la aplica Pedestrian al cargar (los cambios dentro de una escena instanciada no se guardan)
	walker.position = points[0]
	_model(walker, model_id)
	parent.add_child(walker)
	return walker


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
		prompt := "Interactuar", auto := false, single := false) -> Area3D:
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


## Farola: poste + luz de sodio sin sombras. `with_post` = false deja solo la luz (colgada de un cable, de una pared...).
func _lamp(parent: Node, node_name: String, pos: Vector3, energy := 2.0, rng := 16.0,
		color := Color(1.0, 0.62, 0.25), with_post := true) -> void:
	if with_post:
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


func _rain(parent: Node, pos: Vector3) -> GPUParticles3D:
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
	return p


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


## Material de "halo" aditivo con textura radial (farolas, faros, luces lejanas, linternas). Siempre mira a la cámara.
func _glow_material(color: Color) -> StandardMaterial3D:
	var key := "glow|%s" % color
	if _mats.has(key):
		return _mats[key]
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	m.albedo_color = color
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


## Reflejo alargado sobre el asfalto mojado (tira aditiva tumbada en el suelo, más brillante al centro).
func _streak(parent: Node, node_name: String, pos: Vector3, size: Vector2, color: Color) -> MeshInstance3D:
	var key := "streak|%s" % color
	var m: StandardMaterial3D
	if _mats.has(key):
		m = _mats[key]
	else:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
		gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		var tex := GradientTexture2D.new()
		tex.gradient = gradient
		tex.fill = GradientTexture2D.FILL_LINEAR
		tex.fill_from = Vector2(0.5, 0.0)
		tex.fill_to = Vector2(0.5, 1.0)
		tex.width = 32
		tex.height = 128
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = tex
		m.albedo_color = Color(color.r, color.g, color.b, 0.55)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = quad
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = Vector3(-90, 0, 0)  # tumbado sobre la calle, el lado largo a lo largo de Z
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _glow(parent: Node, node_name: String, pos: Vector3, size: float, color: Color) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = quad
	mi.material_override = _glow_material(color)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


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


## Un ocupante del taxi como hablante (la cámara de los diálogos lo encuadra en la llegada): la cara sale del hueso de la cabeza.
func _taxi_actor(model: Node3D, speaker: String) -> void:
	var actor := Node.new()
	actor.name = "Actor" + String(model.name)  # hermano del modelo (lo que cuelga de una escena instanciada no se guarda)
	actor.set_script(load(SCRIPT_DIR + "speaker_actor.gd"))
	actor.set("speaker_id", speaker)
	actor.set("track_head", true)
	actor.set("model_node", NodePath("../" + String(model.name)))
	model.get_parent().add_child(actor)


## El taxi de Wilmer (modelo de Meshy; ver dev/build_models.gd), con Wilmer sentado al volante manejando (animación "drive")
## si `with_driver`. Lo usan el taxi automático y el auto manejable. Los faros son luces de verdad (la malla no emite).
func _taxi_visual(parent: Node, node_name: String, with_driver := true, with_passenger := false) -> Node3D:
	var visual := Node3D.new()
	visual.name = node_name
	_model(visual, "taxi", "TaxiModel")
	_lamp_pairs(visual, 4.4, 0.75, 0.62)
	if with_driver:
		var wilmer := _model(visual, "wilmer", "Driver")
		wilmer.position = DRIVER_SEAT
		wilmer.set("rest_anim", &"drive")
		wilmer.set("talk_anim", &"drive")
		wilmer.set("talk_turn_bias", -0.6)  # al hablar mira de reojo hacia atrás, a su pasajero
		_taxi_actor(wilmer, "WILMER")
		var dash := OmniLight3D.new()  # el resplandor del tablero: sin él Wilmer es una silueta negra en los planos de la llegada
		dash.name = "DashLight"
		dash.position = Vector3(-0.15, 1.15, -0.65)
		dash.light_color = Color(1.0, 0.78, 0.5)
		dash.light_energy = 1.8
		dash.omni_range = 3.0
		dash.shadow_enabled = false
		visual.add_child(dash)
	if with_passenger:  # Nash, sentado atrás a la derecha
		var nash := _model(visual, "nash", "Passenger")
		nash.position = PASSENGER_SEAT
		nash.set("rest_anim", &"sit")
		nash.set("talk_anim", &"sit")
		nash.set("talk_turn_bias", 0.35)  # al hablar mira hacia el chofer
		_taxi_actor(nash, "NASH")
		var cabin := OmniLight3D.new()  # luz tenue de la cabina: que se vea a Nash sentado en el plano de "Agárrese nomás"
		cabin.name = "CabinLight"
		cabin.position = Vector3(0.0, 0.95, 0.45)  # bajo, entre los asientos: arriba dejaba una mancha quemada en el techo
		cabin.light_color = Color(1.0, 0.82, 0.55)
		cabin.light_energy = 0.55  # más y quema el techo y los vidrios en el plano desde atrás de la llegada
		cabin.omni_range = 4.0
		cabin.shadow_enabled = false
		visual.add_child(cabin)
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


## Auto del tráfico. kind: "bus" (el bus interprovincial, largo y alto) o "car" (auto chico). Los autos alternan entre los
## modelos de Meshy (el taxi de Wilmer, el sedán, la combi y la camioneta Toyota `auto_trafico`) y cada uno lleva un tinte de
## `color` sobre su textura, así no se repite. `taxi_sign` marca el modelo del taxi; `model` fuerza uno (taxi, auto_trafico, combi,
## auto_negro). `solid` le pone un cuerpo físico (AnimatableBody3D) para que Nash a pie no lo atraviese (la avenida del terminal).
## El PathFollow3D lleva la meta "kind".
func _add_traffic_car(path: Path3D, node_name: String, kind: String, color: Color, start_offset: float,
		speed: float, taxi_sign := false, model := "", solid := false) -> void:
	var follow := PathFollow3D.new()
	follow.name = node_name
	follow.set_script(load(SCRIPT_DIR + "traffic_car.gd"))
	follow.set("speed", speed)
	follow.set_meta("kind", kind)
	path.add_child(follow)
	follow.loop = true
	follow.progress = start_offset
	var body := Node3D.new()
	body.name = "Body"
	follow.add_child(body)
	var bump_size := Vector3(2.0, 1.6, 4.6)
	if kind == "bus":
		var bus := _model(body, "bus", "Shell")
		_tint_vehicle(bus, color)
		_lamp_pairs(body, 10.4, 0.8, 0.95)
		bump_size = Vector3(2.9, 3.0, 10.6)
	else:
		var variants := ["auto_trafico", "combi", "auto_negro", "taxi"]
		var pick: String = model if model != "" else ("taxi" if taxi_sign else variants[_car_variant % variants.size()])
		_car_variant += 1
		var car := _model(body, pick, "Shell")
		_tint_vehicle(car, color)
		var length := 4.4 if pick == "taxi" else 4.6
		_lamp_pairs(body, length, 0.7, 0.62)
	var bump := Area3D.new()  # zona de choque: el auto del jugador la detecta (capa 16)
	bump.name = "Bump"
	bump.collision_layer = 16
	bump.collision_mask = 0
	bump.monitoring = false
	bump.add_to_group("traffic_bump", true)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bump_size
	cs.shape = shape
	cs.position.y = 1.0 if kind != "bus" else 1.7
	bump.add_child(cs)
	follow.add_child(bump)
	if solid:  # Nash a pie no atraviesa el auto (el tráfico igual frena antes de llegar a él)
		var physical := AnimatableBody3D.new()
		physical.name = "Solid"
		physical.sync_to_physics = false
		var solid_shape := CollisionShape3D.new()
		var solid_box := BoxShape3D.new()
		solid_box.size = Vector3(bump_size.x, bump_size.y, bump_size.z)
		solid_shape.shape = solid_box
		solid_shape.position.y = cs.position.y
		physical.add_child(solid_shape)
		follow.add_child(physical)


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
	# Más arriba del centro y con el pie de foto ENCIMA de la imagen: abajo quedan libres los subtítulos
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.4
	frame.anchor_bottom = 0.4
	frame.offset_left = -220.0
	frame.offset_right = 220.0
	frame.offset_top = -265.0
	frame.offset_bottom = 265.0
	frame.custom_minimum_size = Vector2(440, 530)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctl.add_child(frame)
	var caption := Label.new()
	caption.name = "ZoomCaption"
	_unique(caption)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(caption, 22, Color(0.9, 0.9, 0.9), 6)
	frame.add_child(caption)
	var tex := TextureRect.new()
	tex.name = "ZoomTexture"
	_unique(tex)
	tex.custom_minimum_size = Vector2(440, 490)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(tex)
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
	# compacto y pegado arriba: debajo queda libre la franja del ventanal (protesta y banderola de la sala)
	panel.offset_left = -390.0
	panel.offset_right = 390.0
	panel.offset_top = 84.0
	panel.offset_bottom = 84.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.06, 0.09, 0.92), Color(1.0, 0.85, 0.3), 3, 8))
	ctl.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	var title := Label.new()
	title.name = "StakesTitle"
	title.text = "LO QUE ESTÁ EN JUEGO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 27, Color(1.0, 0.85, 0.3), 5)
	vbox.add_child(title)
	var subtitle := Label.new()
	subtitle.name = "StakesSubtitle"
	_unique(subtitle)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(subtitle, 16, Color(0.75, 0.78, 0.84), 3)
	vbox.add_child(subtitle)
	var rows := VBoxContainer.new()
	rows.name = "StakesRows"
	_unique(rows)
	rows.add_theme_constant_override("separation", 6)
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
	_model(visual, "nash")  # Nash de Meshy/Mixamo: idle / walk / run (player.gd) y talk (SpeakerActor)

	var yaw := Node3D.new()
	yaw.name = "CameraYaw"
	yaw.position.y = 1.62
	root.add_child(yaw)
	var pitch := Node3D.new()
	pitch.name = "CameraPitch"
	pitch.rotation.x = -0.1  # menos picada: la cámara ya no mira las piernas desde arriba
	yaw.add_child(pitch)
	var arm := SpringArm3D.new()
	arm.name = "Arm"
	arm.spring_length = 1.85  # cámara de GTA: cerca, un poco por encima del hombro derecho (antes 2.3: se veían las piernas enteras)
	arm.margin = 0.2
	arm.collision_mask = 1
	pitch.add_child(arm)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	cam.fov = 62.0
	cam.h_offset = 0.45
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
	# El menú (video, velo que tapa el mockup, opciones y sonidos) se arma por código en scripts/main_menu.gd.
	var root := Control.new()
	root.name = "MainMenu"
	_ctl_full(root)
	root.set_script(load(SCRIPT_DIR + "main_menu.gd"))
	_save(root, "res://scenes/MainMenu.tscn")


# ======================================================================
# L_Terminal
# ======================================================================

func _build_terminal() -> void:
	var root := Node3D.new()
	root.name = "Terminal"
	root.set_script(load(SCRIPT_DIR + "terminal_level.gd"))
	root.set("default_state", 1)  # TERMINAL (la intro ahora vive en su propia escena)
	_world(root)
	# Menos niebla que en otras escenas: hay que ver los edificios de atrás (sigue siendo exponencial simple)
	(root.get_node("WorldEnvironment") as WorldEnvironment).environment.fog_density = 0.013

	# Patio, edificios, arco azul, avenida, buses, pasaje de carpas amarillas, cables y farolas (fieles a reference/terminal/)
	TerminalTown.build(self, root)

	# Llegada estilo Resident Evil 4: un auto negro viejo entra por el arco, deja a Nash en el sur del patio y se va
	TerminalExtras.build_black_car(self, root)
	var arrival_cam := Camera3D.new()
	arrival_cam.name = "ArrivalCam"
	arrival_cam.position = Vector3(0.5, 1.6, 27.0)  # del lado de la puerta derecha, donde baja Nash
	arrival_cam.basis = Basis.looking_at((Vector3(-6.0, 1.0, 20.0) - arrival_cam.position).normalized(), Vector3.UP)
	arrival_cam.fov = 56.0
	root.add_child(arrival_cam)

	# Anticuchera en el norte, entre los dos quioscos (el puesto lo arma TerminalTown._anticucho_stand); atiende de cara al patio (sur)
	var ap: Vector3 = TerminalTown.ANTICUCHO_POS
	_npc(root, "Anticuchera", Vector3(ap.x, 0, ap.z - 0.95), Color(0.8, 0.3, 0.3), "", "ANTICUCHERA", 180.0, "npc_anticuchera")
	_interactable(root, "InteractAnticuchera", "TERM_ANTICUCHERA", Vector3(ap.x + 0.4, 1.5, ap.z + 1.3), Vector3(2.6, 3, 3), "Hablar")  # angosta: no se pisa con el quiosco de al lado
	# Mientras está de pie, pregona solo "¡Anticuchos, anticuchos!" (voz 3D que se apaga con la distancia; ver JaladoresChase.call_lines)
	var anticuchera_chase := Node.new()
	anticuchera_chase.name = "JaladoresChaseAnticuchera"
	anticuchera_chase.set_script(load(SCRIPT_DIR + "jaladores_chase.gd"))
	root.add_child(anticuchera_chase)
	anticuchera_chase.set("chasers", [NodePath("../Anticuchera")] as Array[NodePath])
	anticuchera_chase.set("call_lines", PackedStringArray(["AMBIENTE_ANTICUCHERA_01"]))
	anticuchera_chase.set("yield_radius", 0.0)  # está detrás de su puesto: no se corre cuando Nash pasa

	# Los quioscos del norte (periódicos con la portada de Lucía, golosinas), los autos en fila y el afiche en la fachada sur los arma
	# TerminalTown._arrival_zone

	# Tres cobradores en el noroeste, delante de los buses estacionados contra el muro oeste (todos tras el mismo pasajero) + trigger
	# automático cuando Nash se acerca. Miran al este (al patio, de donde llega la gente). Sin colisión: no le cierran el paso a Nash.
	var chasers: Array[NodePath] = []
	var cobradores := [
		["Jalador1", Vector3(-15.4, 0, -3.9), "JALADOR_1", "npc_cobrador_1", -82.0],
		["Jalador2", Vector3(-14.8, 0, -0.3), "JALADOR_2", "npc_cobrador_2", -96.0],
		["Jalador3", Vector3(-15.6, 0, 3.3), "JALADOR_3", "npc_cobrador_3", -80.0],
	]
	for c in cobradores:
		_npc(root, c[0], c[1], Color.WHITE, "Mismo: 0\nSuyo: 1", c[2], c[4], c[3], false)
		chasers.append(NodePath("../" + c[0]))
	# El pasajero que se les escapa (un joven con ropa distinta a la de los peatones): aparece al empezar TERM_JALADORES y cruza el
	# patio hacia el este, delante de Nash
	var passenger := Node3D.new()
	passenger.name = "Pasajero"
	root.add_child(passenger)
	_model(passenger, "npc_joven")
	var chase := Node.new()
	chase.name = "JaladoresChase"
	chase.set_script(load(SCRIPT_DIR + "jaladores_chase.gd"))
	root.add_child(chase)
	chase.set("chasers", chasers)
	chase.set("call_lines", PackedStringArray(["TERM_JALADORES_01", "TERM_JALADORES_02", "TERM_JALADORES_03"]))
	chase.set("passenger", NodePath("../Pasajero"))
	chase.set("passenger_route", PackedVector3Array([Vector3(-11.5, 0, -0.5), Vector3(-4.0, 0, 4.5), Vector3(4.0, 0, 7.5),
		Vector3(14.0, 0, 9.5), Vector3(27.0, 0, 11.0), Vector3(38.0, 0, 12.0)]))
	# El volumen que dispara la escena: la zona de los cobradores (a ~28 m de donde Nash recibe el control)
	_interactable(root, "TriggerJaladores", "TERM_JALADORES", Vector3(-13.0, 1.5, 2.0), Vector3(12, 3, 12),
		"", true, true)

	# Otros tres cobradores en el noreste, delante de la fila de autos bajo el edificio azul de arcos: llaman a los pasajeros (reposo y
	# gestos) sin moverse. Sin diálogo propio ni pasajero que perseguir; miran al sur, al patio.
	var ne_chasers: Array[NodePath] = []
	for c in [["JaladorNE1", Vector3(13.6, 0, -10.1), "npc_cobrador_2", 170.0], ["JaladorNE2", Vector3(17.2, 0, -10.4), "npc_cobrador_3", 185.0],
			["JaladorNE3", Vector3(20.8, 0, -10.0), "npc_cobrador_1", 196.0]]:
		_npc(root, c[0], c[1], Color.WHITE, "", "", c[3], c[2], false)
		ne_chasers.append(NodePath("../" + c[0]))
	var ne_chase := Node.new()
	ne_chase.name = "JaladoresChaseNE"
	ne_chase.set_script(load(SCRIPT_DIR + "jaladores_chase.gd"))
	root.add_child(ne_chase)
	ne_chase.set("chasers", ne_chasers)
	ne_chase.set("call_lines", PackedStringArray(["TERM_JALADORES_02", "TERM_JALADORES_03", "TERM_JALADORES_01"]))
	# Al acercarse a ellos (una sola vez) Nash comenta qué tipo de mercado es: competencia monopolística, "tipo bazar"
	_interactable(root, "TriggerJaladoresNE", "TERM_JALADORES_NE", Vector3(17.2, 1.5, -6.5), Vector3(14, 3, 9), "", true, true)

	# Salida por el arco: Wilmer espera afuera, en la avenida, apoyado en su station wagon blanca
	var taxi_pos := Vector3(-33.5, 0, 48.3)
	TerminalTown.taxi(self, root, taxi_pos)
	# Wilmer entre el taxi y el patio: de espaldas al auto, la cara hacia el terminal (norte, -Z)
	TerminalExtras.build_wilmer_leaning(self, root, taxi_pos, Vector3(0, 0, -1.45))
	_interactable(root, "InteractTaxi", "TERM_TAXI", Vector3(-32.5, 1.5, 46.0), Vector3(8, 3, 6), "Tomar el taxi", false, true)

	# Zonas prohibidas de la avenida: si Nash sigue de largo (al este, al oeste) o cruza al otro lado, lo regresan junto a Wilmer
	# ("¡Así no llegará a la reunión!"). Lo permitido: la vereda y el carril norte entre x = -52 y 10, donde espera el taxi.
	# (altas, 40 m: la avenida sube hacia el oeste y una caja baja se quedaría por debajo del suelo)
	# Y el mercado del norte (el pasaje): entrar más de unos pasos lo regresa a la boca ("Por ahí no: no llegaré a la reunión")
	for zone: Array in [["ReturnEast", Vector3(49, 18, 76.5), Vector3(78, 40, 71), "avenue"],
			["ReturnWest", Vector3(-70, 18, 76.5), Vector3(36, 40, 71), "avenue"],
			["ReturnSouth", Vector3(-21, 18, 89.5), Vector3(62, 40, 45), "avenue"],  # empieza en z 67: Nash cruza por el hueco de la mediana a la otra pista, hasta poco antes de los autos estacionados del sur (z 69.5)
			["ReturnPassage", Vector3(-1.0, 1.5, -41.0), Vector3(12, 3, 36), "passage"]]:
		var area := Area3D.new()
		area.name = zone[0]
		area.set_script(load(SCRIPT_DIR + "return_zone.gd"))
		area.set("kind", zone[3])
		area.position = zone[1]
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = zone[2]
		shape_node.shape = shape
		area.add_child(shape_node)
		root.add_child(area)

	_spawn_player(root, Vector3(-3.0, 0.1, 14.5))
	_save(root, "res://scenes/Terminal.tscn")


# ======================================================================
# L_Taxi
# ======================================================================

# ======================================================================
# L_Paragsha
# ======================================================================

# ======================================================================
# Dawn: epílogo "PASCO, 6:00 A.M." (dawn.gd cambia cielo, luces, multitud y cámara por final)
# ======================================================================

func _build_dawn() -> void:
	BuildDawn.build(self)
