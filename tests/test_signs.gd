extends Node
## Los carteles hechos a mano de la protesta (en la garita y bajo el ventanal): cinco textos distintos, cartón con letra
## irregular y borde roto, unos secos y otros mojados, sostenidos en alto por unos pocos mineros (no por todos).
## Ejecutar:  Godot --headless --path . res://tests/TestSigns.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const ProtestSigns := preload("res://scripts/protest_signs.gd")
const EXPECTED_TEXTS := ["8 % O PARAMOS", "SIN MINEROS NO HAY MINA", "NUESTROS PULMONES NO SON GRATIS", "RESPETO AL MINERO",
	"¡JUSTICIA SALARIAL!"]


func _ready() -> void:
	# --- Los textos vienen del JSON
	var designs := ProtestSigns.designs()
	var texts: Array = []
	var ids := {}
	for design: Dictionary in designs:
		texts.append(design["text"])
		ids[design["id"]] = true
	if texts != EXPECTED_TEXTS or ids.size() != EXPECTED_TEXTS.size():
		return _fail("los carteles debían ser %s (son %s)" % [EXPECTED_TEXTS, texts])

	# --- Las texturas: cartón con borde roto, tinta, y la versión mojada más oscura
	for design: Dictionary in designs:
		var dry_luma := 0.0
		for wet in [false, true]:
			var path := ProtestSigns.texture_path(design["id"], wet)
			if not ResourceLoader.exists(path):
				return _fail("falta la textura %s (corre Tools/make_signs.py y luego Godot --headless --path . --import)" % path)
			var image := (load(path) as Texture2D).get_image()
			if image.get_size() != Vector2i(512, 384):
				return _fail("%s debía medir 512x384" % path)
			var stats := _stats(image)
			if stats["transparent"] < 0.01 or stats["transparent"] > 0.25:
				return _fail("%s: el borde roto debía dejar entre 1 y 25 %% transparente (%.1f %%)" % [path, stats["transparent"] * 100.0])
			if stats["ink"] < 0.02 or stats["ink"] > 0.6:  # letras grandes y gruesas: cubren buena parte del cartón
				return _fail("%s: debía tener letras de plumón (%.1f %% de tinta)" % [path, stats["ink"] * 100.0])
			if wet:
				if stats["luma"] > dry_luma * 0.88:
					return _fail("%s debía verse más oscuro que el seco (%.2f contra %.2f)" % [path, stats["luma"], dry_luma])
			else:
				dry_luma = stats["luma"]
	var cache := {}
	var dry_sign := ProtestSigns.make_sign(designs[0], false, cache)
	var wet_sign := ProtestSigns.make_sign(designs[0], true, cache)
	var dry_m := dry_sign.get_node("Front").material_override as StandardMaterial3D
	var wet_m := wet_sign.get_node("Front").material_override as StandardMaterial3D
	dry_sign.free()
	wet_sign.free()
	if wet_m.roughness >= dry_m.roughness or wet_m.albedo_texture == dry_m.albedo_texture:
		return _fail("el cartel mojado debía brillar más y tener su propia textura")

	# --- En la escena: carteles en la garita y bajo el ventanal
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(level)
	await get_tree().process_frame
	DialogueManager.stop_dialogue()
	var protest: Node = level.get_node("Protest/ProtestCrowd")
	if level.get_node_or_null("Exterior/MazeRow0_0") == null:
		return _fail("la entrada debía llevar el laberinto de mineros con carteles")
	for crowd: Node in [protest]:
		var problem := _check_crowd(crowd, crowd.count, designs)
		if problem != "":
			return _fail("%s: %s" % [crowd.name, problem])

	# los de la protesta se mueven (más fuerte durante las decisiones)
	protest.set_intensity(1.0, 0.1)
	await get_tree().create_timer(0.5).timeout
	var before: Vector3 = protest.signs[0]["node"].global_position
	await get_tree().create_timer(0.4).timeout
	var moved: float = (protest.signs[0]["node"].global_position - before).length()
	if moved < 0.03:
		return _fail("los carteles de la protesta debían moverse con los mineros (%.3f m)" % moved)

	print("PASS  carteles: 5 textos, cartón roto con letra irregular, secos y mojados; %d bajo el ventanal (el exterior ya no lleva mineros) (no todos los llevan)" % [
		protest.signs.size()])
	get_tree().quit(0)


## Revisa una multitud: pocos carteles, todos los diseños, secos y mojados, en alto y cada uno con su minero.
func _check_crowd(crowd: Node, count: int, designs: Array) -> String:
	var signs: Array = crowd.signs
	if signs.size() < maxi(int(count * 0.08), designs.size()) or signs.size() > int(count * 0.3):
		return "debían llevar cartel entre el 8 y el 30 %% de los mineros (%d de %d)" % [signs.size(), count]
	var holders := {}
	var seen := {}
	var wet := 0
	for entry: Dictionary in signs:
		if holders.has(entry["holder"]):
			return "un minero llevaba dos carteles"
		holders[entry["holder"]] = true
		seen[entry["id"]] = true
		wet += 1 if entry["wet"] else 0
		var node: Node3D = entry["node"]
		for part in ["Front", "Back", "Stick"]:
			if node.get_node_or_null(part) == null:
				return "al cartel le falta %s" % part
		var board: Node3D = node.get_node("Front")
		if board.global_position.y < 2.4:
			return "el cartón debía ir en alto, sobre las cabezas (y = %.2f)" % board.global_position.y
	if seen.size() != designs.size():
		return "salieron %d de los %d carteles distintos" % [seen.size(), designs.size()]
	if wet < 1 or wet == signs.size():
		return "debía haber carteles secos y mojados (%d mojados de %d)" % [wet, signs.size()]
	return ""


## Fracción transparente, fracción de tinta (píxeles muy distintos del color medio del cartón) y luminosidad media de
## los píxeles opacos.
func _stats(image: Image) -> Dictionary:
	var total := 0
	var clear := 0
	var opaque: Array[Color] = []
	var mean := Color(0, 0, 0, 1)
	for y in range(0, image.get_height(), 2):
		for x in range(0, image.get_width(), 2):
			var c := image.get_pixel(x, y)
			total += 1
			if c.a < 0.3:
				clear += 1
				continue
			opaque.append(c)
			mean += Color(c.r, c.g, c.b, 0.0)
	var n := maxi(opaque.size(), 1)
	mean = Color(mean.r / n, mean.g / n, mean.b / n, 1.0)
	var ink := 0
	var luma := 0.0
	for c in opaque:
		luma += c.r * 0.299 + c.g * 0.587 + c.b * 0.114
		if Vector3(c.r - mean.r, c.g - mean.g, c.b - mean.b).length() > 0.28:
			ink += 1
	return {"transparent": float(clear) / total, "ink": float(ink) / n, "luma": luma / n}


func _fail(reason: String) -> void:
	print("FAIL  carteles: ", reason)
	get_tree().quit(1)
