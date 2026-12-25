shader_type spatial;
render_mode diffuse_burley;
// A raw hide: bald at the edges, hair in tufts that lie from the back to the belly.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float tuft = fbm(m * vec2(9.0, 5.0)), hair = vnoise(vec2(m.x * 520.0 + tuft * 9.0, m.y * 38.0));
	a *= (0.55 + 0.9 * hair) * mix(vec3(0.62, 0.52, 0.44), vec3(1.15, 1.08, 1.0), tuft);
	n += vec2(hair - 0.5, tuft - 0.5) * vec2(0.8, 0.4) * near;
}
#include "surface.gdshaderinc"
