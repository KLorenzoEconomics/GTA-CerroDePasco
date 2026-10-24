extends Node
## Prueba de los NPC con esqueleto: los tres cobradores del terminal (gritan y persiguen al pasajero en TERM_JALADORES) y los
## peatones (el joven y la señorita: rutas fijas, pausas, ropa de colores) del patio, de la avenida y del tramo urbano del taxi.
## Ninguno tiene colisión ni le cierra el paso a Nash.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestNpcs.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const MODELS := {
	"npc_cobrador_1": ["idle", "walk", "yell", "wave"],
	"npc_cobrador_2": ["idle", "walk", "yell", "point"],
	"npc_cobrador_3": ["idle", "walk", "yell", "wave"],
	"npc_joven": ["idle", "walk", "phone"],
	"npc_senorita": ["idle", "walk", "look"],
}
const MAX_TRIS := 24000  # joven y señorita: cuerpo reducido + cabeza completa con su textura (la señorita lleva el cuello de piel)


func _ready() -> void:
	# 1. Los modelos: animaciones, triángulos y pies en el suelo
	for id: String in MODELS:
		var model: Node3D = (load("res://scenes/models/%s.scn" % id) as PackedScene).instantiate()
		add_child(model)
		await get_tree().process_frame
		var cm := model as CharacterModel
		for anim: String in MODELS[id]:
			if not cm.has_animation(anim):
				return _fail("%s no tiene la animación '%s'" % [id, anim])
		var tris := 0
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			for surface in (mi as MeshInstance3D).mesh.get_surface_count():  # cuerpo (colores de vértice) + cabeza (textura)
				tris += (mi as MeshInstance3D).mesh.surface_get_array_index_len(surface) / 3
		if tris > MAX_TRIS:
			return _fail("%s tiene %d triángulos (techo %d)" % [id, tris, MAX_TRIS])
		cm.play(&"walk", 0.0)
		cm.player.advance(0.4)
		await get_tree().process_frame
		var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var toe := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_LeftToeBase"))).origin.y
		if absf(toe) > 0.25:
			return _fail("%s camina con los pies a %.2f m del suelo" % [id, toe])
		model.queue_free()

	# 2. Terminal: cobradores y peatones sin colisión
	var terminal: Node = (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	add_child(terminal)
	await get_tree().process_frame
	await get_tree().process_frame
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	var homes := {}
	for n in ["Jalador1", "Jalador2", "Jalador3"]:
		var body: Node3D = terminal.get_node(n)
		if not body.find_children("*", "CollisionObject3D", true, false).is_empty() or body is CollisionObject3D:
			return _fail("%s tiene colisión: le cerraría el paso a Nash" % n)
		if body.get_node_or_null("SpeakerActor") == null or body.find_children("*", "CharacterModel", true, false).is_empty():
			return _fail("%s no es un hablante con modelo animado" % n)
		homes[n] = body.position
	var people := terminal.get_node("People")
	var walkers: Array = people.get_children()
	if walkers.size() < 8:
		return _fail("debía haber al menos 8 peatones (hay %d)" % walkers.size())
	var textures := {}
	var meshes := {}
	for w in walkers:
		if not (w as Node).find_children("*", "CollisionObject3D", true, false).is_empty():
			return _fail("el peatón %s tiene colisión" % w.name)
		var mi := w.find_child("Body", true, false) as MeshInstance3D
		if "Joven" in w.name:
			textures[mi.mesh.resource_path] = true
		elif "Senorita" in w.name:
			meshes[mi.mesh.resource_path] = true
		if "Joven" in w.name:  # el joven lleva un celular que solo se ve mientras escribe
			var phone := w.find_child("Phone", true, false) as Node3D
			if phone == null:
				return _fail("%s no tiene celular" % w.name)
			var cm := (w as Pedestrian).model
			cm.play(&"phone", 0.0)
			if not phone.visible:
				return _fail("%s escribe y el celular debía verse" % w.name)
			cm.play(&"idle", 0.0)
			if phone.visible:
				return _fail("%s ya no escribe y el celular debía ocultarse" % w.name)
	if textures.size() < 3 or meshes.size() < 3:
		return _fail("la ropa debía variar de color (joven: %d mallas, señorita: %d mallas)" % [textures.size(), meshes.size()])

	# 3. Un peatón camina por su ruta y se detiene
	var joven: Pedestrian = people.get_node("Joven3")
	joven.pause_chance = 1.0
	joven.pause_seconds = Vector2(1.0, 1.0)
	var start := joven.position
	await get_tree().create_timer(2.5).timeout
	if joven.position.distance_to(start) < 1.5:
		return _fail("el peatón no camina por su ruta")
	var paused_seen := false
	for i in 40:
		await get_tree().create_timer(0.5).timeout
		if joven.paused:
			paused_seen = true
			break
	if not paused_seen:
		return _fail("el peatón nunca se detuvo")

	# 4. Si el jugador pasa encima, solo el modelo se aparta (el peatón no lo bloquea)
	var player: Node3D = terminal.get_node("Player")
	player.global_position = joven.global_position
	await get_tree().create_timer(0.5).timeout
	if joven.model.position.length() < 0.2:
		return _fail("el peatón no cedió el paso al jugador (modelo a %.2f m)" % joven.model.position.length())
	player.global_position = Vector3(-3.5, 0.1, 12.5)

	# 5. TERM_JALADORES: los tres llaman al pasajero, que se les escapa, sin moverse de su sitio
	var chase: JaladoresChase = terminal.get_node("JaladoresChase")
	var passenger: Node3D = terminal.get_node("Pasajero")
	if passenger.visible:
		return _fail("el pasajero debía estar oculto hasta TERM_JALADORES")
	DialogueManager.play_node("TERM_JALADORES")
	await get_tree().create_timer(0.3).timeout
	if not chase.chasing or not passenger.visible:
		return _fail("TERM_JALADORES no inició la persecución")
	var passenger_start := passenger.position
	var yelled := {}
	var moved := {}
	var elapsed := 0.0
	while DialogueManager.current_node_id == "TERM_JALADORES" and elapsed < 60.0:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		for n in homes:
			var body: Node3D = terminal.get_node(n)
			var model := body.find_children("*", "CharacterModel", true, false)[0] as CharacterModel
			if model.line_anim != &"":
				yelled[n] = true
				if not str(model.current()).begins_with("yell"):
					return _fail("%s habla pero hace '%s'" % [n, model.current()])
			if body.position.distance_to(homes[n]) > 0.1:
				moved[n] = true
	if yelled.size() < 3:
		return _fail("los tres cobradores debían gritar su destino (gritaron %s)" % [yelled.keys()])
	if not moved.is_empty():
		return _fail("los cobradores no deben caminar: se quedan en su sitio (se movieron %s)" % [moved.keys()])
	if passenger.position.distance_to(passenger_start) < 3.0 and not chase.passenger_gone:
		return _fail("el pasajero no se escapó")
	# al terminar siguen en su sitio; el pasajero se pierde de vista
	for i in 80:
		await get_tree().create_timer(0.5).timeout
		var home_ok := true
		for n in homes:
			home_ok = home_ok and (terminal.get_node(n) as Node3D).position.distance_to(homes[n]) < 0.3
		if home_ok and chase.passenger_gone:
			break
	for n in homes:
		if (terminal.get_node(n) as Node3D).position.distance_to(homes[n]) > 0.3:
			return _fail("%s no volvió a su sitio" % n)
	if not chase.passenger_gone:
		return _fail("el pasajero no terminó su camino")
	terminal.queue_free()
	await get_tree().process_frame

	# 6. Taxi: peatones en las veredas del tramo urbano, fuera de la calzada y sin colisión
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(taxi)
	await get_tree().process_frame
	var pedestrians := taxi.get_node("Pedestrians").get_children()
	if pedestrians.size() < 4:
		return _fail("el taxi debía tener 4 peatones en las veredas (hay %d)" % pedestrians.size())
	for w in pedestrians:
		if not (w as Node).find_children("*", "CollisionObject3D", true, false).is_empty():
			return _fail("el peatón %s del taxi tiene colisión" % w.name)
		for p: Vector3 in (w as Pedestrian).route:
			if absf(p.x) < 4.8 or p.z > 0.0 or p.z < -74.0:
				return _fail("%s camina por la calzada o fuera del tramo urbano (%s)" % [w.name, p])

	print("PASS  NPC: 5 modelos con animaciones (≤ %d triángulos, pies en el suelo), cobradores y %d peatones sin colisión con ropa de colores, rutas con pausas, cesión al jugador, persecución en TERM_JALADORES y %d peatones en las veredas del taxi" % [MAX_TRIS, walkers.size(), pedestrians.size()])
	get_tree().quit(0)


func _fail(reason: String) -> void:
	push_error("FAIL  NPC: %s" % reason)
	print("FAIL  NPC: %s" % reason)
	get_tree().quit(1)
