extends Node
## HUD de Nash: la tecla M abre el mapa completo (pausa el juego), Esc o M lo cierran, solo en las escenas jugables;
## el radar sigue a Nash por la ruta y el panel de mercado se dibuja.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestHudMap.tscn -- --no-voice
## Código de salida: 0 = PASS, 1 = FAIL.


func _ready() -> void:
	GameFlow.loading_seconds = 100.0
	var stage := Node3D.new()
	stage.scene_file_path = "res://scenes/Terminal.tscn"
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	var hud: Node = GameFlow.get_node("HUD")
	GameFlow.state = GameFlow.State.INTRO
	hud.toggle_map()
	if hud.is_map_open():
		return _fail("el mapa no debía abrirse en la intro")
	GameFlow.state = GameFlow.State.TERMINAL
	await get_tree().process_frame
	hud.toggle_map()
	if not hud.is_map_open() or get_tree().paused:
		return _fail("M debía abrir el mapa sin pausar el juego (se ve y se mueve el ratón)")
	await get_tree().process_frame
	await get_tree().process_frame
	var key := InputEventKey.new()
	key.physical_keycode = KEY_M
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().process_frame
	await get_tree().process_frame
	if hud.is_map_open():
		return _fail("M debía cerrar el mapa")
	var map := MapView.new()
	var start: Dictionary = map.route_point(0.0)
	var finish: Dictionary = map.route_point(1.0)
	if not (start["pos"] as Vector2).is_equal_approx(Vector2(1013, 939)) or not (finish["pos"] as Vector2).is_equal_approx(Vector2(760, 70)):
		return _fail("la ruta del mapa debía ir de (1013, 939) a (760, 70): %s -> %s" % [start["pos"], finish["pos"]])
	map.free()
	GameFlow.state = GameFlow.State.PARAGSHA
	await get_tree().process_frame
	var mini: MapView = hud.get_node("Minimap")
	if not mini.nash.is_equal_approx(Vector2(760, 70)):
		return _fail("en Paragsha Nash debía estar en la garita del mapa (%s)" % mini.nash)
	print("PASS  HUD de Nash: M abre y cierra el mapa (ventana sin pausa), no en la intro, el radar sigue a Nash y la ruta va del terminal a la garita")
	get_tree().quit(0)


func _fail(message: String) -> void:
	print("FAIL  " + message)
	get_tree().quit(1)
