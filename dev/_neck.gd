extends SceneTree
func _init() -> void:
	var root := Node3D.new()
	get_root().add_child.call_deferred(root)
	await process_frame
	await process_frame
	var nash := (load("res://scenes/models/nash.scn") as PackedScene).instantiate()
	root.add_child(nash)
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:  # TEXOVR: textura alternativa para comparar
		for mi in nash.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
			if m != null:
				m = m.duplicate()
				m.albedo_texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(args[1])))
				(mi as MeshInstance3D).material_override = m
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.25, 0.3, 0.35)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 30
	cam.make_current()
	var out := OS.get_cmdline_user_args()[0]
	var shots := [["back", Vector3(0, 1.62, 0.75)], ["side", Vector3(0.75, 1.62, 0.15)], ["backside", Vector3(0.55, 1.65, 0.55)], ["otherside", Vector3(-0.6, 1.63, 0.35)], ["profile", Vector3(-0.8, 1.62, -0.05)], ["low", Vector3(0.45, 1.45, 0.6)]]
	for s in shots:
		cam.global_position = s[1]
		cam.look_at(Vector3(0, 1.58, 0.0), Vector3.UP)
		for i in 8: await process_frame
		get_root().get_texture().get_image().save_png(out + "/neck_" + s[0] + ".png")
	quit()
