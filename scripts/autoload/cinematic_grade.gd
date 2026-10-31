extends Node
## Corrección de color cinematográfica global: noche oscura, contraste alto, sombras
## azul-verdosas y luces de sodio que sangran un poco (Arkham Knight + GTA IV, con la
## saturación y el grano de GTA V). Se aplica al vuelo a cada WorldEnvironment que entra
## al árbol, así no hay que regenerar las escenas que Kevin edita a mano.
## Presupuesto (§0.1): solo ajustes de Environment + un velo de viñeta/grano en un
## CanvasLayer; sin SSAO/SSR/SDFGI ni niebla volumétrica.

const CONTRAST := 1.22
const SATURATION := 0.84
const BRIGHTNESS := 1.06
const AMBIENT_MULT := 0.85  # sombras más cerradas
const FOG_MULT := 0.85
const MOON_MULT := 0.8
const GLOW_INTENSITY := 0.55
const GLOW_THRESHOLD := 0.9

const SKIP_AMBIENT_SCENES := ["Dawn.tscn"]  # el epílogo anima sus propios colores
const SKY_SCENES := ["Terminal.tscn", "Taxi.tscn", "Paragsha.tscn", "Race.tscn"]  # noches al aire libre con cielo propio
## Dirección hacia la luna: sureste (+X, +Z), a ~30° sobre el horizonte.
const MOON_DIR := Vector3(0.44, 0.48, 0.76)
const SKY_SHADER := preload("res://scripts/night_sky.gdshader")

var overlay: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_overlay()
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		_grade_deferred.call_deferred(node)
	elif node is GPUParticles3D and node.is_in_group("rain"):
		_style_rain.call_deferred(node)
	elif node is DirectionalLight3D and node.name == "Moon":
		(node as DirectionalLight3D).light_energy *= MOON_MULT
		_aim_moon.call_deferred(node)


## Lluvia oscura y fina: hebras gris-azuladas que apenas se ven en la sombra y brillan al pasar
## junto a las farolas (el material recibe luz), con un desvanecido cerca de la cámara para que
## las gotas pegadas al lente no se vean como palos blancos.
func _style_rain(rain: GPUParticles3D) -> void:
	if not is_instance_valid(rain) or not (rain.draw_pass_1 is BoxMesh):
		return
	var streak := rain.draw_pass_1 as BoxMesh
	streak.size = Vector3(0.016, 0.65, 0.016)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.52, 0.60, 0.72, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.30, 0.38, 0.50)  # que no desaparezca del todo en la oscuridad
	m.emission_energy_multiplier = 1.0
	m.roughness = 0.35
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.2
	m.distance_fade_max_distance = 3.2
	streak.material = m


## La luz de la luna sale de donde se ve la luna en el cielo (sombras largas hacia el noroeste).
func _aim_moon(light: DirectionalLight3D) -> void:
	if is_instance_valid(light) and light.is_inside_tree():
		light.global_basis = Basis.looking_at(-_moon_dir(light), Vector3.UP)


## Dónde está la luna en la escena de `node`: la meta "moon_dir" de su raíz (la ruta del taxi la fija para que se vea al arrancar y
## en la llegada) o la dirección general.
func _moon_dir(node: Node) -> Vector3:
	var scene: Node = node.owner if node != null and node.owner != null else get_tree().current_scene
	if scene != null and scene.has_meta("moon_dir"):
		return (scene.get_meta("moon_dir") as Vector3).normalized()
	return MOON_DIR.normalized()


func _grade_deferred(we: WorldEnvironment) -> void:
	if not is_instance_valid(we) or we.environment == null:
		return
	grade(we.environment, _keeps_ambient())
	if _scene_is(we, SKY_SCENES):
		night_sky(we.environment, _moon_dir(we))


func _keeps_ambient() -> bool:
	return _scene_is(null, SKIP_AMBIENT_SCENES)


func _scene_is(we: Node, names: Array) -> bool:
	var scene: Node = we.owner if we != null and we.owner != null else get_tree().current_scene
	if scene == null:
		return false
	for s in names:
		if scene.scene_file_path.ends_with(s):
			return true
	return false


## Cielo nocturno procedural (`night_sky.gdshader`): pocas estrellas, luna al noroeste, nubes finas.
func night_sky(env: Environment, moon_dir := MOON_DIR) -> void:
	if env.background_mode == Environment.BG_SKY:
		return
	var mat := ShaderMaterial.new()
	mat.shader = SKY_SHADER
	mat.set_shader_parameter("moon_dir", moon_dir.normalized())
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32  # el cielo no alumbra: el ambiente sigue siendo de color
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_sky_affect = 0.3  # que la niebla no se coma las estrellas


## Aplica el look a un Environment (una sola vez por recurso).
func grade(env: Environment, keep_ambient: bool = false) -> void:
	if env.has_meta("cinematic_graded"):
		return
	env.set_meta("cinematic_graded", true)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = CONTRAST
	env.adjustment_saturation = SATURATION
	env.adjustment_brightness = BRIGHTNESS
	if not keep_ambient:
		env.ambient_light_energy *= AMBIENT_MULT
		if env.fog_enabled:
			env.fog_light_color = env.fog_light_color * FOG_MULT
	if str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus")) != "gl_compatibility":
		# Resplandor suave solo en lo muy brillante (focos, ventanas, farolas).
		env.glow_enabled = true
		env.glow_intensity = GLOW_INTENSITY
		env.glow_strength = 0.9
		env.glow_bloom = 0.0
		env.glow_hdr_threshold = GLOW_THRESHOLD
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		for i in 7:
			env.set_glow_level(i, 1.0 if i == 2 or i == 3 else 0.0)


func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.name = "GradeOverlay"
	overlay.layer = 1  # bajo toda la interfaz (HUD en 5)
	var rect := ColorRect.new()
	rect.name = "Veil"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float vignette : hint_range(0.0, 1.0) = 0.62;
uniform float grain : hint_range(0.0, 0.2) = 0.035;
uniform vec3 shadow_tint = vec3(0.02, 0.05, 0.07);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= 1.15;
	float d = length(uv);
	float v = smoothstep(0.32, 0.95, d) * vignette;
	float g = (hash(floor(FRAGCOORD.xy) + fract(TIME) * 61.0) - 0.5) * grain;
	vec3 col = shadow_tint * v + vec3(g);
	float a = clamp(v + abs(g) * 1.5, 0.0, 0.85);
	COLOR = vec4(max(col, vec3(0.0)), a);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	overlay.add_child(rect)
	add_child(overlay)
