shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
// Lumps of snow and grit thrown up from the ground: broken outlines, one side lit and the other in shade, tumbling as they fall.
#include "card.gdshaderinc"
#include "common.gdshaderinc"
varying flat float own;

void vertex() {
	own = fract(float(INSTANCE_ID) * 0.61803);
	VERTEX = card(MODEL_MATRIX, VIEW_MATRIX, VERTEX, own * 6.28 + TIME * (own - 0.5) * 14.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float r = length(u) + (vnoise(u * 2.6 + own * 90.0) - 0.5) * 0.75;
	if (r > 0.85) discard;
	NORMAL = normalize(vec3(u.x * 0.8, -u.y * 0.8, 0.7) + (vnoise(u * 5.0 + own * 40.0) - 0.5) * vec3(0.7, 0.7, 0.0));
	ALBEDO = COLOR.rgb * 1.75;
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * smoothstep(0.85, 0.6, r);
}

void light() { DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.16 + 0.26 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)); }
