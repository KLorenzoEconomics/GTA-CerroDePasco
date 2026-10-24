shader_type spatial;
// Suelo de la explanada de Paragsha: tierra mojada y, mezclados por manchas con borde irregular, el concreto de la entrada
// (el frente del lobby y el camino de acceso). Un solo plano: sin escalones ni costuras. Los charcos oscuros salen del ruido.

uniform sampler2D mud_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hill_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float mud_scale = 0.16;       // repeticiones por metro
uniform float concrete_scale = 0.083;
uniform float concrete_dark = 1.25;   // el concreto, a la medida de la poca luz de la noche

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// distancia con signo a un rectángulo (xmin, zmin, xmax, zmax); negativa adentro
float rect_sd(vec2 p, vec4 r) {
	vec2 c = (r.xy + r.zw) * 0.5;
	vec2 h = (r.zw - r.xy) * 0.5;
	vec2 d = abs(p - c) - h;
	return max(d.x, d.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float wobble = (vnoise(p * 0.9) - 0.5) * 1.6 + (vnoise(p * 3.1) - 0.5) * 0.5;
	// zonas de concreto: explanada frente al lobby, camino de acceso por el sur y la banqueta de los muros laterales
	float sd = min(rect_sd(p, vec4(-17.0, 8.0, 17.0, 19.0)), rect_sd(p, vec4(-4.6, 18.0, 4.6, 46.0)));
	sd = min(sd, rect_sd(p, vec4(-36.0, 8.0, 36.0, 10.6)));
	float concrete = 1.0 - smoothstep(-0.3, 0.9, sd + wobble);

	vec3 mud = texture(mud_tex, p * mud_scale).rgb * 1.8;
	vec3 mud2 = texture(mud_tex, p * mud_scale * 0.37 + vec2(0.31, 0.77)).rgb * 1.8;
	mud = mix(mud, mud2, 0.45);
	vec3 conc = texture(concrete_tex, p * concrete_scale).rgb * concrete_dark;
	// el barro invade el concreto en los bordes y en manchas
	float dirt = smoothstep(0.55, 0.9, vnoise(p * 1.7 + 11.0));
	concrete *= 1.0 - dirt * 0.55;
	vec3 col = mix(mud, conc, concrete);

	// charcos: ruido de baja frecuencia; oscuro y casi espejo
	float puddle = smoothstep(0.64, 0.74, vnoise(p * 0.22 + 5.0) * 0.75 + vnoise(p * 0.8) * 0.25);
	puddle *= 1.0 - concrete * 0.5;
	col = mix(col, col * vec3(0.38, 0.45, 0.55), puddle);

	// más allá del patio el terreno sube: pasto seco y tierra de cerro en vez de barro
	float hill = smoothstep(1.5, 9.0, wpos.y);
	vec3 slope = texture(hill_tex, p * 0.05).rgb * 1.5;
	col = mix(col, slope, hill);
	puddle *= 1.0 - hill;

	ALBEDO = col;
	// en la noche cerrada los cerros se pierden: un resplandor mínimo los dibuja contra el cielo (como la ciudad iluminada de abajo)
	EMISSION = mix(vec3(0.0), vec3(0.03, 0.045, 0.06) + slope * 0.12, hill);
	ROUGHNESS = mix(mix(0.78, 0.5, concrete), 0.1, puddle);
	SPECULAR = mix(0.35, 0.8, max(concrete * 0.5, puddle));
}
