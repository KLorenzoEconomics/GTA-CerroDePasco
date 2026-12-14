extends SceneTree
## Afina el celular en la oreja de Valdivia (SALA_01_01) con la animación de verdad, de cerca (ventana real).
## Godot --path . --resolution 800x800 --script res://dev/_valdivia_phone.gd -- <carpeta> [archivo con "px py pz rx ry rz  hx hy hz hrx hry hrz  ex ey ez"]
## (celular y muñeca respecto del hueso de la cabeza, en metros y grados; codo en ejes del personaje). Sin archivo usa lo de paragsha_level.gd.
func _init() -> void:
	var root := Node3D.new()
	get_root().add_child.call_deferred(root)
	await process_frame
	var args := OS.get_cmdline_user_args()
	var model := (load("res://scenes/models/valdivia.scn") as PackedScene).instantiate() as CharacterModel
	root.add_child(model)
	var level_script := load("res://scripts/paragsha_level.gd") as GDScript
	var constants := level_script.get_script_constant_map()
	var phone_grip: Transform3D = constants["VALDIVIA_PHONE_GRIP"]
	var hand_grip: Transform3D = constants["VALDIVIA_HAND_GRIP"]
	var elbow: Vector3 = constants["VALDIVIA_ELBOW"]
	if args.size() > 1:
		var v := FileAccess.get_file_as_string(args[1]).split_floats(" ", false)
		phone_grip = Transform3D(Basis.from_euler(Vector3(deg_to_rad(v[3]), deg_to_rad(v[4]), deg_to_rad(v[5]))), Vector3(v[0], v[1], v[2]))
		hand_grip = Transform3D(Basis.from_euler(Vector3(deg_to_rad(v[9]), deg_to_rad(v[10]), deg_to_rad(v[11]))), Vector3(v[6], v[7], v[8]))
		elbow = Vector3(v[12], v[13], v[14])
	model.hold_phone_at_ear(phone_grip, hand_grip, elbow)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.22, 0.28)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 20, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 13
	cam.make_current()
	await process_frame
	model.set_pose(&"phone")
	await create_timer(1.0).timeout
	var phone := model.find_child("Phone", true, false) as Node3D
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var head_bone := skeleton.find_bone("mixamorig_Head")
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(head_bone)
	var axes := model.global_basis.inverse() * head.basis.orthonormalized()
	print("cabeza en el modelo: x=", axes.x.snappedf(0.01), " y=", axes.y.snappedf(0.01), " z=", axes.z.snappedf(0.01), " origen=", head.origin.snappedf(0.001))
	for i in 3:
		await create_timer(0.9).timeout
		var focus := head.origin * Vector3(1, 1, 1) + Vector3(0, 0.08, 0)
		focus = (skeleton.global_transform * skeleton.get_bone_global_pose(head_bone)).origin + Vector3(0, 0.0, 0)
		for view in [["front", Vector3(0, 0.05, -3.0)], ["right", Vector3(3.0, 0.05, 0)], ["left", Vector3(-3.0, 0.05, 0)], ["tq", Vector3(-2.1, 0.1, -2.1)]]:
			cam.global_position = focus + view[1]
			cam.look_at(focus, Vector3.UP)
			for k in 3: await process_frame
			get_root().get_texture().get_image().save_png("%s/%s_%d.png" % [args[0], view[0], i])
	quit()
