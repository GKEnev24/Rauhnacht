shader_type spatial;
render_mode diffuse_burley;
// A shield: painted linen over boards, cut by blows down to the wood.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float cut = smoothstep(0.90, 0.95, vnoise(vec2(q.x * 5.0 + q.y * 9.0, (q.y - q.x) * 60.0)));
	a = mix(a, vec3(0.24, 0.17, 0.10), cut * 0.8);
	n += cut * 0.5;
}
#include "surface.gdshaderinc"
