extends Node
## Capturas de pantalla para revisar el aspecto sin abrir el editor (requiere ventana, NO headless).
## Ejecutar:  Godot --path . [--fixed-fps 60 --disable-vsync] res://dev/Shots.tscn -- --shot=<nombre> --out=<carpeta>
## Nombres: perf (fotogramas por segundo y triángulos de las escenas con los modelos), terminal, subtitles, call, stakes, zoom, paragsha, intro, arrival, drive, route, sala, loading, credits,
##          dawn_<VERDADERO|PAZFRIA|APAGADA|ORGULLO>, worth, walk, signs, wilmer (planos de los diálogos), thought
##          (pensamiento de Wilmer), late (reloj en rojo), chars (los cinco personajes animados en escena: Nash caminando y
##          corriendo, Wilmer apoyado y al volante, Lourdes, Valdivia y Lucía hablando), npcs (los tres cobradores y la
##          persecución en TERM_JALADORES, y los peatones del patio, de la avenida y del tramo urbano del taxi)

const TaxiBot := preload("res://tests/taxi_bot.gd")

var _out := "res://_shots"
var _bot: RefCounted
var _bot_car: Node3D


func _ready() -> void:
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	GameFlow.loading_seconds = 100.0
	match shot.split("_")[0]:
		"terminal": await _shot_terminal(shot)
		"nash": await _shot_nash(shot)
		"subtitles": await _shot_subtitles(shot)
		"call": await _shot_call(shot)
		"hud": await _shot_hud(shot)
		"stakes": await _shot_stakes(shot)
		"zoom": await _shot_zoom(shot)
		"paragsha": await _shot_paragsha(shot)
		"mineros": await _shot_mineros(shot)
		"paint": await _shot_paint(shot)
		"jitter": await _shot_jitter(shot)
		"racepano": await _shot_racepano(shot)
		"intro": await _shot_intro(shot)
		"arrival": await _shot_arrival(shot)
		"drive": await _shot_drive(shot)
		"truco":
			if shot == "truco_terminal":
				await _shot_truco_terminal(shot)
			else:
				await _shot_truco(shot)
		"radio": await _shot_radio(shot)
		"route": await _shot_route(shot)
		"pit": await _shot_pit(shot)
		"castle": await _shot_castle(shot)
		"lobby": await _shot_lobby(shot)
		"lourdesescena": await _shot_lourdes_scene(shot)
		"sala": await _shot_sala(shot)
		"walk": await _shot_walk(shot)
		"signs": await _shot_signs(shot)
		"loading": await _shot_loading(shot)
		"cartel": await _shot_loading_title(shot)
		"credits": await _shot_credits(shot)
		"boot": await _shot_boot(shot)
		"menu": await _shot_menu(shot)
		"dawn": await _shot_dawn(shot)
		"worth": await _shot_worth(shot)
		"wilmer": await _shot_wilmer(shot)
		"thought": await _shot_thought(shot)
		"late": await _shot_late(shot)
		"map": await _shot_map(shot)
		"chars": await _shot_chars(shot)
		"npcs": await _shot_npcs(shot)
		"perf": await _shot_perf(shot)
		"salafocus": await _shot_salafocus(shot)
		"feet": await _shot_feet(shot)
		"glass": await _shot_glass(shot)
		"tajo": await _shot_tajo(shot)
		"lourdeswalk": await _shot_lourdes_walk(shot)
		"glassframe": await _shot_glass_frame(shot)
		"avenue": await _shot_avenue(shot)
		"taxiint": await _shot_taxi_interior(shot)
		"taxiarrival": await _shot_taxi_arrival(shot)
		"taxidamage": await _shot_taxi_damage(shot)
		"menuplay": await _shot_menuplay(shot)
		"options": await _shot_options(shot)
		"pantalla": await _shot_display_input(shot)
		"matrix": await _shot_matrix(shot)
		"cruzapark": await _shot_cruza_parked(shot)
		"cruza": await _shot_cruza(shot)
		"lourdesdoor": await _shot_lourdes_door(shot)
		"vphone": await _shot_valdivia_phone(shot)
		"decision": await _shot_decision(shot)
		"hudqte": await _shot_hudqte(shot)
		"taxiglass": await _shot_taxi_glass(shot)
		_: push_error("captura desconocida: " + shot)
	get_tree().quit()


func _snap(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [_out, name])
	print("captura ", name)


## Espera a que `condition` sea verdadera (o a que pasen `timeout` segundos).
func _until(condition: Callable, timeout: float) -> void:
	var waited := 0.0
	while not condition.call() and waited < timeout:
		await get_tree().process_frame
		waited += get_process_delta_time()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Pone el nivel como escena actual (así GameFlow se comporta como en el juego).
func _load_scene(path: String) -> Node:
	var level: Node = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(level)  # la raíz está ocupada preparando a sus hijos
	await get_tree().process_frame
	get_tree().current_scene = level
	await _wait(0.6)
	return level


func _load_level(path: String) -> Node:
	var level := await _load_scene(path)
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	GameFlow.set_hud_visible(true)
	return level


## Nash de frente y de cerca en reposo (respiración, pies): la cámara del jugador se gira a su frente.
func _shot_nash(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	var player: Node3D = level.get_node("Player")
	_place_player(level, Vector3(0.0, 0.1, 10.0), 0.0)
	player.get_node("Visual").rotation.y = 0.0  # mira al norte (-Z)
	player.get_node("CameraYaw").rotation.y = PI  # la cámara queda al norte, de frente a Nash
	player.get_node("CameraYaw/CameraPitch").rotation.x = -0.05
	await _wait(1.0)
	await _snap("nash_a_frente")
	await _wait(2.0)
	await _snap("nash_b_frente")
	player.get_node("CameraYaw/CameraPitch").rotation.x = 0.2
	player.get_node("CameraYaw/CameraPitch/Arm").spring_length = 1.7
	await _wait(0.5)
	await _snap("nash_c_pies")
	player.get_node("CameraYaw").rotation.y = 0.0  # de espaldas
	player.get_node("CameraYaw/CameraPitch").rotation.x = 0.05
	player.get_node("CameraYaw/CameraPitch/Arm").spring_length = 2.6
	await _wait(0.6)
	await _snap("nash_d_espalda")
	player.get_node("CameraYaw").rotation.y = PI * 0.5  # de perfil, para el salto
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	for item: Array in [["nash_e_salto_1", 0.12], ["nash_f_salto_2", 0.2], ["nash_g_salto_3", 0.2], ["nash_h_salto_4", 0.3]]:
		await _wait(float(item[1]))
		await _snap(str(item[0]))


func _place_player(level: Node, pos: Vector3, yaw := 0.0) -> void:
	var player: Node3D = level.get_node("Player")
	player.global_position = pos
	player.get_node("CameraYaw").rotation.y = yaw


func _test_images(dir: String, names: Array) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var colors := [Color(0.8, 0.35, 0.1), Color(0.1, 0.45, 0.7), Color(0.3, 0.6, 0.25)]
	for i in names.size():
		var image := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
		for y in 720:
			var shade := 0.25 + 0.75 * (1.0 - y / 720.0)
			var color: Color = colors[i % colors.size()] * shade
			color.a = 1.0
			image.fill_rect(Rect2i(0, y, 1280, 1), color)
		image.save_png("%s/%s.png" % [dir, names[i]])


func _shot_terminal(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	# Vistas desde el jugador (cámara de juego)
	for view: Array in [
		["terminal_inicio", Vector3(-3.0, 0.1, 14.5), 0.65],  # donde Nash recibe el control, mirando al noroeste (cobradores, buses, quioscos)
		["terminal_arco", Vector3(-20, 0.1, 26), PI],  # hacia el arco azul y la avenida
		["terminal_quiosco", Vector3(-9.0, 0.1, -9.5), 0.0],  # el quiosco de periódicos junto a la reja oeste
		["terminal_quiosco2", Vector3(7.0, 0.1, -9.5), 0.0],  # el quiosco junto a la reja este
		["terminal_anticuchera", Vector3(-7.0, 0.1, -8.5), 0.0],  # la anticuchera, entre los dos quioscos
		["terminal_este", Vector3(10, 0.1, 5), -PI / 2.0],
	]:
		_place_player(level, view[1], view[2])
		await _wait(0.8)
		await _snap(view[0])
	# Vistas de cámara libre: de pájaro, la avenida desde enfrente y el pasaje de carpas
	for view: Array in [
		["terminal_aereo", Vector3(0, 80, 62), Vector3(5, 0, 12), 60.0],
		["terminal_croquis", Vector3(5, 130, 20), Vector3(5, 0, 16), 52.0],
		["terminal_vereda", Vector3(-20, 1.6, 40.5), Vector3(-20, 0.2, 46.0), 62.0],
		["terminal_arco_de_frente", Vector3(-20, 3.0, 68), Vector3(-20, 4.5, 39), 60.0],
		["terminal_wilmer", Vector3(-29.5, 1.6, 43.8), Vector3(-33.5, 1.4, 47.0), 62.0],
		["terminal_carpa", Vector3(-20.0, 1.7, 41.5), Vector3(-26.9, 1.3, 46.2), 60.0],
		["terminal_carpa_este", Vector3(-6.0, 1.7, 42.0), Vector3(-12.6, 1.3, 46.2), 60.0],
		["terminal_taxi", Vector3(-20, 2.0, 56), Vector3(-33.5, 1.4, 48), 58.0],
		["terminal_taxi_vidrio", Vector3(-30.5, 1.5, 51.5), Vector3(-33.5, 1.2, 48.3), 55.0],
		["nash_frente", Vector3(-4.6, 1.0, 12.6), Vector3(-3.0, 0.85, 14.5), 50.0],
		["nash_pies", Vector3(-4.2, 0.5, 13.0), Vector3(-3.0, 0.3, 14.5), 45.0],
		["terminal_taxi_lado", Vector3(-26.0, 1.3, 48.3), Vector3(-33.5, 1.2, 48.3), 45.0],
		["terminal_avenida", Vector3(-45, 4.0, 62), Vector3(-8, 2.5, 50), 70.0],
		["terminal_esquina_oeste", Vector3(-20, 30.0, 70), Vector3(-40, 3.0, 40), 70.0],
		["terminal_calle_lejos", Vector3(30, 1.7, 52), Vector3(160, 4.0, 62), 62.0],  # el extremo este de la avenida: no acaba en negro
		["terminal_subida_este", Vector3(10, 1.7, 55), Vector3(80, 15.0, 60), 70.0],
		["terminal_subida_oeste", Vector3(-10, 1.7, 55), Vector3(-80, 15.0, 60), 70.0],
		["terminal_calle_acceso", Vector3(-20, 1.7, 70), Vector3(-20, 5.0, 150), 62.0],  # la calle de acceso hacia el sur, como la foto
		["terminal_wilmer_alto", Vector3(-28, 6.0, 53), Vector3(-34, 1.0, 45), 62.0],
		["terminal_calle", Vector3(-70, 13.9, 63), Vector3(10, 4.0, 60), 62.0],  # sobre la rampa oeste (sube 0.404 por metro desde x = -40)  # a lo largo de la avenida, como la foto de referencia
		["terminal_calle_norte", Vector3(-10, 1.7, 52), Vector3(60, 4.0, 62), 62.0],
		["terminal_pasaje", Vector3(-1, 2.2, -12), Vector3(-1, 3.0, -52), 62.0],
		["terminal_boleteria", Vector3(24, 2.2, -4), Vector3(32, 1.6, -15.5), 62.0],
		["terminal_arribo", Vector3(-3, 3.0, 12), Vector3(-15, 1.4, 0), 62.0],  # los cobradores del noroeste
		["terminal_anticuchera_cerca", Vector3(-6.0, 2.0, -11.0), Vector3(-7.0, 1.3, -16.0), 55.0],
		["terminal_joven", Vector3(-13.6, 1.7, -6.1), Vector3(-11.2, 1.25, -4.5), 36.0],
		["terminal_senorita", Vector3(-13.0, 1.5, 1.1), Vector3(-16.2, 1.25, -0.9), 36.0],
		["terminal_cara_joven", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_cobrador1", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_mano1", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_mano2", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_mano3", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_handzoom3", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_handzoomw3", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_cobradores_ne", Vector3(10.0, 2.2, 0.5), Vector3(17.0, 1.2, -12.0), 62.0],
		["terminal_cara_anticuchera", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_mercado", Vector3(-1.0, 1.7, -14.0), Vector3(-1.0, 3.0, -45.0), 62.0],
		["terminal_mercado_dentro", Vector3(-1.0, 1.7, -27.0), Vector3(-1.0, 3.0, -55.0), 70.0],
		["terminal_autos_sur", Vector3(1.4, 2.6, 18.0), Vector3(1.4, 1.0, 33.0), 62.0],
		["terminal_rejas", Vector3(-20.0, 2.0, 22.0), Vector3(-20.0, 1.3, 33.0), 62.0],
		["terminal_garita", Vector3(-13.8, 2.0, 20.0), Vector3(-13.8, 1.5, 33.0), 55.0],
		["terminal_reposo1", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_reposo2", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_reposo3", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_saludo1", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_saludo2", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_saludo3", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_gritar1", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_gritar2", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_gritar3", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_cobrador2", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_cobrador3", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_cara_senorita", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_reposo_senorita", Vector3(0, 3, 0), Vector3(1, 3, 0), 40.0],
		["terminal_norte", Vector3(-4, 3.0, 9), Vector3(-6, 1.8, -14.5), 64.0],
		["terminal_reja", Vector3(-1.0, 1.7, -11.5), Vector3(-1.0, 1.3, -21.0), 62.0],  # la reja abierta de la boca del pasaje  # quioscos, anticuchera y autos del norte
		["terminal_buses", Vector3(-4, 3.0, 10), Vector3(-24, 1.8, -5), 62.0],
		["terminal_lado_oeste", Vector3(12, 5.0, 14), Vector3(-26, 1.5, 0), 66.0],
		["terminal_poste", Vector3(-12, 2.4, 4.0), Vector3(-26.0, 7.0, -14.0), 62.0],  # poste de la esquina noroeste
		["terminal_cielo", Vector3(-3, 1.7, 14.5), Vector3(14.0, 22.0, 47.0), 64.0],  # la luna al sureste
		["terminal_cielo_alto", Vector3(-3, 1.7, 14.5), Vector3(-10, 40.0, 0), 80.0],  # estrellas y nubes
	]:
		var cam := Camera3D.new()
		level.add_child(cam)
		cam.global_position = view[1]
		cam.look_at(view[2], Vector3.UP)
		cam.fov = view[3]
		cam.make_current()
		if view[0] == "terminal_joven":  # el joven escribiendo en el celular (ya con las manos arriba: a los 5 s de la animación)
			var texting := level.get_node_or_null("People/Pasajero1") as Pedestrian
			if texting != null:
				texting.set_process(false)  # que no se vaya caminando mientras se le saca la foto
				texting.model.play(&"phone", 0.0)
				texting.model.player.seek(5.0, true)
				await _wait(0.3)
				var hand := texting.model.get_node("Pivot/Skeleton3D/PhoneAttach") as Node3D
				var front := -texting.global_transform.basis.z
				cam.global_position = hand.global_position + front * 0.8 + Vector3(0, 0.3, 0) + texting.global_transform.basis.x * -0.1
				cam.look_at(hand.global_position + texting.global_transform.basis.x * -0.07, Vector3.UP)
		if str(view[0]).begins_with("terminal_cara_"):  # primer plano de la cara de un peatón (de frente, a la altura de los ojos)
			var who := level.get_node_or_null("People/" + ("Pasajero1" if view[0] == "terminal_cara_joven" else "Pasajera1")) as Pedestrian
			if who != null:
				who.set_process(false)
				who.model.play(&"idle", 0.0)
				await _wait(0.2)
				var look := who.global_position + Vector3(0, 1.62, 0)
				cam.global_position = look + (-who.global_transform.basis.z) * 0.85 + Vector3(0, 0.02, 0)
				cam.look_at(look, Vector3.UP)
				cam.fov = 28.0
		if str(view[0]) == "terminal_cara_anticuchera":  # primer plano de la cara de la anticuchera
			var vendedora := level.get_node_or_null("Anticuchera") as Node3D
			if vendedora != null:
				var vc: Vector3 = vendedora.global_position + Vector3(0, 1.15, 0)
				cam.global_position = vc + (-vendedora.global_transform.basis.z) * 0.7 + Vector3(0, 0.05, 0)
				cam.look_at(vc, Vector3.UP)
				cam.fov = 30.0
		if str(view[0]).begins_with("terminal_cobrador"):  # primer plano de la cara de un cobrador (de frente, a la altura de los ojos)
			var cobrador := level.get_node_or_null("Jalador" + str(view[0]).right(1)) as Node3D
			if cobrador != null:
				cobrador.set_process(false)
				var actor := cobrador.get_node_or_null("SpeakerActor")
				var look: Vector3 = actor.call("focus_point") if actor != null else cobrador.global_position + Vector3(0, 1.62, 0)
				cam.global_position = look + (-cobrador.global_transform.basis.z) * 0.8
				cam.look_at(look, Vector3.UP)
				cam.fov = 28.0
		var chase_node := level.get_node_or_null("JaladoresChase")
		if chase_node != null and (str(view[0]).begins_with("terminal_reposo") or str(view[0]).begins_with("terminal_saludo") or str(view[0]).begins_with("terminal_gritar") or str(view[0]).begins_with("terminal_mano") or str(view[0]).begins_with("terminal_handzoom")):
			chase_node.set_process(false)  # sin las animaciones al azar de los cobradores
		if str(view[0]) == "terminal_reposo_senorita":  # la señorita parada con su reposo
			var sen := level.get_node_or_null("People/Pasajera2") as Node3D
			if sen != null:
				sen.set_process(false)
				var sm := sen.find_children("*", "CharacterModel", true, false)[0] as CharacterModel
				sm.play(&"idle", 0.0)
				sm.player.seek(float(OS.get_environment("SEEK") if OS.get_environment("SEEK") != "" else "2.0"), true)
				await _wait(0.3)
				var sc := sen.global_position + Vector3(0, 1.0, 0)
				cam.global_position = sc + (-sen.global_transform.basis.z) * 3.0 + Vector3(0, 0.3, 0)
				cam.look_at(sc, Vector3.UP)
				cam.fov = 45.0
		if str(view[0]).begins_with("terminal_reposo") or str(view[0]).begins_with("terminal_saludo"):  # cobrador quieto (reposo) o llamando con el brazo (saludo)
			var quieto := level.get_node_or_null("Jalador" + str(view[0]).right(1)) as Node3D
			if quieto != null:
				quieto.set_process(false)
				var qm := quieto.find_children("*", "CharacterModel", true, false)[0] as CharacterModel
				qm.play(&"idle" if str(view[0]).begins_with("terminal_reposo") else &"wave", 0.0)
				qm.player.seek(float(OS.get_environment("SEEK") if OS.get_environment("SEEK") != "" else "2.0"), true)
				await _wait(0.3)
				var qc := quieto.global_position + Vector3(0, 1.1, 0)
				cam.global_position = qc + (-quieto.global_transform.basis.z) * 2.2 + Vector3(0, 0.15, 0)
				cam.look_at(qc, Vector3.UP)
				cam.fov = 45.0
		if str(view[0]).begins_with("terminal_mano") or str(view[0]).begins_with("terminal_gritar"):  # cuerpo de un cobrador caminando (mano) o gritando (gritar)
			var jalador := level.get_node_or_null("Jalador" + str(view[0]).right(1)) as Node3D
			if jalador != null:
				jalador.set_process(false)
				var model := jalador.find_children("*", "CharacterModel", true, false)[0] as CharacterModel
				var walking := str(view[0]).begins_with("terminal_mano")
				model.play(&"walk" if walking else &"yell", 0.0)
				model.player.seek(0.25 * int(str(view[0]).right(1)) if walking else 1.5 * int(str(view[0]).right(1)), true)
				await _wait(0.3)
				var chest := jalador.global_position + Vector3(0, 1.25, 0)
				cam.global_position = chest + (-jalador.global_transform.basis.z) * 2.0 + Vector3(0, 0.15, 0)
				cam.look_at(chest, Vector3.UP)
				cam.fov = 45.0
		if str(view[0]).begins_with("terminal_handzoom"):  # primer plano de las manos de un cobrador (reposo o caminando)
			var cob := level.get_node_or_null("Jalador" + str(view[0]).right(1)) as Node3D
			if cob != null:
				cob.set_process(false)
				var cm := cob.find_children("*", "CharacterModel", true, false)[0] as CharacterModel
				var walk_pose := str(view[0]).begins_with("terminal_handzoomw")
				cm.play(&"walk" if walk_pose else &"idle", 0.0)
				cm.player.seek(0.5, true)
				await _wait(0.3)
				var sk := cm.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
				var hp: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_RightHand")).origin
				for bn in ["RightArm", "RightForeArm", "RightHand"]:
					var bi := sk.find_bone("mixamorig_" + bn)
					print("DBG ", bn, " pose ", sk.get_bone_global_pose(bi).origin, " rest ", sk.get_bone_global_rest(bi).origin)
				var out_dir := Vector3(hp.x - cob.global_position.x, 0, hp.z - cob.global_position.z).normalized()
				var front := -cob.global_transform.basis.z
				cam.global_position = hp + (front * 0.55 + out_dir * 0.15) + Vector3(0, 0.05, 0)  # de frente y un poco de costado
				cam.look_at(hp - Vector3(0, 0.05, 0), Vector3.UP)
				cam.fov = 32.0
		await _wait(0.3)
		await _snap(view[0])
		cam.queue_free()


func _shot_subtitles(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-16.5, 0.1, -27))
	DialogueManager.play_node("TERM_ANTICUCHERA")
	await _wait(1.2)
	await _snap("subtitulo_retrato")
	DialogueManager.stop_dialogue()
	_place_player(level, Vector3(0, 0.1, 12))
	DialogueManager.play_node("TERM_JALADORES")
	await _wait(2.5)
	await _snap("vision_traduccion")


func _shot_call(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(0, 0.1, 33))
	DialogueManager.play_node("INTRO_LLAMADA_LUCIA")
	await _wait(1.0)
	await _snap("llamada_timbre")
	await _wait(4.5)
	await _snap("llamada_conectada")


## HUD de la hoja de estilo: aviso de memoria, termómetro alto y el indicador de saltar con el anillo a medias.
func _shot_hud(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(0, 0.1, 33))
	ConsequenceManager.memory_notice.emit("Lucía recordará esto.")
	GameFlow.skip_progress.emit(0.6)
	await _wait(0.8)
	await _snap("hud_memoria_saltar")


func _shot_zoom(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-3, 0.1, 27))
	DialogueManager.play_node("TERM_QUIOSCO")
	await _wait(1.2)
	await _snap("zoom_quiosco")


func _shot_paragsha(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 0.1, 38))
	await _wait(0.8)
	await _snap("paragsha_inicio")
	_place_player(level, Vector3(0, 0.1, 21))
	await _wait(0.8)
	await _snap("paragsha_multitud")
	# alrededores: el cartel verde, los galpones, la torre de agua y el castillo a la izquierda; las oficinas y la protesta a la derecha
	var player: Node3D = level.get_node("Player")
	for view: Array in [["paragsha_oeste", Vector3(0, 0.1, 36), 0.85, 0.12], ["paragsha_este", Vector3(0, 0.1, 36), -0.85, 0.12],
			["paragsha_castillo", Vector3(-10, 0.1, 30), 0.95, 0.3], ["paragsha_sur", Vector3(0, 0.1, 18), PI, 0.05],
			["paragsha_cerca", Vector3(-26, 0.1, 30), 0.0, 0.1], ["paragsha_lobby", Vector3(0, 0.1, 14), 0.0, 0.05],
			["paragsha_caseta", Vector3(6.4, 0.1, 37.2), -2.45, 0.05]]:
		_place_player(level, view[1], view[2])
		(player.get_node("CameraYaw/CameraPitch") as Node3D).rotation.x = float(view[3])
		await _wait(0.8)
		await _snap(str(view[0]))
	(player.get_node("CameraYaw/CameraPitch") as Node3D).rotation.x = 0.0
	# el fondo: cerros con casas, carreteras con autos, torres y el castillo (cámara libre alta, sin el jugador)
	for view: Array in [["paragsha_escalera_pie", Vector3(3.0, 1.7, -9.0), Vector3(5.0, 3.0, -20.0), 60.0],
			["paragsha_escalera_subida", Vector3(5.0, 3.0, -17.0), Vector3(5.0, 5.2, -26.0), 62.0],
			["paragsha_escalera_arriba", Vector3(5.0, 6.2, -21.0), Vector3(5.0, 4.5, -16.0), 62.0], ["paragsha_cenital", Vector3(0, 70.0, 27.5), Vector3(0, 0.0, 27.4), 62.0], ["paragsha_fondo_norte", Vector3(0, 5.0, 40), Vector3(-30, 14.0, -80), 70.0], ["paragsha_fondo_este", Vector3(20, 6.0, 38), Vector3(120, 8.0, -20), 75.0],
			["paragsha_fondo_oeste", Vector3(-20, 6.0, 38), Vector3(-120, 8.0, -10), 75.0], ["paragsha_fondo_sur", Vector3(0, 6.0, 30), Vector3(0, 6.0, 150), 75.0]]:
		_free_cam(level, view[1], view[2], float(view[3]))
		await _wait(0.8)
		await _snap(str(view[0]))


## Los mineros de Paragsha de cerca: el laberinto de la entrada (animados entre los quietos, dos instantes para ver que se mueven),
## el festejo del final verdadero, el vigilante del lobby y los cuadros por segundo con la multitud a la vista.
func _shot_mineros(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 0.1, 44))
	DialogueManager.stop_dialogue()
	await _wait(3.0)  # (que termine el fundido de entrada)
	for view: Array in [["mineros_fila", Vector3(1.5, 1.7, 33.5), Vector3(-2.0, 1.3, 29.0), 55.0],
			["mineros_cerca", Vector3(-4.0, 1.65, 31.2), Vector3(-6.5, 1.45, 29.0), 45.0],
			["mineros_hueco", Vector3(10.0, 1.7, 26.0), Vector3(-8.0, 1.2, 17.0), 60.0],
			["mineros_alto", Vector3(0.0, 7.0, 42.0), Vector3(0.0, 0.0, 21.0), 60.0],
			["mineros_toldo", Vector3(3.0, 1.7, 30.0), Vector3(-2.0, 4.3, 24.0), 70.0]]:
		_free_cam(level, view[1], view[2], float(view[3]))
		await _wait(1.0)
		await _snap(str(view[0]) + "_1")
		await _wait(0.6)
		await _snap(str(view[0]) + "_2")
	_free_cam(level, Vector3(0.0, 1.8, 38.0), Vector3(0.0, 1.2, 22.0), 62.0)
	await _wait(2.0)
	print("FPS con la entrada a la vista: %.1f" % await _average_fps(5.0))
	var animated := level.find_children("*", "CharacterModel", true, false).filter(func(n: Node) -> bool: return str(n.get_parent().name).begins_with("MazeRow"))
	for m in animated:
		m.visible = false
		m.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(1.0)
	print("FPS sin los mineros animados: %.1f" % await _average_fps(5.0))
	for m in animated:
		m.visible = true
		m.process_mode = Node.PROCESS_MODE_INHERIT
	for row in level.find_children("MazeRow*", "MultiMeshInstance3D", true, false):
		row.celebrate()
	_free_cam(level, Vector3(1.5, 1.7, 33.5), Vector3(-2.0, 1.3, 29.0), 55.0)
	await _wait(1.2)
	await _snap("mineros_festejo")
	var report := {}
	var awake := 0
	var total := 0
	for model in level.find_children("*", "CharacterModel", true, false):
		if not str(model.get_parent().name).begins_with("MazeRow"):
			continue
		total += 1
		var cm := model as CharacterModel
		if cm.player.active:
			awake += 1
		var key := str(cm.current())
		report[key] = int(report.get(key, 0)) + 1
	print("mineros animados del laberinto: %d (%d animándose en pantalla) %s" % [total, awake, report])
	_free_cam(level, Vector3(-6.0, 1.6, -9.6), Vector3(-6.0, 1.35, -12.55), 45.0)
	await _wait(0.8)
	await _snap("mineros_vigilante")


## La pintura de los vehículos con las luces y la niebla del viaje en taxi: un taxi rojo y otro amarillo, la camioneta, la combi, el sedán negro y un bus,
## alineados sobre la calle y vistos de tres cuartos de frente (`--shot=paint`; sirve para comparar antes y después de tocar los materiales).
func _shot_paint(_shot: String) -> void:
	var level := await _load_level("res://scenes/Taxi.tscn")
	var path := level.get_node("TaxiPath") as Path3D
	var curve := path.curve
	var lineup := [["taxi", Color(0.95, 0.3, 0.28)], ["taxi", Color(1.0, 0.82, 0.2)], ["auto_trafico", Color.WHITE], ["auto_trafico", Color(0.35, 0.5, 0.9)],
			["combi", Color.WHITE], ["auto_negro", Color.WHITE], ["bus", Color(1.0, 0.72, 0.72)], ["bus", Color.WHITE]]
	var offset := 14.0
	var headlights := level.find_child("Headlights", true, false) as SpotLight3D
	for arg in OS.get_cmdline_user_args():  # --near: los autos quedan a ~6 m de los faros del jugador; --hl_energy / --hl_attn / --hl_spec: prueba de faros
		if arg == "--near":
			offset = 7.0
		elif arg.begins_with("--hl_energy=") and headlights != null:
			headlights.light_energy = float(arg.get_slice("=", 1))
		elif arg.begins_with("--hl_attn=") and headlights != null:
			headlights.spot_attenuation = float(arg.get_slice("=", 1))
		elif arg.begins_with("--hl_spec=") and headlights != null:
			headlights.light_specular = float(arg.get_slice("=", 1))
	var under_lamp := OS.get_cmdline_user_args().has("--lamp")
	if under_lamp:  # todos los autos justo bajo el poste de la calle más cercano a los 40 m: la peor luz que reciben
		var best := 1.0e9
		for lamp in level.find_children("*", "OmniLight3D", true, false):
			var light := lamp as OmniLight3D
			if light.get_parent() is VehicleLights or light.omni_range < 12.0 or light.light_energy < 1.0:
				continue
			var d := curve.get_closest_point(path.to_local(light.global_position)).distance_to(curve.sample_baked(40.0))
			if d < best:
				best = d
				offset = curve.get_closest_offset(path.to_local(light.global_position))
		print("farola a ", offset, " m (", best, ")")
	for i in lineup.size():
		var entry: Array = lineup[i]
		var model := (load("res://scenes/models/%s.scn" % entry[0]) as PackedScene).instantiate() as Node3D
		level.add_child(model)
		var at := path.to_global(curve.sample_baked(offset))
		var ahead := (path.to_global(curve.sample_baked(offset + 1.0)) - at).normalized()
		model.global_transform = Transform3D(Basis.looking_at(ahead, Vector3.UP), at)
		if entry[1] != Color.WHITE:
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				if mi.name == "Glass":
					continue
				var original := (mi as MeshInstance3D).material_override as StandardMaterial3D
				if original != null:
					var tinted := original.duplicate() as StandardMaterial3D
					tinted.albedo_color = entry[1]
					(mi as MeshInstance3D).material_override = tinted
		VehicleLights.dress(model)
		if str(entry[0]) == "taxi":
			VehicleLights.tint_glass(model)
		for arg in OS.get_cmdline_user_args():  # --metal=0.3 --rough=0.7: prueba de materiales (la pintura ya aplicada por VehicleLights se pisa)
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				var mat := (mi as MeshInstance3D).material_override as StandardMaterial3D
				if mat == null or mi.name == "Glass":
					continue
				if arg.begins_with("--metal="):
					mat.metallic = float(arg.get_slice("=", 1))
				elif arg.begins_with("--rough="):
					mat.roughness = float(arg.get_slice("=", 1))
		var right := ahead.cross(Vector3.UP).normalized()
		var from := at + ahead * 5.5 + right * 3.4 + Vector3.UP * 1.5
		if OS.get_cmdline_user_args().has("--rear"):  # desde atrás, como lo ve quien lo sigue con los faros encendidos
			from = at - ahead * 6.0 + right * 0.8 + Vector3.UP * 2.0
		_free_cam(level, from, at + Vector3.UP * 0.9, 50.0)
		await _wait(0.5)
		await _snap("paint_%d_%s" % [i, entry[0]])
		model.visible = false
		offset += 3.0 if offset > 12.0 and not under_lamp else 0.0


## Cuánto tiembla el auto al manejar: el piloto automático maneja el tramo urbano y la primera curva y, en cada cuadro dibujado, se mide dónde se ve el
## auto en pantalla y a qué velocidad se mueve en el mundo. `--shot=jitter_on` (con interpolación de física) y `--shot=jitter_off` (como antes) para compararlos;
## imprime el temblor en píxeles por segundo (velocidad en pantalla menos su promedio de los cuadros vecinos) y la variación de la velocidad real.
func _shot_jitter(shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	_bot = TaxiBot.new()
	_bot_car = taxi.get_node("DriveTaxi")
	_bot_car.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if shot.ends_with("off") else Node.PHYSICS_INTERPOLATION_MODE_ON
	var cam: Camera3D = taxi._cam
	_jitter = {"cam": cam, "car": _bot_car, "last": Vector2.ZERO, "last_world": Vector3.ZERO, "last_time": 0, "screen": [], "world": []}
	RenderingServer.frame_pre_draw.connect(_jitter_sample)
	await _wait(1.0)  # (que arranque y tome velocidad)
	_jitter["screen"].clear()
	_jitter["world"].clear()
	await _until(func() -> bool: return _bot_car.s >= 175.0 or taxi.mode != taxi.Mode.DRIVE, 25.0)
	RenderingServer.frame_pre_draw.disconnect(_jitter_sample)
	_bot.release()
	_bot = null
	var screen: Array = _jitter["screen"]
	var world: Array = _jitter["world"]
	var high := PackedFloat32Array()
	for i in range(3, screen.size() - 3):
		var avg := Vector2.ZERO
		for k in range(-3, 4):
			if k != 0:
				avg += screen[i + k]
		avg /= 6.0
		high.append((screen[i] - avg).length())
	high.sort()
	var mean_speed := 0.0
	for v: float in world:
		mean_speed += v
	mean_speed /= maxf(world.size(), 1)
	var spread := 0.0
	for v: float in world:
		spread += (v - mean_speed) * (v - mean_speed)
	spread = sqrt(spread / maxf(world.size(), 1))
	var rms := 0.0
	for v in high:
		rms += v * v
	rms = sqrt(rms / maxf(high.size(), 1))
	print("%s: %d cuadros, temblor en pantalla %.1f px/s (p95 %.1f), velocidad real %.1f m/s ± %.2f (%.1f %%)" % [shot, screen.size(), rms,
			high[int(high.size() * 0.95)] if high.size() > 0 else 0.0, mean_speed, spread, 100.0 * spread / maxf(mean_speed, 0.01)])


var _jitter := {}


func _jitter_sample() -> void:
	var cam: Camera3D = _jitter["cam"]
	var car: Node3D = _jitter["car"]
	var now := Time.get_ticks_usec()
	var shown := car.get_global_transform_interpolated().origin + Vector3(0.0, 0.8, 0.0)
	var point := cam.unproject_position(shown)
	if int(_jitter["last_time"]) > 0:
		var dt := (now - int(_jitter["last_time"])) / 1000000.0
		if dt > 0.0005:
			_jitter["screen"].append((point - _jitter["last"]) / dt)  # velocidad en pantalla (px/s)
			_jitter["world"].append(shown.distance_to(_jitter["last_world"]) / dt)
	_jitter["last"] = point
	_jitter["last_world"] = shown
	_jitter["last_time"] = now


## VUELTA AL TAJO desde fuera de la pista: hacia el castillo, el pueblo, el tajo y una vista aérea del circuito (`--shot=racepano`).
func _shot_racepano(_shot: String) -> void:
	var level := await _load_level("res://scenes/Race.tscn")
	level.apply_vehicle("taxi")
	level._reset_race()
	await _wait(2.0)
	var views := [["castillo", Vector3(106.0, 5.0, 16.0), Vector3(-190.0, 45.0, -250.0), 55.0],
			["pueblo_este", Vector3(60.0, 8.0, 100.0), Vector3(260.0, 40.0, 40.0), 70.0],
			["tajo", Vector3(100.0, 9.0, 40.0), Vector3(-30.0, -18.0, -10.0), 70.0],
			["aereo", Vector3(0.0, 320.0, 260.0), Vector3(0.0, 0.0, 0.0), 60.0],
			["pista", Vector3(60.0, 4.0, -85.0), Vector3(-20.0, 3.0, -110.0), 70.0]]
	for view: Array in views:
		_free_cam(level, view[1], view[2], float(view[3]))
		await _wait(0.6)
		await _snap("racepano_" + str(view[0]))


## Cuadros por segundo promedio durante `seconds` (cuenta cuadros reales, no el promedio de Godot de 1 s).
func _average_fps(seconds: float) -> float:
	var frames := 0
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < int(seconds * 1000000.0):
		await get_tree().process_frame
		frames += 1
	return frames / ((Time.get_ticks_usec() - start) / 1000000.0)


## La intro completa: negro, textos, bus, radio, llamada, llegada.
func _shot_intro(_shot: String) -> void:
	var level := await _load_scene("res://scenes/Intro.tscn")
	# los instantes dependen de Content/Data/intro_timings.tres; estos valen para los tiempos por defecto
	var schedule := [[2.0, "intro_a_texto1"], [9.0, "intro_c_texto3"], [15.5, "intro_d_rostro"], [19.6, "intro_e_frontal"],
		[23.4, "intro_f_ventana"], [27.2, "intro_g_perfil"], [31.5, "intro_h_rostro2"], [44.0, "intro_i_llegada"]]
	var elapsed := 0.0
	for item: Array in schedule:
		await _wait(float(item[0]) - elapsed)
		elapsed = float(item[0])
		await _snap(str(item[1]))
	level.skip()


## La llegada al terminal (estilo Resident Evil 4): el auto negro entra, Nash baja, el auto se va y aparece el título.
func _shot_arrival(_shot: String) -> void:
	GameFlow.arrival_pending = true
	await _load_scene("res://scenes/Terminal.tscn")
	var schedule := [[0.5, "llegada_a_auto_entra"], [2.4, "llegada_b_frena"], [3.6, "llegada_c_puerta"], [4.6, "llegada_d_nash_baja"],
		[6.0, "llegada_e_auto_se_va"], [7.8, "llegada_f_titulo"], [11.0, "llegada_g_control"]]
	var elapsed := 0.0
	for item: Array in schedule:
		await _wait(float(item[0]) - elapsed)
		elapsed = float(item[0])
		await _snap(str(item[1]))


## Wilmer apoyado en su taxi y los planos cerrados de la conversación (TERM_TAXI): Nash, el pensamiento de Wilmer, Wilmer.
func _shot_wilmer(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-30.0, 0.1, 42.5), PI)  # Nash viene del patio, al norte de Wilmer
	await _wait(1.0)
	await _snap("wilmer_a_apoyado")
	_track_speaker()
	_line_count = 0
	DialogueManager.line_started.connect(func(_s: String, _t: String, _d: float, _th: bool) -> void: _line_count += 1)
	DialogueManager.play_node("TERM_TAXI")
	for i in 5:  # un fotograma 1 s después de empezar cada línea
		await _until(func() -> bool: return _line_count > i, 15.0)
		await _wait(1.0)
		await _snap("wilmer_linea%d_%s" % [i + 1, DialogueCamera.last_kind if DialogueCamera.last_kind != "" else "hombro"])


## El pensamiento de Wilmer (cursiva, otro color, "piensa") frente a una frase dicha.
func _shot_thought(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(0.0, 0.1, -26.0), 0.0)
	DialogueManager.play_node("TERM_TAXI")
	await _wait(3.4)
	await _snap("pensamiento")
	DialogueManager.skip_line()
	await _wait(1.0)
	await _snap("habla")


## El reloj en rojo y Wilmer apurando (se arranca a las 10:22 p.m.).
func _shot_late(_shot: String) -> void:
	MissionClock.set_minutes(22.0 * 60.0 + 22.0)
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	Input.action_press("move_forward")
	await _wait(4.5)
	await _snap("reloj_rojo_apura")
	Input.action_release("move_forward")


## El mapa completo (M) con Nash en el taxi, a mitad de la ruta.
func _shot_map(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	Input.action_press("move_forward")
	await _wait(5.0)
	Input.action_release("move_forward")
	ConsequenceManager.mark_fact("NASH_FACTO_01")  # dos apuntes ya pensados, para ver el panel
	ConsequenceManager.mark_fact("NASH_FACTO_02")
	GameFlow.get_node("HUD").toggle_map()
	await _wait(0.5)
	await _snap("mapa_completo")
	GameFlow.get_node("HUD").toggle_map()


var _last_t := 0.0
var _line_count := 0


## Maneja la ruta entera con el piloto automático de las pruebas y saca fotos en puntos clave.
func _shot_drive(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _wait(1.0)
	await _snap("taxi_a0_arranque")
	await _snap("taxi_a_agarrese")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	_bot = TaxiBot.new()
	_bot_car = taxi.get_node("DriveTaxi")
	var marks := [[22.0, "taxi_b_urbano"], [50.0, "taxi_c_urbano_comercios"], [92.0, "taxi_d_tajo_borde"], [118.0, "taxi_e_tajo_arco"],
		[158.0, "taxi_f_horquilla"], [205.0, "taxi_g_cresta"], [258.0, "taxi_h_avenida"], [304.0, "taxi_i_semaforo"],
		[taxi.brake_start_s() + 10.0, "taxi_j_frenando"]]
	for mark: Array in marks:
		await _until(func() -> bool: return _bot_car.s >= float(mark[0]) or taxi.mode == taxi.Mode.ARRIVED, 40.0)
		await _snap(str(mark[1]))
	await _until(func() -> bool: return taxi.mode == taxi.Mode.ARRIVED, 20.0)
	_bot.release()
	_bot = null
	await _wait(1.5)
	await _snap("taxi_k_garita")


## La radio del taxi: el cartel de la estación al cambiar con la rueda del ratón.
func _shot_radio(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	await _wait(2.0)
	taxi.radio.step(1)
	await _wait(0.6)
	await _snap("radio_a_huayno")
	taxi.radio.step(1)
	taxi.radio.step(1)
	await _wait(0.6)
	await _snap("radio_b_salsa")


## El auto de un truco aparece afuera del terminal, en la orilla de la avenida (truco_terminal).
func _shot_truco_terminal(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	for vehicle in ["bus", "negro"]:
		Cheats.vehicle = vehicle
		level._refresh_cheat_car()
		await _wait(0.5)
		for view: Array in [["a", Vector3(-12, 1.7, 53.5), Vector3(-26, 1.5, 48.5), 62.0], ["b", Vector3(-45, 5.0, 57), Vector3(-22, 1.5, 48.5), 62.0], ["c", Vector3(-6, 14, 70), Vector3(-26, 0.5, 49.0), 60.0]]:
			var cam := Camera3D.new()
			level.add_child(cam)
			cam.global_position = view[1]
			cam.look_at(view[2], Vector3.UP)
			cam.fov = view[3]
			cam.make_current()
			await _wait(0.4)
			await _snap("truco_terminal_%s_%s" % [vehicle, view[0]])
			cam.queue_free()
	Cheats.vehicle = ""


## Códigos secretos: Nash maneja cada vehículo (truco_bus, truco_toyota, truco_negro, truco_wilmer, truco_combi; "truco" = todos).
func _shot_truco(shot: String) -> void:
	var list := ["bus", "toyota", "negro", "wilmer", "combi"] if shot == "truco" else [shot.get_slice("_", 1)]
	for vehicle: String in list:
		Cheats.vehicle = vehicle
		var taxi := await _load_scene("res://scenes/Taxi.tscn")
		await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
		_bot = TaxiBot.new()
		_bot_car = taxi.get_node("DriveTaxi")
		await _wait(3.0)
		await _snap("truco_%s_a" % vehicle)
		await _until(func() -> bool: return _bot_car.s >= 95.0 or taxi.mode == taxi.Mode.ARRIVED, 30.0)
		await _snap("truco_%s_b" % vehicle)
		_bot.release()
		_bot = null
	Cheats.vehicle = ""


func _physics_process(_delta: float) -> void:
	if _bot != null and _bot_car != null and _bot_car.controllable:
		_bot.step(_bot_car)


## Vista de pájaro de la ruta (sin niebla) para revisar el trazado, las laderas, las casas y el castillo.
func _shot_route(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	var env: Environment = taxi.get_node("WorldEnvironment").environment
	env.fog_enabled = false
	env.ambient_light_energy = 2.2
	taxi.get_node("Rain").visible = false
	var cam := Camera3D.new()
	taxi.add_child(cam)
	cam.fov = 60.0
	cam.position = Vector3(-86.0, 420.0, -120.0)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	cam.make_current()
	await _wait(1.0)
	await _snap("ruta_a_cenital")
	cam.position = Vector3(120.0, 90.0, 40.0)
	cam.look_at(Vector3(-90.0, 0.0, -150.0))
	cam.fov = 70.0
	await _wait(0.5)
	await _snap("ruta_b_lateral")


## El tajo visto desde la calle (cámara a la altura de los ojos del conductor, mirando hacia el pozo) y desde lo alto.
## El Castillo de Lourdes de cerca (texturas del fuste, la caja blanca, el galpón y el edificio blanco).
func _shot_castle(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	DialogueManager.stop_dialogue()
	var castle: Node3D = taxi.get_node("CastilloDeLourdes")
	var xf: Transform3D = castle.global_transform
	_free_cam(taxi, xf * Vector3(16.0, 20.0, 62.0), xf * Vector3(-2.0, 22.0, 0.0), 50.0)
	await _wait(1.0)
	await _snap("castillo_a_fuste")
	_free_cam(taxi, xf * Vector3(8.0, 8.0, 38.0), xf * Vector3(-4.0, 6.0, 4.0), 55.0)
	await _wait(0.5)
	await _snap("castillo_b_galpon")


func _shot_pit(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	DialogueManager.stop_dialogue()
	var pit: Node3D = taxi.get_node("PitSite")
	var cam := Camera3D.new()
	taxi.add_child(cam)
	cam.fov = 80.0
	cam.make_current()
	var views := [[84.0, 0.0, "pit_a_borde"], [104.0, 35.0, "pit_b_arco"], [126.0, 55.0, "pit_c_pozo"], [160.0, 75.0, "pit_d_desde_arriba"],
		[196.0, 95.0, "pit_e_horquilla_alta"]]
	for view: Array in views:
		var p: Vector3 = taxi.road.position_at(float(view[0])) + Vector3(0, 2.4, 0)
		var yaw: float = taxi.road.yaw_at(float(view[0])) - deg_to_rad(float(view[1]))  # el tajo queda a la derecha
		var look := p + Vector3(-sin(yaw), 0.0, -cos(yaw)) * 60.0 + Vector3(0, -12.0, 0)
		cam.position = p
		cam.look_at(look)
		await _wait(0.5)
		await _snap(str(view[2]))
	cam.position = pit.center + Vector3(0, 140, 90)
	cam.look_at(pit.center + Vector3(0, -20, 0))
	cam.fov = 70.0
	await _wait(0.4)
	await _snap("pit_f_cenital")


## El lobby de Cráter con una cámara libre: entrada, recepción y logo, maqueta, sala de espera, ascensores y Lourdes.
## Nash sentado atrás en el taxi: planos laterales de la cabina.
func _shot_taxi_interior(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	var car: Node3D = taxi.get_node("DriveTaxi")
	var p := car.global_position
	var right: Vector3 = car.global_transform.basis.x
	var fwd: Vector3 = -car.global_transform.basis.z
	_free_cam(taxi, p + right * 3.2 + Vector3(0, 1.5, 0), p + Vector3(0, 0.9, 0.0) + fwd * 0.3, 40.0)
	await _wait(1.0)
	await _snap("taxiint_a_lado_derecho")
	_free_cam(taxi, p - fwd * 3.5 + Vector3(0, 1.9, 0), p + Vector3(0, 0.9, 0), 45.0)
	await _wait(0.5)
	await _snap("taxiint_b_atras")


## Los vidrios del taxi vistos de cerca, con y sin ellos (la malla trae las ventanas como huecos).
func _shot_taxi_glass(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Terminal.tscn")  # el taxi de la avenida, con la luz del patio (de noche en la ruta no se aprecia)
	DialogueManager.stop_dialogue()
	var car := taxi.find_child("TaxiBody", true, false) as Node3D
	await _wait(0.5)
	var glass := car.find_child("Glass", true, false) as Node3D
	var p := car.global_position
	var fwd := -car.global_transform.basis.z
	var right := car.global_transform.basis.x
	var views := [["frente34", p + fwd * 4.0 - right * 3.0 + Vector3(0, 1.7, 0), p + fwd * 0.4 + Vector3(0, 1.0, 0)],
		["lado", p - right * 4.2 + Vector3(0, 1.4, 0), p + Vector3(0, 1.0, 0)],
		["alto", p + fwd * 1.5 + Vector3(0, 4.2, 0.0) - right * 0.5, p + Vector3(0, 1.0, 0)],
		["atras34", p - fwd * 4.5 + right * 3.0 + Vector3(0, 1.8, 0), p - fwd * 0.5 + Vector3(0, 1.0, 0)]]
	for hidden in [true, false]:
		glass.visible = not hidden
		for v: Array in views:
			_free_cam(taxi, v[1], v[2], 50.0)
			await _wait(0.35)
			await _snap("vidrio_%s_%s" % ["sin" if hidden else "con", v[0]])


## El daño del taxi: nuevo, con un golpe de frente, y destrozado (abolladuras de los dos lados, humo).
func _shot_taxi_damage(_shot: String) -> void:
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	var car: Node3D = taxi.get_node("DriveTaxi")
	await _wait(0.5)
	var p := car.global_position
	var fwd := -car.global_transform.basis.z
	var right := car.global_transform.basis.x
	var views := [["frente", p + fwd * 4.8 - right * 3.2 + Vector3(0, 1.8, 0)], ["lado", p + right * 5.0 + Vector3(0, 1.7, 0)],
		["atras", p - fwd * 5.0 - right * 3.0 + Vector3(0, 1.9, 0)]]
	for v: Array in views:
		_free_cam(taxi, v[1], p + Vector3(0, 0.7, 0), 45.0)
		await _wait(0.4)
		await _snap("dano_0_nuevo_" + str(v[0]))
	car.damage.hit(14.0, Vector3(0.2, 0.6, -2.2))
	await _wait(0.4)
	_free_cam(taxi, views[0][1], p + Vector3(0, 0.7, 0), 45.0)
	await _wait(0.5)
	await _snap("dano_1_un_golpe")
	car.damage.hit(18.0, Vector3(0.92, 0.6, 0.4))
	car.damage.hit(12.0, Vector3(-0.92, 0.6, 1.0))
	car.damage.hit(20.0, Vector3(-0.5, 0.6, -2.2))
	car.damage.hit(16.0, Vector3(0.0, 0.6, 2.2))
	for v: Array in views:
		_free_cam(taxi, v[1], p + Vector3(0, 0.7, 0), 45.0)
		await _wait(0.9)
		await _snap("dano_2_destrozado_" + str(v[0]))


## La llegada filmada: el taxi frena, plano general y las tres líneas de TAXI_LLEGADA con sus planos (ventanilla, de frente, de espaldas).
func _shot_taxi_arrival(_shot: String) -> void:
	_track_speaker()
	GameFlow.state = GameFlow.State.TAXI
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	_bot = TaxiBot.new()
	_bot_car = taxi.get_node("DriveTaxi")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.ARRIVED, 60.0)
	_bot.release()
	_bot = null
	for arg in OS.get_cmdline_user_args():  # --kill=CabinLight,DashLight: apaga luces para ver cuál quema el plano
		if arg.begins_with("--kill="):
			for light_name in arg.get_slice("=", 1).split(","):
				var light := taxi.find_child(light_name, true, false) as Light3D
				if light != null:
					light.light_energy = 0.0
	await _snap("llegada_a_general")
	for i in 3:  # una toma del ambiente por línea (siempre desde afuera)
		await _wait(2.3)
		await _snap("llegada_toma%d" % (i + 1))


## La avenida con el tráfico vivo y el regreso con Wilmer cuando Nash se pasa de la raya.
func _shot_avenue(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-18, 0.1, 44.8), -PI / 2.0)  # mirando al este por la vereda
	await _wait(2.5)
	await _snap("avenida_a_este")
	_place_player(level, Vector3(-22, 0.1, 44.8), PI / 2.0)  # mirando al oeste
	await _wait(2.0)
	await _snap("avenida_b_oeste")
	var player: Node3D = level.get_node("Player")
	player.global_position = Vector3(14, 0.1, 50)  # se pasó de la raya (este)
	await _wait(0.9)
	await _snap("avenida_c_regresa_fundido")
	await _wait(1.0)
	await _snap("avenida_d_wilmer_grita")


## Nash se planta delante de un bus estacionado del patio (BusW3, trompa al este): su cobrador debe reclamarle (TERM_CRUZA_02/04/06).
func _shot_cruza_parked(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	level.arrival_done = true
	_place_player(level, Vector3(-16.4, 0.1, 6.5), PI / 2.0)
	var last := ""
	for t in 80:
		await _wait(0.5)
		if DialogueManager.current_node_id != last:
			last = DialogueManager.current_node_id
			print("t=%.1f dialogo=%s" % [t * 0.5, last])
	await _snap("cruza_parked")


## Nash se planta delante de un bus de la avenida: ¿el cobrador le reclama (TERM_CRUZA_*)? Informa cada medio segundo.
func _shot_cruza(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	level.arrival_done = true
	var bus: Node3D = null
	for car in get_tree().get_nodes_in_group("traffic_cars"):
		if level.is_ancestor_of(car) and str(car.get_meta("kind", "car")) == "bus" and car.visible:
			bus = car
			break
	print("bus ", bus, " ", bus.global_position if bus else "-")
	if bus == null:
		return
	var ahead: Vector3 = -bus.global_transform.basis.z
	print("rumbo del bus ", ahead)
	_place_player(level, Vector3(10.0, 0.1, bus.global_position.z), PI / 2.0 if ahead.x < 0.0 else -PI / 2.0)
	var events: Array = []
	for car in get_tree().get_nodes_in_group("traffic_cars"):
		if level.is_ancestor_of(car) and car.has_signal("blocked_by_player"):
			car.blocked_by_player.connect(func(c: Node3D) -> void: events.append("%s@%.1f" % [c.name, Time.get_ticks_msec() / 1000.0]))
	await _wait(1.0)
	_place_player(level, Vector3(10.0, 0.1, bus.global_position.z), PI / 2.0 if ahead.x < 0.0 else -PI / 2.0)
	for t in 70:
		await _wait(0.5)
		var local: Vector3 = bus.global_transform.affine_inverse() * level.get_node("Player").global_position
		print("t=%.1f bus x=%.1f speed=%.1f local=(%.1f, %.1f) blocked=%s eventos=%s dialogo=%s" % [t * 0.5, bus.global_position.x, bus.current_speed, local.x, local.z,
			bus._blocked_by_player, events, DialogueManager.current_node_id])
	await _snap("cruza_bus")


## Lourdes sube sola y entra por la puerta de la sala: abre la hoja, cruza, la cierra detrás de sí. Cámara en la escalera mirando a la puerta.
func _shot_lourdes_door(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 0.1, 30), 0.0)
	level._lourdes_lobby.global_position = Vector3(4.6, 0.1, -14.8)
	var cam := _free_cam(level, Vector3(5.2, 6.4, -20.8), Vector3(5.1, 5.4, -26.0), 50.0)
	level._lourdes_climbs_away()
	for t in 9:
		await _wait(1.5)
		await _snap("door_%d" % t)
	print("puerta ", level._door_pivot.rotation_degrees.y, " visible ", level._lourdes_lobby.visible)


## Valdivia con el celular (SALA_01_01): cuatro instantes de la animación, de frente y de los dos costados, cerca de la cabeza.
func _shot_valdivia_phone(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	var model := level.get_node("Sala/Valdivia/Model") as CharacterModel
	model.set_pose(&"phone")
	var views := [["frente", Vector3(0, 6.0, -33.7), Vector3(0, 5.85, -35.9)], ["izq", Vector3(-2.2, 6.0, -36.0), Vector3(0, 5.85, -35.9)],
		["der", Vector3(2.2, 6.0, -36.0), Vector3(0, 5.85, -35.9)]]
	var cam := _free_cam(level, views[0][1], views[0][2], 27.0)
	views.append(["plano", level.VALDIVIA_CALL_SHOT["pos"], level.VALDIVIA_CALL_SHOT["look"]])
	for t in 4:
		await _wait(0.9)
		for v: Array in views:
			cam.global_position = v[1]
			cam.look_at(v[2], Vector3.UP)
			await _snap("vphone_%d_%s" % [t, v[0]])


## La matriz en el vidrio en sus tres momentos: escrita, con el equilibrio (4 %, Negocia) en amarillo y con el trato (8 % + cláusula) en verde.
func _shot_matrix(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	level._lucia_present()
	var cam: Camera3D = level.get_node("Sala/SalaCam")
	cam.set_glass_shot(true, false)
	await level._board.play_write_sequence()
	await _wait(1.0)
	await _snap("matrix_a_escrita")
	await level._board.play_backward_induction()
	await _wait(0.8)
	await _snap("matrix_b_equilibrio")
	await level._board.show_pareto_deal()
	await _wait(0.8)
	await _snap("matrix_c_trato")


## Encuadres del plano del vidrio (la matriz) probando posiciones de cámara: que se vea la protesta de abajo sin que Valdivia la tape.
func _shot_glass_frame(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	level._lucia_present()
	var cam: Camera3D = level.get_node("Sala/SalaCam")
	level._board.play_write_sequence()
	await _wait(6.0)
	var configs := [
		["e_alta_este", Vector3(3.4, 8.6, -29.8), Vector3(-1.0, 6.1, -37.8), 48.0, 0.45, 0.0],
		["f_alta_valdivia_oeste", Vector3(2.0, 8.4, -29.6), Vector3(-0.5, 6.2, -37.8), 48.0, 0.45, -2.0],
		["g_alta_valdivia_oeste_este", Vector3(3.4, 8.6, -29.8), Vector3(-1.0, 6.1, -37.8), 48.0, 0.45, -1.6],
	]
	var valdivia: Node3D = level.get_node("Sala/Valdivia")
	for c: Array in configs:
		valdivia.global_position.x = float(c[5])
		cam.glass_position = c[1]
		cam.glass_target = c[2]
		cam.glass_fov = c[3]
		cam.glass_blur = c[4]
		cam.set_glass_shot(true, false)
		await _wait(0.8)
		await _snap("glassframe_" + str(c[0]))


## Lourdes camina del mostrador al ascensor: cámara baja para ver sus pies sobre el mármol y la pared del fondo.
func _shot_lourdes_walk(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 0.1, 30), 0.0)
	var cam := _free_cam(level, Vector3(7.5, 0.55, -5.0), Vector3(3.5, 0.6, -8.0), 55.0)
	level._lourdes_walk_to_stairs()
	for t in 6:
		await _wait(1.0)
		await _snap("lourdes_camina_%d" % t)
	cam.global_position = Vector3(1.2, 1.7, -8.0)
	cam.look_at(Vector3(4.6, 1.2, -13.0), Vector3.UP)
	await _wait(0.5)
	await _snap("lourdes_fondo")


## El recibimiento de Lourdes tal como se juega: Nash entra al lobby y sale una captura cada 1.2 s.
func _shot_lourdes_scene(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(-0.8, 0.1, 5.0), 0.0)
	await _wait(0.4)
	DialogueManager.play_node("PAR_LOURDES")
	for i in 17:
		await _wait(1.2)
		await _snap("lourdes_escena_%02d" % i)
	await _wait(2.0)
	await _snap("lourdes_escena_fin")


func _shot_lobby(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 0.1, 30), 0.0)
	var cam := Camera3D.new()
	level.add_child(cam)
	cam.fov = 70.0
	cam.make_current()
	var views := [
		[Vector3(0, 2.0, 12.0), Vector3(0, 1.8, -14.0), "lobby_a_entrada"],
		[Vector3(3.0, 1.8, 3.0), Vector3(-6.0, 1.7, -13.0), "lobby_b_recepcion_logo"],
		[Vector3(-1.0, 1.7, 4.5), Vector3(-8.4, 1.2, -3.0), "lobby_c_maqueta"],
		[Vector3(2.0, 1.8, -8.0), Vector3(8.5, 1.0, -2.5), "lobby_d_sillones"],
		[Vector3(1.0, 1.7, -3.5), Vector3(6.3, 1.7, -15.0), "lobby_e_ascensores"],
		[Vector3(-3.0, 1.8, -12.0), Vector3(2.0, 1.4, 4.0), "lobby_f_hacia_ventanal"],
		[Vector3(1.0, 1.8, 5.5), Vector3(1.9, 1.5, -2.2), "lobby_g_lourdes"],
	]
	for view: Array in views:
		cam.position = view[0]
		cam.look_at(view[1])
		await _wait(0.5)
		await _snap(str(view[2]))


## La sala: plano abierto y plano del ventanal con la protesta.
func _shot_sala(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	await _wait(1.2)
	await _snap("sala_a_abierto")  # plano abierto: Valdivia, Lourdes sentada y Nash; Lucía aún no entró
	DialogueManager.play_node("SALA_LUCIA")
	await _wait(0.6)
	DialogueManager.stop_dialogue()
	level._lucia_present()
	await _wait(1.2)
	await _snap("sala_a2_abierto_lucia")
	DialogueManager.play_node("SALA_D1")
	await _wait(3.0)
	await _snap("sala_b_ventanal_apuestas")
	await _wait(2.5)
	await _snap("sala_c_ventanal_opciones")


## El final verdadero completo: firma, Nash camina al ascensor, Lucía lo alcanza, última conversación, ascensor, lobby, plaza
## con el tajo encendiéndose, portada y cartel final.
func _shot_walk(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	level._lucia_present()
	DialogueManager.play_node("END_VERDADERO")
	await _wait(3.5)
	await _snap("final_a0_firma_camina")
	await _wait(3.0)
	await _snap("final_a_firma")
	await _until(func() -> bool: return level.ending_phase == "walk", 10.0)
	await _wait(2.2)
	await _snap("final_b_camina_lucia_alcanza")
	await _until(func() -> bool: return level.ending_phase == "chat", 15.0)
	await _wait(1.6)
	await _snap("final_c_lucia_habla")
	await _until(func() -> bool: return DialogueManager.current_node_id == "END_VERDADERO_ADIOS", 3.0)
	DialogueManager.skip_line()
	await _wait(1.2)
	await _snap("final_d_nash_habla")
	await _until(func() -> bool: return level.ending_phase == "stairs", 25.0)
	await _wait(2.0)
	await _snap("final_e_ascensor")
	await _until(func() -> bool: return level.ending_phase == "lobby", 25.0)
	await _wait(3.0)
	await _snap("final_f_lobby")
	await _wait(3.5)
	await _snap("final_g_lobby_puerta")
	await _until(func() -> bool: return level.ending_outside, 25.0)
	await _wait(3.0)
	await _snap("final_h_plaza")
	await _wait(5.5)
	await _snap("final_i_tajo_enciende")
	await _wait(3.5)
	await _snap("final_j_tajo_luces")
	await _until(func() -> bool: return level.ending_reached_cover, 25.0)
	await _wait(1.5)
	await _snap("final_k_portada")
	await _until(func() -> bool: return DialogueManager.current_node_id == "END_VERDADERO_FIN", 15.0)
	await _wait(1.5)
	await _snap("final_l_cartel")


## Los carteles hechos a mano: al llegar a la garita (de cerca) y por el ventanal de la sala.
func _shot_signs(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0, 0.1, 37), 0.0)
	await _wait(0.8)
	await _snap("carteles_a_garita")
	_place_player(level, Vector3(0, 0.1, 29), 0.0)
	await _wait(0.8)
	await _snap("carteles_b_cerca")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_D1")
	await _wait(6.5)
	await _snap("carteles_c_ventanal")


func _shot_loading(_shot: String) -> void:
	var dir := "user://shots_loading"
	_test_images(dir, ["taxi", "paragsha"])
	GameFlow.loading_dir = dir
	GameFlow.loading_seconds = 6.0
	GameFlow.fade_seconds = 0.3
	await _load_scene("res://scenes/Terminal.tscn")
	GameFlow.set_state(GameFlow.State.TAXI)
	await _wait(2.0)
	await _snap("carga_con_imagen")


## La pantalla de carga sin imágenes: el cartel de la llegada a la empresa.
func _shot_loading_title(_shot: String) -> void:
	DirAccess.make_dir_recursive_absolute("user://shots_no_loading")
	GameFlow.loading_dir = "user://shots_no_loading"
	GameFlow.loading_seconds = 6.0
	GameFlow.fade_seconds = 0.3
	await _load_scene("res://scenes/Taxi.tscn")
	DialogueManager.stop_dialogue()
	GameFlow.set_state(GameFlow.State.PARAGSHA)
	await _wait(2.0)
	await _snap("carga_cartel_empresa")


func _shot_credits(_shot: String) -> void:
	await _load_scene("res://scenes/Dawn.tscn")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("CREDITS")
	await _wait(4.0)
	await _snap("creditos_a")
	await _wait(8.0)
	await _snap("creditos_b")
	await _wait(10.0)
	await _snap("creditos_c")
	await _wait(10.0)
	await _snap("creditos_d")
	await _wait(12.0)
	await _snap("creditos_e_cartela")


func _shot_boot(_shot: String) -> void:
	await _load_scene("res://scenes/Boot.tscn")
	await _wait(1.2)
	await _snap("boot")


func _shot_menu(_shot: String) -> void:
	await _load_scene("res://scenes/MainMenu.tscn")
	await _wait(1.5)
	await _snap("menu_a")
	Input.action_press("ui_down")
	await _wait(0.1)
	Input.action_release("ui_down")
	await _wait(5.0)
	await _snap("menu_b_credits")


## HUD de conducción con el aviso ¡MÁS RÁPIDO! (reference/ui/HUD Conduccion).
func _shot_hudqte(_shot: String) -> void:
	var level := await _load_scene("res://scenes/Taxi.tscn")
	await _wait(2.5)
	level._qte.start()
	level._qte._presses = 2
	level._qte._bar.value = 2
	await _wait(0.4)
	await _snap("hud_conduccion_qte")


## Panel de decisión y de apuestas (SALA_D1) sobre cualquier escena (la sala no hace falta para ver la interfaz).
func _shot_decision(_shot: String) -> void:
	await _load_scene("res://scenes/Terminal.tscn")
	await _wait(1.0)
	DialogueManager.speed_scale = 1.0
	DialogueManager.play_node("SALA_D1")
	await _wait(9.0)
	print("DBG choices_open=", GameFlow.choice_lock, " node=", DialogueManager.current_node_id)
	await _snap("decision_a")
	Input.warp_mouse(Vector2(640, 600))
	await _wait(0.5)
	await _snap("decision_b")


## OPCIONES: las pestañas (controles, sensibilidad, pantalla con su lista abierta, audio, cambio de botones) y la espera de una tecla.
func _shot_options(_shot: String) -> void:
	var menu := await _load_scene("res://scenes/MainMenu.tscn")
	await _wait(1.0)
	menu._buttons[menu._action_index("options")].emit_signal("pressed")
	await _wait(0.6)
	await _snap("options_a_controles")
	menu._options.show_tab(1)
	await _wait(0.3)
	await _snap("options_b_sensibilidad")
	menu._options.show_tab(2)
	await _wait(0.3)
	await _snap("options_pantalla")
	menu._options._resolution_option.show_popup()
	await _wait(0.3)
	await _snap("options_pantalla_lista")
	menu._options._resolution_option.get_popup().hide()
	menu._options.show_tab(3)
	await _wait(0.3)
	await _snap("options_audio")
	menu._options.show_tab(4)
	await _wait(0.3)
	menu._options.begin_capture("run")
	await _wait(0.3)
	await _snap("options_c_botones")


## OPCIONES > PANTALLA con clics y teclas de verdad y el juego en pausa (Engine.time_scale = 0: solo se espera por fotogramas): elige resolución y modo
## en las listas, prueba F11 con el panel abierto y el teclado. Usa un archivo aparte: no toca los ajustes del jugador.
func _shot_display_input(_shot: String) -> void:
	const FILE := "user://display_input.cfg"
	DirAccess.remove_absolute(FILE)
	GameSettings.use_file(FILE)
	GameSettings.adopt_window()
	await _load_scene("res://scenes/MainMenu.tscn")
	var pause: CanvasLayer = GameFlow._pause_menu
	pause.open()
	pause._open_options()
	await _frames(10)
	var panel: Control = pause._options
	panel.show_tab(panel.TABS.find("PANTALLA"))
	await _frames(10)
	print("inicio  ", _display_state(panel))
	await _pick(panel._resolution_option, 0)
	print("clic 960×540  ", _display_state(panel))
	await _snap("pantalla_960")
	await _pick(panel._mode_option, 0)
	print("clic pantalla completa  ", _display_state(panel))
	await _snap("pantalla_completa")
	await _pick(panel._resolution_option, 0)
	print("clic 960×540 en pantalla completa  ", _display_state(panel))
	await _snap("pantalla_completa_960")
	await _key(KEY_F11)
	await _frames(20)
	print("F11  ", _display_state(panel))
	panel._mode_option.grab_focus()  # después de F11 la lista está en Ventana: ↑ sube a la exclusiva
	await _key(KEY_ENTER)
	await _frames(6)
	print("Enter abre la lista: ", panel._mode_option.get_popup().visible)
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	await _frames(20)
	print("teclado: exclusiva  ", _display_state(panel))
	await _key(KEY_F11)
	await _frames(20)
	print("F11  ", _display_state(panel))
	await _key(KEY_F11)
	await _frames(20)
	print("F11  ", _display_state(panel))
	await _key(KEY_ESCAPE)
	await _frames(6)
	print("Esc cierra OPCIONES: ", pause._options == null)
	pause._close_options()
	pause.close()
	DirAccess.remove_absolute(FILE)
	GameSettings.use_file(GameSettings.DEFAULT_PATH)


func _display_state(panel: Control) -> String:
	return "modo real %d, ventana %s, 3D %.3f | ajustes %s %s | lista: %s / %s | Engine.time_scale %.1f" % [DisplayServer.window_get_mode(), DisplayServer.window_get_size(),
		get_tree().root.scaling_3d_scale, GameSettings.window_mode(), GameSettings.resolution(), panel._mode_option.text, panel._resolution_option.text, Engine.time_scale]


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## Abre la lista con un clic en el botón y elige la opción `index` con otro.
func _pick(option: OptionButton, index: int) -> void:
	await _click(option.get_global_rect().get_center())
	await _frames(6)
	var popup := option.get_popup()
	if not popup.visible:
		print("  la lista no se abrió")
		return
	var row := float(popup.size.y) / float(popup.item_count)
	await _click(Vector2(popup.position) + Vector2(popup.size.x * 0.5, row * (index + 0.5)))
	await _frames(20)


func _click(at: Vector2) -> void:
	var window := get_tree().root
	var screen := at * minf(window.size.x / 1280.0, window.size.y / 720.0)
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	motion.global_position = screen
	Input.parse_input_event(motion)
	await _frames(3)
	for pressed in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		button.position = screen
		button.global_position = screen
		Input.parse_input_event(button)
		await _frames(2)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


## JUGAR de verdad (con ventana): del menú a la intro y a la llegada; informa la escena actual cada 2 s.
func _shot_menuplay(_shot: String) -> void:
	GameFlow.loading_seconds = 0.5
	var menu := await _load_scene("res://scenes/MainMenu.tscn")
	await _wait(1.5)
	menu._buttons[0].emit_signal("pressed")
	for i in 6:
		await _wait(2.0)
		print("DBG t=%d escena=%s estado=%d camara=%s" % [(i + 1) * 2, get_tree().current_scene, GameFlow.state, get_viewport().get_camera_3d()])
		await _snap("jugar_%d" % (i + 1))


func _shot_stakes(_shot: String) -> void:
	await _shot_sala(_shot)


func _shot_dawn(shot: String) -> void:
	ConsequenceManager.ending = "END_" + shot.get_slice("_", 1)
	await _load_scene("res://scenes/Dawn.tscn")
	await _wait(2.0)
	await _snap(shot + "_a")
	await _wait(6.0)
	await _snap(shot + "_b")
	await _wait(7.0)
	await _snap(shot + "_c")


func _shot_worth(_shot: String) -> void:
	ConsequenceManager.ending = "END_PAZFRIA"
	await _load_scene("res://scenes/Dawn.tscn")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("PASCO_PAZFRIA")
	await _wait(10.0)
	await _snap("portada_periodico")
	await _wait(6.0)
	await _snap("valio_la_pena")


## Los planos cerrados de la sala: Valdivia, Lucía, Lourdes y Nash al hablar.
func _shot_salafocus(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	await _wait(1.8)
	await _snap("salafocus_a_valdivia")
	DialogueManager.skip_line()
	await _wait(1.5)
	await _snap("salafocus_b_nash")
	DialogueManager.skip_line()
	await _wait(1.5)
	await _snap("salafocus_b2_nash")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_LUCIA")
	await _wait(2.0)
	await _snap("salafocus_c_lucia")
	DialogueManager.skip_line()
	await _wait(1.5)
	await _snap("salafocus_d_valdivia")
	DialogueManager.skip_line()
	await _wait(1.5)
	await _snap("salafocus_e_lucia")
	DialogueManager.skip_line()
	await _wait(1.5)
	await _snap("salafocus_f_lourdes")


var _spoken := ""


func _track_speaker() -> void:
	DialogueManager.line_started.connect(func(speaker: String, _t: String, _d: float, _th: bool) -> void: _spoken = speaker)
	DialogueManager.line_ended.connect(func(_s: String) -> void: _spoken = "")


## Los cinco personajes animados dentro de sus escenas (capturas chars_*): Nash caminando y corriendo y Wilmer apoyado en su
## taxi (terminal), Wilmer al volante (taxi), Lourdes afuera y Valdivia, Lucía y Lourdes discutiendo en la sala.
## Cámara libre en el nivel actual: `from` mirando a `to`.
func _free_cam(level: Node, from: Vector3, to: Vector3, fov := 60.0) -> Camera3D:
	var cam := Camera3D.new()
	level.add_child(cam)
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
	cam.fov = fov
	cam.make_current()
	return cam


func _shot_npcs(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-3.0, 0.1, 14.5), 0.65)
	# 1. Los cobradores de pie llamando a los pasajeros, delante de los autos estacionados
	var cam := _free_cam(level, Vector3(-3, 1.8, 19), Vector3(0, 1.3, 27), 55.0)
	await _wait(3.0)
	await _snap("npcs_cobradores_calma")
	# 2. La persecución (TERM_JALADORES): el pasajero se les escapa
	cam.global_position = Vector3(2, 3.6, 17)
	cam.look_at(Vector3(7, 1.0, 22), Vector3.UP)
	DialogueManager.play_node("TERM_JALADORES")
	for t in 4:
		await _wait(1.6)
		await _snap("npcs_persecucion_%d" % t)
	DialogueManager.stop_dialogue()
	await _wait(1.0)
	# 3. Peatones: patio, avenida
	for view: Array in [
		["npcs_patio_este", Vector3(10, 2.2, 6), Vector3(26, 1.2, 8), 60.0],
		["npcs_patio_oeste", Vector3(-4, 2.2, -2), Vector3(-14, 1.2, -10), 60.0],
		["npcs_avenida_norte", Vector3(-4, 1.8, 48), Vector3(26, 1.2, 44.4), 62.0],
		["npcs_avenida_sur", Vector3(-20, 2.4, 60), Vector3(-34, 1.2, 74.4), 62.0],
	]:
		_free_cam(level, view[1], view[2], view[3])
		await _wait(1.5)
		await _snap(view[0])
	level.queue_free()
	await get_tree().process_frame
	# 4. Taxi: veredas del tramo urbano, vistas desde la cámara de persecución
	var taxi := await _load_level("res://scenes/Taxi.tscn")
	_free_cam(taxi, Vector3(0, 3.0, 6.0), Vector3(0, 1.3, -40), 62.0)
	await _wait(1.5)
	await _snap("npcs_taxi_urbano")
	_free_cam(taxi, Vector3(0.0, 2.2, -10.0), Vector3(6, 1.3, -40), 55.0)
	await _wait(1.0)
	await _snap("npcs_taxi_vereda")


func _shot_chars(_shot: String) -> void:
	_track_speaker()
	# 1. Terminal: Nash camina, corre y se detiene
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(4.0, 0.1, 6.0), 0.0)
	await _wait(0.6)
	Input.action_press("move_forward")
	await _wait(0.9)
	await _snap("chars_nash_camina")
	Input.action_press("run")
	await _wait(1.0)
	await _snap("chars_nash_corre")
	Input.action_release("run")
	Input.action_release("move_forward")
	await _wait(0.8)
	# Wilmer apoyado en su taxi (plano de diálogo) y hablando
	_place_player(level, Vector3(-33.5, 0.1, 40.0), 0.0)
	await _wait(0.8)
	DialogueManager.play_node("TERM_TAXI")
	await _until(func() -> bool: return _spoken == "WILMER", 12.0)
	await _wait(0.9)
	await _snap("chars_wilmer_apoyado")
	DialogueManager.stop_dialogue()
	# 2. Taxi: Wilmer al volante, visto por la ventanilla
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	var cam := Camera3D.new()
	cam.fov = 45.0
	taxi.add_child(cam)
	var car: Node3D = taxi.get_node("DriveTaxi")
	Input.action_press("move_forward")
	await _wait(1.2)
	cam.reparent(car, false)  # la cámara viaja con el auto y mira al conductor por la ventanilla izquierda
	cam.position = Vector3(-2.5, 1.45, 0.4)
	cam.look_at(car.global_position + car.global_transform.basis * Vector3(-0.42, 1.0, 0.0), Vector3.UP)
	cam.make_current()
	await _wait(0.2)
	await _snap("chars_wilmer_volante")
	Input.action_release("move_forward")
	taxi.queue_free()
	await get_tree().process_frame
	# 3. Paragsha: Lourdes en la garita
	level = await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0.0, 0.1, 12.0), 0.0)
	await _wait(0.6)
	DialogueManager.play_node("PAR_LOURDES")
	await _until(func() -> bool: return _spoken == "LOURDES", 12.0)
	await _wait(1.0)
	await _snap("chars_lourdes")
	DialogueManager.stop_dialogue()
	# 4. Sala: Lucía, Valdivia discutiendo, Lourdes y Nash
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_LUCIA")
	for who: Array in [["LUCIA", "chars_lucia"], ["VALDIVIA", "chars_valdivia_discute"], ["LUCIA", "chars_lucia_discute"], ["LOURDES", "chars_lourdes_sala"]]:
		await _until(func() -> bool: return _spoken == who[0], 40.0)
		await _wait(1.2)
		await _snap(who[1])
		await _until(func() -> bool: return _spoken != who[0], 40.0)
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_01")
	await _until(func() -> bool: return _spoken == "VALDIVIA", 12.0)
	await _wait(1.0)
	await _snap("chars_valdivia_telefono")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("END_VERDADERO")
	await _until(func() -> bool: return _spoken == "LUCIA", 12.0)
	await _wait(0.8)
	await _snap("chars_valdivia_apreton")
	DialogueManager.stop_dialogue()


## Rendimiento con ventana real (correr con --disable-vsync, SIN --fixed-fps): fps medio y mínimo, triángulos y llamadas de dibujo.
func _shot_perf(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-3.5, 0.1, 12.5), 0.0)
	await _measure("terminal (inicio)")
	_place_player(level, Vector3(-30.0, 0.1, 40.0), PI)
	await _measure("terminal (avenida con taxis, buses y combis)")
	var taxi := await _load_scene("res://scenes/Taxi.tscn")
	await _until(func() -> bool: return taxi.mode == taxi.Mode.DRIVE, 10.0)
	Input.action_press("move_forward")
	await _measure("taxi manejando (tráfico con modelos)")
	Input.action_release("move_forward")
	taxi.queue_free()
	await get_tree().process_frame
	level = await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	await _measure("sala (Valdivia, Lucía, Lourdes y Nash)")


func _measure(label: String) -> void:
	await _wait(1.5)
	var frames := 0
	var min_fps := 9999.0
	var total_fps := 0.0
	var elapsed := 0.0
	while elapsed < 5.0:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var fps := Engine.get_frames_per_second()
		frames += 1
		total_fps += fps
		min_fps = minf(min_fps, fps)
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("PERF %s: %.0f fps medio, %.0f mínimo, %d triángulos, %d llamadas de dibujo" % [label, total_fps / frames, min_fps, tris, calls])


## Los pies de Nash a ras de suelo (en reposo y caminando) en el patio del terminal y en el lobby, y los de Lourdes sentada.
func _shot_feet(_shot: String) -> void:
	var level := await _load_level("res://scenes/Terminal.tscn")
	_place_player(level, Vector3(-3.5, 0.0, 12.5), PI)
	var player: Node3D = level.get_node("Player")
	var cam := _free_cam(level, Vector3(-1.6, 0.12, 12.5), Vector3(-3.5, 0.12, 12.5), 40.0)
	await _wait(1.0)
	await _snap("feet_a_terminal_idle")
	player.model.locomote(true, false)
	player.scripted_motion = true
	await _wait(0.45)
	await _snap("feet_b_terminal_walk")
	player.model.locomote(true, true)
	await _wait(0.4)
	await _snap("feet_c_terminal_run")
	level.queue_free()
	await _wait(0.3)
	level = await _load_level("res://scenes/Paragsha.tscn")
	_place_player(level, Vector3(0.0, 0.1, 0.0), PI)
	player = level.get_node("Player")
	cam = _free_cam(level, Vector3(2.0, 0.12, 0.0), Vector3(0.0, 0.12, 0.0), 40.0)
	await _wait(1.0)
	await _snap("feet_d_lobby_idle")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	await _wait(0.5)
	cam = _free_cam(level, Vector3(3.9, 5.1, -29.4), Vector3(1.7, 4.9, -31.8), 38.0)
	await _wait(0.6)
	await _snap("feet_e_lourdes_sentada")
	cam = _free_cam(level, Vector3(-4.0, 5.0, -33.0), Vector3(-1.75, 4.8, -31.8), 36.0)
	await _wait(0.4)
	await _snap("feet_f_nash_sala")
	cam = _free_cam(level, Vector3(-0.3, 5.4, -33.2), Vector3(1.8, 5.0, -31.8), 34.0)
	await _wait(0.4)
	await _snap("feet_g_lourdes_de_frente")
	cam = _free_cam(level, Vector3(1.8, 5.1, -34.6), Vector3(1.8, 4.9, -31.8), 40.0)
	await _wait(0.4)
	await _snap("feet_h_lourdes_perfil")


## El plano del vidrio: Nash escribe la matriz (SALA_VISION), la cámara se toma su tiempo y recién después salen apuestas y opciones.
func _shot_glass(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	DialogueManager.stop_dialogue()
	level._lucia_present()
	await _wait(0.5)
	DialogueManager.play_node("SALA_VISION")
	await _wait(3.2)
	await _snap("glass_a_escribe")
	await _wait(3.0)
	await _snap("glass_b_poda")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_D1")
	await _wait(1.5)
	await _snap("glass_c_linger")
	await _wait(2.9)
	await _snap("glass_d_apuestas")
	await _wait(3.0)
	await _snap("glass_e_opciones")


## El tajo apagado y encendido, visto desde la plaza sur con una cámara libre.
func _shot_tajo(_shot: String) -> void:
	var level := await _load_level("res://scenes/Paragsha.tscn")
	var cam := _free_cam(level, Vector3(0, 3.0, 40.0), Vector3(0, 24.0, -110.0), 60.0)
	await _wait(0.8)
	await _snap("tajo_a_apagado")
	level.get_node("TajoLights").ignite(0.5)
	await _wait(1.5)
	await _snap("tajo_b_encendido")
	level.get_node("WorldEnvironment").environment.fog_density = 0.006
	await _wait(0.4)
	await _snap("tajo_c_sin_niebla")
	cam.global_position = Vector3(-0.5, 1.5, 26.0)
	cam.look_at(Vector3(0.0, 18.6, -30.0), Vector3.UP)
	cam.fov = 54.0
	level.get_node("WorldEnvironment").environment.fog_density = 0.004
	await _wait(0.4)
	await _snap("tajo_d_camara_plaza")
	print("filas encendidas: ", level.get_node("TajoLights").lit_rows())
