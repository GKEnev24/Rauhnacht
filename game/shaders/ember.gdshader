shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Glowing flakes of ash above a fire: each turns over as it rises, and flares when the draught catches its burning side.
#include "card.gdshaderinc"
varying flat float own;

void vertex() {
	own = fract(float(INSTANCE_ID) * 0.61803);
	float flat_ = 0.35 + 0.65 * abs(sin(TIME * (3.0 + own * 6.0) + own * 30.0));
	VERTEX = card(MODEL_MATRIX, VIEW_MATRIX, VERTEX * vec3(1.35, 1.35 * flat_, 1.0), own * 6.28 + TIME * (own - 0.5) * 4.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float draught = 0.45 + 0.75 * pow(0.5 + 0.5 * sin(TIME * (7.0 + own * 9.0) + own * 50.0), 3.0);
	ALBEDO = COLOR.rgb * (smoothstep(0.55, 0.0, r) + 0.18 * smoothstep(1.0, 0.0, r)) * draught;
	ALPHA = COLOR.a;
}
