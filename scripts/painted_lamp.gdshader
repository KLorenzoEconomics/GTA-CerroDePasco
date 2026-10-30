shader_type spatial;
// Luces traseras pintadas en la textura (la Hilux): una copia de la carrocería, pegada encima y aditiva, que solo enciende los píxeles
// rojos de la cola del auto. Así la luz brilla exactamente donde está dibujada, envolviendo la esquina, sin lentes postizos.
// La pone scripts/vehicle_lights.gd; `to_model` lleva los vértices del Body al espacio del modelo (que mira a -Z: la cola en +Z).
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform mat4 to_model;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.07, 0.03);
uniform float energy = 2.6;
uniform float rear_z = 2.0;  // desde aquí hacia atrás (+Z) cuenta como cola
uniform vec2 height = vec2(0.5, 1.2);  // franja de alto (y) donde están las luces

varying vec3 model_pos;

void vertex() {
	model_pos = (to_model * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * 0.004;  // apenas por encima de la pintura: sin parpadeo contra la carrocería
}

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	float red = smoothstep(0.06, 0.18, tex.r - max(tex.g, tex.b)) * smoothstep(0.12, 0.25, tex.r);
	float region = smoothstep(rear_z, rear_z + 0.12, model_pos.z)
		* smoothstep(height.x, height.x + 0.06, model_pos.y) * (1.0 - smoothstep(height.y - 0.06, height.y, model_pos.y));
	float mask = red * region;
	if (mask < 0.01) {
		discard;
	}
	ALBEDO = lamp_color * energy * mask * (0.55 + 0.45 * tex.r);
}
