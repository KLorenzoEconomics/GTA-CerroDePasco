extends Node3D
## Protesta de mineros NPC frente al ventanal de la sala: los mineros de Meshy (casco y chaleco naranja; ver
## dev/build_models.gd) con linternas frontales encendidas y, en unos pocos, carteles hechos a mano (cartón con letra
## irregular, algunos mojados) sostenidos en alto.
## `intensity` (0-1) marca cuánto se mueven: en calma se mecen despacio con los brazos abajo; durante las decisiones
## (intensity > HYPE_FROM) se balancean fuerte, saltan un poco y levantan los puños (una malla con un puño en alto o con
## los dos brazos arriba, según el minero). Quien lleva cartel lo sostiene siempre con el brazo en alto.
## Hijos esperados (MultiMeshInstance3D): Bodies (brazos abajo), BodiesFist, BodiesCheer y Lamps.
## Los MultiMesh se rellenan aquí, al arrancar (un MultiMesh guardado desde headless pierde sus instancias).

const ProtestSigns := preload("res://scripts/protest_signs.gd")
const CrowdMiners := preload("res://scripts/crowd_miners.gd")

@export var count := 70
@export var x_range := Vector2(-28, 28)
@export var z_range := Vector2(-66, -44)
@export var seed_value := 77
## Pasillo libre en el centro (semiancho en X): por ahí se aleja Nash en el final verdadero.
@export var clear_half_width := 2.4
## Cuántos llevan cartel ("uno que otro") y, de esos, cuántos están mojados.
@export_range(0.0, 0.5) var sign_share := 0.2
@export_range(0.0, 1.0) var wet_share := 0.45
@export var calm_intensity := 0.35
## Cuántos son el minero animado (con esqueleto) en vez de la malla quieta: los más cercanos al pasillo central, por donde camina Nash en
## el final verdadero. En calma respiran o gritan; con la consigna (intensity > HYPE_FROM) festejan o levantan el puño.
@export var animated_count := 26
@export var intensity := 0.35
## Desde esta intensidad los mineros levantan los puños.
const HYPE_FROM := 0.55
## La mano que sostiene el cartel (mano derecha en alto de la malla "puño"), respecto de los pies del minero.
const SIGN_HAND := Vector3(0.28, 1.9, 0.05)
const HEAD_LAMP := Vector3(0.0, 1.6, 0.17)

## Los carteles: {"holder": índice del minero, "node": Node3D, "id", "text", "wet", "phase", "yaw", "tilt"}.
var signs: Array[Dictionary] = []

var _time := 0.0
var _base: Array[Vector3] = []
var _phase: Array[float] = []
var _yaw: Array[float] = []
var _scale: Array[float] = []
var _holders := {}  # índice del minero -> true si lleva un cartel
var _cheer: Array[bool] = []  # al festejar: true = los dos brazos en alto, false = un puño
var _poses: Array[Vector3] = []  # última posición de cada minero (las pruebas la leen: un MultiMesh no se puede leer en headless)
var _tween: Tween
var _sign_cache := {}
var _models := {}  # índice -> CharacterModel
var _model_anims := {}  # índice -> [animación en calma, animación con la consigna]

@onready var _bodies: MultiMesh = $Bodies.multimesh
@onready var _bodies_fist: MultiMesh = $BodiesFist.multimesh
@onready var _bodies_cheer: MultiMesh = $BodiesCheer.multimesh
@onready var _lamps: MultiMesh = $Lamps.multimesh


func _ready() -> void:
	intensity = calm_intensity
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for mm: MultiMesh in [_bodies, _bodies_fist, _bodies_cheer, _lamps]:
		mm.instance_count = count
	for i in count:
		var x := rng.randf_range(x_range.x, x_range.y)
		if absf(x) < clear_half_width:
			x += 2.0 * clear_half_width * (1.0 if x >= 0.0 else -1.0)
		_base.append(Vector3(x, 0.0, rng.randf_range(z_range.x, z_range.y)))
		_phase.append(rng.randf() * TAU)
		_yaw.append(rng.randf_range(-0.4, 0.4))
		_scale.append(rng.randf_range(0.94, 1.07))
		_cheer.append(rng.randf() < 0.4)
		_poses.append(_base[i])
	_make_signs(seed_value + 1)
	_spawn_animated(rng)
	_update()


## Los `animated_count` sin cartel más cercanos al pasillo central pasan a ser modelos con esqueleto.
func _spawn_animated(rng: RandomNumberGenerator) -> void:
	if not is_visible_in_tree():
		return  # la protesta está oculta (hoy no se ve por el ventanal): no se cargan esqueletos que nadie ve
	var free: Array[int] = []
	for i in _base.size():
		if not _holders.has(i):
			free.append(i)
	free.sort_custom(func(a: int, b: int) -> bool: return absf(_base[a].x) < absf(_base[b].x))
	for k in mini(animated_count, free.size()):
		var i: int = free[k]
		var calm: StringName = [&"idle", &"shout", &"idle"][rng.randi() % 3]
		var hype: StringName = &"cheer" if _cheer[i] else &"fist"
		var model := CrowdMiners.spawn(self, calm, rng)
		if model == null:
			return
		_models[i] = model
		_model_anims[i] = [calm, hype]


## Cuántos mineros animados hay (las pruebas lo piden).
func animated_total() -> int:
	return _models.size()


func _make_signs(sign_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sign_seed
	for entry in ProtestSigns.assign(count, sign_share, wet_share, rng):
		var node := ProtestSigns.make_sign(entry, bool(entry["wet"]), _sign_cache)
		add_child(node)
		entry["node"] = node
		_holders[entry["holder"]] = true
		entry["phase"] = rng.randf() * TAU
		entry["yaw"] = rng.randf_range(-0.3, 0.3)   # de frente a +Z (el edificio y la sala), un poco de lado a lado
		entry["tilt"] = rng.randf_range(-0.14, 0.14)
		signs.append(entry)


func _process(delta: float) -> void:
	_time += delta
	_update()


## Dónde está el minero `i` ahora mismo (con balanceo y saltitos).
func body_position(i: int) -> Vector3:
	return _poses[i]


## Cambia la intensidad con un fundido (durante las decisiones sube a 1; después vuelve a la calma).
func set_intensity(value: float, seconds := 0.6) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "intensity", value, seconds)


func _update() -> void:
	var amplitude := lerpf(0.06, 0.45, intensity)
	var hop_height := lerpf(0.0, 0.18, intensity)
	var hype := intensity > HYPE_FROM
	var hidden := Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3.ZERO)
	for i in _base.size():
		var phase := _phase[i]
		var sway := sin(_time * (1.4 + 0.5 * sin(phase)) + phase) * amplitude
		var hop := absf(sin(_time * 3.2 + phase)) * hop_height
		var pos := _base[i] + Vector3(sway, hop, 0.0)
		_poses[i] = pos
		# se inclinan hacia donde se mecen; cada uno mira un poco distinto y tiene su estatura
		var basis := Basis(Vector3(0, 0, 1), -sway * 0.35) * Basis(Vector3.UP, _yaw[i]).scaled(Vector3.ONE * _scale[i])
		var xf := Transform3D(basis, pos)
		if _models.has(i):  # el modelo animado ocupa su lugar: la animación ya se mueve (sin balanceo ni saltitos a mano)
			var model := _models[i] as CharacterModel
			model.position = _base[i]
			model.rotation.y = _yaw[i] + PI  # el modelo con esqueleto mira a -Z con giro 0; la malla, a +Z (el edificio)
			model.scale = Vector3.ONE * _scale[i]
			var wanted: StringName = _model_anims[i][1] if hype else _model_anims[i][0]
			if model.current() != wanted:  # solo al cambiar: play() cada cuadro le quitaría su compás propio (speed_scale)
				model.play(wanted, 0.35)
			_bodies.set_instance_transform(i, hidden)
			_bodies_fist.set_instance_transform(i, hidden)
			_bodies_cheer.set_instance_transform(i, hidden)
			_lamps.set_instance_transform(i, Transform3D(Basis(), _base[i] + HEAD_LAMP * _scale[i]))
			continue
		# qué malla se ve: brazos abajo; con la consigna, un puño o los dos brazos en alto; el del cartel siempre un brazo en alto
		var kind := 0
		if _holders.has(i):
			kind = 1
		elif hype:
			kind = 2 if _cheer[i] else 1
		_bodies.set_instance_transform(i, xf if kind == 0 else hidden)
		_bodies_fist.set_instance_transform(i, xf if kind == 1 else hidden)
		_bodies_cheer.set_instance_transform(i, xf if kind == 2 else hidden)
		# linterna frontal en el casco, mirando hacia el edificio (+Z)
		_lamps.set_instance_transform(i, Transform3D(Basis(), pos + HEAD_LAMP * _scale[i]))
	# los carteles van en la mano de quien los sostiene: se bambolean y, con la consigna, suben y bajan un poco
	for entry in signs:
		var holder: int = entry["holder"]
		var node: Node3D = entry["node"]
		var pump := maxf(sin(_time * 4.4 + _phase[holder]), 0.0)
		node.position = _poses[holder] + SIGN_HAND * _scale[holder] + Vector3(0.0, pump * lerpf(0.0, 0.18, intensity), 0.0)
		node.rotation = Vector3(0.0, entry["yaw"], entry["tilt"] + sin(_time * 2.1 + entry["phase"]) * lerpf(0.03, 0.15, intensity))
