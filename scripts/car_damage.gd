class_name CarDamage
extends Node
## Daño visible de la carrocería del taxi (lo crea `ArcadeCar` y lo alimenta su señal `crashed`).
##  * Cada golpe abolla la carrocería en el punto de impacto: un shader de vértices hunde la malla hacia el centro del auto con
##    arrugas, la ensucia, la raya y la oxida; el golpe se ve de qué lado y con qué fuerza fue. Hasta MAX_HITS abolladuras
##    (un golpe cercano a otro se suma a él).
##  * El desgaste total (`wear`, 0-1) ensucia y oscurece la pintura, saca humo del capó (más negro y espeso con más daño) y,
##    muy golpeado, el faro parpadea.
## Todo vive en la instancia (nada de recursos en `static var`); el material compartido del taxi no se toca.

const MAX_HITS := 6

## Desgaste acumulado (0 = nuevo, 1 = destrozado).
var wear := 0.0
## Abolladuras: xyz = punto en el espacio de la malla, w = fuerza (0-1).
var hits: Array[Vector4] = []

var _taxi: Node3D
var _mesh: MeshInstance3D
var _material: ShaderMaterial
var _smoke: GPUParticles3D
var _smoke_color := Color(0.25, 0.25, 0.27, 0.5)
var _headlight: SpotLight3D
var _headlight_energy := 3.0
var _time := 0.0


func setup(taxi: Node3D, visual: Node3D, mesh_root: Node = null) -> void:
	_taxi = taxi
	_mesh = (mesh_root if mesh_root != null else visual).find_child("Body", true, false) as MeshInstance3D
	_headlight = visual.get_node_or_null("Headlights") as SpotLight3D
	if _headlight != null:
		_headlight_energy = _headlight.light_energy
	if _mesh != null:
		var original := _mesh.material_override as StandardMaterial3D
		var shader := Shader.new()
		shader.code = _shader_code()
		_material = ShaderMaterial.new()
		_material.shader = shader
		if original != null:
			_material.set_shader_parameter("albedo_tex", original.albedo_texture)
			_material.set_shader_parameter("orm_tex", original.roughness_texture)  # canal G = rugosidad, B = metal (como el original)
			_material.set_shader_parameter("metallic_v", original.metallic)
			_material.set_shader_parameter("roughness_v", original.roughness)
		_material.set_shader_parameter("center", _mesh.get_aabb().get_center())
		_mesh.material_override = _material
		_push_uniforms()
	_build_smoke()


## Un golpe de `strength` m/s en `local_point` (espacio del taxi).
func hit(strength: float, local_point: Vector3) -> void:
	if _mesh == null:
		return
	var amount := clampf(strength / 16.0, 0.12, 1.0)
	var at := _mesh.to_local(_taxi.to_global(local_point))
	for i in hits.size():
		var h := hits[i]
		if Vector3(h.x, h.y, h.z).distance_to(at) < 0.5:  # cerca de otra abolladura: la hace más profunda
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
	wear = clampf(wear + amount * 0.22, 0.0, 1.0)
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
		var smoking := wear > 0.28
		_smoke.emitting = smoking and _taxi.visible
		_smoke.amount_ratio = clampf((wear - 0.2) * 1.6, 0.15, 1.0)
		var shade := lerpf(0.55, 0.12, clampf((wear - 0.3) / 0.6, 0.0, 1.0))  # humo blanco al principio, negro al final
		var quad_material := (_smoke.draw_pass_1 as QuadMesh).material as StandardMaterial3D
		quad_material.albedo_color = Color(shade, shade, shade * 1.05, 0.55)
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
	quad.size = Vector2(1.3, 1.3)
	quad.material = material
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 1, 0.15)
	process.spread = 22.0
	process.initial_velocity_min = 0.6
	process.initial_velocity_max = 1.6
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.gravity = Vector3(0, 0.6, 0)
	process.scale_min = 0.7
	process.scale_max = 1.3
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)])
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 2.4))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	_smoke = GPUParticles3D.new()
	_smoke.name = "HoodSmoke"
	_smoke.position = Vector3(0.0, 0.95, -1.5)  # sobre el capó (el taxi mira a -Z)
	_smoke.amount = 40
	_smoke.lifetime = 1.9
	_smoke.local_coords = false
	_smoke.emitting = false
	_smoke.process_material = process
	_smoke.draw_pass_1 = quad
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_taxi.add_child(_smoke)


# ---------- shader de la carrocería ----------

func _shader_code() -> String:
	var code := "shader_type spatial;\n"
	code += "uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;\n"
	code += "uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;\n"
	code += "uniform float metallic_v = 1.0;\nuniform float roughness_v = 1.0;\n"
	code += "uniform float wear : hint_range(0.0, 1.0) = 0.0;\n"
	code += "uniform vec3 center = vec3(0.0, 0.75, 0.0);\n"
	for i in MAX_HITS:
		code += "uniform vec4 hit%d = vec4(0.0);\n" % i
	code += "varying float scuff;\nvarying vec3 lpos;\n"
	code += "void vertex() {\n\tvec3 v = VERTEX;\n\tfloat sc = 0.0;\n"
	for i in MAX_HITS:
		code += "\tif (hit%d.w > 0.0) {\n" % i
		code += "\t\tfloat r = 0.55 + 0.7 * hit%d.w;\n" % i
		code += "\t\tfloat f = smoothstep(r, 0.0, distance(v, hit%d.xyz));\n" % i
		# hacia adentro solo en horizontal (nunca hunde ni levanta la chapa), con una arruga suave (baja frecuencia: no rompe los triángulos)
		code += "\t\tvec3 inward = center - hit%d.xyz; inward.y = 0.0;\n" % i
		code += "\t\tinward = (length(inward) > 0.01) ? normalize(inward) : vec3(0.0, 0.0, 1.0);\n"
		code += "\t\tfloat n = sin(v.x * 7.0 + v.y * 4.0) * sin(v.z * 6.0 + v.x * 3.0);\n"
		code += "\t\tv += inward * f * f * (0.04 + 0.10 * hit%d.w) * (0.85 + 0.3 * n);\n" % i
		code += "\t\tsc = max(sc, f * (0.35 + 0.65 * hit%d.w));\n\t}\n" % i
	code += "\tVERTEX = v;\n\tscuff = sc;\n\tlpos = v;\n}\n"
	code += "void fragment() {\n"
	code += "\tvec3 col = texture(albedo_tex, UV).rgb;\n"
	code += "\tfloat grime = wear * (0.4 + 0.6 * (0.5 + 0.5 * sin(lpos.x * 9.0 + sin(lpos.z * 7.0) * 2.0)));\n"
	code += "\tcol *= 1.0 - 0.3 * grime;\n"
	code += "\tfloat sc = smoothstep(0.06, 0.7, scuff);\n"
	# pintura saltada: manchas irregulares de metal desnudo y óxido en lugar de un negro parejo
	code += "\tfloat blot = sin(lpos.x * 23.0 + sin(lpos.z * 17.0) * 2.2) * sin(lpos.z * 19.0 + sin(lpos.y * 21.0) * 2.0);\n"
	code += "\tfloat chip = smoothstep(0.35, 0.6, blot) * smoothstep(0.25, 0.8, sc);\n"
	code += "\tfloat scratch = smoothstep(0.93, 1.0, sin(lpos.x * 57.0 + lpos.y * 33.0 + sin(lpos.z * 23.0) * 3.0));\n"
	code += "\tvec3 dirty = col * 0.72 + vec3(0.015, 0.012, 0.01);\n"
	code += "\tcol = mix(col, dirty, sc * 0.7);\n"
	code += "\tcol = mix(col, vec3(0.42, 0.24, 0.13), chip * 0.55 * smoothstep(0.2, 0.7, wear + sc));\n"
	code += "\tcol = mix(col, vec3(0.55, 0.55, 0.53), chip * 0.3);\n"
	code += "\tcol += vec3(0.5, 0.48, 0.44) * scratch * sc * 0.4;\n"
	code += "\tALBEDO = col;\n"
	code += "\tvec3 orm = texture(orm_tex, UV).rgb;\n"
	code += "\tMETALLIC = metallic_v * orm.b * (1.0 - sc * 0.4) + chip * 0.4;\n"
	code += "\tROUGHNESS = clamp(roughness_v * orm.g + sc * 0.25 - chip * 0.2, 0.0, 1.0);\n"
	# la abolladura se lee con una arruga en la normal (suave, interpolada): la normal plana por triángulo dejaba manchas facetadas
	code += "\tvec3 crease = vec3(sin(lpos.x * 14.0 + lpos.z * 5.0), sin(lpos.y * 12.0 + lpos.x * 6.0), sin(lpos.z * 13.0 + lpos.y * 4.0));\n"
	code += "\tNORMAL = normalize(NORMAL + crease * smoothstep(0.05, 0.6, scuff) * 0.35);\n"
	code += "}\n"
	return code
