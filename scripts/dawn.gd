extends "res://scripts/level.gd"
## Epílogo "PASCO, 6:00 A.M.": una cinemática distinta para cada final.
## GameFlow arranca solo el nodo PASCO_<FINAL> de Dialogues.json (locutor de radio + portada del periódico);
## este script pone la imagen: cielo, luces del tajo, camiones, multitud y cámara.
##   VERDADERO  amanecer dorado; las luces del tajo se encienden en cascada; la gente celebra; el tajo trabaja
##   PAZFRIA    amanecer gris; luces fijas y tenues; la multitud se dispersa en silencio; el tajo vuelve despacio
##   APAGADA    cielo oscuro; las luces del tajo se apagan una por una; plaza casi vacía; camiones parados
##   ORGULLO    cielo encapotado; plaza llena y apretada; el tajo, detenido
## Para ver uno suelto:  Godot --path . res://scenes/Dawn.tscn -- --ending=END_APAGADA

const NIGHT_SKY := Color(0.03, 0.05, 0.09)
const CROWD_COUNT := 90
const PLAZA_CENTER := Vector3(0, 0, 14)

const LOOKS := {
	"END_VERDADERO": {
		"sky": Color(0.96, 0.62, 0.30), "fog": Color(0.85, 0.55, 0.35), "ambient": Color(0.55, 0.42, 0.34),
		"sun_energy": 1.5, "sun_color": Color(1.0, 0.76, 0.45),
		"lamps": "cascade_on", "crowd": "cheer", "trucks": 8.0, "banner": true,
		"cam_from": Vector3(0, 3, 42), "cam_to": Vector3(0, 24, 54), "cam_look": Vector3(0, -2, -170), "cam_seconds": 16.0,
	},
	"END_PAZFRIA": {
		"sky": Color(0.55, 0.60, 0.66), "fog": Color(0.58, 0.62, 0.67), "ambient": Color(0.40, 0.43, 0.48),
		"sun_energy": 0.3, "sun_color": Color(0.8, 0.85, 0.95),
		"lamps": "steady", "crowd": "disperse", "trucks": 16.0, "banner": false,
		"cam_from": Vector3(-26, 4, 44), "cam_to": Vector3(26, 4, 44), "cam_look": Vector3(0, 2, -20), "cam_seconds": 16.0,
	},
	"END_APAGADA": {
		"sky": Color(0.09, 0.11, 0.17), "fog": Color(0.10, 0.12, 0.18), "ambient": Color(0.10, 0.12, 0.18),
		"sun_energy": 0.0, "sun_color": Color(0.5, 0.6, 0.9),
		"lamps": "cascade_off", "crowd": "empty", "trucks": 0.0, "banner": false,
		"cam_from": Vector3(0, 6, 12), "cam_to": Vector3(0, 20, 62), "cam_look": Vector3(0, -2, -170), "cam_seconds": 16.0,
	},
	"END_ORGULLO": {
		"sky": Color(0.62, 0.42, 0.34), "fog": Color(0.55, 0.40, 0.36), "ambient": Color(0.42, 0.34, 0.32),
		"sun_energy": 0.7, "sun_color": Color(1.0, 0.7, 0.5),
		"lamps": "all_on", "crowd": "packed", "trucks": 0.0, "banner": true,
		"cam_from": Vector3(0, 1.7, 24), "cam_to": Vector3(0, 2.6, 6), "cam_look": Vector3(0, 3, -30), "cam_seconds": 16.0,
	},
}

var ending := "END_VERDADERO"
var look: Dictionary = {}

var _t := 0.0
var _cam_progress := 0.0
var _crowd_base: Array[Vector3] = []
var _crowd_phase: Array[float] = []

@onready var _env: Environment = $WorldEnvironment.environment
@onready var _sun: DirectionalLight3D = $Sun
@onready var _crowd: MultiMeshInstance3D = $Crowd
@onready var _cam: Camera3D = $Cam
@onready var _banner: Node3D = $Banner
@onready var _tag: Label = %DawnTag


func _ready() -> void:
	ending = ConsequenceManager.get_ending_or_default()
	look = LOOKS[ending]
	_setup_world()
	_setup_crowd()
	_start_lamps()
	_start_trucks()
	_start_camera()
	super._ready()  # GameFlow arranca el nodo PASCO_<FINAL> (el listener de la UI ya existe)


func _process(delta: float) -> void:
	_t += delta
	var from: Vector3 = look["cam_from"]
	var to: Vector3 = look["cam_to"]
	_cam.global_position = from.lerp(to, _cam_progress)
	_cam.look_at(look["cam_look"])
	_update_crowd()


# ---------- cielo y luz ----------

func _setup_world() -> void:
	_env.background_color = NIGHT_SKY
	_env.fog_light_color = NIGHT_SKY
	_env.ambient_light_color = NIGHT_SKY
	_sun.light_energy = 0.0
	_sun.light_color = look["sun_color"]
	_banner.visible = look["banner"]
	var seconds := 9.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_env, "background_color", look["sky"], seconds)
	tween.tween_property(_env, "fog_light_color", look["fog"], seconds)
	tween.tween_property(_env, "ambient_light_color", look["ambient"], seconds)
	tween.tween_property(_sun, "light_energy", float(look["sun_energy"]), seconds)
	_tag.modulate.a = 0.0
	create_tween().tween_property(_tag, "modulate:a", 1.0, 1.5).set_delay(1.0)


# ---------- luces del tajo ----------

func _start_lamps() -> void:
	var lamps: Array = get_tree().get_nodes_in_group("dawn_lamps")
	var mode: String = look["lamps"]
	match mode:
		"cascade_on":
			# de abajo (terrazas más hondas, índice mayor) hacia arriba
			lamps.sort_custom(func(a: Node, b: Node) -> bool: return int(a.get_meta("level")) > int(b.get_meta("level")))
			for i in lamps.size():
				_set_lamp(lamps[i], 0.0)
				_fade_lamp(lamps[i], 3.0, 1.5 + i * 0.12)
		"cascade_off":
			lamps.shuffle()
			for i in lamps.size():
				_set_lamp(lamps[i], 3.0)
				_fade_lamp(lamps[i], 0.0, 1.5 + i * 0.13)
		"steady":
			for lamp: Node in lamps:
				_set_lamp(lamp, 1.2)
		_:
			for lamp: Node in lamps:
				_set_lamp(lamp, 3.0)


func _set_lamp(lamp: Node, energy: float) -> void:
	((lamp as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = energy


func _fade_lamp(lamp: Node, energy: float, delay: float) -> void:
	var material := (lamp as MeshInstance3D).material_override as StandardMaterial3D
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(material, "emission_energy_multiplier", energy, 0.5)


func _start_trucks() -> void:
	var period: float = look["trucks"]
	if period <= 0.0:
		return  # camiones parados: "tajo detenido"
	for truck: Node3D in $Tajo/Trucks.get_children():
		var x0 := truck.position.x
		var tween := create_tween().set_loops()
		tween.tween_property(truck, "position:x", x0 - 22.0, period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(truck, "position:x", x0 + 22.0, period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------- cámara ----------

func _start_camera() -> void:
	create_tween().tween_property(self, "_cam_progress", 1.0, float(look["cam_seconds"])) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------- multitud ----------

func _setup_crowd() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 600
	var packed: bool = look["crowd"] == "packed"
	for i in CROWD_COUNT:
		var x := rng.randf_range(-16.0, 16.0) if packed else rng.randf_range(-24.0, 24.0)
		var z := rng.randf_range(6.0, 20.0) if packed else rng.randf_range(2.0, 28.0)
		_crowd_base.append(Vector3(x, 0.85, z))
		_crowd_phase.append(rng.randf() * TAU)


func _update_crowd() -> void:
	var mm := _crowd.multimesh
	var mode: String = look["crowd"]
	for i in CROWD_COUNT:
		var pos := _crowd_base[i]
		var s := 1.0
		match mode:
			"cheer":  # saltan y festejan
				pos.y += absf(sin(_t * 5.0 + _crowd_phase[i])) * 0.45
			"disperse":  # se alejan de la plaza y se van apagando de a poco, sin ruido
				var away := (pos - PLAZA_CENTER)
				away.y = 0.0
				pos += away.normalized() * _t * (0.5 + 0.3 * sin(_crowd_phase[i]))
				s = clampf(1.0 - (_t - 4.0 - _crowd_phase[i]) / 5.0, 0.0, 1.0)
			"empty":  # casi nadie
				if i >= 8:
					s = 0.0
				pos.x *= 1.4
			"packed":  # plaza llena, firmes
				pos.y += absf(sin(_t * 1.5 + _crowd_phase[i])) * 0.05
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * maxf(s, 0.001)), pos))
