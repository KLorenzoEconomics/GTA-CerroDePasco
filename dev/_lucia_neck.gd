extends SceneTree
## Cuello de Lucía de cerca: frente, tres cuartos, costado y nuca. Godot --path . --resolution 800x800 --script res://dev/_lucia_neck.gd -- <carpeta> [escena] [anim]
func _init() -> void:
	var root := Node3D.new()
	get_root().add_child.call_deferred(root)
	await process_frame
	var args := OS.get_cmdline_user_args()
	var scene := args[1] if args.size() > 1 else "res://scenes/models/lucia.scn"
	var npc := (load(scene) as PackedScene).instantiate() as Node3D
	root.add_child(npc)
	if args.size() > 3:  # textura de prueba para el cuerpo
		var tex := ImageTexture.create_from_image(Image.load_from_file(args[3]))
		for mi in npc.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
			if m != null:
				m = m.duplicate()
				m.albedo_texture = tex
				(mi as MeshInstance3D).material_override = m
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
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.75)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 20, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 22
	cam.make_current()
	for s in [["front", Vector3(0, 1.5, -1.8)], ["tq", Vector3(1.2, 1.55, -1.4)], ["side", Vector3(1.9, 1.5, 0)], ["back", Vector3(0, 1.55, 1.8)], ["tqback", Vector3(-1.2, 1.6, 1.4)]]:
		cam.global_position = s[1]
		cam.look_at(Vector3(0, 1.47, 0), Vector3.UP)
		for i in 6: await process_frame
		get_root().get_texture().get_image().save_png(args[0] + "/" + s[0] + ".png")
	quit()
