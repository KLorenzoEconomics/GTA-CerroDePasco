extends Node
## La sala de negociación: por el ventanal grande se ve abajo la protesta (mineros con linternas encendidas y la
## banderola "8 % O PARAMOS") y durante las decisiones los mineros se agitan.
##  - plano abierto (diálogos): la banderola se ve por encima de la cabeza de Lourdes;
##  - plano del ventanal (decisión): la banderola y las linternas quedan en la franja libre entre el panel
##    "LO QUE ESTÁ EN JUEGO" (arriba) y las opciones (abajo);
##  - al elegir, la cámara vuelve al plano abierto y la protesta se calma.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestSala.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _sim_time := 0.0
var _done := false


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	ConsequenceManager.reset()
	# La ventana headless no tiene la proporción 16:9: se fija el tamaño de diseño para que los paneles queden donde van.
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await get_tree().process_frame
	var level: Node = (load("res://scenes/Paragsha.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(level)
	await get_tree().process_frame
	get_tree().current_scene = level
	await _wait(0.5)
	DialogueManager.stop_dialogue()

	var cam: Camera3D = level.get_node("Sala/SalaCam")
	var crowd: Node3D = level.get_node("Protest/ProtestCrowd")
	var banner: Node3D = level.get_node("Protest/BannerCloth")
	var lourdes: Node3D = level.get_node("Sala/LourdesSala")
	var board: Node3D = level.get_node("Sala/MatrixBoard")
	var size := get_viewport().get_visible_rect().size
	if not size.is_equal_approx(Vector2(1280, 720)):
		return _fail("la imagen debía medir 1280x720 y mide %s" % [size])

	# 0. La protesta existe de verdad: 70 mineros con linterna (MultiMesh rellenado al arrancar) y la banderola con su texto
	for part in ["Bodies", "BodiesFist", "BodiesCheer", "Lamps"]:
		var mm: MultiMesh = crowd.get_node(part).multimesh
		if mm.instance_count != crowd.count or crowd.count < 40:
			return _fail("%s debía tener %d instancias (tiene %d)" % [part, crowd.count, mm.instance_count])
	if (level.get_node("Protest/BannerText") as Label3D).text != "8 % O PARAMOS":
		return _fail("la banderola debía decir '8 % O PARAMOS'")

	# 1. Subir a la sala
	level._on_elevator_used(null)
	var waited := 0.0
	while DialogueManager.current_node_id != "SALA_01" and waited < 10.0:  # el ascensor termina arrancando SALA_01
		await _wait(0.25)
		waited += 0.25
	DialogueManager.stop_dialogue()
	if not level.in_sala or not cam.current:
		return _fail("tras el ascensor la cámara de la sala debía estar activa")

	# 2. Plano abierto: banderola dentro de la imagen y por encima de la cabeza de Lourdes
	var banner_px := _screen(cam, banner.global_position, size)
	if banner_px.x < 0.0:
		return _fail("la banderola no se ve en el plano abierto (%s)" % [cam.unproject_position(banner.global_position)])
	var to_banner := (banner.global_position - cam.global_position).normalized()
	var to_head := (lourdes.global_position + Vector3(0, 1.75, 0) - cam.global_position).normalized()
	if to_banner.angle_to(to_head) < deg_to_rad(8.0):
		return _fail("Lourdes tapa la banderola desde el plano abierto (%.1f°)" % rad_to_deg(to_banner.angle_to(to_head)))
	var lit_wide := _visible_lamps(cam, crowd, size, Rect2(Vector2.ZERO, size))
	if lit_wide < 15:
		return _fail("en el plano abierto debían verse linternas por el ventanal (%d)" % lit_wide)

	# 3. Decisión: el panel de apuestas llega primero y la cámara se acerca al ventanal
	var calm: float = crowd.calm_intensity
	DialogueManager.play_node("SALA_D1")
	await _wait(0.4)
	if not cam.glass_shot:
		return _fail("antes de las apuestas la cámara debía quedarse en el plano del vidrio (lingerSeconds)")
	waited = 0.0
	while not cam.window_shot and waited < 8.0:
		await _wait(0.25)
		waited += 0.25
	if not cam.window_shot:
		return _fail("al mostrarse las apuestas la cámara debía pasar al plano del ventanal")
	await _wait(1.0)
	if cam.blend < 0.99 or crowd.intensity < 0.95:
		return _fail("tras 1.4 s: plano del ventanal %.2f, intensidad de la protesta %.2f" % [cam.blend, crowd.intensity])
	if board.visible:
		return _fail("la matriz del cristal debía ocultarse para no tapar a los mineros")

	# 4. Con el panel arriba y las opciones abajo, la franja del medio muestra banderola y linternas
	waited = 0.0
	while not GameFlow.choice_lock and waited < 6.0:
		await _wait(0.25)
		waited += 0.25
	await _wait(0.2)
	var stakes_rect: Rect2 = GameFlow.get_node("Stakes").get_node("%StakesPanel").get_global_rect()
	var choices_rect: Rect2 = GameFlow.get_node("Choices").get_node("%ChoicesPanel").get_global_rect()
	if not GameFlow.choice_lock or stakes_rect.size.y < 100.0:
		return _fail("debían estar a la vez el panel de apuestas y las opciones (choice_lock %s, apuestas %s, opciones %s, nodo '%s', espera %s, timer %.2f)" % [
			GameFlow.choice_lock, stakes_rect, choices_rect, DialogueManager.current_node_id, DialogueManager._awaiting_choice,
			DialogueManager._stakes_timer.time_left])
	banner_px = _screen(cam, banner.global_position, size)
	if banner_px.x < 0.0:
		return _fail("la banderola no se ve en el plano del ventanal")
	# el panel de apuestas va en la columna derecha (tarjeta de la hoja): el cuadro libre es lo que queda a su izquierda, sobre las opciones
	var free := Rect2(0.0, 0.0, stakes_rect.position.x, choices_rect.position.y)
	if free.size.y < 150.0 or free.size.x < 400.0 or stakes_rect.end.x > size.x + 0.5:
		return _fail("el panel de apuestas debía quedar dentro de la pantalla y dejar libre el resto (libre %s, panel %s)" % [free, stakes_rect])
	if not free.has_point(banner_px):
		return _fail("la banderola (%s) quedó tapada por los paneles; franja libre %s" % [banner_px, free])
	var lit := _visible_lamps(cam, crowd, size, free)
	if lit < 15:
		return _fail("en la franja libre debían verse al menos 15 linternas (%d)" % lit)
	for rect in [stakes_rect, choices_rect]:
		if rect.position.x < 0.0 or rect.end.x > size.x or rect.end.y > size.y:
			return _fail("un panel se sale de la pantalla: %s" % [rect])

	# 5. Los mineros se mueven mientras se decide
	var first: Array[Vector3] = [crowd.body_position(0), crowd.body_position(1), crowd.body_position(2)]
	await _wait(0.4)
	var moved := 0.0
	for i in 3:
		moved = maxf(moved, crowd.body_position(i).distance_to(first[i]))
	if moved < 0.05:
		return _fail("la protesta debía moverse durante la decisión (se movió %.3f m)" % moved)

	# 6. Al elegir, la cámara vuelve al plano abierto y la protesta se calma
	DialogueManager.choose(2)
	await _wait(1.4)
	if cam.window_shot or cam.blend > 0.01 or absf(crowd.intensity - calm) > 0.05 or not board.visible:
		return _fail("tras elegir: ventanal %s, mezcla %.2f, intensidad %.2f, matriz visible %s" % [
			cam.window_shot, cam.blend, crowd.intensity, board.visible])
	DialogueManager.stop_dialogue()
	print("PASS  sala: banderola y %d linternas visibles en la franja libre %s, mineros en movimiento (%.2f m) y vuelta al plano abierto" % [lit, free, moved])
	get_tree().quit(0)


## Posición en pantalla de un punto 3D, o (-1, -1) si está detrás de la cámara o fuera de la imagen.
func _screen(cam: Camera3D, point: Vector3, size: Vector2) -> Vector2:
	if cam.is_position_behind(point):
		return Vector2(-1, -1)
	var px := cam.unproject_position(point)
	return px if Rect2(Vector2.ZERO, size).has_point(px) else Vector2(-1, -1)


## Cuántas linternas caen dentro de `area` (en píxeles) según la cámara.
func _visible_lamps(cam: Camera3D, crowd: Node3D, size: Vector2, area: Rect2) -> int:
	var count := 0
	for base: Vector3 in crowd._base:
		var point := base + Vector3(0.0, 0.83, 0.3)
		var px := _screen(cam, point, size)
		if px.x >= 0.0 and area.has_point(px):
			count += 1
	return count


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 120.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  sala: ", reason)
	get_tree().quit(1)
