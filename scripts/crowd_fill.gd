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
## Oleadas de consigna: cada `CHANT_PERIOD` s una ola de gritos recorre el cordón de oeste a este (`CHANT_SWEEP` s por metro): los animados gritan o levantan
## el puño y los quietos saltan al ritmo y suben el puño; entre ola y ola vuelven a respirar. Con la protesta que se oye se hace más fuerte con cada ola.
@export var chant := false
## Cordón (el laberinto de la entrada de Paragsha): con `line_spacing` > 0 los mineros no se reparten al azar sino en una fila pareja a lo largo de
## `x_range` (centros del primero y del último, repartidos parejo, a ~`line_spacing` m uno del otro) en la z media de `z_range`; con `ranks` > 1 una
## segunda fila, `rank_depth` m detrás y entre los de la primera. `solid` les pone un cuerpo físico: una cápsula de `body_radius` m (casi el ancho de sus
## hombros) por minero, EXACTAMENTE donde se ve cada uno: no hay paredes invisibles ni huecos por los que se pueda pasar entre dos mineros pegados.
@export var line_spacing := 0.0
## Desorden del cordón: cuánto (m) se sale cada minero de la línea hacia adelante o atrás (`scatter`; la fila además ondula suave), cuánto gira su
## mirada (`yaw_range`, rad) y qué parte de la segunda fila se queda sin gente (`rank_gaps`). Las cápsulas siguen sellando la fila aunque se salgan.
@export var scatter := 0.0
@export var yaw_range := 0.3
@export_range(0.0, 0.6) var rank_gaps := 0.0
## Carteles: cuánto más arriba puede ir uno que otro (m: que ninguno llegue al toldo) y a qué distancia mínima (m) están dos carteles
## (para que no se atraviesen entre sí; 0 = sin límite). Con límite, ni los extremos del grupo llevan cartel (el vecino es otro grupo).
@export var sign_max_lift := 0.6
@export var sign_min_gap := 0.0
## Quejas: los mineros animados respiran y, cada uno a su hora, se quejan un rato (gritan o levantan el puño). Nunca dos del mismo grupo a la vez.
## `emote_rest` y `emote_length` son los rangos (s) de descanso y de queja.
@export var emotes := false
@export var emote_anims: Array[StringName] = [&"shout", &"fist", &"shout"]
@export var emote_rest := Vector2(5.0, 14.0)
@export var emote_length := Vector2(2.4, 4.2)
@export var ranks := 1
@export var rank_depth := 0.55
@export var solid := false
@export var body_radius := 0.3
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
## Quejas: cuándo le toca cambiar de estado a cada animado, si se está quejando y su semilla.
var _emote_at := {}
var _emote_on := {}
var _emote_rng := {}

const CHANT_PERIOD := 8.0
const CHANT_SECONDS := 4.6
const CHANT_SWEEP := 0.07
const CHANT_ANIMS: Array[StringName] = [&"shout", &"fist", &"shout", &"shout"]
## Cuánto saltan los quietos (m) y a qué ritmo (Hz) al gritar la consigna.
const CHANT_BOB := 0.09
const CHANT_BEAT := 2.2
var _burst_up: Array[bool] = []
var _holders := {}  # quiénes llevan cartel (esos no se cambian por el modelo animado)


## Intensidad (0-1) de la ola de consigna en un punto del mundo, a la hora `t` (s): sube rápido, se mantiene y baja. La ola va de oeste a este y cada
## fila de mineros llega un poco más tarde que la de adelante (la voz de atrás).
static func wave(world_x: float, world_z: float, t: float) -> float:
	var phase := fposmod(t - world_x * CHANT_SWEEP - world_z * 0.12, CHANT_PERIOD)
	return smoothstep(0.0, 0.5, phase) * (1.0 - smoothstep(CHANT_SECONDS - 0.9, CHANT_SECONDS, phase))


## La hora global del ritmo (la misma para todos los grupos, así la ola cruza de uno a otro sin cortes).
static func chant_clock() -> float:
	return float(Time.get_ticks_msec()) * 0.001


func _chant_level(i: int) -> float:
	if not chant or celebrating:
		return 0.0
	var world := global_transform * _transforms[i].origin
	return wave(world.x + _phases[i] * 0.05, world.z, chant_clock())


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
	if line_spacing > 0.0:
		_transforms = line_transforms(x_range, (z_range.x + z_range.y) * 0.5, line_spacing, ranks, rank_depth, seed_value, height, face_yaw,
				scatter, yaw_range, rank_gaps)
		count = _transforms.size()
	else:
		_transforms = crowd_transforms(count, x_range, z_range, seed_value, clear_half_width, height, face_yaw)
	var n := _transforms.size()
	multimesh.instance_count = n
	_fit_bounds()
	if solid:
		_build_body()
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
		_burst_up.append(pick.randf() < 0.65)  # quiénes de los quietos suben el puño con la consigna
	var signs_for := ProtestSigns.assign(n, sign_share, wet_share, rng, sign_max_lift)
	if sign_min_gap > 0.0:
		signs_for = _spread_signs(signs_for, rng)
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
	_holders = holders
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
	_start_emotes(pick)
	set_process(true)


## Reparte quién lleva cartel para que dos carteles no queden a menos de `sign_min_gap` m (si no, los cartones se atraviesan entre sí): a quien le toca
## uno cerca de otro se le busca otro portador; si no hay sitio, ese cartel no sale. Los extremos del grupo no llevan (su vecino es otro grupo).
func _spread_signs(entries: Array[Dictionary], rng: RandomNumberGenerator) -> Array[Dictionary]:
	var kept: Array[Dictionary] = []
	var taken: Array[Vector2] = []
	var lo := x_range.x + 0.9
	var hi := x_range.y - 0.9
	for entry in entries:
		var candidates: Array[int] = [int(entry["holder"])]
		for tries in 24:
			candidates.append(rng.randi_range(0, _transforms.size() - 1))
		for holder in candidates:
			var origin := _transforms[holder].origin
			if origin.x < lo or origin.x > hi:
				continue
			var at := Vector2(origin.x, origin.z)
			var free := true
			for other in taken:
				if at.distance_to(other) < sign_min_gap:
					free = false
					break
			if free:
				entry["holder"] = holder
				taken.append(at)
				kept.append(entry)
				break
	return kept


## Que el grupo se recorte por el cuadro como cualquier objeto: un cuadro de la medida de sus mineros (con sus carteles y puños en alto) en vez de
## la caja enorme de la escena. Así de una fila de 68 m solo se dibuja lo que se ve.
func _fit_bounds() -> void:
	if _transforms.is_empty():
		return
	var low := Vector3(INF, 0.0, INF)
	var high := Vector3(-INF, 3.4, -INF)
	for xf in _transforms:
		low.x = minf(low.x, xf.origin.x)
		low.z = minf(low.z, xf.origin.z)
		high.x = maxf(high.x, xf.origin.x)
		high.z = maxf(high.z, xf.origin.z)
	var box := AABB(low - Vector3(0.9, 0.0, 1.0), (high - low) + Vector3(1.8, 0.0, 2.0))
	box.position.y = -0.2
	box.size.y = 3.8
	multimesh.custom_aabb = box
	var raised_node := get_node_or_null("Raised") as MultiMeshInstance3D
	if raised_node != null:
		raised_node.multimesh.custom_aabb = box


## El cuerpo físico del cordón: una cápsula por minero, donde se ve cada uno.
func _build_body() -> void:
	var body := StaticBody3D.new()
	body.name = "MazeBody"
	add_child(body)
	var shape := CapsuleShape3D.new()
	shape.radius = body_radius
	shape.height = 1.8
	for xf in _transforms:
		var piece := CollisionShape3D.new()
		piece.shape = shape
		piece.position = Vector3(xf.origin.x, 0.9, xf.origin.z)
		body.add_child(piece)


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


## Sube a `target` el número de mineros animados de este grupo (si la escena guardada trae menos: la consigna pide más voces).
func ensure_animated(target: int) -> void:
	var missing := target - _models.size()
	if missing <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 5
	var free: Array[int] = []
	for i in _transforms.size():
		if not _holders.has(i) and not _models.has(i):
			free.append(i)
	free.sort_custom(func(a: int, b: int) -> bool: return _transforms[a].origin.x < _transforms[b].origin.x)
	for k in mini(missing, free.size()):
		var i: int = free[int(float(k) * free.size() / maxi(missing, 1))]
		var anim: StringName = &"idle"
		var model := CrowdMiners.spawn(self, anim, rng)
		if model == null:
			return
		_model_anim[i] = anim
		_models[i] = model


## Cada minero animado arranca respirando y se queja a su hora: la de cada uno es otra, así nunca se quejan todos juntos.
func _start_emotes(rng: RandomNumberGenerator) -> void:
	if not emotes:
		return
	for i: int in _models:
		_model_anim[i] = &"idle"
		_emote_at[i] = rng.randf_range(0.0, emote_rest.y)  # arranque escalonado
		_emote_on[i] = false
		_emote_rng[i] = rng.randi()


func _update_emotes() -> void:
	if not emotes or celebrating or chant:  # con la consigna manda la ola (_apply), no las quejas sueltas
		return
	for i: int in _emote_at:
		if _time < float(_emote_at[i]):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = int(_emote_rng[i]) + int(_time * 10.0)
		if bool(_emote_on[i]):
			_emote_on[i] = false
			_model_anim[i] = &"idle"
			_emote_at[i] = _time + rng.randf_range(emote_rest.x, emote_rest.y)
		elif _emote_on.values().has(true):  # ya se está quejando otro de este grupo: este espera un poco
			_emote_at[i] = _time + rng.randf_range(1.0, 2.5)
		else:
			_emote_on[i] = true
			_model_anim[i] = emote_anims[rng.randi() % emote_anims.size()]
			_emote_at[i] = _time + rng.randf_range(emote_length.x, emote_length.y)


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
	var lv := _chant_level(i)
	var rock := sin(time * (1.1 + 0.4 * sin(_phases[i])) + _phases[i])
	xf.origin += Vector3(rock * sway, 0.0, 0.0)  # de lado no se salen de donde está su cuerpo sólido (el laberinto): la ola se nota en salto e inclinación
	if lv > 0.0:  # saltan al ritmo de la consigna (cada uno en su compás) y se echan hacia adelante al gritar
		xf.origin.y += lv * CHANT_BOB * absf(sin(time * PI * CHANT_BEAT + _phases[i]))
	xf.basis = Basis(Vector3(0, 0, 1), -rock * (sway + 0.14 * lv) * 0.35) * xf.basis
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
		if chant and not walking and not celebrating:
			wanted = CHANT_ANIMS[i % CHANT_ANIMS.size()] if lv > 0.3 else &"idle"
		if model.current() != wanted:  # solo al cambiar: play() cada cuadro le quitaría su compás propio (speed_scale)
			model.play(wanted, 0.3)
		multimesh.set_instance_transform(i, HIDDEN)
		if _raised_node != null:
			_raised_node.multimesh.set_instance_transform(i, HIDDEN)
		return
	var up: bool = _raised[i] or (lv > 0.45 and _burst_up[i])
	multimesh.set_instance_transform(i, HIDDEN if up and _raised_node != null else xf)
	if _raised_node != null:
		_raised_node.multimesh.set_instance_transform(i, xf if up else HIDDEN)


## Los carteles se mecen un poco, como si los sostuvieran con las manos, y la gente se balancea.
func _process(delta: float) -> void:
	_time += delta
	_update_emotes()
	if lane_open:
		for i in _shift.size():
			_shift[i] = move_toward(_shift[i], _shift_target[i], delta * 2.2)
	for i in _transforms.size():
		_apply(i, _time)
	for entry in signs:
		var node: Node3D = entry["node"]
		node.position = (_current[entry["holder"]] as Transform3D) * SIGN_HAND
		node.rotation.z = entry["tilt"] + sin(_time * 1.8 + entry["phase"]) * 0.05


## Una fila (o dos) de mineros a lo largo de `xr` (centros del primero y del último): los centros se reparten parejo a ~`spacing` m, la segunda fila
## queda `depth` m más al norte y entre los de la primera. Cada uno con su estatura y su mirada (un poco distintas), pero sin salirse de su sitio.
static func line_transforms(xr: Vector2, z: float, spacing: float, ranks: int, depth: float, rng_seed: int, y: float, yaw := 0.0,
		scatter := 0.0, yaw_range := 0.3, rank_gaps := 0.0) -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var out: Array[Transform3D] = []
	var span := maxf(xr.y - xr.x, 0.0)
	var slots := maxi(int(round(span / maxf(spacing, 0.1))), 1)
	var step := span / float(slots)
	for rank in ranks:
		var offset := 0.5 * step if rank % 2 == 1 else 0.0
		var count := slots + 1 if rank % 2 == 0 else slots
		for i in count:
			if rank > 0 and rng.randf() < rank_gaps:
				continue  # un hueco en la fila de atrás: la gente no se reparte con regla
			var x := xr.x + offset + step * float(i)
			var dx := rng.randf_range(-0.04, 0.04)
			var dz := rng.randf_range(-0.06, 0.06)
			var turn := yaw_range
			if scatter > 0.0:
				# los extremos del grupo no se corren de lado (quedan pegados al vecino del otro grupo); el resto, un poco; y la fila entera ondula
				dx = 0.0 if rank == 0 and (i == 0 or i == count - 1) else rng.randf_range(-0.05, 0.05)
				dz = sin(x * 0.35 + z * 1.7) * scatter * 1.1 + sin(x * 0.9 + z) * scatter * 0.35 + rng.randf_range(-scatter * 0.3, scatter * 0.3)
			var basis := Basis(Vector3.UP, yaw + rng.randf_range(-turn, turn)).scaled(Vector3.ONE * rng.randf_range(0.93, 1.08))
			out.append(Transform3D(basis, Vector3(x + dx, y, z - float(rank) * depth + dz)))
	return out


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
