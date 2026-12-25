shader_type spatial;
render_mode diffuse_burley;
// Felted wool: no thread to be seen, only a short nap brushed this way and that.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float nap = fbm(m * 210.0), lie = fbm(m * 6.0);
	a *= (0.70 + 0.6 * nap) * (0.85 + 0.3 * lie);
	n += (vec2(nap, fbm(m * 210.0 + 17.0)) - 0.5) * 0.55 * near;
	o.g = 1.0;
}
#include "surface.gdshaderinc"
