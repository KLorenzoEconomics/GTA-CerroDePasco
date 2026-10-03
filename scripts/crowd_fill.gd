extends MultiMeshInstance3D
## Multitud de mineros: reparte `count` instancias al azar (semilla fija) en un rectángulo del plano XZ.
## Se rellena al arrancar y no al construir la escena: un MultiMesh guardado desde Godot en modo
## headless pierde sus instancias.

@export var count := 48
@export var x_range := Vector2(-15, 15)
@export var z_range := Vector2(15, 30)
@export var seed_value := 4338
## Pasillo central que se deja libre para el jugador (semiancho en X).
@export var clear_half_width := 2.0
@export var height := 0.85


func _ready() -> void:
	var transforms := crowd_transforms(count, x_range, z_range, seed_value, clear_half_width, height)
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])


static func crowd_transforms(n: int, xr: Vector2, zr: Vector2, rng_seed: int, clear: float, y: float) -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var out: Array[Transform3D] = []
	for i in n:
		var x := rng.randf_range(xr.x, xr.y)
		var z := rng.randf_range(zr.x, zr.y)
		if absf(x) < clear:
			x += 2.0 * clear * (1.0 if x >= 0.0 else -1.0)
		out.append(Transform3D(Basis(), Vector3(x, y, z)))
	return out
