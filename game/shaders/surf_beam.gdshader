shader_type spatial;
render_mode diffuse_burley;
// Hewn timber: the flat bites of the broad axe, and long drying cracks.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float bite = m.y * 5.5 + vnoise(vec2(m.x * 4.0, m.y * 1.5)) * 1.4;
	n.y += (fract(bite) - 0.5) * 0.30 * step(0.35, vnoise(vec2(floor(bite), 7.0)));
	float split = smoothstep(0.80, 0.88, vnoise(vec2(m.x * 34.0, m.y * 1.1 + 6.0)));
	a *= 1.0 - 0.60 * split;
	o.r *= 1.0 - 0.5 * split;
}
#include "surface.gdshaderinc"
