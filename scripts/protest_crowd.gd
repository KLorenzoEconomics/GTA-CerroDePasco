extends Node3D
## Protesta de mineros NPC frente al ventanal de la sala: cuerpos, linternas frontales encendidas y puños.
## `intensity` (0-1) marca cuánto se mueven: en calma se mecen despacio; durante las decisiones (intensity = 1)
## se balancean fuerte, saltan un poco y levantan los puños. Hijos esperados (MultiMeshInstance3D): Bodies, Fists, Lamps.
## Los MultiMesh se rellenan aquí, al arrancar (un MultiMesh guardado desde headless pierde sus instancias).

@export var count := 70
@export var x_range := Vector2(-28, 28)
@export var z_range := Vector2(-80, -48)
@export var seed_value := 77
@export var calm_intensity := 0.35
@export var intensity := 0.35

var _time := 0.0
var _base: Array[Vector3] = []
var _phase: Array[float] = []
var _poses: Array[Vector3] = []  # última posición de cada minero (las pruebas la leen: un MultiMesh no se puede leer en headless)
var _tween: Tween

@onready var _bodies: MultiMesh = $Bodies.multimesh
@onready var _fists: MultiMesh = $Fists.multimesh
@onready var _lamps: MultiMesh = $Lamps.multimesh


func _ready() -> void:
	intensity = calm_intensity
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for mm: MultiMesh in [_bodies, _fists, _lamps]:
		mm.instance_count = count
	for i in count:
		_base.append(Vector3(rng.randf_range(x_range.x, x_range.y), 0.85, rng.randf_range(z_range.x, z_range.y)))
		_phase.append(rng.randf() * TAU)
		_poses.append(_base[i])
	_update()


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
	var fists_scale := maxf(smoothstep(0.45, 0.8, intensity), 0.001)
	for i in _base.size():
		var phase := _phase[i]
		var sway := sin(_time * (1.4 + 0.5 * sin(phase)) + phase) * amplitude
		var hop := absf(sin(_time * 3.2 + phase)) * hop_height
		var pos := _base[i] + Vector3(sway, hop, 0.0)
		_poses[i] = pos
		var lean := Basis(Vector3(0, 0, 1), -sway * 0.35)  # se inclinan hacia donde se mecen
		_bodies.set_instance_transform(i, Transform3D(lean, pos))
		# linterna frontal en la frente, mirando hacia el edificio (+Z)
		_lamps.set_instance_transform(i, Transform3D(Basis(), pos + Vector3(0.0, 0.83, 0.3)))
		# puño en alto: sube y baja al ritmo de la consigna
		var pump := maxf(sin(_time * 4.4 + phase), 0.0)
		var fist := pos + Vector3(0.38, 0.95 + pump * 0.65, 0.05)
		_fists.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * fists_scale), fist))
