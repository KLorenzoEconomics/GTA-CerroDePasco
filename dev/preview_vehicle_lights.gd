extends SceneTree
## Capturas de noche de los vehículos con sus luces (ventana real, NO headless):
##   Godot --path . --script res://dev/preview_vehicle_lights.gd -- --out=res://_shots [--day] [--no-lights] [--only=auto_trafico]
## (--no-lights: los modelos tal cual, para ver dónde están los faros pintados en la textura; --only: solo esas tomas de cerca)
## Saca una captura de frente y otra de atrás de cada vehículo, y una de los cinco juntos con los frenos.

var _out := "res://_shots"


func _initialize() -> void:
	var day := false
	var lights := true
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): _out = arg.get_slice("=", 1)
		elif arg == "--day": day = true
		elif arg == "--no-lights": lights = false
		elif arg.begins_with("--only="): only = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	var root := Node3D.new()
	get_root().add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.12, 0.16) if day else Color(0.02, 0.03, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.52, 0.58) if day else Color(0.12, 0.15, 0.2)
	env.ambient_light_energy = 0.8 if day else 0.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.18, 0.20)
	env.fog_density = 0.022
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	floor_mi.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.1, 0.11, 0.12)
	floor_mat.roughness = 0.25
	floor_mi.material_override = floor_mat
	root.add_child(floor_mi)
	var ids := ["taxi", "auto_negro", "bus", "combi", "auto_trafico"]
	var cars: Array[Node3D] = []
	for i in ids.size():
		var holder := Node3D.new()
		holder.position = Vector3((i - 2) * 7.0, 0.0, 0.0)
		root.add_child(holder)
		var model := (load("res://scenes/models/%s.scn" % ids[i]) as PackedScene).instantiate() as Node3D
		holder.add_child(model)
		if lights:
			VehicleLights.dress(model, VehicleLights.Mode.ON)
		cars.append(holder)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	await create_timer(0.5).timeout
	var shots := [
		["all_front", Vector3(0, 2.2, -18), Vector3(0, 1, 0), 55.0],
		["all_back", Vector3(0, 2.2, 18), Vector3(0, 1, 0), 55.0],
	]
	if only != "":
		shots.clear()
	for i in ids.size():
		if only != "" and ids[i] != only:
			continue
		var x := (i - 2) * 7.0
		shots.append([ids[i] + "_close", Vector3(x - 0.6, 1.1, -4.2), Vector3(x, 0.8, -1.5), 40.0])
		shots.append([ids[i] + "_front", Vector3(x - 3.5, 1.2, -6.5), Vector3(x, 0.8, 0), 45.0])
		shots.append([ids[i] + "_back", Vector3(x + 3.5, 1.4, 6.5), Vector3(x, 0.8, 0), 45.0])
		shots.append([ids[i] + "_back_close", Vector3(x - 2.2, 2.5, 5.0), Vector3(x, 0.8, 2.0), 45.0])  # de cerca y desde arriba (como Nash a pie)
	for s: Array in shots:
		cam.global_position = s[1]
		cam.look_at(s[2], Vector3.UP)
		cam.fov = s[3]
		for _f in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/lights_%s%s.png" % [_out, s[0], "" if lights else "_raw"])
		print("captura ", s[0])
	quit()
