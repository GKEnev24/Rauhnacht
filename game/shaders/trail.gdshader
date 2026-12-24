shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The air a blade has just cut: fine bright lines along the way it went, sharpest at the point.
#include "common.gdshaderinc"

void fragment() {
	float lines = vnoise(vec2(UV.x * 1.5, UV.y * 38.0)) * 0.6 + vnoise(vec2(UV.x * 3.0, UV.y * 90.0)) * 0.4;
	float lip = smoothstep(0.90, 0.99, UV.y);
	ALBEDO = COLOR.rgb * (0.45 + 1.3 * lines * lines + 1.6 * lip * (1.0 - UV.x));
	ALPHA = COLOR.a;
}
