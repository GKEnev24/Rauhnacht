shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, vertex_lighting;
// Wood smoke: thick and lit red from below where it leaves the fire, torn to threads further up.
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
	vec2 q = u * 1.4 + own.x * 70.0;
	q += (vec2(vnoise(q * 1.3 - TIME * 0.12), vnoise(q * 1.3 + 9.0 + TIME * 0.10)) - 0.5) * 1.3;
	float n = fbm(q);
	float body = smoothstep(1.0, 0.1, length(u)) * smoothstep(0.18 + own.y * 0.25, 0.80, n);
	ALBEDO = COLOR.rgb * 1.6;
	EMISSION = COLOR.rgb * 0.25 + vec3(0.30, 0.09, 0.02) * smoothstep(0.30, 0.0, own.y) * n;
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * 1.5 * body * soft(textureLod(depth_tex, SCREEN_UV, 0.0).r, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.6);
}
