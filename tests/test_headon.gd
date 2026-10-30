extends Node
## Choque de frente con el tráfico (taxi del jugador contra un auto que viene por el carril contrario): el taxi no puede quedar trabado.
## Después del golpe, con reversa y volante o aun apretando el acelerador, el taxi vuelve a quedar libre y sigue por la calle.
## Ejecutar:  Godot --headless --path . --fixed-fps 60 res://tests/TestHeadOn.tscn [-- --fuzz]
## Código de salida: 0 = PASS, 1 = FAIL.

const CASES := [
	{"name": "de frente por el carril contrario", "d": -2.3, "psi": 0.0},
	{"name": "nariz girada hacia la pared", "d": -1.4, "psi": 0.35},
	{"name": "girando hacia el centro", "d": -2.6, "psi": -0.3},
	{"name": "contra un bus", "d": -2.0, "psi": 0.0, "bus": true},
	{"name": "pegado al riel de la izquierda", "d": -3.0, "psi": 0.1},
	{"name": "casi de lado", "d": -1.0, "psi": 0.9},
]
## Qué hace el jugador: [teclas, segundos]. Todos los guiones deben dejar libre al taxi.
const POLICIES := {
	"acelerar sin soltar": [[["move_forward"], 8.0]],
	"reversa recta": [[["move_back"], 2.5], [["move_forward"], 5.0]],
	"reversa girando": [[["move_back", "move_right"], 2.5], [["move_forward", "move_left"], 5.0]],
	"acelerar girando": [[["move_forward", "move_left"], 8.0]],
	"freno de mano": [[["move_forward", "handbrake"], 4.0], [["move_back"], 3.0], [["move_forward"], 4.0]],
}
const KEYS := ["move_forward", "move_back", "move_left", "move_right", "handbrake"]

var _fuzz := false
var _hits := {"n": 0}


func _ready() -> void:
	_fuzz = OS.get_cmdline_user_args().has("--fuzz")
	GameFlow.loading_seconds = 100.0
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	var failures: Array[String] = []
	for case: Dictionary in CASES:
		for policy_name: String in POLICIES:
			var result: Dictionary = await _run(case, POLICIES[policy_name])
			var line := "%s · %s: choques %d, libre=%s, avanzó %.1f m, psi %.2f, d %.2f" % [case["name"], policy_name, result["hits"],
					result["free"], result["progress"], result["psi"], result["d"]]
			if not bool(result["free"]) or int(result["hits"]) == 0:
				failures.append(line)
			if _fuzz or not bool(result["free"]):
				print("  " + ("OK   " if bool(result["free"]) else "TRABADO ") + line)
	if not failures.is_empty():
		print("FAIL  choque de frente: %d casos" % failures.size())
		for f in failures:
			print("   ", f)
		get_tree().quit(1)
		return
	print("PASS  choque de frente: en %d casos (%d guiones) el taxi sale y sigue manejando" % [CASES.size() * POLICIES.size(), POLICIES.size()])
	get_tree().quit(0)


## Un choque de frente y un guion de teclas. Libre = tras el guion el taxi pasó al otro auto o se alejó de él y está derecho.
func _run(case: Dictionary, policy: Array) -> Dictionary:
	var taxi: Node = (load("res://scenes/Taxi.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(taxi)
	await get_tree().process_frame
	DialogueManager.stop_dialogue()
	var car: Node3D = taxi.get_node("DriveTaxi")
	var road: RefCounted = taxi.road
	var path := taxi.get_node("TrafficPath") as Path3D
	var kind := "bus" if case.has("bus") else "car"
	var other: PathFollow3D = null
	for node in path.get_children():
		var follow := node as PathFollow3D
		if follow == null:
			continue
		if str(follow.get_meta("kind", "car")) == kind and other == null:
			other = follow
		else:
			follow.visible = false
			follow.set_physics_process(false)
			follow.set_process(false)
			follow.remove_from_group("traffic_cars")
	other.set_process(false)  # (la visibilidad por tramos lo escondería)
	other.visible = true
	var meet_s := 50.0
	other.progress = path.curve.get_closest_offset(path.to_local(road.world_position(meet_s, -2.3)))
	other.speed = 10.0
	other.current_speed = 10.0
	_hits["n"] = 0
	car.bumped.connect(func() -> void: _hits["n"] += 1)
	car.activate(road, 20.0, float(case["d"]), 14.0)
	car.psi = float(case["psi"])
	car.vel_angle = car.psi
	car.controllable = true
	Input.action_press("move_forward")
	var t := 0.0
	while _hits["n"] == 0 and t < 6.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var impact_s: float = car.s
	for step: Array in policy:  # el jugador aprieta lo que quiere hasta que se cumple el tiempo del paso
		for key: String in KEYS:
			Input.action_release(key)
		for key: String in step[0]:
			Input.action_press(key)
		var held := 0.0
		while held < float(step[1]):
			await get_tree().physics_frame
			held += get_physics_process_delta_time()
	for key: String in KEYS:
		Input.action_release(key)
	# ¿libre? el taxi ya no toca al otro y se mueve a lo largo de la calle (no está clavado en su sitio)
	var free_check := {"moved": false}
	var start_s: float = car.s
	Input.action_press("move_forward")
	Input.action_press("move_right")  # un último intento razonable: acelerar abriéndose hacia el centro de la calle
	var probe := 0.0
	while probe < 3.0:
		await get_tree().physics_frame
		probe += get_physics_process_delta_time()
		if absf(car.s - start_s) > 6.0 and absf(car.psi) < 0.6:
			free_check["moved"] = true
			break
	Input.action_release("move_forward")
	Input.action_release("move_right")
	var result := {"hits": _hits["n"], "free": free_check["moved"], "progress": car.s - impact_s, "psi": car.psi, "d": car.d}
	taxi.queue_free()
	await get_tree().process_frame
	return result
