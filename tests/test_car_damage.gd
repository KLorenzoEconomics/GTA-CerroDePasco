extends Node
## Daño de la carrocería en TODOS los vehículos: el taxi, el bus, la camioneta, la combi y el sedán lo reciben con medidas según su tamaño,
## y el tráfico que choca el jugador (`CarDamage.hit_npc`) se abolla también, sin tocar el material compartido del modelo, y vuelve a
## quedar como nuevo con `repair_npc`.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestCarDamage.tscn
## Código de salida: 0 = PASS, 1 = FAIL.

const MODELS := {"taxi": 1.0, "auto_trafico": 1.0, "combi": 1.1, "auto_negro": 1.0, "bus": 1.7}


func _ready() -> void:
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	for id: String in MODELS:
		var car := Node3D.new()
		car.name = "Car_" + id
		stage.add_child(car)
		var body := Node3D.new()
		body.name = "Body"
		car.add_child(body)
		var model := (load("res://scenes/models/%s.scn" % id) as PackedScene).instantiate() as Node3D
		body.add_child(model)
		var mesh := model.find_child("Body", true, false) as MeshInstance3D
		var original := mesh.material_override
		car.add_to_group("traffic_cars")
		CarDamage.hit_npc(car, 12.0, car.global_position + Vector3(0.9, 0.6, -1.0))
		var damage := car.get_meta("car_damage", null) as CarDamage
		if damage == null:
			return _fail("%s: el choque debía armarle su daño" % id)
		if not (mesh.material_override is ShaderMaterial) or mesh.material_override == original:
			return _fail("%s: la carrocería debía pasar a su material de daño (sin tocar el original)" % id)
		if damage.hits.size() != 1 or damage.wear <= 0.0:
			return _fail("%s: el golpe debía quedar anotado (golpes %d, desgaste %.2f)" % [id, damage.hits.size(), damage.wear])
		CarDamage.hit_npc(car, 18.0, car.global_position + Vector3(-0.9, 0.6, 1.5))
		if damage.hits.size() != 2 or car.get_meta("car_damage") != damage:
			return _fail("%s: el segundo golpe debía sumarse al mismo daño" % id)
		var k := float((mesh.material_override as ShaderMaterial).get_shader_parameter("size_k"))
		if absf(k - float(MODELS[id])) > 0.3:
			return _fail("%s: las medidas del daño debían salir del tamaño del vehículo (size_k %.2f, esperado ~%.1f)" % [id, k, MODELS[id]])
		CarDamage.repair_npc(car)
		if damage.hits.size() != 0 or damage.wear != 0.0:
			return _fail("%s: debía quedar como nuevo" % id)
	print("PASS  daño: los 5 vehículos (y el tráfico que reciben el golpe) se abollan según su tamaño, y se reparan")
	get_tree().quit(0)


func _fail(reason: String) -> void:
	print("FAIL  daño: ", reason)
	get_tree().quit(1)
