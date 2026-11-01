extends "res://scripts/level.gd"
## Terminal. Si llegamos desde la intro (sin saltarla), la llegada es estilo Resident Evil 4: un auto negro viejo entra al
## terminal bajo la lluvia, se detiene, Nash baja por la puerta de atrás y el auto se va (en reversa) mientras Nash camina
## a su lugar; entonces aparece el título del juego y el jugador recibe el control. El terminal está casi vacío a esa hora
## (por eso hay tan poca gente). Los tiempos son los de Content/Data/intro_timings.tres. Mantener ESPACIO 1 s salta la llegada.
## Mientras dura la llegada el reloj de la misión (MissionClock) está detenido.

const TIMINGS_PATH := "res://Content/Data/intro_timings.tres"
const AssetFolder := preload("res://scripts/asset_folder.gd")
## El auto viene por la calle que sube hasta el arco azul del sur (x = -20), entra al patio y se detiene en CAR_STOP (centro-sur),
## mirando al noreste. El recorrido es una recta hasta ARCH_IN y una curva (Bézier cuadrática) hasta CAR_STOP.
const CAR_START := Vector3(-20.0, 0.0, 125.0)
const ARCH_IN := Vector3(-20.0, 0.0, 34.0)
const CAR_TURN := Vector3(-20.0, 0.0, 28.0)
const CAR_STOP := Vector3(-6.0, 0.0, 20.0)
## Dónde queda Nash al bajar (junto a la puerta trasera izquierda) y a dónde camina: sale por ese lado (VIA_POS) hasta EXIT_POS.
const DOOR_POS := Vector3(-6.75, 0.0, 18.7)  # puerta trasera IZQUIERDA (lado noroeste): Nash baja por ahí
const VIA_POS := Vector3(-5.6, 0.0, 16.9)  # y = 0: la altura de la colisión (con 0.1 la física lo hundía al terminar la llegada)
const EXIT_POS := Vector3(-3.0, 0.0, 14.5)
## Si Nash se pasa de la raya (sigue de largo por la avenida o cruza al otro lado), un fundido corto lo deja junto a Wilmer, mirándolo,
## y Wilmer le grita que que tiene que volver con él (TERM_REGRESA_1 / 2, se alternan).
const RETURN_POS := Vector3(-30.0, 0.1, 43.7)
const WILMER_POS := Vector3(-33.5, 0.0, 46.85)
const RETURN_COOLDOWN := 4.0
## Si Nash entra al pasaje del mercado (norte) vuelve aquí, en la boca, de cara al patio (sur).
const PASSAGE_RETURN_POS := Vector3(-1.0, 0.1, -9.0)
## Al recibir el control Nash y la cámara miran al sur (+Z): de frente a los autos estacionados, los cobradores, los pasajeros, el
## quiosco y la boletería, con el arco azul de salida a la derecha (así se ve de una vez qué hay que hacer: tomar el taxi de la salida).
const START_YAW := 0.65  # hacia el noroeste: los buses, los cobradores y los quioscos
const DOOR_OPEN_DEGREES := 72.0
## Cuánto sube el modelo de cada personaje en esta escena (el concreto mojado del patio llega a 0.05 m, las puddles a 0.065).
const FOOT_LIFT := 0.06

var timings: Resource
var arrival_running := false
## La llegada ya se reprodujo (lo comprueban las pruebas).
var arrival_done := false
## El auto negro ya se fue (lo comprueban las pruebas).
var car_left := false

var _look := Vector3.ZERO
## Zoom de la cámara de la llegada hacia la de juego (ver `_start_dolly`).
var _dolly := false
var _dolly_time := 0.0
var _dolly_len := 1.0
var _dolly_from := Transform3D.IDENTITY
var _dolly_fov := 56.0
var _end_yaw := START_YAW
## Cuántas veces lo regresaron (lo comprueban las pruebas) y si hay un regreso en curso.
var returns := 0
var _returning := false
var _return_cooldown := 0.0
## Recorrido del auto muestreado: posiciones y largo acumulado.
var _path: PackedVector3Array = PackedVector3Array()
var _path_len: PackedFloat32Array = PackedFloat32Array()

@onready var _player: CharacterBody3D = $Player
@onready var _arrival_cam: Camera3D = $ArrivalCam
@onready var _car: Node3D = $BlackCar
## El motor del auto negro (sonido con posición pegado al auto) mientras dura la llegada.
var _car_engine: AudioStreamPlayer3D
## Copia de la lluvia del jugador que cae durante la llegada mientras Nash sigue dentro del auto (oculto, y su lluvia con él).
var _arrival_rain: GPUParticles3D
@onready var _door: Node3D = $BlackCar/RearDoor


func _init() -> void:
	# El patio, la avenida y las veredas se ven 4-8 cm por encima de la colisión: los pies de los personajes (Nash, cobradores,
	# peatones, Wilmer) suben esa altura (ver CharacterModel._apply_foot_lift) para no hundirse en el piso.
	set_meta(&"foot_lift", FOOT_LIFT)


func _ready() -> void:
	timings = load(TIMINGS_PATH)
	super._ready()
	DialogueManager.node_finished.connect(_on_node_finished)
	DialogueManager.node_started.connect(_on_node_started)
	_car.visible = false
	_build_path()
	_face_start()
	_ambient_sound()
	_hug_avenue_path()
	for car in get_tree().get_nodes_in_group("traffic_cars"):
		if is_ancestor_of(car) and car.has_signal("blocked_by_player"):
			car.blocked_by_player.connect(_on_blocked_by_player)
	Cheats.activated.connect(func(_code: String, _effect: String) -> void: _refresh_cheat_car())
	_refresh_cheat_car()
	if GameFlow.consume_arrival():
		_arrival()


## Línea de tiempo (s): el auto llega -> pausa -> la puerta abre -> Nash baja y camina -> el auto se va -> título.
func _arrival() -> void:
	arrival_running = true
	GameFlow.cinematic_lock = true
	GameFlow.set_hud_visible(false)
	GameFlow.begin_cinematic(_skip_arrival)
	MissionClock.hold = true
	var arrive: float = timings.car_arrive_seconds
	var opens: float = arrive + timings.door_pause
	var walk0: float = opens + timings.door_open_seconds * 0.6
	var leave0: float = walk0 + timings.car_leave_delay
	# Nash baja caminando a la misma velocidad (y con el mismo paso) que cuando el jugador lo controla.
	var walk_secs: float = (DOOR_POS.distance_to(VIA_POS) + VIA_POS.distance_to(EXIT_POS)) / maxf(float(_player.speed), 0.1)
	var total: float = maxf(walk0 + walk_secs, leave0 + timings.car_leave_seconds)

	_car.visible = true
	_place_car(0.0)
	_door.rotation_degrees.y = 0.0
	_player.visible = false
	_start_arrival_rain()  # llueve desde el primer cuadro, aunque Nash (y su lluvia) siga oculto en el auto
	_player.scripted_motion = true
	_player.global_position = DOOR_POS
	var face: Vector3 = VIA_POS - DOOR_POS
	_player.get_node("Visual").rotation.y = atan2(-face.x, -face.z)
	_arrival_cam.make_current()
	_look = CAR_START + Vector3(0.0, 1.0, 0.0)

	var elapsed := 0.0
	_car_engine = Sfx.attach_loop_3d(_car, "engine_idle", 0.0, 1.25, 80.0, 8.0)
	var squealed := false
	var stopped_sound := false
	var door_opened := false
	var door_closed := false
	while elapsed < total and arrival_running:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		elapsed += delta
		# sonido del auto: llega y frena (chirrido y golpe suave), la puerta se abre y se cierra, se va en reversa acelerando
		if _car_engine != null:
			_car_engine.pitch_scale = lerpf(1.25, 0.82, clampf(elapsed / maxf(arrive, 0.01), 0.0, 1.0)) if elapsed < leave0 					else lerpf(0.82, 1.9, clampf((elapsed - leave0) / maxf(float(timings.car_leave_seconds), 0.01), 0.0, 1.0))
		if not squealed and elapsed >= arrive * 0.4:
			squealed = true
			Sfx.play_on(_car, "car_brake_squeal", -2.0, 1.0, 70.0)
		if not stopped_sound and elapsed >= arrive:
			stopped_sound = true
			Sfx.play_on(_car, "car_stop_thud", -2.0, 1.0, 50.0)
		if not door_opened and elapsed >= opens:
			door_opened = true
			Sfx.play_on(_car, "car_door_open", 0.0, 1.0, 40.0)
		if not door_closed and elapsed >= leave0 - 0.4:
			door_closed = true
			Sfx.play_on(_car, "car_door_close", 0.0, 1.0, 40.0)
		# 1. el auto entra y frena suave
		if elapsed < arrive:
			var t := elapsed / arrive
			_place_car(1.0 - pow(1.0 - t, 2.4))
		# 2. la puerta de atrás se abre; 3. al cerrar, el auto arranca en reversa
		var open_t := clampf((elapsed - opens) / maxf(float(timings.door_open_seconds), 0.01), 0.0, 1.0)
		var close_t := clampf((elapsed - leave0 + 0.4) / 0.5, 0.0, 1.0)
		_door.rotation_degrees.y = DOOR_OPEN_DEGREES * smoothstep(0.0, 1.0, open_t) * (1.0 - smoothstep(0.0, 1.0, close_t))
		if elapsed >= leave0:
			var back := clampf((elapsed - leave0) / maxf(float(timings.car_leave_seconds), 0.01), 0.0, 1.0)
			_place_car(1.0 - back * back)  # acelera hacia atrás, por el mismo camino
		# Nash aparece con la puerta ya abierta y camina a su lugar
		if open_t > 0.5:
			if not _player.visible:
				_player.visible = true
				_set_rain(true)
				_stop_arrival_rain()
		if elapsed >= walk0:
			var walk := clampf((elapsed - walk0) / maxf(walk_secs, 0.01), 0.0, 1.0)
			var before := _player.global_position
			_player.global_position = _walk_point(walk)
			var step := _player.global_position - before
			if step.length() > 0.0005:  # mira hacia donde camina
				var visual := _player.get_node("Visual") as Node3D
				visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-step.x, -step.z), 1.0 - exp(-10.0 * delta))
			if _player.model != null:
				_player.model.walk_speed_scale = _player.MANUAL_WALK_SCALE  # mismo paso que al caminar con control
				_player.model.locomote(walk < 0.97, false)  # camina hasta su lugar y se queda en reposo
		# Una vez que Nash ya bajó, la cámara se acerca a él en un solo movimiento suave (zoom) hasta el punto de la cámara de juego:
		# dura lo que queda de la llegada y del título, y el control llega justo ahí, sin corte.
		if elapsed >= walk0 + 1.0 and not _dolly:
			_start_dolly((total - elapsed) + timings.title_delay + timings.title_fade_in + timings.title_hold + timings.title_fade_out)
		# La cámara (fija) sigue con la mirada al auto y después a Nash
		var target: Vector3 = _car.global_position + Vector3(0.0, 1.0, 0.0)
		if _player.visible:
			target = _player.global_position + Vector3(0.0, 1.2, 0.0)
			if elapsed >= leave0 + 1.0:  # el auto se aleja: la cámara se queda con Nash
				target = _player.global_position + Vector3(0.0, 1.3, 0.0)
		_look = _look.lerp(target, 1.0 - exp(-3.5 * delta))
		if not _dolly:
			_arrival_cam.look_at(_look, Vector3.UP)
	if not arrival_running:
		return
	_hide_car()
	await _wait(timings.title_delay)
	if not arrival_running:
		return
	if GameFlow.title_cards != null:
		await GameFlow.title_cards.play_card(DialogueManager.game_title, "game_title",
			timings.title_fade_in, timings.title_hold, timings.title_fade_out)
	if arrival_running:
		_end_arrival()


## El primer encuentro con Wilmer se filma como una escena: los dos se miran de frente a ~2 m (Wilmer se endereza del taxi y se
## vuelve hacia Nash) y la cámara va por líneas: Nash de tres cuartos, el pensamiento de Wilmer solo en plano medio, y sus frases
## por encima del hombro de Nash con el taxi de fondo. Los tiempos son los de siempre (nada se alarga).
const TAXI_TALK_DISTANCE := 2.0
## (La variante TARDE, "Ya es tarde, mister", es Wilmer, Nash, Wilmer: sin pensamiento, todo sobre el hombro.)
const TAXI_SHOT_PLAN := ["", "front_left", "", "", ""]


func _on_node_started(node_id: String) -> void:
	if node_id != "TERM_TAXI" and node_id != "TERM_TAXI_TARDE":
		return
	var wilmer := get_node_or_null("Wilmer") as Node3D
	if wilmer == null:
		return
	var apart := _player.global_position - wilmer.global_position
	apart.y = 0.0
	if apart.length() < 0.5:
		apart = Vector3(0.0, 0.0, -1.0)
	if apart.length() > TAXI_TALK_DISTANCE + 0.6:  # demasiado lejos para hablar: se acerca a la marca de conversación
		var mark := wilmer.global_position + apart.normalized() * TAXI_TALK_DISTANCE
		_player.global_position = Vector3(mark.x, _player.global_position.y, mark.z)
		_player.velocity = Vector3.ZERO
		apart = _player.global_position - wilmer.global_position
		apart.y = 0.0
	wilmer.rotation.y = atan2(-apart.x, -apart.z)  # Wilmer mira a Nash
	(_player.get_node("Visual") as Node3D).rotation.y = atan2(apart.x, apart.z)  # y Nash a Wilmer
	var lean := wilmer.get_node_or_null("Lean") as Node3D
	if lean != null:  # se despega del taxi
		create_tween().tween_property(lean, "rotation_degrees:x", 0.0, 0.5)
	DialogueCamera.pairs = {"WILMER": "NASH", "NASH": "WILMER"}  # plano y contraplano sobre el hombro del otro
	DialogueCamera.shot_plan = TAXI_SHOT_PLAN if node_id == "TERM_TAXI" else []


## Al terminar TERM_TAXI se pasa directo al viaje (sin escena de subir al taxi): fundido a negro y la escena del taxi.
func _on_node_finished(node_id: String) -> void:
	if node_id == "TERM_TAXI_FIN" or node_id == "TERM_TAXI_TARDE":  # TERM_TAXI -> TERM_TAXI_DATO (Visión + dato de Akerlof) -> TERM_TAXI_FIN
		DialogueCamera.pairs = {}
		DialogueCamera.shot_plan = []
		_board_taxi()


## Con un truco de vehículo (CAMIONAZO, TOYOTITA...) el auto elegido aparece afuera del terminal, estacionado en la orilla de la
## avenida (junto al taxi de Wilmer, mirando al oeste como el carril norte, sin tocar los carriles de los autos). Con E se pasa
## directo a manejarlo: no hay charla con Wilmer. WILMERVUELVE lo quita y vuelve el taxi de Wilmer.
const CHEAT_CAR_POS := Vector3(-19.0, 0.0, 48.6)
## Hasta dónde llegan las carpas de la vereda (StallW/StallE de dev/build_terminal_town.gd: alero y cuerdas); el vehículo queda
## por delante con este margen (el bus de CAMIONAZO, de 10.6 m, se metía bajo el alero de la carpa amarilla del este).
const STALLS_FRONT_Z := 48.2
const STALLS_CLEARANCE := 0.3
## Medio largo y medio ancho de cada vehículo (los mismos de taxi_level.gd: VEHICLE_BODY).
const CHEAT_CAR_HALF := {"bus": Vector2(5.3, 1.3), "toyota": Vector2(2.6, 0.97), "negro": Vector2(2.25, 0.88), "wilmer": Vector2(2.1, 0.88), "combi": Vector2(2.4, 0.95)}
var _cheat_car: Node3D


func _refresh_cheat_car() -> void:
	if _cheat_car != null:
		_cheat_car.queue_free()
		_cheat_car = null
	var wilmer_zone := get_node_or_null("InteractTaxi") as Area3D
	var driving := Cheats.nash_drives()
	if wilmer_zone != null:  # sin el truco se habla con Wilmer; con él, no
		wilmer_zone.monitoring = not driving
		if driving:
			GameFlow.hide_prompt()
	if not driving:
		return
	var effect: String = Cheats.vehicle
	var model_path := "res://scenes/models/%s.scn" % str(Cheats.VEHICLE_MODEL.get(effect, "taxi"))
	if not ResourceLoader.exists(model_path):
		return
	var half: Vector2 = CHEAT_CAR_HALF.get(effect, Vector2(2.1, 0.9))
	_cheat_car = Node3D.new()
	_cheat_car.name = "CheatCar"
	add_child(_cheat_car)
	_cheat_car.global_position = Vector3(CHEAT_CAR_POS.x, CHEAT_CAR_POS.y, maxf(CHEAT_CAR_POS.z, STALLS_FRONT_Z + half.y + STALLS_CLEARANCE))
	_cheat_car.rotation_degrees.y = 90.0  # la trompa al oeste, como el carril norte de la avenida
	_cheat_car.add_child((load(model_path) as PackedScene).instantiate())
	var body := StaticBody3D.new()  # sólido: Nash no lo atraviesa
	var box := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(half.y * 2.0, 1.6, half.x * 2.0)
	box.shape = shape
	box.position = Vector3(0.0, 0.8, 0.0)
	body.add_child(box)
	_cheat_car.add_child(body)
	var zone := Area3D.new()
	zone.name = "InteractCheatCar"
	zone.set_script(load("res://scripts/interactable.gd"))
	zone.set("prompt_text", "Subir al vehículo")
	var zone_shape := CollisionShape3D.new()
	var zone_box := BoxShape3D.new()
	zone_box.size = Vector3(half.y * 2.0 + 3.0, 3.0, half.x * 2.0 + 3.0)
	zone_shape.shape = zone_box
	zone_shape.position = Vector3(0.0, 1.5, 0.0)
	zone.add_child(zone_shape)
	_cheat_car.add_child(zone)
	zone.connect("interacted", func(_who: Node3D) -> void: _board_taxi())


func _board_taxi() -> void:
	Sfx.play("car_door_close", -3.0)
	GameFlow.cinematic_lock = true
	GameFlow.set_hud_visible(false)
	_player.scripted_motion = true
	await GameFlow.screen_to_black(0.6)
	GameFlow.set_state(GameFlow.State.TAXI)


## Sonidos fijos del patio: el chisporroteo de la parrilla de la anticuchera y un bus con el motor al ralentí.
func _ambient_sound() -> void:
	Sfx.attach_loop_3d(get_node_or_null("AnticuchoStandGroup") as Node3D, "sizzle", -7.0, 1.0, 16.0, 3.0)
	Sfx.attach_loop_3d(get_node_or_null("BusNW1") as Node3D, "engine_diesel", -17.0, 0.75, 30.0, 5.0)
	_ticket_radio()
	_market_cumbia()


## Frases de quien maneja cuando Nash se le para delante (TERM_CRUZA_*: CHOFER en los autos, COBRADOR_BUS en los buses); van
## rotando por tipo para no repetir seguido y hay una pausa entre reclamos. Si Nash se queda plantado el auto vuelve a reclamar
## (TrafficCar.BLOCKED_COMPLAIN_EVERY), cada vez con un bocinazo más largo.
const CRUZA_COOLDOWN := 4.0
var _cruza_last := -100.0
var _cruza_next := {"CHOFER": 0, "COBRADOR_BUS": 0}


func _on_blocked_by_player(car: Node3D) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _cruza_last < CRUZA_COOLDOWN or DialogueManager.is_playing() or GameFlow.is_player_locked() or not arrival_done:
		if arrival_done and car.has_method("retry_complaint"):
			car.retry_complaint(maxf(CRUZA_COOLDOWN - (now - _cruza_last), 0.0) + 0.3)  # el reclamo no se pierde: reintenta apenas se pueda
		return
	var speaker := "COBRADOR_BUS" if str(car.get_meta("kind", "car")) == "bus" else "CHOFER"
	_say_cruza(speaker, car.global_position, int(car.get("complaints")) > 1)  # ya le reclamó y Nash sigue ahí: bocinazo largo


## Reproduce un reclamo (`speaker`: CHOFER o COBRADOR_BUS) con su bocinazo desde `at`; false si no hay frases de ese hablante.
func _say_cruza(speaker: String, at: Vector3, insisting: bool) -> bool:
	var options: Array[String] = []
	var i := 1
	while DialogueManager.has_node_id("TERM_CRUZA_%02d" % i):
		var node: Dictionary = DialogueManager.nodes["TERM_CRUZA_%02d" % i]
		if str((node.get("lines", [{}]) as Array)[0].get("speaker", "")) == speaker:
			options.append("TERM_CRUZA_%02d" % i)
		i += 1
	if options.is_empty():
		return false
	_cruza_last = Time.get_ticks_msec() / 1000.0
	var pick: String = options[int(_cruza_next[speaker]) % options.size()]
	_cruza_next[speaker] = int(_cruza_next[speaker]) + 1
	Sfx.play_3d("horn_long" if insisting else "horn", at, -2.0 if insisting else -3.0, randf_range(0.92, 1.05), 60.0)
	DialogueManager.play_node(pick)
	return true


## Los buses estacionados del patio (con la trompa al patio): si Nash se queda plantado delante, su cobrador le reclama con las mismas voces que
## los buses de la avenida (COBRADOR_BUS de TERM_CRUZA_*). Un cronómetro por bus: a `PARKED_BLOCK_AFTER` s el primer reclamo y luego cada
## `PARKED_BLOCK_EVERY` s mientras siga ahí.
const PARKED_BUSES := ["BusNW1", "BusNW2", "BusW3"]
const PARKED_BUS_HALF_LENGTH := 5.75
const PARKED_BLOCK_AFTER := 1.1
const PARKED_BLOCK_EVERY := 5.5
const PARKED_ZONE_DEPTH := 4.5  # hasta dónde delante de la trompa cuenta como "plantado delante"
var _parked_state := {}  # nombre del bus -> {"time": s plantado, "complaints": reclamos hechos}


func _update_parked_buses(delta: float) -> void:
	if not arrival_done or _player == null:
		return
	for bus_name: String in PARKED_BUSES:
		var bus := get_node_or_null(bus_name) as Node3D
		if bus == null:
			continue
		var state: Dictionary = _parked_state.get(bus_name, {"time": 0.0, "complaints": 0})
		var local: Vector3 = bus.global_transform.affine_inverse() * _player.global_position
		var in_front := absf(local.x) < 2.6 and local.z < -PARKED_BUS_HALF_LENGTH + 0.3 and local.z > -PARKED_BUS_HALF_LENGTH - PARKED_ZONE_DEPTH
		if not in_front:
			state["time"] = 0.0
			state["complaints"] = 0
			_parked_state[bus_name] = state
			continue
		state["time"] = float(state["time"]) + delta
		var due: float = PARKED_BLOCK_AFTER + int(state["complaints"]) * PARKED_BLOCK_EVERY
		var now := Time.get_ticks_msec() / 1000.0
		if float(state["time"]) >= due and now - _cruza_last >= CRUZA_COOLDOWN and not DialogueManager.is_playing() and not GameFlow.is_player_locked():
			state["complaints"] = int(state["complaints"]) + 1
			_say_cruza("COBRADOR_BUS", bus.global_position + Vector3(0.0, 1.5, 0.0), int(state["complaints"]) > 1)
		_parked_state[bus_name] = state


## La avenida sube al oeste desde x = -40 con un quiebre (TerminalTown.grade): la curva del tráfico, con puntos cada 8 m, redondeaba
## ese quiebre y los autos pasaban hasta 0.6 m sobre el asfalto. Se rehace con un punto cada 2 m a la altura exacta de la calzada en
## los dos carriles rectos (los retornos en U, fuera de la vista, quedan como estaban).
const AVENUE_GRADE_START := 40.0
const AVENUE_GRADE_SLOPE := 0.404
const AVENUE_LANES_Z := [56.0, 61.0]


func _hug_avenue_path() -> void:
	var path := get_node_or_null("AvenueTraffic") as Path3D
	if path == null or path.curve == null:
		return
	var old := path.curve
	var length := old.get_baked_length()
	var points: Array[Vector3] = []
	var offset := 0.0
	while offset < length - 1.0:
		var p := old.sample_baked(offset)
		for lane_z: float in AVENUE_LANES_Z:
			if absf(p.z - lane_z) < 0.05:
				p.y = 0.04 + AVENUE_GRADE_SLOPE * maxf(0.0, -p.x - AVENUE_GRADE_START)
		points.append(p)
		offset += 2.0
	var curve := Curve3D.new()
	curve.bake_interval = old.bake_interval
	var n := points.size()
	for i in n + 1:
		var handle := (points[(i + 1) % n] - points[(i - 1 + n) % n]) / 6.0
		curve.add_point(points[i % n], -handle, handle)
	path.curve = curve


## Una radio vieja en la boletería: cumbia y, entre canción y canción, el locutor con las noticias de la huelga
## (assets/audio/music/radio_terminal.ogg, de Tools/generate_radio.py). Se oye clara al acercarse y se pierde a ~22 m.
func _ticket_radio() -> void:
	var office := get_node_or_null("TicketOffice") as Node3D
	var path := AssetFolder.find_file("res://assets/audio/music", "radio_terminal", AssetFolder.AUDIO_EXTS)
	if office == null or path == "" or DisplayServer.get_name() == "headless":
		return
	var radio := AudioStreamPlayer3D.new()
	radio.name = "Radio"
	radio.stream = AssetFolder.looped(AssetFolder.load_audio(path))
	radio.position = Vector3(0.0, 0.4, 1.7)  # en la ventana, hacia el patio
	radio.volume_db = -6.0
	radio.unit_size = 4.0
	radio.max_distance = 22.0
	radio.attenuation_filter_cutoff_hz = 3500.0  # de lejos suena apagada, como una radio de verdad
	radio.bus = Sfx.BUS_AMBIENT
	radio.add_to_group(GameSettings.RADIO_GROUP)  # "Radio y música" de OPCIONES la pausa
	office.add_child(radio)
	radio.play(randf() * 60.0)
	GameSettings.sync_music_mute()


## La feria del pasaje del norte tiene su parlante: la misma cumbia que pone Wilmer en el taxi (radio PASCO CHICHA,
## assets/audio/music/radio_cumbia.ogg) a todo volumen desde un puesto. Fuerte en la boca del pasaje, se apaga hacia el patio; suena
## por el bus "Parlante" (un parlante barato: sin graves ni brillo, un poco saturado, con el eco entre los edificios).
const MARKET_SPEAKER_POS := Vector3(2.6, 2.4, -24.0)  # sobre el toldo del primer puesto del lado este, mirando a la boca
const MARKET_BUS := "Parlante"


func _market_cumbia() -> void:
	var path := AssetFolder.find_file("res://assets/audio/music", "radio_cumbia", AssetFolder.AUDIO_EXTS)
	if path == "" or DisplayServer.get_name() == "headless":
		return
	_ensure_market_bus()
	GameSettings.sync_music_mute()
	var speaker := Node3D.new()
	speaker.name = "MarketSpeaker"
	add_child(speaker)
	speaker.position = MARKET_SPEAKER_POS
	speaker.rotation.y = deg_to_rad(-20.0)
	var cabinet := MeshInstance3D.new()  # la caja negra del parlante con su rejilla
	var box := BoxMesh.new()
	box.size = Vector3(0.42, 0.62, 0.34)
	cabinet.mesh = box
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.055)
	black.roughness = 0.7
	cabinet.material_override = black
	speaker.add_child(cabinet)
	var grill := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.15
	cone.bottom_radius = 0.15
	cone.height = 0.02
	grill.mesh = cone
	grill.rotation.x = PI / 2.0
	grill.position = Vector3(0.0, -0.06, 0.175)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.16, 0.16, 0.17)
	grey.roughness = 0.95
	grill.material_override = grey
	speaker.add_child(grill)
	var player := AudioStreamPlayer3D.new()
	player.name = "Cumbia"
	player.stream = AssetFolder.looped(AssetFolder.load_audio(path))
	player.volume_db = 2.0
	player.unit_size = 7.0
	player.max_distance = 48.0
	player.attenuation_filter_cutoff_hz = 2800.0  # desde el patio llega apagada, entre los puestos y los edificios
	player.bus = MARKET_BUS
	speaker.add_child(player)
	player.play(randf() * 60.0)


func _ensure_market_bus() -> void:
	if AudioServer.get_bus_index(MARKET_BUS) != -1:
		return
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, MARKET_BUS)
	AudioServer.set_bus_send(bus, Sfx.BUS_AMBIENT)
	var high := AudioEffectHighPassFilter.new()
	high.cutoff_hz = 160.0
	var low := AudioEffectLowPassFilter.new()
	low.cutoff_hz = 7000.0
	var drive := AudioEffectDistortion.new()
	drive.mode = AudioEffectDistortion.MODE_OVERDRIVE
	drive.drive = 0.18
	drive.post_gain = -2.0
	var room := AudioEffectReverb.new()
	room.room_size = 0.45
	room.damping = 0.6
	room.wet = 0.14
	room.dry = 0.95
	for effect: AudioEffect in [high, low, drive, room]:
		AudioServer.add_bus_effect(bus, effect)


func _wait_free(seconds: float) -> void:
	var t := 0.0
	while t < seconds and is_inside_tree():
		await get_tree().process_frame
		t += get_process_delta_time()


func _process(delta: float) -> void:
	_return_cooldown = maxf(_return_cooldown - delta, 0.0)
	_update_parked_buses(delta)
	if _dolly:
		_dolly_time += delta
		var t := smoothstep(0.0, 1.0, clampf(_dolly_time / maxf(_dolly_len, 0.01), 0.0, 1.0))
		var game_cam := _player.get_node("CameraYaw/CameraPitch/Arm/Camera3D") as Camera3D
		var goal := game_cam.global_transform  # la cámara de juego sigue a Nash mientras camina: el destino se mueve con él
		var turn := _dolly_from.basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), t)
		# trayectoria curva: se abre hacia un lado a mitad de camino y se cierra doblando hasta el punto de juego
		var line := goal.origin - _dolly_from.origin
		var side := Vector3(line.z, 0.0, -line.x).normalized() * sin(t * PI) * minf(line.length() * 0.3, 3.0)
		_arrival_cam.global_transform = Transform3D(Basis(turn), _dolly_from.origin.lerp(goal.origin, t) + side)
		_arrival_cam.fov = lerpf(_dolly_fov, game_cam.fov, t)
		# la cámara de juego va sobre el hombro (h_offset): se mezcla durante todo el zoom para que al ceder el control no haya salto lateral
		_arrival_cam.h_offset = lerpf(0.0, game_cam.h_offset, t)
		_arrival_cam.v_offset = lerpf(0.0, game_cam.v_offset, t)


## Empieza el zoom de la cámara fija de la llegada hacia la cámara de juego (dura `seconds`).
func _start_dolly(seconds: float) -> void:
	_dolly = true
	# El zoom llega con la cámara detrás de Nash, mirando hacia donde él terminó de caminar (la cámara en que queda al bajar):
	var heading := VIA_POS - EXIT_POS
	_end_yaw = atan2(heading.x, heading.z)
	(_player.get_node("CameraYaw") as Node3D).rotation.y = _end_yaw
	_dolly_time = 0.0
	_dolly_len = seconds
	_dolly_from = _arrival_cam.global_transform
	_dolly_fov = _arrival_cam.fov


## Regresa a Nash junto a Wilmer: pantalla negra con lo que piensa Nash ("tengo que volver con don Wilmer", con su voz), y al volver la
## imagen ya está de frente a Wilmer.
func send_back(kind := "avenue") -> void:
	if _returning or _return_cooldown > 0.0 or arrival_running or GameFlow.is_cinematic() or GameFlow.choice_lock:
		return
	_returning = true
	GameFlow.cinematic_lock = true
	Sfx.play("whoosh_soft", -8.0)
	await GameFlow.screen_to_black(0.3)
	if not is_inside_tree():
		return
	DialogueManager.stop_dialogue()
	var target := RETURN_POS
	var toward := WILMER_POS - RETURN_POS
	var prefix := "TERM_REGRESA_"
	if kind == "passage":  # el mercado del norte: Nash vuelve a la boca y mira al patio
		target = PASSAGE_RETURN_POS
		toward = Vector3(0.0, 0.0, 1.0)
		prefix = "TERM_PASAJE_"
	_player.global_position = target
	_player.velocity = Vector3.ZERO
	var yaw := atan2(-toward.x, -toward.z)
	(_player.get_node("CameraYaw") as Node3D).rotation.y = yaw
	(_player.get_node("Visual") as Node3D).rotation.y = yaw
	returns += 1
	var node_id := "%s%d" % [prefix, 1 + (returns - 1) % 2]
	var layer := CanvasLayer.new()  # pantalla negra con el texto, por encima de todo
	layer.layer = 90
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	var label := Label.new()
	label.text = str(DialogueManager.nodes[node_id]["lines"][0]["text"])
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 38)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.add_child(label)
	add_child(layer)
	DialogueManager.play_node(node_id)
	while DialogueManager.current_node_id == node_id and is_inside_tree():
		await get_tree().process_frame
	layer.queue_free()
	if GameFlow.time_up or not is_inside_tree():  # llegó la medianoche durante el regreso: el negro y el bloqueo son suyos
		_returning = false
		return
	await GameFlow.screen_from_black(0.3)
	GameFlow.cinematic_lock = false
	_return_cooldown = RETURN_COOLDOWN
	_returning = false


## La lluvia que sigue al jugador (Player/Rain).
func _set_rain(on: bool) -> void:
	var rain := _player.get_node_or_null("Rain") as GPUParticles3D
	if rain != null:
		rain.emitting = on


## La lluvia del jugador cuelga de Nash: oculto él, se oculta ella. Mientras está en el auto cae una copia en su lugar.
func _start_arrival_rain() -> void:
	var rain := _player.get_node_or_null("Rain") as GPUParticles3D
	if rain == null or _arrival_rain != null:
		return
	_arrival_rain = rain.duplicate() as GPUParticles3D
	add_child(_arrival_rain)
	_arrival_rain.global_transform = rain.global_transform
	_arrival_rain.emitting = true
	_arrival_rain.restart()  # con su preprocess ya cae a pleno
	rain.emitting = true
	rain.restart()


## Al aparecer Nash su lluvia toma el relevo: la copia deja de emitir y sus gotas terminan de caer (o se quita ya).
func _stop_arrival_rain(now := false) -> void:
	if _arrival_rain == null:
		return
	_arrival_rain.emitting = false
	if now:
		_arrival_rain.queue_free()
		_arrival_rain = null
		return
	var drop := _arrival_rain
	_arrival_rain = null
	get_tree().create_timer(drop.lifetime + 0.2).timeout.connect(drop.queue_free)


func _build_path() -> void:
	_path = PackedVector3Array([CAR_START, ARCH_IN])
	for i in range(1, 25):
		var t := float(i) / 24.0
		_path.append(ARCH_IN.lerp(CAR_TURN, t).lerp(CAR_TURN.lerp(CAR_STOP, t), t))
	_path_len = PackedFloat32Array([0.0])
	for i in range(1, _path.size()):
		_path_len.append(_path_len[i - 1] + _path[i].distance_to(_path[i - 1]))


## Pone el auto a la fracción `f` (0 = lejos, 1 = estacionado) del recorrido, con el frente hacia donde avanza.
func _place_car(f: float) -> void:
	if _path.is_empty():
		_build_path()
	var dist := clampf(f, 0.0, 1.0) * _path_len[_path_len.size() - 1]
	var i := 1
	while i < _path.size() - 1 and _path_len[i] < dist:
		i += 1
	var seg := maxf(_path_len[i] - _path_len[i - 1], 0.001)
	var k := clampf((dist - _path_len[i - 1]) / seg, 0.0, 1.0)
	_car.position = _path[i - 1].lerp(_path[i], k)
	var tangent := _path[i] - _path[i - 1]
	_car.rotation.y = atan2(-tangent.x, -tangent.z)


## Camino de Nash al bajar: de la puerta a VIA_POS (por delante del parachoques) y de ahí a EXIT_POS; `t` de 0 a 1 por distancia.
func _walk_point(t: float) -> Vector3:
	var first := DOOR_POS.distance_to(VIA_POS)
	var second := VIA_POS.distance_to(EXIT_POS)
	var dist := clampf(t, 0.0, 1.0) * (first + second)
	if dist <= first:
		return DOOR_POS.lerp(VIA_POS, dist / maxf(first, 0.001))
	return VIA_POS.lerp(EXIT_POS, (dist - first) / maxf(second, 0.001))


func _skip_arrival() -> void:
	if not arrival_running:
		return
	arrival_running = false
	if GameFlow.title_cards != null:
		GameFlow.title_cards.cancel()
	_hide_car()
	_player.global_position = EXIT_POS
	_end_arrival()


func _hide_car() -> void:
	if is_instance_valid(_car_engine):
		_car_engine.queue_free()
	_car.visible = false
	_place_car(0.0)
	car_left = true


## Nash y la cámara de juego miran hacia START_YAW (el modelo de Nash mira a -Z con rotación 0).
func _face_start() -> void:
	(_player.get_node("CameraYaw") as Node3D).rotation.y = START_YAW
	(_player.get_node("Visual") as Node3D).rotation.y = START_YAW


func _end_arrival() -> void:
	arrival_running = false
	var zoomed := _dolly
	_dolly = false
	arrival_done = true
	if not zoomed:  # tras el zoom se juega desde la cámara en que quedó Nash al bajar (sin giro)
		_face_start()
	_set_rain(true)
	_stop_arrival_rain(true)
	_player.visible = true
	_player.scripted_motion = false
	(_player.get_node("CameraYaw/CameraPitch/Arm/Camera3D") as Camera3D).make_current()
	GameFlow.cinematic_lock = false
	GameFlow.set_hud_visible(true)
	GameFlow.end_cinematic()
	MissionClock.hold = false


func _wait(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds and arrival_running:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
