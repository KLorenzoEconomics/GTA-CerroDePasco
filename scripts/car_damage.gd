class_name CarDamage
extends Node
## Daño visible de la carrocería de cualquier vehículo: el taxi, los de los códigos secretos y de la carrera (lo crea `ArcadeCar` y lo
## alimenta su señal `crashed`) y el tráfico que reciben el golpe (`TrafficCar.take_hit`).
##  * Cada golpe abolla la carrocería en el punto de impacto: un shader de vértices hunde la malla hacia el centro del auto con
##    arrugas, la ensucia, la raya y la oxida; el golpe se ve de qué lado y con qué fuerza fue. Hasta MAX_HITS abolladuras
##    (un golpe cercano a otro se suma a él).
##  * El desgaste total (`wear`, 0-1) ensucia y oscurece la pintura, saca un hilo de humo del capó (gris, más oscuro con más daño; solo con daño serio) y,
##    muy golpeado, el faro parpadea.
## Todo vive en la instancia (nada de recursos en `static var`); el material compartido del modelo no se toca. Las medidas del daño (radio de
## las abolladuras, rayones a lo largo del auto, dónde sale el humo) se sacan del tamaño de cada carrocería.

const MAX_HITS := 6

## Desgaste acumulado (0 = nuevo, 1 = destrozado).
var wear := 0.0
## Abolladuras: xyz = punto en el espacio de la malla, w = fuerza (0-1).
var hits: Array[Vector4] = []

var _taxi: Node3D
var _mesh: MeshInstance3D
var _material: ShaderMaterial
var _smoke: GPUParticles3D
var _smoke_spot := Vector3(0.0, 0.95, -1.5)
var _smoke_color := Color(0.25, 0.25, 0.27, 0.5)
var _headlight: SpotLight3D
var _headlight_energy := 3.0
var _time := 0.0
var _size_k := 1.0
## Si el humo del capó se dibuja (el tráfico dañado lo apaga si ya hay varios echando humo).
var smoke_enabled := true
## Desgaste desde el que el capó echa humo (con 0.14 de desgaste por golpe fuerte son unos tres golpes de verdad, no un par de roces).
const SMOKE_FROM_WEAR := 0.45


func setup(taxi: Node3D, visual: Node3D, mesh_root: Node = null) -> void:
	_taxi = taxi
	_mesh = (mesh_root if mesh_root != null else visual).find_child("Body", true, false) as MeshInstance3D
	_headlight = visual.get_node_or_null("Headlights") as SpotLight3D
	if _headlight != null:
		_headlight_energy = _headlight.light_energy
	if _mesh != null:
		var original := _mesh.material_override as StandardMaterial3D
		if original != null:
			_mesh.set_meta("damage_original", original)  # (si se rehace el daño sobre esta malla, el material ya será el del shader: se parte del original)
		elif _mesh.has_meta("damage_original"):
			original = _mesh.get_meta("damage_original") as StandardMaterial3D
		else:  # el modelo lleva su material en la malla, no en `material_override`
			original = _mesh.get_active_material(0) as StandardMaterial3D
			if original != null:
				_mesh.set_meta("damage_original", original)
		var shader := Shader.new()
		shader.code = _shader_code()
		_material = ShaderMaterial.new()
		_material.shader = shader
		if original != null:
			_material.set_shader_parameter("tint", original.albedo_color)  # el tráfico va pintado de otro color
			_material.set_shader_parameter("albedo_tex", original.albedo_texture)
			_material.set_shader_parameter("orm_tex", original.roughness_texture)  # canal G = rugosidad, B = metal (como el original)
			_material.set_shader_parameter("metallic_v", original.metallic)
			_material.set_shader_parameter("roughness_v", original.roughness)
			_material.set_shader_parameter("specular_v", original.metallic_specular)  # (VehicleLights ya le bajó el reflejo a la pintura: no perderlo al cambiar de material)
		_material.set_shader_parameter("center", _mesh.get_aabb().get_center())
		_material.set_shader_parameter("ymin", _mesh.get_aabb().position.y)
		_material.set_shader_parameter("yh", _mesh.get_aabb().size.y)
		var mesh_box := _mesh.get_aabb()
		var long_axis := Vector3(1.0, 0.0, 0.0) if mesh_box.size.x >= mesh_box.size.z else Vector3(0.0, 0.0, 1.0)  # el modelo se gira al hacer la escena: el largo no siempre es la z
		_material.set_shader_parameter("long_axis", long_axis)
		var box := _box_in_taxi()
		_size_k = clampf(box.size.z / 4.4, 0.9, 1.7)  # un bus de 10 m no se abolla como un taxi: abolladuras y rayones más grandes
		_material.set_shader_parameter("size_k", _size_k)
		_smoke_spot = Vector3(box.get_center().x, box.position.y + box.size.y * 0.55, box.position.z + 0.9)
		_mesh.material_override = _material
		_push_uniforms()
	_build_smoke()


## Tráfico: el vehículo `car` (cualquiera del grupo "traffic_cars": tráfico del taxi, del terminal, de la carrera, el rival) recibe un golpe de
## `strength` m/s en `world_point`. Se arma su daño la primera vez, sobre su nodo `Body`; si ya hay varios echando humo, los nuevos no sacan.
static func hit_npc(car: Node3D, strength: float, world_point: Vector3) -> void:
	var body := car.get_node_or_null("Body") as Node3D
	if body == null:
		return
	var damage: CarDamage = (car.get_meta("car_damage") as CarDamage) if car.has_meta("car_damage") else null
	if damage == null:
		damage = CarDamage.new()
		damage.name = "CarDamage"
		car.add_child(damage)
		damage.setup(body, body, body)
		damage.smoke_enabled = car.get_tree().get_nodes_in_group("damaged_traffic").size() < 5
		car.set_meta("car_damage", damage)
		car.add_to_group("damaged_traffic")
	damage.hit(strength, body.to_local(world_point))


## Deja como nuevo al vehículo del tráfico (la carrera vuelve a empezar).
static func repair_npc(car: Node3D) -> void:
	if not car.has_meta("car_damage"):  # get_meta con valor nulo por defecto imprime un error
		return
	var damage := car.get_meta("car_damage") as CarDamage
	if damage != null and is_instance_valid(damage):
		damage.reset()


## La carrocería en el espacio del vehículo (para el tamaño y el sitio del humo).
func _box_in_taxi() -> AABB:
	var local := _mesh.get_aabb()
	var box := AABB()
	for corner in 8:
		var c := local.position + local.size * Vector3(corner & 1, (corner >> 1) & 1, (corner >> 2) & 1)
		var p := _taxi.to_local(_mesh.to_global(c))
		box = AABB(p, Vector3.ZERO) if corner == 0 else box.expand(p)
	return box


## Carrocería como nueva (al empezar otra carrera): sin abolladuras ni desgaste.
func reset() -> void:
	hits.clear()
	wear = 0.0
	_push_uniforms()


## Un golpe de `strength` m/s en `local_point` (espacio del taxi).
func hit(strength: float, local_point: Vector3) -> void:
	if _mesh == null:
		return
	var amount := clampf(strength / 16.0, 0.12, 1.0)
	var at := _mesh.to_local(_taxi.to_global(local_point))
	for i in hits.size():
		var h := hits[i]
		if Vector3(h.x, h.y, h.z).distance_to(at) < 0.5 * _size_k:  # cerca de otra abolladura: la hace más profunda
			var blended := Vector3(h.x, h.y, h.z).lerp(at, 0.35)
			hits[i] = Vector4(blended.x, blended.y, blended.z, minf(h.w + amount * 0.7, 1.0))
			_added(amount)
			return
	if hits.size() >= MAX_HITS:  # la más leve se cubre con la nueva
		var weakest := 0
		for i in hits.size():
			if hits[i].w < hits[weakest].w:
				weakest = i
		hits.remove_at(weakest)
	hits.append(Vector4(at.x, at.y, at.z, amount))
	_added(amount)


func _added(amount: float) -> void:
	wear = clampf(wear + amount * 0.14, 0.0, 1.0)
	_push_uniforms()


func _push_uniforms() -> void:
	if _material == null:
		return
	for i in MAX_HITS:
		_material.set_shader_parameter("hit%d" % i, hits[i] if i < hits.size() else Vector4.ZERO)
	_material.set_shader_parameter("wear", wear)


func _process(delta: float) -> void:
	_time += delta
	if _smoke != null:
		var smoking := wear > SMOKE_FROM_WEAR and smoke_enabled
		_smoke.emitting = smoking and _taxi.is_visible_in_tree()
		_smoke.amount_ratio = clampf((wear - SMOKE_FROM_WEAR + 0.1) * 1.1, 0.12, 0.6)  # un hilo de humo: nunca una columna que tape el auto
		var shade := lerpf(0.62, 0.34, clampf((wear - SMOKE_FROM_WEAR) / 0.5, 0.0, 1.0))  # gris claro al principio, gris humo al final (nunca negro)
		var quad_material := (_smoke.draw_pass_1 as QuadMesh).material as StandardMaterial3D
		quad_material.albedo_color = Color(shade, shade, shade * 1.05, 0.3)
	if _headlight != null and wear > 0.5:  # el faro golpeado parpadea
		var flicker := 0.6 + 0.4 * sin(_time * 31.0) * sin(_time * 7.3)
		_headlight.light_energy = _headlight_energy * (1.0 if flicker > 0.45 else 0.2)


# ---------- humo del capó ----------

func _build_smoke() -> void:
	var soft := GradientTexture2D.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	soft.gradient = gradient
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = soft
	material.albedo_color = _smoke_color
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.85, 0.85)
	quad.material = material
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 1, 0.15)
	process.spread = 22.0
	process.initial_velocity_min = 0.4
	process.initial_velocity_max = 1.1
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.gravity = Vector3(0, 0.3, 0)
	process.scale_min = 0.7
	process.scale_max = 1.3
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.0)])
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.8))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	_smoke = GPUParticles3D.new()
	_smoke.name = "HoodSmoke"
	_smoke.position = _smoke_spot  # sobre el capó (el vehículo mira a -Z)
	_smoke.amount = 24
	_smoke.lifetime = 1.3
	_smoke.local_coords = false
	_smoke.emitting = false
	_smoke.process_material = process
	_smoke.draw_pass_1 = quad
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_taxi.add_child(_smoke)


# ---------- shader de la carrocería ----------
## Ruido de valor 3D (sin senos: los senos dibujaban ondas y manchas repetidas, como un camuflaje) para que la pintura saltada, la
## suciedad y los rayones tengan bordes irregulares y no se repitan. Todo se mide sobre la posición ORIGINAL de la malla (`opos`).

const NOISE_FUNCTIONS := """
float hash13(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm3(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 3; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s / 0.875;
}
"""


func _shader_code() -> String:
	var code := "shader_type spatial;
"
	code += "uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
"
	code += "uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
"
	code += "uniform float metallic_v = 1.0;
uniform float roughness_v = 1.0;
uniform float specular_v = 0.5;
"
	code += "uniform float wear : hint_range(0.0, 1.0) = 0.0;
"
	code += "uniform vec3 center = vec3(0.0, 0.75, 0.0);
uniform vec3 long_axis = vec3(1.0, 0.0, 0.0);
uniform float size_k = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
"
	code += "uniform float ymin = 0.0;
uniform float yh = 1.7;
"
	for i in MAX_HITS:
		code += "uniform vec4 hit%d = vec4(0.0);
" % i
	code += "varying float crater;
varying vec3 opos;
"
	code += NOISE_FUNCTIONS
	# Vértices: cada golpe hunde la chapa hacia el centro del auto (solo en horizontal) con un cráter suave. La arruga y los bordes
	# se ven en el fragmento (normal y pintura), porque la malla no tiene triángulos para tanto detalle.
	code += "void vertex() {
	vec3 v = VERTEX;
	opos = v;
	float depth = 0.0;
"
	for i in MAX_HITS:
		code += "	if (hit%d.w > 0.0) {
" % i
		code += "		float r = (0.5 + 0.8 * hit%d.w) * size_k;
" % i
		code += "		float f = smoothstep(r, 0.0, distance(v, hit%d.xyz));
" % i
		code += "		vec3 inward = center - hit%d.xyz; inward.y = 0.0;
" % i
		code += "		inward = (length(inward) > 0.01) ? normalize(inward) : vec3(0.0, 0.0, 1.0);
"
		code += "		float d = f * f * (0.035 + 0.11 * hit%d.w) * size_k;
" % i
		code += "		v += inward * d;
		depth += d;
	}
"
	code += "	VERTEX = v;
	crater = depth;
}
"
	code += "void fragment() {
"
	code += "	vec3 col = texture(albedo_tex, UV).rgb * tint.rgb;
"
	code += "	vec3 orm = texture(orm_tex, UV).rgb;
"
	code += "	float metal = metallic_v * orm.b;
"
	code += "	float rough = roughness_v * orm.g;
"
	code += "	float h_rel = clamp((opos.y - ymin) / max(yh, 0.01), 0.0, 1.0);
"
	# Daño por golpe: la zona (con borde irregular, deformado con ruido) y los rayones, largos en el sentido del roce
	code += "	float warp = fbm3(opos * 4.0) - 0.5;
"
	code += "	float sc = 0.0;
	float scratch = 0.0;
	float dent = 0.0;
	float best = 0.0;
	float bfront = 0.0;
"
	for i in MAX_HITS:
		code += "	if (hit%d.w > 0.0) {
" % i
		code += "		float d = length(opos - hit%d.xyz) + warp * 0.4;
" % i
		code += "		float f = smoothstep((0.45 + 0.75 * hit%d.w) * size_k, 0.0, d);
" % i
		code += "		sc = max(sc, f * (0.35 + 0.65 * hit%d.w));
" % i
		code += "		float df = smoothstep(0.5 + 0.8 * hit%d.w, 0.0, distance(opos, hit%d.xyz));
" % [i, i]
		code += "		dent += df * df * (0.035 + 0.11 * hit%d.w);
" % i
		code += "		vec3 side = center - hit%d.xyz;
" % i
		# rayones largos en el sentido del roce: a lo largo del auto si lo golpean de lado, a lo ancho si lo golpean de frente o de atrás
		code += "		float frontal = step(0.7, abs(dot(normalize(vec3(side.x, 0.0, side.z) + vec3(0.0001)), long_axis)));
"
		code += "		float p_long = dot(opos, long_axis);
		float p_wide = dot(opos, vec3(long_axis.z, 0.0, long_axis.x));
"
		code += "		vec3 sp = vec3(p_long * mix(3.5, 60.0, frontal), opos.y * 48.0, p_wide * mix(60.0, 3.5, frontal));
"
		code += "		if (f > best) { best = f; bfront = frontal; }
"
		code += "		float streak = smoothstep(0.78, 0.9, vnoise(sp));
"
		code += "		scratch = max(scratch, streak * smoothstep(0.12, 0.55, f) * (0.5 + 0.5 * hit%d.w));
	}
" % i
	code += "	vec3 wide_axis = vec3(long_axis.z, 0.0, long_axis.x);
"
	# las escamas de pintura saltada se estiran en el sentido del golpe (como un roce), no son manchas redondas de camuflaje
	code += "	float q_long = dot(opos, long_axis);
	float q_wide = dot(opos, wide_axis);
"
	code += "	float n1 = fbm3(vec3(q_long * mix(6.0, 22.0, bfront), opos.y * 24.0, q_wide * mix(22.0, 6.0, bfront)));
"
	code += "	float n3 = vnoise(vec3(q_long * mix(14.0, 60.0, bfront), opos.y * 60.0, q_wide * mix(60.0, 14.0, bfront)));
"
	code += "	float n2 = fbm3(opos * 11.0 + 3.0);
"
	# suciedad del camino: barro abajo y hollín alrededor de cada golpe, más con el desgaste
	code += "	float mud = smoothstep(0.4, 0.0, h_rel + (n2 - 0.5) * 0.3) * (0.1 + 0.9 * wear);
"
	code += "	float soot = sc * (0.25 + 0.5 * smoothstep(0.35, 0.7, n2));
"
	code += "	col = mix(col, vec3(0.16, 0.12, 0.085), mud * 0.7);
"
	code += "	col *= 1.0 - 0.38 * soot;
"
	code += "	col *= 1.0 - 0.15 * wear * (0.5 + 0.5 * n1);
"
	# pintura saltada: manchones de imprimante gris con un borde de óxido, y metal pelado en los rayones
	code += "	float t = 0.70 - 0.2 * sc;
"
	code += "	float inner = max(smoothstep(t, t + 0.05, n1), smoothstep(0.74, 0.8, n3) * 0.7) * smoothstep(0.25, 0.7, sc);
"
	code += "	float area = smoothstep(t - 0.07, t, n1) * smoothstep(0.08, 0.35, sc);
"
	code += "	float rim = clamp(area - inner, 0.0, 1.0) * smoothstep(0.4, 0.62, n2);
"
	code += "	col = mix(col, vec3(0.27, 0.14, 0.06), rim * 0.6 * smoothstep(0.1, 0.5, wear + sc));
"
	code += "	col = mix(col, mix(col * 0.55, vec3(0.27, 0.265, 0.26), 0.6), inner * 0.9);
"
	code += "	col = mix(col, vec3(0.64, 0.62, 0.6), scratch * 0.75);
"
	code += "	ALBEDO = col;
"
	code += "	SPECULAR = specular_v;
"
	code += "	METALLIC = clamp(mix(metal, 0.5, max(inner * 0.5, scratch)), 0.0, 1.0);
"
	code += "	rough = mix(rough, 0.78, inner);
	rough = mix(rough, 0.3, scratch);
"
	code += "	ROUGHNESS = clamp(rough + soot * 0.25 + mud * 0.2, 0.0, 1.0);
"
	code += "	AO = clamp(1.0 - dent * 4.0, 0.6, 1.0);
"
	# la abolladura se lee en la luz: relieve a partir de la altura (cráter + arruga fina), sin normales por triángulo
	code += "	float hb = -dent * 6.0;
"  # solo el cráter suave: derivar ruido fino por píxel dejaba cuadritos
	code += "	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
"
	code += "	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
"
	code += "	float det = dot(dpdx, r1);
"
	code += "	vec3 grad = sign(det) * (dFdx(hb) * r1 + dFdy(hb) * r2);
"
	code += "	NORMAL = normalize(abs(det) * NORMAL - grad);
"
	code += "}
"
	return code
