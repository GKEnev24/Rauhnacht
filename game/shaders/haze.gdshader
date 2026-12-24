shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, vertex_lighting;
// Powder snow hanging in the air: lit by whatever burns near it, and eaten away from its rim as it thins.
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
	float n = fbm(u * 1.7 + own.x * 60.0 + vec2(0.0, own.y * 0.8));
	float body = clamp((1.0 - length(u)) * 1.5 + (n - 0.5) * 2.2 - 0.15 - own.y * 0.45, 0.0, 1.0) * smoothstep(1.0, 0.7, length(u));
	ALBEDO = COLOR.rgb * 1.7;
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * body * soft(textureLod(depth_tex, SCREEN_UV, 0.0).r, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.4);
}
