shader_type sky;
// Cielo nocturno de lluvia fina: pocas estrellas, luna con halo al noroeste y nubes ralas que la
// velan. Todo procedural (sin texturas) para no costar nada en la GPU integrada.

uniform vec3 moon_dir = vec3(0.44, 0.48, 0.76);
uniform float moon_radius = 0.030;
uniform vec3 zenith_color : source_color = vec3(0.003, 0.006, 0.014);
uniform vec3 horizon_color : source_color = vec3(0.020, 0.040, 0.060);
uniform vec3 city_glow : source_color = vec3(0.50, 0.30, 0.12);
// 1 = la noche de lluvia; al escampar (truco CAFECONLUCIA, paragsha_level.gd) baja y las nubes se abren: salen estrellas y la luna.
uniform float cloud_cover : hint_range(0.0, 1.0) = 1.0;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
			mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return s;
}

vec3 stars(vec3 d) {
	vec3 p = d * 95.0;
	vec3 id = floor(p);
	vec3 f = fract(p);
	float r = h31(id);
	if (r < 0.984) {
		return vec3(0.0);
	}
	vec3 c = 0.2 + 0.6 * vec3(h31(id + 1.7), h31(id + 4.1), h31(id + 8.3));
	float size = mix(0.14, 0.32, h31(id + 9.9));
	float star = smoothstep(size, 0.0, length(f - c));
	float bright = mix(0.9, 4.0, pow(h31(id + 3.3), 3.0));
	float twinkle = 0.78 + 0.22 * sin(TIME * (1.5 + r * 3.0) + r * 400.0);
	vec3 tint = mix(vec3(0.70, 0.82, 1.0), vec3(1.0, 0.86, 0.70), h31(id + 6.6));
	return tint * star * bright * twinkle;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = clamp(d.y, 0.0, 1.0);

	// Degradado: horizonte verdoso-azulado, cenit casi negro, y el resplandor sucio de la ciudad abajo.
	vec3 col = mix(horizon_color, zenith_color, pow(up, 0.55));
	col += city_glow * exp(-up * 7.0) * 0.07;

	// Nubes ralas que corren despacio.
	float cloud = 0.0;
	if (d.y > -0.02) {
		vec2 uv = d.xz / (max(d.y, 0.0) + 0.28) * 1.1 + vec2(TIME * 0.004, TIME * 0.0015);
		// al abrirse, el umbral sube: quedan solo los jirones más densos y cada vez más finos
		float edge = mix(0.80, 0.50, cloud_cover);
		cloud = smoothstep(edge, edge + 0.36, fbm(uv * 1.6)) * smoothstep(-0.02, 0.18, d.y) * mix(0.35, 1.0, cloud_cover);
	}

	float md = dot(d, normalize(moon_dir));
	float ang = sqrt(max(2.0 * (1.0 - md), 0.0));

	// Estrellas (solo arriba, apagadas por las nubes y por el brillo de la luna).
	vec3 st = stars(d) * smoothstep(0.04, 0.30, d.y) * (1.0 - cloud) * smoothstep(0.10, 0.45, ang);
	col += st;

	// Nubes: oscuras, con el borde plateado cerca de la luna.
	float moon_near = exp(-ang * 4.5);
	vec3 cloud_col = vec3(0.012, 0.020, 0.032) + vec3(0.30, 0.40, 0.55) * moon_near * 0.2;
	col = mix(col, cloud_col, cloud * 0.88);

	// Halo de la luna (más intenso si hay nube delante: dispersa la luz).
	vec3 halo_tint = vec3(0.55, 0.72, 1.0);
	float halo = 0.16 * exp(-ang * 30.0) + 0.03 * exp(-ang * 9.0) + 0.012 * exp(-ang * 3.0);
	col += halo_tint * halo * (1.0 + 0.3 * cloud);

	// Disco lunar con mares, cráteres suaves, oscurecimiento del borde y fase gibosa.
	if (md > 0.0) {
		vec3 m = normalize(moon_dir);
		vec3 axis = abs(m.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 mx = normalize(cross(axis, m));
		vec3 my = cross(m, mx);
		vec2 mp = vec2(dot(d, mx), dot(d, my)) / moon_radius;
		float rr = length(mp);
		float disk = smoothstep(1.0, 0.975, rr);
		if (disk > 0.0) {
			vec3 n = vec3(mp, sqrt(max(1.0 - rr * rr, 0.0)));
			float maria = smoothstep(0.38, 0.62, fbm(mp * 2.1 + 3.0));
			float detail = fbm(mp * 9.0) - 0.5;
			float albedo = mix(0.50, 0.95, maria) + detail * 0.22;
			float lit = smoothstep(-0.05, 0.55, dot(n, normalize(vec3(-0.40, 0.22, 0.90))));
			float limb = pow(n.z, 0.35);
			vec3 moon_col = vec3(0.88, 0.92, 1.0) * albedo * lit * limb * 1.05;
			float veil = 1.0 - 0.75 * cloud;
			col = mix(col, moon_col * veil + halo_tint * 0.05, disk);
		}
	}
	COLOR = col;
}
