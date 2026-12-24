shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, vertex_lighting;
// Breath in the cold: it curls as it leaves the mouth, and is gone before it has gone far.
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
	// Wound up like smoke from a pipe: more and more with time
	float turn = (1.0 - r) * (0.4 + own.y * 0.9) * (own.x > 0.5 ? 1.0 : -1.0);
	vec2 q = vec2(u.x * cos(turn) - u.y * sin(turn), u.x * sin(turn) + u.y * cos(turn));
	float n = fbm(q * vec2(1.5, 3.0) + own.x * 50.0);
	float body = smoothstep(1.0, 0.25, r) * smoothstep(0.10 + own.y * 0.22, 0.85, n);
	ALBEDO = COLOR.rgb * 1.8;
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * 0.65 * body * soft(textureLod(depth_tex, SCREEN_UV, 0.0).r, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.12);
}
