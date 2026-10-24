extends Node
## Voces ambientales de los cobradores (noroeste, noreste y la anticuchera): de cerca llaman a los pasajeros con su voz, al alejarse el volumen baja
## poco a poco hasta apagarse, y mientras habla un diálogo se oyen más bajito.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestAmbientCallers.tscn

func _ready() -> void:
	var terminal: Node = (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	add_child(terminal)
	await get_tree().process_frame
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	var player: Node3D = terminal.get_node("Player")
	(terminal.get_node("TriggerJaladoresNE") as Area3D).monitoring = false  # ni el comentario de Nash en el noreste
	(terminal.get_node("TriggerJaladores") as Area3D).monitoring = false  # acercarse al grupo noroeste no debe disparar TERM_JALADORES
	var groups := {"JaladoresChase": ["Jalador1", "Jalador2", "Jalador3"], "JaladoresChaseNE": ["JaladorNE1", "JaladorNE2", "JaladorNE3"],
			"JaladoresChaseAnticuchera": ["Anticuchera"]}
	for group: String in groups:
		var chase: Node = terminal.get_node(group)
		var members: Array = groups[group]
		var first: Node3D = terminal.get_node(members[mini(1, members.size() - 1)])
		if (chase.get("call_lines") as PackedStringArray).size() != members.size():
			return _fail("%s no tiene una voz por personaje" % group)
		# cerca: alguno llama con voz y el volumen es pleno
		player.global_position = first.global_position + Vector3(0, 0, 4)
		var near_db := -INF
		var playing := 0
		for i in 900:  # hasta 15 s: cada cobrador espera entre 0.5 y 6 s antes de su primera llamada
			await get_tree().process_frame
			for name: String in groups[group]:
				var voice := _voice_of(terminal.get_node(name))
				if voice != null and voice.playing:
					playing += 1
					near_db = maxf(near_db, voice.volume_db)
			if playing > 0:
				break
		if playing == 0:
			return _fail("%s: de cerca ningún cobrador llamó con voz" % group)
		if near_db < -6.0:
			return _fail("%s: de cerca la voz debía oírse fuerte (%.1f dB)" % [group, near_db])
		# a media distancia: más baja, pero todavía suena
		player.global_position = first.global_position + Vector3(0, 0, 20)
		await get_tree().process_frame
		await get_tree().process_frame
		var mid_db := _loudest(terminal, groups[group])
		if mid_db >= near_db - 6.0 and mid_db > -INF:
			return _fail("%s: a 20 m la voz debía ser mucho más baja (cerca %.1f dB, 20 m %.1f dB)" % [group, near_db, mid_db])
		# lejos: se apaga
		player.global_position = first.global_position + Vector3(0, 0, 45)
		for i in 5:
			await get_tree().process_frame
		for name: String in groups[group]:
			var voice := _voice_of(terminal.get_node(name))
			if voice != null and voice.playing:
				return _fail("%s: a 45 m el cobrador seguía sonando" % name)
	for node in terminal.find_children("*", "AudioStreamPlayer3D", true, false):  # suelta las voces para que no queden recursos vivos al cerrar
		(node as AudioStreamPlayer3D).stop()
		(node as AudioStreamPlayer3D).stream = null
	terminal.queue_free()
	await get_tree().process_frame
	DialogueManager._voice.stream = null
	print("PASS  voces ambientales de los cobradores (noroeste, noreste y la anticuchera): fuertes de cerca, se apagan con la distancia")
	get_tree().quit(0)


func _voice_of(body: Node) -> AudioStreamPlayer3D:
	for child in body.get_children():
		if child is AudioStreamPlayer3D:
			return child
	return null


func _loudest(terminal: Node, names: Array) -> float:
	var best := -INF
	for name: String in names:
		var voice := _voice_of(terminal.get_node(name))
		if voice != null and voice.playing:
			best = maxf(best, voice.volume_db)
	return best


func _fail(message: String) -> void:
	push_error("FAIL  " + message)
	print("FAIL  " + message)
	get_tree().quit(1)
