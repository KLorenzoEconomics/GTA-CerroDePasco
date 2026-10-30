extends SceneTree
## Primeros planos del cuello y los hombros de un personaje (ventana real, NO headless):
##   Godot --path . --script res://dev/preview_neck.gd -- --who=nash --out=res://_shots
var _out := "res://_shots"


func _initialize() -> void:
	var who := "nash"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--who="): who = arg.get_slice("=", 1)
		elif arg.begins_with("--out="): _out = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	var root := Node3D.new()
	get_root().add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.13, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -35, 0)
	sun.light_energy = 1.3
	root.add_child(sun)
	var model := (load("res://scenes/models/%s.scn" % who) as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 12.0
	await create_timer(0.8).timeout
	var target := Vector3(0, 1.52, 0)
	for v: Array in [["back", Vector3(0, 1.62, 1.1)], ["left", Vector3(-1.1, 1.55, -0.1)], ["right", Vector3(1.1, 1.55, -0.1)],
			["front", Vector3(0, 1.6, -1.1)], ["frontleft", Vector3(-0.8, 1.65, -0.8)], ["frontright", Vector3(0.8, 1.65, -0.8)],
			["backleft", Vector3(-0.8, 1.65, 0.8)], ["backright", Vector3(0.8, 1.65, 0.8)]]:
		cam.global_position = v[1]
		cam.look_at(target, Vector3.UP)
		for _f in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/neck_%s_%s.png" % [_out, who, v[0]])
	quit()
