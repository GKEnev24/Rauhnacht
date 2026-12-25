shader_type canvas_item;
// The ground of a panel: blackened leather, a little lighter towards the top, where the lamp would hang.
#include "common.gdshaderinc"

void fragment() {
	vec2 p = FRAGCOORD.xy;
	float grain = fbm(p * 0.35) * 0.6 + fbm(p * 0.045 + 9.0) * 0.4;
	float dark = 1.0 - smoothstep(0.05, 0.25, max(COLOR.r, max(COLOR.g, COLOR.b)));
	COLOR.rgb += dark * (vec3(0.030, 0.026, 0.022) * (grain - 0.35) + vec3(0.012, 0.010, 0.008) * (1.0 - SCREEN_UV.y));
}
