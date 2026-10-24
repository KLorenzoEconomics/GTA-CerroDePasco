extends MultiMeshInstance3D
## Multitud de mineros: reparte `count` instancias al azar (semilla fija) en un rectángulo del plano XZ.
## Todos son el minero de Meshy (casco y chaleco naranja) y miran hacia `face_yaw` (PI = al norte, hacia las oficinas de Cráter).
## Unos cuantos (`raised_share`) levantan el puño hacia el edificio (hijo `Raised`, el mismo minero con un brazo en alto) y unos
## pocos llevan un cartel hecho a mano (cartón con letra irregular, algunos mojados) sostenido en alto y de frente al edificio;
## ver protest_signs.gd. No todos llevan cartel: "uno que otro".
## Se rellena al arrancar y no al construir la escena: un MultiMesh guardado desde Godot en modo
## headless pierde sus instancias.

const ProtestSigns := preload("res://scripts/protest_signs.gd")
const CrowdMiners := preload("res://scripts/crowd_miners.gd")

@export var count := 48
@export var x_range := Vector2(-15, 15)
@export var z_range := Vector2(15, 30)
@export var seed_value := 4338
## Pasillo central que se deja libre para el jugador (semiancho en X).
@export var clear_half_width := 2.0
@export var height := 0.0  # los mineros de Meshy tienen el origen en los pies
@export_range(0.0, 0.5) var sign_share := 0.2
@export_range(0.0, 1.0) var wet_share := 0.45
## Hacia dónde miran (giro sobre Y; la malla mira a +Z): 0 = hacia el sur, PI = hacia el norte (el edificio).
@export var face_yaw := 0.0
## Fracción que levanta el puño hacia el edificio (necesita el hijo MultiMeshInstance3D "Raised").
@export_range(0.0, 1.0) var raised_share := 0.0
## Cuánto se mecen (m) y qué tan rápido: respiran y se mueven un poco, como una multitud que espera.
@export var sway := 0.05
## Cuántos de esta multitud son el minero animado (scenes/models/npc_minero.scn, con esqueleto) en vez de la malla quieta: gritan, levantan
## el puño, festejan o respiran, cada uno a su compás. Se reparten parejo entre quienes no llevan cartel.
@export var animated_count := 0
@export var animated_anims: Array[StringName] = [&"shout", &"fist", &"idle", &"shout", &"fist"]

## Los carteles: {"holder": índice del minero, "node": Node3D, "id", "text", "wet", "phase", "yaw", "tilt"}.
var signs: Array[Dictionary] = []
var _time := 0.0
var _sign_cache := {}
var _transforms: Array[Transform3D] = []
var _raised: Array[bool] = []
var _phases: Array[float] = []
var _current: Array[Transform3D] = []
## Corrimiento lateral (m) de cada minero al abrir el pasillo (`open_lane`) y hacia dónde va.
var _shift: Array[float] = []
var _shift_target: Array[float] = []
var lane_open := false
var celebrating := false
var _raised_node: MultiMeshInstance3D
## Mineros animados: índice -> CharacterModel (y la animación que les toca cuando no caminan).
var _models := {}
var _model_anim := {}

## La mano que sostiene el cartel (brazo en alto de la malla "puño"), en el espacio del minero.
const SIGN_HAND := Vector3(0.28, 1.9, 0.05)
const HIDDEN := Transform3D(Basis(Vector3(0.0001, 0, 0), Vector3(0, 0.0001, 0), Vector3(0, 0, 0.0001)), Vector3.ZERO)


## Que la ropa oscura del minero de Meshy no se pierda en la noche: un poco de brillo propio con su misma textura (el material
## se comparte con la protesta de la sala; no se guarda en disco).
func _brighten(mesh: Mesh) -> void:
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var mat := mesh.surface_get_material(0) as StandardMaterial3D
	if mat != null and not mat.emission_enabled and mat.albedo_texture != null:
		mat.emission_enabled = true
		mat.emission_texture = mat.albedo_texture
		mat.emission_energy_multiplier = 0.35


func _ready() -> void:
	_brighten(multimesh.mesh)
	_transforms = crowd_transforms(count, x_range, z_range, seed_value, clear_half_width, height, face_yaw)
	var n := _transforms.size()
	multimesh.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	var raised_mm: MultiMesh = null
	var raised_node := get_node_or_null("Raised") as MultiMeshInstance3D
	if raised_node != null:
		raised_mm = raised_node.multimesh
		raised_mm.instance_count = n
		_brighten(raised_mm.mesh)
	var pick := RandomNumberGenerator.new()
	pick.seed = seed_value + 2
	for i in n:
		_raised.append(raised_mm != null and pick.randf() < raised_share)
		_phases.append(pick.randf() * TAU)
	var signs_for := ProtestSigns.assign(n, sign_share, wet_share, rng)
	var holders := {}
	for entry in signs_for:
		holders[entry["holder"]] = true
	_raised_node = raised_node
	_current.resize(n)
	_shift.resize(n)
	_shift_target.resize(n)
	_shift.fill(0.0)
	_shift_target.fill(0.0)
	for i in n:
		if holders.has(i) and raised_mm != null:
			_raised[i] = true  # quien lleva cartel lo sostiene con un brazo en alto
	_spawn_animated(holders, pick)
	for i in n:
		_apply(i, 0.0)
	for entry in signs_for:
		var node := ProtestSigns.make_sign(entry, bool(entry["wet"]), _sign_cache)
		add_child(node)
		entry["node"] = node
		entry["phase"] = rng.randf() * TAU
		entry["yaw"] = face_yaw + rng.randf_range(-0.35, 0.35)
		entry["tilt"] = rng.randf_range(-0.12, 0.12)
		node.position = (_current[entry["holder"]] as Transform3D) * SIGN_HAND
		node.rotation = Vector3(0.0, entry["yaw"], entry["tilt"])
		signs.append(entry)
	set_process(true)


## Cambia `animated_count` mineros (sin cartel, repartidos parejo) por el modelo con esqueleto, cada uno con su animación y su compás.
func _spawn_animated(holders: Dictionary, rng: RandomNumberGenerator) -> void:
	if animated_count <= 0:
		return
	var free: Array[int] = []
	for i in _transforms.size():
		if not holders.has(i):
			free.append(i)
	free.sort_custom(func(a: int, b: int) -> bool: return _transforms[a].origin.x < _transforms[b].origin.x)
	var take := mini(animated_count, free.size())
	for k in take:
		var i: int = free[int(float(k) * free.size() / take)]
		var anim: StringName = animated_anims[rng.randi() % animated_anims.size()]
		var model := CrowdMiners.spawn(self, anim, rng)
		if model == null:
			return
		_model_anim[i] = anim
		_models[i] = model


## Festejan (el acuerdo se firmó): los animados saltan con los brazos arriba o levantan el puño, la mitad de los quietos sube el puño y
## todos se mecen más.
func celebrate() -> void:
	var cheers: Array[StringName] = [&"cheer", &"fist", &"cheer"]
	for i: int in _models:
		_model_anim[i] = cheers[i % cheers.size()]
	if _raised_node != null:
		for i in _raised.size():
			if i % 2 == 0:
				_raised[i] = true
	sway = maxf(sway, 0.12)
	celebrating = true


## Cuántos mineros animados hay (las pruebas lo piden).
func animated_total() -> int:
	return _models.size()


## Dónde está el minero `i` ahora (un MultiMesh no se puede leer en headless: las pruebas piden las posiciones aquí).
func body_transform(i: int) -> Transform3D:
	return _current[i]


## Cuántos levantan el puño (y cuántos llevan cartel con un brazo en alto).
func raised_count() -> int:
	return _raised.count(true)


## Abre un pasillo libre en el centro (semiancho `half_width`): quienes estaban ahí se hacen a un lado, a izquierda o derecha.
func open_lane(half_width: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 9
	for i in _transforms.size():
		var x: float = _transforms[i].origin.x
		if absf(x) < half_width:
			var side := 1.0 if x >= 0.0 else -1.0
			_shift_target[i] = side * (half_width + 0.5 + rng.randf() * 0.9) - x
	lane_open = true


## Posición del minero `i` con su balanceo (cuerpo normal o con el puño en alto, según le toque).
func _apply(i: int, time: float) -> void:
	var xf := _transforms[i]
	xf.origin.x += _shift[i]
	var rock := sin(time * (1.1 + 0.4 * sin(_phases[i])) + _phases[i])
	xf.origin += Vector3(rock * sway, 0.0, 0.0)
	xf.basis = Basis(Vector3(0, 0, 1), -rock * sway * 0.35) * xf.basis
	_current[i] = xf
	if _models.has(i):  # el modelo animado ocupa su lugar (sin balanceo a mano: la animación ya se mueve); la malla quieta se esconde
		var model := _models[i] as CharacterModel
		var walking := absf(_shift_target[i] - _shift[i]) > 0.05
		var base := _transforms[i]
		var yaw := base.basis.get_euler().y + PI  # el modelo con esqueleto mira a -Z con giro 0; la malla, a +Z
		if walking:  # se hace a un lado caminando
			yaw = -PI * 0.5 if _shift_target[i] > _shift[i] else PI * 0.5
		model.position = base.origin + Vector3(_shift[i], 0.0, 0.0)
		model.rotation.y = yaw
		var wanted: StringName = &"walk" if walking else _model_anim[i]
		if model.current() != wanted:  # solo al cambiar: play() cada cuadro le quitaría su compás propio (speed_scale)
			model.play(wanted, 0.3)
		multimesh.set_instance_transform(i, HIDDEN)
		if _raised_node != null:
			_raised_node.multimesh.set_instance_transform(i, HIDDEN)
		return
	multimesh.set_instance_transform(i, HIDDEN if _raised[i] else xf)
	if _raised_node != null:
		_raised_node.multimesh.set_instance_transform(i, xf if _raised[i] else HIDDEN)


## Los carteles se mecen un poco, como si los sostuvieran con las manos, y la gente se balancea.
func _process(delta: float) -> void:
	_time += delta
	if lane_open:
		for i in _shift.size():
			_shift[i] = move_toward(_shift[i], _shift_target[i], delta * 2.2)
	for i in _transforms.size():
		_apply(i, _time)
	for entry in signs:
		var node: Node3D = entry["node"]
		node.position = (_current[entry["holder"]] as Transform3D) * SIGN_HAND
		node.rotation.z = entry["tilt"] + sin(_time * 1.8 + entry["phase"]) * 0.05


static func crowd_transforms(n: int, xr: Vector2, zr: Vector2, rng_seed: int, clear: float, y: float, yaw := 0.0) -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var out: Array[Transform3D] = []
	for i in n:
		var x := rng.randf_range(xr.x, xr.y)
		var z := rng.randf_range(zr.x, zr.y)
		if absf(x) < clear:
			x += 2.0 * clear * (1.0 if x >= 0.0 else -1.0)
		# cada uno de su estatura y mirando un poco distinto (alrededor de hacia dónde mira la multitud)
		var basis := Basis(Vector3.UP, yaw + rng.randf_range(-0.5, 0.5)).scaled(Vector3.ONE * rng.randf_range(0.94, 1.07))
		out.append(Transform3D(basis, Vector3(x, y, z)))
	return out
