extends Node
## Puesta en escena de Paragsha y de la intro: lobby corporativo (recepción con vigilante, logo, maqueta, sillones, plantas,
## cuadros, ascensores), Lourdes que recibe a Nash, sube con él y se queda en la sala, la sala con solo los cuatro (mesa larga,
## Valdivia en la cabecera, Lourdes sentada al centro de un lado, Lucía en el otro extremo, Nash de pie frente a Lourdes),
## plano y contraplano, la cara de Lourdes sin pistas de cabeza/cuello, los mineros de Meshy y la intro enfocada en Nash.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestStaging.tscn
## Código de salida: 0 = PASS, 1 = FAIL.


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	DialogueManager.voice_enabled = false
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage

	# 0. El reloj: una partida normal (~4 min reales) llega a Lourdes hacia las 9:34 p.m.; la medianoche cae a ~10.4 min reales, dentro del tope de 22
	var normal_run_seconds := 245.0
	var arrival := MissionClock.START_MINUTES + normal_run_seconds * MissionClock.DEFAULT_TIME_SCALE / 60.0
	if arrival < 21 * 60 + 25 or arrival > 21 * 60 + 45:
		return _fail("una partida normal debía llegar hacia las 9:34 p.m. (llega a las %s)" % MissionClock.format_minutes(arrival))
	var to_midnight := float(MissionClock.MIDNIGHT_MINUTES - MissionClock.START_MINUTES) * 60.0 / MissionClock.DEFAULT_TIME_SCALE
	if to_midnight > MissionClock.MAX_REAL_SECONDS or absf(to_midnight - 626.0) > 5.0:
		return _fail("de las 8:00 p.m. a las 12:00 a.m. debían pasar ~10.4 minutos reales (dentro del tope de 22) (pasan %.0f s)" % to_midnight)

	# 1. La intro enfoca a Nash (rostro, frontal, ventana), no el parabrisas
	var intro: Node = (load("res://scenes/Intro.tscn") as PackedScene).instantiate()
	var names: Array = []
	for shot: Dictionary in intro.SHOTS:
		names.append(shot["name"])
	if not ("rostro" in names and "frontal" in names and "ventana" in names):
		return _fail("los planos de la intro debían incluir rostro, frontal y ventana (%s)" % [names])
	var nash := intro.get_node_or_null("Car/Nash") as CharacterModel
	if nash == null or nash.character_id != "nash" or nash.rest_anim != &"sit":
		return _fail("Nash debía ir sentado en el asiento de atrás (animación sit)")
	intro.free()

	# 2. Los cuatro de la sala, la mesa larga y el lobby
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	await get_tree().process_frame
	DialogueManager.stop_dialogue()
	for piece in ["Floor", "ReceptionDesk", "Guard", "LogoPanel", "LogoEmblem", "ModelPit", "ModelCase", "SofaE", "SofaW", "PlantFrontL",
			"PictureTajo", "PictureCamion", "Stairs", "Stairs/Ramp", "Stairs/Step27", "FrontGlass-1", "Lourdes", "TriggerLourdes"]:
		if level.get_node_or_null("Lobby/" + piece) == null:
			return _fail("al lobby le falta %s" % piece)
	var guard := level.get_node_or_null("Lobby/Guard/Model") as CharacterModel
	if guard == null or not guard.has_animation(&"idle"):
		return _fail("el vigilante debía ser el modelo animado (npc_guardia) con su animación de reposo")
	var guard_body := guard.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	if guard_body.mesh.get_surface_count() != 3:
		return _fail("el vigilante debía tener cuerpo, cabeza con textura y gorra (3 superficies)")
	var table := level.get_node("Sala/Table") as Node3D
	var table_size := ((table.get_node("Mesh") as MeshInstance3D).mesh as BoxMesh).size
	if table_size.z < 5.0 or table_size.x > 2.5:
		return _fail("la mesa debía ser larga (a lo largo de Z): %s" % [table_size])
	var sala := level.get_node("Sala")
	var actors: Array = []
	for actor in get_tree().get_nodes_in_group("speaker_actors"):
		if sala.is_ancestor_of(actor):
			actors.append(str(actor.get_parent().name))
	actors.sort()
	if actors != ["LourdesSala", "Lucia", "Valdivia"]:
		return _fail("en la sala solo debían estar Valdivia, Lucía y Lourdes (más Nash, el jugador): %s" % [actors])
	var valdivia := level.get_node("Sala/Valdivia") as Node3D
	var lourdes := level.get_node("Sala/LourdesSala") as Node3D
	var lucia := level.get_node("Sala/Lucia") as Node3D
	if valdivia.global_position.z > table.global_position.z - 3.0 or valdivia.global_position.z < -37.5:
		return _fail("Valdivia debía estar de pie en la cabecera, junto al ventanal (z=%.1f)" % valdivia.global_position.z)
	if absf(lourdes.global_position.z - table.global_position.z) > 0.6 or lourdes.global_position.x < 0.8:
		return _fail("Lourdes debía estar sentada al centro de un lado de la mesa (%s)" % [lourdes.global_position])
	if (lourdes.get_node("Model") as CharacterModel).current() != &"sit":
		return _fail("Lourdes debía estar sentada")
	if lucia.visible:
		return _fail("Lucía debía entrar por la puerta (empieza oculta)")
	# Lourdes de verdad sobre la silla: la base de sus nalgas y muslos (malla ya deformada por la animación) toca el asiento
	# (sin quedar en el aire ni hundida) y la espalda queda delante del respaldo, no atravesándolo.
	for i in 6:
		await get_tree().process_frame
	var seat_top: float = float(level.get_node("Sala/ChairLourdes/Seat").global_position.y) + 0.05
	var seat_x: float = level.get_node("Sala/ChairLourdes").global_position.x
	var contact := _seat_contact(lourdes.get_node("Model"), seat_x)
	if absf(float(contact["underside_y"]) - seat_top) > 0.03:
		return _fail("Lourdes no toca el asiento: la base de sus muslos está a %.3f y el asiento a %.3f" % [contact["underside_y"], seat_top])
	if float(contact["back_x"]) > seat_x + 0.24 or float(contact["back_x"]) < seat_x + 0.05:
		return _fail("la espalda de Lourdes debía quedar delante del respaldo (x=%.2f, asiento en %.2f)" % [contact["back_x"], seat_x])

	# 3. Lourdes recibe a Nash en el lobby; sin eso el ascensor no sube; sube con él y queda en la sala
	var lobby_lourdes := level.get_node("Lobby/Lourdes") as Node3D
	if lobby_lourdes.global_position.z > 5.0 or lobby_lourdes.global_position.z < -12.0:
		return _fail("Lourdes debía esperar a Nash dentro del lobby (z=%.1f)" % lobby_lourdes.global_position.z)
	# Lourdes camina sobre el mármol (sube hasta 10 cm): ni en reposo ni en ningún paso de la caminata se le hunden los pies
	var floor_top := 0.1
	var walker := lobby_lourdes.get_node("Model") as CharacterModel
	for pose: StringName in [&"", &"walk"]:
		walker.set_pose(pose)
		var lowest := 99.0
		for i in 70:  # un ciclo entero de la caminata (1 s a 60 fotogramas): la malla se deforma al avanzar la animación
			await get_tree().process_frame
			lowest = minf(lowest, _lowest_vertex(walker))
		if lowest < floor_top - 0.008:
			return _fail("Lourdes se hunde en el piso del lobby al estar '%s' (suela a %.3f, el mármol llega a %.2f)" % [pose, lowest, floor_top])
	walker.set_pose(&"")
	# La escalera es de verdad: la rampa de colisión sube de 0.1 (lobby) a 4.5 (sala) y se puede caminar por ella
	var stairs_space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for z in [-16.0, -19.0, -22.0, -24.5]:
		var from_y: float = level.stair_y(z) + 2.0  # bajo el dintel y el techo de la escalera (ahora sólidos: no se atraviesan al saltar)
		var hit: Dictionary = stairs_space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(5.0, from_y, z), Vector3(5.0, -1.0, z)))
		if hit.is_empty() or absf(float(hit["position"].y) - float(level.stair_y(z))) > 0.12:
			return _fail("la rampa de la escalera debía seguir su línea en z=%.1f (y=%s, esperado %.2f)" % [z, hit["position"].y if not hit.is_empty() else "nada", level.stair_y(z)])
	level._player.global_position = Vector3(5.0, 1.0, -13.0)
	level._player.set_physics_process(true)
	Input.action_press("move_forward")
	for i in 400:
		await get_tree().physics_frame
		if level._player.global_position.z < -24.0:
			break
	Input.action_release("move_forward")
	if level._player.global_position.y < 3.9 or level._player.global_position.z > -21.0:
		return _fail("Nash debía poder subir la escalera caminando (llegó a %s)" % level._player.global_position)
	await get_tree().create_timer(1.5).timeout
	if level.in_sala or level._ascending:
		return _fail("la escalera no debía pasar a la reunión antes de hablar con Lourdes")
	level._player.global_position = Vector3(0.0, 0.1, 0.0)
	# Sin aviso ni E: tras hablar con Lourdes (que espera al pie), con solo empezar a subir la escalera se pasa a la reunión
	if level.get_node("Lobby/StairsTrigger").monitoring:
		return _fail("la escalera no debía mostrar el aviso 'Subir a la reunión' (se sube caminando)")
	DialogueManager.play_node("PAR_LOURDES")
	await _until(func() -> bool: return level.lourdes_met, 40.0)
	DialogueManager.stop_dialogue()
	if not level.lourdes_met:
		return _fail("tras PAR_LOURDES Lourdes debía quedar como 'recibió a Nash'")
	await get_tree().create_timer(0.3).timeout
	if not lobby_lourdes.visible:
		return _fail("Lourdes no debía desaparecer al terminar de hablar: espera al pie de la escalera")
	await _until(func() -> bool: return lobby_lourdes.global_position.distance_to(level.LOURDES_AT_STAIRS) < 0.1, 12.0)
	if lobby_lourdes.global_position.distance_to(level.LOURDES_AT_STAIRS) > 0.2:
		return _fail("Lourdes debía esperar al pie de la escalera (%s)" % lobby_lourdes.global_position)
	level._player.global_position = Vector3(5.0, 0.2, -13.0)
	Input.action_press("move_forward")
	await _until(func() -> bool:
		if DialogueManager.current_node_id == "PAR_MINEROS":  # el aviso de la entrada (los teletransportes de la prueba lo disparan tarde) haría esperar la subida
			DialogueManager.stop_dialogue()
		return level._ascending, 6.0)
	Input.action_release("move_forward")
	if not level._ascending:
		return _fail("al empezar a subir la escalera debía pasar sola a la reunión (Nash en %s; met %s, sala %s, fase '%s', diálogo '%s' %s, proceso %s)" % [level._player.global_position, level.lourdes_met, level.in_sala, level.ending_phase, DialogueManager.current_node_id, DialogueManager.is_playing(), level.is_processing()])
	if level._player.global_position.z < level.STAIRS_FOOT_Z - 3.0:
		return _fail("debía pasar a la reunión en los primeros escalones, no arriba (z=%.1f)" % level._player.global_position.z)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 15.0)
	DialogueManager.stop_dialogue()
	if lobby_lourdes.visible or not lourdes.is_visible_in_tree():
		return _fail("Lourdes debía subir con Nash: ya no está en el lobby y sí en la sala")
	if DialogueCamera.pairs.is_empty():
		return _fail("la sala debía usar plano y contraplano (DialogueCamera.pairs)")
	var player := level.get_node("Player") as Node3D
	if player.global_position.x > -0.8 or absf(player.global_position.z - table.global_position.z) > 0.8:
		return _fail("Nash debía estar de pie frente a Lourdes, al otro lado de la mesa (%s)" % [player.global_position])

	# 4. Planos de cine compuestos a mano (SALA_SHOTS): Lucía de frente desde el lado de la mesa, Valdivia desde el sur con el ventanal
	# detrás; corte seco entre hablantes y Nash plantado de frente a la mesa (no gira con cada línea)
	level._lucia_present()
	await get_tree().process_frame
	var nash_yaw := (player.get_node("Visual") as Node3D).rotation.y
	DialogueManager.play_node("SALA_LUCIA")
	await _until(func() -> bool: return DialogueCamera.active and DialogueCamera.current_speaker == "LUCIA", 5.0)
	var lucia_kind := DialogueCamera.last_kind
	var lucia_cam_z := get_viewport().get_camera_3d().global_position.z
	DialogueManager.skip_line()
	await _until(func() -> bool: return DialogueCamera.current_speaker == "VALDIVIA", 5.0)
	var cam := get_viewport().get_camera_3d()
	if lucia_kind != "authored" or DialogueCamera.last_kind != "authored" or not DialogueCamera.hard_cuts:
		return _fail("en la sala los planos debían ser los compuestos a mano, con corte seco (Lucía '%s', Valdivia '%s')" % [lucia_kind, DialogueCamera.last_kind])
	if lucia_cam_z > lucia.global_position.z or cam.global_position.z < valdivia.global_position.z + 1.5:
		return _fail("Lucía se filma desde el lado de la mesa y Valdivia desde el sur, con el ventanal detrás (cámaras z=%.1f / %.1f)" % [lucia_cam_z, cam.global_position.z])
	if not cam.is_position_in_frustum(valdivia.global_position + Vector3(0, 1.6, 0)):
		return _fail("el plano de Valdivia debía encuadrar su cara")
	if absf(angle_difference((player.get_node("Visual") as Node3D).rotation.y, nash_yaw)) > 0.01:
		return _fail("Nash no debía girar con cada línea de la sala")
	DialogueManager.stop_dialogue()

	# 4b. Cuando Nash escribe la matriz en el vidrio Valdivia se hace a un lado (su cuerpo tapaba la protesta de abajo)
	DialogueManager.play_node("SALA_VISION")
	await get_tree().create_timer(2.5).timeout
	DialogueManager.stop_dialogue()
	if absf(valdivia.global_position.x) > 0.3:
		return _fail("Valdivia no debía moverse de su lugar junto al ventanal (x=%.1f)" % valdivia.global_position.x)
	var glass_cam: Camera3D = level.get_node("Sala/SalaCam")
	if glass_cam.glass_position.y < 8.0 or glass_cam.glass_blur > 0.6:
		return _fail("el plano del vidrio debía ir más alto y menos borroso para que se vea la protesta")

	# 5. La cara de Lourdes: sin pistas de cabeza ni cuello en ninguna animación
	var model := (load("res://scenes/models/lourdes.scn") as PackedScene).instantiate() as CharacterModel
	add_child(model)
	for anim_name in model.player.get_animation_list():
		var anim := model.player.get_animation(anim_name)
		for t in anim.get_track_count():
			var bone := str(anim.track_get_path(t)).get_slice(":", 1)
			if bone.contains("Head") or bone.contains("Neck"):
				return _fail("la animación %s de Lourdes aún anima %s" % [anim_name, bone])
	model.queue_free()

	# 6. Los mineros: modelos de Meshy con casco y chaleco (no cápsulas), y carteles de distinta altura
	var crowd: Node3D = level.get_node("Protest/ProtestCrowd")
	for part in ["Bodies", "BodiesFist", "BodiesCheer"]:
		var mesh := (crowd.get_node(part) as MultiMeshInstance3D).multimesh.mesh
		if mesh is CapsuleMesh or mesh.get_surface_count() != 3:
			return _fail("%s debía ser el minero de Meshy (cuerpo, casco y cabeza con textura)" % part)
		var triangles := 0
		for surface in mesh.get_surface_count():
			triangles += mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX].size() / 3
		if triangles > 3000:
			return _fail("%s debía tener ≤ 3 000 triángulos en total (tiene %d)" % [part, triangles])
	var heights := {}
	for entry: Dictionary in crowd.signs:
		heights[snappedf((entry["node"].get_node("Front") as Node3D).position.y, 0.05)] = true
	if heights.size() < 3:
		return _fail("los carteles debían ir a distintas alturas (%d alturas)" % heights.size())
	print("PASS  puesta en escena: lobby corporativo, Lourdes recibe, sube y se sienta, sala con los cuatro y plano/contraplano, cara de Lourdes sin pistas de cabeza, mineros de Meshy, intro enfocada en Nash, reloj (llega hacia las %s)" % MissionClock.format_minutes(arrival))
	get_tree().quit(0)


## La altura más baja (mundo) de la malla ya deformada por el esqueleto: la suela de los zapatos.
func _lowest_vertex(model: Node3D) -> float:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var mi: MeshInstance3D = null
	for c in model.find_children("*", "MeshInstance3D", true, false):
		if (c as MeshInstance3D).skin != null and (c as MeshInstance3D).mesh != null:
			mi = c
	var skin := mi.skin
	var poses := []
	for b in skin.get_bind_count():
		var idx := skin.get_bind_bone(b)
		if idx < 0:
			idx = skeleton.find_bone(skin.get_bind_name(b))
		poses.append(skeleton.global_transform * skeleton.get_bone_global_pose(idx) * skin.get_bind_pose(b))
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var low := 99.0
	for v in verts.size():
		var p := Vector3.ZERO
		for k in per:
			var w := weights[v * per + k]
			if w > 0.0:
				p += (poses[bones[v * per + k]] as Transform3D) * verts[v] * w
		low = minf(low, p.y)
	return low


## Malla de `model` ya deformada por su esqueleto, en el mundo: la altura más baja de nalgas y muslos sobre el asiento
## (puntos bajo su pelvis, de 0.28 m delante a 0.1 m detrás del origen del modelo, sin las pantorrillas) y la x más lejana de su espalda.
func _seat_contact(model: Node3D, seat_x: float) -> Dictionary:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var mi: MeshInstance3D = null
	for c in model.find_children("*", "MeshInstance3D", true, false):
		if (c as MeshInstance3D).skin != null and (c as MeshInstance3D).mesh != null:
			mi = c
	var skin := mi.skin
	var poses := []
	for b in skin.get_bind_count():
		var idx := skin.get_bind_bone(b)
		if idx < 0:
			idx = skeleton.find_bone(skin.get_bind_name(b))
		poses.append(skeleton.global_transform * skeleton.get_bone_global_pose(idx) * skin.get_bind_pose(b))
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var floor_y := model.global_position.y - 0.225  # el piso de la sala (el modelo va subido a la silla)
	var low := 99.0
	var back := -99.0
	for v in verts.size():
		var p := Vector3.ZERO
		for k in per:
			var w := weights[v * per + k]
			if w > 0.0:
				p += (poses[bones[v * per + k]] as Transform3D) * verts[v] * w
		if p.x > model.global_position.x - 0.28 and p.x < model.global_position.x + 0.1 and absf(p.z - model.global_position.z) < 0.25 \
				and p.y > floor_y + 0.25 and p.y < floor_y + 0.8:
			low = minf(low, p.y)
		if p.y > floor_y + 0.55 and p.y < floor_y + 1.2:
			back = maxf(back, p.x)
	return {"underside_y": low, "back_x": back}


func _until(condition: Callable, timeout: float) -> void:
	var waited := 0.0
	while not condition.call() and waited < timeout:
		await get_tree().process_frame
		waited += get_process_delta_time()


func _fail(reason: String) -> void:
	print("FAIL  puesta en escena: ", reason)
	get_tree().quit(1)
