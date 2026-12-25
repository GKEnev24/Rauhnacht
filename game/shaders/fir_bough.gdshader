shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Boughs you can touch: single needles catch the light, brown ones among the green.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float needle = vnoise(at.xy * 900.0);
	c = mix(c, c * vec3(1.5, 1.05, 0.6), smoothstep(0.80, 0.92, needle) * near * 0.6);
}
#include "tree.gdshaderinc"
