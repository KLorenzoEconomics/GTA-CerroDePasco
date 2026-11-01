extends "res://scripts/level.gd"
## Viaje en taxi (L_Taxi). El jugador es WILMER, el taxista, y maneja de la salida a la garita SIN cinemáticas en medio:
##   1. Wilmer dice "Agárrese nomás, joven." (TAXI_AGARRESE; su "onFinish": "start_drive" suelta el volante).
##   2. El jugador maneja la ruta entera (route_builder.gd: curvas cerradas y abiertas, subidas y bajadas, tráfico en bucle:
##      buses y autos chicos como el de Wilmer). Por el camino Wilmer comenta con el lenguaje de la zona (todo sale del JSON):
##        * pone la chicha (TAXI_CHICHA), el Castillo de Lourdes lo comenta Nash (TAXI_LOURDES) y el QTE "¡MÁS RÁPIDO!"
##          (pulsar ESPACIO tres veces = empujón de velocidad) tiene prioridad sobre todo;
##        * tráfico en el camino -> TAXI_TRAFICO_1 / TAXI_TRAFICO_2 (se alternan);
##        * frenada fuerte -> TAXI_FRENO;
##        * choque (tráfico o riel) -> TAXI_CHOQUE_2 (Wilmer protesta; Nash no responde);
##        * reloj en rojo (cerca de las 10:30 p.m.) -> TAXI_APURA.
##      A velocidad normal la ruta dura 20 s como máximo.
##   3. Al llegar a la entrada de Cráter S.A.A. (a la derecha de la calle) el taxi frena solo hasta la línea de parada y la
##      cámara pasa al plano de llegada (ArrivalCam): Cráter a la derecha y, al fondo, el Castillo de Lourdes. Sigue la escena
##      de llegada (TAXI_LLEGADA), que lleva a Paragsha.
##
## Cámara y controles al estilo GTA V (ver arcade_car.gd): la cámara de persecución va detrás y arriba del taxi (6 m, 2 m), mira un
## poco más adelante que el auto (el taxi queda en el tercio de abajo), sigue la dirección de MARCHA con retraso (en las curvas se ve
## girar el auto antes de que la cámara lo alcance, y en los derrapes se le ve de lado), abre el campo de visión con la velocidad y
## el empujón, tiembla un poco a tope y con los choques, y el ratón la orbita (vuelve sola detrás del auto tras ~1 s sin moverlo; C
## mira hacia atrás).
##
## El Castillo de Lourdes está desde el primer segundo donde de verdad queda: sobre su cerro, delante de la garita
## (`castle_arrival_position`). Se ve de lejos mientras se maneja (sin niebla encima y algo más grande cuanto más lejos, para que no
## sea un puntito) y llega a su tamaño real en el plano de llegada, de fondo.

signal drive_started
## El jugador pierde el control: el taxi entra en la zona de frenado de la garita.
signal drive_ended
## El taxi se detuvo en la línea de parada.
signal arrived

enum Mode { WAIT, DRIVE, STOPPING, ARRIVED }

@export_group("Tramo manejable")
## Velocidad "normal" de referencia (m/s, 72 km/h): la ruta está diseñada para durar 20 s como máximo a esa velocidad.
@export var normal_speed := 20.0
## Distancias de la calle (m) donde suenan el comentario del Castillo de Lourdes y el QTE (las fija dev/build_taxi.gd).
@export var castle_trigger_s := 84.0  # Nash lo comenta cuando el castillo aparece (al salir del tramo urbano)
@export var qte_trigger_s := 230.0
@export var qte_boost := 0.3
@export var qte_boost_seconds := 3.0
@export var intro_wait := 0.8
## Cuánto (rad) se abre la cámara de persecución hacia el tajo mientras la calle lo bordea.
@export var pit_look_yaw := -0.4  # negativo: el tajo queda a la derecha
@export_group("Garita")
## La línea de parada queda a esta distancia (m) antes del final de la calle (la tranquera de la garita); `brake_distance` antes
## aparece el aviso de frenar. El jugador maneja hasta el final: el viaje termina cuando él detiene el taxi en la zona de parada
## (de `PARK_BEFORE` m antes de la línea a `PARK_AFTER` m después, a menos de `PARK_SPEED` m/s). Si se pasa, choca con la tranquera.
@export var stop_margin := 7.0
@export var brake_distance := 55.0
const PARK_BEFORE := 14.0
const PARK_AFTER := 2.5
const PARK_SPEED := 0.8
var _parking := false
@export_group("Llegada")
## Dónde reaparece el Castillo de Lourdes para el plano de llegada (lo fija dev/build_taxi.gd).
@export var castle_arrival_position := Vector3.ZERO
## Dónde queda el castillo en el plano de llegada: a cuántos metros de la ArrivalCam, cuánto girado a su izquierda (rad) y a qué
## altura sobre el taxi (su loma).
@export var castle_arrival_distance := 165.0
@export var castle_arrival_yaw := 0.2
@export var castle_arrival_rise := -4.0
## El castillo solo se reubica cuando ya quedó atrás: pasada esta distancia de la calle y a más de ~80° del frente de la cámara.
@export var castle_relocate_after_s := 200.0
## Cuánto (m) avanza lentamente la cámara de llegada durante la escena.
@export var arrival_drift := 1.4
## El taxi se estaciona arrimado a la derecha (m desde el centro de la calle), junto a la entrada de Cráter.
@export var park_lateral := 2.0
@export_group("Reacciones de Wilmer")
## Segundos de manejo antes de poner la chicha, y antes de apurar si el reloj ya está en rojo.
@export var chicha_after := 1.2
@export var hurry_after := 1.0
## Un auto o bus "en el camino": a esta distancia (m) por delante y a menos de `traffic_lane` m de lado.
@export var traffic_reach := 16.0
@export var traffic_lane := 3.0
@export var traffic_cooldown := 7.0
## Frenada fuerte: pierde esta velocidad (m/s) en medio segundo, yendo a más de 12 m/s.
@export var hard_brake_drop := 8.0
@export var hard_brake_cooldown := 9.0
@export var crash_cooldown := 1.5

@export_group("Cámara de persecución (GTA V)")
## Distancia (m) detrás del taxi y altura (m) sobre su centro; a más velocidad la cámara se aleja un poco.
## Velocidad (m/s) con que aparece el taxi en la escena: ya va manejando un poco.
const START_SPEED := 7.0
@export var cam_distance := 5.4  # GTA V: cámara de auto pegada, ~5.5 m detrás
@export var cam_height := 1.7
@export var cam_stretch := 1.2
## Qué tan rápido (1/s) la cámara sigue el rumbo de marcha del taxi: menos = más lenta (se ve girar el auto).
@export var cam_yaw_follow := 2.2
## Cuánto (0-1) sigue la dirección de MARCHA en vez de la nariz (en un derrape se ve el auto de lado).
@export var cam_follow_velocity := 0.65
@export var cam_base_fov := 52.0
@export var cam_fov_gain := 14.0
@export var cam_mouse_sensitivity := 0.002
## Segundos sin mover el ratón antes de que la cámara vuelva detrás del auto.
@export var cam_recenter_after := 1.0
const RoadModel := preload("res://scripts/road_model.gd")
const RouteBuilder := preload("res://scripts/route_builder.gd")
## Comentarios de Wilmer que un choque puede interrumpir (el QTE y la frase de arranque no).
const INTERRUPTIBLE := ["TAXI_CHICHA", "TAXI_TRAFICO_1", "TAXI_TRAFICO_2", "TAXI_FRENO", "TAXI_APURA", "TAXI_LOURDES",
	"TAXI_CHOQUE_1", "TAXI_CHOQUE_2"]

var mode := Mode.WAIT
var road: RefCounted
## Segundos que el jugador lleva manejando (desde que Wilmer le suelta el volante).
var drive_time := 0.0
## Wilmer ya puso la chicha (música a todo volumen en el taxi).
var chicha_on := false
## La radio del taxi (estaciones con la rueda del ratón).
var radio: TaxiRadio
## Lo que Wilmer dijo manejando (nodos, en orden): lo lee la prueba.
var spoken: Array[String] = []
## El castillo ya está en su lugar de la llegada.
var castle_relocated := false
var _castle_spot := Vector3.ZERO
var _castle_drop := 0.0
## Cuántas veces más grande se ve el castillo al arrancar (y se encoge hasta 1 al llegar).
@export var castle_far_scale := 2.0

var _castle_done := false
var _qte_done := false
var _chicha_done := false
var _hurry_done := false
var _shake := 0.0
var _cam_yaw := 0.0
var _cam_roll := 0.0
var _orbit_yaw := 0.0
var _orbit_pitch := 0.0
var _orbit_idle := 99.0
var _traffic_index := 0
var _crash_index := 0
var _last_said: Dictionary = {}
var _speed_samples: Array[Vector2] = []
var _last_bump_time := -99.0
var _traffic: Array[Node] = []

@onready var _path: Path3D = $TaxiPath
@onready var _car: Node3D = $DriveTaxi
@onready var _cam: Camera3D = $ChaseCamera
@onready var _arrival_cam: Camera3D = $ArrivalCam
var _arrival_line := 0
var _arrival_pos := Vector3.ZERO
var _arrival_basis := Basis.IDENTITY
var _arrival_base_pos := Vector3.ZERO
var _arrival_base_basis := Basis.IDENTITY
@onready var _rain: Node3D = $Rain
@onready var _qte: CanvasLayer = $Qte
@onready var _drive_hud: CanvasLayer = $DriveHud
@onready var _speed_label: Label = %DriveSpeedLabel
@onready var _castle: Node3D = $CastilloDeLourdes
@onready var _mesa: Node3D = $CastleMesa


func _ready() -> void:
	super._ready()
	road = RoadModel.new(_path.curve, 1.0)
	_place_castle()
	_qte.finished.connect(_on_qte_finished)
	_car.stopped.connect(_on_car_stopped)
	_car.bumped.connect(_on_bumped)
	DialogueManager.node_event.connect(_on_node_event)
	radio = TaxiRadio.new()
	radio.name = "Radio"
	add_child(radio)
	Cheats.activated.connect(_on_cheat)
	if Cheats.nash_drives():
		_apply_vehicle(Cheats.vehicle)
	Sfx.set_protest(Sfx.SILENT_DB)
	_drive_hud.visible = false
	_style_drive_hud()
	if has_node("TrafficPath"):
		_traffic.assign(get_node("TrafficPath").get_children())
	_car.activate(road, 0.0, 0.0, START_SPEED)  # el taxi de Wilmer ya viene rodando al aparecer (no arranca de cero)
	_car.controllable = false
	_cam_yaw = _car.nose_yaw()
	_place_chase_camera(0.0, true)
	_begin_drive()  # el viaje empieza ya manejando: sin plano de cambio ni espera; Wilmer dice su frase mientras tanto
	await get_tree().create_timer(intro_wait).timeout
	if Cheats.nash_drives():
		_nash_start_line()
	else:
		DialogueManager.play_node("TAXI_AGARRESE")


## HUD de conducción (reference/ui/ "HUD Conducción"): la velocidad abajo a la derecha, la cifra grande en Barlow Condensed Bold y "km/h"
## pequeño y gris a su lado. (El objetivo, el reloj y el subtítulo los dibujan el HUD y los subtítulos de siempre.)
func _style_drive_hud() -> void:
	var holder := _speed_label.get_parent() as Control
	var row := HBoxContainer.new()
	row.name = "SpeedRow"
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -320.0
	row.offset_right = -43.0
	row.offset_top = -108.0
	row.offset_bottom = -32.0
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(row)
	_speed_label.reparent(row)
	_speed_label.anchor_left = 0.0
	_speed_label.anchor_right = 0.0
	_speed_label.anchor_top = 0.0
	_speed_label.anchor_bottom = 0.0
	_speed_label.custom_minimum_size = Vector2(120.0, 0.0)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	UiStyle.style(_speed_label, UiStyle.cond_bold(), 72, UiStyle.WHITE, 0)
	_speed_label.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_speed_label.add_theme_constant_override("shadow_offset_y", 2)
	var unit := Label.new()
	unit.name = "SpeedUnit"
	unit.text = "km/h"
	unit.size_flags_vertical = Control.SIZE_SHRINK_END
	unit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style(unit, UiStyle.cond_semi(1.0), 24, Color("b8bac4"), 0)
	unit.add_theme_constant_override("outline_size", 0)
	row.add_child(unit)


## Distancia (m) donde empieza el frenado automático de la garita.
func brake_start_s() -> float:
	return road.length - stop_margin - brake_distance


## Distancia (m) de la línea de parada.
func stop_s() -> float:
	return road.length - stop_margin


func _process(delta: float) -> void:
	if mode == Mode.ARRIVED:
		_process_arrival(delta)
		return
	# Una sola cámara de persecución para todo el viaje
	_place_chase_camera(delta, false)
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		_cam.h_offset += randf_range(-1.0, 1.0) * _shake * 0.4
		_cam.v_offset += randf_range(-1.0, 1.0) * _shake * 0.4
	_rain.global_position = _cam.global_position + Vector3(0, 12, 0)

	if mode == Mode.DRIVE or mode == Mode.STOPPING:
		_speed_label.text = "%d" % int(absf(_car.speed) * 3.6)
	if mode == Mode.DRIVE:
		_process_drive(delta)
	_scale_castle()
	# La protesta de la garita se oye de lejos y apagada: sube al acercarse (y se queda al llegar)
	var near := clampf((_car.s - (road.length - 140.0)) / 140.0, 0.0, 1.0)
	Sfx.set_protest(lerpf(Sfx.SILENT_DB, -23.0, near) if near > 0.02 else Sfx.SILENT_DB, 1100.0)


## Cuánto (rad, + = a la izquierda) se abre la cámara hacia el tajo: máximo `pit_look_yaw` mientras la calle lo bordea.
func _pit_look_bias() -> float:
	if mode != Mode.DRIVE:
		return 0.0
	var s: float = _car.s
	var rise := smoothstep(RouteBuilder.PIT_START + 4.0, RouteBuilder.PIT_START + 28.0, s)
	var fall := 1.0 - smoothstep(RouteBuilder.URBAN_END + 56.0, RouteBuilder.URBAN_END + 92.0, s)
	return pit_look_yaw * rise * fall


## Cámara de persecución estilo GTA V (ver la nota de arriba). `snap` la coloca de golpe (al empezar).
func _place_chase_camera(delta: float, snap: bool) -> void:
	var car_pos: Vector3 = _car.get_global_transform_interpolated().origin  # donde se dibuja el auto (no donde la física lo dejó en el último paso)
	var fraction := clampf(_car.speed / _car.top_speed(), 0.0, 1.0)
	# 1. Rumbo: sigue la dirección de marcha (la nariz, parado o en reversa) con retraso, más el giro hacia el tajo
	var nose: float = _car.nose_yaw_drawn()
	var heading := nose if _car.speed < 3.0 else lerp_angle(nose, _car.velocity_yaw_drawn(), cam_follow_velocity)
	heading += _pit_look_bias()
	if snap:
		_cam_yaw = heading
	else:
		_cam_yaw = lerp_angle(_cam_yaw, heading, 1.0 - exp(-cam_yaw_follow * delta))
	# 2. Ratón y C: orbita alrededor del auto y vuelve sola
	_orbit_idle += delta
	if _orbit_idle > cam_recenter_after:  # no se puede mirar hacia atrás (la salida queda atrás y no se vuelve)
		_orbit_yaw = lerp_angle(_orbit_yaw, 0.0, 1.0 - exp(-3.0 * delta))
		_orbit_pitch = lerpf(_orbit_pitch, 0.0, 1.0 - exp(-3.0 * delta))
	var yaw := _cam_yaw + _orbit_yaw
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	# 3. Posición: detrás y arriba; a más velocidad se estira hacia atrás (efecto elástico) y sube un poco
	var distance := (cam_distance + cam_stretch * fraction + (0.8 if _car.boosting() else 0.0)) * _cam_size
	var height := cam_height * _cam_size + 0.25 * fraction + _orbit_pitch * distance
	var wanted := car_pos + back * distance + Vector3(0.0, height, 0.0)
	var current := _cam.global_position
	if snap:
		current = wanted
	else:
		current.x = lerpf(current.x, wanted.x, 1.0 - exp(-16.0 * delta))
		current.z = lerpf(current.z, wanted.z, 1.0 - exp(-16.0 * delta))
		current.y = lerpf(current.y, wanted.y, 1.0 - exp(-8.0 * delta))
	# 4. Mira un poco por delante del auto: el taxi queda en el tercio de abajo de la pantalla y se ve más calle
	var ahead := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var target: Vector3 = car_pos + ahead * (3.2 * _cam_size + float(_car.speed) * 0.1) + Vector3(0.0, 1.25 * _cam_size + _orbit_pitch * 2.0, 0.0)
	var camera_basis := Basis.looking_at((target - current).normalized(), Vector3.UP)
	# se inclina hacia el lado de la curva (y con el derrape)
	var roll_target := clampf(-_car.steer * fraction * 0.012 + _car.slip() * 0.02, -0.03, 0.03)
	_cam_roll = lerpf(_cam_roll, roll_target, 1.0 - exp(-5.0 * delta))
	camera_basis = camera_basis.rotated(-camera_basis.z, _cam_roll)
	_cam.global_transform = Transform3D(camera_basis, current)
	# 5. Campo de visión: se abre con la velocidad, el empujón del QTE y el derrape
	var fov_target := cam_base_fov + cam_fov_gain * fraction + (6.0 if _car.boosting() else 0.0) + (3.0 if _car.is_drifting() else 0.0)
	_cam.fov = fov_target if snap else lerpf(_cam.fov, fov_target, 1.0 - exp(-3.5 * delta))
	# 6. A tope la cámara tiembla un poco
	_cam.h_offset = 0.0
	_cam.v_offset = 0.0
	if false and fraction > 0.82 and not snap:
		var amount := (fraction - 0.82) * 0.06
		_cam.h_offset = randf_range(-1.0, 1.0) * amount
		_cam.v_offset = randf_range(-1.0, 1.0) * amount


func _unhandled_input(event: InputEvent) -> void:
	# La rueda del ratón cambia de estación de radio (TaxiRadio)
	if mode == Mode.DRIVE and event is InputEventMouseButton and event.pressed:
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN:
			radio.step(1 if button == MOUSE_BUTTON_WHEEL_UP else -1)
			get_viewport().set_input_as_handled()
			return
	# El ratón orbita la cámara alrededor del taxi (como en GTA V); vuelve sola detrás del auto
	if mode != Mode.DRIVE or not (event is InputEventMouseMotion) or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var motion := event as InputEventMouseMotion
	var sensitivity := cam_mouse_sensitivity * GameSettings.drive_scale()  # OPCIONES → SENSIBILIDAD
	_orbit_yaw = clampf(_orbit_yaw - motion.relative.x * sensitivity, -1.2, 1.2)  # ratón a la derecha = la cámara mira a la derecha
	_orbit_pitch = clampf(_orbit_pitch + motion.relative.y * sensitivity * 0.5, -0.25, 0.45)  # ratón arriba = la cámara baja y mira arriba
	_orbit_idle = 0.0


func _process_drive(delta: float) -> void:
	drive_time += delta
	if _crash_pending and not GameFlow.qte_active:
		_play_crash()
	_sample_speed()
	var busy := DialogueManager.is_playing()
	# Una sola cosa por fotograma. El QTE manda (a toda velocidad el tramo es corto y no puede esperar a que termine un
	# comentario); las líneas de Wilmer esperan a que no haya otra en curso.
	if not _qte_done and _car.s >= qte_trigger_s:
		_qte_done = true
		_qte.start()
	elif not _hurry_done and MissionClock.is_warning() and drive_time >= hurry_after and not busy:
		_hurry_done = true  # el reloj está en rojo: Wilmer apura (antes que la chicha y el castillo)
		_say("TAXI_APURA", "hurry", 0.0)
	elif not _chicha_done and drive_time >= chicha_after and not busy and not _hurry_pending():
		# la charla de la chicha (por qué va Nash a La Cruz) es la parte más larga del guion v2: va antes que el comentario del castillo
		_chicha_done = true
		_say("TAXI_CHICHA", "chicha", 0.0)
	elif not _castle_done and _car.s >= castle_trigger_s and not busy and not _hurry_pending():
		_castle_done = true
		_say("TAXI_LOURDES", "castle", 0.0)
	elif _hard_braking():
		_say("TAXI_FRENO", "brake", hard_brake_cooldown)
	elif _traffic_in_the_way():
		if _say("TAXI_TRAFICO_%d" % (1 + _traffic_index % 2), "traffic", traffic_cooldown):
			_traffic_index += 1  # se alternan las dos quejas
	if _car.s >= brake_start_s():
		_begin_parking()
	if _parking:
		_check_parked()


## Reproduce un comentario de Wilmer si no hay otro en curso (`interrupt`: pisa los comentarios menores) y respeta su enfriamiento.
func _say(node_id: String, key: String, cooldown: float, interrupt := false) -> bool:
	if not GameSettings.chatter_enabled():  # OPCIONES > AUDIO: sin comentarios al manejar (la radio sí se prende)
		if node_id == "TAXI_CHICHA" and not chicha_on:
			chicha_on = true
			radio.turn_on_default()
		return false
	if drive_time - float(_last_said.get(key, -999.0)) < cooldown:
		return false
	node_id = _cheat_line(node_id)
	if node_id == "":
		return false
	if DialogueManager.is_playing() and not (interrupt and DialogueManager.current_node_id in INTERRUPTIBLE):
		return false
	if GameFlow.qte_active:
		return false  # el QTE tiene prioridad sobre cualquier comentario
	_last_said[key] = drive_time
	spoken.append(node_id)
	DialogueManager.play_node(node_id)
	return true


# ---------- códigos secretos: maneja Nash ----------

## Lo que diría Wilmer, en boca (pensamiento) de Nash cuando maneja él; "" = no se dice nada.
const CHEAT_LINES := {
	"TAXI_CHICHA": "NASH_MANEJA_RADIO", "TAXI_TRAFICO_1": "NASH_MANEJA_TRAFICO_1", "TAXI_TRAFICO_2": "NASH_MANEJA_TRAFICO_2",
	"TAXI_FRENO": "NASH_MANEJA_FRENO", "TAXI_CHOQUE_1": "NASH_MANEJA_CHOQUE_1", "TAXI_CHOQUE_2": "NASH_MANEJA_CHOQUE_2",
	"TAXI_APURA": "NASH_MANEJA_APURA", "TAXI_QTE_OK": "NASH_MANEJA_QTE_OK", "TAXI_QTE_FAIL": "NASH_MANEJA_QTE_FAIL",
	"TAXI_LOURDES": "TAXI_LOURDES",
}
## Por vehículo: medio largo, medio ancho y límite lateral (choques y rieles), asiento del chofer (Nash) y faros.
const VEHICLE_BODY := {
	"bus": {"half": Vector2(5.3, 1.3), "lateral": 2.7, "seat": Vector3(-0.78, 1.05, -4.1), "lights": -5.3, "cam": 2.0},
	"toyota": {"half": Vector2(2.6, 0.97), "lateral": 3.0, "seat": Vector3(-0.43, 0.42, -0.15), "lights": -2.6, "cam": 1.15},
	"negro": {"half": Vector2(2.25, 0.88), "lateral": 3.1, "seat": Vector3(-0.42, 0.2, 0.0), "lights": -2.3, "cam": 1.05},
	"wilmer": {"half": Vector2(2.1, 0.88), "lateral": 3.1, "seat": Vector3(-0.42, 0.18, 0.05), "lights": -2.3, "cam": 1.0},
	"combi": {"half": Vector2(2.4, 0.95), "lateral": 3.0, "seat": Vector3(-0.45, 0.45, -1.35), "lights": -2.5, "cam": 1.2},
}
var _cheat_model: Node3D
## Qué tan lejos y alta va la cámara de persecución según el vehículo (el bus necesita el doble).
var _cam_size := 1.0
var _passenger_home := Transform3D.IDENTITY
var _vehicle_applied := ""


func _cheat_line(node_id: String) -> String:
	if not Cheats.nash_drives():
		return node_id
	if node_id.begins_with("NASH_MANEJA_"):  # ya es un pensamiento de Nash (los choques alternan entre dos)
		return node_id
	if node_id == "TAXI_CHICHA" and not chicha_on:  # sin Wilmer, Nash prende la radio él mismo
		chicha_on = true
		radio.turn_on_default()
	return str(CHEAT_LINES.get(node_id, ""))


func _nash_start_line() -> void:
	var line := "NASH_MANEJA_" + Cheats.vehicle.to_upper()
	if GameSettings.chatter_enabled() and DialogueManager.has_node_id(line):
		DialogueManager.play_node(line)


## Un código secreto escrito durante el viaje: el vehículo cambia en el acto (y Nash lo comenta).
func _on_cheat(_code: String, effect: String) -> void:
	if effect == "call_lucia" or mode == Mode.ARRIVED:
		return
	_apply_vehicle(effect)
	if Cheats.nash_drives():
		DialogueManager.stop_dialogue()
		_nash_start_line()


## Pone el vehículo del código (o devuelve el taxi con Wilmer al volante si `effect` es ""): modelo, Nash en el asiento del chofer,
## Wilmer fuera, medidas de choque y faros.
func _apply_vehicle(effect: String) -> void:
	if effect == _vehicle_applied:
		return
	var visual := _car.get_node("Visual") as Node3D
	var taxi_model := visual.get_node("TaxiModel") as Node3D
	var driver := visual.get_node_or_null("Driver") as Node3D
	var passenger := visual.get_node_or_null("Passenger") as Node3D
	if _vehicle_applied == "" and passenger != null:
		_passenger_home = passenger.transform
	if _cheat_model != null:
		_cheat_model.queue_free()
		_cheat_model = null
	_vehicle_applied = effect
	var body: Dictionary = VEHICLE_BODY.get(effect, VEHICLE_BODY["wilmer"])
	var model_id: String = Cheats.VEHICLE_MODEL.get(effect, "taxi")
	taxi_model.visible = model_id == "taxi"
	if model_id != "taxi":
		_cheat_model = (load("res://scenes/models/%s.scn" % model_id) as PackedScene).instantiate() as Node3D
		_cheat_model.name = "CheatModel"
		visual.add_child(_cheat_model)
		VehicleLights.dress(_cheat_model, VehicleLights.Mode.ON)
	if driver != null:
		driver.visible = effect == ""
	if passenger != null:
		passenger.transform = _passenger_home if effect == "" else Transform3D(Basis.IDENTITY, body["seat"])
	var lights := visual.get_node_or_null("Headlights") as Node3D
	if lights != null:
		lights.position.z = float(body["lights"])
	_cam_size = float(body.get("cam", 1.0))
	var half: Vector2 = body["half"]
	_car.set_body_size(half.x, half.y, float(body["lateral"]), _cheat_model if _cheat_model != null else taxi_model)


## ¿Hay un auto o bus por delante, a pocos metros y casi en el carril del jugador? (Wilmer se queja de quien estorba).
## Se mide en coordenadas de calle (s, d), así que vale también en las curvas.
func _traffic_in_the_way() -> bool:
	if _car.speed <= 6.0:
		return false
	for vehicle: Node in _traffic:
		var node := vehicle as Node3D
		if node == null or not node.visible:
			continue
		var there: Vector2 = road.project(node.global_position, _car.s)
		var half_length := 5.2 if str(node.get_meta("kind", "car")) == "bus" else 2.4
		var gap: float = there.x - _car.s - half_length
		if gap > 0.5 and gap < traffic_reach and absf(there.y - _car.d) < traffic_lane:
			return true
	return false


## Con el reloj en rojo y Wilmer sin apurar todavía, los comentarios de relleno esperan: lo urgente va primero.
func _hurry_pending() -> bool:
	return not _hurry_done and MissionClock.is_warning()


## Guarda la velocidad de cada fotograma (la ventana de medio segundo con que se mide la frenada).
func _sample_speed() -> void:
	_speed_samples.append(Vector2(drive_time, _car.speed))
	while _speed_samples.size() > 1 and drive_time - _speed_samples[0].x > 0.5:
		_speed_samples.pop_front()


## ¿Frenó fuerte? (perdió `hard_brake_drop` m/s en medio segundo apretando el freno, sin que sea un choque ni el frenado de la garita)
func _hard_braking() -> bool:
	var now := drive_time
	var peak := 0.0
	for sample: Vector2 in _speed_samples:
		peak = maxf(peak, sample.y)
	return peak > 12.0 and peak - _car.speed >= hard_brake_drop and now - _last_bump_time > 1.0 \
		and Input.is_action_pressed("move_back") and _car.controllable


func _on_bumped() -> void:
	_shake = 0.45
	if mode != Mode.DRIVE:
		return
	_last_bump_time = drive_time
	_play_crash()


## Como en GTA V: el choque se oye y se siente (sacudida, daño, silencio), pero NO corta la conversación. Si Wilmer está
## diciendo algo, la charla sigue tal cual y no hay queja encima; si estaba callado, suelta una sola queja corta (sin respuesta
## de Nash). El QTE tampoco se interrumpe.
func _play_crash() -> void:
	if drive_time - float(_last_said.get("crash", -999.0)) < crash_cooldown:
		return
	_crash_pending = false
	if GameFlow.qte_active or DialogueManager.is_playing():
		return
	# Wilmer tiene una sola queja ante un choque (TAXI_CHOQUE_2); cuando maneja Nash (código secreto) sus pensamientos sí alternan
	# entre NASH_MANEJA_CHOQUE_1 y _2 (CHEAT_LINES).
	var crash_node := "TAXI_CHOQUE_%d" % (1 + _crash_index % 2) if DialogueManager.has_node_id("TAXI_CHOQUE_1") else "TAXI_CHOQUE_2"
	if Cheats.nash_drives():
		crash_node = "NASH_MANEJA_CHOQUE_%d" % (1 + _crash_index % 2)
	if _say(crash_node, "crash", crash_cooldown):
		_crash_index += 1


var _crash_pending := false


func _on_node_event(event_name: String, _node_id: String) -> void:
	if event_name == "start_drive":
		_begin_drive()
	elif event_name == "chicha_on":
		chicha_on = true
		radio.turn_on_default()  # Wilmer prende la radio: se sintoniza y entra la cumbia (la rueda del ratón cambia de estación)


func _begin_drive() -> void:
	if mode != Mode.WAIT:
		return
	mode = Mode.DRIVE
	drive_time = 0.0
	_place_chase_camera(0.0, true)  # corta del plano de Nash sentado a la cámara de persecución
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # el ratón mueve la cámara
	_car.controllable = true
	_drive_hud.visible = true
	drive_started.emit()


## Llegando a la garita: aviso de frenar; el jugador sigue manejando (antes el taxi frenaba solo y parecía manejarse por su cuenta).
func _begin_parking() -> void:
	if mode != Mode.DRIVE or _parking:
		return
	_parking = true
	_qte.cancel()
	_car.set_meta("park_s", stop_s())  # el piloto de las pruebas (tests/taxi_bot.gd) frena para parar aquí
	GameFlow.show_prompt("FRENA FRENTE A LA GARITA")


## ¿Ya se detuvo en la zona de parada? ¿O se pasó y chocó con la tranquera?
func _check_parked() -> void:
	var line := stop_s()
	if _car.s > line + PARK_AFTER:  # se pasó: la tranquera lo para en seco
		Sfx.play("crash_light", -4.0)
		_finish_parking()
	elif _car.s >= line - PARK_BEFORE and absf(_car.speed) < PARK_SPEED:
		_finish_parking()


func _finish_parking() -> void:
	_parking = false
	GameFlow.hide_prompt()
	_car.controllable = false
	_car.speed = 0.0
	mode = Mode.STOPPING
	drive_ended.emit()
	_on_car_stopped()


func _on_car_stopped() -> void:
	if mode != Mode.STOPPING:
		return
	mode = Mode.ARRIVED
	Sfx.play("handbrake", -7.0)
	_drive_hud.visible = false
	_scale_castle()
	for vehicle: Node in _traffic:  # la calle de la garita queda libre para el plano de llegada
		vehicle.freeze()
	_arrival_cam.make_current()
	arrived.emit()
	_direct_arrival()
	DialogueManager.play_node("NASH_MANEJA_LLEGADA" if Cheats.nash_drives() else "TAXI_LLEGADA")


## La conversación de la llegada se ve solo desde afuera, con tomas del ambiente y de lo que viene (nunca dentro del taxi):
## línea 1 el plano general (Cráter y la torre), línea 2 más cerca y bajo, hacia la garita y su letrero, línea 3 inclinándose
## hacia la torre iluminada del Castillo de Lourdes. La cámara se desliza hacia cada plano sin cortes bruscos.
func _direct_arrival() -> void:
	_arrival_line = 0
	_arrival_pos = _arrival_cam.global_position
	_arrival_basis = _arrival_cam.global_basis
	_arrival_base_pos = _arrival_pos
	_arrival_base_basis = _arrival_basis
	if not DialogueManager.line_started.is_connected(_on_arrival_line):
		DialogueManager.line_started.connect(_on_arrival_line)


func _on_arrival_line(_speaker: String, _text: String, _duration: float, _thought: bool) -> void:
	if mode != Mode.ARRIVED:
		return
	_arrival_line += 1
	var fwd := -_arrival_base_basis.z
	match _arrival_line:
		2:  # más cerca y a ras de la calle, hacia la garita
			_arrival_pos = _arrival_base_pos + fwd * 8.0 + Vector3(0.0, -1.0, 0.0)
			_arrival_basis = _arrival_base_basis.rotated(_arrival_base_basis.x, 0.05)
		3:  # sube la mirada hacia la torre iluminada
			_arrival_pos = _arrival_base_pos + fwd * 10.0 + Vector3(0.0, -0.9, 0.0)
			_arrival_basis = _arrival_base_basis.rotated(_arrival_base_basis.x, 0.32).rotated(Vector3.UP, 0.1)


## Plano de llegada: cámara exterior que se acerca despacio y cambia de plano con cada línea.
func _process_arrival(delta: float) -> void:
	var drift := -_arrival_base_basis.z * (arrival_drift / 8.0) * delta
	_arrival_pos += drift
	var k := 1.0 - exp(-2.2 * delta)
	_arrival_cam.global_position = _arrival_cam.global_position.lerp(_arrival_pos, k)
	_arrival_cam.global_basis = _arrival_cam.global_basis.slerp(_arrival_basis, k)
	_rain.global_position = _arrival_cam.global_position + Vector3(0, 12, 0)


func _on_qte_finished(success: bool) -> void:
	if success:
		_car.boost(qte_boost, qte_boost_seconds)
	if mode == Mode.DRIVE:
		var line := _cheat_line("TAXI_QTE_OK" if success else "TAXI_QTE_FAIL")
		spoken.append(line)
		DialogueManager.play_node(line)


## Coloca el Castillo de Lourdes sobre su cerro, delante de la garita, de cara a la ArrivalCam; se ve durante todo el viaje.
func _place_castle() -> void:
	if castle_relocated:
		return
	castle_relocated = true
	_castle_drop = _castle.global_position.y - _mesa.global_position.y  # la meseta cuelga bajo el castillo
	# Dentro del plano de llegada: delante de la ArrivalCam, un poco a la izquierda del cartel de Cráter (la tercera toma sube la
	# mirada hacia ella) y lo bastante cerca para que se vea bien al llegar.
	var fwd := -_arrival_cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized().rotated(Vector3.UP, castle_arrival_yaw)
	var spot := _arrival_cam.global_position + fwd * castle_arrival_distance
	spot.y = _arrival_cam.global_position.y - 2.3 + castle_arrival_rise  # 2.3 = altura de la ArrivalCam sobre el taxi detenido
	var toward := _arrival_cam.global_position - spot
	toward.y = 0.0
	_castle_spot = spot
	_castle.global_transform = Transform3D(Basis.looking_at(-toward.normalized(), Vector3.UP), spot)
	_mesa.global_position = spot - Vector3(0.0, _castle_drop, 0.0)
	_castle.visible = true
	_mesa.visible = true
	for root: Node3D in [_castle, _mesa]:  # la niebla se comería la torre a 400 m: sus materiales no la reciben
		for node in root.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := node as MeshInstance3D
			for i in mesh_node.get_surface_override_material_count():
				var material := mesh_node.get_active_material(i)
				if material is BaseMaterial3D:
					(material as BaseMaterial3D).disable_fog = true


## De lejos el castillo va más grande (y su meseta con él) y se encoge hasta su tamaño real al llegar a la garita.
func _scale_castle() -> void:
	var ratio := clampf(_car.s / maxf(road.length, 1.0), 0.0, 1.0) if mode != Mode.ARRIVED else 1.0
	var factor := lerpf(castle_far_scale, 1.0, ratio)
	_castle.scale = Vector3.ONE * factor
	if _mesa != null:
		_mesa.scale = Vector3.ONE * factor
		_mesa.global_position = _castle_spot - Vector3(0.0, _castle_drop * factor, 0.0)
	_castle.global_position = _castle_spot
