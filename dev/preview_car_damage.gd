extends SceneTree
## El daño de la carrocería del taxi a la luz (ventana real): nuevo, un golpe, varios y destrozado, de frente, de lado, de atrás y de cerca.
## Ejecutar:  Godot --path . --resolution 1100x700 --script res://dev/preview_car_damage.gd -- <carpeta> [vehículo: taxi|auto_negro|combi...]

func _init() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var model_id := OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "taxi"
	var root := Node3D.new()
	get_root().add_child.call_deferred(root)
	await process_frame
	var taxi := Node3D.new()
	root.add_child(taxi)
	var model := (load("res://scenes/models/%s.scn" % model_id) as PackedScene).instantiate() as Node3D
	taxi.add_child(model)
	var damage := CarDamage.new()
	taxi.add_child(damage)
	damage.setup(taxi, taxi, model)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.09, 0.1, 0.13)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.52, 0.58)
	env.environment.ambient_light_energy = 0.8
	root.add_child(env)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	floor_mesh.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.18, 0.18, 0.19)
	floor_mesh.material_override = floor_material
	root.add_child(floor_mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_energy = 1.6
	root.add_child(sun)
	var fill := OmniLight3D.new()  # la luz cálida de una farola
	fill.position = Vector3(-4.0, 3.5, 3.0)
	fill.light_color = Color(1.0, 0.72, 0.4)
	fill.light_energy = 3.0
	fill.omni_range = 14.0
	root.add_child(fill)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var length := 4.4
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		length = maxf(length, maxf((mi as MeshInstance3D).get_aabb().size.x, (mi as MeshInstance3D).get_aabb().size.z) if (mi as MeshInstance3D).name == "Body" else 0.0)
	var k := length / 4.4  # un bus de 10 m: cámara y golpes más lejos
	var kw := sqrt(k)
	var tall := 1.0 + (k - 1.0) * 0.5
	var views := {
		"frente": [Vector3(-3.0, 1.6, -5.0) * k * Vector3(kw / k, tall, 1.0), Vector3(0, 0.7 * tall, -0.5 * k), 42.0],
		"lado": [Vector3(5.6 * kw, 1.4 * tall, 0.2), Vector3(0, 0.7 * tall, 0), 42.0 + (k - 1.0) * 14.0],
		"atras": [Vector3(3.0, 1.6, 5.2) * k * Vector3(kw / k, tall, 1.0), Vector3(0, 0.7 * tall, 0.5 * k), 42.0],
		"cerca": [Vector3(2.7 * kw, 1.0 * tall, -2.0 * k), Vector3(0.9 * kw, 0.6 * tall, -1.0 * k), 38.0],
	}
	var stages := [
		["0_nuevo", []],
		["1_un_golpe", [[16.0, Vector3(0.92, 0.6, -1.0)]]],
		["2_varios", [[18.0, Vector3(-0.92, 0.6, 0.6)], [14.0, Vector3(0.0, 0.6, 2.2)], [20.0, Vector3(-0.5, 0.6, -2.2)]]],
		["3_destrozado", [[20.0, Vector3(0.92, 0.6, 1.2)], [20.0, Vector3(0.5, 0.6, -2.2)], [20.0, Vector3(-0.92, 0.6, -0.6)], [20.0, Vector3(0.4, 0.6, 2.2)]]],
	]
	for stage: Array in stages:
		for h: Array in stage[1]:
			var at: Vector3 = h[1]
			damage.hit(h[0], Vector3(at.x * kw, at.y * tall, at.z * k))
		for name: String in views:
			var v: Array = views[name]
			cam.fov = v[2]
			cam.global_position = v[0]
			cam.look_at(v[1], Vector3.UP)
			for frame in 6:
				await process_frame
			get_root().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out, model_id, stage[0], name])
	quit()
