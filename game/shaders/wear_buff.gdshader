shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Buff leather: thick as a finger, yellow, with old cuts that did not go through.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float cut = smoothstep(0.91, 0.95, vnoise(vec2(m.x * 6.0 + m.y * 5.0, (m.y - m.x) * 70.0)));
	c = mix(c, c * 0.45, cut);
	c *= 0.80 + 0.40 * fbm(m * 5.0 + 3.0);
	bump += cut * 0.45;
	rough = max(rough, 0.72);
}
#include "garment.gdshaderinc"
