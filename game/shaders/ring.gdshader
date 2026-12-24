shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A blow running out over the ground: a torn front with the dust it throws up trailing behind it.
#include "common.gdshaderinc"
uniform vec3 color;
uniform float k = 0.0;

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float r = length(u);
	vec2 way = u / max(r, 0.001);
	float torn = fbm(way * 3.5 + k * 1.2), fine = fbm(u * 9.0 - way * k * 6.0);
	float front = k * (0.90 + 0.12 * torn);
	float wave = smoothstep(front - 0.10 - 0.14 * torn, front, r) * smoothstep(front + 0.02, front - 0.02, r);
	float dust = smoothstep(front - 0.45, front, r) * step(r, front) * smoothstep(0.45, 0.8, fine);
	ALBEDO = color * (wave * wave * (0.5 + 0.7 * torn) + dust * 0.25) * (1.0 - k) * (1.0 - k) * 0.38;
}
