extends SceneTree
## Afina el agarre del celular de Valdivia (SALA_01_01) con la animación de verdad, de cerca (ventana real).
## Godot --path . --resolution 800x800 --script res://dev/_valdivia_phone.gd -- <carpeta> px py pz rx ry rz   (metros y grados del agarre en el hueso de la mano)
func _init() -> void:
	var root := Node3D.new()
	get_root().add_child.call_deferred(root)
	await process_frame
	var args := OS.get_cmdline_user_args()
	var pos := Vector3(float(args[1]), float(args[2]), float(args[3]))
	var rot := Vector3(deg_to_rad(float(args[4])), deg_to_rad(float(args[5])), deg_to_rad(float(args[6])))
	var model := (load("res://scenes/models/valdivia.scn") as PackedScene).instantiate() as CharacterModel
	root.add_child(model)
	model.attach_phone("mixamorig_LeftHand", Transform3D(Basis.from_euler(rot), pos))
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
	cam.fov = 22
	cam.make_current()
	await process_frame
	model.set_pose(&"phone")
	await create_timer(1.0).timeout
	var phone := model.find_child("Phone", true, false) as Node3D
	for i in 3:
		await create_timer(0.9).timeout
		var focus := Vector3(phone.global_position.x * 0.5, 1.5, 0.0)
		for view in [["front", Vector3(0, 1.55, -2.0)], ["right", Vector3(2.0, 1.55, 0)], ["left", Vector3(-2.0, 1.55, 0)]]:
			cam.global_position = view[1]
			cam.look_at(focus, Vector3.UP)
			for k in 3: await process_frame
			get_root().get_texture().get_image().save_png("%s/%s_%d.png" % [args[0], view[0], i])
	quit()
