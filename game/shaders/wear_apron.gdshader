shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// An apron: flour, fat and berry juice that never quite washed out.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float s1 = smoothstep(0.62, 0.68, fbm(m * 9.0 + 4.0)), s2 = smoothstep(0.66, 0.71, fbm(m * 13.0 + 17.0));
	c = mix(c, c * vec3(0.66, 0.54, 0.36), s1 * 0.6);
	c = mix(c, c * vec3(0.62, 0.36, 0.38), s2 * 0.5);
	rough = mix(rough, 0.55, s1 * 0.6);
}
#include "garment.gdshaderinc"
