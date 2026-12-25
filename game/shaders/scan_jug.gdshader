shader_type spatial;
render_mode diffuse_burley;
// Salt-glazed stoneware: the skin of an orange, with a crackle in the glaze.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	a = mix(vec3(dot(a, vec3(0.3, 0.6, 0.1))), a, 0.8) * vec3(0.52, 0.45, 0.36);
	n += (vec2(vnoise(q * 260.0), vnoise(q * 260.0 + 7.0)) - 0.5) * 0.22 * near;
	a *= 1.0 - 0.45 * pow(1.0 - abs(fbm(q * 60.0) * 2.0 - 1.0), 18.0) * near;
	o.g = 0.26 + 0.25 * fbm(q * 20.0);
}
#include "surface.gdshaderinc"
