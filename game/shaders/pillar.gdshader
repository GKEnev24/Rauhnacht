shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Light falling from above: bright along its middle, soft at the sides, full of drifting streaks, thinning upwards.
#include "common.gdshaderinc"
uniform float k = 0.0; // 0 when it strikes, 1 when it has gone
void fragment() {
	float mid = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float streak = 0.45 + 0.9 * vnoise(vec2(UV.x * 38.0, UV.y * 1.6 - TIME * 1.5));
	float high = smoothstep(0.0, 0.75, UV.y);
	ALBEDO = vec3(1.0, 0.72, 0.36) * mid * streak * mix(0.12, 0.62, high) * (1.0 - k) * (1.0 - k);
}
