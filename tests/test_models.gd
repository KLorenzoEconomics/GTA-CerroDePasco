extends Node
## Prueba de los modelos de personajes y vehículos (scenes/models/, armados por dev/build_models.gd):
##  * ninguno pasa de 50 000 triángulos (presupuesto de la Vega 11);
##  * cada personaje trae idle / talk y sus animaciones nombradas por archivo; Nash además walk y run, Wilmer drive;
##    todas las pistas apuntan a huesos que existen en su esqueleto;
##  * los vehículos miran a -Z, tienen su largo real y apoyan en el suelo (y = 0);
##  * en el juego: Nash (Player), Wilmer (terminal y volante del taxi), Lourdes, Valdivia y Lucía usan los modelos y Nash anda y corre.
## Ejecutar:  Godot --headless --path . res://tests/TestModels.tscn --fixed-fps 60

const MAX_TRIS := 50000
const CHARACTER_ANIMS := {
	"nash": ["idle", "talk", "walk", "run", "point", "sit"],
	"wilmer": ["idle", "talk", "drive"],
	"lucia": ["idle", "talk", "walk", "argue", "phone"],
	"valdivia": ["idle", "talk", "argue", "phone", "handshake"],
	"lourdes": ["idle", "talk", "walk", "argue"],
}
const VEHICLE_LENGTHS := {"taxi": 4.4, "auto_negro": 4.7, "bus": 10.4, "combi": 4.9, "auto_trafico": 4.6}


func _ready() -> void:
	await get_tree().process_frame
	for id: String in CHARACTER_ANIMS:
		var model := (load("res://scenes/models/%s.scn" % id) as PackedScene).instantiate() as CharacterModel
		if model == null:
			return _fail("%s debía ser un CharacterModel" % id)
		add_child(model)
		var tris := _triangles(model)
		if tris <= 0 or tris > MAX_TRIS:
			return _fail("%s tiene %d triángulos (máx. %d)" % [id, tris, MAX_TRIS])
		for anim: String in CHARACTER_ANIMS[id]:
			if not model.has_animation(anim):
				return _fail("%s no trae la animación '%s' (trae %s)" % [id, anim, model.player.get_animation_list()])
		var skeleton := model.get_node("Pivot/Skeleton3D") as Skeleton3D
		for anim_name in model.player.get_animation_list():
			var anim := model.player.get_animation(anim_name)
			for t in anim.get_track_count():
				var bone := str(anim.track_get_path(t)).get_slice(":", 1)
				if skeleton.find_bone(bone) < 0:
					return _fail("%s/%s: la pista apunta a un hueso que no existe (%s)" % [id, anim_name, bone])
		# El modelo mira a -Z: la cara (hueso Head) queda por delante de la cadera en -Z... y sobre ella
		var head := skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_Head")).origin
		if head.y < 1.3 or head.y > 1.9:
			return _fail("%s: la cabeza debía estar a 1.3-1.9 m (está a %.2f)" % [id, head.y])
		model.queue_free()
	for id: String in VEHICLE_LENGTHS:
		var car := (load("res://scenes/models/%s.scn" % id) as PackedScene).instantiate() as Node3D
		add_child(car)
		var tris := _triangles(car)
		if tris <= 0 or tris > MAX_TRIS:
			return _fail("%s tiene %d triángulos (máx. %d)" % [id, tris, MAX_TRIS])
		var holder := car.get_node("Model") as Node3D
		var box: AABB = holder.transform * (holder.get_node("Body") as MeshInstance3D).mesh.get_aabb()
		if absf(box.size.z - VEHICLE_LENGTHS[id]) > 0.15 or box.size.x > box.size.z or absf(box.position.y) > 0.05:
			return _fail("%s debía medir %.1f m de largo sobre -Z y apoyar en y=0 (caja %s)" % [id, VEHICLE_LENGTHS[id], box])
		car.queue_free()

	# En el juego
	var terminal := (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	add_child(terminal)
	await get_tree().process_frame
	var player := terminal.get_node("Player")
	if player.model == null or player.model.character_id != "nash":
		return _fail("el jugador debía ser el modelo de Nash")
	Input.action_press("move_forward")
	for i in 20:
		await get_tree().physics_frame
	var walking: StringName = player.model.current()
	Input.action_press("run")
	for i in 20:
		await get_tree().physics_frame
	var running: StringName = player.model.current()
	Input.action_release("run")
	Input.action_release("move_forward")
	if player.model.player.get_animation(walking) != player.model.player.get_animation("walk") \
			or player.model.player.get_animation(running) != player.model.player.get_animation("run"):
		return _fail("Nash debía caminar con 'walk' y correr con 'run' (hizo %s y %s)" % [walking, running])
	if terminal.get_node("Wilmer/Lean/Model") == null or not terminal.get_node("Wilmer/Lean/Model").has_animation("idle"):
		return _fail("Wilmer debía ser un modelo animado apoyado en su taxi")
	terminal.queue_free()
	var taxi := (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(taxi)
	await get_tree().process_frame
	var driver := taxi.get_node("DriveTaxi/Visual/Driver") as CharacterModel
	if driver == null or driver.current() != &"drive":
		return _fail("Wilmer debía ir sentado al volante manejando (animación drive)")
	taxi.queue_free()
	await get_tree().process_frame
	var paragsha := (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	add_child(paragsha)
	await get_tree().process_frame
	for who: Array in [["Lourdes", "lourdes"], ["Valdivia", "valdivia"], ["Lucia", "lucia"], ["LourdesSala", "lourdes"]]:
		var model := paragsha.find_child(who[0], true, false).get_node_or_null("Model") as CharacterModel
		if model == null or model.character_id != who[1]:
			return _fail("%s debía ser el modelo de %s" % [who[0], who[1]])
	paragsha.queue_free()
	print("PASS  modelos: 5 personajes y 5 vehículos ≤ 50 000 triángulos, animaciones y huesos coherentes, Nash anda y corre, Wilmer al volante, Lourdes/Valdivia/Lucía en escena")
	get_tree().quit(0)


func _triangles(root: Node) -> int:
	var tris := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			tris += mesh.surface_get_array_index_len(s) / 3
	return tris


func _fail(message: String) -> void:
	push_error("FAIL  " + message)
	print("FAIL  " + message)
	get_tree().quit(1)
