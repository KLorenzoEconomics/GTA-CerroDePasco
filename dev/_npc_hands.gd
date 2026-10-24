extends SceneTree
## Render de un NPC de frente y de costado, en reposo (idle). Args: carpeta escena [animación]
func _init() -> void:
	var root := Node3D.new()
	get_root().add_child.call_deferred(root)
	await process_frame
	var args := OS.get_cmdline_user_args()
	var npc := (load(args[1]) as PackedScene).instantiate() as Node3D
	root.add_child(npc)
	var ap := npc.get_node("AnimationPlayer") as AnimationPlayer
	var anim := args[2] if args.size() > 2 else "idle"
	if ap.has_animation(anim):
		ap.play(anim)
		ap.seek(0.5, true)
		ap.pause()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.25, 0.3, 0.35)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 20, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 35
	cam.make_current()
	for s in [["front", Vector3(0, 1.0, -3.2)], ["side", Vector3(3.2, 1.0, 0)], ["hand", Vector3(0.9, 0.9, -1.3)], ["sidel", Vector3(-3.2, 1.0, 0)]]:
		cam.global_position = s[1]
		cam.look_at(Vector3(0, 0.95 if s[0] != "hand" else 0.85, 0), Vector3.UP)
		for i in 6: await process_frame
		get_root().get_texture().get_image().save_png(args[0] + "/" + s[0] + ".png")
	quit()
