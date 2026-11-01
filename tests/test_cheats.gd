extends Node
## Códigos secretos (Cheats): se escriben con eventos de teclado sueltos; un vehículo cambia el taxi y pone a Nash al volante (sin
## Wilmer, con medidas de choque propias y pensamientos de Nash en vez de las frases de Wilmer); WILMERVUELVE lo deja como era; la
## llamada de Lucía (CAFECONLUCIA) solo vale tras el mejor acuerdo, al salir de la reunión, y una sola vez.
## Ejecutar:  Godot --headless --path . res://tests/TestCheats.tscn -- --no-voice      Código de salida: 0 = PASS, 1 = FAIL.


func _ready() -> void:
	await get_tree().process_frame
	Cheats.reset()
	# 0. En el menú y en la intro los códigos no valen
	GameFlow.state = GameFlow.State.INTRO
	_type("CAMIONAZO")
	if Cheats.vehicle != "":
		return _fail("en el menú o la intro los códigos no debían activarse")
	GameFlow.state = GameFlow.State.TERMINAL
	# 1. Escribir un código letra por letra (con basura antes): se activa al completarlo
	_type("xxCAMION")
	if Cheats.vehicle != "":
		return _fail("un código incompleto no debía activar nada")
	_type("AZO")
	if Cheats.vehicle != "bus" or not Cheats.nash_drives():
		return _fail("CAMIONAZO debía elegir el bus (vehículo '%s')" % Cheats.vehicle)
	_type("wilmervuelve")  # minúsculas también valen
	if Cheats.nash_drives():
		return _fail("WILMERVUELVE debía devolver el viaje normal")
	for pair: Array in [["TOYOTITA", "toyota"], ["CARRONEGRO", "negro"], ["WILMERMOVIL", "wilmer"], ["COMBIASESINA", "combi"]]:
		_type(pair[0])
		if Cheats.vehicle != pair[1]:
			return _fail("%s debía elegir '%s' (eligió '%s')" % [pair[0], pair[1], Cheats.vehicle])

	# 2. En el taxi: maneja Nash, sin Wilmer, con el modelo y las medidas del vehículo; las frases son suyas
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	_type("CAMIONAZO")
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(taxi)
	await get_tree().process_frame
	await get_tree().process_frame
	var car: Node3D = taxi.get_node("DriveTaxi")
	var visual := car.get_node("Visual")
	if visual.get_node_or_null("CheatModel") == null or (visual.get_node("TaxiModel") as Node3D).visible:
		return _fail("con CAMIONAZO el taxi debía cambiarse por el bus")
	if (visual.get_node("Driver") as Node3D).visible:
		return _fail("con un código Wilmer no va en el auto: maneja Nash")
	if absf(float(car.get("half_length")) - 5.3) > 0.01:
		return _fail("el bus debía chocar con su largo (medio largo %.2f)" % float(car.get("half_length")))
	if taxi.call("_cheat_line", "TAXI_TRAFICO_1") != "NASH_MANEJA_TRAFICO_1" or taxi.call("_cheat_line", "TAXI_FRENO") != "NASH_MANEJA_FRENO":
		return _fail("las quejas de Wilmer debían ser pensamientos de Nash")
	# escrito manejando, el vehículo cambia en el acto
	_type("COMBIASESINA")
	await get_tree().process_frame
	if absf(float(car.get("half_length")) - 2.4) > 0.01:
		return _fail("un código escrito durante el viaje debía cambiar el vehículo al instante")
	_type("WILMERVUELVE")
	await get_tree().process_frame
	if not (visual.get_node("TaxiModel") as Node3D).visible or not (visual.get_node("Driver") as Node3D).visible:
		return _fail("WILMERVUELVE debía devolver el taxi con Wilmer al volante")
	if taxi.call("_cheat_line", "TAXI_FRENO") != "TAXI_FRENO":
		return _fail("con Wilmer de vuelta, las frases debían ser las suyas")
	DialogueManager.stop_dialogue()
	taxi.queue_free()
	await get_tree().process_frame

	# 3. La llamada de Lucía: se desbloquea terminando el juego con el mejor final; ya desbloqueada vale en la partida siguiente
	Cheats.cafe_unlocked = false
	_type("CAFECONLUCIA")
	if Cheats.cafe_armed or DialogueManager.current_node_id == Cheats.CALL_NODE:
		return _fail("sin haber terminado el juego con el mejor final CAFECONLUCIA debía decir TODAVÍA NO")
	Cheats.cafe_unlocked = true
	GameFlow.state = GameFlow.State.TERMINAL
	ConsequenceManager.ending = ""
	_type("CAFECONLUCIA")
	if DialogueManager.current_node_id == Cheats.CALL_NODE or not Cheats.cafe_armed:
		return _fail("antes del final la llamada debía quedar preparada, sin sonar")
	GameFlow.state = GameFlow.State.ENDING
	ConsequenceManager.ending = "END_VERDADERO"
	Cheats.on_ending_outside()  # sale al paseo libre tras el mejor acuerdo: la llamada preparada suena
	if DialogueManager.current_node_id != Cheats.CALL_NODE:
		return _fail("tras el mejor acuerdo, la llamada preparada con CAFECONLUCIA debía sonar")
	await get_tree().process_frame
	if not ConsequenceManager.has_flag("LlamadaLucia"):
		return _fail("la llamada debía quedar registrada (una sola vez)")
	DialogueManager.stop_dialogue()
	if Cheats.call_available() or Cheats.cafe_armed:
		return _fail("la llamada de Lucía no debía repetirse")
	# escrita ya en el paseo libre, con el código desbloqueado, suena en el acto
	ConsequenceManager.flags.erase("LlamadaLucia")
	_type("CAFECONLUCIA")
	if DialogueManager.current_node_id != Cheats.CALL_NODE:
		return _fail("desbloqueado, escrito tras el mejor acuerdo debía sonar en el acto")
	DialogueManager.stop_dialogue()
	# escrito afuera con otra charla en curso: queda preparado y la llamada suena apenas termina (no se pierde)
	ConsequenceManager.flags.erase("LlamadaLucia")
	DialogueManager.play_node("END_VERDADERO_ADIOS")
	_type("CAFECONLUCIA")
	if not Cheats.cafe_armed or DialogueManager.current_node_id == Cheats.CALL_NODE:
		return _fail("con otra charla en curso la llamada debía quedar preparada, sin cortarla")
	DialogueManager.stop_dialogue()
	await get_tree().process_frame
	await get_tree().process_frame
	if DialogueManager.current_node_id != Cheats.CALL_NODE or Cheats.cafe_armed:
		return _fail("terminada la charla, la llamada preparada debía sonar sola (nodo '%s', armado %s, disponible %s, estado %d, final '%s', suena %s)" % [DialogueManager.current_node_id, Cheats.cafe_armed, Cheats.call_available(), GameFlow.state, ConsequenceManager.ending, DialogueManager.is_playing()])
	DialogueManager.stop_dialogue()

	# 4. Juego nuevo: los códigos se olvidan
	Cheats.reset()
	if Cheats.nash_drives():
		return _fail("un juego nuevo debía empezar sin códigos")
	print("PASS  códigos secretos: se escriben letra por letra (mayúsculas o minúsculas), 5 vehículos con Nash al volante (modelo, medidas y pensamientos propios), cambio en pleno viaje, WILMERVUELVE, llamada de Lucía solo tras el mejor acuerdo y una vez")
	get_tree().quit(0)


func _type(text: String) -> void:
	for ch in text:
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.unicode = ch.unicode_at(0)
		ev.keycode = OS.find_keycode_from_string(ch.to_upper())
		Cheats._input(ev)


func _fail(message: String) -> void:
	push_error("FAIL  " + message)
	print("FAIL  " + message)
	get_tree().quit(1)
