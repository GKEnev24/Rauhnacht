shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, vertex_lighting;
// Smoke of herbs on coals: thin threads that curl as they climb, blue against the dark and brown against the light.
#include "card.gdshaderinc"
#include "common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying flat vec2 own;

void vertex() {
	own = vec2(fract(float(INSTANCE_ID) * 0.61803), INSTANCE_CUSTOM.y);
	VERTEX = card(MODEL_MATRIX, VIEW_MATRIX, VERTEX, INSTANCE_CUSTOM.x);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float r = length(u);
	vec2 q = u * 1.1 + own.x * 50.0;
	vec2 fold = vec2(vnoise(q * 1.6 + TIME * 0.10), vnoise(q * 1.6 + 7.0 - TIME * 0.13)) - 0.5;
	// Long soft folds rather than curls: drawn out upwards, and never the same width
	vec2 w = q * vec2(1.5, 0.75) + fold * 1.5;
	float line = abs(fbm(w) - 0.5) * 2.0;
	float thread = pow(smoothstep(0.62, 0.0, line), 1.6);
	float body = smoothstep(1.0, 0.0, r) * (thread * 0.42 + 0.50 * smoothstep(0.30, 0.85, fbm(q * 0.9 + 3.0)));
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 0.10 + vec3(0.35, 0.10, 0.02) * smoothstep(0.12, 0.0, own.y);
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * body * soft(textureLod(depth_tex, SCREEN_UV, 0.0).r, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.25);
}
