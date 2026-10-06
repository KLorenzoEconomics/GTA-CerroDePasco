extends MeshInstance3D
## Lluvia corriendo por el ventanal de la sala: gotas que resbalan dejando una estela fina y gotitas quietas, todo en un
## shader barato (sin texturas, sin transparencia pesada) sobre un plano pegado al cristal por dentro. Se arma en `_ready`
## (el shader vive en el código para no depender de archivos importados).
##
## `size` es el tamaño del plano en metros (el ventanal de la sala mide 18 x 5).

@export var size := Vector2(18.0, 5.0)
@export var tint := Color(0.78, 0.88, 1.0)
## 0 = cristal casi limpio, 1 = muy mojado.
@export_range(0.0, 1.0) var wetness := 0.8:
	set(value):
		wetness = value
		if _material != null:
			_material.set_shader_parameter("wetness", wetness)

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.78, 0.88, 1.0, 1.0);
uniform float aspect = 3.6;
uniform float wetness : hint_range(0.0, 1.0) = 0.8;
uniform float blur : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

// Una capa de gotas que resbalan: `cols` columnas por altura de ventana; devuelve (estela, cabeza).
// Estela fina y recta, cabeza chiquita apenas alargada: así resbala el agua en un vidrio (nada de gotas con cola ondulada).
vec2 layer(vec2 uv, float cols, float seed, float speed) {
	float u = uv.x * aspect * cols;
	float id = floor(u);
	float fx = fract(u) - 0.5;
	float r = hash(vec2(id, seed));
	float r2 = hash(vec2(id + 17.0, seed + 3.0));
	if (r > wetness * 0.55) {
		return vec2(0.0);
	}
	float cx = (r2 - 0.5) * 0.5;
	float head_v = fract(TIME * speed * (0.35 + r2) + r * 13.0);
	float dv = (uv.y - head_v) * cols;          // por encima de la cabeza (más arriba) es estela
	float dx = fx - cx;
	float head = smoothstep(0.08, 0.0, length(vec2(dx, (dv + 0.06) * 0.5)));
	float len = 0.6 + r * 1.2;                   // largo de la estela (en celdas)
	float trail = smoothstep(0.028, 0.0, abs(dx)) * smoothstep(-len, 0.0, dv) * step(dv, 0.0);
	return vec2(trail * (0.45 + 0.4 * r2), head);
}

void fragment() {
	vec2 uv = UV;
	vec2 a = layer(uv, 14.0, 1.0, 0.075);
	vec2 b = layer(uv, 24.0, 7.0, 0.11);
	vec2 c = layer(uv + vec2(0.37, 0.0), 9.0, 13.0, 0.05);
	// gotitas quietas
	vec2 g = uv * vec2(aspect, 1.0) * 34.0;
	vec2 gid = floor(g);
	float gr = hash(gid + 5.0);
	float dot_r = 0.05 + 0.12 * hash(gid + 11.0);
	float still = step(gr, wetness * 0.12) * smoothstep(dot_r, dot_r * 0.4, length(fract(g) - 0.5 - (vec2(hash(gid + 2.0), hash(gid + 9.0)) - 0.5) * 0.5));
	float trail = max(max(a.x, b.x), c.x) * 0.45;
	float head = max(max(a.y, b.y), c.y);
	float clear = clamp(max(head * 1.5, still * 1.2), 0.0, 1.0);          // las gotas son lupas: ahí se ve nítido
	float lod = mix(0.4, 4.2, blur) * (1.0 - clear * 0.85);
	vec2 refr = vec2(0.0, -0.012) * head + (vec2(hash(floor(g)), hash(floor(g) + 3.0)) - 0.5) * 0.02 * still;
	vec3 col = textureLod(screen_tex, SCREEN_UV + refr, lod).rgb;
	col = col * vec3(0.9, 0.96, 1.0) + tint.rgb * (trail * 0.35 + head * 0.25 + still * 0.1);
	ALBEDO = col;
	ALPHA = 1.0;
}
"""

## Desenfoque de lo que hay detrás del cristal (0 = casi nítido, 1 = fuera de foco, solo las gotas se ven claras). Lo sube
## la cámara de la sala en el plano del vidrio: así los mineros quedan desenfocados sin tocar la matriz ni el reflejo.
@export_range(0.0, 1.0) var blur := 0.0:
	set(value):
		blur = value
		if _material != null:
			_material.set_shader_parameter("blur", blur)

var _material: ShaderMaterial


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = size
	mesh = quad
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("tint", tint)
	_material.set_shader_parameter("aspect", size.x / size.y)
	_material.set_shader_parameter("wetness", wetness)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
