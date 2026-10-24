extends SceneTree
## Render de la nuca de Nash sentado (como en la intro), desde varios ángulos. Args: carpeta [textura]
func _init() -> void:
	var root := Node3D.new()
	get_root().add_child.call_deferred(root)
	await process_frame
	var args := OS.get_cmdline_user_args()
	var nash := (load("res://scenes/models/nash.scn") as PackedScene).instantiate() as Node3D
	root.add_child(nash)
	if args.size() > 1:
		for mi in nash.find_children("*", "MeshInstance3D", true, false):
			var m := ((mi as MeshInstance3D).material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			m.albedo_texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(args[1])))
			(mi as MeshInstance3D).material_override = m
	var ap := nash.get_node("AnimationPlayer") as AnimationPlayer
	ap.play("sit")
	ap.seek(1.0, true)
	ap.pause()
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
	for i in 4: await process_frame
	var sk := nash.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var neck := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Neck")).origin
	print("cuello en ", neck)
	var shots := [["back", Vector3(0, 0.05, 0.8)], ["side", Vector3(0.8, 0.05, 0.1)], ["backside", Vector3(0.55, 0.1, 0.55)], ["otherside", Vector3(-0.55, 0.1, 0.55)], ["profile", Vector3(-0.8, 0.05, -0.05)], ["sidel", Vector3(-0.75, 0.05, 0.25)]]
	for s in shots:
		cam.global_position = neck + s[1]
		cam.look_at(neck + Vector3(0, 0.02, 0), Vector3.UP)
		for i in 6: await process_frame
		get_root().get_texture().get_image().save_png(args[0] + "/neck_" + s[0] + ".png")
	quit()
