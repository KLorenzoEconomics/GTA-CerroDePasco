class_name CarSparks
extends Node3D
## Chispas de metal del taxi manejable (ArcadeCar): estelas finas (no puntos) que se estiran en la dirección en que vuelan, nacen
## blanco-amarillas, pasan a naranja y mueren rojo oscuro, caen con la gravedad y frenadas por el aire; tan brillantes que el
## resplandor (glow) las agarra.
##  * Al rozar el riel (`scrape`) salen en chorro hacia atrás desde el costado que roza, más cuanto más rápido, con una luz naranja
##    que parpadea sobre el asfalto mojado.
##  * En cada choque (`burst`, conectado a `ArcadeCar.crashed`) sale una ráfaga desde el punto del golpe, hacia afuera, más grande
##    cuanto más duro, y un destello de luz que se apaga enseguida.

var _rail: GPUParticles3D
var _impact: GPUParticles3D
## Polvo y esquirlas del golpe: una nube suave que se abre y se disuelve, y pedacitos de pintura y plástico que caen.
var _dust: GPUParticles3D
var _chips: GPUParticles3D
var _light: OmniLight3D
## Brillo del destello del último choque (1 = recién, baja a 0).
var _flash := 0.0


func _ready() -> void:
	_rail = _make("RailSparks", 70, 0.55, false)
	_rail.position = Vector3(0.95, 0.45, 0.2)
	_impact = _make("ImpactSparks", 90, 0.8, true)
	_dust = _make_dust()
	_chips = _make_chips()
	_light = OmniLight3D.new()
	_light.name = "SparkLight"
	_light.light_color = Color(1.0, 0.62, 0.25)
	_light.light_energy = 0.0
	_light.omni_range = 5.5
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)


## Choque: `impact` (m/s con que se acercaban) y `local` (punto del golpe en el marco del auto, que mira a -Z).
func burst(impact: float, local: Vector3) -> void:
	if not is_visible_in_tree() or impact < 2.0:
		return
	_impact.position = Vector3(local.x, clampf(local.y, 0.35, 0.8), local.z)
	var away := Vector3(local.x, 0.0, local.z)  # las chispas saltan hacia afuera del golpe (y hacia arriba)
	var process := _impact.process_material as ParticleProcessMaterial
	process.direction = (away.normalized() if away.length() > 0.1 else Vector3.BACK) + Vector3(0, 0.7, 0)
	_impact.amount_ratio = clampf(0.3 + impact / 14.0, 0.3, 1.0)
	_impact.restart()
	var at := _impact.position
	var dust_process := _dust.process_material as ParticleProcessMaterial
	dust_process.direction = (away.normalized() if away.length() > 0.1 else Vector3.BACK) + Vector3(0, 0.35, 0)
	_dust.position = at
	_dust.amount_ratio = clampf(0.35 + impact / 12.0, 0.35, 1.0)
	_dust.restart()
	_chips.position = at
	_chips.amount_ratio = clampf(0.25 + impact / 14.0, 0.25, 1.0)
	_chips.restart()
	_flash = maxf(_flash, clampf(impact / 8.0, 0.4, 1.0))
	_light.position = _impact.position


## Cada fotograma: ¿roza el riel?, de qué lado (-1 izquierda, +1 derecha) y a qué velocidad (m/s).
func scrape(active: bool, side: float, speed: float, delta: float) -> void:
	if active:
		_rail.position.x = side * 0.95
		_rail.amount_ratio = clampf(speed / 16.0, 0.35, 1.0)  # más rápido, más chorro
		_light.position = _rail.position
	_rail.emitting = active
	_flash = maxf(_flash - delta * 6.0, 0.0)
	var glow := _flash * 3.2
	if active:
		glow = maxf(glow, randf_range(0.6, 1.6) * clampf(speed / 14.0, 0.4, 1.0))  # parpadea como el metal raspando
	_light.light_energy = glow
	_light.visible = glow > 0.01


func is_scraping() -> bool:
	return _rail.emitting


## Un emisor de chispas. `one_shot`: una sola ráfaga (los choques) en vez de un chorro continuo (el roce).
func _make(node_name: String, count: int, life: float, one_shot: bool) -> GPUParticles3D:
	var streak := GradientTexture2D.new()  # una veta: brillante en el medio y apagada en las puntas
	var core := Gradient.new()
	core.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	core.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	streak.gradient = core
	streak.fill_from = Vector2(0.0, 0.0)
	streak.fill_to = Vector2(0.0, 1.0)
	streak.width = 8
	streak.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_texture = streak
	material.vertex_color_use_as_albedo = true  # el color (y su brillo HDR) lo da la rampa de calor
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y  # gira hacia la cámara solo alrededor de su largo (la velocidad)
	material.billboard_keep_scale = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.022, 0.26)
	quad.material = material
	var process := ParticleProcessMaterial.new()
	process.particle_flag_align_y = true  # el largo de la veta sigue a la velocidad: se ve el trazo
	process.direction = Vector3(0, 0.55, 1.0)  # hacia atrás y arriba
	process.spread = 70.0 if one_shot else 38.0
	process.initial_velocity_min = 4.0
	process.initial_velocity_max = 14.0 if one_shot else 11.0
	process.gravity = Vector3(0, -14.0, 0)
	process.damping_min = 1.5
	process.damping_max = 4.0
	process.inherit_velocity_ratio = 0.35  # salen con parte del impulso del auto: no se quedan colgadas en el aire
	process.scale_min = 0.5
	process.scale_max = 1.3
	var heat := Gradient.new()  # metal al rojo: blanco caliente -> amarillo -> naranja -> rojo oscuro que se apaga
	heat.offsets = PackedFloat32Array([0.0, 0.12, 0.45, 0.8, 1.0])
	heat.colors = PackedColorArray([Color(5.0, 4.4, 3.4, 1.0), Color(4.0, 2.6, 0.9, 1.0), Color(2.6, 1.0, 0.25, 0.9),
			Color(1.0, 0.22, 0.05, 0.5), Color(0.4, 0.05, 0.0, 0.0)])
	var heat_texture := GradientTexture1D.new()
	heat_texture.gradient = heat
	heat_texture.use_hdr = true
	process.color_ramp = heat_texture
	var shrink := Curve.new()  # la veta se acorta al enfriarse
	shrink.add_point(Vector2(0, 1.0))
	shrink.add_point(Vector2(1, 0.25))
	var shrink_texture := CurveTexture.new()
	shrink_texture.curve = shrink
	process.scale_curve = shrink_texture
	var sparks := GPUParticles3D.new()
	sparks.name = node_name
	sparks.amount = count
	sparks.lifetime = life
	sparks.randomness = 0.5
	sparks.one_shot = one_shot
	sparks.explosiveness = 0.92 if one_shot else 0.0
	sparks.local_coords = false
	sparks.emitting = false
	sparks.process_material = process
	sparks.draw_pass_1 = quad
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.visibility_aabb = AABB(Vector3(-8, -3, -8), Vector3(16, 8, 16))
	add_child(sparks)
	return sparks


## Nube de polvo y humo claro del golpe: manchas suaves que nacen chicas, se abren y se disuelven.
func _make_dust() -> GPUParticles3D:
	var soft := GradientTexture2D.new()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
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
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = material
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 0.4, 1.0)
	process.spread = 60.0
	process.initial_velocity_min = 0.8
	process.initial_velocity_max = 3.2
	process.gravity = Vector3(0, 0.25, 0)
	process.damping_min = 1.2
	process.damping_max = 2.5
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.scale_min = 0.6
	process.scale_max = 1.2
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(0.62, 0.6, 0.56, 0.0), Color(0.58, 0.56, 0.53, 0.5), Color(0.42, 0.42, 0.42, 0.0)])
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 2.6))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	var dust := GPUParticles3D.new()
	dust.name = "ImpactDust"
	dust.amount = 22
	dust.lifetime = 1.3
	dust.randomness = 0.6
	dust.one_shot = true
	dust.explosiveness = 0.95
	dust.local_coords = false
	dust.emitting = false
	dust.process_material = process
	dust.draw_pass_1 = quad
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.visibility_aabb = AABB(Vector3(-8, -3, -8), Vector3(16, 8, 16))
	add_child(dust)
	return dust


## Esquirlas de pintura y plástico: pedacitos oscuros que saltan, giran y caen al asfalto.
func _make_chips() -> GPUParticles3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.16, 0.15, 0.15)
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.035)
	quad.material = material
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 0.8, 1.0)
	process.spread = 75.0
	process.initial_velocity_min = 2.5
	process.initial_velocity_max = 8.0
	process.gravity = Vector3(0, -15.0, 0)
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.angular_velocity_min = -540.0
	process.angular_velocity_max = 540.0
	process.scale_min = 0.6
	process.scale_max = 1.8
	var tint := Gradient.new()
	tint.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	tint.colors = PackedColorArray([Color(0.75, 0.72, 0.66, 1.0), Color(0.2, 0.19, 0.18, 1.0), Color(0.1, 0.1, 0.1, 0.0)])
	var tint_texture := GradientTexture1D.new()
	tint_texture.gradient = tint
	process.color_ramp = tint_texture
	var chips := GPUParticles3D.new()
	chips.name = "ImpactChips"
	chips.amount = 26
	chips.lifetime = 0.9
	chips.randomness = 0.5
	chips.one_shot = true
	chips.explosiveness = 0.97
	chips.local_coords = false
	chips.emitting = false
	chips.process_material = process
	chips.draw_pass_1 = quad
	chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chips.visibility_aabb = AABB(Vector3(-8, -3, -8), Vector3(16, 8, 16))
	add_child(chips)
	return chips
