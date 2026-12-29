shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Drops of blood in flight: drawn out by their speed, round and wet, almost black but for the light on them.
#include "card.gdshaderinc"

void vertex() {
	VERTEX = streak(MODEL_MATRIX, VIEW_MATRIX, VERTEX, 2.1);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	// A drop: blunt in front, thin behind
	u.x /= mix(0.30, 1.0, smoothstep(1.0, -0.6, u.y));
	float r = length(u);
	if (r > 1.0) discard;
	NORMAL = normalize(vec3(u.x, -u.y * 0.6, sqrt(1.0 - r * r) + 0.25));
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 0.03;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	// What flies past the lens is not to be seen as big as a leaf
	ALPHA = COLOR.a * smoothstep(1.0, 0.7, r) * smoothstep(0.7, 1.6, -VERTEX.z);
}
