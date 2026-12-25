shader_type spatial;
render_mode diffuse_burley;
// Old fir boards standing upright: the soft wood is washed out between the hard rings.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float ring = vnoise(vec2(m.x * 190.0 + 5.0 * vnoise(m * 3.0), m.y * 3.0));
	a *= 0.86 + 0.28 * ring;
	n.x += (ring - 0.5) * 0.55 * near;
	a *= 1.0 - 0.35 * smoothstep(0.74, 0.80, vnoise(m * vec2(30.0, 2.0))) * near;
}
#include "surface.gdshaderinc"
