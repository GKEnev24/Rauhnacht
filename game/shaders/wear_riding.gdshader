shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Riding boots: blacked and brushed, dull with mud below the ankle.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float mud = smoothstep(0.20, 0.05, at.y + (fbm(m * 14.0) - 0.5) * 0.12);
	rough = mix(rough * 0.55, 0.95, mud);
	c = mix(c * 0.85, vec3(0.055, 0.043, 0.032), mud * 0.8);
	shine = mix(0.6, 0.2, mud);
}
#include "garment.gdshaderinc"
