extends MultiMeshInstance3D
## Multitud de mineros: reparte `count` instancias al azar (semilla fija) en un rectángulo del plano XZ.
## Unos pocos llevan un cartel hecho a mano (cartón con letra irregular, algunos mojados) sostenido en alto, de frente
## a +Z (a quien llega por el sur); ver protest_signs.gd. No todos llevan cartel: "uno que otro".
## Se rellena al arrancar y no al construir la escena: un MultiMesh guardado desde Godot en modo
## headless pierde sus instancias.

const ProtestSigns := preload("res://scripts/protest_signs.gd")

@export var count := 48
@export var x_range := Vector2(-15, 15)
@export var z_range := Vector2(15, 30)
@export var seed_value := 4338
## Pasillo central que se deja libre para el jugador (semiancho en X).
@export var clear_half_width := 2.0
@export var height := 0.0  # los mineros de Meshy tienen el origen en los pies
@export_range(0.0, 0.5) var sign_share := 0.2
@export_range(0.0, 1.0) var wet_share := 0.45

## Los carteles: {"holder": índice del minero, "node": Node3D, "id", "text", "wet", "phase", "yaw", "tilt"}.
var signs: Array[Dictionary] = []
var _time := 0.0
var _sign_cache := {}


func _ready() -> void:
	var transforms := crowd_transforms(count, x_range, z_range, seed_value, clear_half_width, height)
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	for entry in ProtestSigns.assign(transforms.size(), sign_share, wet_share, rng):
		var node := ProtestSigns.make_sign(entry, bool(entry["wet"]), _sign_cache)
		add_child(node)
		entry["node"] = node
		entry["phase"] = rng.randf() * TAU
		entry["yaw"] = rng.randf_range(-0.35, 0.35)
		entry["tilt"] = rng.randf_range(-0.12, 0.12)
		node.position = transforms[entry["holder"]].origin + Vector3(0.28, 1.9, 0.05)
		node.rotation = Vector3(0.0, entry["yaw"], entry["tilt"])
		signs.append(entry)
	set_process(not signs.is_empty())


## Los carteles se mecen un poco, como si los sostuvieran con las manos.
func _process(delta: float) -> void:
	_time += delta
	for entry in signs:
		var node: Node3D = entry["node"]
		node.rotation.z = entry["tilt"] + sin(_time * 1.8 + entry["phase"]) * 0.05


static func crowd_transforms(n: int, xr: Vector2, zr: Vector2, rng_seed: int, clear: float, y: float) -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var out: Array[Transform3D] = []
	for i in n:
		var x := rng.randf_range(xr.x, xr.y)
		var z := rng.randf_range(zr.x, zr.y)
		if absf(x) < clear:
			x += 2.0 * clear * (1.0 if x >= 0.0 else -1.0)
		# cada uno de su estatura y mirando un poco distinto
		var basis := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)).scaled(Vector3.ONE * rng.randf_range(0.94, 1.07))
		out.append(Transform3D(basis, Vector3(x, y, z)))
	return out
