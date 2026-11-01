extends Node
## Prueba de los mineros (dev/build_models.gd): el minero animado y el vigilante (Meshy + Mixamo), las mallas de la multitud y dónde aparecen.
##  * npc_minero y npc_guardia: CharacterModel con sus animaciones, cuerpo + cabeza con textura + casco/gorra, <= 13 000 triángulos,
##    la malla pasada a pose T antes de skinear (los brazos llegan a las manos del esqueleto) y los pies en el suelo al caminar;
##  * mallas de la multitud: colores de vértice (chaleco pintado) + casco, <= 3 000 triángulos;
##  * Paragsha: el laberinto de la entrada lleva mineros animados entre los quietos y festejan con celebrate(); la protesta oculta
##    del ventanal no carga esqueletos; el vigilante del lobby es el modelo animado;
##  * epílogo: cada final pone sus mineros animados con la animación que le toca.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestMiners.tscn

const MODELS := {
	"npc_minero": ["idle", "cheer", "fist", "shout", "walk"],
	"npc_guardia": ["idle"],
}
const MAX_TRIS := 13000  # cuerpo ~7 000 + manos simples + cabeza con textura ~3 600 + casco
const CROWD_MAX_TRIS := 3000
const DAWN_ANIMS := {
	"END_VERDADERO": ["cheer", "fist", "shout"], "END_ORGULLO": ["fist", "shout", "idle"],
	"END_PAZFRIA": ["walk"], "END_APAGADA": ["idle", "shout", "fist"],  # en paro frente a Lucía; paz fría: todos vuelven al turno caminando
}


func _ready() -> void:
	await get_tree().process_frame
	# 1. Los modelos animados
	for id: String in MODELS:
		var model := (load("res://scenes/models/%s.scn" % id) as PackedScene).instantiate() as CharacterModel
		if model == null:
			return _fail("%s debía ser un CharacterModel (¿se armó sin su script?)" % id)
		add_child(model)
		await get_tree().process_frame
		for anim: String in MODELS[id]:
			if not model.has_animation(anim):
				return _fail("%s no trae la animación '%s'" % [id, anim])
		var body := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		if body.mesh.get_surface_count() != 3:
			return _fail("%s debía tener cuerpo, cabeza con textura y casco/gorra (tiene %d superficies)" % [id, body.mesh.get_surface_count()])
		var tris := 0
		for surface in body.mesh.get_surface_count():
			tris += body.mesh.surface_get_array_index_len(surface) / 3
		if tris > MAX_TRIS:
			return _fail("%s tiene %d triángulos (techo %d)" % [id, tris, MAX_TRIS])
		var reach := 0.0  # pose T: los brazos van horizontales hasta las manos del esqueleto (muñeca en x = ±0.65)
		for v: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			reach = maxf(reach, absf(v.x))
		if reach < 0.72:
			return _fail("%s: la malla no está en pose T (los brazos llegan a x = %.2f)" % [id, reach])
		if model.has_animation(&"walk"):
			model.play(&"walk", 0.0)
			model.player.advance(0.4)
			await get_tree().process_frame
			var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var toe := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_LeftToeBase"))).origin.y
			if absf(toe) > 0.25:
				return _fail("%s camina con los pies a %.2f m del suelo" % [id, toe])
		model.queue_free()

	# 2. Las mallas de la multitud
	for pose in ["relaxed", "fist", "cheer"]:
		var mesh := load("res://assets/characters/npc/mineros/minero_%s_mesh.res" % pose) as Mesh
		if mesh == null or mesh.get_surface_count() != 3:
			return _fail("minero_%s_mesh.res debía tener cuerpo, casco y cabeza" % pose)
		var head_mat := mesh.surface_get_material(2) as StandardMaterial3D
		if head_mat == null or head_mat.albedo_texture == null:
			return _fail("minero_%s: la cabeza debía llevar su textura horneada (la cara)" % pose)
		var mat := mesh.surface_get_material(0) as StandardMaterial3D
		if mat == null or not mat.vertex_color_use_as_albedo:
			return _fail("minero_%s: el cuerpo debía ir con colores de vértice (como el animado)" % pose)
		var crowd_tris: int = (mesh.surface_get_array_index_len(0) + mesh.surface_get_array_index_len(1) + mesh.surface_get_array_index_len(2)) / 3
		if crowd_tris > CROWD_MAX_TRIS:
			return _fail("minero_%s tiene %d triángulos (techo %d)" % [pose, crowd_tris, CROWD_MAX_TRIS])

	# 3. Paragsha
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	await get_tree().process_frame
	await get_tree().process_frame
	DialogueManager.stop_dialogue()
	var rows := level.find_children("MazeRow*", "MultiMeshInstance3D", true, false)
	var animated := 0
	for row in rows:
		animated += int(row.animated_total())
	if rows.size() < 24 or animated < 30:
		return _fail("el laberinto debía tener mineros animados entre los quietos (%d tramos, %d animados)" % [rows.size(), animated])
	for row in rows:
		row.celebrate()
	await get_tree().process_frame
	for row in rows:
		for model in row.find_children("*", "CharacterModel", false, false):
			if not [&"cheer", &"fist"].has((model as CharacterModel).current()):
				return _fail("al festejar un minero animado debía saltar o levantar el puño (hace '%s')" % (model as CharacterModel).current())
	var protest := level.get_node("Protest/ProtestCrowd")
	if not protest.visible and int(protest.animated_total()) != 0:
		return _fail("la protesta oculta del ventanal no debía cargar mineros animados")
	if not (level.get_node_or_null("Lobby/Guard/Model") is CharacterModel):
		return _fail("el vigilante del lobby debía ser el modelo animado")
	level.queue_free()
	await get_tree().process_frame

	# 4. El epílogo de cada final
	for ending: String in DAWN_ANIMS:
		ConsequenceManager.ending = ending
		var dawn: Node = (load("res://scenes/Dawn.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(dawn)
		await get_tree().process_frame
		DialogueManager.stop_dialogue()
		var models := dawn.find_children("*", "CharacterModel", false, false)
		var lucia := dawn.get_node_or_null("Lucia")
		if ending == "END_APAGADA":  # el paro: los mineros frente a Lucía, al frente, que los arenga
			if lucia == null:
				return _fail("END_APAGADA: Lucía debía estar al frente de los mineros en paro")
			if dawn.get_node_or_null("Lourdes") != null:
				return _fail("END_APAGADA: ya no es Lourdes quien está frente a los mineros")
			models.erase(lucia)
		elif lucia != null:
			return _fail("%s: Lucía solo sale en la ciudad apagada" % ending)
		var expected := 90 if ending == "END_PAZFRIA" else 48  # paz fría: casi todos los que se ven caminan con animación
		if models.size() != expected:
			return _fail("%s: %d mineros animados (se esperaban %d)" % [ending, models.size(), expected])
		for model in models:
			if not DAWN_ANIMS[ending].has(str((model as CharacterModel).current())):
				return _fail("%s: un minero hace '%s'" % [ending, (model as CharacterModel).current()])
		dawn.queue_free()
		await get_tree().process_frame

	print("PASS  mineros: minero y vigilante animados en pose T (cabeza con textura, casco, manos), multitud con chaleco pintado, %d animados en la entrada que festejan, vigilante en el lobby y epílogos con su animación" % animated)
	get_tree().quit(0)


func _fail(message: String) -> void:
	push_error("FAIL  " + message)
	print("FAIL  " + message)
	get_tree().quit(1)
