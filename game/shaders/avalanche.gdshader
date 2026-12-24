shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// The front of an avalanche: every card a boiling cloud, lit by the moon above and dark blue underneath.
#include "card.gdshaderinc"
#include "common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying flat vec2 own;

void vertex() {
	own = vec2(fract(float(INSTANCE_ID) * 0.61803), INSTANCE_CUSTOM.y);
	VERTEX = card(MODEL_MATRIX, VIEW_MATRIX, VERTEX, 0.0);
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	vec2 q = u * 1.3 + own.x * 80.0 + vec2(0.0, TIME * 0.9);
	float n = fbm(q), up = fbm(q - vec2(0.0, 0.16));
	float body = smoothstep(1.0, 0.35, length(u) + (0.5 - n) * 0.9);
	// Where the cloud swells towards the sky it catches the light
	float lit = clamp(0.5 + (n - up) * 4.5 - u.y * 0.35, 0.0, 1.0);
	ALBEDO = COLOR.rgb * mix(vec3(0.38, 0.44, 0.58), vec3(1.25, 1.28, 1.32), lit);
	ALPHA = COLOR.a * body * soft(textureLod(depth_tex, SCREEN_UV, 0.0).r, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 1.2);
}
