shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Church brocade: a pattern of leaves in dull gold thread.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	vec2 k = fract(m / 0.16) - 0.5;
	float ang = atan(k.y, k.x), leaf = smoothstep(0.02, -0.02, length(k) - 0.20 - 0.13 * cos(ang * 6.0));
	float thread = vnoise(vec2(m.x * 1100.0, m.y * 60.0));
	c = mix(c, vec3(0.34, 0.23, 0.085) * (0.6 + 0.8 * thread), leaf * 0.55);
	rough = mix(rough, 0.45, leaf);
	shine = mix(shine, 0.6, leaf);
}
#include "garment.gdshaderinc"
