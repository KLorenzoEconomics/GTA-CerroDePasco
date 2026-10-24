extends Node
## Cámara cinematográfica de los diálogos y Wilmer fuera del auto:
##  * Wilmer espera apoyado en su taxi, afuera, y su cara mira al terminal (norte);
##  * en cada línea la cámara hace un plano cerrado sobre quien habla (Nash, Wilmer, los jaladores...), mirándole la cara, y al
##    terminar el diálogo vuelve a la cámara del juego; mientras dura el plano el jugador queda quieto;
##  * un pensamiento de Wilmer NO mueve la boca (sí cuando habla); quien no está en escena (locutor) o un nodo con "focus": false
##    no mueven la cámara.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestDialogueCamera.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _terminal: Node
var _player: CharacterBody3D
var _sim_time := 0.0
var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	DialogueManager.voice_enabled = false
	_terminal = (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	add_child(_terminal)
	await get_tree().process_frame
	await get_tree().process_frame
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	GameFlow.set_hud_visible(true)
	_player = _terminal.get_node("Player")
	var game_cam: Camera3D = _player.get_node("CameraYaw/CameraPitch/Arm/Camera3D")
	game_cam.make_current()

	# 1. Wilmer: afuera, apoyado en su taxi (inclinado hacia el auto), con gorro, y su cara mira al terminal (norte)
	var wilmer: Node3D = _terminal.get_node("Wilmer")
	var taxi_body: Node3D = _terminal.get_node("TaxiBody")
	var lean: Node3D = wilmer.get_node("Lean")
	if absf(wilmer.global_position.x - taxi_body.global_position.x) > 2.2 or absf(wilmer.global_position.z - taxi_body.global_position.z) > 2.0:
		return _fail("Wilmer debía estar junto a su taxi (a %s)" % [wilmer.global_position - taxi_body.global_position])
	if lean.rotation_degrees.x < 5.0:
		return _fail("Wilmer debía estar apoyado en el auto (inclinado %.1f°)" % lean.rotation_degrees.x)
	if wilmer.get_node_or_null("Lean/Model") == null or wilmer.get_node_or_null("SpeakerActor") == null:
		return _fail("Wilmer debía llevar su gorro de lana y ser un hablante")
	var wilmer_actor: Node = wilmer.get_node("SpeakerActor")
	if wilmer_actor.front_direction().z > -0.5:  # está en la avenida, al sur del patio: el terminal queda al norte (-Z)
		return _fail("la cara de Wilmer debía mirar hacia el terminal (-Z), mira %s" % [wilmer_actor.front_direction()])
	var nash_actor: Node = _player.get_node("SpeakerActor")
	if wilmer_actor.get("speaker_id") != "WILMER" or nash_actor.get("speaker_id") != "NASH":
		return _fail("Wilmer y Nash debían ser hablantes WILMER y NASH")
	if _terminal.find_child("TaxiDriverInside", true, false) != null:
		return _fail("Wilmer no debía estar dentro del auto antes de que Nash suba")

	# 2. Plano sobre Nash al hablar (TERM_TAXI_01); el jugador queda quieto
	_player.global_position = Vector3(-30.5, 0.1, 44.2)
	await get_tree().physics_frame
	DialogueManager.play_node("TERM_TAXI")
	await _wait(1.2)
	if not DialogueCamera.active or DialogueCamera.current_speaker != "NASH":
		return _fail("al hablar Nash debía haber un plano sobre él (activo %s, hablante '%s')" % [DialogueCamera.active, DialogueCamera.current_speaker])
	var shot_cam := get_viewport().get_camera_3d()
	if shot_cam == game_cam or shot_cam.get_parent() != DialogueCamera:
		return _fail("la cámara activa debía ser la del plano de diálogo")
	var err := _framing_error(shot_cam, nash_actor)
	if err != "":
		return _fail("plano sobre Nash: " + err)
	if not GameFlow.is_player_locked():
		return _fail("mientras dura el plano el jugador debía quedar quieto")
	var nash_mouth: float = nash_actor.mouth_scale()
	if nash_mouth <= 0.0:
		return _fail("Nash debía tener boca (la arma el actor sobre su cabeza)")

	# 3. Pensamiento de Wilmer: plano sobre Wilmer, boca QUIETA todo el tiempo
	DialogueManager.skip_line()
	await _wait(0.9)
	if DialogueCamera.current_speaker != "WILMER":
		return _fail("en su pensamiento el plano debía pasar a Wilmer (hablante '%s')" % DialogueCamera.current_speaker)
	err = _framing_error(get_viewport().get_camera_3d(), wilmer_actor)
	if err != "":
		return _fail("plano sobre Wilmer: " + err)
	var thought_max := 0.0
	for i in 40:
		await get_tree().process_frame
		thought_max = maxf(thought_max, wilmer_actor.mouth_scale())
	if wilmer_actor.speaking or thought_max > 0.55:
		return _fail("un pensamiento no debía mover la boca (escala máx. %.2f, hablando %s)" % [thought_max, wilmer_actor.speaking])

	# 4. Habla de Wilmer (TERM_TAXI_03): la boca se mueve; Nash calla
	DialogueManager.skip_line()
	await _wait(0.3)
	var talk_max := 0.0
	var talk_min := 99.0
	for i in 40:
		await get_tree().process_frame
		var scale: float = wilmer_actor.mouth_scale()
		talk_max = maxf(talk_max, scale)
		talk_min = minf(talk_min, scale)
	var wilmer_model: CharacterModel = wilmer_actor.model()
	if wilmer_model != null:
		# Wilmer es un modelo de Meshy/Mixamo: al hablar hace su animación de hablar (la de "talk"), en reposo la de idle
		if not wilmer_actor.speaking:
			return _fail("al hablar Wilmer debía estar diciendo su línea")
		if wilmer_model.player.get_animation(wilmer_model.current()) != wilmer_model.player.get_animation(wilmer_model.talk_anim):
			return _fail("al hablar Wilmer debía hacer su animación de hablar (hace %s)" % wilmer_model.current())
	elif not wilmer_actor.speaking or talk_max - talk_min < 0.8:
		return _fail("al hablar Wilmer debía mover la boca (de %.2f a %.2f)" % [talk_min, talk_max])
	if nash_actor.speaking:
		return _fail("mientras habla Wilmer, Nash no mueve la boca")
	if DialogueCamera.shots < 3:
		return _fail("debía haber un plano nuevo por cada cambio de hablante (%d)" % DialogueCamera.shots)

	# 5. Al terminar, vuelve la cámara del juego y el jugador se mueve
	DialogueManager.stop_dialogue()
	await get_tree().process_frame
	if DialogueCamera.active or GameFlow.focus_lock or get_viewport().get_camera_3d() != game_cam:
		return _fail("al terminar el diálogo debía volver la cámara del juego y soltarse al jugador")
	if GameFlow.is_player_locked():
		return _fail("después del diálogo el jugador debía poder moverse")
	if wilmer_actor.mouth_scale() > 0.55:
		return _fail("al terminar el diálogo la boca debía cerrarse")

	# 6. Sin plano: locutor (no está en escena), nodo con "focus": false, y llamadas
	var shots_before := DialogueCamera.shots
	DialogueManager.play_node("INTRO_01")  # LOCUTOR
	await _wait(0.5)
	if DialogueCamera.active or DialogueCamera.shots != shots_before:
		return _fail("el locutor no está en escena: no debía haber plano")
	DialogueManager.stop_dialogue()
	DialogueManager.nodes["ZZ_NOFOCUS"] = {"focus": false, "lines": [{"id": "ZZ_NF_01", "speaker": "ANTICUCHERA", "text": "Anticuchos calientes."}]}
	DialogueManager.play_node("ZZ_NOFOCUS")
	await _wait(0.5)
	if DialogueCamera.active or DialogueCamera.shots != shots_before:
		return _fail("un nodo con focus:false no debía mover la cámara")
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("TERM_ANTICUCHERA")
	await _wait(1.0)
	if DialogueCamera.current_speaker != "ANTICUCHERA":
		return _fail("la anticuchera hablando debía tener su plano (hablante '%s')" % DialogueCamera.current_speaker)
	DialogueManager.stop_dialogue()
	await get_tree().process_frame

	# 7. La Visión de los jaladores: un plano por cada jalador; la línea final de Nash corre sola (sin plano)
	DialogueManager.play_node("TERM_JALADORES")
	var seen: Array[String] = []
	var waited := 0.0
	while DialogueManager.current_node_id == "TERM_JALADORES" and waited < 30.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if DialogueCamera.current_speaker != "" and not seen.has(DialogueCamera.current_speaker):
			seen.append(DialogueCamera.current_speaker)
	for who in ["JALADOR_1", "JALADOR_2", "JALADOR_3"]:
		if not seen.has(who):
			return _fail("en TERM_JALADORES debía haber un plano de %s (vistos %s)" % [who, seen])
	if seen.has("NASH"):
		return _fail("la línea de Nash tras los jaladores debía correr sola, sin plano sobre él (vistos %s)" % [seen])

	print("PASS  cámara de diálogos: Wilmer apoyado en su taxi, plano cerrado sobre quien habla (%d planos), boca quieta en el pensamiento, vuelta a la cámara del juego" % DialogueCamera.shots)
	_done = true
	get_tree().quit(0)


## Cuánto ve la cámara a la cara del hablante: cerca, de frente (del lado al que mira) y apuntándole.
func _framing_error(cam: Camera3D, actor: Node) -> String:
	var head: Vector3 = actor.focus_point()
	var distance := cam.global_position.distance_to(head)
	if distance > 3.4 or distance < 0.8:
		return "la cámara está a %.1f m de la cara (esperado 1-3.4 m)" % distance
	var to_head := (head - cam.global_position).normalized()
	var aim := (-cam.global_transform.basis.z).dot(to_head)
	if aim < 0.985:
		return "la cámara no apunta a la cara (coseno %.3f)" % aim
	var side: Vector3 = (cam.global_position - head)
	side.y = 0.0
	if side.normalized().dot(actor.front_direction()) < 0.4:
		return "la cámara debía quedar del lado de la cara del personaje"
	return ""


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 150.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  cámara de diálogos: ", reason)
	get_tree().quit(1)
