extends RefCounted
## Geometría del circuito de "VUELTA AL TAJO": un anillo cerrado alrededor del tajo (que queda dentro, a la izquierda del sentido de marcha).
## El auto arcade (arcade_car.gd) se mueve en coordenadas de calle sobre un RoadModel, que es una calle abierta; por eso la ruta
## que se le da repite el circuito `LAPS` veces seguidas, con un tramo de antes de la meta (la parrilla) y otro de después (la frenada).
## Distancia de la calle `s`: 0 = parrilla, START_OFFSET = meta (la vuelta 1 empieza ahí), START_OFFSET + k·largo = fin de la vuelta k.
##
## Lo usan dev/build_race.gd (Path3D, pista, barandas, puertas) y scripts/race/race_level.gd (puntos de control y vueltas).

const LAPS := 3
const CHECKPOINTS := 8
## Metros entre la parrilla y la meta, y de carrera sobrante después de la meta final (para frenar).
const START_OFFSET := 14.0
const END_RUN := 70.0
## Separación (m) entre los puntos de la curva de la calle.
const STEP := 2.0
## Semiancho de la calzada: a esa distancia del centro van las barandas.
const ROAD_HALF_WIDTH := 4.4
const TABLE_SIZE := 2400

var loop_length := 0.0
var _table_u := PackedFloat32Array()     # parámetro u de cada muestra
var _table_dist := PackedFloat32Array()  # distancia acumulada de cada muestra


func _init() -> void:
	var previous := base_point(0.0)
	var dist := 0.0
	_table_u.append(0.0)
	_table_dist.append(0.0)
	for i in range(1, TABLE_SIZE + 1):
		var u := float(i) / TABLE_SIZE
		var point := base_point(u)
		dist += Vector2(point.x - previous.x, point.z - previous.z).length()
		previous = point
		_table_u.append(u)
		_table_dist.append(dist)
	loop_length = dist


## Punto del circuito para u en [0, 1): un óvalo irregular de ~92 m de radio con curvas abiertas y alguna más cerrada (radio
## mínimo ~44 m) y un desnivel suave de unos ±4 m.
static func base_point(u: float) -> Vector3:
	var t := u * TAU
	var radius := 92.0 + 13.0 * sin(2.0 * t + 0.6) + 6.0 * sin(3.0 * t + 1.9) + 3.0 * sin(5.0 * t + 0.4)
	var height := 3.2 * sin(t + 0.5) + 1.2 * sin(2.0 * t + 1.0)
	return Vector3(radius * cos(t), height, -radius * sin(t))


## Posición a `dist` metros de recorrido por el circuito (se repite cada `loop_length`).
func position_at_loop(dist: float) -> Vector3:
	var d := fposmod(dist, loop_length)
	var lo := 0
	var hi := _table_dist.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if _table_dist[mid] <= d:
			lo = mid
		else:
			hi = mid
	var span := _table_dist[hi] - _table_dist[lo]
	var f := 0.0 if span <= 0.0 else (d - _table_dist[lo]) / span
	return base_point(lerpf(_table_u[lo], _table_u[hi], f))


## Rumbo (rotación Y) de la marcha a `dist`.
func yaw_at_loop(dist: float) -> float:
	var a := position_at_loop(dist - 1.0)
	var b := position_at_loop(dist + 1.0)
	return atan2(-(b.x - a.x), -(b.z - a.z))


## Distancia de la calle (s) del largo total.
func path_length() -> float:
	return START_OFFSET + LAPS * loop_length + END_RUN


## Posición del mundo de la calle a la distancia `s`.
func position_at_path(s: float) -> Vector3:
	return position_at_loop(s - START_OFFSET)


## Los puntos del eje de la calle, cada STEP metros, de la parrilla al final.
func path_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	var total := path_length()
	var s := 0.0
	while s < total:
		points.append(position_at_path(s))
		s += STEP
	points.append(position_at_path(total))
	return points


## Distancia (dentro de la vuelta) del punto de control `index` (0..CHECKPOINTS-1): repartidos parejo, el primero a medio tramo de la meta.
func checkpoint_loop_distance(index: int) -> float:
	return loop_length * (float(index) + 0.5) / CHECKPOINTS


## Distancia de la calle (s) de un punto de control en una vuelta (0 = primera). `index` == CHECKPOINTS es la meta (fin de esa vuelta).
func gate_s(lap: int, index: int) -> float:
	if index >= CHECKPOINTS:
		return START_OFFSET + (lap + 1) * loop_length
	return START_OFFSET + lap * loop_length + checkpoint_loop_distance(index)


## Curvatura (1/radio) más cerrada de una vuelta, medida en planta (para las pruebas).
func tightest_curvature() -> float:
	var worst := 0.0
	var step := 4.0
	var d := 0.0
	while d < loop_length:
		var a := position_at_loop(d - step)
		var b := position_at_loop(d)
		var c := position_at_loop(d + step)
		var ab := Vector2(b.x - a.x, b.z - a.z).length()
		var bc := Vector2(c.x - b.x, c.z - b.z).length()
		var ca := Vector2(a.x - c.x, a.z - c.z).length()
		var area2 := absf((b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z))
		worst = maxf(worst, 2.0 * area2 / maxf(ab * bc * ca, 0.0001))
		d += 2.0
	return worst
