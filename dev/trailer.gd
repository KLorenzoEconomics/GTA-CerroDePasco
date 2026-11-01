extends Node
## Rodaje del tráiler con Movie Maker (ventana real, fuera de tiempo real). Cada "set" carga una escena y graba sus planos seguidos; al terminar deja
## `<set>.json` con el fotograma de entrada y salida de cada plano. Lo lanza `dev/trailer_shoot.ps1`; no entra en el juego exportado.
##   Godot --path . --write-movie <set>.avi --fixed-fps 120 res://dev/Trailer.tscn -- --set=<set> --fps=120 --only=a,b --out=<carpeta> --no-voice

const TaxiBot := preload("res://tests/taxi_bot.gd")
const RaceSave := preload("res://scripts/race/race_save.gd")
const SKIP_SPEED := 6.0

var _out := "res://build/trailer/raw"
var _set := ""
var _tag := ""  # "_retake": repetición de algunos planos, en su propio archivo
var _only: PackedStringArray = []
var _fps := 120
var _marks: Array[Dictionary] = []
var _cuts := {}  # plano -> segundos que usa el montaje (build/trailer/cuts.json, de Tools/trailer_edit.py --cuts)
var _cam: Camera3D
var _level: Node
var _rain_follow := true
var _level_ui := false  # deja a la vista los paneles propios del nivel (velocímetro, HUD de la carrera)
## Piloto automático: se mueve en cada paso de física mientras `_bot_car` exista.
var _bot: RefCounted
var _bot_car: Node3D
var _bot_skid: Array = []  # tramos [s0, s1] con freno de mano
## Rumbo suavizado de las cámaras que siguen a un auto.
var _follow_yaw := 0.0
var _follow_ready := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100  # el piloto decide antes de que el auto se mueva
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--set="):
			_set = arg.get_slice("=", 1)
		elif arg.begins_with("--only="):
			_only = arg.get_slice("=", 1).split(",")
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--tag="):
			_tag = arg.get_slice("=", 1)
		elif arg.begins_with("--fps="):
			_fps = int(arg.get_slice("=", 1))
	var cuts_file := _out.get_base_dir() + "/cuts.json"
	if FileAccess.file_exists(cuts_file):
		_cuts = JSON.parse_string(FileAccess.get_file_as_string(cuts_file))
	Engine.physics_ticks_per_second = _fps
	Engine.max_physics_steps_per_frame = 16
	DirAccess.make_dir_recursive_absolute(_out)
	GameFlow.loading_seconds = 0.1
	RaceSave.path = "user://trailer_progress.cfg"
	RaceSave.dev_unlocked = true
	var method := "_set_" + _set
	if has_method(method):
		await call(method)
	else:
		push_error("set desconocido: " + _set)
	var file := FileAccess.open("%s/%s%s.json" % [_out, _set, _tag], FileAccess.WRITE)
	file.store_string(JSON.stringify({"fps": _fps, "shots": _marks}, "\t"))
	file.close()
	print("TRAILER %s: %d planos" % [_set, _marks.size()])
	get_tree().quit()


func _physics_process(_delta: float) -> void:
	if _bot == null or _bot_car == null or not is_instance_valid(_bot_car):
		return
	_bot.step(_bot_car)
	var skid := false
	for span: Array in _bot_skid:
		skid = skid or (_bot_car.s >= float(span[0]) and _bot_car.s <= float(span[1]))
	if skid:
		Input.action_press("handbrake")
	else:
		Input.action_release("handbrake")


# ---------------------------------------------------------------- utilería

func _load(path: String) -> Node:
	_level = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(_level)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().current_scene = _level
	_cam = Camera3D.new()
	_cam.name = "TrailerCam"
	_cam.near = 0.08
	_cam.far = 2500.0
	_level.add_child(_cam)
	await _skip(0.4)
	_hide_ui()
	return _level


func _skip(seconds: float) -> void:
	Engine.time_scale = SKIP_SPEED
	var left := seconds
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
	Engine.time_scale = 1.0


func _until(condition: Callable, timeout: float, fast := true) -> void:
	Engine.time_scale = SKIP_SPEED if fast else 1.0
	var waited := 0.0
	while not condition.call() and waited < timeout:
		await get_tree().process_frame
		waited += get_process_delta_time()
	Engine.time_scale = 1.0


func _hide_ui(keep: Array = []) -> void:
	for child in GameFlow.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = child.name in keep or str(child.name).begins_with("@")  # la capa del fundido no tiene nombre propio


func _hide_level_ui() -> void:
	if _level == null or _level_ui:
		return
	for layer in _level.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false


## Quita los halos de los faros: de muy cerca se ven como discos planos.
func _hide_halos(car: Node3D) -> void:
	for node in car.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).mesh is QuadMesh:
			(node as MeshInstance3D).visible = false


## Sin la luz roja de cola sobre la carrocería (de cerca, los autos blancos salían rosados).
func _cool_tail(car: Node3D) -> void:
	for light: Light3D in car.find_children("*", "Light3D", true, false):
		if light.light_color.r > 0.6 and light.light_color.g < 0.35:
			light.visible = false


func _want(id: String) -> bool:
	if not _only.is_empty():
		return id in _only
	return _cuts.is_empty() or _cuts.has(id)


## Más lluvia y más calidad que el presupuesto de la Vega 11: aquí no hace falta tiempo real.
func _cinema() -> void:
	for we in _level.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (we as WorldEnvironment).environment
		if env == null:
			continue
		env.ssao_enabled = true
		env.ssao_radius = 1.6
		env.ssao_intensity = 2.2
		env.ssao_power = 1.6
		env.ssr_enabled = true
		env.ssr_max_steps = 96
		env.ssr_fade_in = 0.1
		env.ssr_fade_out = 2.0
		env.ssr_depth_tolerance = 0.3
	get_viewport().mesh_lod_threshold = 0.0
	for rain: GPUParticles3D in get_tree().get_nodes_in_group("rain"):
		rain.amount = int(rain.amount * 1.8)


## Mete las gotas alrededor de la cámara de rodaje (la lluvia de cada nivel sigue a su propia cámara).
func _place_rain() -> void:
	if not _rain_follow:
		return
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	for rain: GPUParticles3D in get_tree().get_nodes_in_group("rain"):
		if rain.get_parent() is Node3D and rain.is_inside_tree() and rain.emitting:
			rain.global_position = eye.global_position + Vector3(0, 10, 0) - eye.global_basis.z * 8.0


## Graba `seconds` con `rig` (Callable(u 0-1, t) -> [pos, mira, fov]); sin rig, la cámara que tenga el nivel.
func _film(id: String, seconds: float, rig: Variant = null, each_frame: Variant = null) -> void:
	if not _want(id):
		return
	var has_rig: bool = rig is Callable
	if has_rig:
		_apply(rig.call(0.0, 0.0))
	await get_tree().process_frame
	_marks.append({"name": id, "in": Engine.get_process_frames()})
	print("PLANO ", id)
	var t := 0.0
	var stop: float = seconds if not _only.is_empty() else minf(seconds, float(_cuts.get(id, seconds)))
	while t < stop:
		if has_rig:
			_apply(rig.call(t / seconds, t))
		if each_frame is Callable:
			each_frame.call(t / seconds, t)
		_place_rain()
		_hide_level_ui()
		await get_tree().process_frame
		t += get_process_delta_time()
	_marks[-1]["out"] = Engine.get_process_frames()


func _apply(view: Array) -> void:
	var pos: Vector3 = view[0]
	var look: Vector3 = view[1]
	_cam.make_current()
	_cam.global_transform = Transform3D(Basis.looking_at((look - pos).normalized(), Vector3.UP), pos)
	_cam.fov = float(view[2])


## Movimiento recto y constante entre dos encuadres (un plano de tráiler no acelera ni frena), con un pulso de cámara al hombro.
func _move(p0: Vector3, l0: Vector3, f0: float, p1: Vector3, l1: Vector3, f1: float, hand := 0.012) -> Callable:
	return func(u: float, t: float) -> Array:
		var sway := Vector3(sin(t * 0.83) + 0.5 * sin(t * 1.91), sin(t * 0.67 + 1.0) + 0.5 * sin(t * 1.53), sin(t * 0.71 + 2.0)) * hand
		return [p0.lerp(p1, u) + sway, l0.lerp(l1, u) + sway * 0.4, lerpf(f0, f1, u)]


## Plano fijo (solo el pulso de cámara).
func _still(p: Vector3, l: Vector3, f: float, hand := 0.01) -> Callable:
	return _move(p, l, f, p, l, f, hand)


## Teleobjetivo desde un punto fijo que sigue a `node` (paneo de la calle).
func _pan(p: Vector3, node: Node3D, height: float, fov: float) -> Callable:
	return func(_u: float, _t: float) -> Array:
		return [p, node.get_global_transform_interpolated().origin + Vector3(0, height, 0), fov]


## Cámara que acompaña a un vehículo: `offset` y `aim` en coordenadas del auto (-Z adelante); el rumbo se suaviza para que no tiemble.
func _ride(node: Node3D, offset: Vector3, aim: Vector3, fov: float, lag := 5.0) -> Callable:
	_follow_ready = false
	return func(_u: float, _t: float) -> Array:
		var xf := node.get_global_transform_interpolated()
		var forward := -xf.basis.z
		var yaw := atan2(-forward.x, -forward.z)
		_follow_yaw = yaw if not _follow_ready else lerp_angle(_follow_yaw, yaw, 1.0 - exp(-lag * get_process_delta_time()))
		_follow_ready = true
		var flat := Basis(Vector3.UP, _follow_yaw)
		return [xf.origin + flat * offset, xf.origin + flat * aim, fov]


func _start_bot(car: Node3D, cruise: float, lane: float, cornering := 0.8) -> void:
	_bot = TaxiBot.new()
	_bot.cruise_speed = cruise
	_bot.lane_d = lane
	_bot.cornering = cornering
	_bot_car = car


func _stop_bot() -> void:
	if _bot != null:
		_bot.release()
	_bot = null
	_bot_car = null
	Input.action_release("handbrake")


# ---------------------------------------------------------------- intro: Nash en el auto negro

func _set_intro() -> void:
	await _load("res://scenes/Intro.tscn")
	_level.skipped = true  # que no corran las tarjetas ni la radio: aquí solo se filma el interior
	_level.get_node("%Black").color.a = 0.0
	await _skip(0.5)
	_hide_ui()
	_rain_follow = false
	(_level.get_node("CarCam") as Camera3D).make_current()
	for shot: Array in [["int_rostro", 0, 4.0], ["int_ventana", 2, 3.5], ["int_perfil", 3, 3.5]]:
		_level.shot_index = int(shot[1])
		_level.shot_time = 0.4
		await _film(str(shot[0]), float(shot[2]))


# ---------------------------------------------------------------- terminal

func _set_arrival() -> void:
	GameFlow.arrival_pending = true
	await _load("res://scenes/Terminal.tscn")
	_cinema()
	_hide_ui()
	await _film("term_auto_llega", 6.5, _pan(Vector3(-11.0, 0.5, 15.5), _level.get_node("BlackCar"), 0.9, 26.0))


func _set_terminal() -> void:
	await _load("res://scenes/Terminal.tscn")
	_cinema()
	_hide_ui()
	var player: Node3D = _level.get_node("Player")
	player.scripted_motion = true
	player.global_position = Vector3(40, 0.05, 28)
	await _skip(0.6)
	await _film("term_general", 4.5, _move(Vector3(13, 1.2, 20), Vector3(-24, 3.5, -7), 40.0, Vector3(9, 1.2, 18), Vector3(-24, 3.5, -7), 40.0))
	await _film("term_buses", 3.5, _move(Vector3(-6, 1.4, 7.0), Vector3(-24, 2.2, -8), 44.0, Vector3(-8, 1.4, 4.0), Vector3(-24, 2.2, -8), 44.0))
	await _film("term_cobrador", 3.0, _move(Vector3(-8.4, 1.7, 5.5), Vector3(-15.0, 1.5, 2.0), 30.0, Vector3(-8.6, 1.6, 3.2), Vector3(-15.0, 1.5, 0.5), 30.0))
	await _film("term_anticuchera", 3.5, _move(Vector3(-5.6, 1.45, -11.2), Vector3(-7.0, 1.35, -15.2), 36.0, Vector3(-6.0, 1.4, -12.2), Vector3(-7.0, 1.35, -15.2), 34.0))
	await _film("term_portada", 4.0, _portada())
	await _film("term_mercado", 4.0, _move(Vector3(-1.0, 1.5, -13.0), Vector3(-1.0, 3.0, -45.0), 52.0, Vector3(-1.0, 1.5, -18.0), Vector3(-1.0, 3.0, -45.0), 52.0))
	await _film("term_avenida", 5.0, _still(Vector3(-52.0, 6.8, 57.0), Vector3(12.0, 2.0, 58.0), 34.0, 0.006))
	await _film("term_wilmer", 4.0, _move(Vector3(-20.0, 1.5, 56.0), Vector3(-34.0, 1.35, 47.6), 17.0, Vector3(-20.0, 1.5, 54.6), Vector3(-34.0, 1.35, 47.6), 17.0))
	# Nash camina bajo la lluvia: la cámara retrocede delante de él
	var from := Vector3(-3.0, 0.02, 14.5)
	var to := Vector3(-16.5, 0.02, 28.0)
	var walk := func(u: float, _t: float) -> void:
		player.global_position = from.lerp(to, u)
		var dir := to - from
		player.get_node("Visual").rotation.y = atan2(-dir.x, -dir.z)
		player.model.walk_speed_scale = 1.1
		player.model.locomote(true, false)
	var ahead := (to - from).normalized()
	await _film("term_nash_camina", 4.5, func(u: float, t: float) -> Array:
		var body: Vector3 = from.lerp(to, u)
		var sway := Vector3(sin(t * 0.9), sin(t * 1.3), 0.0) * 0.012
		return [body + ahead * 4.6 + Vector3(0.0, 1.25, 0.0) + sway, body + Vector3(0.0, 1.35, 0.0), 30.0], walk)
	var behind := func(u: float, t: float) -> Array:
		var body: Vector3 = from.lerp(to, u)
		return [body - ahead * 3.0 + Vector3(0.4, 1.5, 0.0) + Vector3(0.0, sin(t * 1.3), 0.0) * 0.012, body + ahead * 2.0 + Vector3(0.0, 1.4, 0.0), 44.0]
	await _film("term_nash_espalda", 4.0, behind, walk)


## La portada de la noticia en el quiosco, de cerca.
func _portada() -> Callable:
	var cover := _level.get_node("KioskCover") as Node3D
	var center: Vector3 = cover.global_position
	return _move(center + Vector3(0.25, 0.02, 1.3), center, 34.0, center + Vector3(-0.05, 0.0, 1.0), center, 34.0, 0.004)


# ---------------------------------------------------------------- taxi (la misma ruta con otras cámaras)

func _set_taxi0() -> void:
	await _load("res://scenes/Taxi.tscn")
	_cinema()
	_hide_ui()
	var car: Node3D = _level.get_node("DriveTaxi")
	_cool_tail(car)
	_start_bot(car, 25.0, 1.2, 0.85)
	await _film("taxi_arranque", 5.0, _ride(car, Vector3(2.7, 1.8, -6.6), Vector3(0.0, 0.95, 0.0), 36.0, 6.0))
	_stop_bot()



func _set_taxi1() -> void:
	await _load("res://scenes/Taxi.tscn")
	_cinema()
	var car: Node3D = _level.get_node("DriveTaxi")
	_start_bot(car, 25.0, 1.2, 0.85)
	_cool_tail(car)
	await _film("taxi_salida", 5.0, _ride(car, Vector3(0.0, 0.42, -4.6), Vector3(0.0, 0.85, 0.4), 40.0, 8.0))
	_hide_ui()
	await _until(func() -> bool: return car.s >= 80.0, 12.0)
	var road: RefCounted = _level.road
	var edge: Vector3 = road.position_at(150.0)
	await _film("taxi_tajo_paneo", 4.5, _pan(edge + Vector3(-34.0, 2.0, 22.0), car, 1.0, 22.0))
	await _until(func() -> bool: return car.s >= 150.0, 12.0)
	_bot_skid = [[155.0, 163.0], [186.0, 193.0]]
	await _film("taxi_horquilla", 6.0, _ride(car, Vector3(3.0, 1.3, 5.4), Vector3(0.0, 0.9, -3.0), 46.0, 3.0))
	_bot_skid = []
	await _until(func() -> bool: return car.s >= 256.0, 12.0)
	_hide_halos(car)
	await _film("taxi_avenida", 4.0, _ride(car, Vector3(-2.6, 0.55, -3.2), Vector3(0.2, 0.9, 1.0), 38.0, 6.0))
	_stop_bot()


func _set_taxi2() -> void:
	await _load("res://scenes/Taxi.tscn")
	_cinema()
	_hide_ui()
	var car: Node3D = _level.get_node("DriveTaxi")
	_start_bot(car, 26.0, -1.2, 0.85)
	await _skip(0.2)
	await _film("taxi_persecucion", 4.0, _ride(car, Vector3(0.0, 1.7, 6.2), Vector3(0.0, 1.0, -6.0), 56.0, 3.0))
	await _until(func() -> bool: return car.s >= 96.0, 12.0)
	var pit: Node3D = _level.get_node("PitSite")
	var c: Vector3 = pit.center
	var env: Environment = (_level.get_node("WorldEnvironment") as WorldEnvironment).environment
	var ambient := env.ambient_light_energy
	var fog := env.fog_density
	env.ambient_light_energy = ambient * 1.7
	env.fog_density = fog * 0.3
	await _film("taxi_tajo_dron", 6.0, func(u: float, _t: float) -> Array:
		var a := lerpf(-0.35, 0.05, u)
		return [c + Vector3(cos(a) * 92.0, 16.0, sin(a) * 92.0), c + Vector3(0, -30, 0), 62.0])
	env.ambient_light_energy = ambient
	env.fog_density = fog
	await _until(func() -> bool: return car.s >= 230.0, 14.0)
	await _film("taxi_capot", 3.5, _ride(car, Vector3(0.0, 1.32, -1.75), Vector3(0.0, 1.0, -14.0), 62.0, 12.0))
	_stop_bot()


func _set_garita() -> void:
	await _load("res://scenes/Taxi.tscn")
	_cinema()
	_hide_ui()
	var car: Node3D = _level.get_node("DriveTaxi")
	_start_bot(car, 26.0, 0.8, 0.85)
	await _until(func() -> bool: return _level.mode == _level.Mode.ARRIVED, 60.0)
	_stop_bot()
	_hide_ui()
	await _film("taxi_garita", 5.0)


# ---------------------------------------------------------------- Cráter: mineros, lobby, sala y final

func _set_mineros() -> void:
	await _load("res://scenes/Paragsha.tscn")
	_cinema()
	_hide_ui()
	var player: Node3D = _level.get_node("Player")
	player.scripted_motion = true
	player.visible = false
	for zone in _level.find_children("*", "Area3D", true, false):  # que no lo devuelvan ni disparen charlas
		(zone as Area3D).monitoring = false
	player.global_position = Vector3(0, 0.1, 44)
	DialogueManager.stop_dialogue()
	await _skip(1.0)
	_hide_ui()
	await _film("par_carteles", 3.5, _move(Vector3(3.2, 1.9, 34.0), Vector3(-2.5, 2.2, 28.0), 36.0, Vector3(-0.8, 1.9, 34.0), Vector3(-5.5, 2.2, 28.0), 36.0))
	await _film("par_contrapicado", 3.5, _move(Vector3(2.4, 0.7, 31.5), Vector3(-1.2, 3.4, 26.5), 44.0, Vector3(1.4, 0.7, 31.5), Vector3(-1.2, 3.8, 26.5), 44.0))
	await _film("par_fila", 4.0, _move(Vector3(5.6, 1.32, 32.6), Vector3(1.8, 1.85, 28.0), 31.0, Vector3(2.4, 1.32, 32.6), Vector3(-1.4, 1.85, 28.0), 31.0, 0.008))
	await _film("par_heroe", 3.5, _move(Vector3(-2.6, 1.1, 32.4), Vector3(-5.6, 1.75, 29.0), 26.0, Vector3(-3.2, 1.1, 32.1), Vector3(-5.6, 1.75, 29.0), 26.0, 0.006))
	await _film("par_grua", 4.0, _move(Vector3(0.0, 9.0, 44.0), Vector3(0.0, 0.5, 21.0), 50.0, Vector3(0.0, 6.2, 41.0), Vector3(0.0, 1.0, 16.0), 50.0))
	await _film("par_cerros", 4.0, _move(Vector3(0.0, 4.5, 40.0), Vector3(-30.0, 14.0, -80.0), 42.0, Vector3(-3.0, 4.5, 40.0), Vector3(-30.0, 14.0, -80.0), 42.0))
	# la multitud estalla
	for row in _level.find_children("MazeRow*", "MultiMeshInstance3D", true, false):
		if row.has_method("celebrate"):
			row.celebrate()
	await _skip(1.0)
	await _film("par_festejo", 3.5, _move(Vector3(1.5, 1.7, 33.5), Vector3(-2.0, 1.8, 29.0), 42.0, Vector3(0.2, 1.7, 33.0), Vector3(-3.0, 1.8, 29.0), 42.0))
	var tajo: Node = _level.get_node("TajoLights")
	(_level.get_node("WorldEnvironment") as WorldEnvironment).environment.fog_density = 0.004
	await _film("par_tajo_enciende", 5.0, _move(Vector3(-0.5, 1.4, 26.6), Vector3(0.0, 2.2, -30.0), 52.0, Vector3(-0.5, 1.2, 25.4), Vector3(0.0, 19.0, -30.0), 52.0, 0.004), func(u: float, _t: float) -> void:
		if u > 0.1 and not tajo.has_meta("lit"):
			tajo.set_meta("lit", true)
			tajo.ignite(3.0))


func _set_lobby() -> void:
	await _load("res://scenes/Paragsha.tscn")
	_cinema()
	_rain_follow = false
	await _skip(0.5)
	DialogueManager.stop_dialogue()
	_hide_ui()
	await _film("lobby_logo", 3.0, _move(Vector3(-3.0, 2.3, -8.2), Vector3(-6.0, 3.65, -15.6), 42.0, Vector3(-3.6, 2.4, -9.6), Vector3(-6.0, 3.65, -15.6), 42.0, 0.004))


func _set_sala() -> void:
	await _load("res://scenes/Paragsha.tscn")
	_cinema()
	_rain_follow = false
	await _skip(0.5)
	DialogueManager.stop_dialogue()
	await _film("lobby_recepcion", 3.5, _move(Vector3(3.0, 1.7, 3.0), Vector3(-6.0, 1.7, -13.0), 46.0, Vector3(2.0, 1.7, 1.2), Vector3(-6.0, 1.7, -13.0), 46.0))
	await _film("lobby_lourdes", 3.5, _move(Vector3(1.0, 1.65, 3.4), Vector3(1.9, 1.5, -2.2), 34.0, Vector3(1.0, 1.65, 2.4), Vector3(1.9, 1.5, -2.2), 34.0))
	_level._on_elevator_used(null)
	await _until(func() -> bool: return DialogueManager.current_node_id == "SALA_01", 12.0)
	_hide_ui()
	await _film("sala_valdivia", 4.5, _shot_on("VALDIVIA", _level.SALA_SHOTS["VALDIVIA"], 24.0))
	DialogueManager.stop_dialogue()
	await _skip(0.2)
	_level._lucia_present()
	DialogueManager.play_node("SALA_LUCIA")
	_hide_ui()
	await _film("sala_lucia", 3.5, _shot_on("LUCIA", _level.SALA_SHOTS["LUCIA"], 17.0))
	DialogueManager.stop_dialogue()
	await _film("sala_lourdes", 3.0, _shot_on("LOURDES", _level.SALA_SHOTS["LOURDES"], 18.0))
	await _film("sala_nash", 3.0, _shot_on("NASH", _level.SALA_SHOTS["NASH"], 17.0))
	await _film("sala_general", 4.0, _move(Vector3(6.2, 6.3, -28.4), Vector3(-3.0, 5.3, -35.5), 46.0, Vector3(5.6, 6.3, -29.4), Vector3(-3.0, 5.3, -35.5), 46.0))
	# la Visión y la matriz en el vidrio
	DialogueManager.play_node("SALA_VISION")
	_hide_ui()
	var sala_cam: Camera3D = _level.get_node("Sala/SalaCam")
	sala_cam.set_glass_shot(true, false)
	sala_cam.make_current()
	await _film("sala_matriz", 8.5)
	DialogueManager.stop_dialogue()
	DialogueManager.play_node("SALA_D1")
	_hide_ui(["Stakes", "Choices", "HUD"])
	await _film("sala_decision", 9.0)


## El plano medio de cada uno en la sala (los SALA_SHOTS del juego) con un empuje lento hacia su cara.
func _shot_on(speaker: String, shot: Dictionary, fov: float) -> Callable:
	var p: Vector3 = shot["pos"]
	var aim: Vector3 = shot["aim"]
	var look := _sala_head(speaker) + aim * 0.45 + Vector3(0.0, -0.1, 0.0)
	var push := (look - p).normalized() * 0.16
	return _move(p, look, fov, p + push, look, fov - 0.8, 0.003)


func _sala_head(speaker: String) -> Vector3:
	match speaker:
		"VALDIVIA":
			return _level.get_node("Sala/Valdivia").global_position + Vector3(0, 1.62, 0)
		"LUCIA":
			return _level.get_node("Sala/Lucia").global_position + Vector3(0, 1.6, 0)
		"LOURDES":
			return _level.get_node("Sala/LourdesSala").global_position + Vector3(0, 1.2, 0)
	return _level.get_node("Player").global_position + Vector3(0, 1.62, 0)


# ---------------------------------------------------------------- epílogos

func _dawn(ending: String, id: String, lead := 5.5, seconds := 3.5) -> void:
	ConsequenceManager.ending = ending
	await _load("res://scenes/Dawn.tscn")
	_hide_ui()
	await _skip(lead)
	DialogueManager.stop_dialogue()
	_hide_ui()
	await _film(id, seconds)


## El último plano del final verdadero, igual al del juego (`FINALE_*` en paragsha_level.gd): de las caras de los mineros al tajo que se enciende.
func _set_finale() -> void:
	await _load("res://scenes/Paragsha.tscn")
	_cinema()
	var player: Node3D = _level.get_node("Player")
	player.scripted_motion = true
	player.visible = false
	for zone in _level.find_children("*", "Area3D", true, false):
		(zone as Area3D).monitoring = false
	player.global_position = Vector3(0, 0.1, 44)
	DialogueManager.stop_dialogue()
	await _skip(1.0)
	_hide_ui()
	for row in _level.find_children("MazeRow*", "MultiMeshInstance3D", true, false):
		if row.has_method("celebrate"):
			row.celebrate()
	await _skip(1.0)
	var tajo: Node = _level.get_node("TajoLights")
	(_level.get_node("WorldEnvironment") as WorldEnvironment).environment.fog_density = 0.004
	tajo.ignite(2.4)
	await _film("par_tajo_enciende", 3.4, _move(_level.FINALE_POS[0], _level.FINALE_LOOK[0], _level.FINALE_FOV, _level.FINALE_POS[1], _level.FINALE_LOOK[1], _level.FINALE_FOV, 0.003))


## Un final entero tal como lo ve el jugador, para revisar sus planos (`-Sets review_apagada -Only review -Preview`).
func _set_review_apagada() -> void:
	await _dawn("END_APAGADA", "review", 0.05, 15.0)


func _set_review_pazfria() -> void:
	await _dawn("END_PAZFRIA", "review", 0.05, 15.0)


func _set_review_orgullo() -> void:
	await _dawn("END_ORGULLO", "review", 0.05, 15.0)


func _set_dawn_verdadero() -> void:
	await _dawn("END_VERDADERO", "dawn_verdadero", 2.6)


func _set_dawn_pazfria() -> void:
	await _dawn("END_PAZFRIA", "dawn_pazfria", 4.5)


func _set_dawn_apagada() -> void:
	await _dawn("END_APAGADA", "dawn_apagada", 7.0, 3.5)
	var spot: Vector3 = _level.LEADER_SPOT
	await _film("dawn_lucia_ordenes", 3.5, _move(Vector3(6.4, 1.5, 30.2), spot + Vector3(-2.0, 1.2, -3.0), 40.0, Vector3(5.4, 1.5, 29.2), spot + Vector3(-2.0, 1.2, -3.0), 38.0, 0.006))
	await _film("dawn_lucia_cerca", 3.5, _move(spot + Vector3(3.6, 1.0, 0.9), spot + Vector3(0.0, 1.35, -0.1), 27.0, spot + Vector3(3.1, 1.0, 0.8), spot + Vector3(0.0, 1.35, -0.1), 27.0, 0.004))
	await _film("dawn_mineros", 3.5, _move(Vector3(10.0, 1.2, 22.0), Vector3(3.5, 1.9, 5.5), 34.0, Vector3(8.0, 1.2, 22.0), Vector3(3.5, 1.9, 5.5), 34.0, 0.006))


func _set_dawn_orgullo() -> void:
	await _dawn("END_ORGULLO", "dawn_orgullo", 7.0)


# ---------------------------------------------------------------- VUELTA AL TAJO

func _race_start(vehicle: String, driver: String, lane: float, hud := false) -> Node3D:
	await _load("res://scenes/Race.tscn")
	_cinema()
	_level.driver = driver
	_level.apply_vehicle(vehicle)
	_level._reset_race()
	_level.ui.visible = hud
	_level_ui = hud
	_race_mood()
	_level._count_left = 0.02
	_level.begin_countdown()
	_level._count_left = 0.02
	await _until(func() -> bool: return _level.phase != _level.Phase.COUNTDOWN, 5.0, false)
	_level.ui.visible = hud
	_hide_ui()
	var car: Node3D = _level.car
	_cool_tail(car)
	_start_bot(car, float(_level.VEHICLES[vehicle]["max"]) - 0.5, lane, 0.82)
	return car


## Fondo más oscuro y con más bruma: los cerros y las casas se quedan en siluetas con ventanas, y manda la pista iluminada.
func _race_mood() -> void:
	var env: Environment = (_level.get_node("WorldEnvironment") as WorldEnvironment).environment
	env.ambient_light_energy *= 0.5
	env.fog_density *= 1.6
	(_level.get_node("Moon") as DirectionalLight3D).light_energy *= 0.65


## Un punto al borde de la calle, `side` metros a la derecha de `s` (a la izquierda si es negativo), a la altura `up`.
func _roadside(s: float, side: float, up: float) -> Vector3:
	var yaw: float = _level.road.yaw_at(s)
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	return _level.road.position_at(s) + right * side + Vector3(0, up, 0)


func _set_race_taxi() -> void:
	var car := await _race_start("taxi", "wilmer", -1.8)
	await _skip(1.0)
	await _film("race_taxi_tras", 4.0, _ride(car, Vector3(0.0, 1.5, 5.6), Vector3(0.0, 1.0, -7.0), 54.0, 3.5))
	await _film("race_taxi_frente", 3.0, _ride(car, Vector3(0.0, 0.5, -4.8), Vector3(0.0, 0.8, 0.5), 36.0, 7.0))
	await _until(func() -> bool: return car.s >= 210.0, 15.0)
	_hide_halos(car)
	var s0: float = car.s + 72.0
	await _film("race_taxi_paneo", 4.0, _pan(_roadside(s0, 4.3, 0.6), car, 0.8, 24.0))


## El choque, a 240 cuadros: un bus quieto en el carril y el taxi que le entra de lleno, visto desde el costado de la calle.
func _set_crash() -> void:
	var car := await _race_start("taxi", "wilmer", -1.8)
	_level._rival.visible = false
	_level._rival.running = false
	await _skip(0.8)
	var target: Node3D = null
	for vehicle: Node3D in get_tree().get_nodes_in_group("race_traffic"):
		if str(vehicle.get_meta("kind", "")) == "bus":
			target = vehicle
			break
	if target == null:
		target = get_tree().get_nodes_in_group("race_traffic")[0]
	var at: float = fposmod(car.s + 84.0, _level.track.loop_length)
	target.running = false
	target.place(_level.track, at, -1.8)
	await get_tree().process_frame
	var spot: Vector2 = _level.road.project(target.global_position)
	_bot.lane_d = spot.y  # directo a la cola del bus
	var rear: float = spot.x - 5.3
	await _until(func() -> bool: return car.s >= rear - 34.0, 8.0)
	var eye := _roadside(rear - 1.5, 4.3, 0.7)
	var look := _roadside(rear - 2.4, spot.y, 0.9)
	var started := Time.get_ticks_msec()
	car.crashed.connect(func(strength: float, _p: Vector3) -> void:
		if _marks.size() > 0 and not _marks[-1].has("hit"):
			_marks[-1]["hit"] = Engine.get_process_frames() - int(_marks[-1]["in"])
			print("CHOQUE fuerza %.1f" % strength))
	await _film("race_choque", 3.5, _still(eye, look, 46.0, 0.003))
	print("choque filmado en %d ms" % (Time.get_ticks_msec() - started))


func _set_race_bus() -> void:
	var car := await _race_start("bus", "lucia", -1.5)
	await _skip(2.0)
	await _film("race_bus_frente", 3.5, _ride(car, Vector3(2.2, 0.9, -10.0), Vector3(0.0, 1.8, 0.0), 40.0, 5.0))
	await _film("race_bus_lado", 3.5, _ride(car, Vector3(6.0, 1.3, -2.5), Vector3(0.0, 1.9, -1.5), 46.0, 5.0))


func _set_race_toyota() -> void:
	var car := await _race_start("toyota", "nash", -1.8)
	await _skip(2.0)
	await _film("race_toyota_bajo", 3.5, _ride(car, Vector3(-2.4, 0.5, -3.6), Vector3(0.2, 0.9, 0.8), 36.0, 6.0))


func _set_race_combi() -> void:
	var car := await _race_start("combi", "wilmer", -1.8)
	await _skip(2.0)
	await _film("race_combi_tras", 3.5, _ride(car, Vector3(2.0, 1.6, 6.0), Vector3(0.0, 1.0, -6.0), 50.0, 4.0))


func _set_race_negro() -> void:
	var car := await _race_start("negro", "lucia", -1.8)
	await _skip(2.0)
	await _film("race_negro_frente", 3.5, _ride(car, Vector3(1.8, 0.5, -4.4), Vector3(0.0, 0.8, 0.2), 36.0, 6.0))


func _set_race_hud() -> void:
	await _load("res://scenes/Race.tscn")
	_cinema()
	_level.driver = "lucia"
	_level.apply_vehicle("taxi")
	_level._reset_race()
	_level.ui.visible = true
	_level_ui = true
	_race_mood()
	_cool_tail(_level.car)
	await _film("race_seleccion", 3.0)
	_level.begin_countdown()
	_hide_ui()
	await _film("race_cuenta", 4.2)
	_hide_ui()
	var car: Node3D = _level.car
	_start_bot(car, 25.5, -1.8, 0.8)
	await _film("race_hud", 4.0)
	_stop_bot()
	var laps: Array[float] = [19.21, 18.42, 18.21]
	_level.lap_times = laps
	_level._finish_race(55.84)
	await _skip(0.8)
	_hide_ui()
	await _film("race_resultado", 3.5)
