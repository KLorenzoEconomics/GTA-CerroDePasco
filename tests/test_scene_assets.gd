extends Node
## Texturas placeholder en el terminal (afiche de Lucía en la pared, portada con su foto en el quiosco),
## retratos de cada hablante y relleno de MultiMesh en tiempo de ejecución (calzada del taxi, multitud de Paragsha).
## Ejecutar:  Godot --headless --path . res://tests/TestSceneAssets.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const RouteDressing := preload("res://scripts/route_dressing.gd")
const CrowdFill := preload("res://scripts/crowd_fill.gd")


func _ready() -> void:
	# --- Terminal: afiche y portada con textura
	var terminal: Node = (load("res://scenes/Terminal.tscn") as PackedScene).instantiate()
	add_child(terminal)
	for quad_name in ["PosterLucia", "KioskCover"]:
		var quad := terminal.get_node_or_null(quad_name) as MeshInstance3D
		if quad == null:
			return _fail("el terminal no tiene %s" % quad_name)
		var material := quad.material_override as StandardMaterial3D
		if material == null or material.albedo_texture == null:
			return _fail("%s no tiene textura" % quad_name)
	if terminal.get_node_or_null("PosterWall") == null:
		return _fail("falta la pared del afiche")
	# El afiche va sobre el muro oeste del patio: delante de la pared, hacia +X (donde está el patio)
	var poster_x: float = terminal.get_node("PosterLucia").position.x
	var wall_x: float = terminal.get_node("PosterWall").position.x
	if poster_x <= wall_x:
		return _fail("el afiche debe ir delante de la pared (hacia +X, el lado del patio)")
	var quiosco: Dictionary = DialogueManager.nodes["TERM_QUIOSCO"]
	if str(quiosco["zoom"]["texture"]) != "res://assets/newspapers/FRONT_KIOSCO.png":
		return _fail("el quiosco debe ampliar la portada FRONT_KIOSCO.png")
	terminal.queue_free()

	# --- Todas las imágenes referenciadas por el JSON existen
	for node_id: String in DialogueManager.nodes:
		var zoom: Dictionary = DialogueManager.nodes[node_id].get("zoom", {})
		if not zoom.is_empty() and not ResourceLoader.exists(str(zoom["texture"])):
			return _fail("%s apunta a una textura inexistente: %s" % [node_id, zoom["texture"]])

	# --- Calle del taxi: rieles y rayas siguen el spline (la calzada, las laderas y las casas las genera route_scenery.gd)
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	var curve: Curve3D = taxi.get_node("TaxiPath").curve
	var rails := RouteDressing.rail_transforms(curve, 3.0, 4.2)
	var dashes := RouteDressing.dash_transforms(curve, 9.0)
	if rails.size() < 200 or rails.size() % 2 != 0 or dashes.size() < 35:
		return _fail("calle incompleta: %d rieles, %d rayas" % [rails.size(), dashes.size()])
	var gap := absf((rails[0].origin - rails[1].origin).length())
	if absf(gap - 8.4) > 0.1:
		return _fail("los rieles deben quedar a +-4.2 m del centro (separación %.2f)" % gap)
	if taxi.get_node_or_null("RouteDressing/Rails") == null or taxi.get_node("RouteDressing").path == null:
		return _fail("falta RouteDressing con su Path3D")
	if taxi.get_node_or_null("RouteDressing/Road") != null or taxi.get_node_or_null("VolquetePass") != null:
		return _fail("el taxi ya no lleva losas sueltas ni paso elevado")
	taxi.free()

	# --- Multitud de Paragsha: 48 mineros, dentro del rectángulo y sin tapar el pasillo central
	var crowd := CrowdFill.crowd_transforms(48, Vector2(-15, 15), Vector2(15, 30), 4338, 2.0, 0.85)
	if crowd.size() != 48:
		return _fail("la multitud debía tener 48 mineros")
	for pose in crowd:
		if absf(pose.origin.x) < 2.0 or pose.origin.z < 15.0 or pose.origin.z > 30.0:
			return _fail("minero fuera de lugar: %s" % [pose.origin])
	var paragsha: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	var crowd_node := paragsha.get_node_or_null("Exterior/MinersCrowd") as MultiMeshInstance3D
	if crowd_node == null or crowd_node.get_script() != CrowdFill:
		return _fail("la multitud de Paragsha debe rellenarse con crowd_fill.gd")
	# La protesta bajo el ventanal de la sala (mineros, puños, linternas) y la cámara de la sala
	var protest := paragsha.get_node_or_null("Protest/ProtestCrowd")
	if protest == null or protest.get_script().resource_path != "res://scripts/protest_crowd.gd":
		return _fail("falta la protesta de la sala (Protest/ProtestCrowd con protest_crowd.gd)")
	for part in ["Bodies", "BodiesFist", "BodiesCheer", "Lamps"]:
		if protest.get_node_or_null(part) == null or not protest.get_node(part) is MultiMeshInstance3D:
			return _fail("la protesta debe tener el MultiMesh %s" % part)
	if paragsha.get_node_or_null("Sala/SalaCam") == null or paragsha.get_node_or_null("Protest/BannerCloth") == null:
		return _fail("falta la cámara de la sala o la banderola")
	paragsha.free()

	# --- Escenas nuevas: la intro (auto negro) y la UI de tarjetas, anillo de salto y créditos
	for ui_path in ["res://scenes/ui/TitleCards.tscn", "res://scenes/ui/SkipIndicator.tscn", "res://scenes/ui/Credits.tscn"]:
		if not ResourceLoader.exists(ui_path):
			return _fail("falta %s" % ui_path)
	var intro: Node = (load("res://scenes/Intro.tscn") as PackedScene).instantiate()
	for needed in ["CarCam", "Outside", "Black"]:
		if intro.find_child(needed, true, false) == null:
			return _fail("la intro no tiene %s" % needed)
	intro.free()
	for folder in ["res://assets/audio/music", "res://assets/ui/loading", "res://assets/ui/credits"]:
		if not DirAccess.dir_exists_absolute(folder):
			return _fail("falta la carpeta %s (se llena después y el juego funciona sin archivos)" % folder)

	print("PASS  assets: afiche y portada con textura, imágenes del JSON, calle del taxi (%d rieles) y multitud de Paragsha" % rails.size())
	get_tree().quit(0)


func _fail(reason: String) -> void:
	print("FAIL  assets: ", reason)
	get_tree().quit(1)
