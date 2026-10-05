extends Node3D
## Capturas de los modelos con ventana real (NO headless): cada personaje y cada vehículo con su luz de prueba.
##   Godot --path . res://dev/PreviewModels.tscn -- --what=nash --anim=talk --out=res://_shots
## --what: id de un personaje o vehículo, "characters" (los 5 en fila) o "vehicles" (los 5 en fila). --yaw=<grados>.
## --views=front,side,top,close (por defecto front) saca una captura por vista.

var _out := "res://_shots"


func _ready() -> void:
	var what := "characters"
	var anim := "idle"
	var yaw := 0.0
	var views := PackedStringArray(["front"])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--what="): what = arg.get_slice("=", 1)
		elif arg.begins_with("--anim="): anim = arg.get_slice("=", 1)
		elif arg.begins_with("--out="): _out = arg.get_slice("=", 1)
		elif arg.begins_with("--yaw="): yaw = float(arg.get_slice("=", 1))
		elif arg.begins_with("--views="): views = arg.get_slice("=", 1).split(",", false)
	DirAccess.make_dir_recursive_absolute(_out)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.18, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.68)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.light_energy = 1.2
	add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 30)
	floor_mi.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.22, 0.24, 0.27)
	floor_mi.material_override = floor_mat
	add_child(floor_mi)

	var ids: Array = []
	var is_vehicle := false
	match what:
		"characters": ids = ["nash", "wilmer", "lucia", "valdivia", "lourdes"]
		"npcs": ids = ["npc_cobrador_1", "npc_cobrador_2", "npc_cobrador_3", "npc_joven", "npc_senorita"]
		"vehicles":
			ids = ["taxi", "auto_negro", "bus", "combi", "auto_trafico"]
			is_vehicle = true
		_:
			ids = [what]
			is_vehicle = what in ["taxi", "auto_negro", "bus", "combi", "auto_trafico"]
	var spacing := 7.0 if is_vehicle else 1.6
	var x := -spacing * (ids.size() - 1) * 0.5
	var tris := 0
	for id: String in ids:
		var node: Node3D = (load("res://scenes/models/%s.scn" % id) as PackedScene).instantiate()
		node.position.x = x
		node.rotation_degrees.y = yaw
		add_child(node)
		x += spacing
		if node is CharacterModel:
			var cm := node as CharacterModel
			if anim == "none":
				pass
			elif not cm.play(anim, 0.0):
				cm.play("idle", 0.0)
			print(id, " anims=", cm.player.get_animation_list())
		for n in _all(node):
			if n is MeshInstance3D and n.mesh:
				for s in n.mesh.get_surface_count():
					tris += (n.mesh.surface_get_array_index_len(s)) / 3
	print("triángulos totales: ", tris)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 35.0
	cam.make_current()
	await get_tree().create_timer(0.8).timeout
	for id: String in ids:  # pies y cabeza (m sobre el suelo) con la animación ya corriendo: los pies deben quedar en ~0
		var model := get_child(get_child_count() - 1)
		for n in get_children():
			if n is CharacterModel and n.character_id == id.trim_prefix("npc_"):
				var sk := n.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
				var toe := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_LeftToeBase"))
				var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Head"))
				print("alturas ", id, ": pie ", snappedf(toe.origin.y, 0.01), " cabeza ", snappedf(head.origin.y, 0.01))
	for view in views:
		var width := spacing * (ids.size() - 1) + (10.0 if is_vehicle else 1.6)
		var h := 0.95 if not is_vehicle else 1.0
		match view:
			"front":
				cam.position = Vector3(0, h + 0.2, -width * 0.9)
				cam.look_at(Vector3(0, h, 0))
			"side":
				cam.position = Vector3(width * 0.9, h + 0.2, 0)
				cam.look_at(Vector3(0, h, 0))
			"back":
				cam.position = Vector3(0, h + 0.2, width * 0.9)
				cam.look_at(Vector3(0, h, 0))
			"top":
				cam.position = Vector3(0, width * 0.9 + 3.0, 0.01)
				cam.look_at(Vector3(0, 0, 0))
			"close":
				cam.position = Vector3(0, 1.62, 1.1)
				cam.look_at(Vector3(0, 1.58, 0))
		print("cam ", cam.global_position, " fwd ", -cam.global_transform.basis.z, " current=", cam.current)
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/model_%s_%s.png" % [_out, what, view])
		print("captura ", what, " ", view)
	get_tree().quit()


func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out
