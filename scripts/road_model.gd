extends RefCounted
## Modelo numérico de la calle (a partir del Path3D): posición, rumbo, curvatura y pendiente cada `step` metros.
## El auto arcade se mueve en "coordenadas de calle" (distancia s a lo largo, desplazamiento lateral d a la derecha), así
## sigue las curvas y las cuestas sin física y nunca se sale de la calzada.

const RouteBuilder := preload("res://scripts/route_builder.gd")

var length := 0.0
var step := 1.0

var _pos := PackedVector3Array()
var _yaw := PackedFloat32Array()
var _kappa := PackedFloat32Array()
var _pitch := PackedFloat32Array()


func _init(curve: Curve3D, sample_step := 1.0) -> void:
	step = sample_step
	length = curve.get_baked_length()
	var n := int(floor(length / step)) + 1
	for i in n:
		_pos.append(curve.sample_baked(minf(i * step, length)))
	for i in n:
		var t := _pos[mini(i + 1, n - 1)] - _pos[maxi(i - 1, 0)]
		_yaw.append(atan2(-t.x, -t.z))
		_pitch.append(atan2(t.y, Vector2(t.x, t.z).length()))
	# curvatura en planta (+ = a la izquierda): variación del rumbo en una ventana de ±3 muestras
	for i in n:
		var a := maxi(i - 3, 0)
		var b := mini(i + 3, n - 1)
		var dyaw := wrapf(_yaw[b] - _yaw[a], -PI, PI)
		_kappa.append(dyaw / maxf((b - a) * step, 0.001))


func sample_count() -> int:
	return _pos.size()


func _index(s: float) -> float:
	return clampf(s, 0.0, length) / step


func position_at(s: float) -> Vector3:
	var f := _index(s)
	var i := mini(int(f), _pos.size() - 2)
	return _pos[i].lerp(_pos[i + 1], f - i)


func yaw_at(s: float) -> float:
	var f := _index(s)
	var i := mini(int(f), _yaw.size() - 2)
	return lerp_angle(_yaw[i], _yaw[i + 1], f - i)


func kappa_at(s: float) -> float:
	var f := _index(s)
	var i := mini(int(f), _kappa.size() - 2)
	return lerpf(_kappa[i], _kappa[i + 1], f - i)


func pitch_at(s: float) -> float:
	var f := _index(s)
	var i := mini(int(f), _pitch.size() - 2)
	return lerpf(_pitch[i], _pitch[i + 1], f - i)


## Pendiente (subida / avance en planta); positiva = cuesta arriba.
func grade_at(s: float) -> float:
	return tan(pitch_at(s))


func right_at(s: float) -> Vector3:
	return RouteBuilder.right_of(yaw_at(s))


## Punto de la calle a la distancia s y el desplazamiento lateral d (positivo = a la derecha).
func world_position(s: float, d: float) -> Vector3:
	return position_at(s) + right_at(s) * d


## (s, d) de un punto del mundo. `hint_s` >= 0 limita la búsqueda a ±80 m de esa distancia.
func project(world: Vector3, hint_s := -1.0) -> Vector2:
	var lo := 0
	var hi := _pos.size() - 1
	if hint_s >= 0.0:
		lo = maxi(int((hint_s - 80.0) / step), 0)
		hi = mini(int((hint_s + 80.0) / step), _pos.size() - 1)
	var best := lo
	var best_d := INF
	for i in range(lo, hi + 1):
		var dist := _pos[i].distance_squared_to(world)
		if dist < best_d:
			best_d = dist
			best = i
	var forward := RouteBuilder.forward_of(_yaw[best])
	var s := clampf(best * step + (world - _pos[best]).dot(forward), 0.0, length)
	var d := (world - position_at(s)).dot(right_at(s))
	return Vector2(s, d)
