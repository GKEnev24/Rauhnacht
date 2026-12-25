shader_type spatial;
render_mode diffuse_burley;
// Wicker: split willow, glossy outside, with darkness between the rods.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	a *= mix(0.30, 1.05, smoothstep(0.25, 0.85, o.r));
	o.g *= mix(1.0, 0.70, vnoise(q * vec2(60.0, 240.0)));
	a *= 0.86 + 0.28 * vnoise(q * 34.0);
}
#include "surface.gdshaderinc"
