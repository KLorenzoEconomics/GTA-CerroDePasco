extends Node
## El QTE "¡MÁS RÁPIDO!" se supera pulsando ESPACIO tres veces (tres pulsaciones sueltas); mantenerlo apretado no cuenta.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestQte.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

var _result: Array[bool] = []
var _sim_time := 0.0
var _done := false


func _ready() -> void:
	var taxi_scene: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	add_child(taxi_scene)
	var qte: CanvasLayer = taxi_scene.get_node("Qte")
	qte.finished.connect(func(success: bool) -> void: _result.append(success))
	if qte.presses_needed != 3:
		return _fail("el QTE debía pedir 3 pulsaciones (pide %d)" % qte.presses_needed)

	# 1. Tres pulsaciones sueltas: éxito (y apenas se cumple, sin esperar a que se acabe el tiempo)
	qte.start()
	if not GameFlow.qte_active or qte.get_node("%QteBar").max_value != 3.0:
		return _fail("al empezar debía quedar activo el QTE con una barra de 3 pulsaciones")
	for i in 3:
		_press(true)
		await get_tree().process_frame
		_press(false)
		await get_tree().process_frame
	if _result != [true] or GameFlow.qte_active:
		return _fail("tres pulsaciones debían superar el QTE (resultado %s)" % [_result])

	# 2. Dos pulsaciones no alcanzan
	qte.start()
	for i in 2:
		_press(true)
		await get_tree().process_frame
		_press(false)
		await get_tree().process_frame
	await _wait(qte.duration + 0.3)
	if _result != [true, false]:
		return _fail("dos pulsaciones no debían superar el QTE (resultado %s)" % [_result])

	# 3. Mantener ESPACIO apretado (eco de la tecla) no suma: una pulsación y 40 ecos son una sola pulsación
	qte.start()
	_press(true)
	for i in 40:
		await get_tree().process_frame
		_press(true, true)
	_press(false)
	await _wait(qte.duration + 0.3)
	if _result != [true, false, false]:
		return _fail("mantener ESPACIO no debía superar el QTE (resultado %s)" % [_result])

	# 4. Fuera del QTE las pulsaciones no hacen nada
	_press(true)
	_press(false)
	await get_tree().process_frame
	if _result.size() != 3:
		return _fail("sin QTE activo ESPACIO no debía terminar nada")

	print("PASS  QTE: tres pulsaciones sueltas lo superan; dos, o mantener ESPACIO apretado, no")
	_done = true
	get_tree().quit(0)


## ESPACIO como tecla (con eco opcional): llega a ui y a las acciones igual que desde el teclado.
func _press(pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_SPACE
	event.keycode = KEY_SPACE
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_sim_time += delta
	if _sim_time > 60.0 and not _done:
		_fail("timeout")


func _fail(reason: String) -> void:
	_done = true
	print("FAIL  QTE: ", reason)
	get_tree().quit(1)
