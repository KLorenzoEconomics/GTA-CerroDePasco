extends "res://scripts/level.gd"
## VUELTA AL TAJO (minijuego desbloqueable): 3 vueltas contrarreloj a un circuito cerrado en el borde del tajo.
## Reutiliza el auto arcade del taxi (arcade_car.gd) sobre un RoadModel del circuito (race_track.gd; dev/build_race.gd arma la escena).
##
## Fases: SELECT (elegir vehículo; el auto gira detrás) → COUNTDOWN (3-2-1) → RACING → FINISHED (resultado).
## Reglas: 8 puertas de control por vuelta que hay que pasar EN ORDEN y luego la meta; cada vuelta se mide con el cruce exacto de la meta
## (interpolado dentro del paso de física). R vuelve al último punto de control (quieto, centrado). Esc abre la pausa (que también vuelve al menú).
## Al terminar se guarda el récord (race_save.gd), se da una medalla según el vehículo y, si es récord, se guarda el fantasma
## de la carrera (posición del auto 30 veces por segundo) para correr contra él la próxima vez.
## El rival (Don Wilmer) va a velocidad constante por el otro carril.

signal phase_changed(new_phase: int)
signal gate_passed(index: int, lap: int)
signal lap_finished(number: int, seconds: float)
signal race_finished(result: Dictionary)

enum Phase { SELECT, COUNTDOWN, RACING, FINISHED }

const RaceTrack := preload("res://scripts/race/race_track.gd")
const RaceSave := preload("res://scripts/race/race_save.gd")
const RacePanel := preload("res://scripts/race/race_ui.gd")
const RoadModel := preload("res://scripts/road_model.gd")

## Plano fijo de la selección (× el tamaño de cámara del vehículo): distancia, altura, ángulo respecto a la trompa y cuánto se corre el auto
## a la derecha del cuadro (fracción de la distancia).
const SELECT_DISTANCE_BASE := 3.6
const SELECT_DISTANCE_PER_M := 1.0
const SELECT_HEIGHT := 1.9
const SELECT_AZIMUTH := 0.62
const SELECT_SHIFT := 0.23
const SELECT_MAX_SIDE := 5.0  # lo más que la cámara se aparta de costado del vehículo (m)

## Los vehículos de los códigos secretos (sin modelos nuevos): modelo, medidas de choque, cámara, faros y manejo.
const VEHICLES := {
	"taxi": {"label": "TAXI DE WILMER", "model": "taxi", "half": Vector2(2.1, 0.88), "lateral": 3.1, "cam": 1.0, "lights": -2.3, "seat": Vector3(-0.42, 0.27, 0.05), "driver_scale": 0.9,
		"max": 26.0, "accel": 15.0, "desc": "Ágil y equilibrado. El que conoce cada curva de Pasco."},
	"bus": {"label": "CAMIONAZO", "model": "bus", "half": Vector2(5.3, 1.3), "lateral": 2.7, "cam": 2.0, "lights": -5.3, "seat": Vector3(-0.78, 1.05, -4.1), "driver_scale": 1.0,
		"max": 22.5, "accel": 10.5, "desc": "Un bus interprovincial. Pesado y largo: cuesta mover cada tonelada."},
	"toyota": {"label": "CAMIONETA TOYOTA", "model": "auto_trafico", "half": Vector2(2.6, 0.97), "lateral": 3.0, "cam": 1.15, "lights": -2.6, "seat": Vector3(-0.43, 0.36, -0.15), "driver_scale": 0.88,
		"max": 27.5, "accel": 16.5, "desc": "La Hilux de la mina: potencia de sobra."},
	"combi": {"label": "COMBI ASESINA", "model": "combi", "half": Vector2(2.4, 0.95), "lateral": 3.0, "cam": 1.2, "lights": -2.5, "seat": Vector3(-0.45, 0.42, -1.35), "driver_scale": 1.0,
		"max": 24.5, "accel": 12.5, "desc": "Ruidosa, alta y con fama. Cuidado en las curvas."},
	"negro": {"label": "EL AUTO NEGRO", "model": "auto_negro", "half": Vector2(2.25, 0.88), "lateral": 3.1, "cam": 1.05, "lights": -2.3, "seat": Vector3(-0.42, 0.24, 0.0), "driver_scale": 0.82,
		"max": 27.0, "accel": 16.0, "desc": "El sedán que dejó a Nash en el terminal. Rápido y discreto."},
}
const ORDER := ["taxi", "bus", "toyota", "combi", "negro"]
const DRIVER_MODEL := "lucia"  # piloto por defecto
## Los pilotos que se pueden elegir al escoger vehículo: modelo, quién habla (los diálogos de la carrera son `RACE_<HABLANTE>_<EVENTO>_<n>`), ajuste de altura
## del asiento (la animación de manejar de cada uno pone la cadera a otra altura) y de tamaño (que quepa en el habitáculo).
const DRIVERS := {
	"lucia": {"label": "LUCÍA QUISPE", "role": "Secretaria general del sindicato", "model": "lucia", "speaker": "LUCIA", "dy": 0.0, "scale": 1.0},
	"nash": {"label": "JON NASH", "role": "Inversionista", "model": "nash", "speaker": "NASH", "dy": 0.0, "scale": 0.98},
	"wilmer": {"label": "DON WILMER", "role": "Taxista", "model": "wilmer", "speaker": "WILMER", "dy": 0.02, "scale": 0.98},
}
const DRIVER_ORDER := ["lucia", "nash", "wilmer"]
static var _last_driver := DRIVER_MODEL  # el último piloto elegido se recuerda mientras dura el juego

## Parrilla: el jugador a la izquierda y el rival, un poco adelante, a la derecha.
const GRID_S := 3.0
const GRID_D := -1.8
const RIVAL_S := 9.0
const RIVAL_D := 1.8
const COUNTDOWN_SECONDS := 3.0
const GO_SECONDS := 0.9
const MISS_DISTANCE := 30.0
## Más que esto (m) entre dos pasos de física no es manejar: se descarta (ver _update_gates).
const MAX_STEP := 10.0
const STUCK_SECONDS := 2.2
const GHOST_RATE := 30.0

@export var rival_enabled := true
@export var rival_speed := 19.0
@export_group("Cámara de persecución")
@export var cam_distance := 5.4
@export var cam_height := 1.7
@export var cam_stretch := 1.2
@export var cam_yaw_follow := 2.2
@export var cam_follow_velocity := 0.65
@export var cam_base_fov := 52.0
@export var cam_fov_gain := 14.0

var phase := Phase.SELECT
var vehicle := "taxi"
var track: RefCounted
var road: RefCounted
## Cronómetro de la carrera (s, desde el "¡YA!"), vuelta actual (0 = primera), siguiente puerta (0-7; 8 = la meta) y tiempos por vuelta.
var race_time := 0.0
var lap := 0
var next_cp := 0
var lap_times: Array[float] = []
var result: Dictionary = {}
var last_safe_s := GRID_S
var respawns := 0

var _model: Node3D
var _driver: Node3D
## Piloto elegido (clave de DRIVERS).
var driver := _last_driver
## La radio (se prende al arrancar la carrera).
var radio: TaxiRadio
var _cam_size := 1.0
var _cam_yaw := 0.0
var _cam_roll := 0.0
var _count_left := 0.0
var _last_count := -1
var _go_left := 0.0
var _prev_s := 0.0
var _lap_start := 0.0
var _stuck := 0.0
var _gates: Array[Node3D] = []
var _rec := PackedFloat32Array()
var _rec_accum := 0.0
var _ghost_frames := PackedFloat32Array()
var _ghost_vehicle := ""
var _finish_wait := 0.0

var ui: CanvasLayer
@onready var car: Node3D = $RaceCar
@onready var _cam: Camera3D = $ChaseCamera
@onready var _rain: Node3D = $Rain
@onready var _path: Path3D = $RacePath
@onready var _rival: Node3D = $Rival
@onready var _ghost: Node3D = $Ghost


func _enter_tree() -> void:
	GameSettings.set_race_scope(true)  # antes de armar la pantalla: sus interruptores son los de la carrera


func _exit_tree() -> void:
	GameSettings.set_race_scope(false)


func _ready() -> void:
	process_physics_priority = 100  # después del auto: lee su `s` ya actualizado en este paso
	super._ready()
	_ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON  # se coloca en `_physics_process`: se dibuja interpolado
	if not InputMap.has_action("race_respawn"):
		InputMap.add_action("race_respawn")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_R
		InputMap.action_add_event("race_respawn", key)
	track = RaceTrack.new()
	car.crash_once_per_contact = true  # un choque suena y abolla una sola vez por contacto
	road = RoadModel.new(_path.curve, 1.0)
	for i in RaceTrack.CHECKPOINTS:
		_gates.append(get_node("Gates/Gate%d" % i) as Node3D)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.set_protest(Sfx.SILENT_DB)
	ui = RacePanel.new()
	ui.name = "RaceUi"
	add_child(ui)
	ui.setup(self)
	radio = TaxiRadio.new()  # la radio del taxi: la rueda del ratón cambia de estación
	radio.name = "Radio"
	add_child(radio)
	car.crashed.connect(_on_car_crashed)
	apply_vehicle(vehicle)
	_reset_race()
	_cam_yaw = car.nose_yaw()
	_place_camera(0.0, true)
	set_phase(Phase.SELECT)


# ---------------------------------------------------------------- fases y vehículos

func set_phase(new_phase: int) -> void:
	phase = new_phase as Phase
	if _driver != null:
		_driver.visible = phase != Phase.SELECT
	_show_opponents()
	match phase:
		Phase.SELECT:
			ui.show_select()
		Phase.COUNTDOWN, Phase.RACING:
			ui.show_hud()
		Phase.FINISHED:
			ui.show_result(result)
	phase_changed.emit(phase)


## En la selección el auto se ve solo (el rival y el tráfico de la parrilla no se cruzan en el plano); al largar vuelven.
func _show_opponents() -> void:
	var visible_now := rival_enabled and phase != Phase.SELECT
	_rival.visible = visible_now
	for vehicle: Node3D in get_tree().get_nodes_in_group("race_traffic"):
		vehicle.visible = visible_now


func cycle_vehicle(step: int) -> void:
	if phase != Phase.SELECT:
		return
	var index := ORDER.find(vehicle)
	for tries in ORDER.size():  # los vehículos que los finales todavía no desbloquearon se saltan
		index = posmod(index + step, ORDER.size())
		if RaceSave.vehicle_unlocked(ORDER[index]):
			break
	apply_vehicle(ORDER[index])
	_reset_race()
	Sfx.play("ui_tick", -6.0)
	ui.refresh_select()


## Cambia de piloto (Lucía, Nash o Don Wilmer): el mismo vehículo, otro al volante.
func cycle_driver(step: int) -> void:
	if phase != Phase.SELECT:
		return
	driver = DRIVER_ORDER[posmod(DRIVER_ORDER.find(driver) + step, DRIVER_ORDER.size())]
	_last_driver = driver
	apply_vehicle(vehicle)
	_reset_race()
	Sfx.play("ui_tick", -6.0)
	ui.refresh_select()


## Pone el modelo, las medidas de choque y el manejo del vehículo (el taxi con Wilmer al volante o el modelo de un truco).
func apply_vehicle(id: String) -> void:
	vehicle = id if VEHICLES.has(id) else "taxi"
	var spec: Dictionary = VEHICLES[vehicle]
	var visual := car.get_node("Visual") as Node3D
	var taxi_model := visual.get_node("TaxiModel") as Node3D
	var driver_node := visual.get_node_or_null("Driver") as Node3D
	if _model != null:
		_model.free()
		_model = null
	if _driver != null:
		_driver.free()
		_driver = null
	var is_taxi: bool = spec["model"] == "taxi"
	taxi_model.visible = is_taxi
	if driver_node != null:
		driver_node.visible = false  # el que maneja es el piloto elegido (abajo), no el Wilmer fijo de la escena
	if not is_taxi:
		_model = (load("res://scenes/models/%s.scn" % spec["model"]) as PackedScene).instantiate() as Node3D
		_model.name = "RaceModel"
		visual.add_child(_model)
		VehicleLights.dress(_model, VehicleLights.Mode.ON)
	var who: Dictionary = DRIVERS[driver]
	_driver = (load("res://scenes/models/%s.scn" % who["model"]) as PackedScene).instantiate() as Node3D
	_driver.name = "RaceDriver"
	_driver.position = (spec["seat"] as Vector3) + Vector3(0.0, float(who["dy"]), 0.0)
	_driver.scale = Vector3.ONE * float(spec["driver_scale"]) * float(who["scale"])  # cabe en el habitáculo: con los pies en el piso y sin sacar la cabeza por el techo
	_driver.set("rest_anim", &"drive")
	_driver.set("talk_anim", &"drive")
	_driver.visible = phase != Phase.SELECT  # en la selección el auto se ve solo; el piloto aparece al largar
	visual.add_child(_driver)
	var lights := visual.get_node_or_null("Headlights") as Node3D
	if lights != null:
		lights.position.z = float(spec["lights"])
	car.max_speed = float(spec["max"])
	car.acceleration = float(spec["accel"])
	_cam_size = float(spec["cam"])
	var half: Vector2 = spec["half"]
	car.set_body_size(half.x, half.y, float(spec["lateral"]), _model if _model != null else taxi_model)
	_load_ghost()


## Vuelve a la parrilla: tiempos en cero, auto y rival quietos, puertas apagadas.
func _reset_race() -> void:
	race_time = 0.0
	lap = 0
	next_cp = 0
	lap_times = []
	last_safe_s = GRID_S
	respawns = 0
	_lap_start = 0.0
	_stuck = 0.0
	_rec = PackedFloat32Array()
	_rec_accum = 0.0
	_finish_wait = 0.0
	car.activate(road, GRID_S, GRID_D, 0.0)
	if car.damage != null:
		car.damage.reset()  # cada carrera con la carrocería como nueva
	car.controllable = false
	_prev_s = GRID_S
	_rival.place(road, RIVAL_S, RIVAL_D)
	_rival.speed = rival_speed
	CarDamage.repair_npc(_rival)
	_said.clear()
	_rival_ahead = true
	_say_cooldown = 0.0
	for vehicle: Node3D in get_tree().get_nodes_in_group("race_traffic"):  # el tráfico del circuito: de vuelta a su sitio y quieto hasta el "¡YA!"
		CarDamage.repair_npc(vehicle)
		vehicle.speed = rival_speed
		vehicle.place(track, float(vehicle.get_meta("lap_start", 0.0)), float(vehicle.get_meta("lane", 2.2)))
	_show_opponents()
	_refresh_gates()
	_show_ghost_at(0.0)


func begin_countdown() -> void:
	if phase != Phase.SELECT and phase != Phase.FINISHED:
		return
	_reset_race()
	_count_left = COUNTDOWN_SECONDS
	_last_count = -1
	_go_left = 0.0
	set_phase(Phase.COUNTDOWN)
	_show_ghost_at(0.0)  # _reset_race corrió aún en la selección, donde se esconde


## Corre otra vez con el mismo vehículo.
func restart() -> void:
	apply_vehicle(vehicle)
	begin_countdown()


func back_to_select() -> void:
	apply_vehicle(vehicle)
	_reset_race()
	set_phase(Phase.SELECT)


func quit_to_menu() -> void:
	Sfx.stop_loop("taxi_engine", 0.2)
	GameFlow.go_main_menu()


# ---------------------------------------------------------------- bucle de la carrera

func _physics_process(delta: float) -> void:
	match phase:
		Phase.COUNTDOWN:
			_tick_countdown(delta)
		Phase.RACING:
			_tick_race(delta)
		Phase.FINISHED:
			_finish_wait += delta


func _tick_countdown(delta: float) -> void:
	_count_left -= delta
	var shown := int(ceil(_count_left))
	if _count_left > 0.0:
		if shown != _last_count:
			_last_count = shown
			Sfx.play("qte_start", -4.0, 1.0 + 0.1 * (3 - shown))
		ui.set_countdown(str(shown), clampf(_count_left - float(shown - 1), 0.0, 1.0) * 0.6 + 0.4)
		return
	# ¡YA!
	_go_left = GO_SECONDS
	race_time = 0.0
	_lap_start = 0.0
	_prev_s = car.s
	car.controllable = true
	_rival.running = rival_enabled
	for vehicle: Node3D in get_tree().get_nodes_in_group("race_traffic"):
		vehicle.running = rival_enabled
	_rec = PackedFloat32Array()
	_rec_accum = 1.0 / GHOST_RATE  # el primer fotograma del fantasma es el de la salida
	Sfx.play("chime_pareto", -2.0, 1.3)
	ui.set_countdown("¡YA!")
	set_phase(Phase.RACING)
	radio.turn_on_default()  # la cumbia (el jugador cambia de estación con la rueda del ratón)
	get_tree().create_timer(1.6).timeout.connect(func() -> void: _say("START"))


func _tick_race(delta: float) -> void:
	if _go_left > 0.0:
		_go_left -= delta
		if _go_left <= 0.0:
			ui.set_countdown("")
		else:
			ui.set_countdown("¡YA!", clampf(_go_left / 0.4, 0.0, 1.0))
	race_time += delta
	_record(delta)
	_show_ghost_at(race_time)
	_update_gates(delta)
	_update_stuck(delta)
	_update_chatter(delta)
	if Input.is_action_just_pressed("race_respawn"):
		respawn()


## Cruce de puertas EN ORDEN. La distancia de la calle `s` crece al avanzar; la puerta que toca es `track.gate_s(lap, next_cp)`.
func _update_gates(delta: float) -> void:
	if phase != Phase.RACING:
		return
	var s: float = car.s
	var gate_s: float = track.gate_s(lap, next_cp)
	if absf(s - _prev_s) > MAX_STEP:
		# la calle no avanza 10 m en un paso de física (ni a 100 m/s): un salto raro no cuenta ninguna puerta
		ui.flash("PUNTO DE CONTROL OMITIDO", UiStyle.NAME_RED, 1.8)
		respawn()
		return
	if _prev_s < gate_s and s >= gate_s:
		# instante del cruce, interpolado dentro de este paso de física
		var fraction := (gate_s - _prev_s) / maxf(s - _prev_s, 0.0001)
		_pass_gate(race_time - delta + delta * fraction, gate_s)
	elif s > gate_s + MISS_DISTANCE:
		# se pasó de largo sin cruzar la puerta que tocaba (empujón raro): vuelve a la última puerta válida
		ui.flash("PUNTO DE CONTROL OMITIDO", UiStyle.NAME_RED, 1.8)
		respawn()
		return
	_prev_s = car.s


func _pass_gate(at: float, gate_s: float) -> void:
	last_safe_s = gate_s
	if next_cp < RaceTrack.CHECKPOINTS:
		var index := next_cp
		next_cp += 1
		_refresh_gates()
		Sfx.play("ping_ok", -4.0)
		ui.flash("PUNTO %d/%d" % [index + 1, RaceTrack.CHECKPOINTS], UiStyle.WHITE, 0.9)
		gate_passed.emit(index, lap)
		return
	# la meta: cierra la vuelta (solo si pasó las 8 puertas, que es lo que significa next_cp == 8)
	var lap_time := at - _lap_start
	lap_times.append(lap_time)
	_lap_start = at
	lap += 1
	next_cp = 0
	Sfx.play("ping_ok", -2.0, 0.8)
	lap_finished.emit(lap, lap_time)
	if lap == 1:
		_say("LAP2")
	elif lap == RaceTrack.LAPS - 1:
		_say("FINAL")
	_refresh_gates()
	if lap >= RaceTrack.LAPS:
		_finish_race(at)
	else:
		var best_lap := RaceSave.best_lap(vehicle)
		var is_best_here := true
		for earlier in lap_times.slice(0, lap_times.size() - 1):
			if earlier <= lap_time:
				is_best_here = false
		if best_lap > 0.0 and lap_time < best_lap and is_best_here:
			ui.flash("¡MEJOR VUELTA!  %s" % RaceSave.format_time(lap_time), UiStyle.GREEN, 2.0)
		else:
			ui.flash("VUELTA %d  %s" % [lap, RaceSave.format_time(lap_time)], UiStyle.WHITE, 2.0)


func _finish_race(at: float) -> void:
	race_time = at
	car.controllable = false
	car.begin_stop(minf(car.s + 25.0, road.length - 6.0))
	var rival_total: float = (track.gate_s(RaceTrack.LAPS - 1, RaceTrack.CHECKPOINTS) - RIVAL_S) / rival_speed if rival_enabled else 0.0
	var saved := RaceSave.submit(vehicle, at, lap_times)
	if bool(saved["record"]):
		_push_frame()
		RaceSave.save_ghost(vehicle, _rec)
	Sfx.play("bell_toll", -4.0)
	result = {
		"vehicle": vehicle, "total": at, "laps": lap_times.duplicate(),
		"record": saved["record"], "lap_record": saved["lap_record"], "previous": saved["previous"],
		"best": RaceSave.best_total(vehicle) if RaceSave.best_total(vehicle) > 0.0 else at,
		"medal": RaceSave.medal_for(vehicle, at),
		"rival_total": rival_total, "beat_rival": rival_enabled and at < rival_total,
	}
	set_phase(Phase.FINISHED)
	race_finished.emit(result)
	if rival_enabled:
		get_tree().create_timer(0.8).timeout.connect(func() -> void: _say("WIN" if bool(result["beat_rival"]) else "LOSE", true, true))


## R: de vuelta al último punto de control (o a la parrilla), quieto y centrado en la calle. El cronómetro sigue corriendo.
func respawn() -> void:
	if phase != Phase.RACING:
		return
	var target := maxf(last_safe_s - 1.5, 1.0)
	car.s = target
	car.d = 0.0
	car.psi = 0.0
	car.vel_angle = 0.0
	car.speed = 0.0
	car.steer = 0.0
	car.teleport()
	_prev_s = target
	_stuck = 0.0
	respawns += 1
	_cam_yaw = car.nose_yaw()
	_place_camera(0.0, true)
	ui.set_hint("")
	Sfx.play("whoosh_soft", -6.0)


func _update_stuck(delta: float) -> void:
	if absf(car.speed) < 1.2 and car.controllable:
		_stuck += delta
	else:
		_stuck = 0.0
	if _stuck > STUCK_SECONDS:
		ui.set_hint("R  ·  VOLVER AL ÚLTIMO PUNTO DE CONTROL")
	elif ui != null:
		ui.set_hint("")


func _refresh_gates() -> void:
	for i in _gates.size():
		var bar := _gates[i].get_node("Bar") as MeshInstance3D
		var mat := bar.material_override as StandardMaterial3D
		var color := Color(0.1, 0.55, 0.9)
		var energy := 1.0
		if i < next_cp:
			color = Color(0.2, 0.9, 0.4)
			energy = 1.4
		elif i == next_cp:
			color = Color(1.0, 0.75, 0.2)
			energy = 3.5
		mat.albedo_color = color
		mat.emission = color
		mat.emission_energy_multiplier = energy


## Cómo se llama el rival: Don Wilmer, salvo que el piloto sea él (entonces es otro taxista).
func rival_name() -> String:
	return "TAXI RIVAL" if driver == "wilmer" else "DON WILMER"


## Los comentarios del piloto durante la carrera (nodos RACE_<HABLANTE>_<EVENTO>_<n> de Dialogues.json; se eligen al azar y no se repiten en la misma carrera).
var _said := {}
var _say_cooldown := 0.0
var _rival_ahead := true


func _say(event: String, once := true, interrupt := false) -> void:
	if not is_inside_tree() or (phase != Phase.RACING and not interrupt) or not GameSettings.chatter_enabled():
		return
	if once and _said.has(event):
		return
	var base := "RACE_%s_%s_" % [str((DRIVERS[driver] as Dictionary)["speaker"]), event]
	var options: Array[String] = []
	var i := 1
	while DialogueManager.has_node_id(base + str(i)):
		options.append(base + str(i))
		i += 1
	if options.is_empty():
		return
	if DialogueManager.is_playing():
		if not interrupt:
			return
		DialogueManager.stop_dialogue()
	_said[event] = true
	DialogueManager.play_node(options[randi() % options.size()])


func _on_car_crashed(strength: float, _point: Vector3) -> void:
	if phase == Phase.RACING and strength > 6.0 and _say_cooldown <= 0.0:
		_say_cooldown = 16.0
		_say("CRASH", false)


## Adelantamientos al rival (con histéresis: unos metros de ventaja para que cuente) y el enfriamiento de los comentarios.
func _update_chatter(delta: float) -> void:
	_say_cooldown = maxf(_say_cooldown - delta, 0.0)
	if not rival_enabled:
		return
	var gap: float = _rival.s - car.s  # + = el rival va adelante
	if _rival_ahead and gap < -6.0:
		_rival_ahead = false
		_say("PASS")
	elif not _rival_ahead and gap > 8.0:
		_rival_ahead = true
		_say("BEHIND")


## La rueda del ratón cambia de estación de radio.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN:
			radio.step(1 if button == MOUSE_BUTTON_WHEEL_UP else -1)
			get_viewport().set_input_as_handled()


## Texto de la distancia al rival para el HUD ("DON WILMER  +14 m" = va 14 m por delante).
func rival_gap_text() -> String:
	if not rival_enabled or phase == Phase.SELECT:
		return ""
	var gap: float = _rival.s - car.s
	return "%s  %s%d m" % [rival_name(), "+" if gap >= 0.0 else "−", int(absf(gap))]


# ---------------------------------------------------------------- fantasma

func _record(delta: float) -> void:
	_rec_accum += delta
	var period := 1.0 / GHOST_RATE
	while _rec_accum >= period:
		_rec_accum -= period
		_push_frame()


func _push_frame() -> void:
	var transform_now := car.global_transform
	var euler := transform_now.basis.get_euler(EULER_ORDER_YXZ)
	_rec.append_array(PackedFloat32Array([transform_now.origin.x, transform_now.origin.y, transform_now.origin.z, euler.y, euler.x]))


## Carga el fantasma guardado del vehículo y arma su modelo (traslúcido, sin texturas).
func _load_ghost() -> void:
	_ghost_frames = RaceSave.load_ghost(vehicle)
	for child in _ghost.get_children():
		_ghost.remove_child(child)
		child.free()
	_ghost_vehicle = vehicle
	if _ghost_frames.is_empty():
		_ghost.visible = false
		return
	var model_id: String = VEHICLES[vehicle]["model"]
	var model := (load("res://scenes/models/%s.scn" % model_id) as PackedScene).instantiate() as Node3D
	_ghost.add_child(model)
	# con el prepaso de profundidad solo se ve la superficie más cercana de cada malla: sin él, las caras traslúcidas de la carrocería se
	# ordenan mal y salen manchones negros; con luz se lee el volumen del auto en vez de un bloque plano
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	material.albedo_color = Color(0.45, 0.85, 1.0, 0.38)
	material.emission_enabled = true
	material.emission = Color(0.2, 0.65, 0.9)
	material.emission_energy_multiplier = 0.6
	material.roughness = 0.6
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = material
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for light in model.find_children("*", "Light3D", true, false):
		light.queue_free()


func has_ghost() -> bool:
	return not _ghost_frames.is_empty()


## Pone el fantasma donde estaba el mejor auto `seconds` después del "¡YA!" (oculto si la carrera guardada ya terminó).
func _show_ghost_at(seconds: float) -> void:
	var count := _ghost_frames.size() / 5
	if count < 2 or phase == Phase.FINISHED or phase == Phase.SELECT:  # en la selección el auto se ve solo
		_ghost.visible = false
		return
	var f := seconds * GHOST_RATE
	var i := int(f)
	if i + 1 >= count:
		_ghost.visible = false
		return
	var t := f - i
	var a := i * 5
	var b := a + 5
	var position_now := Vector3(_ghost_frames[a], _ghost_frames[a + 1], _ghost_frames[a + 2]).lerp(
		Vector3(_ghost_frames[b], _ghost_frames[b + 1], _ghost_frames[b + 2]), t)
	var yaw := lerp_angle(_ghost_frames[a + 3], _ghost_frames[b + 3], t)
	var pitch := lerpf(_ghost_frames[a + 4], _ghost_frames[b + 4], t)
	_ghost.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0), EULER_ORDER_YXZ), position_now)
	if not _ghost.visible:
		_ghost.reset_physics_interpolation()  # reaparece: sin arrastrarse desde donde quedó
	_ghost.visible = true


# ---------------------------------------------------------------- entrada

## (Esc abre el menú de pausa de GameFlow, que también vuelve al menú principal.)


# ---------------------------------------------------------------- cámara

func _process(delta: float) -> void:
	if phase == Phase.SELECT:
		ui.sync_toggles()  # pudieron cambiarse en OPCIONES (pausa)
	_place_camera(delta, false)
	_rain.global_position = _cam.global_position + Vector3(0, 12, 0)
	_update_moon(delta)


## La luna del cielo (la de night_sky.gdshader, la misma del viaje en taxi) se ve en toda la vuelta: queda un poco a la derecha de hacia donde se mira y a
## ~21° de altura, y sigue el rumbo de la cámara con retraso (la vuelta es un anillo: una luna fija en el mundo solo se vería en un cuarto de la vuelta; así cruza
## el cielo despacio al tomar las curvas, en vez de quedarse pegada a la pantalla). La luz "Moon" no se mueve: las sombras no bailan.
const MOON_ELEVATION := 0.37
const MOON_RIGHT := 0.4
const MOON_LAG := 4.5
var _moon_yaw := 0.0
var _moon_ready := false
var _sky_material: ShaderMaterial


func _update_moon(delta: float) -> void:
	if _sky_material == null:
		var environment := (get_node("WorldEnvironment") as WorldEnvironment).environment
		if environment == null or environment.sky == null:
			return
		_sky_material = environment.sky.sky_material as ShaderMaterial
		if _sky_material == null:
			return
	var forward := -_cam.global_transform.basis.z
	var heading := atan2(-forward.x, -forward.z) - MOON_RIGHT  # el rumbo crece hacia la izquierda: restar es mirar a la derecha
	_moon_yaw = heading if not _moon_ready else lerp_angle(_moon_yaw, heading, 1.0 - exp(-delta / MOON_LAG))
	_moon_ready = true
	var ahead := Vector3(-sin(_moon_yaw), 0.0, -cos(_moon_yaw))
	_sky_material.set_shader_parameter("moon_dir", (ahead * cos(MOON_ELEVATION) + Vector3.UP * sin(MOON_ELEVATION)).normalized())


## Persecución estilo GTA V (ver taxi_level.gd): detrás y arriba, mira por delante del auto, sigue la dirección de marcha con retraso
## y abre el campo de visión con la velocidad. En la selección gira alrededor del auto quieto.
func _place_camera(delta: float, snap: bool) -> void:
	var car_pos: Vector3 = car.get_global_transform_interpolated().origin  # donde se dibuja el auto (no donde la física lo dejó en el último paso)
	if phase == Phase.SELECT:
		# plano fijo de tres cuartos (de frente y un poco de costado, a la altura de la ventanilla); el auto se corre a la derecha del cuadro
		# para que el panel de la izquierda no lo tape
		var ahead_sel: Vector3 = -car.global_transform.basis.z
		ahead_sel.y = 0.0
		ahead_sel = ahead_sel.normalized()
		var right_sel := ahead_sel.cross(Vector3.UP)
		var distance_sel := SELECT_DISTANCE_BASE + SELECT_DISTANCE_PER_M * (VEHICLES[vehicle]["half"] as Vector2).x * 2.0  # crece con el largo, pero menos que él: el camión no queda lejísimos
		var azimuth := minf(SELECT_AZIMUTH, asin(SELECT_MAX_SIDE / distance_sel))  # los vehículos largos se ven más de frente: de costado la cámara caería fuera de la pista, detrás de postes y cercos
		var cam_pos := car_pos + (ahead_sel * cos(azimuth) + right_sel * sin(azimuth)) * distance_sel + Vector3(0.0, SELECT_HEIGHT * _cam_size, 0.0)
		var center := car_pos + Vector3(0.0, 0.8 * _cam_size, 0.0)
		var view := (center - cam_pos).normalized()
		var aim := center - view.cross(Vector3.UP).normalized() * (SELECT_SHIFT * distance_sel)
		_cam.global_transform = Transform3D(Basis.looking_at((aim - cam_pos).normalized(), Vector3.UP), cam_pos)
		_cam.fov = 44.0
		return
	var fraction := clampf(car.speed / car.top_speed(), 0.0, 1.0)
	var nose: float = car.nose_yaw_drawn()
	var heading := nose if car.speed < 3.0 else lerp_angle(nose, car.velocity_yaw_drawn(), cam_follow_velocity)
	_cam_yaw = heading if snap else lerp_angle(_cam_yaw, heading, 1.0 - exp(-cam_yaw_follow * delta))
	var back := Vector3(sin(_cam_yaw), 0.0, cos(_cam_yaw))
	var distance := (cam_distance + cam_stretch * fraction) * _cam_size
	var wanted := car_pos + back * distance + Vector3(0.0, cam_height * _cam_size + 0.25 * fraction, 0.0)
	var current := _cam.global_position
	if snap:
		current = wanted
	else:
		current.x = lerpf(current.x, wanted.x, 1.0 - exp(-16.0 * delta))
		current.z = lerpf(current.z, wanted.z, 1.0 - exp(-16.0 * delta))
		current.y = lerpf(current.y, wanted.y, 1.0 - exp(-8.0 * delta))
	var ahead := Vector3(-sin(_cam_yaw), 0.0, -cos(_cam_yaw))
	var target: Vector3 = car_pos + ahead * (3.2 * _cam_size + float(car.speed) * 0.1) + Vector3(0.0, 1.25 * _cam_size, 0.0)
	var camera_basis := Basis.looking_at((target - current).normalized(), Vector3.UP)
	var roll_target := clampf(-car.steer * fraction * 0.012 + car.slip() * 0.02, -0.03, 0.03)
	_cam_roll = lerpf(_cam_roll, roll_target, 1.0 - exp(-5.0 * delta))
	camera_basis = camera_basis.rotated(-camera_basis.z, _cam_roll)
	_cam.global_transform = Transform3D(camera_basis, current)
	var fov_target := cam_base_fov + cam_fov_gain * fraction + (3.0 if car.is_drifting() else 0.0)
	_cam.fov = fov_target if snap else lerpf(_cam.fov, fov_target, 1.0 - exp(-3.5 * delta))
