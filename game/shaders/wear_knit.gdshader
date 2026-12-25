shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A knitted jersey: rows of stitches, each a small V, with the wool standing off them.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	vec2 k = m * vec2(170.0, 230.0);
	float v = abs(fract(k.x) - 0.5), st = fract(k.y + v * 1.3);
	bump += vec2(sign(fract(k.x) - 0.5) * 0.35, st - 0.5) * 0.45 * near;
	c *= mix(1.0, 0.62 + 0.55 * smoothstep(0.0, 0.35, st), near) * (0.9 + 0.2 * vnoise(m * 800.0));
}
#include "garment.gdshaderinc"
