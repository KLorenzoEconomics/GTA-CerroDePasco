extends "res://scripts/level.gd"
## Epílogo "PASCO, 6:00 A.M.": una cinemática distinta para cada final.
## GameFlow arranca solo el nodo PASCO_<FINAL> de Dialogues.json (locutor de radio + portada del periódico);
## este script pone la imagen: cielo, luces del tajo, camiones, multitud (los mineros de Meshy, con carteles) y cámara.
## La escena la arma dev/build_dawn.gd con los recursos del resto del juego (concreto y fachadas del terminal, roca del tajo, cerros...).
##   VERDADERO  amanecer dorado; las luces del tajo se encienden en cascada; la gente celebra; el tajo trabaja
##   PAZFRIA    amanecer gris; luces fijas y tenues; los mineros vuelven al turno hacia el tajo en grupos sueltos, cada grupo a su
##              ritmo y todos caminando (nadie se queda parado); sin el castillo; la plaza que se vacía, de frente y de espaldas hacia la neblina
##   APAGADA    cielo carbón y lluvia; las luces del tajo se apagan una por una; camiones parados: el paro. Los mineros, reunidos en semicírculo
##              con sus carteles frente a Lucía Quispe, al frente, que los arenga («¡a la plaza!»)
##   ORGULLO    cielo encapotado; plaza llena y apretada frente a la cámara, con carteles; el tajo, detenido
## Para ver uno suelto:  Godot --path . res://scenes/Dawn.tscn -- --ending=END_APAGADA

const NIGHT_SKY := Color(0.03, 0.05, 0.09)
const CROWD_COUNT := 140
const MINERS := "res://assets/characters/npc/mineros/minero_%s_mesh.res"
const SIGN_IDS := ["PARAMOS", "SIN_MINEROS", "PULMONES", "RESPETO", "JUSTICIA"]
## Los mineros más cercanos a la cámara son modelos animados (Mixamo: Cheering, Fist Pump, Shouting, Breathing Idle, caminata); el resto, mallas
## de MultiMesh. Cada tipo de multitud usa unas animaciones y una velocidad.
const CrowdMiners := preload("res://scripts/crowd_miners.gd")
const LuciaLook := preload("res://scripts/lucia_look.gd")
const StrikeAmbience := preload("res://scripts/strike_ambience.gd")
const ANIMATED_COUNT := 48
## Paz fría: todos caminan; los más cercanos a la cámara son modelos animados (más que en los otros finales) y los de atrás, que son mallas
## fijas, se balancean con el compás del paso (rebote y vaivén) para que no parezcan deslizarse de pie.
const ANIMATED_COUNT_WALK := 90
const WALK_STEP_HZ := 1.7
const MINER_ANIMS := {
	"cheer": [&"cheer", &"fist", &"cheer", &"shout"], "packed": [&"fist", &"shout", &"fist", &"idle"],
	"disperse": [&"walk"], "empty": [&"idle"], "strike": [&"idle", &"shout", &"fist", &"idle"],
}
## Ciudad apagada: Lucía de pie al frente de los mineros en paro, que la rodean en semicírculo (centro, radios y abertura).
const LEADER_SPOT := Vector3(0.0, 0.12, 25.0)
const STRIKE_CENTER := Vector3(0.0, 0.0, 22.0)
const STRIKE_RADIUS := Vector2(2.6, 10.0)
const PLAZA_TOP := 0.12  # el concreto de la plaza
const STRIKE_FOG := 0.0042  # menos bruma: detrás de los mineros se ven los edificios y los cerros
const STRIKE_BANNER_RISE := 1.5  # la banderola sobre los carteles, que no le tapen el texto
## Paz fría: cuántos grupos vuelven al tajo, su paso (m/s, cada grupo el suyo) y cuánto (s) tarda en arrancar el más lento (todos ya caminan
## a los pocos segundos: nadie se queda parado en medio de la plaza).
const DISPERSE_GROUPS := 24
const DISPERSE_SPEED := Vector2(0.7, 1.25)
const DISPERSE_START_DELAY := 0.5
const PLAZA_CENTER := Vector3(0, 0, 14)

const LOOKS := {
	"END_VERDADERO": {
		"sky": Color(0.96, 0.62, 0.30), "sky_top": Color(0.32, 0.42, 0.62), "cloud": Color(1.0, 0.72, 0.5, 0.45),
		"fog": Color(0.85, 0.55, 0.35), "ambient": Color(0.55, 0.42, 0.34),
		"fill": 0.5, "sun_energy": 1.5, "sun_color": Color(1.0, 0.76, 0.45),
		"lamps": "cascade_on", "crowd": "cheer", "trucks": 8.0, "banner": true,
		"shots": [[Vector3(0, 3, 42), Vector3(0, 24, 54), Vector3(0, -2, -170), Vector3(0, -2, -170), 70.0, 16.0]],
	},
	"END_PAZFRIA": {
		"sky": Color(0.55, 0.60, 0.66), "sky_top": Color(0.36, 0.41, 0.48), "cloud": Color(0.7, 0.74, 0.8, 0.7),
		"fog": Color(0.58, 0.62, 0.67), "ambient": Color(0.40, 0.43, 0.48),
		"fill": 0.45, "sun_energy": 0.3, "sun_color": Color(0.8, 0.85, 0.95),
		"lamps": "steady", "crowd": "disperse", "trucks": 16.0, "banner": false,
		"shots": [  # "Hubo firma… pero nadie aplaudió": la plaza que se vacía; "una calma que pesa": de frente, con la mirada al piso; "bajaron al tajo": de espaldas
			[Vector3(0, 9.5, 41), Vector3(0, 8.5, 38), Vector3(0, 0.6, 2), Vector3(0, 0.6, 2), 46.0, 4.4],
			[Vector3(2.2, 1.2, 17.5), Vector3(2.2, 1.2, 15.5), Vector3(0.4, 1.45, 28), Vector3(0.4, 1.45, 26), 30.0, 3.3],
			[Vector3(-1.5, 1.45, 36), Vector3(-1.5, 1.45, 27), Vector3(-2, 1.9, -40), Vector3(-2, 1.9, -40), 24.0, 9.0],
		],
	},
	"END_APAGADA": {
		"sky": Color(0.2, 0.135, 0.115), "sky_top": Color(0.04, 0.042, 0.058), "cloud": Color(0.26, 0.22, 0.23, 0.95),
		"fog": Color(0.105, 0.085, 0.085), "ambient": Color(0.26, 0.24, 0.26),
		"fill": 0.3, "sun_energy": 0.0, "sun_color": Color(0.5, 0.6, 0.9),
		"lamps": "cascade_off", "crowd": "strike", "trucks": 0.0, "banner": true,
		"shots": [  # "Nadie firmó... el tajo amaneció mudo": sus luces mueren una a una; "solo se escucha la lluvia": los mineros; "y la rabia": Lucía
			[Vector3(-9, 4.5, -38), Vector3(-3, 4.5, -38), Vector3(0, -2, -170), Vector3(0, -2, -170), 34.0, 6.3],
			[Vector3(10, 1.2, 22), Vector3(8, 1.2, 22), Vector3(3.5, 1.9, 5.5), Vector3(3.5, 1.9, 5.5), 34.0, 3.2],
			[Vector3(3.6, 1.12, 25.9), Vector3(3.0, 1.12, 25.8), Vector3(0, 1.47, 24.9), Vector3(0, 1.47, 24.9), 27.0, 8.0],
		],
	},
	"END_ORGULLO": {
		"sky": Color(0.62, 0.42, 0.34), "sky_top": Color(0.2, 0.2, 0.26), "cloud": Color(0.55, 0.4, 0.36, 0.9),
		"fog": Color(0.55, 0.40, 0.36), "ambient": Color(0.42, 0.34, 0.32),
		"fill": 0.55, "sun_energy": 0.7, "sun_color": Color(1.0, 0.7, 0.5),
		"lamps": "all_on", "crowd": "packed", "trucks": 0.0, "banner": true,
		"shots": [  # "Se acabó el tiempo": la plaza llena; la primera fila; los puños; y la grúa hasta el tajo detenido
			[Vector3(0, 1.3, 31), Vector3(0, 1.5, 27), Vector3(0, 3, 0), Vector3(0, 3, 0), 46.0, 3.4],
			[Vector3(-11, 1.45, 21), Vector3(-6, 1.45, 21), Vector3(-8, 1.75, 12), Vector3(-3, 1.75, 12), 30.0, 3.5],
			[Vector3(2.4, 0.6, 19.5), Vector3(1.6, 0.6, 19.5), Vector3(0, 3.4, 10), Vector3(0, 3.8, 10), 40.0, 3.0],
			[Vector3(0, 2.2, 25), Vector3(0, 15, 36), Vector3(0, 2.4, -10), Vector3(0, -1, -90), 50.0, 8.0],
		],
	},
}

var ending := "END_VERDADERO"
var look: Dictionary = {}

var _t := 0.0
var _shot := 0  # plano en curso de look["shots"] y cuánto lleva
var _shot_t := 0.0
var _crowd_base: Array[Vector3] = []
var _crowd_phase: Array[float] = []
var _crowd_yaw: Array[float] = []
var _crowd_now: Array[Vector3] = []
var _crowd_speed: Array[float] = []  # paz fría: paso de cada minero (el de su grupo, con un poco de variación)
var _crowd_delay: Array[float] = []  # paz fría: cuándo arranca
var _crowd_drift: Array[float] = []  # paz fría: desvío lateral del rumbo de su grupo (x por cada metro hacia el tajo)
var _animated := {}  # índice de la multitud -> modelo animado
var _signs: Array[Dictionary] = []  # {"node": Node3D, "i": índice del minero que lo sostiene}
var _sky: ProceduralSkyMaterial
var _ambience: StrikeAmbience

@onready var _env: Environment = _own_environment()
@onready var _sun: DirectionalLight3D = $Sun
@onready var _fill: DirectionalLight3D = $Fill
@onready var _crowd_a: MultiMeshInstance3D = $Crowd
@onready var _crowd_b: MultiMeshInstance3D = $Crowd2
@onready var _cam: Camera3D = $Cam
@onready var _banner: Node3D = $Banner
@onready var _tag: Label = %DawnTag


func _ready() -> void:
	ending = ConsequenceManager.get_ending_or_default()
	look = LOOKS[ending]
	_setup_world()
	_setup_crowd()
	_setup_signs()
	_start_lamps()
	_start_trucks()
	if ending == "END_APAGADA":
		_setup_strike()
	Sfx.start_dawn(ending)
	super._ready()  # GameFlow arranca el nodo PASCO_<FINAL> (el listener de la UI ya existe)


func _process(delta: float) -> void:
	_t += delta
	_update_camera(delta)
	if _ambience != null:
		_ambience.follow(_cam.global_position)
	_update_crowd()


# ---------- cielo y luz ----------

func _setup_world() -> void:
	_sky = _env.sky.sky_material as ProceduralSkyMaterial
	_sky.sky_top_color = NIGHT_SKY
	_sky.sky_horizon_color = NIGHT_SKY
	_sky.ground_horizon_color = NIGHT_SKY
	_sky.ground_bottom_color = NIGHT_SKY
	_sky.sky_cover_modulate = Color(1, 1, 1, 0)
	_env.fog_light_color = NIGHT_SKY
	_env.ambient_light_color = NIGHT_SKY
	_sun.light_energy = 0.0
	_sun.light_color = look["sun_color"]
	_banner.visible = look["banner"]
	var castle := get_node_or_null("CastilloDeLourdes")
	if castle != null and (ending == "END_APAGADA" or ending == "END_PAZFRIA"):
		castle.visible = false  # la ciudad apagada: ni su torre iluminada se ve; en la paz fría, tampoco (el plano es la gente)
	var seconds := 9.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_sky, "sky_horizon_color", look["sky"], seconds)
	tween.tween_property(_sky, "ground_horizon_color", look["fog"], seconds)
	tween.tween_property(_sky, "sky_top_color", look["sky_top"], seconds)
	tween.tween_property(_sky, "sky_cover_modulate", look["cloud"], seconds)
	tween.tween_property(_env, "fog_light_color", look["fog"], seconds)
	tween.tween_property(_env, "ambient_light_color", look["ambient"], seconds)
	tween.tween_property(_sun, "light_energy", float(look["sun_energy"]), seconds)
	tween.tween_property(_fill, "light_energy", float(look["fill"]), seconds)
	_tag.modulate.a = 0.0
	create_tween().tween_property(_tag, "modulate:a", 1.0, 1.5).set_delay(1.0)


## Una copia del Environment de la escena: GameFlow.preloaded mantiene viva la escena y la niebla de un final seguiría en el siguiente.
func _own_environment() -> Environment:
	var holder := $WorldEnvironment as WorldEnvironment
	holder.environment = holder.environment.duplicate()
	return holder.environment


## Dirige el final por planos: cada uno [desde, hasta, mira desde, mira hasta, fov, segundos], con corte seco al siguiente; el movimiento es constante
## (un plano que se corta no frena) y el último se queda hasta que el nodo termina. Los cortes siguen lo que va diciendo el locutor.
func _update_camera(delta: float) -> void:
	var shots: Array = look["shots"]
	_shot_t += delta
	while _shot < shots.size() - 1 and _shot_t >= float(shots[_shot][5]):
		_shot_t -= float(shots[_shot][5])
		_shot += 1
	var shot: Array = shots[_shot]
	var u := clampf(_shot_t / float(shot[5]), 0.0, 1.0)
	_cam.fov = float(shot[4])
	_cam.look_at_from_position((shot[0] as Vector3).lerp(shot[1], u), (shot[2] as Vector3).lerp(shot[3], u))


## Ciudad apagada: la lluvia y la luz de la calle sobre el paro, y la banderola se lee por encima de los carteles.
func _setup_strike() -> void:
	_ambience = StrikeAmbience.new()
	_ambience.name = "StrikeAmbience"
	add_child(_ambience)
	_env.fog_density = STRIKE_FOG
	for piece: Node3D in _banner.get_children():
		if piece.name.begins_with("Pole"):  # los palos siguen en el suelo: crecen lo que sube la tela
			piece.scale.y = (piece.scale.y * 6.6 + STRIKE_BANNER_RISE) / 6.6
			piece.position.y += STRIKE_BANNER_RISE * 0.5
		elif not piece.name.begins_with("Rope"):
			piece.position.y += STRIKE_BANNER_RISE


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


# ---------- multitud ----------

func _setup_crowd() -> void:
	var mode: String = look["crowd"]
	# pose de cada mitad: festejan (brazos arriba y puños), plaza llena (puños), el resto (relajados)
	var poses := {"cheer": ["cheer", "fist"], "packed": ["fist", "fist"], "disperse": ["relaxed", "relaxed"], "empty": ["relaxed", "relaxed"],
		"strike": ["relaxed", "fist"]}
	for n in 2:
		var mesh := load(MINERS % poses[mode][n]) as Mesh
		_brighten(mesh)
		(_crowd_a if n == 0 else _crowd_b).multimesh.mesh = mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 600
	var packed: bool = mode == "packed"
	# paz fría: grupos (centro, radio, paso, retraso y desvío propios) y a cuál va cada minero (grupos de 2 a 10)
	var group_info: Array[Dictionary] = []
	var groups: Array[int] = []
	if mode == "disperse":
		for g in DISPERSE_GROUPS:
			group_info.append({"center": Vector3(rng.randf_range(-21.0, 21.0), 0.0, rng.randf_range(0.0, 34.0)),
				"radius": rng.randf_range(0.9, 2.2), "speed": rng.randf_range(DISPERSE_SPEED.x, DISPERSE_SPEED.y),
				"delay": rng.randf_range(0.0, DISPERSE_START_DELAY), "drift": rng.randf_range(-0.14, 0.14)})
		var weights: Array[float] = []
		for g in DISPERSE_GROUPS:
			weights.append(rng.randf_range(0.3, 1.6))
		for i in CROWD_COUNT:
			groups.append(rng.rand_weighted(PackedFloat32Array(weights)))
	_crowd_now.resize(CROWD_COUNT)
	for i in CROWD_COUNT:
		var x := rng.randf_range(-17.0, 17.0) if packed else rng.randf_range(-26.0, 26.0)
		var z := rng.randf_range(2.0, 17.0) if packed else rng.randf_range(0.0, 30.0)
		var speed := 0.0
		var delay := 0.0
		var drift := 0.0
		if mode == "strike":  # en semicírculo del lado del tajo, de cara a Lourdes, más apretados adelante
			var ring := pow(rng.randf(), 0.7)
			var angle := rng.randf_range(-1.25, 1.25) + PI  # el arco abre hacia la cámara (+Z): ella habla de cara a ellos
			var radius := lerpf(STRIKE_RADIUS.x, STRIKE_RADIUS.y, ring)
			x = STRIKE_CENTER.x + sin(angle) * radius * 1.3
			z = STRIKE_CENTER.z + cos(angle) * radius
		if mode == "disperse":  # vuelven al turno en grupos sueltos de distinto tamaño (y unos pocos se quedan mirando)
			var group: int = groups[i]
			var center: Vector3 = group_info[group]["center"]
			var spot := Vector2(rng.randf_range(0.4, 1.0) * float(group_info[group]["radius"]), 0.0).rotated(rng.randf() * TAU)
			x = center.x + spot.x
			z = center.z + spot.y
			speed = float(group_info[group]["speed"]) * rng.randf_range(0.92, 1.08)
			delay = float(group_info[group]["delay"]) + rng.randf_range(0.0, 0.2)
			drift = float(group_info[group]["drift"]) + rng.randf_range(-0.03, 0.03)
		_crowd_speed.append(speed)
		_crowd_delay.append(delay)
		_crowd_drift.append(drift)
		_crowd_base.append(Vector3(x, PLAZA_TOP, z))
		_crowd_phase.append(rng.randf() * TAU)
		# festejan y la plaza llena se planta frente a la cámara (la malla mira a +Z); el resto mira al azar
		var yaw := rng.randf_range(-0.5, 0.5)
		if mode == "empty":
			yaw = rng.randf() * TAU
		elif mode == "strike":
			var to_her := LEADER_SPOT - Vector3(x, 0.0, z)
			yaw = atan2(to_her.x, to_her.z) + rng.randf_range(-0.25, 0.25)  # miran a Lucía (la malla mira a +Z con yaw 0)
		elif mode == "disperse":
			yaw = atan2(_crowd_drift[i], -1.0) + rng.randf_range(-0.12, 0.12)  # hacia el tajo (-Z), con el desvío de su grupo
		_crowd_yaw.append(yaw)
		_crowd_now[i] = _crowd_base[i]
	_spawn_animated(mode, rng)


## Los `ANIMATED_COUNT` más cercanos a la cámara pasan a ser modelos con esqueleto, cada uno con su animación y su compás.
func _spawn_animated(mode: String, rng: RandomNumberGenerator) -> void:
	var order: Array = range(CROWD_COUNT)
	order.sort_custom(func(a: int, b: int) -> bool: return _crowd_base[a].z > _crowd_base[b].z)
	var count := ANIMATED_COUNT if mode != "empty" else 8
	if mode == "strike":
		_spawn_lucia()
	if mode == "disperse":
		count = ANIMATED_COUNT_WALK
	var anims: Array = MINER_ANIMS[mode]
	for k in count:
		var i: int = order[k]
		var anim: StringName = anims[rng.randi() % anims.size()]
		var model := CrowdMiners.spawn(self, anim, rng)
		if model == null:
			return
		_animated[i] = model


## Lucía Quispe (secretaria general del sindicato) al frente de los mineros en paro, arengándolos: de cara al semicírculo y de perfil a la
## cámara, con su chaqueta reflectiva a la luz para que sea lo primero que se ve.
func _spawn_lucia() -> void:
	var scene := load(LuciaLook.scene_path()) as PackedScene
	if scene == null:
		return
	var lucia := scene.instantiate() as Node3D
	lucia.name = "Lucia"
	add_child(lucia)
	lucia.position = LEADER_SPOT
	var to_crowd := STRIKE_CENTER - LEADER_SPOT
	lucia.rotation.y = atan2(-to_crowd.x, -to_crowd.z)  # los modelos con esqueleto miran a -Z con yaw 0
	if lucia.has_method("play"):
		lucia.call("play", &"argue", 0.3)
	var key := OmniLight3D.new()  # una luz suave sobre ella, que no se pierda contra la multitud (el color cálido lo pone la luz de la calle)
	key.position = LEADER_SPOT + Vector3(2.0, 2.6, 2.2)
	key.light_color = Color(1.0, 0.9, 0.82)
	key.light_energy = 2.8
	key.omni_range = 7.0
	add_child(key)
	var crowd_light := OmniLight3D.new()  # y la primera fila de mineros, para que se lean las caras y los carteles
	crowd_light.position = STRIKE_CENTER + Vector3(0.0, 4.5, 1.5)
	crowd_light.light_color = Color(1.0, 0.78, 0.6)
	crowd_light.light_energy = 3.0
	crowd_light.omni_range = 14.0
	add_child(crowd_light)


## Que la ropa oscura del minero de Meshy no se pierda: un poco de brillo propio con su misma textura (se comparte con el resto
## del juego; no se guarda en disco).
func _brighten(mesh: Mesh) -> void:
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var mat := mesh.surface_get_material(0) as StandardMaterial3D
	if mat != null and not mat.emission_enabled and mat.albedo_texture != null:
		mat.emission_enabled = true
		mat.emission_texture = mat.albedo_texture
		mat.emission_energy_multiplier = 0.3


## Carteles hechos a mano sobre la multitud de los finales con protesta (siguen a quien los sostiene).
func _setup_signs() -> void:
	var mode: String = look["crowd"]
	if mode != "cheer" and mode != "packed" and mode != "strike":
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.12)
	var box := BoxMesh.new()
	box.size = Vector3(0.045, 1.5, 0.045)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.35, 0.24, 0.14)
	for k in 18:
		var id: String = SIGN_IDS[k % SIGN_IDS.size()]
		var tex := load("res://assets/signs/SIGN_%s%s.png" % [id, "_WET" if k % 3 == 0 else ""]) as Texture2D
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.9
		mat.emission_enabled = true
		mat.emission_texture = tex
		mat.emission_energy_multiplier = 0.25
		var board := MeshInstance3D.new()
		board.mesh = quad
		board.material_override = mat
		board.position = Vector3(0.0, 0.75, 0.0)
		board.rotation.z = (float(k % 5) - 2.0) * 0.04
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var stick := MeshInstance3D.new()
		stick.mesh = box
		stick.material_override = wood
		stick.position = Vector3(0.0, -0.1, -0.03)
		var holder := Node3D.new()
		holder.add_child(board)
		holder.add_child(stick)
		add_child(holder)
		_signs.append({"node": holder, "i": (k * 7 + 3) % CROWD_COUNT})


func _update_crowd() -> void:
	var mode: String = look["crowd"]
	for i in CROWD_COUNT:
		var pos := _crowd_base[i]
		var s := 1.0
		var yaw := _crowd_yaw[i]
		var sway := 0.0
		match mode:
			"cheer":  # saltan y festejan
				pos.y += absf(sin(_t * 5.0 + _crowd_phase[i])) * 0.45
			"disperse":  # vuelven al turno en grupos, despacio y sin festejar: todos caminando
				var walked := maxf(_t - _crowd_delay[i], 0.0) * _crowd_speed[i]
				pos.z -= walked
				pos.x += walked * _crowd_drift[i] + sin(_t * 0.7 + _crowd_phase[i]) * 0.12  # no van en línea recta perfecta
				if walked > 0.0:  # la malla de los de atrás no tiene piernas animadas: rebote y vaivén al compás de su paso
					var stride := _t * PI * WALK_STEP_HZ * _crowd_speed[i] + _crowd_phase[i]
					pos.y += absf(sin(stride)) * 0.05
					sway = sin(stride) * 0.045
			"empty":  # casi nadie: solo los animados (o los 8 primeros si falta el modelo)
				if (not _animated.has(i)) if not _animated.is_empty() else i >= 8:
					s = 0.0
				pos.x *= 1.4
			"packed":  # plaza llena, firmes
				pos.y += absf(sin(_t * 1.5 + _crowd_phase[i])) * 0.05
			"strike":  # en paro, quietos escuchando (un leve balanceo)
				pos.y += absf(sin(_t * 1.1 + _crowd_phase[i])) * 0.02
		var basis := (Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, sway)).scaled(Vector3.ONE * maxf(s, 0.001))
		var mm := (_crowd_a if i % 2 == 0 else _crowd_b).multimesh
		if _animated.has(i):  # el modelo animado ocupa su lugar (la animación ya salta o camina: sin rebote a mano)
			var model := _animated[i] as Node3D
			model.position = _crowd_base[i] if mode == "cheer" or mode == "packed" or mode == "strike" else pos
			model.rotation.y = yaw + PI  # los modelos con esqueleto miran a -Z con yaw 0; las mallas, a +Z
			model.scale = Vector3.ONE * maxf(s, 0.001)
			model.visible = s > 0.01
			mm.set_instance_transform(i / 2, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), pos))
			_crowd_now[i] = model.position  # el cartel sigue al modelo, no al rebote de la malla escondida
			continue
		mm.set_instance_transform(i / 2, Transform3D(basis, pos))
		_crowd_now[i] = pos
	for sg: Dictionary in _signs:
		(sg["node"] as Node3D).global_position = _crowd_now[int(sg["i"])] + Vector3(0.28, 1.9, 0.2)
