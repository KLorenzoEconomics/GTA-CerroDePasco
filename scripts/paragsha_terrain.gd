class_name ParagshaTerrain
extends RefCounted
## Altura del terreno de Paragsha (plano alrededor del patio y la plaza, cerros que suben más allá y la loma del castillo).
## Es la misma fórmula con la que `dev/build_paragsha_yard.gd` arma la malla del terreno; vive aquí (y no en dev/) porque el
## pueblo lejano (`distant_town.gd`) la usa al arrancar para asentar las casas y los postes sobre los cerros.

const FLAT_X := 66.0
const FLAT_Z_SOUTH := 62.0
const FLAT_Z_NORTH := -135.0
const CASTLE_XZ := Vector2(-62.0, -72.0)
const CASTLE_HILL := 14.0


static func height(x: float, z: float) -> float:
	var raw := _raw_height(x, z)
	var dist := Vector2(x, z).distance_to(CASTLE_XZ)
	if dist < 36.0:
		raw = lerpf(maxf(_raw_height(CASTLE_XZ.x, CASTLE_XZ.y), 0.0) + CASTLE_HILL, raw, smoothstep(10.0, 36.0, dist))
	return raw


static func _raw_height(x: float, z: float) -> float:
	var dx := maxf(absf(x) - FLAT_X, 0.0)
	var dz := maxf(maxf(z - FLAT_Z_SOUTH, FLAT_Z_NORTH - z), 0.0)
	var d := sqrt(dx * dx + dz * dz)
	if d <= 0.0:
		return -0.03
	var lumps := 0.55 + 0.25 * sin(x * 0.031 + 1.3) * cos(z * 0.027 + 0.7) + 0.2 * sin(x * 0.012 - z * 0.019) + 0.08 * sin(x * 0.083 + z * 0.071)
	var calm := 0.5 if (z < FLAT_Z_NORTH and absf(x) < 90.0) else 1.0  # detrás del tajo, más bajo
	return -0.03 + minf(pow(d, 1.12) * 0.2 * lumps * calm, 90.0)
