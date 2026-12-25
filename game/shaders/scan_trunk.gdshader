shader_type spatial;
render_mode diffuse_burley;
// Dead wood: grey, checked by frost, with beetle galleries under the lost bark.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float path = pow(1.0 - abs(fbm(q * 9.0 + 2.0) * 2.0 - 1.0), 16.0) * smoothstep(0.45, 0.6, fbm(q * 1.4));
	a = mix(a, vec3(dot(a, vec3(0.333))), 0.45) * (1.0 - 0.6 * path * near) * 1.25;
	n += (vec2(vnoise(q * vec2(110.0, 9.0)), 0.5) - 0.5) * 0.5 * near;
}
#include "surface.gdshaderinc"
