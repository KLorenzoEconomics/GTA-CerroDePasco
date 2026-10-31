extends Node3D
## El tajo abierto de Cerro de Pasco, a la izquierda de la primera curva abierta de la ruta (ver route_builder.gd): un
## abismo en terrazas (bancos) de ~70 m de profundidad que la calle bordea, iluminado por torres de focos industriales.
## Se genera al arrancar (no se guarda en la escena):
##  * El pozo: una superficie de revolución con 9 bancos (pared + banco plano), radio irregular, colores de roca por tramo
##    (grises, pardos y vetas ocres) y un terraplén entre el borde y la calle que sube y baja con ella.
##  * Torres de focos: poste con paneles emisivos (atraviesan la niebla) y, en las del borde, una luz real y un haz tenue.
##  * Luces de los bancos (puntos emisivos), camiones parados con faros y bloques de concreto con balizas rojas junto a la calle.
## Presupuesto (ver CLAUDE.md §0.1): sin sombras, 4 luces reales, los puntos de luz en un solo MultiMesh.

const RouteBuilder := preload("res://scripts/route_builder.gd")
const RoadModel := preload("res://scripts/road_model.gd")
const RaceTrack := preload("res://scripts/race/race_track.gd")

@export var path: Path3D
## Modo independiente (VUELTA AL TAJO): el tajo está en el centro del circuito, sin la ruta del taxi; el borde sigue la altura del terreno de
## `RaceTrack` y no lleva terraplén, rampa de la calle ni bloques de concreto. `stretch_amount` es cuánto se alarga el óvalo hacia el lado opuesto.
@export var standalone := false
@export var stretch_amount := 0.5
## Segmentos angulares del pozo.
@export var ring_segments := 160
## Cuántos bancos tiene el pozo (la profundidad total sale de RouteBuilder.PIT_DEPTH).
@export var tiers := 22
## Ancho horizontal de cada pared y de cada banco (m).
@export var wall_run := 0.9
@export var bench_run := 1.3
@export var seed_value := 7788

## Centro (x, z) y radios del pozo; los llena _ready a partir de la ruta.
var center := Vector3.ZERO
var rim_radius := RouteBuilder.PIT_RIM_RADIUS
var road: RefCounted
## Cuántas torres de focos se armaron (la prueba las cuenta).
var floodlight_count := 0
var bench_light_count := 0

## Roca del tajo (como en las fotos aéreas: paredes oscuras con capas finas, manchas de óxido pardo-rojizo y tierra gris en los bancos):
## el color por vértice se mezcla con capas por altura, manchas de ruido y las paredes verticales más oscuras que los bancos.
const ROCK_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform float glow = 0.85;
uniform float detail = 1.0;
varying vec3 wpos;
varying vec3 wnorm;
float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 c = COLOR.rgb;
	float layers = 0.5 + 0.5 * sin(wpos.y * 2.4 + vnoise(wpos.xz * 0.12) * 5.0);
	float fine = vnoise(vec2(wpos.y * 1.6, 0.0) + wpos.xz * 0.5);  // estratos suaves (sin rayas finas que parpadean de lejos)
	float patch = vnoise(wpos.xz * 0.28 + vec2(wpos.y * 0.15, 0.0));
	float grain = vnoise(wpos.xz * 2.3 + vec2(wpos.y * 1.7, 0.0));
	float steep = 1.0 - clamp(abs(wnorm.y), 0.0, 1.0);
	vec3 rust = vec3(0.55, 0.26, 0.11);
	vec3 shaded = c * (0.62 + 0.5 * layers) * (0.85 + 0.3 * fine) * (0.78 + 0.35 * grain);
	shaded = mix(shaded, rust * (0.35 + 0.35 * layers), smoothstep(0.64, 0.86, patch) * 0.6 * steep);
	shaded *= 1.0 - 0.35 * steep;
	c = mix(c, shaded, detail);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = c * glow;
}
"""

var _arc: Dictionary
## +1 si la curva del tajo gira a la izquierda, -1 si gira a la derecha (el pozo se arma en un marco espejado).
var _m := 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if standalone:
		_arc = {"degrees": 360.0, "s0": 0.0, "s1": 0.0}
		center = Vector3.ZERO
		_m = 1.0
	else:
		if path == null:
			push_error("PitSite: falta el Path3D")
			return
		road = RoadModel.new(path.curve, 1.0)
		var route: Dictionary = RouteBuilder.build()
		_arc = (route["arcs"] as Array)[RouteBuilder.PIT_ARC_INDEX]
		center = _arc["center"]
		_m = -1.0 if float(_arc["degrees"]) < 0.0 else 1.0
	_rng.seed = seed_value
	_build_pit()
	_build_haul_road()
	_build_floodlights()
	_build_bench_lights()
	_build_trucks()
	if not standalone:
		_build_barriers()
	# el zumbido de la mina: maquinaria y generadores, que se oye desde toda la curva del tajo
	var hum := Node3D.new()
	hum.name = "PitHum"
	hum.position = center
	add_child(hum)
	Sfx.attach_loop_3d(hum, "industrial_hum", -2.0, 1.0, 170.0, 30.0)


# ---------------------------------------------------------------- geometría del pozo

## Ángulo (rad) de un punto del plano visto desde el centro del pozo: 0 = este, crece hacia el norte (-Z).
func _phi_of(point: Vector3) -> float:
	return atan2(-(point.z - center.z), (point.x - center.x) * _m)


## Dirección horizontal de un ángulo `phi`.
func _dir(phi: float) -> Vector3:
	return Vector3(_m * cos(phi), 0.0, -sin(phi))


## Altura del borde del pozo en la dirección `phi`: sigue a la calle mientras esta lo bordea y vuelve suave al otro lado.
func _rim_y(phi: float) -> float:
	if standalone:
		return RaceTrack.ground_y(phi) - 0.2
	var arc_phi := deg_to_rad(absf(float(_arc["degrees"])))
	var p := fposmod(phi, TAU)
	var y0: float = road.position_at(float(_arc["s0"])).y - 0.35
	var y1: float = road.position_at(float(_arc["s1"])).y - 0.35
	if p <= arc_phi:
		var s := lerpf(float(_arc["s0"]), float(_arc["s1"]), p / arc_phi)
		return road.position_at(s).y - 0.35
	var t := (p - arc_phi) / (TAU - arc_phi)
	return lerpf(y1, y0, smoothstep(0.0, 1.0, t))


## Radio con irregularidad suave (no se ve un círculo perfecto); cada banco tiene la suya y el borde apenas.
func _wobble(phi: float, tier: int) -> float:
	var amp := 0.02 if tier == 0 else 0.085  # el contorno real es muy irregular: lóbulos y entrantes
	return _stretch(phi) * (1.0 + amp * (sin(2.0 * phi + tier * 1.7) + 0.8 * sin(5.0 * phi - tier * 0.9 + 1.3) + 0.5 * sin(9.0 * phi + tier) + 0.3 * sin(13.0 * phi - tier)))


## El tajo de verdad es un óvalo largo: del lado de la calle conserva su radio (la calle lo bordea) y hacia el lado opuesto se alarga.
func _stretch(phi: float) -> float:
	var far := maxf(cos(phi - deg_to_rad(215.0)), 0.0)
	return 1.0 + stretch_amount * far * far


func _build_pit() -> void:
	var depth := RouteBuilder.PIT_DEPTH
	var tier_drop := depth / float(tiers)
	# Perfil (de afuera hacia adentro): [radio, desnivel respecto al borde, tipo, banco]
	var profile: Array = []
	profile.append([-1.0, 0.0, "skirt", 0])  # el radio exterior del terraplén lo fija cada ángulo
	profile.append([rim_radius, 0.0, "rim", 0])
	var r := rim_radius
	var dy := 0.0
	for t in tiers:
		r -= wall_run
		dy -= tier_drop
		profile.append([r, dy, "wall", t])
		r -= bench_run if t < tiers - 1 else 6.0
		profile.append([r, dy, "bench", t])
	profile.append([0.0, dy, "floor", tiers - 1])

	var arc_phi := deg_to_rad(absf(float(_arc["degrees"])))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for i in ring_segments + 1:
		var phi := TAU * float(i % ring_segments) / float(ring_segments)
		var dir := _dir(phi)
		var rim_y := _rim_y(phi)
		# distancia angular fuera del tramo donde corre la calle: allí el terraplén se extiende y baja
		var outside := maxf(maxf(-wrapf(phi, -PI, PI), wrapf(phi, -PI, PI) - arc_phi), 0.0)
		var skirt_r: float = lerpf(57.6, 100.0, smoothstep(deg_to_rad(6.0), deg_to_rad(16.0), outside))
		if standalone:
			skirt_r = rim_radius * _stretch(phi) + 3.0  # el terreno de la pista llega hasta aquí
		var row: Array[Vector3] = []
		for p: Array in profile:
			var radius: float = float(p[0])
			var height: float = float(p[1])
			if str(p[2]) == "skirt":
				radius = skirt_r
				height = 0.0 if standalone else -4.0 * clampf((skirt_r - 57.6) / 42.4, 0.0, 1.0)
			elif str(p[2]) != "floor":
				radius *= _wobble(phi, int(p[3]) if str(p[2]) != "rim" else 0)
			row.append(Vector3(center.x, rim_y + height, center.z) + dir * radius)
		rows.append(row)
	for i in ring_segments:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var phi_mid := TAU * (float(i) + 0.5) / float(ring_segments)
		for j in a.size() - 1:
			var kind := str((profile[j + 1] as Array)[2])
			var tier := int((profile[j + 1] as Array)[3])
			# color por vértice (suave a lo largo del anillo): sin los bloques de color por cuadro de antes
			var phi_a := TAU * float(i) / float(ring_segments)
			var phi_b := TAU * float(i + 1) / float(ring_segments)
			var col_a := _rock_color(kind, tier, phi_a)
			var col_b := _rock_color(kind, tier, phi_b)
			var verts := [[a[j], col_a], [b[j], col_b], [a[j + 1], col_a], [a[j + 1], col_a], [b[j], col_b], [b[j + 1], col_b]]
			for item: Array in verts:
				st.set_color(item[1])
				st.add_vertex(item[0])
	st.generate_normals()
	var mesh := st.commit()
	# Las paredes no se pierden en la oscuridad (las alumbran los focos): el color de cada tramo también se emite, atenuado
	var shader := Shader.new()
	shader.code = ROCK_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	var mi := MeshInstance3D.new()
	mi.name = "PitMesh"
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## La rampa de acarreo: una cinta clara que baja en espiral por las paredes hasta el fondo (como en las fotos del tajo).
func _build_haul_road() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 220
	var turns := 2.3
	var phi0 := deg_to_rad(95.0)  # empieza al lado opuesto de la calle
	var width := 2.6
	var depth := RouteBuilder.PIT_DEPTH
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i in steps + 1:
		var u := float(i) / float(steps)
		var phi := phi0 + u * TAU * turns
		var radius := lerpf(rim_radius - 4.0, 14.0, u) * _wobble(phi, 1 + int(u * 8.0))
		var y := _rim_y(phi) - depth * u * 0.97 + 0.35
		var dir := _dir(phi)
		var pos := Vector3(center.x, y, center.z) + dir * radius
		var side := Vector3(-dir.z, 0.0, dir.x)
		var left := pos + side * width * 0.5
		var right := pos - side * width * 0.5
		if i > 0:
			st.set_color(Color(0.38, 0.35, 0.32))
			for v: Vector3 in [prev_l, prev_r, left, left, prev_r, right]:
				st.add_vertex(v)
		prev_l = left
		prev_r = right
	st.generate_normals()
	var shader := Shader.new()
	shader.code = ROCK_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("glow", 0.55)
	material.set_shader_parameter("detail", 0.0)  # el camino de acarreo es una cinta lisa y clara
	var mi := MeshInstance3D.new()
	mi.name = "HaulRoad"
	mi.mesh = st.commit()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Color de la roca: paredes oscuras, bancos más claros (grava), vetas ocres en algunos tramos y más oscuro hacia el fondo.
func _rock_color(kind: String, tier: int, phi: float) -> Color:
	var base := Color(0.20, 0.18, 0.16)
	match kind:
		"skirt", "rim":
			base = Color(0.17, 0.145, 0.125)
		"wall":
			base = Color(0.19, 0.125, 0.085)   # paredes pardo-grisáceas oscuras, con capas y óxido (lo añade el shader)
		"bench":
			base = Color(0.31, 0.245, 0.19)   # bancos de grava gris
		"floor":
			base = Color(0.08, 0.08, 0.09)
	var vein := 0.5 + 0.5 * sin(phi * 4.0 + tier * 2.3)
	if kind == "wall" and vein > 0.78:
		base = base.lerp(Color(0.42, 0.26, 0.16), 0.5)  # veta cobriza
	elif kind == "wall" and vein < 0.12:
		base = base.lerp(Color(0.10, 0.10, 0.13), 0.5)   # banda de roca oscura
	var shade := 0.85 + 0.3 * absf(sin(phi * 7.0 + tier * 1.3))
	return base * shade * lerpf(1.0, 0.5, float(tier) / float(tiers))


# ---------------------------------------------------------------- luces

## Posición sobre el pozo: ángulo, banco (-1 = el borde) y un poco hacia adentro.
func _point_on_tier(phi: float, tier: int, inset := 0.5) -> Vector3:
	var r := rim_radius
	var dy := 0.0
	var tier_drop := RouteBuilder.PIT_DEPTH / float(tiers)
	if tier >= 0:
		r = rim_radius - (tier + 1) * wall_run - tier * bench_run - inset
		dy = -(tier + 1) * tier_drop
	return Vector3(center.x, _rim_y(phi) + dy, center.z) + _dir(phi) * r * _wobble(phi, maxi(tier + 1, 0))


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.disable_fog = true  # los focos atraviesan la niebla: se ven desde lejos
	return m


## Banco ficticio de las torres que van sobre la vereda del tajo, junto a la calle (ver `_sidewalk_point`).
const ROAD_SIDE := -2


## Punto de la vereda del lado del tajo para el ángulo `phi` (mientras la calle bordea el pozo): un poco más allá del cerco de malla.
func _sidewalk_point(phi: float) -> Vector3:
	var arc_phi := deg_to_rad(absf(float(_arc["degrees"])))
	var s := lerpf(float(_arc["s0"]), float(_arc["s1"]), clampf(fposmod(phi, TAU) / arc_phi, 0.0, 1.0))
	var pos: Vector3 = road.position_at(s)
	var toward := center - pos
	toward.y = 0.0
	return pos + toward.normalized() * (RouteBuilder.ROAD_HALF_WIDTH + 1.1)


func _build_floodlights() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.16, 0.16, 0.17)
	var lamp_mat := _emissive(Color(1.0, 0.72, 0.32), 5.0)  # luz de sodio, amarilla como el resto de la calle
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.72, 0.35, 0.03)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# [ángulo (grados), banco (-1 = borde), altura del poste, con luz real]
	var specs := [
		[8.0, ROAD_SIDE, 8.5, true], [22.0, ROAD_SIDE, 8.5, false], [36.0, ROAD_SIDE, 8.5, true], [50.0, ROAD_SIDE, 8.5, false],  # sobre la vereda del tajo, tras el cerco
		[110.0, 1, 9.0, true], [150.0, 0, 10.0, false], [185.0, 1, 10.0, true], [225.0, 0, 11.0, false],
		[262.0, 2, 10.0, false], [300.0, 0, 11.0, false], [335.0, 1, 10.0, false],
	]
	var lights := 0
	for spec: Array in specs:
		if standalone and int(spec[1]) == ROAD_SIDE:
			continue  # (no hay calle pegada al tajo: la pista le da la vuelta)
		var phi := deg_to_rad(float(spec[0]))
		var tier: int = int(spec[1])
		var pole_h: float = float(spec[2])
		var base := _point_on_tier(phi, tier, 1.5) if tier >= 0 else center + _dir(phi) * (rim_radius + 4.0)
		if tier == ROAD_SIDE:
			base = _sidewalk_point(phi)
		elif tier < 0:
			base.y = _rim_y(phi)
		var tower := Node3D.new()
		tower.name = "Floodlight%d" % floodlight_count
		tower.position = base
		add_child(tower)
		var pole := CylinderMesh.new()
		pole.top_radius = 0.12
		pole.bottom_radius = 0.2
		pole.height = pole_h
		var pole_mi := MeshInstance3D.new()
		pole_mi.mesh = pole
		pole_mi.material_override = pole_mat
		pole_mi.position = Vector3(0, pole_h * 0.5, 0)
		tower.add_child(pole_mi)
		var toward_pit := (center - base)
		toward_pit.y = 0.0
		var facing := toward_pit.normalized() if tier < 0 else -toward_pit.normalized()
		if tier >= 0 or tier == ROAD_SIDE:
			facing = toward_pit.normalized()  # los de los bancos alumbran el pozo (hacia el centro) y la pared de enfrente
		# panel de 2x2 reflectores mirando hacia el pozo
		for ix in 2:
			for iy in 2:
				var panel := BoxMesh.new()
				panel.size = Vector3(1.3, 0.75, 0.14)
				var panel_mi := MeshInstance3D.new()
				panel_mi.mesh = panel
				panel_mi.material_override = lamp_mat
				panel_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var local := Vector3(-0.72 + ix * 1.44, pole_h + 0.5 + iy * 0.85, 0.0)
				panel_mi.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), local)
				tower.add_child(panel_mi)
		if bool(spec[3]) and lights < 4:
			lights += 1
			var lamp := OmniLight3D.new()
			lamp.name = "FloodLight"
			lamp.position = Vector3(0, pole_h + 1.0, 0) + facing * 2.0
			lamp.light_color = Color(1.0, 0.72, 0.34)
			lamp.light_energy = 5.0
			lamp.omni_range = 44.0
			lamp.shadow_enabled = false
			tower.add_child(lamp)
		if (tier < 0 and tier != ROAD_SIDE) or tier == 0:  # haz tenue hacia el pozo
			var beam := CylinderMesh.new()
			beam.top_radius = 0.4
			beam.bottom_radius = 3.5
			beam.height = 36.0
			var beam_mi := MeshInstance3D.new()
			beam_mi.mesh = beam
			beam_mi.material_override = beam_mat
			beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var tilt := Basis.looking_at((facing * 0.7 + Vector3(0, -0.7, 0)).normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
			beam_mi.transform = Transform3D(tilt, Vector3(0, pole_h + 1.0, 0) + facing * 12.0 + Vector3(0, -12.0, 0))
			tower.add_child(beam_mi)
		floodlight_count += 1


## Puntos de luz a lo largo de los bancos (caminos de acarreo, equipos): un solo MultiMesh emisivo.
func _build_bench_lights() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var dot := BoxMesh.new()
	dot.size = Vector3(0.8, 0.8, 0.8)
	mm.mesh = dot
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for t in range(0, tiers - 1):
		var step_deg := 7.0 + t * 0.6
		var phi_deg := _rng.randf_range(0.0, step_deg)
		while phi_deg < 360.0:
			if t % 3 == 0 and _rng.randf() < 0.75:  # con tantos bancos, luces solo en uno de cada tres
				var pos := _point_on_tier(deg_to_rad(phi_deg), t, 0.8)
				transforms.append(Transform3D(Basis(), pos + Vector3(0, 0.4, 0)))
				colors.append(Color(1.0, 0.72, 0.3) if _rng.randf() < 0.85 else Color(1.0, 0.55, 0.2))
			phi_deg += step_deg
	bench_light_count = transforms.size()
	mm.use_colors = true
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	mm.custom_aabb = AABB(center - Vector3(120, 120, 120), Vector3(240, 140, 240))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BenchLights"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Camiones mineros amarillos parados en los bancos, con los faros encendidos (una caja por pieza).
func _build_trucks() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.9, 0.7, 0.1)
	body_mat.roughness = 0.6
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.1, 0.1, 0.11)
	var glow := _emissive(Color(1.0, 0.95, 0.8), 4.0)
	var n := 0
	for spec: Array in [[132.0, 1], [205.0, 2], [248.0, 0], [318.0, 3]]:
		var phi := deg_to_rad(float(spec[0]))
		var pos := _point_on_tier(phi, int(spec[1]), 1.3)
		var truck := Node3D.new()
		truck.name = "PitTruck%d" % n
		var tangent := Vector3(-_m * sin(phi), 0.0, -cos(phi))
		truck.transform = Transform3D(Basis.looking_at(tangent, Vector3.UP), pos)
		add_child(truck)
		for part: Array in [["Bed", Vector3(3.6, 1.6, 6.0), Vector3(0, 2.3, 1.0), body_mat], ["Cab", Vector3(3.0, 1.8, 2.2), Vector3(0, 2.4, -3.0), body_mat],
				["Wheels", Vector3(3.9, 1.8, 4.6), Vector3(0, 0.9, 0.0), dark]]:
			var box := BoxMesh.new()
			box.size = part[1]
			var mi := MeshInstance3D.new()
			mi.name = part[0]
			mi.mesh = box
			mi.material_override = part[3]
			mi.position = part[2]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			truck.add_child(mi)
		for x in [-1.1, 1.1]:
			var head := BoxMesh.new()
			head.size = Vector3(0.5, 0.3, 0.1)
			var head_mi := MeshInstance3D.new()
			head_mi.mesh = head
			head_mi.material_override = glow
			head_mi.position = Vector3(x, 2.0, -4.15)
			head_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			truck.add_child(head_mi)
		n += 1


## Bloques de concreto con balizas rojas junto a la calle, del lado del tajo, mientras esta lo bordea (y un poco más).
func _build_barriers() -> void:
	var blocks := MultiMesh.new()
	blocks.transform_format = MultiMesh.TRANSFORM_3D
	var block_mesh := BoxMesh.new()
	block_mesh.size = Vector3(0.5, 0.55, 2.6)
	blocks.mesh = block_mesh
	var beacons := MultiMesh.new()
	beacons.transform_format = MultiMesh.TRANSFORM_3D
	var beacon_mesh := BoxMesh.new()
	beacon_mesh.size = Vector3(0.18, 0.18, 0.18)
	beacons.mesh = beacon_mesh
	var block_t: Array[Transform3D] = []
	var beacon_t: Array[Transform3D] = []
	var s := RouteBuilder.PIT_START
	while s < float(_arc["s1"]) + 24.0:
		var pos: Vector3 = road.position_at(s)
		var right: Vector3 = road.right_at(s)
		var yaw: float = road.yaw_at(s)
		var at: Vector3 = pos + right * RouteBuilder.PIT_SIDE * 5.25 + Vector3(0, 0.28, 0)
		block_t.append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), at))
		if int(s / 7.0) % 2 == 0:
			beacon_t.append(Transform3D(Basis(), at + Vector3(0, 0.45, 0)))
		s += 7.0
	for pair: Array in [[blocks, block_t], [beacons, beacon_t]]:
		var mm: MultiMesh = pair[0]
		var ts: Array[Transform3D] = []
		ts.assign(pair[1])
		mm.instance_count = ts.size()
		for i in ts.size():
			mm.set_instance_transform(i, ts[i])
		mm.custom_aabb = AABB(center - Vector3(150, 80, 200), Vector3(300, 160, 400))
	var block_mat := StandardMaterial3D.new()
	block_mat.albedo_color = Color(0.5, 0.5, 0.52)
	block_mat.roughness = 0.9
	var block_node := MultiMeshInstance3D.new()
	block_node.name = "PitBarriers"
	block_node.multimesh = blocks
	block_node.material_override = block_mat
	add_child(block_node)
	var beacon_node := MultiMeshInstance3D.new()
	beacon_node.name = "PitBeacons"
	beacon_node.multimesh = beacons
	beacon_node.material_override = _emissive(Color(1.0, 0.15, 0.1), 5.0)
	beacon_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beacon_node)
