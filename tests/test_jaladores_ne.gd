extends Node
## Los cobradores del noreste: al acercarse Nash (una sola vez) comenta que cuando todos venden lo mismo se compite por marca; el cartel explica la competencia monopolística.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestJaladoresNE.tscn

const NODE_ID := "TERM_JALADORES_NE"

var _started := 0


func _ready() -> void:
	var terminal: Node = (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	add_child(terminal)
	await get_tree().process_frame
	DialogueManager.stop_dialogue()
	GameFlow.cinematic_lock = false
	DialogueManager.node_started.connect(func(id: String) -> void: _started += 1 if id == NODE_ID else 0)
	var line: Dictionary = DialogueManager.nodes[NODE_ID]["lines"][0]
	for needle in ["Mismo viaje", "marca"]:
		if not (needle in str(line["text"])):
			return _fail("la línea de Nash debía mencionar '%s'" % needle)
	if "monopolística" in str(line["text"]):
		return _fail("la definición va como texto extra bajo el subtítulo, no en la línea hablada")
	var node: Dictionary = DialogueManager.nodes[NODE_ID]
	for needle in ["Competencia monopolística", "diferenciarse", "el grito"]:
		if not (needle in str(node.get("info", ""))):
			return _fail("el texto extra debía mencionar '%s'" % needle)
	if line["speaker"] != "NASH":
		return _fail("la línea debía ser de Nash")
	var trigger: Area3D = terminal.get_node("TriggerJaladoresNE")
	var player: CharacterBody3D = terminal.get_node("Player")
	await get_tree().create_timer(0.3).timeout
	if _started != 0:
		return _fail("el comentario sonó sin que Nash se acercara")
	player.global_position = trigger.global_position
	for i in 40:
		await get_tree().physics_frame
		if _started > 0:
			break
	if _started != 1:
		return _fail("al acercarse a los cobradores del noreste debía sonar %s (sonó %d veces)" % [NODE_ID, _started])
	# el subtítulo muestra la línea y, debajo, el texto extra con su rótulo, sin "EN SIMPLE"
	var subtitles: Node = GameFlow.get_node("Subtitles")
	var extra: Label = subtitles.get_node("%TranslationLabel")
	var tag: Label = subtitles.get_node("%SubtitleBox/TextBox/TranslationRow/TranslationTag")
	await get_tree().create_timer(0.3).timeout
	if not extra.is_visible_in_tree() or not ("Competencia monopolística" in extra.text) or tag.text != "MÁS INFO:":
		return _fail("el texto extra no se vio bajo el subtítulo ('%s' / '%s')" % [tag.text, extra.text])
	await get_tree().create_timer(2.0).timeout
	player.global_position = trigger.global_position + Vector3(0, 0, 30)
	await get_tree().create_timer(0.3).timeout
	player.global_position = trigger.global_position
	await get_tree().create_timer(1.0).timeout
	if _started != 1:
		return _fail("el comentario debía sonar una sola vez (%d)" % _started)
	print("PASS  cobradores del noreste: Nash comenta la competencia monopolística al acercarse, una sola vez")
	get_tree().quit(0)


func _fail(message: String) -> void:
	push_error("FAIL  " + message)
	print("FAIL  " + message)
	get_tree().quit(1)
