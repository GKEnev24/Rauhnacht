shader_type spatial;
render_mode cull_disabled;
// A mask of beaten metal: hammer marks, and black in the wrinkles.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float dent = vnoise(q * 95.0);
	slope += (vec3(dent, vnoise(q * 95.0 + 20.0), 0.5) - 0.5) * 0.45 * near;
	c *= mix(0.45, 1.05, smoothstep(0.25, 0.6, fbm(q * 24.0)));
}
#include "mask.gdshaderinc"
