extends Node
## La sala usa las ramas _TARDE (SALA_01_TARDE, SALA_LUCIA_TARDE) solo si Nash llegó tarde (flag LlegoTarde); son del mismo tamaño
## de puesta en escena que las normales (anims y pausas) y la cadena de la sala las encadena igual.
## Ejecutar:  Godot --headless --path . res://tests/TestSalaLate.tscn
## Código de salida: 0 = PASS, 1 = FAIL.


func _ready() -> void:
	var level: Node = (load("res://scripts/paragsha_level.gd") as GDScript).new()
	ConsequenceManager.reset()
	for base in ["SALA_01", "SALA_LUCIA"]:
		if level._sala_node(base) != base:
			return _fail("sin LlegoTarde la sala debía usar %s" % base)
	ConsequenceManager.flags["LlegoTarde"] = true
	for base in ["SALA_01", "SALA_LUCIA"]:
		if level._sala_node(base) != base + "_TARDE":
			return _fail("con LlegoTarde la sala debía usar %s_TARDE" % base)
		var normal: Array = DialogueManager.nodes[base]["lines"]
		var late: Array = DialogueManager.nodes[base + "_TARDE"]["lines"]
		var normal_speakers := normal.filter(func(l: Dictionary) -> bool: return l["id"] != "SALA_LUCIA_03B").map(func(l: Dictionary) -> String: return l["speaker"])
		var late_speakers := late.map(func(l: Dictionary) -> String: return l["speaker"])
		if normal_speakers != late_speakers:
			return _fail("%s_TARDE debía tener los mismos hablantes en el mismo orden (%s / %s)" % [base, normal_speakers, late_speakers])
		for l: Dictionary in late:
			if str(l["id"]).begins_with("SALA_LUCIA_TARDE_02") and l.get("anim", "") != "argue":
				return _fail("SALA_LUCIA_TARDE_02 debía llevar anim=argue")
		for key in ["cinematic"]:
			if DialogueManager.nodes[base].get(key) != DialogueManager.nodes[base + "_TARDE"].get(key):
				return _fail("%s_TARDE debía tener '%s' como %s" % [base, key, base])
	for late_id in ["SALA_01_TARDE", "SALA_LUCIA_TARDE"]:
		if not level.SALA_CHAIN.has(late_id):
			return _fail("la cadena de la sala debía incluir %s" % late_id)
	ConsequenceManager.reset()
	level.free()
	print("PASS  sala tarde: SALA_01_TARDE y SALA_LUCIA_TARDE solo con LlegoTarde, mismos hablantes y puesta en escena, encadenadas")
	get_tree().quit(0)


func _fail(msg: String) -> void:
	push_error("FAIL  " + msg)
	print("FAIL  " + msg)
	get_tree().quit(1)
