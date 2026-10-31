extends RefCounted
## Geometría del circuito de "VUELTA AL TAJO": un anillo cerrado que BORDEA el tajo a pocos metros de su borde, en sentido horario: el pozo queda
## siempre a la derecha, detrás del cerco de malla, como en el viaje en taxi (se ve que se le dan vueltas al tajo).
## El auto arcade (arcade_car.gd) se mueve en coordenadas de calle sobre un RoadModel, que es una calle abierta; por eso la ruta
## que se le da repite el circuito `LAPS` veces seguidas, con un tramo de antes de la meta (la parrilla) y otro de después (la frenada).
## Distancia de la calle `s`: 0 = parrilla, START_OFFSET = meta (la vuelta 1 empieza ahí), START_OFFSET + k·largo = fin de la vuelta k.
##
## Lo usan dev/build_race.gd (Path3D, pista, barandas, puertas) y scripts/race/race_level.gd (puntos de control y vueltas).

const RouteBuilder := preload("res://scripts/route_builder.gd")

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


## Cuánto se alarga el óvalo del tajo hacia el lado opuesto a la meta (igual en PitSite, en el terreno y aquí).
const STRETCH := 0.2
## Distancia (m) del borde del tajo al eje de la calle (el cerco de malla queda a ~5 m del eje, entre la calle y el borde).
const ROAD_OFFSET := 10.0


## Radio del borde del tajo en el ángulo `a` (0 = este, crece hacia el norte, -Z): el óvalo de pit_site.gd.
static func rim_radius(a: float) -> float:
	var far := maxf(cos(a - deg_to_rad(215.0)), 0.0)
	return RouteBuilder.PIT_RIM_RADIUS * (1.0 + STRETCH * far * far)


## Radio del eje de la calle en el ángulo `a`: siempre ROAD_OFFSET m más allá del borde del tajo, y algo más hacia afuera en las curvas abiertas.
static func road_radius(a: float) -> float:
	return rim_radius(a) + ROAD_OFFSET + 4.0 * (0.5 + 0.5 * sin(2.0 * a + 0.6)) + 2.5 * maxf(sin(3.0 * a + 1.9), 0.0)


## Altura de la calle en el ángulo `a`: un desnivel suave de unos ±4 m.
static func road_height(a: float) -> float:
	return 3.2 * sin(a + 0.5) + 1.2 * sin(2.0 * a + 1.0)


## Punto del circuito para u en [0, 1): el ángulo baja de 0 a -TAU (sentido horario visto desde arriba con el norte en -Z; el tajo queda a la derecha).
static func base_point(u: float) -> Vector3:
	var a := -u * TAU
	var radius := road_radius(a)
	return Vector3(radius * cos(a), road_height(a), -radius * sin(a))


# ---------------------------------------------------------------- el escenario
## (lo usan dev/build_race.gd, scripts/pit_site.gd y scripts/race/race_town.gd: todos miden el mismo terreno)

## Altura del terreno pegado a la calle en el ángulo `t` (la calle menos 45 cm: el borde de la baranda).
static func ground_y(a: float) -> float:
	return road_height(a) - 0.45


## El Castillo de Lourdes sobre su loma, al fondo (visible desde la salida, que mira al norte).
const CASTLE_XZ := Vector2(-190.0, -250.0)
const CASTLE_HILL_RADIUS := 64.0
const CASTLE_HILL_HEIGHT := 40.0


## Perfil de la ladera del lado del cerro (como BANK de route_scenery.gd): [distancia al eje de la calle, altura sobre la calle].
const BANK := [[4.45, -0.25], [5.4, -0.12], [9.0, 0.9], [16.0, 3.6], [30.0, 9.0]]


## Altura de la ladera (sobre la calle) a `o` m del eje hacia afuera; más allá de los 30 m sigue subiendo suave hacia los cerros del fondo.
static func bank_height(o: float) -> float:
	if o <= 3.5:
		return -0.45  # entre el borde del tajo y la calle: llano, 45 cm bajo la calzada
	if o <= float(BANK[0][0]):
		return lerpf(-0.45, float(BANK[0][1]), (o - 3.5) / (float(BANK[0][0]) - 3.5))
	for i in BANK.size() - 1:
		var a: Array = BANK[i]
		var b: Array = BANK[i + 1]
		if o <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (o - float(a[0])) / (float(b[0]) - float(a[0])))
	return 9.0 + 5.0 * smoothstep(30.0, 90.0, o)


## Altura del terreno en (x, z): llano a la altura de la calle entre el borde del tajo y la calle; del lado del cerro, la ladera de la Av. El Minero (BANK) pegada
## a la calle y, más allá, el cuenco de cerros (como la cuenca de Pasco) que sube hacia afuera, con una loma donde está el castillo.
static func terrain_height(x: float, z: float) -> float:
	var a := atan2(-z, x)
	var r := Vector2(x, z).length()
	var near := road_height(a) + bank_height(r - road_radius(a))
	var n := clampf(0.5 + 0.3 * sin(x * 0.011 + 1.3) * cos(z * 0.009 - 0.4) + 0.2 * sin((x + z) * 0.017 + 0.5), 0.0, 1.0)
	var hills := smoothstep(150.0, 210.0, r) * (6.0 + 22.0 * n) + smoothstep(250.0, 520.0, r) * (50.0 + 30.0 * n)
	var d := Vector2(x - CASTLE_XZ.x, z - CASTLE_XZ.y)
	return near + hills + CASTLE_HILL_HEIGHT * exp(-d.length_squared() / (2.0 * CASTLE_HILL_RADIUS * CASTLE_HILL_RADIUS))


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
