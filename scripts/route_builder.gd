extends RefCounted
## Ruta del taxi en Cerro de Pasco: calles con curvas cerradas y abiertas, subidas y bajadas.
## Se arma con una "tortuga": tramos rectos y arcos en planta (SEGMENTS) más un perfil de alturas (ELEVATION).
## Lo usan dev/build_taxi.gd (para crear el Path3D), el estimador de tiempos (dev/estimate_runtime.py lee SEGMENTS)
## y las pruebas. El taxi se maneja de principio a fin sin cinemáticas: la ruta entera dura unos 20 s a velocidad
## normal (NORMAL_SPEED), así que su largo se calcula para eso.
##
## Convenciones: el taxi sale del origen mirando a -Z; los ángulos positivos giran a la IZQUIERDA y los negativos a
## la DERECHA; el rumbo (yaw) crece hacia la izquierda, como `rotation.y` de Godot.

## Tramos en planta: ["straight", metros] o ["arc", radio, grados]. Basada en las fotos de reference/ruta/ y comprimida a ~19 s:
##  1. URBANO (0-70 m): salida recta del terminal por la avenida, entre edificios de ladrillo y comercios.
##  2. EL TAJO (70-230 m): la curva abierta a la derecha (radio 62) RODEA el borde del tajo, que queda a la derecha como un
##     abismo; después las dos horquillas cerradas suben el cerro y se ve el tajo desde arriba.
##  3. AVENIDA EL MINERO (230-500 m): la calle baja, se abre (bermas de tierra, árboles secos, postes, torres de alta
##     tensión, semáforo y la torre minera) y termina en una recta larga hasta la explanada de la garita de Cráter.
const SEGMENTS := [
	["straight", 70.0],      # urbano
	["arc", 62.0, -70.0],    # curva abierta a la derecha alrededor del tajo (centro = PIT_CENTER)
	["straight", 10.0],
	["arc", 16.0, 110.0],    # horquilla cerrada a la izquierda
	["straight", 10.0],
	["arc", 15.0, -115.0],   # horquilla cerrada a la derecha, en lo alto
	["straight", 16.0],
	["arc", 45.0, 55.0],     # curva abierta a la izquierda, ya bajando a la avenida
	["straight", 4.0],
	["arc", 100.0, -12.0],   # ligera inflexión a la derecha
	["straight", 15.0],
	["arc", 120.0, 20.0],    # dos inflexiones suaves que alargan la avenida El Minero
	["straight", 10.0],
	["arc", 110.0, -20.0],
	["straight", 15.0],
	["straight", 70.0],      # recta final de la avenida hacia la garita (la zona de frenado cae aquí, no en una curva)
]
## Altura (m) del centro de la calle en cada distancia (m) recorrida. Entre nodos se suaviza (la pendiente es cero en
## cada nodo): sube hasta lo alto del cerro y baja hasta la garita, que queda más abajo que la salida.
const ELEVATION := [[0.0, 0.0], [70.0, 0.0], [140.0, 6.0], [210.0, 10.0], [340.0, -2.0], [500.0, -4.0]]
## Zonas de la ruta (distancia de la calle, m): urbano hasta URBAN_END, el tajo hasta AVENUE_START y la avenida El Minero después.
const URBAN_END := 70.0
const PIT_START := 56.0
const AVENUE_START := 232.0
## El tajo abierto: queda a la DERECHA de la primera curva abierta (su centro es el centro de esa curva) y la calle lo bordea.
const PIT_ARC_INDEX := 0
## Lado de la calle donde queda el tajo (+1 derecha, -1 izquierda): el cerro con parapeto queda al otro lado.
const PIT_SIDE := 1.0
const PIT_RIM_RADIUS := 55.0
const PIT_DEPTH := 70.0
## El Castillo de Lourdes: sobre un cerro delante de la salida, a ~150 m, un poco a la izquierda (la ruta está espejada: el tajo va a la derecha). Se ve de frente al arrancar y
## en las rectas del tramo urbano (la prueba test_route.gd comprueba desde dónde se ve). Posición (x, z), altura de la meseta
## respecto a la salida y distancia de la calle (m) donde Nash lo comenta.
const CASTLE_XZ := Vector2(-12.0, -205.0)
const CASTLE_BASE_Y := 12.0
const CASTLE_TRIGGER_S := 74.0
## Velocidad "normal" de referencia (m/s, 72 km/h): a esa velocidad la ruta no pasa de MAX_DRIVE_SECONDS.
const NORMAL_SPEED := 20.0
const MAX_DRIVE_SECONDS := 26.0
## Separación (m) entre los puntos de la curva.
const STEP := 2.0
## Semiancho de la calzada (m): a esa distancia del centro van los rieles.
const ROAD_HALF_WIDTH := 4.2


## Largo en planta de la ruta (m).
static func plan_length(segments: Array = SEGMENTS) -> float:
	var total := 0.0
	for seg: Array in segments:
		total += float(seg[1]) if seg[0] == "straight" else float(seg[1]) * deg_to_rad(absf(float(seg[2])))
	return total


## Vector de avance para un rumbo (yaw 0 = -Z).
static func forward_of(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## A la derecha del avance (en el plano).
static func right_of(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


## Altura del centro de la calle a la distancia `s` (interpolación suave entre nodos).
static func height_at(s: float, elevation: Array = ELEVATION) -> float:
	if s <= float(elevation[0][0]):
		return float(elevation[0][1])
	for i in elevation.size() - 1:
		var a: Array = elevation[i]
		var b: Array = elevation[i + 1]
		if s <= float(b[0]):
			var t := (s - float(a[0])) / (float(b[0]) - float(a[0]))
			return lerpf(float(a[1]), float(b[1]), smoothstep(0.0, 1.0, t))
	return float(elevation[elevation.size() - 1][1])


## Arma la ruta. Devuelve:
##   "points": Array[Vector3]  puntos del centro de la calle cada STEP m (con altura)
##   "yaws":   Array[float]    rumbo en cada punto
##   "s":      Array[float]    distancia en planta recorrida hasta cada punto
##   "length": float           largo en planta
##   "arcs":   Array[Dictionary]  {"center": Vector3, "radius", "degrees", "s0", "s1", "mid": Vector3}
static func build(segments: Array = SEGMENTS, elevation: Array = ELEVATION, step: float = STEP) -> Dictionary:
	var points: Array[Vector3] = []
	var yaws: Array[float] = []
	var dist: Array[float] = []
	var arcs: Array[Dictionary] = []
	var pos := Vector2.ZERO  # x, z
	var yaw := 0.0
	var s := 0.0
	points.append(Vector3(0.0, height_at(0.0, elevation), 0.0))
	yaws.append(0.0)
	dist.append(0.0)
	for seg: Array in segments:
		var is_arc: bool = seg[0] == "arc"
		var seg_len: float = float(seg[1]) if not is_arc else float(seg[1]) * deg_to_rad(absf(float(seg[2])))
		var angle: float = deg_to_rad(float(seg[2])) if is_arc else 0.0
		var sign_dir := signf(angle)
		var radius: float = float(seg[1]) if is_arc else 0.0
		var f0 := Vector2(-sin(yaw), -cos(yaw))
		var left0 := Vector2(-cos(yaw), sin(yaw))
		var center := pos + left0 * radius * sign_dir
		var n := maxi(int(ceil(seg_len / step)), 1)
		var end_pos := pos
		var end_yaw := yaw
		for i in range(1, n + 1):
			var t := float(i) / float(n)
			var p: Vector2
			var y := yaw
			if is_arc:
				y = yaw + angle * t
				var left_t := Vector2(-cos(y), sin(y))
				p = center - left_t * radius * sign_dir
			else:
				p = pos + f0 * seg_len * t
			var sd := s + seg_len * t
			points.append(Vector3(p.x, height_at(sd, elevation), p.y))
			yaws.append(y)
			dist.append(sd)
			end_pos = p
			end_yaw = y
		if is_arc:
			var mid_y := yaw + angle * 0.5
			var mid_p := center - Vector2(-cos(mid_y), sin(mid_y)) * radius * sign_dir
			arcs.append({
				"center": Vector3(center.x, height_at(s + seg_len * 0.5, elevation), center.y),
				"radius": radius, "degrees": float(seg[2]), "s0": s, "s1": s + seg_len,
				"mid": Vector3(mid_p.x, height_at(s + seg_len * 0.5, elevation), mid_p.y),
			})
		s += seg_len
		pos = end_pos
		yaw = end_yaw
	return {"points": points, "yaws": yaws, "s": dist, "length": s, "arcs": arcs}


## Curve3D suave (Catmull-Rom) por los puntos de la ruta.
static func make_curve(points: Array[Vector3]) -> Curve3D:
	var curve := Curve3D.new()
	curve.bake_interval = 0.5
	var n := points.size()
	for i in n:
		var prev := points[maxi(i - 1, 0)]
		var next := points[mini(i + 1, n - 1)]
		var handle := (next - prev) / 6.0
		if i == 0 or i == n - 1:
			handle = (next - prev) / 3.0  # en los extremos la diferencia es de un solo lado
		curve.add_point(points[i], -handle, handle)
	return curve
